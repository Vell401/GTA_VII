extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const Preview := preload("res://tools/city_editor/preview_geometry.gd")
const Document := Preview.Document
const RoadLod := Editor.RoadLod
var errors: Array[String] = []
var checks := 0


class CountedPreview extends Preview:
	var visited: Array[Node3D] = []

	func _rescale(model: Node3D) -> void:
		visited.append(model)
		super._rescale(model)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	_object_edits()
	_surface_edits()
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
	var loaded := doc._replace(layout, [], "Preview", "", false) == OK
	_check(loaded, "Replace with a large editable plan")
	var ready := loaded and is_instance_valid(app._geometry) and is_instance_valid(doc.node_for("road", 1)) \
			and doc.node_for("road", 1).has_node("DistantRoad")
	_check(ready, "Install preview in the actual editor")
	if not ready:
		await _finish(app)
		return
	var book := doc.add_object("paper_nautilus", Vector3(-30, 0, -40))
	var model := doc.node_for("object", book)
	if not model:
		_check(false, "Load the bookshop model")
		await _finish(app)
		return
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
	await _play_copy(app, book, item)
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
	_release_last_placement(app, book, previous)
	_check(doc.new_empty() == OK and not is_instance_valid(app._geometry) and doc.preview_buildings == null
			and app.viewport.use_occlusion_culling == previous,
			"Loading a fresh plan releases all preview resources and restores the viewport")
	await _finish(app)


func _finish(app: Editor) -> void:
	app.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("PREVIEW_GEOMETRY_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _surface_edits() -> void:
	var doc := Document.new()
	var stage := Node3D.new()
	root.add_child(stage)
	# The first cell starts with a singleton of another finish. That
	# singleton still determines the order of the two resulting batches.
	for x: int in [-94, 8, 16, -80, -70, 105, 113]:
		doc.add_surface({"style": "brick" if x == -94 else "stone", "rect": [x, 0, x + 3, 4]})
	_check(doc.bind_stage(stage) == OK, "Bind editable paving")
	var preview := Preview.new()
	preview.refresh(doc)
	doc._content.add_child(preview)
	var middle := preview.get_child(1)
	var far := preview.get_child(2)
	var slab := doc.node_for("surface", 1)
	doc.select("surface", 1)
	preview.select(slab)
	doc.remove("surface", 0)
	preview.refresh(doc)
	preview.select(slab)
	_check(preview._active == middle and preview.get_child(0) == middle and not middle.visible
			and preview.get_child(2) == far, "Deleting an earlier row preserves selection and reorders intact cells")
	doc.undo()
	preview.refresh(doc)
	_check(preview.get_child(1) == middle and preview.get_child(2) == far, "Reinsert the first slab in document order")
	var west := preview.get_child(0)
	doc.set_transform("surface", 1, Vector3(99, .15, 2), 0)
	preview.refresh(doc)
	_check(preview.get_child(0) == west and preview.get_child(1).get_meta(&"pieces") ==
			[slab, doc.node_for("surface", 5), doc.node_for("surface", 6)] and doc.node_for("surface", 2).visible,
			"A move restores a singleton and inserts the slab before later neighbours")
	var id := slab.get_instance_id()
	doc.set_surface_style(1, "lawn")
	preview.refresh(doc)
	_check(not is_instance_valid(slab) and not preview._groups.has(id) and doc.node_for("surface", 1).visible,
			"Replacing a batched slab with a planted lawn releases the previous mapping")
	doc.undo()
	doc.undo()
	preview.refresh(doc)
	_check(preview.get_child_count() == 3 and preview._groups.size() == 6, "Recover all paving after two missed edits")
	var refresh := preview.refresh.bind(doc)
	doc.changed.connect(func() -> void: doc.set_surface_style(3, "gravel"), CONNECT_ONE_SHOT)
	doc.changed.connect(refresh)
	doc.set_surface_style(1, "gravel")
	doc.changed.disconnect(refresh)
	_check(preview.get_child_count() == 1 and preview._groups.size() == 2 and doc.node_for("surface", 4).visible,
			"A nested edit invalidates both affected cells")
	_check(doc.new_empty() == OK and not is_instance_valid(preview) and doc.surface_change.is_empty(),
			"Changing the plan discards the paving index")
	stage.free()


func _object_edits() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var doc := Document.new()
	var first := doc.add_object("palisade_bench", Vector3.ZERO)
	var second := doc.add_object("marina_streetlamp", Vector3(12, 0, 0))
	_check(doc.bind_stage(stage) == OK, "Bind a plan with two editable objects")
	var preview := CountedPreview.new()
	preview.refresh(doc)
	doc._content.add_child(preview)
	var bench := doc.node_for("object", first)
	var lamp := doc.node_for("object", second)
	doc.set_object_scale(second, 1.3)
	preview.refresh(doc)
	_check(preview.visited == [lamp] and is_equal_approx(lamp.get_meta(&"preview_scale"), 1.3),
			"Rescale only the edited prop")
	preview.visited.clear()
	doc.set_object_scale(first, 1.6)
	doc.set_object_scale(second, .8)
	preview.refresh(doc)
	_check(preview.visited == [bench, lamp] and is_equal_approx(bench.get_meta(&"preview_scale"), 1.6)
			and is_equal_approx(lamp.get_meta(&"preview_scale"), .8), "Recover every edit after a missed refresh")
	preview.visited.clear()
	doc.remove("object", first)
	preview.refresh(doc)
	doc.undo()
	preview.refresh(doc)
	_check(preview.visited.is_empty() and not is_instance_valid(bench) and doc.node_for("object", second) == lamp
			and doc.node_for("object", first).has_meta(&"preview_scale"), "Removing and restoring an earlier row keeps later props intact")
	stage.free()


func _release_last_placement(app: Editor, book: int, previous: bool) -> void:
	var doc := app.doc
	var model := doc.node_for("object", book)
	var first := model.find_child("StreetBuilding", true, false) as MeshInstance3D
	var wall := model.find_children("*", "OccluderInstance3D", true, false).front() as OccluderInstance3D
	var mesh_ref: WeakRef = weakref(first.mesh)
	var wall_ref: WeakRef = weakref(wall.occluder)
	var other := doc.add_object("paper_nautilus", Vector3(-80, 0, -40))
	var second := doc.node_for("object", other).find_child("StreetBuilding", true, false) as MeshInstance3D
	_check(second.mesh == first.mesh and doc.remove("object", other)
			and mesh_ref.get_ref() == first.mesh and wall_ref.get_ref() == wall.occluder,
			"Keep shared levels and walls until the final placement is gone")
	_check(doc.remove("object", book) and doc.preview_buildings._cache.is_empty()
			and app._geometry._occluders.is_empty() and not mesh_ref.get_ref() and not wall_ref.get_ref()
			and app.viewport.use_occlusion_culling == previous,
			"Removing the last building releases derived meshes, walls and owned culling")
	_check(doc.undo() and app.viewport.use_occlusion_culling
			and doc.node_for("object", book).find_child("StreetBuilding", true, false) != null,
			"Undo recreates the released geometry")


func _play_copy(app: Editor, book: int, item: int) -> void:
	app.modes.open("play_plan")
	var game = app.modes.current
	_check(game != null, "Play a large plan with a selected prop")
	if not game:
		return
	var plan: Document = game.district.plan
	for index in [book, item]:
		var before := app.doc.node_for("object", index)
		var after := plan.node_for("object", index)
		var names := ["StreetBuilding", "DistantBuilding", "NearShadows"] if index == book else ["DistantProp", "NearShadows"]
		for label: String in names:
			var source := before.find_child(label, true, false) as MeshInstance3D
			var copy := after.find_child(label, true, false) as MeshInstance3D
			_check(source and copy and source != copy and source.mesh == copy.mesh,
					"Share mesh data without sharing scene nodes for " + label)
			if not source or not copy: continue
			if label == "DistantProp":
				_check(source.visibility_range_end == 0 and copy.visibility_range_end > 0,
						"Selection in the editor cannot change the gameplay visibility range")
			copy.hide()
			_check(source.visible, "Hiding a gameplay node leaves its editor counterpart visible")
	var extra := app.doc.catalog.instantiate_object("paper_nautilus")
	var original := extra.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	original.mesh = original.mesh.duplicate()
	var local: Preview.BuildingLod = app.doc.preview_buildings.play_copy()
	local.attach(extra)
	var rebuilt := extra.find_child("StreetBuilding", true, false) as MeshInstance3D
	var saved := app.doc.node_for("object", book).find_child("StreetBuilding", true, false) as MeshInstance3D
	_check(rebuilt and saved and rebuilt.mesh != saved.mesh
			and not app.doc.preview_buildings._cache.has(original.mesh),
			"A different source mesh builds its own levels without expanding the editor cache")
	extra.free()
	game.request_return()
	for i in 3:
		await process_frame
	_check(app.visible and not app.modes.current and app.doc.node_for("object", book).is_inside_tree(),
			"Returning releases the copy and keeps the editor model")
