extends "res://tools/architecture/review.gd"

## Exercise the same selection, type filter, search and camera that the artist uses.
func _review() -> void:
	var browser := BrowserScene.instantiate() as Control
	root.add_child(browser)
	await process_frame
	var groups := browser.get_node("%Groups") as OptionButton
	var list := browser.get_node("%AssetList") as ItemList
	var search := browser.get_node("%Search") as LineEdit
	var types := browser.get_node("%ArchitectureTypes") as OptionButton
	var camera := browser.get_node("%Camera") as Camera3D
	var capture := "--capture" in OS.get_cmdline_user_args()
	var directory := "res://.godot/streetscape-preview/" + RenderingServer.get_current_rendering_method()
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	if "--streetscape" in OS.get_cmdline_user_args():
		_require(groups.get_selected_id() == Catalog.Group.STREETSCAPE, "Launcher did not select the street collection")
	groups.select(Catalog.Group.STREETSCAPE)
	groups.item_selected.emit(Catalog.Group.STREETSCAPE)
	var library: Dictionary = Catalog.StreetLibrary.MODELS
	_require(library.size() > 0 and list.item_count == library.size(), "Incomplete street library")
	var seen := {}
	var counts := {}
	for row in list.item_count:
		list.select(row)
		list.item_selected.emit(row)
		var entry: Dictionary = browser._entries[list.get_item_metadata(row)]
		var id: String = entry.id
		_require(library.has(id) and not seen.has(id), "Missing or duplicate " + id)
		seen[id] = true
		counts[entry.details] = int(counts.get(entry.details, 0)) + 1
		var bounds: AABB = browser._visual_bounds(browser._model)
		_require(bounds.is_finite() and bounds.has_volume() and absf(bounds.position.y) < .026,
				"Invalid street furniture bounds " + id)
		var imported: Node3D = browser._model.get_child(0)
		_require(imported.get_meta("street_id", "") == id, "Missing collision import metadata " + id)
		var step := float(library[id].get("snap_x", 0))
		if step > 0:
			_require(is_equal_approx(step, float(imported.get_meta("snap_x", 0))) and
					absf(bounds.size.x - step) <= maxf(.20, step * .14), "Invalid repeat interval " + id)
		var meshes: Array[Node] = imported.find_children("*", "MeshInstance3D", true, false)
		if imported is MeshInstance3D:
			meshes.append(imported)
		_require(not meshes.is_empty() and not browser.get_node("%Fit").disabled, "Missing mesh or camera " + id)
		for mesh: MeshInstance3D in meshes:
			for i in mesh.mesh.get_surface_count():
				_require(mesh.get_active_material(i) != null, "Missing material " + id)
		var colliders: Array[Node] = imported.find_children("*", "CollisionShape3D", true, false)
		_require(colliders.size() == int(library[id].collision_boxes), "Incomplete collision import " + id)
		for collider in colliders:
			_require(collider.shape is BoxShape3D and collider.get_parent() is StaticBody3D, "Invalid box " + id)
		if capture:
			browser.get_node("%GridToggle").button_pressed = false
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var photo := camera.get_viewport().get_texture().get_image()
			var frame := _screen_rect(camera, meshes, photo.get_size())
			_require(frame.has_area(), "Missing projected silhouette " + id)
			if frame.has_area():
				_require(photo.get_region(frame).save_png(directory + "/" + id + ".png") == OK, "Save " + id)
			if row == 0:
				_require(root.get_texture().get_image().save_jpg(directory + "/catalog.jpg") == OK, "Save catalog")
		await process_frame
	_require(types.item_count == counts.size() + 1, "Missing types in the selector")
	for i in range(1, types.item_count):
		types.select(i)
		types.item_selected.emit(i)
		_require(counts.get(types.get_item_metadata(i), -1) == list.item_count, "Incorrect type filter")
	types.select(0)
	types.item_selected.emit(0)
	if not seen.is_empty():
		search.text = str(seen.keys().back())
		search.text_changed.emit(search.text)
		_require(list.item_count == 1, "Can't find model by ID")
		groups.select(Catalog.Group.STREET)
		groups.item_selected.emit(Catalog.Group.STREET)
		_require(list.item_count == 1, "Missing from the general street group")
	search.clear()
	search.text_changed.emit("")
	_require(list.item_count == library.size(), "Street list differs from the published GLBs")
	groups.select(Catalog.Group.VEHICLES)
	groups.item_selected.emit(Catalog.Group.VEHICLES)
	_require(list.item_count > 0 and not browser.get_node("%Fit").disabled, "Vehicle preview failed")
	print("STREETSCAPE_REVIEW models=%d types=%d failures=%d" % [seen.size(), counts.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
