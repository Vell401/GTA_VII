extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const Preview := preload("res://tools/city_editor/preview_geometry.gd")
const Document := Preview.Document
const RoadLod := Editor.RoadLod
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	var app := (load("res://scenes/city_editor.tscn") as PackedScene).instantiate() as Editor
	app.remember_panels = false
	root.add_child(app)
	var doc := app.doc
	var previous := app.viewport.use_occlusion_culling
	_check(not is_instance_valid(app._geometry), "Small starter plan has no large preview")
	var layout := Document.Layout.new()
	for i in RoadLod.LARGE_PLAN:
		layout.pieces.append({"id": "avenue_straight_32", "pose": Transform3D(Basis.IDENTITY, Vector3(i * 32, 0, 100))})
	layout.rebuild_ports()
	_check(doc._replace(layout, [], "Preview", "", false) == OK, "Replace with a large editable plan")
	_check(is_instance_valid(app._geometry) and doc.node_for("road", 1).has_node("DistantRoad"),
			"Install preview in the actual editor")
	var book := doc.add_object("paper_nautilus", Vector3(-30, 0, -40))
	var model := doc.node_for("object", book)
	var far := model.find_child("DistantBuilding", true, false) as MeshInstance3D
	var walls := model.find_children("*", "OccluderInstance3D", true, false)
	_check(app.viewport.use_occlusion_culling and not walls.is_empty(), "Activate wall culling after adding a building")
	_check(far != null, "Building added after loading has a far mesh")
	if far:
		var distance := far.visibility_range_begin
		_check(doc.set_transform("object", book, Vector3(-38, 0, -41), 60) and far.is_inside_tree(),
				"Moving in the inspector preserves the levels")
		_check(doc.set_object_scale(book, 2.0) and is_equal_approx(far.visibility_range_begin, distance * 2.0),
				"Scale updates the world-space visibility distance")
		_check(doc.undo() and is_equal_approx(far.visibility_range_begin, distance), "Undo restores range")
		_check(model.find_children("DistantBuilding", "MeshInstance3D", true, false).size() == 1
				and model.find_children("*", "OccluderInstance3D", true, false).size() == walls.size(),
				"Edits do not accumulate levels or occluders")
	var item := doc.add_object("marina_streetlamp", Vector3(12, 0, 20))
	var prop := doc.node_for("object", item).find_child("DistantProp", true, false) as MeshInstance3D
	_check(prop != null and prop.visibility_range_end == 0, "A selected prop remains visible from the overview")
	_check(doc.remove("object", item) and doc.undo() and doc.redo(), "Delete a selected prop and restore without stale references")
	doc.add_surface({"style": "stone", "rect": [3, 5, 6, 8]})
	doc.add_surface({"style": "stone", "rect": [8, 5, 12, 8]})
	doc.add_surface({"style": "lawn", "rect": [14, 5, 20, 8]})
	doc.clear_selection()
	var first := doc.node_for("surface", 0) as MeshInstance3D
	var second := doc.node_for("surface", 1) as MeshInstance3D
	var lawn := doc.node_for("surface", 2) as MeshInstance3D
	_check(not first.visible and not second.visible and first.mesh and second.mesh, "Combine stone slabs without destroying their meshes")
	_check(lawn.is_visible_in_tree() and lawn.get_child_count() > 1, "Keep vegetation on the editable lawn")
	await physics_frame
	await physics_frame
	var query := PhysicsRayQueryParameters3D.create(Vector3(4, 4, 6), Vector3(4, -1, 6), 1)
	_check(app.stage.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == first.get_node("WalkableSurface"),
			"Pick the original collision body while its slab is batched")
	doc.select("surface", 0)
	_check(first.is_visible_in_tree() and second.is_visible_in_tree() and not app._geometry._active.visible,
			"Unbatch only the group of the selected slab before dragging")
	var initial := first.transform
	first.position += Vector3.RIGHT
	first.transform = initial
	doc.clear_selection()
	_check(not first.visible and not second.visible and first.transform == initial, "Cancelling a drag restores the batch")
	_check(doc.set_surface_style(0, "gravel") and first.visible and second.visible, "Material changes split a batch")
	_check(doc.undo() and not first.visible and not second.visible, "Undo regenerates the group")
	_check(doc.set_transform("surface", 1, Vector3(110, 0, 4), 35) and first.visible and second.visible,
			"Moving across a cell boundary uncovers the old and new slabs")
	_check(doc.undo() and not first.visible and not second.visible, "Undo restores both meshes to one group")
	doc.select("surface", 0)
	_check(doc.remove("surface", 0) and second.visible and doc.undo(), "Removal and undo leave the right instances")
	_check(doc.new_empty() == OK and not is_instance_valid(app._geometry) and app.viewport.use_occlusion_culling == previous,
			"Loading a fresh plan releases all preview resources and restores the viewport")
	app.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("PREVIEW_GEOMETRY_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)
