extends RefCounted

signal changed
signal selection_changed
signal history_changed

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Starter := preload("res://tools/city_editor/starter_block.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")
const FORMAT := "luma-bay-city"
const VERSION := 2
const MIN_SCALE := .05
const MAX_SCALE := 100.0

var layout := Layout.new()
var catalog := Catalog.new()
var objects: Array[Dictionary] = []
var surfaces: Array[Dictionary] = []
var selection: Dictionary = {}
var title := "Без названия"
var file_path := ""
var load_problem := ""
var presentation: Dictionary = {}
var road_revision := 0
var dirty: bool:
	get: return _cursor != _saved_cursor

var _stage: Node3D
var _content: Node3D
var _road_nodes: Array[Node3D] = []
var _object_nodes: Array[Node3D] = []
var _surface_nodes: Array[Node3D] = []
var _history: Array[Dictionary] = []
var _cursor := 0
var _saved_cursor := 0


func bind_stage(stage: Node3D) -> Error:
	var roads: Array[Node3D] = []
	var props: Array[Node3D] = []
	var patches: Array[Node3D] = []
	var content: Node3D
	if stage != null:
		content = _build_content(layout, objects, surfaces, roads, props, patches)
		if not content:
			return ERR_CANT_CREATE
	_swap_content(stage, content, roads, props, patches)
	return OK


func new_starter() -> Error:
	var roads := Layout.new()
	var props: Array[Dictionary] = []
	Starter.build(roads, props)
	return _replace(roads, props, Starter.TITLE, "", false)


func new_empty() -> Error:
	return _replace(Layout.new(), [], "Без названия", "", false)


func _replace(roads: Layout, props: Array[Dictionary], new_title: String,
		path: String, imported: bool, view: Dictionary = {}, paving: Array[Dictionary] = []) -> Error:
	var road_nodes: Array[Node3D] = []
	var object_nodes: Array[Node3D] = []
	var surface_nodes: Array[Node3D] = []
	var content: Node3D
	if is_instance_valid(_stage):
		content = _build_content(roads, props, paving, road_nodes, object_nodes, surface_nodes)
		if not content:
			return ERR_CANT_CREATE
	# Keep the Layout instance stable for subscribed road tools.
	layout.pieces = roads.pieces
	layout.open_ports = roads.open_ports
	objects = props
	surfaces = paving
	road_revision += 1
	selection = {}
	_history.clear()
	_cursor = 0
	_saved_cursor = -1 if imported else 0
	file_path = path
	title = new_title
	presentation = view
	if is_instance_valid(_stage):
		_swap_content(_stage, content, road_nodes, object_nodes, surface_nodes)
	changed.emit()
	selection_changed.emit()
	history_changed.emit()
	return OK


func _build_content(roads: Layout, props: Array[Dictionary], paving: Array[Dictionary],
		road_nodes: Array[Node3D], object_nodes: Array[Node3D], surface_nodes: Array[Node3D]) -> Node3D:
	var content := Node3D.new()
	content.name = "EditableCity"
	for i in roads.pieces.size():
		var instance := _instantiate("road", i, roads.pieces[i])
		if not instance:
			content.free()
			return null
		content.add_child(instance)
		road_nodes.append(instance)
	for i in props.size():
		var instance := _instantiate("object", i, props[i])
		if not instance:
			content.free()
			return null
		content.add_child(instance)
		object_nodes.append(instance)
	for i in paving.size():
		var instance := _instantiate("surface", i, paving[i])
		content.add_child(instance)
		surface_nodes.append(instance)
	Layout.RoadLights.rebuild(content, roads.pieces, Layout.routes_for)
	return content


func _swap_content(stage: Node3D, content: Node3D, roads: Array[Node3D], props: Array[Node3D], patches: Array[Node3D]) -> void:
	if is_instance_valid(_content):
		_content.free()
	_stage = stage
	_content = content
	_road_nodes = roads
	_object_nodes = props
	_surface_nodes = patches
	if content:
		stage.add_child(content)


func _instantiate(kind: String, index: int, record: Dictionary) -> Node3D:
	var instance: Node3D
	if kind == "road":
		instance = Layout.instantiate_piece(record.id, record.get("curve", {}), record.pose.origin.y)
	elif kind == "surface":
		instance = Paving.build(record)
	else:
		instance = catalog.instantiate_object(record.id, true)
	if instance:
		instance.name = _node_name(kind, record.id, index)
		instance.set_meta(&"editor_kind", kind)
		instance.set_meta(&"editor_index", index)
		instance.transform = _render_pose(record)
	return instance


static func _node_name(kind: String, id: String, index: int) -> String:
	return "%s_%s_%03d" % [kind, id.replace("/", "_"), index + 1]


static func _render_pose(record: Dictionary) -> Transform3D:
	var pose: Transform3D = record.pose
	return pose.scaled_local(Vector3.ONE * float(record.get("scale", 1.0)))


func harbor_poses() -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for row in objects:
		if row.id == Catalog.WATER_ID:
			poses.append(_render_pose(row))
	return poses


func _rows(kind: String) -> Array[Dictionary]:
	if kind == "surface": return surfaces
	return layout.pieces if kind == "road" else objects


func _nodes(kind: String) -> Array[Node3D]:
	if kind == "surface": return _surface_nodes
	return _road_nodes if kind == "road" else _object_nodes


func _exists(kind: String, index: int) -> bool:
	return kind in ["road", "object", "surface"] and index >= 0 and index < _rows(kind).size()


func node_for(kind: String, index: int) -> Node3D:
	if not is_instance_valid(_content) or not _exists(kind, index):
		return null
	return _nodes(kind)[index]


func identify_node(node: Node) -> Dictionary:
	if not is_instance_valid(node) or not is_instance_valid(_content) or not _content.is_ancestor_of(node):
		return {}
	while node != _content:
		if node.has_meta(&"editor_kind"):
			return {"kind": node.get_meta(&"editor_kind"), "index": node.get_meta(&"editor_index")}
		if node.has_meta(&"road_piece"):
			return {"kind": "road", "index": node.get_meta(&"road_piece")}
		node = node.get_parent()
	return {}


func local_bounds(kind: String, index: int) -> AABB:
	if not _exists(kind, index):
		return AABB()
	var row := _rows(kind)[index]
	if kind == "object":
		return catalog.bounds(row.id, node_for(kind, index))
	if kind == "surface":
		return row.bounds
	return Layout.bounds_for(row)


func bounds_for(kind: String, index: int) -> AABB:
	if not _exists(kind, index):
		return AABB()
	return _render_pose(_rows(kind)[index]) * local_bounds(kind, index)


func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in layout.pieces.size():
		result.append(entry("road", i))
	for i in objects.size():
		result.append(entry("object", i))
	for i in surfaces.size():
		result.append(entry("surface", i))
	return result


func entry(kind: String, index: int) -> Dictionary:
	if not _exists(kind, index):
		return {}
	var record := _rows(kind)[index]
	var model := catalog.entry(record.id)
	if kind == "surface":
		model = {"name": Paving.Styles.STYLES[record.id].name, "group": "surface", "category": "Покрытия", "subcategory": "Покрытия"}
	var pose: Transform3D = record.pose
	return {"kind": kind, "index": index, "id": record.id,
			"name": Layout.title_for(record) if kind == "road" else model.name,
			"group": model.get("group", "road"), "category": model.get("category", "Дороги"),
			"subcategory": model.get("subcategory", "Дороги по точкам"),
			"position": pose.origin, "yaw": rad_to_deg(_yaw(pose)), "scale_num": float(record.get("scale", 1.0))}


func select(kind: String, index: int) -> bool:
	if not _exists(kind, index):
		return false
	var picked := {"kind": kind, "index": index}
	if picked != selection:
		selection = picked
		selection_changed.emit()
	return true


func clear_selection() -> void:
	if not selection.is_empty():
		selection = {}
		selection_changed.emit()


func add_road(id: String, position: Vector3, yaw_degrees := 0.0) -> int:
	if not position.is_finite() or not is_finite(yaw_degrees):
		return -1
	return add_road_pose(id, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), position))


func add_road_pose(id: String, pose: Transform3D, course: Dictionary = {}) -> int:
	if not pose.is_finite() or not pose.basis.is_equal_approx(Basis(Vector3.UP, _yaw(pose))):
		return -1
	var row := {"id": id, "pose": pose}
	if id == "drawn":
		row.curve = course.duplicate(true)
		row.curve.ground = -pose.origin.y
		if not Layout.alignment(row).error.is_empty():
			return -1
	elif not Layout.Parts.PARTS.has(id):
		return -1
	return _append("road", row)


func add_object(id: String, position: Vector3, yaw_degrees := 0.0) -> int:
	if catalog.entry(id).get("kind") != "object" or not position.is_finite() or not is_finite(yaw_degrees):
		return -1
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), position)
	return _append("object", {"id": id, "pose": pose})


## Same compact world-coordinate description as an item in the plan's surfaces array.
func add_surface(spec: Dictionary) -> int:
	var row := Paving.decode(spec)
	return -1 if row.is_empty() else _append("surface", row)


func put_surface(row: Dictionary, index := -1) -> bool:
	if row.is_empty():
		return false
	if index == -1:
		return _append("surface", row) >= 0
	return _exists("surface", index) and _commit("surface", index, surfaces[index], row, selection)


func set_surface_style(index: int, style: String) -> bool:
	if not _exists("surface", index) or not Paving.Styles.STYLES.has(style):
		return false
	var old := surfaces[index]
	if old.id == style: return true
	var updated := old.duplicate()
	updated.id = style
	return _commit("surface", index, old, updated, selection)


func _append(kind: String, row: Dictionary) -> int:
	var index := _rows(kind).size()
	var chosen := {"kind": kind, "index": index}
	return index if _commit(kind, index, {}, row, chosen) else -1


func set_transform(kind: String, index: int, position: Vector3, yaw_degrees: float) -> bool:
	if not _exists(kind, index) or not position.is_finite() or not is_finite(yaw_degrees):
		return false
	var old := _rows(kind)[index]
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), position)
	if pose.is_equal_approx(old.pose):
		return true
	return _commit(kind, index, old, _transformed(old, pose), selection)


func _transformed(row: Dictionary, pose: Transform3D) -> Dictionary:
	var updated := row.duplicate()
	updated.pose = pose
	if row.id == "drawn" and not is_equal_approx(-pose.origin.y, row.curve.ground):
		updated.erase("_curve")
		updated.erase("_placement_geometry")
		updated.curve = row.curve.duplicate(true)
		updated.curve.ground = -pose.origin.y
	return updated


func set_object_scale(index: int, value: float) -> bool:
	if not _exists("object", index) or not is_finite(value) or value < MIN_SCALE or value > MAX_SCALE:
		return false
	var old := objects[index]
	if is_equal_approx(old.get("scale", 1.0), value):
		return true
	var updated := old.duplicate()
	updated.scale = value
	return _commit("object", index, old, updated, selection)


func duplicate_selection(offset := Vector3(2, 0, 2)) -> bool:
	if selection.is_empty() or not offset.is_finite():
		return false
	var row := _rows(selection.kind)[selection.index]
	var pose: Transform3D = row.pose
	pose.origin += offset
	if not pose.is_finite():
		return false
	return _append(selection.kind, _transformed(row, pose)) >= 0


func remove(kind: String, index: int) -> bool:
	if not _exists(kind, index):
		return false
	var chosen := selection.duplicate()
	if chosen.get("kind") == kind:
		if chosen.index == index:
			chosen = {}
		elif chosen.index > index:
			chosen.index -= 1
	return _commit(kind, index, _rows(kind)[index], {}, chosen)


func _commit(kind: String, index: int, before: Dictionary, after: Dictionary, chosen: Dictionary) -> bool:
	var edit := {"kind": kind, "index": index, "before": before, "after": after,
			"previous_selection": selection, "selection": chosen}
	if not _apply(edit, true):
		return false
	if _cursor < _history.size():
		if _saved_cursor > _cursor:
			_saved_cursor = -1
		_history.resize(_cursor)
	_history.append(edit)
	_cursor += 1
	_notify_edit(edit.previous_selection)
	return true


func can_undo() -> bool:
	return _cursor > 0


func can_redo() -> bool:
	return _cursor < _history.size()


func undo() -> bool:
	if not can_undo():
		return false
	var previous := selection
	if not _apply(_history[_cursor - 1], false):
		return false
	_cursor -= 1
	_notify_edit(previous)
	return true


func redo() -> bool:
	if not can_redo():
		return false
	var previous := selection
	if not _apply(_history[_cursor], true):
		return false
	_cursor += 1
	_notify_edit(previous)
	return true


func _notify_edit(previous: Dictionary) -> void:
	changed.emit()
	if previous != selection:
		selection_changed.emit()
	history_changed.emit()


func _apply(edit: Dictionary, forward: bool) -> bool:
	var kind: String = edit.kind
	var index: int = edit.index
	var before: Dictionary = edit.before if forward else edit.after
	var after: Dictionary = edit.after if forward else edit.before
	var rows := _rows(kind)
	var nodes := _nodes(kind)
	if kind == "surface" and not after.is_empty() and (before.is_empty() or before.pose != after.pose or before.ring != after.ring):
		for i in surfaces.size():
			if (before.is_empty() or i != index) and Paving.overlaps(after, surfaces[i]):
				return false
	var live := is_instance_valid(_content)
	# A drawn trench embeds its grade in the mesh. Moving a regular section or
	# changing an object's pose keeps its existing mesh instance and physics body.
	var rebuild: bool = not after.is_empty() and (before.is_empty() or
			(after.id == "drawn" and before.curve.ground != after.curve.ground) or
			(kind == "surface" and before.ring != after.ring))
	var instance: Node3D
	if live and rebuild:
		instance = _instantiate(kind, index, after)
		if not instance:
			return false
	if before.is_empty():
		rows.insert(index, after)
		if live:
			_content.add_child(instance, true)
			nodes.insert(index, instance)
	elif after.is_empty():
		rows.remove_at(index)
		if live:
			nodes[index].free()
			nodes.remove_at(index)
	else:
		rows[index] = after
		if live:
			if rebuild:
				nodes[index].free()
				_content.add_child(instance, true)
				nodes[index] = instance
			else:
				nodes[index].transform = _render_pose(after)
				if kind == "surface" and before.id != after.id:
					(nodes[index] as MeshInstance3D).set_surface_override_material(0, Paving.Styles.material_for(after.id))
					nodes[index].name = _node_name(kind, after.id, index)
				if kind == "road" and Layout.Foundations.BASE.has(after.id) and before.pose.origin.y != after.pose.origin.y:
					Layout.Foundations.apply(nodes[index], after.id, after.pose.origin.y)
	if live and (before.is_empty() or after.is_empty()):
		for i in range(index, nodes.size()):
			nodes[i].set_meta(&"editor_index", i)
	if kind == "road":
		layout.rebuild_ports()
		road_revision += 1
		if live:
			Layout.RoadLights.rebuild(_content, layout.pieces, Layout.routes_for)
	selection = edit.selection if forward else edit.previous_selection
	return true


static func _yaw(pose: Transform3D) -> float:
	return atan2(-pose.basis.x.z, pose.basis.x.x)


static func _encode(rows: Array[Dictionary]) -> Array[Dictionary]:
	var saved: Array[Dictionary] = []
	for row in rows:
		var pose: Transform3D = row.pose
		var at := pose.origin
		var item := {"id": row.id, "at": [at.x, at.y, at.z], "yaw": _yaw(pose)}
		if row.has("curve"):
			item.curve = row.curve
		if row.has("scale"):
			item.scale = row.scale
		saved.append(item)
	return saved


func save_json(path: String) -> Error:
	var data := {"format": FORMAT, "version": 1 if surfaces.is_empty() else VERSION, "name": title,
			"roads": {"version": Layout.SAVE_VERSION, "pieces": _encode(layout.pieces)}, "objects": _encode(objects)}
	if not presentation.is_empty():
		data.presentation = presentation
	var temporary := _temp_path(path, "tmp")
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var json := JSON.stringify(data, "\t", false, true)
	if not surfaces.is_empty():
		# One record per line keeps generated districts easy to search and patch by hand.
		var lines := PackedStringArray()
		for row in surfaces:
			lines.append("\t\t" + JSON.stringify(Paving.encode(row), "", false))
		json = json.trim_suffix("\n}") + ",\n\t\"surfaces\": [\n" + ",\n".join(lines) + "\n\t]\n}"
	var bytes := json.to_utf8_buffer()
	file.store_buffer(bytes)
	var error := file.get_error()
	if error == OK and file.get_position() != bytes.size():
		error = ERR_FILE_CANT_WRITE
	file.flush()
	if error == OK:
		error = file.get_error()
	file.close()
	error = _finish_file(temporary, path, error)
	if error == OK:
		file_path = path
		_saved_cursor = _cursor
		changed.emit()
	return error


func load_json(path: String, as_template := false) -> Error:
	load_problem = ""
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return FileAccess.get_open_error()
	var parser := JSON.new()
	var error := parser.parse(file.get_as_text())
	file.close()
	if error != OK:
		load_problem = "JSON, строка %d. %s" % [parser.get_error_line() + 1, parser.get_error_message()]
		return ERR_FILE_CORRUPT
	if not parser.data is Dictionary:
		return ERR_FILE_CORRUPT
	var data: Dictionary = parser.data
	var imported := not data.has("format")
	var city_title := path.get_file().get_basename()
	var road_data := data
	var props: Array[Dictionary] = []
	var paving: Array[Dictionary] = []
	var view: Dictionary = {}
	if not imported:
		if data.get("format") != FORMAT or not _number(data.get("version")) or (data.version != 1 and data.version != VERSION):
			return ERR_FILE_UNRECOGNIZED
		if not data.get("roads") is Dictionary or not data.get("objects") is Array or not data.get("name", "") is String:
			return ERR_INVALID_DATA
		road_data = data.roads
		city_title = data.get("name", city_title)
		error = _decode(data.objects, "object", props)
		if error != OK:
			return error
		if not data.get("surfaces", []) is Array:
			load_problem = "Поле surfaces должно содержать массив участков."
			return ERR_INVALID_DATA
		for spec: Variant in data.get("surfaces", []):
			var patch := Paving.decode(spec)
			if patch.is_empty():
				load_problem = "surfaces[%d] · Проверь style, форму, размеры и точки контура." % paving.size()
				return ERR_INVALID_DATA
			for j in paving.size():
				if Paving.overlaps(paving[j], patch):
					load_problem = "surfaces[%d] перекрывает surfaces[%d] на той же отметке." % [paving.size(), j]
					return ERR_INVALID_DATA
			paving.append(patch)
		var supplied: Variant = data.get("presentation", {})
		if not supplied is Dictionary or not _valid_presentation(supplied):
			return ERR_INVALID_DATA
		view = supplied
	if not _number(road_data.get("version")) or (road_data.version != 1 and road_data.version != Layout.SAVE_VERSION) or not road_data.get("pieces") is Array:
		return ERR_FILE_UNRECOGNIZED
	var roads := Layout.new()
	error = _decode(road_data.pieces, "road", roads.pieces)
	if error != OK:
		return error
	roads.rebuild_ports()
	return _replace(roads, props, city_title, "" if imported or as_template else path, imported, view, paving)


static func _valid_presentation(view: Dictionary) -> bool:
	if not view.get("coastal_ground", false) is bool:
		return false
	if not view.get("lit_storefronts", false) is bool:
		return false
	if not _valid_walkers(view.get("walkers", [])):
		return false
	var camera: Variant = view.get("camera", {})
	if not camera is Dictionary:
		return false
	if camera.is_empty():
		return true
	for key in ["eye", "focus"]:
		var point: Variant = camera.get(key)
		if not point is Array or point.size() != 3:
			return false
		for coordinate: Variant in point:
			if not _number(coordinate):
				return false
		if not Layout.point(point).is_finite():
			return false
	return Layout.point(camera.eye).distance_squared_to(Layout.point(camera.focus)) > .01


static func _valid_walkers(routes: Variant) -> bool:
	if not routes is Array or routes.size() > 40:
		return false
	var total := 0
	for route: Variant in routes:
		if not route is Dictionary:
			return false
		var points: Variant = route.get("points")
		var count: Variant = route.get("count")
		var lane: Variant = route.get("lane", .35)
		if not points is Array or points.size() < 2 or points.size() > 32:
			return false
		if not _number(count) or count != int(count) or count < 1 or count > 32:
			return false
		if not _number(lane) or lane < 0.0 or lane > 2.0 or not route.get("workwear", false) is bool:
			return false
		total += int(count)
		var previous := Vector3.INF
		for point: Variant in points:
			if not point is Array or point.size() != 3:
				return false
			for value: Variant in point:
				if not _number(value) or absf(value) > 13000.0:
					return false
			var position := Layout.point(point)
			if previous.distance_squared_to(position) < .04:
				return false
			previous = position
	return total <= 160


func _decode(input: Array, kind: String, result: Array[Dictionary]) -> Error:
	for row: Variant in input:
		if not row is Dictionary or not row.get("id") is String or not _number(row.get("yaw")):
			return ERR_INVALID_DATA
		if not row.get("at") is Array or row.at.size() != 3:
			return ERR_INVALID_DATA
		for coordinate: Variant in row.at:
			if not _number(coordinate):
				return ERR_INVALID_DATA
		var pose := Transform3D(Basis(Vector3.UP, row.yaw), Layout.point(row.at))
		if not pose.is_finite():
			return ERR_INVALID_DATA
		var item := {"id": row.id, "pose": pose}
		if kind == "road" and row.id == "drawn":
			if not row.get("curve") is Dictionary:
				return ERR_INVALID_DATA
			item.curve = row.curve.duplicate(true)
			# The road keeps its saved elevation. Rebuild trench walls and pier feet
			# against the construction plane at Y = 0, including for older plans.
			item.curve.ground = -pose.origin.y
			if not Layout.alignment(item).error.is_empty():
				return ERR_INVALID_DATA
		elif catalog.entry(row.id).get("kind") != kind:
			return ERR_INVALID_DATA
		if kind == "object" and row.has("scale"):
			if not _number(row.scale) or row.scale < MIN_SCALE or row.scale > MAX_SCALE:
				return ERR_INVALID_DATA
			item.scale = row.scale
		result.append(item)
	return OK


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


func export_scene(path: String) -> Error:
	if path.get_extension().to_lower() != "tscn":
		return ERR_FILE_UNRECOGNIZED
	var root := layout.scene_root()
	if not root:
		return ERR_CANT_CREATE
	root.name = "LumaBayDistrict"
	root.set_meta(&"district_name", title)
	var placements := Node3D.new()
	placements.name = "Objects"
	root.add_child(placements)
	placements.owner = root
	for i in objects.size():
		var row := objects[i]
		var instance := catalog.instantiate_object(row.id)
		if not instance:
			root.free()
			return ERR_CANT_CREATE
		instance.name = _node_name("object", row.id, i)
		instance.transform = _render_pose(row)
		placements.add_child(instance)
		instance.owner = root
		Catalog.assign_owners(instance, root)
	if not surfaces.is_empty():
		var paving := Node3D.new()
		paving.name = "Surfaces"
		root.add_child(paving)
		paving.owner = root
		for i in surfaces.size():
			var row := surfaces[i]
			var patch := Paving.build(row)
			patch.name = _node_name("surface", row.id, i)
			patch.transform = row.pose
			paving.add_child(patch)
			patch.owner = root
			Catalog.assign_owners(patch, root)
	var packed := PackedScene.new()
	var error := packed.pack(root)
	root.free()
	if error != OK:
		return error
	# Save at the final path so the scene keeps its Godot resource UID on overwrite.
	return ResourceSaver.save(packed, path)


static func _temp_path(path: String, extension: String) -> String:
	return path.get_base_dir().path_join(".%s.%d.%d.%s" % [
			path.get_file(), OS.get_process_id(), Time.get_ticks_usec(), extension])


static func _finish_file(temporary: String, path: String, error: Error) -> Error:
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK:
		DirAccess.remove_absolute(temporary)
	return error
