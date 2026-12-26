extends RefCounted

## Survey the private play copy once, in metres. +X is east and -Z is north.
## No references to scene nodes are needed after leaving a transport district.
const Document := preload("res://tools/city_editor/document.gd")
const Layout := Document.Layout
const Catalog := Document.Catalog
const Section := preload("res://scripts/mobility/route_sections.gd")
const Ports := preload("res://scripts/game/transit/ports.gd")
const Styles := Document.Paving.Styles
enum Layer { ISLAND, WATER, PAVING, PARK, PATH, RUNWAY, ROOF, TUNNEL, ROAD, BRIDGE, RAIL }


class Feature:
	var points: PackedVector2Array
	var width: float # Zero for a filled polygon.
	var bounds: Rect2
	var label: String

	func _init(path: PackedVector2Array, metres: float, caption: String) -> void:
		points = path
		width = metres
		label = caption
		bounds = Rect2(path[0], Vector2.ZERO)
		for p in path:
			bounds = bounds.expand(p)
		bounds = bounds.grow(width * .5)


var title: String
var home: Vector2
var bounds: Rect2
var streets: Rect2
var ocean := false
var layers: Array[Array] = []
var stations: Dictionary[Vector2, String] = {}
var districts: Dictionary[Vector2, String] = {}


func _init(caption: String, start: Vector3) -> void:
	title = caption
	home = xz(start)
	bounds = Rect2(home, Vector2.ZERO)
	streets = bounds
	for i in Layer.size():
		layers.append([])


static func xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _project(pose: Transform3D, points: PackedVector3Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for p in points:
		line.append(xz(pose * p))
	return line


func _add(layer: Layer, points: PackedVector2Array, width := 0.0, label := "") -> void:
	var shape := Feature.new(points, width, label)
	layers[layer].append(shape)
	bounds = bounds.merge(shape.bounds)
	if layer not in [Layer.ISLAND, Layer.WATER, Layer.ROOF]:
		streets = streets.merge(shape.bounds)


func _footprint(layer: Layer, pose: Transform3D, box: AABB, label := "") -> void:
	if box.size.x > 0.0 and box.size.z > 0.0:
		_add(layer, _project(pose, [box.position, box.position + Vector3.RIGHT * box.size.x,
				box.end, box.position + Vector3.BACK * box.size.z]), 0.0, label)


func collect_plan(plan: Document) -> void:
	for row in plan.terrain:
		if row.op == "island":
			ocean = true
			var outline := PackedVector2Array()
			for pair: Array in row.points:
				outline.append(Vector2(pair[0], pair[1]))
			_add(Layer.ISLAND, outline)
	for row: Dictionary in plan.presentation.get("districts", []):
		var at := Vector2(row.at[0], row.at[1])
		districts[at] = row.name
		bounds = bounds.expand(at)
	for pose in plan.harbor_poses():
		var ring := PackedVector2Array()
		for p: Vector2 in Catalog.HarborProfile.SHORE:
			ring.append(xz(pose * Vector3(p.x, 0, p.y)))
		_add(Layer.WATER, ring)
	for row in plan.surfaces:
		var ring := _project(row.pose, row.ring)
		if row.id == Styles.TRAIL:
			_add(Layer.PATH, ring, row.width)
		else:
			_add(Layer.PARK if Styles.is_lawn(row.id) else Layer.PAVING, ring)
	for i in plan.objects.size():
		var row := plan.objects[i]
		var entry := plan.catalog.entry(row.id)
		var pose := Document._render_pose(row)
		if entry.get("group") == "architecture" or row.id == Catalog.ESTATE_ID:
			_footprint(Layer.ROOF, pose, plan.local_bounds("object", i), entry.name)
		elif row.id == Catalog.AIRFIELD_ID:
			_juniper_field(pose)
		elif row.id in Catalog.LOTS or row.id in Catalog.WOODEN_PIERS or row.id == Catalog.BATHHOUSE_BASE_ID:
			var layer := Layer.PARK if row.id == Catalog.LAWN_ID else Layer.PAVING
			_footprint(layer, pose, plan.local_bounds("object", i))
	for piece in plan.layout.pieces:
		_section(piece)
	for row in plan.routes:
		if row.has("guideway"):
			var route := Document.RouteNetwork.new().resolve(row)
			if route.ok:
				_add(Layer.RAIL, _project(Transform3D.IDENTITY, route.points), 3.0)
				for i in row.points.size():
					stations[xz(Layout.point(row.points[i]))] = row.guideway.names[i]


func _juniper_field(pose: Transform3D) -> void:
	# Runway markings use two short edges at the thresholds. Exclude both
	# overruns and the parallel taxiway from the declared take-off length.
	const Field := preload("res://locations/luma_bay/airfield/juniper_airfield.gd")
	var length := roundi(1220 * pose.basis.x.length())
	_add(Layer.RUNWAY, _project(pose, [
			Vector3(-610, 0, Field.STRIP - 15), Vector3(-610, 0, Field.STRIP + 15),
			Vector3(610, 0, Field.STRIP + 15), Vector3(610, 0, Field.STRIP - 15)]),
			0.0, "ВПП 09/27 · %d м" % length)
	_footprint(Layer.PAVING, pose, AABB(Vector3(-612, 0, -106), Vector3(1224, 0, 32)))
	_footprint(Layer.PAVING, pose, AABB(Vector3(-507, 0, -74), Vector3(1014, 0, 18)))
	_footprint(Layer.ROAD, pose, AABB(Vector3(-585, 0, Field.TAXI - 9), Vector3(1170, 0, 18)))
	for x in [-576, -192, 192, 576]:
		_footprint(Layer.ROAD, pose, AABB(Vector3(x - 8, 0, Field.TAXI), Vector3(16, 0, Field.STRIP - Field.TAXI)))


static func _route(pose: Transform3D, points: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for point: Array in points:
		line.append(xz(pose * Layout.point(point)))
	return line


func _section(piece: Dictionary) -> void:
	var pose: Transform3D = piece.pose
	var id: String = piece.id
	var part: Dictionary = Layout.Parts.PARTS.get(id, {})
	var curve := Layout.alignment(piece) if id == "drawn" else null
	if part.has("movement"):
		# The lighting survey omits merges. Use the traffic axes on interchanges.
		for i in part.movement.size():
			var road: Dictionary = part.movement[i]
			_add(Layer.BRIDGE if i == 1 else Layer.ROAD, _route(pose, road.points), 2 * road.half_width)
		return
	if id == "northspan_crossing":
		var bridge := PackedVector2Array()
		for frame in Section._northspan():
			bridge.append(xz(pose * frame.origin))
		_add(Layer.BRIDGE, bridge, 2 * Section.AVENUE.x)
		return
	if id.begins_with("avenue_monorail_") or (curve and curve.profile == "rail"):
		_rail(piece)
	if curve and curve.profile == "canal":
		var channel := PackedVector2Array()
		var steps := ceili(curve.length / 2.0)
		for i in range(steps + 1):
			channel.append(xz(pose * curve.frame_at(curve.length * i / steps).origin))
		_add(Layer.WATER, channel, 2 * Document.Shoreline.CHANNEL_HALF)
	elif part.has("sea_edge") or id in ["canal_bridge", "canal_32"]:
		for cut: Array in part.cuts:
			var water := PackedVector2Array()
			for pair: Array in cut:
				water.append(xz(pose * Vector3(pair[0], 0, pair[1])))
			_add(Layer.WATER, water)
	# Junction survey lines stop at the crossing. Join each arm to its hub.
	var junction := id.ends_with("_cross") or id.ends_with("_t") or id.ends_with("_y") or id == "park_fork"
	for route: Dictionary in Layout.routes_for(piece):
		var line := _route(pose, route.points)
		if junction:
			line[0] = xz(pose.origin)
		var half: float = route.half_width
		if route.kind in ["park", "path"]:
			_add(Layer.PATH, line, 2.0 * half)
			continue
		var deck := Layer.TUNNEL if route.kind == "tunnel" else (
				Layer.BRIDGE if route.kind == "viaduct" else Layer.ROAD)
		# Profile vectors are single precision, survey widths double precision.
		var lane := Section.AVENUE.x if is_equal_approx(half, Section.AVENUE.y) else (
				Section.STREET.x if is_equal_approx(half, Section.STREET.y) else Layout.Parts.PROFILES.alley.x)
		_add(deck, line, lane * 2.0)
	if id.ends_with("_driveway_32"):
		var exit := Layout.point(part.ports[2].at)
		_add(Layer.ROAD, _project(pose, [Vector3(exit.x, 0, 0), exit]), 2 * Layout.Parts.PROFILES.alley.x)
	if id in ["street_turnaround", "marina_32"]:
		for track in Section.new(piece).tracks:
			if id == "marina_32":
				_add(Layer.PATH, _project(pose, track.points), 1.8)
			elif track.mask & Section.CAR:
				_add(Layer.ROAD, _project(pose, track.points), 6.0)


func _rail(piece: Dictionary) -> void:
	# The paired samples share chainage, including reversed curves and spans.
	var inner := PackedVector3Array()
	for track in Section.new(piece).tracks:
		if track.mask != Section.RAIL:
			continue
		if inner.is_empty():
			inner = track.points
			continue
		var rail := PackedVector2Array()
		var outer: PackedVector3Array = track.points
		for i in outer.size():
			var j := roundi(float(i) * (inner.size() - 1) / (outer.size() - 1))
			var at := outer[i].lerp(inner[-1 - j], .5)
			rail.append(xz(piece.pose * at))
		_add(Layer.RAIL, rail, 3.0)
		if track.has("platform"):
			stations[rail[track.platform]] = piece.get("station_name", "Ocean Line")


func collect_port(port: Ports, catalog: Catalog) -> void:
	# The standalone port has no Document. Its slabs, pier modules and buildings
	# are placed directly under Ports. Only inspect their poses and local AABBs.
	ocean = true
	title = "Бухта Juniper"
	for node in port.get_children():
		if node is Ports.Line.Train:
			title = "Ocean Line"
			var rail := PackedVector2Array()
			for i in Ports.Line.Train.STOPS.size():
				var at := Vector2(Ports.Line.TRACK_X, -Ports.Line.Train.STOPS[i])
				stations[at] = Ports.Line.STATIONS[i].substr(5).capitalize()
				rail.append(at)
			_add(Layer.RAIL, rail, 3.0)
		elif node is MeshInstance3D and node.mesh is BoxMesh:
			var mat := node.mesh.material as ShaderMaterial
			var asphalt := mat and (mat == Styles.material_for("asphalt") or
					(mat.shader and mat.shader.resource_path.ends_with("/road_wear.gdshader")))
			var slab := node.get_aabb() as AABB
			if asphalt and is_equal_approx(slab.size.z, Ports.Airfield.RUNWAY_LENGTH):
				title = "Аэродром Juniper"
				_footprint(Layer.RUNWAY, node.transform, slab, "ВПП · %d м" % roundi(slab.size.z))
			else:
				_footprint(Layer.ROAD if asphalt else Layer.PAVING, node.transform, slab)
		elif node.scene_file_path.ends_with("/berth.tscn"):
			_footprint(Layer.PAVING, node.transform, catalog.bounds(Catalog.BERTH_ID, node))
		elif node.scene_file_path.begins_with("res://assets/architecture/"):
			var id := node.scene_file_path.get_file().get_basename()
			_footprint(Layer.ROOF, node.transform, catalog.bounds(id, node), catalog.entry(id).name)
