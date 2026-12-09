extends RefCounted

const Parts := preload("res://scripts/roads/road_parts.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const DrawnScene := preload("res://assets/roads/drawn_road.tscn")
const RoadLights := preload("res://scripts/roads/kit_lighting.gd")
const Ground := preload("res://scripts/roads/portal_ground.gd")
const Foundations := preload("res://scripts/roads/kit_foundations.gd")
const SAVE_VERSION := 2
const PROFILE_NAMES := {"avenue": "4 полосы", "street": "2 полосы", "path": "Проход 4,8 м",
		"park": "Тропа 3,6 м", "street_tunnel": "Тоннель", "avenue_rail_start": "Авеню + рельс",
		"avenue_rail_end": "Авеню + рельс"}

var pieces: Array[Dictionary] = []
var open_ports: Array[Dictionary] = []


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


static func mates(a: Dictionary, b: Dictionary) -> bool:
	return a.get("mate", a.profile) == b.profile and b.get("mate", b.profile) == a.profile


func port_at(piece: int, slot: int) -> Dictionary:
	var record: Dictionary = pieces[piece]
	var port: Dictionary = ports_for(record)[slot]
	return {"piece": piece, "slot": slot, "profile": port.profile, "mate": port.get("mate", port.profile),
			"pose": record.pose * port_transform(port)}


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
	var cells := {}
	var ports: Array[Dictionary] = []
	var used := {}
	for index in pieces.size():
		for slot in ports_for(pieces[index]).size():
			var port := port_at(index, slot)
			var pose: Transform3D = port.pose
			var cell := Vector3i((pose.origin * 32.0).floor())
			var mate := -1
			for x in range(-1, 2):
				for y in range(-1, 2):
					for z in range(-1, 2):
						for j: int in cells.get(cell + Vector3i(x, y, z), []):
							var other: Dictionary = ports[j]
							if used.has(j) or other.piece == index or not mates(other, port):
								continue
							if pose.origin.distance_squared_to(other.pose.origin) < .000025 and pose.basis.x.dot(other.pose.basis.x) < -.99999:
								mate = j
			if mate >= 0:
				used[mate] = true
			else:
				if not cells.has(cell):
					cells[cell] = []
				cells[cell].append(ports.size())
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


static func instantiate_piece(id: String, course: Dictionary = {}, placement_y := 0.0) -> Node3D:
	if id == "drawn":
		var dynamic := DrawnScene.instantiate()
		dynamic.build(course)
		return dynamic
	var packed := load(Parts.PARTS[id].path) as PackedScene
	if not packed:
		return null
	var instance := packed.instantiate() as Node3D
	Foundations.apply(instance, id, placement_y)
	return instance


func scene_root() -> Node3D:
	var root := Node3D.new()
	root.name = "RoadNetwork"
	for i in pieces.size():
		var record := pieces[i]
		var instance := instantiate_piece(record.id, record.get("curve", {}), record.pose.origin.y)
		if not instance:
			root.free()
			return null
		instance.name = "%s_%03d" % [record.id, i + 1]
		instance.transform = record.pose
		root.add_child(instance)
		instance.owner = root
		Foundations.assign_owner(instance, root)
	RoadLights.rebuild(root, pieces, routes_for, root)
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
				(record.curve.profile != "viaduct" and record.pose.origin.y + minf(0, record.curve.end[1]) < -.23))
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
			for section: Array in alignment(record).trench_sections():
				var ring := PackedVector2Array()
				for i in 4:
					var normal: Vector3 = section[4 if i in [0, 3] else 5]
					var p: Vector3 = record.pose * (section[i] + normal * (-.12 if i < 2 else .12))
					ring.append(Vector2(p.x, p.z))
				openings.append(ring)
			continue
		for polygon: Array in Parts.PARTS[record.id].get("cuts", []):
			if is_finite(grade) and record.pose.origin.y - 8.0 >= grade:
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


func load_plan(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return FileAccess.get_open_error()
	var doc: Variant = JSON.parse_string(file.get_as_text())
	if not doc is Dictionary or not _number(doc.get("version")) or (doc.version != 1 and doc.version != SAVE_VERSION) or not doc.get("pieces") is Array:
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
	rebuild_ports()
	return OK


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
