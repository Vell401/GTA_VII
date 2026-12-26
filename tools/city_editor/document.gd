extends RefCounted

signal changed
signal stage_rebound
signal selection_changed
signal history_changed
signal edit_applied(kind: String, action: String)

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Starter := preload("res://tools/city_editor/starter_block.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")
const StaticShapes := preload("res://scripts/world/static_shapes.gd")
const Shoreline := preload("res://scripts/roads/shoreline.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const Terrain := preload("res://scripts/terrain/terrain.gd")
const Plantings := preload("res://scripts/world/plantings.gd")
const RouteNetwork := preload("res://scripts/mobility/route_network.gd")
const CityMotion := preload("res://scripts/mobility/city_motion.gd")
const BuildingLod := preload("res://scripts/game/session/building_lod.gd")
const Facades := preload("res://scripts/buildings/facade_finishes.gd")
const LAYERS := {"terrain": Terrain, "plantings": Plantings, "routes": RouteNetwork}
const FORMAT := "luma-bay-city"
const VERSION := 3
const MIN_SCALE := .05
const MAX_SCALE := 100.0
const MAX_WALKER_PATHS := 1024
const MAX_WALKERS := MAX_WALKER_PATHS * 4

var layout := Layout.new()
var catalog := Catalog.new()
var _facades := Facades.new()
var objects: Array[Dictionary] = []
var surfaces: Array[Dictionary] = []
var terrain: Array[Dictionary] = []
var plantings: Array[Dictionary] = []
var routes: Array[Dictionary] = []
var selection: Dictionary = {}
var title := "Без названия"
var file_path := ""
var load_problem := ""
var presentation: Dictionary = {}
var traffic_seed: int:
	get: return int(presentation.get("traffic_seed", CityMotion.Plan.SEED))
var traffic_variation: float:
	get: return float(presentation.get("traffic_variation", CityMotion.Plan.VARIATION))
var road_revision := 0
var object_revision := 0
# Last edit of each catalogue model within the current plan.
var object_model_revisions: Dictionary[String, int] = {}
# Only the immediately preceding edit can be replayed by an attached preview.
var object_change := {}
# Only valid while the editor refreshes its plan.
var _edit_indices := {}
var surface_revision := 0
var surface_change := {}
var terrain_revision := 0
var planting_revision := 0
var route_revision := 0
var preview_ground: Ground
var preview_motion: CityMotion
var preview_buildings: BuildingLod
var dirty: bool:
	get: return _cursor != _saved_cursor

var _stage: Node3D
var _content: Node3D
var _road_nodes: Array[Node3D] = []
var _object_nodes: Array[Node3D] = []
var _surface_nodes: Array[Node3D] = []
var _planting_node: Plantings
var _history: Array[Dictionary] = []
var _cursor := 0
var _saved_cursor := 0


func bind_stage(stage: Node3D, ground: Ground = null, motion: CityMotion = null) -> Error:
	var roads: Array[Node3D] = []
	var props: Array[Node3D] = []
	var patches: Array[Node3D] = []
	var content: Node3D
	if stage != null:
		content = _build_content(layout, objects, surfaces, roads, props, patches)
		if not content:
			return ERR_CANT_CREATE
	preview_ground = ground
	preview_motion = motion
	_swap_content(stage, content, roads, props, patches)
	stage_rebound.emit()
	return OK


func new_starter() -> Error:
	var roads := Layout.new()
	var props: Array[Dictionary] = []
	Starter.build(roads, props)
	return _replace(roads, props, Starter.TITLE, "", false, {"traffic": true})


func new_empty() -> Error:
	return _replace(Layout.new(), [], "Без названия", "", false)


func _replace(roads: Layout, props: Array[Dictionary], new_title: String,
		path: String, imported: bool, view: Dictionary = {}, paving: Array[Dictionary] = [],
		layers: Dictionary = {}) -> Error:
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
	layout.joints = roads.joints
	objects = props
	surfaces = paving
	for layer: String in LAYERS:
		var rows: Array[Dictionary] = []
		rows.assign(layers.get(layer, []))
		set(layer, rows)
	road_revision += 1
	object_revision += 1
	object_model_revisions.clear()
	surface_revision += 1
	terrain_revision += 1
	planting_revision += 1
	route_revision += 1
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
	var paths := _paths_in(paving)
	# Placed nodes keep their meshes alive, but not the PackedScene that
	# constructed them. Retain one per path for this build only.
	var scenes: Dictionary[String, PackedScene] = {}
	for i in roads.pieces.size():
		var instance := _instantiate("road", i, roads.pieces[i], paths, scenes)
		if not instance:
			content.free()
			return null
		content.add_child(instance)
		road_nodes.append(instance)
	var large := roads.pieces.size() >= Catalog.Streetscape.LARGE_PLAN
	for i in props.size():
		var instance := _build_object(i, props[i], paths, scenes, large)
		if not instance:
			content.free()
			return null
		content.add_child(instance)
		object_nodes.append(instance)
	scenes.clear()
	_build_paving(content, paving, paths, surface_nodes)
	roads.rebuild_fixtures(content)
	_refresh_shore(roads, props, object_nodes)
	return content


func _build_object(index: int, row: Dictionary, paths: Array[Dictionary],
		scenes: Dictionary[String, PackedScene], large: bool) -> Node3D:
	var instance := _instantiate("object", index, row, paths, scenes)
	if instance and large and Catalog.Furniture.MODELS.has(row.id):
		StaticShapes.compact(instance)
	return instance


func _build_paving(content: Node3D, paving: Array[Dictionary], paths: Array[Dictionary],
		surface_nodes: Array[Node3D]) -> void:
	for i in paving.size():
		var instance := _instantiate("surface", i, paving[i], paths)
		content.add_child(instance)
		surface_nodes.append(instance)


static func _refresh_shore(roads: Layout, props: Array[Dictionary], nodes: Array[Node3D]) -> void:
	for i in props.size():
		if props[i].id == Catalog.WATER_ID:
			nodes[i].set_inlets(Shoreline.openings(roads, _render_pose(props[i])))


func _swap_content(stage: Node3D, content: Node3D, roads: Array[Node3D], props: Array[Node3D], patches: Array[Node3D]) -> void:
	if is_instance_valid(_content):
		_content.free()
	_stage = stage
	_content = content
	preview_buildings = null
	object_change = {}
	_edit_indices.clear()
	surface_change = {}
	_road_nodes = roads
	_object_nodes = props
	_surface_nodes = patches
	_planting_node = null
	if content:
		# Node3D transforms are normally flushed at the end of the frame.
		# Materials and mirrors built in _ready can flush the renderer first,
		# while the whole island still overlaps at the origin. Register the
		# district out of sight and publish only its final transforms.
		var large := stage.is_inside_tree() and roads.size() >= Catalog.Streetscape.LARGE_PLAN
		if large:
			content.hide()
		if stage.is_inside_tree():
			Paving.prepare_plots(patches, content)
		stage.add_child(content)
		_refresh_plantings()
		if large:
			for visual: VisualInstance3D in content.find_children("*", "VisualInstance3D", true, false):
				visual.force_update_transform()
			content.show()


func _refresh_plantings() -> void:
	if plantings.is_empty():
		if _planting_node:
			_planting_node.free()
			_planting_node = null
		return
	if not _planting_node:
		_planting_node = Plantings.new()
		_content.add_child(_planting_node)
	_planting_node.refresh(self)


static func _paths_in(paving: Array[Dictionary]) -> Array[Dictionary]:
	var paths: Array[Dictionary] = []
	for row in paving:
		if row.id == Paving.Styles.TRAIL: paths.append(row)
	return paths


func _paving_source(_index: int, _record: Dictionary) -> Paving.LawnSurface:
	return null


func _instantiate(kind: String, index: int, record: Dictionary, paths: Array[Dictionary] = [],
		scenes: Dictionary[String, PackedScene] = {}) -> Node3D:
	var instance: Node3D
	if kind == "road":
		instance = Layout.instantiate_piece(record.id, record.get("curve", {}), record.pose.origin.y, scenes)
	elif kind == "surface":
		instance = Paving.build(record, paths, _paving_source(index, record))
	else:
		instance = catalog.instantiate_object(record.id, true, scenes)
		if instance and record.has("facade") and not _facades.apply(instance, record.id, record.facade):
			instance.free()
			return null
		if instance and record.id == Catalog.LAWN_ID:
			instance.get_node("Surface").configure(Catalog.lawn_row(_render_pose(record)), paths)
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
	return _site_poses(Catalog.WATER_ID)


func estate_poses() -> Array[Transform3D]:
	return _site_poses(Catalog.ESTATE_ID)


# Multiple readers in one preview share a scan. Discard on reentry, even
# for a smaller plan, so the outer refresh resumes with the new objects.
func refresh_preview(refresh: Callable) -> bool:
	_edit_indices.clear()
	if objects.size() >= 512:
		var by_id := {}
		for i in objects.size():
			var id: String = objects[i].id
			if not by_id.has(id):
				by_id[id] = []
			by_id[id].append(i)
		_edit_indices = by_id
	var rebuilt: Variant = refresh.call()
	_edit_indices.clear()
	return rebuilt is bool and rebuilt


func matching_indices(ids: Dictionary) -> Array[int]:
	var indices: Array[int] = []
	if _edit_indices.is_empty():
		for i in objects.size():
			if ids.has(objects[i].id):
				indices.append(i)
	else:
		for id in ids:
			if _edit_indices.has(id):
				indices.append_array(_edit_indices[id])
		indices.sort()
	return indices


func _site_poses(id: String) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	if not _edit_indices.is_empty():
		for i in _edit_indices.get(id, []):
			poses.append(_render_pose(objects[i]))
		return poses
	for row in objects:
		if row.id == id:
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


func is_lawn(selected: Dictionary) -> bool:
	if selected.get("kind") == "surface": return Paving.Styles.is_lawn(surfaces[selected.index].id)
	return selected.get("kind") == "object" and objects[selected.index].id == Catalog.LAWN_ID


func trail_at(point: Vector3) -> int:
	for i in range(surfaces.size() - 1, -1, -1):
		var row := surfaces[i]
		if row.id == Paving.Styles.TRAIL and Paving.hits_trail(row, point): return i
	return -1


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
	if old.id == Paving.Styles.TRAIL or style == Paving.Styles.TRAIL: return false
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


func set_object_facade(index: int, coat: String) -> bool:
	if not _exists("object", index):
		return false
	var old := objects[index]
	if not Facades.WALLS.has(old.id) or (not coat.is_empty() and not Facades.accepts(old.id, coat)):
		return false
	if old.get("facade", "") == coat:
		return true
	var updated := old.duplicate()
	if coat.is_empty():
		updated.erase("facade")
	else:
		updated.facade = coat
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


static func _layer_problem(layer: String, rows: Variant) -> String:
	if not rows is Array:
		return "Поле %s должно содержать массив." % layer
	var validator: GDScript = LAYERS[layer]
	for i in rows.size():
		if not rows[i] is Dictionary or not validator.validate(rows[i]):
			return "%s[%d] · Проверь параметры и координаты записи." % [layer, i]
	return ""


## A complete stroke, route edit or planting change is one history entry.
## Reuse unchanged records across snapshots and detach new rows from the tool.
func replace_layer(layer: String, rows: Array) -> bool:
	if not LAYERS.has(layer) or not _layer_problem(layer, rows).is_empty():
		return false
	var current: Array[Dictionary] = get(layer)
	if current == rows:
		return true
	var updated: Array[Dictionary] = []
	for i in rows.size():
		var row: Dictionary = rows[i]
		updated.append(current[i] if i < current.size() and current[i] == row else row.duplicate(true))
	return _commit(layer, -1, current, updated, selection)


## The brush supplies exactly one new row. The live layer owns a deep
## snapshot of the verified prefix. Unbound plans and raw edits still
## go through full validation just like other public layer replacements.
func append_planting(stroke: Dictionary) -> bool:
	if not Plantings.validate(stroke):
		return false
	var rows := plantings.duplicate()
	if not _planting_node or not _planting_node.matches_strokes(plantings):
		rows.append(stroke)
		return replace_layer("plantings", rows)
	rows.append(stroke.duplicate(true))
	return _commit("plantings", plantings.size(), plantings, rows, selection)


func set_traffic(enabled: bool) -> bool:
	if presentation.get("traffic", false) == enabled:
		return true
	return _change_traffic({"traffic": enabled})


static func _valid_seed(value: Variant) -> bool:
	return _number(value) and value >= 0 and value <= CityMotion.Plan.MAX_SEED and value == floorf(value)


static func _valid_variation(value: Variant) -> bool:
	return _number(value) and value >= 0.0 and value <= 1.0


func set_traffic_options(seed_value: Variant, variation: Variant) -> bool:
	if not _valid_seed(seed_value) or not _valid_variation(variation):
		return false
	var changes := {}
	if traffic_seed != seed_value:
		changes.traffic_seed = int(seed_value)
	if traffic_variation != variation:
		changes.traffic_variation = float(variation)
	return changes.is_empty() or _change_traffic(changes)


func _change_traffic(changes: Dictionary) -> bool:
	var before := {}
	for field: String in changes:
		before[field] = presentation.get(field)
	return _commit("traffic", -1, before, changes, selection)


func _commit(kind: String, index: int, before: Variant, after: Variant, chosen: Dictionary) -> bool:
	var edit := {"kind": kind, "index": index, "before": before, "after": after,
			"previous_selection": selection, "selection": chosen}
	if not _apply(edit, true, true):
		return false
	if _cursor < _history.size():
		if _saved_cursor > _cursor:
			_saved_cursor = -1
		_history.resize(_cursor)
	_history.append(edit)
	_cursor += 1
	_notify_edit(edit.previous_selection)
	edit_applied.emit(edit.kind, "commit")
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
	edit_applied.emit(_history[_cursor].kind, "undo")
	return true


func redo() -> bool:
	if not can_redo():
		return false
	var previous := selection
	if not _apply(_history[_cursor], true):
		return false
	_cursor += 1
	_notify_edit(previous)
	edit_applied.emit(_history[_cursor - 1].kind, "redo")
	return true


func _notify_edit(previous: Dictionary) -> void:
	changed.emit()
	if previous != selection:
		selection_changed.emit()
	history_changed.emit()


func _apply(edit: Dictionary, forward: bool, committing := false) -> bool:
	var value: Variant = edit.after if forward else edit.before
	match edit.kind:
		"terrain":
			terrain = value
			terrain_revision += 1
		"plantings":
			# Undo and redo may hold aliases to rows since modified in place.
			if not committing and not _layer_problem("plantings", value).is_empty():
				return false
			plantings = value
			planting_revision += 1
		"routes":
			routes = value
			route_revision += 1
		"traffic":
			for field: String in value:
				if value[field] == null:
					presentation.erase(field)
				else:
					presentation[field] = value[field]
			route_revision += 1
		_:
			if not _apply_row(edit, forward):
				return false
	if is_instance_valid(_content) and edit.kind not in ["routes", "traffic"]:
		# Only the initial append has already compared the entire prefix.
		var appended: bool = committing and edit.kind == "plantings" and edit.index >= 0
		if not _planting_node or not _planting_node.apply_edit(self, edit, forward, appended):
			_refresh_plantings()
	selection = edit.selection if forward else edit.previous_selection
	return true


func _apply_row(edit: Dictionary, forward: bool) -> bool:
	var kind: String = edit.kind
	var index: int = edit.index
	var before: Dictionary = edit.before if forward else edit.after
	var after: Dictionary = edit.after if forward else edit.before
	var rows := _rows(kind)
	var nodes := _nodes(kind)
	var switches_trail: bool = not before.is_empty() and not after.is_empty() and before.id != after.id and (
			before.id == Paving.Styles.TRAIL or after.id == Paving.Styles.TRAIL)
	if kind == "surface" and not after.is_empty() and (before.is_empty() or switches_trail or before.pose != after.pose or before.ring != after.ring):
		for i in surfaces.size():
			if (before.is_empty() or i != index) and Paving.overlaps(after, surfaces[i]):
				return false
	var live := is_instance_valid(_content)
	var previous_id := 0
	if live and kind == "surface" and not before.is_empty():
		# A replacement can free this node before the preview refreshes.
		previous_id = nodes[index].get_instance_id()
	# A drawn trench embeds its grade in the mesh. Moving a regular section or
	# changing an object's pose keeps its existing mesh instance and physics body.
	var rebuild: bool = not after.is_empty() and (before.is_empty() or switches_trail or
			(after.id == "drawn" and before.curve.ground != after.curve.ground) or
			(kind == "surface" and (before.ring != after.ring or (before.id != after.id and
			(Paving.Styles.is_lawn(before.id) or Paving.Styles.is_lawn(after.id))))) or
			after.get("facade") != before.get("facade"))
	var instance: Node3D
	if live and rebuild:
		var paths: Array[Dictionary] = []
		if Paving.Styles.is_lawn(after.id) or after.id == Catalog.LAWN_ID: paths = _paths_in(surfaces)
		instance = _instantiate(kind, index, after, paths)
		if not instance:
			return false
		if kind == "object" and layout.pieces.size() >= Catalog.Streetscape.LARGE_PLAN \
				and Catalog.Furniture.MODELS.has(after.id):
			StaticShapes.compact(instance)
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
				if kind == "surface" and Paving.Styles.is_lawn(after.id):
					nodes[index].call("configure", after, _paths_in(surfaces))
				elif kind == "object" and after.id == Catalog.LAWN_ID:
					nodes[index].get_node("Surface").configure(Catalog.lawn_row(_render_pose(after)), _paths_in(surfaces))
				if kind == "surface" and before.id != after.id:
					(nodes[index] as MeshInstance3D).set_surface_override_material(0, Paving.Styles.material_for(after.id))
					nodes[index].get_node(^"WalkableSurface").set_meta(&"footing", after.id)
					nodes[index].name = _node_name(kind, after.id, index)
				if kind == "road" and Layout.Foundations.BASE.has(after.id) and before.pose.origin.y != after.pose.origin.y:
					Layout.Foundations.apply(nodes[index], after.id, after.pose.origin.y)
	if live and (before.is_empty() or after.is_empty()):
		for i in range(index, nodes.size()):
			nodes[i].set_meta(&"editor_index", i)
	if live and (before.get("id") == Paving.Styles.TRAIL or after.get("id") == Paving.Styles.TRAIL):
		_refresh_trail_lawns(before, after)
	if kind == "road":
		layout.rebuild_ports()
		road_revision += 1
		if live:
			layout.rebuild_fixtures(_content)
	elif kind == "object":
		object_revision += 1
		object_change = {"index": index, "removed": after.is_empty(),
				"released": not before.is_empty() and (after.is_empty() or rebuild)} if live else {}
		for item: Dictionary in [before, after]:
			if not item.is_empty():
				object_model_revisions[item.id] = object_revision
	else:
		surface_revision += 1
		surface_change = {"index": index, "before": before, "previous_id": previous_id,
				"removed": after.is_empty()} if live else {}
	if live and (kind == "road" or after.get("id") == Catalog.WATER_ID):
		_refresh_shore(layout, objects, _object_nodes)
	return true


func _refresh_trail_lawns(previous: Dictionary, current: Dictionary) -> void:
	var areas: Array[AABB] = []
	for stroke: Dictionary in [previous, current]:
		if not stroke.is_empty():
			var bounds: AABB = stroke.pose * stroke.bounds
			areas.append(bounds.grow(.5))
	var paths := _paths_in(surfaces)
	for i in surfaces.size():
		var row := surfaces[i]
		if Paving.Styles.is_lawn(row.id) and _in_areas(row, areas):
			_surface_nodes[i].call("configure", row, paths)
	for i in objects.size():
		if objects[i].id == Catalog.LAWN_ID:
			var row := Catalog.lawn_row(_render_pose(objects[i]))
			if _in_areas(row, areas): _object_nodes[i].get_node("Surface").configure(row, paths)


static func _in_areas(row: Dictionary, areas: Array[AABB]) -> bool:
	var bounds: AABB = row.pose * row.bounds
	for area in areas:
		if area.intersects(bounds): return true
	return false


static func _yaw(pose: Transform3D) -> float:
	return atan2(-pose.basis.x.z, pose.basis.x.x)


static func _encode(rows: Array[Dictionary]) -> Array[Dictionary]:
	var saved: Array[Dictionary] = []
	for row in rows:
		var pose: Transform3D = row.pose
		var at := pose.origin
		var item := {"id": row.id, "at": [at.x, at.y, at.z], "yaw": _yaw(pose)}
		if row.has("facade"):
			item.facade = row.facade
		if row.has("curve"):
			item.curve = row.curve
		if row.has("scale"):
			item.scale = row.scale
		saved.append(item)
	return saved


func save_json(path: String) -> Error:
	var version := 1 if surfaces.is_empty() else 2
	if not terrain.is_empty() or not plantings.is_empty() or not routes.is_empty() or (
			presentation.has("traffic") or presentation.has("traffic_seed") or presentation.has("traffic_variation")):
		version = VERSION
	var data := {"format": FORMAT, "version": version, "name": title,
			"roads": {"version": Layout.SAVE_VERSION, "pieces": _encode(layout.pieces)}, "objects": _encode(objects)}
	if not presentation.is_empty():
		data.presentation = presentation
	var temporary := _temp_path(path, "tmp")
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	# One record per line keeps generated districts easy to search and patch by hand.
	var sections := PackedStringArray([JSON.stringify(data, "\t", false, true).trim_suffix("\n}")])
	for layer: String in ["surfaces"] + LAYERS.keys():
		var rows: Array[Dictionary] = get(layer)
		if rows.is_empty():
			continue
		var lines := PackedStringArray()
		for row in rows:
			var record := Paving.encode(row) if layer == "surfaces" else row
			lines.append("\t\t" + JSON.stringify(record, "", false, layer != "surfaces"))
		sections.append("\t\"%s\": [\n%s\n\t]" % [layer, ",\n".join(lines)])
	var json := ",\n".join(sections) + "\n}"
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
	var layers := {}
	var view: Dictionary = {}
	if not imported:
		if data.get("format") != FORMAT or not _number(data.get("version")) or (
				data.version != 1 and data.version != 2 and data.version != VERSION):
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
		var grid := Paving.ImportGrid.new()
		for spec: Variant in data.get("surfaces", []):
			var patch := Paving.decode(spec)
			if patch.is_empty():
				load_problem = "surfaces[%d] · Проверь style, форму, размеры и точки контура." % paving.size()
				return ERR_INVALID_DATA
			for j: int in grid.insert(patch, paving.size()):
				if Paving.overlaps(paving[j], patch):
					load_problem = "surfaces[%d] перекрывает surfaces[%d] на той же отметке." % [paving.size(), j]
					return ERR_INVALID_DATA
			paving.append(patch)
		for layer: String in LAYERS:
			if not data.has(layer):
				continue
			load_problem = _layer_problem(layer, data[layer])
			if not load_problem.is_empty():
				return ERR_INVALID_DATA
			layers[layer] = data[layer]
		var supplied: Variant = data.get("presentation", {})
		if not supplied is Dictionary or not _valid_presentation(supplied):
			load_problem = "Проверь параметры отображения в presentation."
			return ERR_INVALID_DATA
		if not supplied.get("traffic", false) is bool:
			load_problem = "Поле presentation.traffic должно быть true или false."
			return ERR_INVALID_DATA
		if supplied.has("traffic_seed"):
			if not _valid_seed(supplied.traffic_seed):
				load_problem = "Поле presentation.traffic_seed должно быть целым числом от 0 до %d." % CityMotion.Plan.MAX_SEED
				return ERR_INVALID_DATA
			supplied.traffic_seed = int(supplied.traffic_seed)
		if supplied.has("traffic_variation") and not _valid_variation(supplied.traffic_variation):
			load_problem = "Поле presentation.traffic_variation должно быть числом от 0 до 1."
			return ERR_INVALID_DATA
		view = supplied
	if not Layout.supports_version(road_data.get("version")) or not road_data.get("pieces") is Array:
		return ERR_FILE_UNRECOGNIZED
	var roads := Layout.new()
	error = _decode(road_data.pieces, "road", roads.pieces)
	if error != OK:
		return error
	roads.upgrade_plan(int(road_data.version))
	roads.rebuild_ports()
	return _replace(roads, props, city_title, "" if imported or as_template else path, imported, view, paving, layers)


static func _valid_presentation(view: Dictionary) -> bool:
	if not view.get("quay_markings", false) is bool:
		return false
	if not view.get("coastal_ground", false) is bool:
		return false
	var views: Variant = view.get("views", [])
	if not views is Array:
		return false
	for item: Variant in views:
		if not item is Dictionary or not item.get("name") is String or item.name.strip_edges().is_empty():
			return false
		if not _valid_frame(item):
			return false
	if not view.get("lit_storefronts", false) is bool:
		return false
	if not _valid_walkers(view.get("walkers", [])):
		return false
	var camera: Variant = view.get("camera", {})
	if not camera is Dictionary:
		return false
	if camera.has("station") and not Layout.valid_station_name(camera.station):
		return false
	if camera.has("minutes"):
		var minutes: Variant = camera.minutes
		if not _number(minutes) or minutes != floorf(minutes) or minutes < 0 or minutes >= 1440:
			return false
	return camera.is_empty() or _valid_frame(camera)


static func _valid_frame(camera: Dictionary) -> bool:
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
	if not routes is Array or routes.size() > MAX_WALKER_PATHS:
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
	return total <= MAX_WALKERS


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
		if row.has("facade"):
			if kind != "object" or not Facades.accepts(row.id, row.facade):
				return ERR_INVALID_DATA
			item.facade = row.facade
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
	var scenes: Dictionary[String, PackedScene] = {}
	var root := layout.scene_root(scenes)
	if not root:
		return ERR_CANT_CREATE
	root.name = "LumaBayDistrict"
	root.set_meta(&"district_name", title)
	Ground.export_terrain(root, layout, harbor_poses(), terrain, estate_poses())
	preload("res://locations/luma_bay/quay_paint.gd").export_paint(root, self)
	var placements := Node3D.new()
	placements.name = "Objects"
	root.add_child(placements)
	placements.owner = root
	var colors: Dictionary[NodePath, PackedStringArray] = {}
	var paths := _paths_in(surfaces)
	for i in objects.size():
		var row := objects[i]
		var instance := catalog.instantiate_object(row.id, false, scenes)
		if not instance:
			root.free()
			return ERR_CANT_CREATE
		instance.name = _node_name("object", row.id, i)
		instance.transform = _render_pose(row)
		if row.id == Catalog.WATER_ID:
			instance.set_inlets(Shoreline.openings(layout, instance.transform))
		if row.id == Catalog.LAWN_ID:
			instance.get_node("Surface").configure(Catalog.lawn_row(instance.transform), paths)
		placements.add_child(instance)
		instance.owner = root
		Catalog.assign_owners(instance, root)
		if row.has("facade"):
			colors[placements.get_path_to(instance)] = PackedStringArray([row.id, row.facade])
	if not colors.is_empty():
		placements.set_script(preload("res://scripts/buildings/export_facades.gd"))
		placements.set("facades", colors)
	scenes.clear()
	if not surfaces.is_empty():
		var paving := Node3D.new()
		paving.name = "Surfaces"
		root.add_child(paving)
		paving.owner = root
		for i in surfaces.size():
			var row := surfaces[i]
			if row.id == Paving.Styles.TRAIL: continue
			var patch := Paving.build(row, paths)
			patch.name = _node_name("surface", row.id, i)
			patch.transform = row.pose
			paving.add_child(patch)
			patch.owner = root
			Catalog.assign_owners(patch, root)
		Paving.LawnStream.install(paving, paving.get_children(), root)
	if not plantings.is_empty():
		Plantings.export_plantings(root, self)
	if not routes.is_empty() or presentation.get("traffic", false):
		CityMotion.export_routes(root, self)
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
