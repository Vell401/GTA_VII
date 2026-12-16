extends RefCounted

## Local station profiles for the final (non-destructive) road grading pass.
## Distances are measured to the outside of the pavement, not the lane edge.
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Harbor := preload("res://locations/juniper_quay/harbor_profile.gd")
const JUNCTIONS := ["avenue_t", "avenue_cross", "avenue_street_t", "street_t", "street_cross",
		"street_y", "path_t", "park_fork"]
const MARGIN := 1.45 # One full cell diagonal beyond each kerb.
enum { GRADE, CLEARANCE, COVER }

var by_tile := {}
var feather := 5.0
var _tile_size: int
var _active: Dictionary


func _init(tile_size: int, active_tiles: Dictionary) -> void:
	_tile_size = tile_size
	_active = active_tiles


func build(layout: Layout, basins: Array, enabled: bool, blend: float) -> void:
	feather = blend
	for basin: Transform3D in basins:
		var line := Harbor.ring()
		for i in line.size():
			var a := line[i - 1]
			var b := line[i]
			_line(basin * Vector3(a.x, Harbor.BANK_TOP, a.y) + Vector3.UP * .035,
					basin * Vector3(b.x, Harbor.BANK_TOP, b.y) + Vector3.UP * .035, .12)
	if not layout:
		return
	for piece in layout.pieces:
		var id: String = piece.id
		var drawn := id == "drawn"
		var profile: String = piece.curve.profile if drawn else ""
		var portal := id == "street_tunnel_portal"
		var tunnel := profile == "tunnel" or id.begins_with("street_tunnel_")
		var pose: Transform3D = piece.pose
		var shore := profile == "canal" or id in ["canal_32", "quay_32", "marina_32", "canal_bridge"]
		# Openings in the base plane always meet their fixed-height lips.
		if not enabled and not (shore or tunnel):
			continue
		if id == "northspan_crossing":
			_line(pose * Vector3(-80, 9.65, 3.8), pose * Vector3(80, 9.65, -8.2), 17.0, CLEARANCE)
		elif id == "canal_bridge":
			_line(pose.origin, pose * Vector3(32, 0, 0), 11.8)
		elif id == "street_turnaround":
			var center := pose * Vector3(6, 0, 0)
			_line(center, center, 12.5)
		elif id == "street_driveway_32":
			_line(pose * Vector3(16, 0, 0), pose * Vector3(16, 0, 10.4), 3.0)
		for route: Dictionary in Layout.routes_for(piece):
			if route.points.size() < 2:
				continue
			var mode := GRADE
			if route.kind == "viaduct":
				mode = CLEARANCE
			elif route.kind == "tunnel" and tunnel:
				# A buried tube admits hills above its roof. A surface underpass
				# on an interchange, also tagged 'tunnel', stays at road level.
				mode = COVER
			var left := Layout.side_widths(route, -1)
			var right := Layout.side_widths(route, 1)
			var line := PackedVector3Array()
			var widths := PackedVector2Array()
			if id in JUNCTIONS:
				line.append(pose.origin)
				widths.append(Vector2.ONE * float(route.half_width))
			for i in route.points.size():
				var p: Vector3 = pose * Layout.point(route.points[i])
				var w := Vector2(left[i] if left.size() == route.points.size() else route.half_width,
						right[i] if right.size() == route.points.size() else route.half_width)
				if route.kind == "rail_road":
					if drawn and piece.curve.get("reverse", false):
						w.x = 12.45
					else:
						w.y = 12.45
				if id == "street_retail_64":
					# Include the fitted storefront plinths behind both lay-bys.
					if float(route.points[i][0]) >= 10 and float(route.points[i][0]) <= 54:
						w = Vector2(23.4, 21.5)
				if portal and mode == GRADE:
					p.y = pose.origin.y
				elif drawn and mode == GRADE and not shore:
					# Drawn excavations already have walls up to the original datum.
					p.y = maxf(p.y, 0.0)
				# Collapse uniform runs of stations, retaining changes in grade,
				# curvature and individual left/right widths.
				if line.size() >= 2 and widths[-2] == w and widths[-1] == w:
					var a := line[-2]
					var b := line[-1]
					if (p - b).normalized().dot((b - a).normalized()) > .999999:
						line[-1] = p
						continue
				line.append(p)
				widths.append(w)
			for i in range(1, line.size()):
				_segment(line[i - 1], line[i], widths[i - 1], widths[i], mode)


func _line(a: Vector3, b: Vector3, half: float, mode := GRADE) -> void:
	_segment(a, b, Vector2.ONE * half, Vector2.ONE * half, mode)


func _segment(a: Vector3, b: Vector3, start: Vector2, end: Vector2, mode: int) -> void:
	var p := Vector2(a.x, a.z)
	var q := Vector2(b.x, b.z)
	var radius := maxf(maxf(start.x, start.y), maxf(end.x, end.y)) + feather + MARGIN + 1.0
	var low := Vector2i(((p.min(q) - Vector2.ONE * radius) / _tile_size).floor())
	var high := Vector2i(((p.max(q) + Vector2.ONE * radius) / _tile_size).floor())
	var grade := Vector2(a.y, b.y)
	if mode == COVER and minf(a.y, b.y) >= -.035:
		mode = CLEARANCE
	if mode == COVER:
		# Below a deeply buried tube the minimum grade is the roof. A tube
		# intersecting the original ground already has a cut from PortalGround.
		grade = (grade + Vector2.ONE * 6.14).min(Vector2.ZERO)
	if absf(grade.x) < .0001: grade.x = 0.0
	if absf(grade.y) < .0001: grade.y = 0.0
	var segment := [p, q, grade, start, end, mode]
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var key := Vector2i(x, z)
			var center := (Vector2(key) + Vector2.ONE * .5) * _tile_size
			if center.distance_to(Geometry2D.get_closest_point_to_segment(center, p, q)) > radius + _tile_size * .708:
				continue
			if not by_tile.has(key):
				by_tile[key] = []
			by_tile[key].append(segment)
			if (mode == GRADE and grade != Vector2.ZERO) or (mode == CLEARANCE and minf(grade.x, grade.y) < 0):
				_active[key] = true


func fit(point: Vector2, elevation: float, profiles: Array) -> float:
	var gap := INF
	var target := elevation
	var cap := INF
	var floor_y := -INF
	for seg: Array in profiles:
		var offset: Vector2 = point - seg[0]
		var axis: Vector2 = seg[1] - seg[0]
		var t := clampf(offset.dot(axis) / maxf(.000001, axis.length_squared()), 0.0, 1.0)
		var side := 1 if axis.cross(offset) > 0 else 0
		var width := lerpf(seg[3][side], seg[4][side], t)
		var d := (offset - t * axis).length() - width - MARGIN
		if d >= feather:
			continue
		var y := lerpf(seg[2].x, seg[2].y, t)
		if seg[5] == CLEARANCE:
			# Keep the apron under a bridge at or below grade. Never build
			# a causeway up to the deck, even if a brush crosses its span.
			var limit := minf(0, y) + maxf(0, y - 7.8)
			cap = minf(cap, lerpf(limit, maxf(limit, elevation), smoothstep(0.0, feather, d)))
		elif seg[5] == COVER:
			floor_y = maxf(floor_y, lerpf(y, minf(y, elevation), smoothstep(0.0, feather, d)))
		elif d < gap:
			gap = d
			target = y
	if gap < feather:
		return lerpf(target, clampf(elevation, floor_y, cap), smoothstep(0.0, feather, gap))
	return clampf(elevation, floor_y, cap)
