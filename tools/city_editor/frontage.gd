extends RefCounted

## Local middle of the vehicle entrance at the outer edge of the building's apron.
## Z points into the plot. The garage can be off-centre relative to the facade.
const Layout := preload("res://scripts/roads/kit_layout.gd")
const SnapGrid := preload("res://tools/city_editor/snap_grid.gd")
const APRONS := {
	"point_relay_garage": Vector3(-13.31, .045, -17.15),
	"mesa_starter": Vector3(-4.855, .056, -5.35),
	"foxtail_house": Vector3(-3.01, .035, -7.49),
	"hillcourt_apts": Vector3(-1.85, .10, -11.32),
}
const CROWN := .055
const RANGE := 5.0


static func _garage_socket(object: Dictionary, index: int) -> Dictionary:
	var pose: Transform3D = object.pose
	var apron: Vector3 = APRONS[object.id] * object.get("scale", 1.0)
	var center := pose * apron - Vector3.UP * CROWN
	var basis := Basis(-pose.basis.z, Vector3.UP, pose.basis.x)
	return {"profile": "alley", "piece": -1 - index, "slot": 0, "pose": Transform3D(basis, center)}


static func open_ports(doc) -> Array[Dictionary]:
	var ports: Array[Dictionary] = doc.layout.open_ports.duplicate()
	# Garages never connect to each other. Keep road order, then append
	# unmatched entrances in document order without searching them again.
	var garages: Array[Dictionary] = []
	var objects: Array = doc.objects
	for i in objects.size():
		var object: Dictionary = objects[i]
		if not APRONS.has(object.id):
			continue
		var garage := _garage_socket(object, i)
		var connected := false
		for j in ports.size():
			var port := ports[j]
			if port.piece < 0 or port.profile != "alley":
				continue
			var road: Transform3D = port.pose
			if road.origin.distance_to(garage.pose.origin) < .02 and road.basis.x.dot(garage.pose.basis.x) < -.999:
				ports.remove_at(j)
				connected = true
				break
		if not connected:
			garages.append(garage)
	ports.append_array(garages)
	return ports


static func street_index(pieces: Array[Dictionary]) -> SnapGrid:
	var index := SnapGrid.new()
	for piece in pieces:
		var pose: Transform3D = piece.pose
		# Grow in local space exactly as in _nearest_edge. Allow for
		# roundoff across a cell boundary on a rotated street.
		var bounds := pose * Layout.bounds_for(piece).grow(RANGE)
		index.insert(piece, bounds.grow(.01))
	return index


static func align(doc, id: String, cursor: Vector3, factor := 1.0, moving := -1, streets: SnapGrid = null) -> Dictionary:
	if not cursor.is_finite() or doc.catalog.entry(id).get("group") != "architecture":
		return {}
	if APRONS.has(id):
		var distance := RANGE
		var entrance := {}
		for port: Dictionary in doc.layout.open_ports:
			if port.profile != "alley":
				continue
			var pose: Transform3D = port.pose
			var gap := cursor.distance_to(pose.origin)
			if gap >= distance or _occupied(doc.objects, pose.origin, moving):
				continue
			distance = gap
			var basis := Basis(pose.basis.z * -1.0, Vector3.UP, pose.basis.x)
			var position: Vector3 = pose.origin + Vector3.UP * CROWN - basis * (APRONS[id] * factor)
			entrance = {"position": position, "yaw": rad_to_deg(basis.get_euler().y)}
		if not entrance.is_empty():
			return entrance
	var edge := _nearest_edge(streets.near(cursor) if streets else doc.layout.pieces, cursor)
	if edge.is_empty():
		return {}
	var normal: Vector3 = edge.normal
	var bounds: AABB = doc.catalog.bounds(id)
	return {"position": edge.at - normal * bounds.position.z * factor,
			"yaw": rad_to_deg(atan2(normal.x, normal.z))}


static func _occupied(objects: Array[Dictionary], at: Vector3, moving: int) -> bool:
	for i in objects.size():
		if i != moving and APRONS.has(objects[i].id):
			if at.distance_to(_garage_socket(objects[i], i).pose.origin) < .02:
				return true
	return false


## Project onto the actual sidewalk in metres, including curved streets and tapered bays.
static func _nearest_edge(pieces: Array[Dictionary], cursor: Vector3) -> Dictionary:
	var closest := RANGE
	var result := {}
	for piece in pieces:
		var pose: Transform3D = piece.pose
		var local := pose.affine_inverse() * cursor
		if not Layout.bounds_for(piece).grow(RANGE).has_point(local):
			continue
		for route: Dictionary in Layout.routes_for(piece):
			if route.kind not in ["road", "rail_road", "path"]:
				continue
			for i in range(1, route.points.size()):
				var a := Layout.point(route.points[i - 1])
				var b := Layout.point(route.points[i])
				var across := (b - a).cross(Vector3.UP).normalized()
				for side: int in [-1, 1]:
					var widths := Layout.side_widths(route, side)
					var left := float(route.half_width if widths.is_empty() else widths[i - 1])
					var right := float(route.half_width if widths.is_empty() else widths[i])
					var normal: Vector3 = across * side
					var start := a + normal * left + Vector3.UP * .15
					var end := b + normal * right + Vector3.UP * .15
					var at := Geometry3D.get_closest_point_to_segment(local, start, end)
					var distance := at.distance_to(local)
					if distance < closest:
						closest = distance
						result = {"at": pose * at, "normal": pose.basis * normal}
	return result
