extends "res://scripts/game/session/district_geometry.gd"

## This node lives inside EditableCity. New plans release its meshes and
## occluders with their authored objects. Selection still uses their bodies.
const BuildingLod := preload("res://scripts/game/session/building_lod.gd")
const Catalog := Document.Catalog
var buildings := BuildingLod.new(true)
var _objects := -1
var _surfaces := -1
var _groups := {}
var _active: MeshInstance3D
var _selected_prop: MeshInstance3D
var _prop_distance := 0.0


func refresh(plan: Document) -> void:
	plan.preview_buildings = buildings
	if _objects != plan.object_revision:
		_objects = plan.object_revision
		for i in plan.objects.size():
			var row := plan.objects[i]
			var model := plan.node_for("object", i)
			if model.has_meta(&"preview_scale"):
				_rescale(model)
				continue
			if row.id in Catalog.PLANTS:
				Catalog.Streetscape.configure_large_plant(model, Catalog.PLANTS[row.id])
				continue
			if plan.catalog.entry(row.id).get("group") == "architecture":
				_walls(model)
				buildings.attach(model)
			elif Catalog.Streetscape.Furniture.Library.MODELS.has(row.id):
				buildings.attach_prop(model)
			else:
				continue
			model.set_meta(&"preview_scale", model.basis.x.length())
		if is_inside_tree():
			_enable_culling()
	if _surfaces != plan.surface_revision:
		_surfaces = plan.surface_revision
		_active = null
		for group: MeshInstance3D in get_children():
			for patch in group.get_meta(&"pieces"):
				if is_instance_valid(patch):
					patch.show()
			group.free()
		_groups.clear()
		_paving(plan)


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
