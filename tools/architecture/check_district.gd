extends SceneTree

## Check the playable scene via the player's inputs. Pass -- --capture for four in-game views.
const DistrictScene := preload("res://scenes/architecture_district.tscn")
const District := preload("res://tools/architecture/district.gd")
var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _require(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func _key(code: Key, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func _run() -> void:
	var district := DistrictScene.instantiate() as District
	root.add_child(district)
	await physics_frame
	await physics_frame
	var models := district.collection
	_require(models.get_child_count() == District.Architecture.MODELS.size(), "Collection size differs from the catalog")
	var footprints := {}
	for entry: Dictionary in District.Architecture.MODELS:
		var id: String = entry.id
		var node := models.get_node_or_null(NodePath(id)) as Node3D
		_require(node != null, "Missing building " + id)
		if not node:
			continue
		_require(not node.find_children("*", "CollisionShape3D", true, false).is_empty(), "Missing structure " + id)
		var mesh := node as MeshInstance3D
		if not mesh:
			mesh = node.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
		var box := mesh.global_transform * mesh.get_aabb()
		var footprint := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
		for placed: String in footprints:
			if not (District.FRONTAGES.has(placed) and District.FRONTAGES.has(id)):
				_require(not footprint.intersects(footprints[placed]), "Buildings overlap: %s and %s" % [id, placed])
		footprints[id] = footprint
	var player := district.explorer
	_require(player.flying and player.camera.current, "The scene must start with the flight camera")
	var initial := player.global_position
	Input.parse_input_event(_key(KEY_E))
	Input.flush_buffered_events()
	for i in 12:
		await physics_frame
	Input.parse_input_event(_key(KEY_E, false))
	Input.flush_buffered_events()
	_require(player.global_position.y > initial.y + .5, "Flight control did not lift the player")
	var capture := "--capture" in OS.get_cmdline_user_args()
	var folder := "res://.godot/architecture-tour/" + RenderingServer.get_current_rendering_method()
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var previous := Vector3.INF
	for index in 4:
		root.push_input(_key(KEY_1 + index))
		_require(not player.global_position.is_equal_approx(previous) and player.flying, "Viewpoint %d" % (index + 1))
		previous = player.global_position
		if capture:
			for i in 20:
				await RenderingServer.frame_post_draw
			var photo := root.get_texture().get_image()
			_require(photo.get_size() == root.size, "The rendered district does not fill the window")
			if "--tour-resolution=2560x1440" in OS.get_cmdline_user_args():
				_require(photo.get_size() == Vector2i(2560, 1440), "Expected a native 2560 x 1440 frame")
			_require(photo.save_jpg(folder + "/view-%d.jpg" % (index + 1), .92) == OK, "Could not save viewpoint")
	root.push_input(_key(KEY_F))
	_require(not player.flying, "Could not land in the district")
	root.push_input(_key(KEY_F))
	_require(player.flying, "Could not resume flight")
	var previous_evening := district.lighting.evening
	root.push_input(_key(KEY_L))
	_require(district.lighting.evening != previous_evening, "Day and evening did not switch")
	print("ARCHITECTURE_DISTRICT_CHECK ", JSON.stringify({"models": footprints.size(), "views": 4,
			"window": str(root.size), "errors": failures}))
	district.free()
	quit(0 if failures.is_empty() else 1)
