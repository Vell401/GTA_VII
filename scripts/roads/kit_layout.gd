extends RefCounted

const Parts := preload("res://scripts/roads/road_parts.gd")
const SAVE_VERSION := 1

var pieces: Array[Dictionary] = []
var open_ports: Array[Dictionary] = []


static func point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


static func local_port(id: String, slot: int) -> Transform3D:
	var port: Dictionary = Parts.PARTS[id].ports[slot]
	return Transform3D(Basis(Vector3.UP, atan2(-float(port.out[1]), float(port.out[0]))), point(port.at))


func port_at(piece: int, slot: int) -> Dictionary:
	var record: Dictionary = pieces[piece]
	return {"piece": piece, "slot": slot, "profile": Parts.PARTS[record.id].ports[slot].profile,
			"pose": record.pose * local_port(record.id, slot)}


static func snap(id: String, slot: int, target: Dictionary) -> Transform3D:
	# Both port X axes point outwards. Face them toward each other at the same datum.
	var local := local_port(id, slot)
	var outward: Vector3 = target.pose.basis.x
	var yaw := atan2(-outward.z, outward.x) + PI - atan2(-local.basis.x.z, local.basis.x.x)
	var basis := Basis(Vector3.UP, yaw)
	return Transform3D(basis, target.pose.origin - basis * local.origin)


func add_piece(id: String, pose: Transform3D) -> int:
	pieces.append({"id": id, "pose": pose})
	rebuild_ports()
	return pieces.size() - 1


func rebuild_ports() -> void:
	# Group nearby unmatched ports so closing a loop consumes both ends.
	var cells := {}
	var ports: Array[Dictionary] = []
	var used := {}
	for index in pieces.size():
		for slot in Parts.PARTS[pieces[index].id].ports.size():
			var port := port_at(index, slot)
			var pose: Transform3D = port.pose
			var cell := Vector3i((pose.origin * 32.0).floor())
			var mate := -1
			for x in range(-1, 2):
				for y in range(-1, 2):
					for z in range(-1, 2):
						for j: int in cells.get(cell + Vector3i(x, y, z), []):
							var other: Dictionary = ports[j]
							if used.has(j) or other.piece == index or other.profile != port.profile:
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


static func instantiate_piece(id: String) -> Node3D:
	var packed := load(Parts.PARTS[id].path) as PackedScene
	if not packed:
		return null
	return packed.instantiate() as Node3D


func scene_root() -> Node3D:
	var root := Node3D.new()
	root.name = "RoadNetwork"
	for i in pieces.size():
		var record := pieces[i]
		var instance := instantiate_piece(record.id)
		if not instance:
			root.free()
			return null
		instance.name = "%s_%03d" % [record.id, i + 1]
		instance.transform = record.pose
		root.add_child(instance)
		instance.owner = root
	return root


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
	if not doc is Dictionary or doc.get("version") != SAVE_VERSION or not doc.get("pieces") is Array:
		return ERR_FILE_CORRUPT
	var restored: Array[Dictionary] = []
	for row: Variant in doc.pieces:
		if not row is Dictionary or not row.get("id") is String or not Parts.PARTS.has(row.id):
			return ERR_INVALID_DATA
		if not row.get("at") is Array or row.at.size() != 3 or not _number(row.get("yaw")):
			return ERR_INVALID_DATA
		for value: Variant in row.at:
			if not _number(value):
				return ERR_INVALID_DATA
		restored.append({"id": row.id, "pose": Transform3D(Basis(Vector3.UP, row.yaw), point(row.at))})
	pieces = restored
	rebuild_ports()
	return OK


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
