extends RefCounted

## Local connections for Northspan sections. All geometry (including drawn
## streets) uses the datum, right-hand traffic and +Z offset of roads/sections.py.
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
const WALK := 1
const CAR := 2
const BUS := 4
const RAIL := 8
const ROAD := CAR | BUS
const MASK := {"walk": WALK, "car": CAR, "bus": BUS, "rail": RAIL}
const PAVING := Vector3(0, .15, 0)
const INNER := 1.8
const OUTER := 5.2
const STEP := 1.5
const WALK_RADIUS := .36
const STREET := Parts.PROFILES.street
const AVENUE := Parts.PROFILES.avenue
# Keep the straight run between the outer edge and the bevel. Leave the
# holding areas at their original offsets, clear of the signal cabinets.
const STREET_WALK := (STREET.x + STREET.y + .10) * .5
const AVENUE_WALK := (AVENUE.x + AVENUE.y + .10) * .5
const STREET_ROOM := STREET_WALK - STREET.x - WALK_RADIUS - .16
const AVENUE_ROOM := AVENUE_WALK - AVENUE.x - WALK_RADIUS - .26
const ZEBRA_ROOM := .62

var tracks: Array[Dictionary] = []
var _pier_side := 0
var _ports: Array
var _id: String


func _init(piece: Dictionary) -> void:
	_id = piece.id
	_ports = Layout.ports_for(piece)
	var drawn := _id == "drawn"
	var template: String = Layout.alignment(piece).template_id if drawn else _id
	var part: Dictionary = Parts.PARTS[template]
	if _id.ends_with("_interchange"):
		_interchange(part.get("movement", []))
		return
	match _id:
		"avenue_t", "avenue_cross", "street_t", "street_cross", "avenue_street_t", "street_y":
			_junction(part.routes)
			return
		"street_turnaround":
			_turnaround()
			return
		"path_t", "park_fork":
			for i in _ports.size():
				_link(WALK, [_at(i) + PAVING, PAVING], i).margin = 1.2 if _id == "path_t" else 1.0
			return
		"marina_32":
			_marina()
			return
		"street_driveway_32":
			_driveway()
			return
		"viaduct_yard":
			_road(_frames([_at(0), _at(1)], 0, 1), 0, 1, true)
			_road(_frames([_at(2), _at(3)], 2, 3), 2, 3, false)
			return
		"canal_bridge":
			_road(_frames(_points(part.routes[0].points), 2, 3), 2, 3, true)
	var frames: Array[Transform3D]
	if drawn:
		var curve := Layout.alignment(piece)
		# Rail splits can have ordinary avenue sockets at either or both ends.
		if curve.profile == "rail":
			_pier_side = -1 if curve.backwards else 1
		var count := ceili(curve.length / STEP)
		for i in range(count + 1):
			frames.append(curve.frame_at(curve.length * i / count))
	elif _id == "northspan_crossing":
		frames = _northspan()
	elif _id in ["path_to_park", "canal_32", "canal_bridge"]:
		frames = _frames([_at(0), _at(1)], 0, 1)
	else:
		var axis := _points(part.routes[0].points)
		if _id == "street_tunnel_portal":
			axis.append_array(_points(part.routes[1].points).slice(1))
		frames = _frames(axis, 0, 1)
	match _ports[0].profile:
		"park", "path", "quay_start":
			_walkway(frames, 0.0)
		"canal":
			for side: int in [-1, 1]:
				_walkway(frames, side * 9.4)
		_:
			_road(frames, 0, 1, not Layout.has_shoulder(piece))
			if template.begins_with("avenue_monorail_"):
				_monorail(frames, drawn and Layout.alignment(piece).backwards)


func _at(slot: int) -> Vector3:
	return Layout.point(_ports[slot].at)


func _out(slot: int) -> Vector3:
	var axis: Array = _ports[slot].out
	return Vector3(axis[0], 0, axis[1])


static func _points(values: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for at: Array in values:
		result.append(Layout.point(at))
	return result


static func _horizontal(a: Vector3) -> Vector3:
	return Vector3(a.x, 0, a.z).normalized()


static func _frame(at: Vector3, direction: Vector3) -> Transform3D:
	var d := _horizontal(direction)
	return Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), at)


func _frames(axis: PackedVector3Array, first: int, last: int) -> Array[Transform3D]:
	# Section endpoints use their declared tangent, not the chord of the
	# first mesh segment. This matters on the inside of a tight bend.
	var frames: Array[Transform3D] = []
	for i in axis.size() - 1:
		var a := axis[i]
		var b := axis[i + 1]
		var d0 := -_out(first) if i == 0 else _horizontal(b - axis[i - 1])
		var d1 := _out(last) if i + 2 == axis.size() else _horizontal(axis[i + 2] - a)
		var steps := ceili(a.distance_to(b) / STEP)
		var handle := a.distance_to(b) / 3.0
		for j in steps:
			var t := float(j) / steps
			var point := a.bezier_interpolate(a + d0 * handle, b - d1 * handle, b, t)
			point.y = lerpf(a.y, b.y, t)
			frames.append(_frame(point, d0.lerp(d1, t)))
	frames.append(_frame(axis[-1], _out(last)))
	return frames


static func _northspan() -> Array[Transform3D]:
	# The architectural bridge has no lighting route. These stations follow
	# tools/architecture/designs/northspan_crossing.py, including its crest.
	var frames: Array[Transform3D] = []
	for x in range(-80, 81):
		var left := maxf(0, -32.0 - x) / 48.0
		var right := maxf(0, x - 24.0) / 56.0
		var z := 3.8 * left * left - 8.2 * right * right
		var slope := -7.6 * left / 48.0 - 16.4 * right / 56.0
		frames.append(_frame(Vector3(x, 12 - 2.35 * x * x / 6400, z), Vector3(1, 0, slope)))
	return frames


func _link(mask: int, shape: PackedVector3Array, first := -1, last := -1, phase := -1) -> Dictionary:
	var points := PackedVector3Array([shape[0]])
	for i in range(1, shape.size()):
		var a := shape[i - 1]
		var b := shape[i]
		var steps := ceili(a.distance_to(b) / STEP)
		for k in range(1, steps):
			points.append(a.lerp(b, float(k) / steps))
		if a.distance_squared_to(b) > .000001:
			points.append(b)
	var track := {"mask": mask, "points": points, "first": first, "last": last, "phase": phase,
			"change": false, "start_stop": false, "end_stop": false, "secondary": false,
			"margin": .42 if mask == WALK else .20}
	if points.size() > 1:
		tracks.append(track)
	return track


static func _arc(a: Vector3, b: Vector3, entry: Vector3, exit: Vector3) -> PackedVector3Array:
	var shape := PackedVector3Array()
	var count := maxi(6, ceili(a.distance_to(b)))
	for k in range(count + 1):
		shape.append(a.bezier_interpolate(a + entry, b - exit, b, float(k) / count))
	return shape


func _walkway(frames: Array[Transform3D], offset: float) -> void:
	var points := PackedVector3Array()
	for f in frames:
		points.append(f * Vector3(0, .15, offset))
	var room := 1.25
	if _ports[0].profile == "park" or _id == "path_to_park":
		room = 1.08
	elif _ports[0].profile == "quay_start":
		room = 1.1
	_link(WALK, points, 0, 1).margin = room


func _marina() -> void:
	_link(WALK, [_at(0) + PAVING, Vector3(16, .15, 0)], 0).margin = 1.1
	_link(WALK, [Vector3(16, .15, 0), _at(1) + PAVING], -1, 1).margin = 1.1
	_link(WALK, [Vector3(16, .15, 0), Vector3(16, .15, 3), Vector3(16, -.45, 11), Vector3(16, -.45, 12)])
	var x := [3, 13, 16, 20, 26]
	for i in x.size():
		var node := Vector3(x[i], -.45, 12)
		if i > 0:
			_link(WALK, [Vector3(x[i - 1], -.45, 12), node])
		if x[i] != 16:
			# Fingers are only 1.6 m wide and have cleats on their edges.
			_link(WALK, [node, Vector3(x[i], -.45, 25.5 if x[i] < 16 else 21.5)]).margin = .14


func _monorail(frames: Array[Transform3D], backwards: bool) -> void:
	# Two beams 4.9 m apart on one side of the avenue. A reversed drawn
	# template swaps the physical side and the running direction together.
	var sign_side := -1 if backwards else 1
	var entry := _id == "avenue_monorail_entry"
	var exit := _id == "avenue_monorail_exit"
	for side: int in [-1, 1]:
		var points := PackedVector3Array()
		var offset := sign_side * (10.75 + side * 2.45)
		for f in frames:
			if (entry and f.origin.x < 12.0) or (exit and f.origin.x > 20.0):
				continue
			points.append(f * Vector3(0, 11.5, offset))
		var reverse := sign_side * side < 0
		if reverse:
			points.reverse()
		var start := -1 if entry else 0
		var end := -1 if exit else 1
		var track := _link(RAIL, points, end if reverse else start, start if reverse else end)
		track.margin = 0.0
		track.start_stop = track.first == -1
		track.end_stop = track.last == -1


static func _crown(offset: float, width: float) -> float:
	return .055 * maxf(0, 1.0 - absf(offset) / width)


static func _pavement(width: float) -> float:
	return 9.72 if width > 5 else (5.4 if width > 3 else 2.74)


func _walk_room(profile: String, side: int) -> float:
	# These profiles have less clear slab behind the walking line because of
	# railings, columns, seating or boarding equipment.
	if side == _pier_side:
		return .34
	if profile == "alley":
		return 0.0
	match _id:
		"northspan_crossing", "northspan_approach", "avenue_ramp_4":
			return .64
		"canal_bridge":
			return .46
		"street_taxi_bay":
			if side > 0:
				return .40
		"street_bus_bay":
			if side > 0:
				return .42
		"street_retail_64":
			return .46
		"street_parking_48":
			return .60
	if profile.begins_with("avenue_rail"):
		return .44
	if profile.begins_with("avenue") and _id != "avenue_to_street":
		return AVENUE_ROOM
	return STREET_ROOM


func _bay(s: float, side: int) -> float:
	match _id:
		"street_parking_48":
			return 2.5 * smoothstep(1.5, 8, s)
		"street_bus_bay":
			return 3.2 * smoothstep(3, 18, s) if side > 0 else 0.0
		"street_retail_64":
			return 2.7 * smoothstep(14, 24, s)
		"street_taxi_bay":
			return 2.8 * smoothstep(2, 11, s) if side > 0 else 0.0
	return 0.0


func _road(frames: Array[Transform3D], start: int, end: int, walking: bool) -> void:
	var profile: String = _ports[start].profile
	var avenue := profile.begins_with("avenue")
	var alley := profile == "alley"
	var taper := _id == "avenue_to_street"
	var access := _id.ends_with("_path_access")
	var traffic := CAR if alley else ROAD
	for side: int in [-1, 1]:
		var inside := PackedVector3Array()
		var outside := PackedVector3Array()
		var foot := PackedVector3Array()
		var local_bus := PackedVector3Array()
		var bay := _id == "street_retail_64" or (_id == "street_bus_bay" and side > 0)
		for f in frames:
			var s := f.origin.x
			var rim := minf(s, frames[-1].origin.x - s)
			var narrow := smoothstep(8, 56, s) if taper else 0.0
			var width := lerpf(7.23, 3.7, narrow) if avenue else (2.4 if alley else 3.7)
			var extra := _bay(rim, side)
			var inner := 1.15 if alley else INNER
			inside.append(f * Vector3(0, _crown(inner, width + extra), side * inner))
			if avenue:
				var offset := lerpf(OUTER, INNER, smoothstep(10, 48, s) if taper else 0.0)
				outside.append(f * Vector3(0, _crown(offset, width), side * offset))
			if walking:
				var offset := lerpf(AVENUE_WALK, STREET_WALK, narrow) if avenue else (
						2.74 if alley else STREET_WALK)
				if _id == "street_retail_64":
					offset += 3.0 * smoothstep(7, 23, rim)
					if side > 0:
						offset += .16 * (1.0 - smoothstep(1.7, 5.2, absf(s - 32.5)))
				elif _id == "street_bus_bay" and side > 0:
					offset += 6.58 * smoothstep(2, 17, rim)
				elif _id == "street_taxi_bay" and side > 0:
					offset += extra - .40 * (1.0 - smoothstep(1.8, 5.5, absf(s - 17.3)))
					offset += .16 * (1.0 - smoothstep(1.3, 4.0, absf(s - 24.58)))
				else:
					offset += extra
				var y := .15
				if _id == "viaduct_yard":
					if side > 0:
						offset += .5 * smoothstep(0, 4, rim)
					elif s > 6 and s < 34:
						y = 0.0
				foot.append(f * Vector3(0, y, side * offset))
			if bay:
				var offset := INNER + extra
				if _id == "street_bus_bay":
					offset += .32 * smoothstep(4, 20, rim)
				else:
					offset += .38 * smoothstep(12, 24, rim)
				local_bus.append(f * Vector3(0, _crown(offset, width + extra), side * offset))
		if walking:
			var room := _walk_room(profile, side)
			if access and side > 0:
				var middle := foot.size() / 2
				_link(WALK, foot.slice(0, middle + 1), start).margin = room
				_link(WALK, foot.slice(middle), -1, end).margin = room
				_link(WALK, [foot[middle], _at(2) + PAVING], -1, 2).margin = 1.1
			else:
				var walk := _link(WALK, foot, start, end)
				walk.margin = room
				if _id == "alley_straight_24":
					walk.alley = true
				if _id in ["street_retail_64", "street_taxi_bay", "street_bus_bay"]:
					_bay_rooms(walk, side)
		var a := start if side > 0 else end
		var b := end if side > 0 else start
		if side < 0:
			inside.reverse()
			outside.reverse()
			local_bus.reverse()
		if bay:
			var middle := local_bus.size() / 2
			var arrival := _link(BUS, local_bus.slice(0, middle + 1), a)
			arrival.end_stop = true
			arrival.margin = .06
			_link(BUS, local_bus.slice(middle), -1, b).margin = .06
			_link(CAR, inside, a, b)
		elif avenue and not taper:
			_avenue(inside, outside, a, b)
		elif _id in ["street_parking_48", "street_taxi_bay"] or (_id == "viaduct_yard" and alley):
			_parking(inside, a, b, side)
		else:
			_link(traffic, inside, a, b).margin = .035 if alley else .20
			if taper:
				_link(traffic, outside, a, b).secondary = true


func _bay_rooms(track: Dictionary, side: int) -> void:
	# The boarding island has a clear back passage at the shelter and a
	# tighter one around the Palisade bench. Free the approaches again.
	var rooms := PackedFloat32Array()
	for p: Vector3 in track.points:
		var room: float = track.margin
		var end := minf(p.x, _at(1).x - p.x)
		if _id == "street_retail_64" and side > 0:
			room = lerpf(.36, room, smoothstep(1.8, 5.0, absf(p.x - 32.5)))
		rooms.append(lerpf(STREET_ROOM, room, smoothstep(0, 10, end)))
	track.margins = rooms


static func alley_height(p: Vector3) -> float:
	var u := clampf(absf(p.z) - Parts.PROFILES.alley.x, 0, .60)
	return lerpf(minf(.15, .095 + u), .012 + .138 * u / .60, Layout.RoadLights.alley_drop(p.x, p.z))


func _avenue(inside: PackedVector3Array, outside: PackedVector3Array, a: int, b: int) -> void:
	# Changes are separate, directed S-curves. The search cannot cut across
	# the median, or choose another lane halfway through an intersection.
	var count := maxi(1, roundi(float(inside.size() - 1) / 6))
	for i in count:
		var start := roundi(float(i) * (inside.size() - 1) / count)
		var end := roundi(float(i + 1) * (inside.size() - 1) / count)
		var first := a if start == 0 else -1
		var last := b if end == inside.size() - 1 else -1
		_link(ROAD, inside.slice(start, end + 1), first, last)
		_link(ROAD, outside.slice(start, end + 1), first, last).secondary = true
		if i >= 1:
			start = roundi(float(i - 1) * (inside.size() - 1) / count)
			first = a if start == 0 else -1
			for direction in 2:
				var shift := PackedVector3Array()
				for k in range(start, end + 1):
					var t := smoothstep(start, end, k)
					shift.append(inside[k].lerp(outside[k], t if direction == 0 else 1.0 - t))
				var track := _link(ROAD, shift, first, last)
				track.change = true
				track.secondary = true
				track.margin = .08


func _parking(lane: PackedVector3Array, a: int, b: int, side: int) -> void:
	# Only free bays. Parked fittings occupy the other spaces of each mesh.
	var yard := _id == "viaduct_yard"
	var taxi := _id == "street_taxi_bay"
	var mask := CAR if yard else ROAD
	if (taxi and side < 0) or (yard and side > 0):
		_link(mask, lane, a, b)
		return
	var lot := Vector3(24, .012, side * 4.95)
	if taxi:
		lot = Vector3(14.5, .012, 5.1)
	if yard:
		lot = Vector3(21.5, 0, -1.6)
	var distance := 6.0 if yard else 9.0
	var begin := 1
	var end := lane.size() - 2
	while side * (lot.x - lane[begin].x) > distance:
		begin += 1
	while side * (lane[end].x - lot.x) > distance:
		end -= 1
	_link(mask, lane.slice(0, begin + 1), a)
	_link(mask, lane.slice(begin, end + 1))
	_link(mask, lane.slice(end), -1, b)
	var along := Vector3.RIGHT * side * 3.5
	var pull := Vector3.FORWARD * 3.0 if yard else along
	var enter := _link(CAR, _arc(lane[begin], lot, along, pull))
	var exit := _link(CAR, _arc(lot, lane[end], -pull if yard else pull, along))
	for track in [enter, exit]:
		track.secondary = true
		track.margin = .04


func _driveway() -> void:
	# The alley opens on the positive-Z kerb. Its flush apron carries the
	# pavement across the entrance, without a crossing of the main street.
	var branch := _at(2)
	var mouth := Vector3(branch.x, .024, 5.4)
	var out := branch + Vector3(-1.15, _crown(1.15, 2.4), 0)
	var incoming := branch + Vector3(1.15, _crown(1.15, 2.4), 0)
	for side: int in [-1, 1]:
		var offset := Vector3(0, _crown(INNER, 3.7), side * INNER)
		var a := 0 if side > 0 else 1
		var b := 1 - a
		var begin := Vector3(16 - side * 8, 0, 0) + offset
		var end := Vector3(16 + side * 8, 0, 0) + offset
		_link(ROAD, [_at(a) + offset, begin], a)
		_link(ROAD, [begin, end])
		_link(ROAD, [end, _at(b) + offset], -1, b)
		var tangent := Vector3.RIGHT * side * 5
		_link(CAR, _arc(begin, out, tangent, Vector3.BACK * 5), -1, 2).margin = .04
		_link(CAR, _arc(incoming, end, Vector3.FORWARD * 5, tangent), 2).margin = .04
		var walk := Vector3(16 + side * 2.74, .03, 5.4)
		var alley := _link(WALK, [branch + Vector3(side * 2.74, .15, 0), walk], 2)
		alley.margin = 0.0
		alley.end_margin = .42
		_link(WALK, [_at(b) + Vector3(0, .15, STREET_WALK), Vector3(16 + side * 6, .13, 5.4), walk], b)
		# Entering the alley crosses a continuous pavement. Give walkers
		# already on the apron the same protection as on a zebra.
		_link(WALK, [walk, mouth]).crossing = true
	var far := Vector3(0, .15, -STREET_WALK)
	_link(WALK, [_at(0) + far, _at(1) + far], 0, 1).margin = STREET_ROOM


func _zebra(d: Vector3, n: Vector3, station: float, width: float, phase: int) -> void:
	var deck := _pavement(width)
	var center := d * station
	var crossing := _link(WALK, [center - n * deck + PAVING, center - n * width + Vector3.UP * .012,
			center + Vector3.UP * .055, center + n * width + Vector3.UP * .012,
			center + n * deck + PAVING], -1, -1, phase)
	crossing.crossing = true
	crossing.margin = ZEBRA_ROOM


func _junction(routes: Array) -> void:
	# Arms are sorted clockwise by junctions.py and fork.py. Terminate each
	# approach at the paint, not at a shared central point. This keeps the
	# turn choice, stop signal and outbound lane independent of the other arms.
	var arms: Array[Dictionary] = []
	for i in _ports.size():
		var d := _out(i)
		var n := d.cross(Vector3.UP)
		var avenue: bool = _ports[i].profile == "avenue"
		var width := 7.23 if avenue else 3.7
		var tangent := Layout.point(routes[i].points[0]).length() - 2
		var stripes := 3.05 if avenue else 2.65
		var crossing := tangent + 1.16 + stripes * .5
		var stop := d * (tangent + 1.16 + stripes + 1.4)
		var phase := -1 if _id == "street_y" else (0 if absf(d.x) > .9 else 1)
		var lanes := [INNER, OUTER] if avenue else [INNER]
		var incoming := PackedVector3Array()
		var outgoing := PackedVector3Array()
		for offset: float in lanes:
			var top := Vector3.UP * _crown(offset, width)
			var enter := top - n * offset
			var exit := top + n * offset
			incoming.append(stop + enter)
			outgoing.append(stop + exit)
			_link(ROAD, [_at(i) + enter, stop + enter], i).secondary = offset == OUTER
			_link(ROAD, [stop + exit, _at(i) + exit], -1, i).secondary = offset == OUTER
		var walk := _pavement(width)
		for side: int in [-1, 1]:
			var edge := n * side * (AVENUE_WALK if avenue else STREET_WALK) + PAVING
			_link(WALK, [_at(i) + edge, d * crossing + n * side * walk + PAVING], i).margin = ZEBRA_ROOM
		_zebra(d, n, crossing, width, 1 - phase if phase >= 0 else -1)
		arms.append({"d": d, "n": n, "t": tangent, "cross": crossing, "walk": walk,
				"phase": phase, "in": incoming, "out": outgoing})
	for i in arms.size():
		var a := arms[i]
		_corner(a, arms[(i + 1) % arms.size()])
		for j in arms.size():
			if i == j:
				continue
			var b := arms[j]
			var right: bool = a.n.dot(b.d) < -.01
			var straight: bool = a.d.dot(b.d) < -.999
			for lane in a.in.size() if straight else 1:
				var from: int = a.in.size() - 1 if right else lane
				var to: int = b.out.size() - 1 if right else mini(lane, b.out.size() - 1)
				var p: Vector3 = a.in[from]
				var q: Vector3 = b.out[to]
				var curve := PackedVector3Array([p, q])
				if _id == "street_y" and a.d.dot(b.d) < -.5:
					# fork.py starts the two shallow fillets 7 m from the
					# centre. The longer branch stays straight to that point.
					# Fitting one curve between unequal stop stations pushes
					# the bus out over the kerb midway through the turn.
					var tangent := minf(a.t, b.t)
					var start: Vector3 = p - a.d * (a.d.dot(p) - tangent)
					var end: Vector3 = q - b.d * (b.d.dot(q) - tangent)
					curve = PackedVector3Array([p])
					curve.append_array(_turn(a.d, b.d, start, end))
					curve.append(q)
				elif not straight:
					curve = _turn(a.d, b.d, p, q)
				var track := _link(ROAD, curve, -1, -1, a.phase)
				track.secondary = from > 0 or to > 0
				track.margin = .14 if straight else .09


static func _turn(in_arm: Vector3, out_arm: Vector3, p: Vector3, q: Vector3) -> PackedVector3Array:
	var u := -in_arm
	var v := out_arm
	var cross := u.cross(v).y
	var length_in := (q - p).cross(v).y / cross
	var length_out := u.cross(q - p).y / cross
	var factor := .55
	if u.dot(v) > .5:
		var angle := u.angle_to(v)
		factor = (4.0 / 3.0) * tan(angle * .25) / tan(angle * .5)
	elif in_arm.dot(out_arm) > .1:
		# The tight pair of branches of the Y surrounds a raised splitter.
		# Stay on the near or far side of the island according to direction.
		factor = .64 if cross < 0 else .77
	return _arc(p, q, u * length_in * factor, v * length_out * factor)


static func _sidewalk(a: Dictionary, s: float, sign_side: int) -> Vector3:
	return a.d * s + a.n * a.walk * sign_side + PAVING


func _corner(a: Dictionary, b: Dictionary) -> void:
	var from := _sidewalk(a, a.cross, 1)
	var to := _sidewalk(b, b.cross, -1)
	# Swing behind the Pacific signal on the incoming side of a street.
	var cabinet: bool = b.phase >= 0 and b.walk < 6.0
	if a.d.dot(b.d) < -.999:
		if cabinet:
			_corner_room(_link(WALK, [from, _sidewalk(b, b.t, -1) - b.n * .30, to]), true)
		else:
			_link(WALK, [from, to]).margin = ZEBRA_ROOM
		return
	var sa: float = a.t
	var sb: float = b.t
	if _id == "street_y":
		sa = minf(a.t, b.t)
		sb = sa
	var p := _sidewalk(a, sa, 1)
	var q := _sidewalk(b, sb, -1)
	if cabinet:
		q -= b.n * .30
	var points := PackedVector3Array([from])
	points.append_array(_turn(a.d, b.d, p, q))
	points.append(to)
	_corner_room(_link(WALK, points), cabinet)


static func _corner_room(track: Dictionary, cabinet: bool) -> void:
	# The mast stands behind the bend, more than two metres away from
	# the crossing. Do not carry its restriction through the whole zebra.
	track.margin = .34 if cabinet else ZEBRA_ROOM
	track.start_margin = ZEBRA_ROOM
	track.end_margin = ZEBRA_ROOM


func _turnaround() -> void:
	var dz := 3.7 + 4.4
	var dx := sqrt(14.2 * 14.2 - dz * dz)
	var angle := atan2(dz, dx)
	var tangent := dx - 6.0
	var crossing := tangent + 2.485
	_zebra(Vector3.LEFT, Vector3.FORWARD, crossing, 3.7, -1)
	var walking := PackedVector3Array()
	var driving := PackedVector3Array()
	for side: int in [1, -1]:
		var edge := Vector3(0, .15, 5.4 * side)
		var node := Vector3.LEFT * crossing + edge
		_link(WALK, [_at(0) + Vector3(0, .15, side * STREET_WALK), node], 0).margin = ZEBRA_ROOM
		var wing := PackedVector3Array([node])
		var lane := PackedVector3Array([_at(0) + Vector3(0, .028, INNER * side)])
		lane.append_array(_arc(Vector3(-10, .028, INNER * side), Vector3(6, .028, 6 * side),
				Vector3.RIGHT * 7, Vector3.RIGHT * 7))
		for j in range(9):
			var theta := lerpf(-PI * .5, -angle, j / 8.0)
			wing.append(Vector3(-tangent + 2.7 * cos(theta), .15, side * (dz + 2.7 * sin(theta))))
		if side > 0:
			for j in range(1, 48):
				var theta := (PI - angle) * (1.0 - j / 24.0)
				wing.append(Vector3(6 + 11.5 * cos(theta), .15, 11.5 * sin(theta)))
				theta = PI * .5 * (1.0 - j / 24.0)
				lane.append(Vector3(6 + 6 * cos(theta), .024, 6 * sin(theta)))
		else:
			wing.reverse()
			lane.reverse()
		walking.append_array(wing)
		driving.append_array(lane)
	_link(WALK, walking).margin = .54
	_link(ROAD, driving, 0, 0).margin = .085


func _slot(p: Vector3) -> int:
	for i in _ports.size():
		if _at(i).distance_squared_to(p) < .001:
			return i
	return -1


static func _lane_at(point: Vector3, direction: Vector3, offset := INNER) -> Vector3:
	return point + direction.cross(Vector3.UP) * offset + Vector3.UP * _crown(offset, 3.7)


func _interchange(movement: Array) -> void:
	# The road generator supplies two through axes followed by ramps, in
	# driving order for one-way slips. Interior points at the same XZ on
	# different decks are never joined. Only explicit merge ends are used.
	var merges := {}
	for index in 2:
		var line := _points(movement[index].points)
		var axis := _horizontal(line[-1] - line[0])
		var cuts := PackedVector3Array()
		for i in line.size():
			var p := line[i]
			merges[p] = axis
			var tee := _id == "stack_interchange" or (_id == "diamond_interchange" and index == 1)
			if tee and i > 0 and i + 1 < line.size():
				cuts.append(p - axis * 7.5)
				cuts.append(p + axis * 7.5)
			else:
				cuts.append(p)
		for side: int in [-1, 1]:
			var d := axis * side
			for i in cuts.size() - 1:
				var a := cuts[i if side > 0 else i + 1]
				var b := cuts[i + 1 if side > 0 else i]
				var start := _slot(a)
				var end := _slot(b)
				var p := _lane_at(a, d)
				var q := _lane_at(b, d)
				_link(ROAD, [p, q], start, end)
				if _id == "trumpet_interchange" and (start >= 0 or end >= 0):
					if start >= 0:
						p = a + d.cross(Vector3.UP) * OUTER + Vector3.UP * _crown(OUTER, 7.23)
					else:
						q = b + d.cross(Vector3.UP) * OUTER + Vector3.UP * _crown(OUTER, 7.23)
					_link(ROAD, _arc(p, q, d * 6, d * 6), start, end).secondary = true
	for i in range(2, movement.size()):
		var axis := _points(movement[i].points)
		_ramp(axis, merges, movement[i].oneway)
		if not movement[i].oneway:
			axis.reverse()
			_ramp(axis, merges, false)


func _ramp(axis: PackedVector3Array, merges: Dictionary, oneway: bool) -> void:
	var ramp := PackedVector3Array()
	var start := _horizontal(axis[1] - axis[0])
	var end := _horizontal(axis[-1] - axis[-2])
	var first: Vector3 = merges[axis[0]]
	var last: Vector3 = merges[axis[-1]]
	var enter := absf(first.dot(start)) < .5
	var exit := absf(last.dot(end)) < .5
	var inbound := first if first.dot(start) > 0 else -first
	var outbound := last if last.dot(end) > 0 else -last
	for i in range(int(enter), axis.size() - int(exit)):
		var p := axis[i]
		if not oneway:
			var d := _horizontal(axis[i + 1] - axis[i - 1])
			ramp.append(_lane_at(p, d))
			continue
		# The first/last part of a slip is a merge: move from the correct
		# through lane onto the auxiliary lane, not across the centre line.
		# Clover loops can return within 12 m of their origin at a different
		# height. A merge applies only to its own half of the ramp.
		var from := 0.0 if enter or i > axis.size() / 2 else 1.0 - smoothstep(0, 16, p.distance_to(axis[0]))
		var to := 0.0 if exit or i <= axis.size() / 2 else 1.0 - smoothstep(0, 16, p.distance_to(axis[-1]))
		var offset := (inbound * from + outbound * to).cross(Vector3.UP) * INNER
		ramp.append(p + offset + Vector3.UP * lerpf(.055, _crown(INNER, 3.7), from + to))
	_link(ROAD, ramp).margin = .11
	for side: int in [-1, 1]:
		if enter:
			var d := first * side
			var p := _lane_at(axis[0] - d * 7.5, d)
			_link(ROAD, _turn(-d, start, p, ramp[0]))
		if exit:
			var d := last * side
			var p := _lane_at(axis[-1] + d * 7.5, d)
			_link(ROAD, _turn(-end, d, ramp[-1], p))
