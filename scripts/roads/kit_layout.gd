extends RefCounted

const Parts := preload("res://scripts/roads/road_parts.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const DrawnScene := preload("res://assets/roads/drawn_road.tscn")
const RoadLights := preload("res://scripts/roads/kit_lighting.gd")
const FixtureShadows := preload("res://scripts/roads/fixture_shadows.gd")
const StaticShapes := preload("res://scripts/world/static_shapes.gd")
const TrafficSignals := preload("res://scripts/mobility/traffic_signals.gd")
const Ground := preload("res://scripts/roads/portal_ground.gd")
const Foundations := preload("res://scripts/roads/kit_foundations.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const SAVE_VERSION := 3
const PROFILE_NAMES := {"avenue": "4 полосы", "street": "2 полосы", "path": "Проход 4,8 м",
		"park": "Тропа 3,6 м", "street_tunnel": "Тоннель", "avenue_rail_start": "Авеню + рельс",
		"avenue_rail_end": "Авеню + рельс", "alley": "Переулок 6 м", "canal": "Канал 14 м",
		"quay_start": "Набережная 6 м", "quay_end": "Набережная 6 м"}

var pieces: Array[Dictionary] = []
var open_ports: Array[Dictionary] = []
var joints: Array[Vector4i] = []


static func point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


static func local_port(id: String, slot: int) -> Transform3D:
	return port_transform(Parts.PARTS[id].ports[slot])


static func port_transform(port: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-float(port.out[1]), float(port.out[0]))), point(port.at))


static func alignment(record: Dictionary) -> RoadCurve:
	if not record.has("_curve"):
		record._curve = RoadCurve.new(record.curve)
	return record._curve


static func ports_for(record: Dictionary) -> Array:
	return alignment(record).ports() if record.id == "drawn" else Parts.PARTS[record.id].ports


static func bounds_for(record: Dictionary) -> AABB:
	if record.id == "drawn":
		return alignment(record).bounds()
	var limits: Array = Parts.PARTS[record.id].bounds
	var box := AABB(point(limits[0]), point(limits[1]) - point(limits[0]))
	var bottom := Foundations.bottom(record.id, record.pose.origin.y)
	return box.expand(Vector3(box.position.x, bottom, box.position.z)) if is_finite(bottom) else box


static func routes_for(record: Dictionary) -> Array:
	if record.id == "drawn":
		return alignment(record).routes()
	var part: Dictionary = Parts.PARTS[record.id]
	var routes: Array = part.get("routes", [])
	if part.has("lights"):
		routes = routes.duplicate(true)
		for route: Dictionary in routes:
			if route.kind == "tunnel" and not route.has("lights"):
				route.lights = part.lights
	return routes


static func title_for(record: Dictionary) -> String:
	return RoadCurve.TEMPLATES[record.curve.profile][0] + " по точкам" if record.id == "drawn" else Parts.PARTS[record.id].title


static func side_widths(route: Dictionary, side: int) -> Array:
	if side == 1 and route.has("right_widths"):
		return route.right_widths
	return route.get("widths", [])


static func mates(a: Dictionary, b: Dictionary) -> bool:
	return a.get("mate", a.profile) == b.profile and b.get("mate", b.profile) == a.profile


func port_at(piece: int, slot: int) -> Dictionary:
	return _placed_port(piece, slot, ports_for(pieces[piece])[slot])


func _placed_port(piece: int, slot: int, port: Dictionary) -> Dictionary:
	return {"piece": piece, "slot": slot, "profile": port.profile, "mate": port.get("mate", port.profile),
			"pose": pieces[piece].pose * port_transform(port)}


static func snap(id: String, slot: int, target: Dictionary) -> Transform3D:
	# Both port X axes point outwards. Face them toward each other at the same datum.
	var local := local_port(id, slot)
	var outward: Vector3 = target.pose.basis.x
	var yaw := atan2(-outward.z, outward.x) + PI - atan2(-local.basis.x.z, local.basis.x.x)
	var basis := Basis(Vector3.UP, yaw)
	return Transform3D(basis, target.pose.origin - basis * local.origin)


func add_piece(id: String, pose: Transform3D, course: Dictionary = {}) -> int:
	var record := {"id": id, "pose": pose}
	if id == "drawn":
		record.curve = course.duplicate(true)
		record.curve.ground = -pose.origin.y
		if not alignment(record).error.is_empty():
			return -1
	pieces.append(record)
	rebuild_ports()
	return pieces.size() - 1


func rebuild_ports() -> void:
	# Group nearby unmatched ports so closing a loop consumes both ends.
	joints.clear()
	var cells := {}
	var ports: Array[Dictionary] = []
	var used := {}
	const SCALE := 32.0
	const REACH := .005
	# Round the coarse filter outwards. A float32 subtraction can round
	# a separation straddling zero back to 5 mm in the exact test below.
	const MARGIN := Vector3.ONE * (SCALE * (REACH + .00001))
	for index in pieces.size():
		var outlets := ports_for(pieces[index])
		for slot in outlets.size():
			var port := _placed_port(index, slot, outlets[slot])
			var pose: Transform3D = port.pose
			# The 5 mm search radius reaches at most two cells on any
			# axis. Keep the original iteration order when several fit.
			var scaled := pose.origin * SCALE
			var lo := Vector3i((scaled - MARGIN).floor())
			var hi := Vector3i((scaled + MARGIN).floor())
			var mate := -1
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						var key := Vector3i(x, y, z)
						if not cells.has(key):
							continue
						for j: int in cells[key]:
							var other: Dictionary = ports[j]
							if used.has(j) or other.piece == index or not mates(other, port):
								continue
							if pose.origin.distance_squared_to(other.pose.origin) < REACH * REACH and pose.basis.x.dot(other.pose.basis.x) < -.99999:
								mate = j
			if mate >= 0:
				joints.append(Vector4i(ports[mate].piece, ports[mate].slot, index, slot))
				used[mate] = true
			else:
				var cell := Vector3i(scaled.floor())
				cells.get_or_add(cell, []).append(ports.size())
				ports.append(port)
	open_ports.clear()
	for i in ports.size():
		if not used.has(i):
			open_ports.append(ports[i])


func find_open(piece: int, slot: int) -> int:
	for i in open_ports.size():
		if open_ports[i].piece == piece and open_ports[i].slot == slot:
			return i
	return -1


static func _fitting_pose(item: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(item.get("yaw", 0.0))), point(item.at))


func roadside_objects() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for piece in pieces:
		for item: Dictionary in Parts.PARTS.get(piece.id, {}).get("fittings", []):
			result.append({"id": item.id, "pose": piece.pose * _fitting_pose(item)})
	return result


static func valid_station_name(value: Variant) -> bool:
	if not value is String or value.length() > 32 or value.strip_edges().is_empty():
		return false
	return not value.contains("\n") and not value.contains("\r") and not value.contains("\t")


static func instantiate_piece(id: String, course: Dictionary = {}, placement_y := 0.0,
		scenes: Dictionary[String, PackedScene] = {}) -> Node3D:
	if id == "drawn":
		var dynamic := DrawnScene.instantiate()
		dynamic.build(course)
		return dynamic
	var packed := Catalog.scene_template(Parts.PARTS[id].path, scenes)
	if not packed:
		return null
	var instance := packed.instantiate() as Node3D
	Foundations.apply(instance, id, placement_y)
	var fittings: Array = Parts.PARTS[id].get("fittings", [])
	if not fittings.is_empty():
		var catalog := Catalog.new()
		for item: Dictionary in fittings:
			var prop := catalog.instantiate_object(item.id, false, scenes)
			if not prop:
				push_error("Missing roadside object %s on %s" % [item.id, id])
				instance.free()
				return null
			prop.name = "%s_%d" % [item.id, instance.get_child_count()]
			prop.transform = _fitting_pose(item)
			instance.add_child(prop)
	return instance


static func has_shoulder(record: Dictionary) -> bool:
	var id: String = alignment(record).template_id if record.id == "drawn" else record.id
	return Parts.PARTS[id].get("shoulder", false)


func rebuild_fixtures(parent: Node3D, scene_owner: Node = null) -> void:
	RoadLights.rebuild(parent, pieces, routes_for, scene_owner)
	TrafficSignals.rebuild(parent, pieces, scene_owner)
	var shadows: FixtureShadows
	var large_live := not scene_owner and pieces.size() >= Catalog.Streetscape.LARGE_PLAN
	if large_live:
		shadows = FixtureShadows.for_network(parent.get_node("RoadLighting"))
	# The island camera sees several kilometres of road. Beyond this range
	# the shafts are subpixel. Keep the lenses' markers, light pools, phase
	# controllers and static bodies alive independently of the visible meshes.
	for path in ["RoadLighting/Fixtures", "TrafficSignals"]:
		var fixtures := parent.get_node_or_null(path)
		if fixtures:
			if large_live:
				StaticShapes.compact(fixtures)
			for mesh: MeshInstance3D in fixtures.find_children("*", "MeshInstance3D", true, false):
				mesh.visibility_range_end = 480.0
				mesh.visibility_range_end_margin = 32.0
				if shadows:
					shadows.attach(mesh)
	_rebuild_transitions(parent, scene_owner)


## Only a change of profile needs a descent. Repeated mountain and viaduct
## tiles, including the tiles inside a drawn bend, keep a continuous shoulder.
func _rebuild_transitions(parent: Node3D, scene_owner: Node) -> void:
	var previous := parent.get_node_or_null("ShoulderTransitions")
	if previous:
		previous.free()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var empty := true
	for pair in joints:
		var first := has_shoulder(pieces[pair.x])
		if first == has_shoulder(pieces[pair.z]):
			continue
		var index := pair.x if first else pair.z
		var slot := pair.y if first else pair.w
		var port := port_at(index, slot)
		if port.profile not in ["street", "avenue"]:
			continue
		var widths: Vector2 = Parts.PROFILES[port.profile]
		_add_transition(surface, pieces[index], slot, port.pose, widths)
		empty = false
	if empty:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("55595a")
	mat.roughness = .95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	surface.generate_normals()
	var transition := MeshInstance3D.new()
	transition.name = "ShoulderTransitions"
	transition.mesh = surface.commit()
	parent.add_child(transition)
	transition.owner = scene_owner
	var body := StaticBody3D.new()
	transition.add_child(body)
	body.owner = scene_owner
	var collider := CollisionShape3D.new()
	var shape := transition.mesh.create_trimesh_shape()
	shape.backface_collision = true
	collider.shape = shape
	body.add_child(collider)
	collider.owner = scene_owner


static func _add_transition(surface: SurfaceTool, record: Dictionary, slot: int,
		pose: Transform3D, widths: Vector2) -> void:
	var previous := PackedVector3Array()
	for i in 7:
		var distance := i * .4
		var frame := pose.translated_local(Vector3.LEFT * distance)
		if record.id == "drawn":
			var curve := alignment(record)
			frame = record.pose * curve.frame_at(distance if slot == 0 else curve.length - distance)
			if slot == 0:
				frame = frame.rotated_local(Vector3.UP, PI)
		var height := .15 * (1.0 - distance / 2.4)
		var row := PackedVector3Array()
		for side in [-1, 1]:
			for pt in [Vector2(widths.x, -.01), Vector2(widths.x, height * .095 / .15),
					Vector2(widths.x + .055, height), Vector2(widths.y, height), Vector2(widths.y, -.01)]:
				row.append(frame * Vector3(0, pt.y, side * pt.x))
		if i > 0:
			for k in [0, 1, 2, 3, 5, 6, 7, 8]:
				var a: int = k if k < 5 else k + 1
				var b: int = k + 1 if k < 5 else k
				for v in [previous[a], row[a], row[b], previous[a], row[b], previous[b]]:
					surface.add_vertex(v)
		previous = row


func scene_root(scenes: Dictionary[String, PackedScene] = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "RoadNetwork"
	for i in pieces.size():
		var record := pieces[i]
		var instance := instantiate_piece(record.id, record.get("curve", {}), record.pose.origin.y, scenes)
		if not instance:
			root.free()
			return null
		instance.name = "%s_%03d" % [record.id, i + 1]
		instance.transform = record.pose
		root.add_child(instance)
		instance.owner = root
		Foundations.assign_owner(instance, root)
		if Parts.PARTS.get(record.id, {}).has("fittings"):
			Catalog.assign_owners(instance, root)
	rebuild_fixtures(root, root)
	var openings := ground_openings()
	if not openings.is_empty():
		root.set_meta("terrain_cutouts_xz", openings)
	var underground := subsurface_routes()
	if not underground.is_empty():
		root.set_meta("subsurface_routes", underground)
	if not openings.is_empty() or not underground.is_empty():
		root.add_to_group(&"road_terrain_network", true)
	return root


func subsurface_routes() -> Array:
	var result := []
	for record in pieces:
		var buried_curve: bool = record.id == "drawn" and (record.curve.profile == "tunnel" or
				(record.curve.profile not in ["viaduct", "canal"] and record.pose.origin.y + minf(0, record.curve.end[1]) < -.23))
		if not str(record.id).begins_with("street_tunnel_") and not buried_curve:
			continue
		for route: Dictionary in routes_for(record):
			var points := PackedVector3Array()
			for xyz: Array in route.points:
				points.append(record.pose * point(xyz))
			result.append({"points": points, "half_width": route.half_width, "enclosed": route.kind == "tunnel"})
	return result


func ground_openings(grade: float = NAN) -> Array:
	var openings := []
	for record in pieces:
		if record.id == "drawn":
			var curve := alignment(record)
			if curve.profile == "canal":
				openings.append_array(curve.channel_cuts(record.pose))
				continue
			for section: Array in curve.trench_sections():
				var ring := PackedVector2Array()
				for i in 4:
					var normal: Vector3 = section[4 if i in [0, 3] else 5]
					var p: Vector3 = record.pose * (section[i] + normal * (-.12 if i < 2 else .12))
					ring.append(Vector2(p.x, p.z))
				openings.append(ring)
			continue
		for polygon: Array in Parts.PARTS[record.id].get("cuts", []):
			var bottom := float(Parts.PARTS[record.id].bounds[0][1])
			if is_finite(grade) and record.pose.origin.y + bottom >= grade:
				continue
			var outline := PackedVector2Array()
			for v: Array in polygon:
				var world: Vector3 = record.pose * Vector3(v[0], 0, v[1])
				outline.append(Vector2(world.x, world.z))
			openings.append(outline)
	if is_finite(grade):
		for route: Dictionary in subsurface_routes():
			openings.append_array(Ground.corridor(route, Transform3D.IDENTITY, func(_x: float, _z: float) -> float: return grade))
	return openings


func export_scene(path: String) -> Error:
	if pieces.is_empty():
		return ERR_INVALID_DATA
	var root := scene_root()
	if not root:
		return ERR_CANT_CREATE
	var packed := PackedScene.new()
	var error := packed.pack(root)
	root.free()
	if error != OK:
		return error
	return ResourceSaver.save(packed, path)


func save_plan(path: String) -> Error:
	var entries := []
	for record in pieces:
		var pose: Transform3D = record.pose
		entries.append({"id": record.id, "at": [pose.origin.x, pose.origin.y, pose.origin.z],
				"yaw": atan2(-pose.basis.x.z, pose.basis.x.x)})
		if record.id == "drawn":
			entries[-1].curve = record.curve
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version": SAVE_VERSION, "pieces": entries}, "\t", false, true))
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp_path, path)
	if error != OK:
		DirAccess.remove_absolute(temp_path)
	return error


## Keep every old socket in place, including the free ones. Editable tangents
## fill the shorter arms without moving buildings, neighbouring roads or loops.
func upgrade_plan(version: int) -> void:
	if version >= 3:
		return
	for index in pieces.size():
		var part: Dictionary = Parts.PARTS.get(pieces[index].id, {})
		var lengths: Array = part.get("legacy_extensions", [])
		for slot in lengths.size():
			var run := float(lengths[slot])
			if run <= 0.0:
				continue
			var port: Dictionary = part.ports[slot]
			var pose: Transform3D = pieces[index].pose * port_transform(port)
			var profile: String = "viaduct" if port.profile == "street" and port.at[1] > 0 else port.profile
			pieces.append({"id": "drawn", "pose": pose, "curve": {"profile": profile,
					"a": [run / 3.0, 0], "b": [run * 2.0 / 3.0, 0], "end": [run, 0, 0],
					"ground": -pose.origin.y}})


static func supports_version(value: Variant) -> bool:
	return _number(value) and (value == 1 or value == 2 or value == SAVE_VERSION)


func load_plan(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return FileAccess.get_open_error()
	var doc: Variant = JSON.parse_string(file.get_as_text())
	if not doc is Dictionary or not supports_version(doc.get("version")) or not doc.get("pieces") is Array:
		return ERR_FILE_CORRUPT
	var restored: Array[Dictionary] = []
	for row: Variant in doc.pieces:
		if not row is Dictionary or not row.get("id") is String or (row.id != "drawn" and not Parts.PARTS.has(row.id)):
			return ERR_INVALID_DATA
		if not row.get("at") is Array or row.at.size() != 3 or not _number(row.get("yaw")):
			return ERR_INVALID_DATA
		for value: Variant in row.at:
			if not _number(value):
				return ERR_INVALID_DATA
		var record := {"id": row.id, "pose": Transform3D(Basis(Vector3.UP, row.yaw), point(row.at))}
		if row.id == "drawn":
			if not row.get("curve") is Dictionary:
				return ERR_INVALID_DATA
			record.curve = row.curve
			record.curve.ground = -float(row.at[1])
			if not alignment(record).error.is_empty():
				return ERR_INVALID_DATA
		restored.append(record)
	pieces = restored
	upgrade_plan(int(doc.version))
	rebuild_ports()
	return OK


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
