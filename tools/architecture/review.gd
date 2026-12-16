extends SceneTree

## Run headless for checks. Use -- --capture=id,id for selected thumbnails or
## -- --capture to rebuild the whole catalog, including its street approaches.
const BrowserScene := preload("res://scenes/asset_browser.tscn")
const Catalog := preload("res://tools/asset_browser_catalog.gd")
const Library := preload("res://scripts/buildings/architecture_library.gd")
# Street approaches in each artist's local coordinates, in metres.
const APPROACHES := {
	"citrus_market": [Vector3(4, 1.65, -12.2), Vector3(-.6, 2.0, -5.3)],
	"side_b_records": [Vector3(3.2, 1.65, -12.1), Vector3(-.6, 1.75, -4.8)],
	"cypress_firehouse": [Vector3(1.3, 1.65, -20.5), Vector3(-2.25, 2.85, -7.0)],
	"solstice_cinema": [Vector3(3.6, 1.65, -21.5), Vector3(-.7, 2.4, -12.9)],
	"aliso_court": [Vector3(5.1, 1.65, -8.7), Vector3(1.7, 1.85, -.2)],
	"pelican_ferry": [Vector3(7.5, 1.65, -20.5), Vector3(0, 3.25, -6.8)],
	"oyster_aquarium": [Vector3(5, 1.65, -12.2), Vector3(3.3, 3.0, -2.8)],
	"sunset_laundrette": [Vector3(-.25, 1.65, -9.6), Vector3(-2.8, 1.3, -2.5)],
}

var failures: PackedStringArray = []


func _initialize() -> void:
	_review.call_deferred()


func _require(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func _capture_selected(browser: Control, list: ItemList, directory: String) -> bool:
	var requested: Dictionary[String, bool] = {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			for id in arg.trim_prefix("--capture=").split(","):
				requested[id.strip_edges()] = true
	if requested.is_empty():
		return false

	var rows: Dictionary[String, int] = {}
	for row in list.item_count:
		var entry: Dictionary = browser._entries[list.get_item_metadata(row)]
		rows[entry.id] = row
	for id in requested:
		_require(rows.has(id), "Unknown capture ID '%s'" % id)
	if failures.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
		for id in requested:
			list.select(rows[id])
			list.item_selected.emit(rows[id])
			await _capture_card(browser, directory, id)
	print("CATALOG_CAPTURE requested=%d failures=%d" % [requested.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
	return true


func _capture_card(browser: Control, directory: String, id: String) -> void:
	browser.get_node("%GridToggle").button_pressed = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var camera := browser.get_node("%Camera") as Camera3D
	var photo := camera.get_viewport().get_texture().get_image()
	var meshes: Array[Node] = browser._model.find_children("*", "MeshInstance3D", true, false)
	var frame := _screen_rect(camera, meshes, photo.get_size())
	_require(frame.has_area(), "Asset is outside the viewport: " + id)
	if frame.has_area():
		_require(photo.get_region(frame).save_png(directory + "/" + id + ".png") == OK, "Could not save " + id)


func _review() -> void:
	var browser := BrowserScene.instantiate() as Control
	root.add_child(browser)
	await process_frame
	var groups := browser.get_node("%Groups") as OptionButton
	var list := browser.get_node("%AssetList") as ItemList
	var search := browser.get_node("%Search") as LineEdit
	var types := browser.get_node("%ArchitectureTypes") as OptionButton
	var fit := browser.get_node("%Fit") as Button
	var camera := browser.get_node("%Camera") as Camera3D
	var source_count := Library.MODELS.size()
	var capture := "--capture" in OS.get_cmdline_user_args()
	var directory := "res://.godot/architecture-preview/" + RenderingServer.get_current_rendering_method()
	if "--evening" in OS.get_cmdline_user_args():
		directory += "-evening"
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))

	groups.select(Catalog.Group.ARCHITECTURE)
	groups.item_selected.emit(Catalog.Group.ARCHITECTURE)
	if await _capture_selected(browser, list, directory):
		return
	_require(source_count > 0 and list.item_count == source_count, "The collection is empty or incomplete")
	var ids: Array[String] = []
	for row in list.item_count:
		list.select(row)
		list.item_selected.emit(row)
		var entry: Dictionary = browser._entries[list.get_item_metadata(row)]
		var model_id := String(entry.id)
		_require(not ids.has(model_id), "Duplicate architectural ID " + model_id)
		ids.append(model_id)
		var bounds: AABB = browser._visual_bounds(browser._model)
		_require(bounds.is_finite() and bounds.has_volume() and absf(bounds.position.y) < .02,
				"Invalid grounded preview bounds for " + model_id)
		_require(not fit.disabled and camera.position.is_finite(), "Camera could not frame " + model_id)
		var meshes := browser._model.find_children("*", "MeshInstance3D", true, false) as Array[Node]
		_require(not meshes.is_empty(), "Missing imported mesh for " + model_id)
		var colliders: Array[Node] = browser._model.find_children("*", "CollisionShape3D", true, false)
		_require(not colliders.is_empty(), "Missing structural collision for " + model_id)
		for collider: CollisionShape3D in colliders:
			_require(collider.get_parent() is StaticBody3D and collider.shape is ConcavePolygonShape3D,
					"Invalid imported collision on " + model_id)
		for mesh: MeshInstance3D in meshes:
			_require(mesh.mesh.get_surface_count() >= 1, "Missing surfaces on " + model_id)
			for i in mesh.mesh.get_surface_count():
				_require(mesh.get_active_material(i) != null, "Missing material on " + model_id)
		if capture:
			await _capture_card(browser, directory, model_id)
			if row == 0:
				_require(root.get_texture().get_image().save_jpg(directory + "/catalog.jpg", .92) == OK,
						"Could not save the catalog screen")
			if APPROACHES.has(model_id):
				await _capture_approach(browser, camera, directory, model_id)
		await process_frame

	if not ids.is_empty():
		for i in range(1, types.item_count):
			types.select(i)
			types.item_selected.emit(i)
			var kind := str(types.get_item_metadata(i))
			var expected := 0
			for model: Dictionary in Library.MODELS:
				if model.category == kind:
					expected += 1
			_require(list.item_count == expected and expected > 0, "Incorrect type filter: " + kind)
		types.select(0)
		types.item_selected.emit(0)
		search.text = ids.back()
		search.text_changed.emit(search.text)
		_require(list.item_count == 1, "Architecture search did not return its model")
		groups.select(Catalog.Group.BUILDINGS)
		groups.item_selected.emit(Catalog.Group.BUILDINGS)
		_require(list.item_count == 1, "Buildings filter did not include the collection")
		search.clear()
		search.text_changed.emit("")
		_require(list.item_count == Library.MODELS.size(), "Buildings list contains per-lot duplicates")
	groups.select(Catalog.Group.VEHICLES)
	groups.item_selected.emit(Catalog.Group.VEHICLES)
	_require(list.item_count > 0 and not fit.disabled, "Vehicle preview could not be restored")
	if "northspan_crossing" in ids:
		await _check_bridge()
	if "marina_bathhouse" in ids:
		await _check_pool()
	print("ARCHITECTURE_REVIEW models=%d failures=%d" % [ids.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_bridge() -> void:
	var bridge := load("res://assets/architecture/northspan_crossing.glb").instantiate() as Node3D
	bridge.position.x = 2000.0
	root.add_child(bridge)
	await physics_frame
	await physics_frame
	var origin := bridge.global_position
	var space := bridge.get_world_3d().direct_space_state
	var roadway := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			origin + Vector3(0, 15, 2), origin + Vector3(0, 9, 2)))
	_require(not roadway.is_empty() and absf(roadway.position.y - 12) < .20,
			"Northspan roadway does not support a vehicle at deck height")
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			origin + Vector3(0, 4, -20), origin + Vector3(0, 4, 20)))
	_require(below.is_empty(), "Northspan blocks passage below the free span")
	bridge.queue_free()


func _check_pool() -> void:
	var pool := load("res://assets/architecture/marina_bathhouse.glb").instantiate() as Node3D
	pool.position.x = 3000.0
	root.add_child(pool)
	await physics_frame
	await physics_frame
	var origin := pool.global_position
	var space := pool.get_world_3d().direct_space_state
	for mark: Vector2 in [Vector2(-8, 2.34), Vector2(6.4, .16)]:
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				origin + Vector3(mark.x, 3.7, -1), origin + Vector3(mark.x, 0, -1)))
		_require(not floor_hit.is_empty() and absf(floor_hit.position.y - mark.y) < .05,
				"Unexpected solid surface above the floor of Palisade pool")
	pool.queue_free()


func _capture_approach(browser: Control, camera: Camera3D, directory: String, model_id: String) -> void:
	var view: Array = APPROACHES[model_id]
	var model: Node3D = browser._model
	var frame_fov := camera.fov
	camera.fov = 58.0
	for step: int in [-1, 0, 1]:
		var eye: Vector3 = view[0] + Vector3.RIGHT * (7.0 * step)
		camera.look_at_from_position(model.to_global(eye), model.to_global(view[1]))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var path := "%s/%s-street-%d.jpg" % [directory, model_id, step + 1]
		_require(camera.get_viewport().get_texture().get_image().save_jpg(path, .93) == OK, "Could not save " + path)
	camera.fov = frame_fov
	browser._fit_view()


func _screen_rect(camera: Camera3D, meshes: Array[Node], size: Vector2i) -> Rect2i:
	# Tight silhouettes keep diagonal ramps and curved frontages readable on the contact sheet.
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for instance: MeshInstance3D in meshes:
		var pose := instance.global_transform
		for i in instance.mesh.get_surface_count():
			var vertices: PackedVector3Array = instance.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for point in vertices:
				var pixel := camera.unproject_position(pose * point)
				minimum = minimum.min(pixel)
				maximum = maximum.max(pixel)
	if not minimum.is_finite() or not maximum.is_finite():
		return Rect2i()
	var projected := Rect2(minimum, maximum - minimum)
	var height := maxf(projected.size.y, projected.size.x / 1.48) * 1.10
	var frame_size := Vector2(height * 1.48, height)
	frame_size *= minf(1.0, minf(size.x / frame_size.x, size.y / frame_size.y))
	var top_left := (projected.get_center() - frame_size * .5).clamp(Vector2.ZERO, Vector2(size) - frame_size)
	return Rect2i(top_left, frame_size).intersection(Rect2i(Vector2i.ZERO, size))
