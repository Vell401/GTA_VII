extends "res://scripts/game/session/district_geometry.gd"

## This node lives inside EditableCity. New plans release its meshes and
## occluders with their authored objects. Selection still uses their bodies.
const BuildingLod := preload("res://scripts/game/session/building_lod.gd")
const Catalog := Document.Catalog
var buildings := BuildingLod.new(true)
var _objects := -1
var _placements: Dictionary[ArrayMesh, Array] = {}
var _surfaces := -1
var _groups := {}
# Include singleton slabs. The next edit can bring a neighbour into the cell.
var _cells: Dictionary[Vector2i, Array] = {}
var _batches: Dictionary[Vector2i, Array] = {}
var _active: MeshInstance3D
var _selected_prop: MeshInstance3D
var _prop_distance := 0.0


func refresh(plan: Document) -> void:
	plan.preview_buildings = buildings
	if _objects != plan.object_revision:
		# A move or insertion changes only one authored node. Fall back to
		# a full scan on first use, a new stage or several edits at once.
		var change := plan.object_change if _objects >= 0 and _objects + 1 == plan.object_revision \
				and get_parent() == plan._content else {}
		_objects = plan.object_revision
		var first := int(change.get("index", 0))
		var end := plan.objects.size() if change.is_empty() else first + int(not change.removed)
		for i in range(first, end):
			var row := plan.objects[i]
			var model := plan.node_for("object", i)
			if model.has_meta(&"preview_scale"):
				_rescale(model)
				continue
			if row.id in Catalog.PLANTS:
				Catalog.Streetscape.configure_large_plant(model, Catalog.PLANTS[row.id])
				continue
			var building: bool = plan.catalog.entry(row.id).get("group") == "architecture"
			if not building and not Catalog.Furniture.MODELS.has(row.id):
				continue
			# Capture only source meshes, before attaching generated levels.
			for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				if part.mesh is ArrayMesh:
					_placements.get_or_add(part.mesh, []).append(part)
			if building:
				_walls(model)
				buildings.attach(model)
			else:
				buildings.attach_prop(model)
			model.set_meta(&"preview_scale", model.basis.x.length())
		if change.get("released", true):
			_release_unused()
		if is_inside_tree():
			_sync_culling()
	if _surfaces != plan.surface_revision:
		var edit := plan.surface_change if _surfaces >= 0 and _surfaces + 1 == plan.surface_revision \
				and get_parent() == plan._content else {}
		_surfaces = plan.surface_revision
		if edit.is_empty():
			_active = null
			for key in _batches.keys():
				_drop_cell(key)
			_groups.clear()
			_cells.clear()
			_paving(plan)
		else:
			_update_paving(plan, edit)


func _pave_cell(key: Vector2i, pieces: Array) -> void:
	_cells[key] = pieces
	super._pave_cell(key, pieces)


func _drop_cell(key: Vector2i) -> void:
	for batch: MeshInstance3D in _batches.get(key, []):
		for patch in batch.get_meta(&"pieces"):
			if is_instance_valid(patch):
				_groups.erase(patch.get_instance_id())
				patch.show()
		batch.free()
	_batches.erase(key)


func _update_paving(plan: Document, edit: Dictionary) -> void:
	var dirty := {}
	if not edit.before.is_empty() and not Document.Paving.Styles.is_lawn(edit.before.id) \
			and edit.before.id != Document.Paving.Styles.TRAIL:
		dirty[_paving_cell(edit.before.pose.origin)] = true
	var current: Document.Paving.LawnSurface
	if not edit.removed:
		current = plan.node_for("surface", edit.index) as Document.Paving.LawnSurface
	var eligible: bool = current and current.mesh and current.planting.is_empty() and current.footpaths.is_empty()
	if eligible:
		dirty[_paving_cell(current.position)] = true
	if _active and not dirty.has(_paving_cell(_active.position)):
		_show_batch(_active, true)
	_active = null
	if dirty.is_empty():
		return
	# Retire both old batches before inserting a slab that crossed a boundary.
	_groups.erase(edit.previous_id)
	for key in dirty:
		_drop_cell(key)
	for key: Vector2i in dirty:
		var members: Array = _cells.get(key, [])
		for i in range(members.size() - 1, -1, -1):
			if not is_instance_valid(members[i]) or members[i] == current:
				members.remove_at(i)
		if eligible and _paving_cell(current.position) == key and _batchable(current):
			var at := 0
			while at < members.size() and int(members[at].get_meta(&"editor_index")) < edit.index:
				at += 1
			members.insert(at, current)
		if members.is_empty():
			_cells.erase(key)
		else:
			_pave_cell(key, members)
	_restore_order()


func _restore_order() -> void:
	# A full scan emits cells in the order of their first eligible slab,
	# even when that first material has only one instance in the cell.
	var order := {}
	for key in _batches:
		order[_cells[key][0].get_meta(&"editor_index")] = key
	var indices := order.keys()
	indices.sort()
	var position := 0
	for index in indices:
		for batch: MeshInstance3D in _batches[order[index]]:
			if batch.get_index() != position:
				move_child(batch, position)
			position += 1


## Deletion frees the authored nodes. A temporary detach, such as a
## play session, must not invalidate templates used by a live placement.
func _release_unused() -> void:
	for source: ArrayMesh in _placements.keys():
		var parts: Array = _placements[source]
		for i in range(parts.size() - 1, -1, -1):
			if not is_instance_valid(parts[i]):
				parts.remove_at(i)
		if parts.is_empty():
			_placements.erase(source)
			_occluders.erase(source)
			buildings.release(source)


## Scaling in the inspector changes the existing root, including on undo.
## Godot evaluates visibility distances in metres, independent of node scale.
func _rescale(model: Node3D) -> void:
	var previous: float = model.get_meta(&"preview_scale")
	var current := model.basis.x.length()
	if is_equal_approx(previous, current):
		return
	var ratio := current / previous
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.name not in [&"DistantProp", &"StreetBuilding", &"DistantBuilding"]:
			continue
		part.visibility_range_begin *= ratio
		part.visibility_range_begin_margin *= ratio
		part.visibility_range_end *= ratio
		part.visibility_range_end_margin *= ratio
		if part == _selected_prop:
			_prop_distance *= ratio
	model.set_meta(&"preview_scale", current)


func _batchable(patch: Document.Paving.LawnSurface) -> bool:
	# Leave vegetation, paths and their wear atlases independently editable.
	return patch.visible and patch.planting.is_empty() and patch.footpaths.is_empty()


func _replace_patches(batch: MeshInstance3D, patches: Array) -> void:
	_batches.get_or_add(_paving_cell(batch.position), []).append(batch)
	batch.set_meta(&"pieces", patches)
	for patch: MeshInstance3D in patches:
		_groups[patch.get_instance_id()] = batch
		patch.hide()


## Selecting a slab restores just its group for the duration of a drag.
## Cancel, moves and style changes work on the original mesh and material.
func select(node: Node3D) -> void:
	var group: MeshInstance3D = _groups.get(node.get_instance_id()) if node else null
	if group != _active:
		if _active:
			_show_batch(_active, true)
		_active = group
		if _active:
			_show_batch(_active, false)
	if is_instance_valid(_selected_prop):
		_selected_prop.visibility_range_end = _prop_distance
	_selected_prop = null
	if node and node.has_meta(&"preview_scale"):
		_selected_prop = node.find_child("DistantProp", true, false) as MeshInstance3D
		if _selected_prop:
			_prop_distance = _selected_prop.visibility_range_end
			_selected_prop.visibility_range_end = 0.0


static func _show_batch(batch: MeshInstance3D, enabled: bool) -> void:
	batch.visible = enabled
	for patch: MeshInstance3D in batch.get_meta(&"pieces"):
		patch.visible = not enabled
