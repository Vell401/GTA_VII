extends SceneTree

## Three eye-level approaches along Aster Avenue and the East Basin quay in the running city.
const City := preload("res://scenes/luma_bay.tscn")
const Terrain := preload("res://scripts/world/terrain.gd")
const Waterfront := preload("res://scripts/districts/waterfront.gd")


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var city := City.instantiate()
	root.add_child(city)
	city._hud.toggle_hud()
	city._explorer.set_physics_process(false)
	var renderer := RenderingServer.get_current_rendering_method()
	var before := "--before" in OS.get_cmdline_user_args()
	var evening := "--evening" in OS.get_cmdline_user_args()
	var suffix := "%s/%s-%s" % [renderer,
			"before" if before else "after", "evening" if evening else "day"]
	if "--intersection" in OS.get_cmdline_user_args():
		var crossing: Array[Vector3] = []
		for i in 3:
			var z := -637.5 + 7.0 * i
			crossing.append(Vector3(111.45, Terrain.surface_at(111.45, z) + .294 + 1.65, z))
		await _series(city, "res://.godot/street-crossing/" + suffix, crossing,
				Vector3(111.3, Terrain.surface_at(111.3, -618.9) + 1.12, -618.9))
		crossing.clear()
		for i in 3:
			var point := Vector2(111.45, -595.5 - 7.0 * i)
			var level: float = city._surface_y(point, Terrain.surface_at(point.x, point.y) + .62)
			crossing.append(Vector3(point.x, level + 1.65, point.y))
		await _series(city, "res://.godot/street-crossing-return/" + suffix, crossing,
				Vector3(110.75, Terrain.surface_at(110.75, -616.2) + 2.45, -616.2))
		print("STREET_CROSSING_REVIEW ", suffix)
		quit()
		return
	if "--neighborhoods" in OS.get_cmdline_user_args():
		await _neighborhoods(city, suffix)
		print("STREET_DISTRICT_REVIEW ", suffix)
		quit()
		return
	if "--quay-only" not in OS.get_cmdline_user_args():
		var street: Array[Vector3] = []
		for step in 3:
			var z := -579.0 + 7.0 * step
			street.append(Vector3(111.75, Terrain.surface_at(111.75, z) + .28 + 1.65, z))
		await _series(city, "res://.godot/street-stop/" + suffix, street,
				Vector3(115.6, Terrain.surface_at(115.6, -560.0) + 1.55, -560.0))
	var height := Waterfront.quay_floor() + .045
	var quay: Array[Vector3] = []
	for step in 3:
		quay.append(Vector3(1521.0 + 7.0 * step, height + 1.65, -881.3))
	await _series(city, "res://.godot/street-quay/" + suffix, quay, Vector3(1544, height + 1.10, -879.75))
	print("STREET_STOP_REVIEW ", suffix)
	quit()


func _neighborhoods(city: Node, suffix: String) -> void:
	# Footway in front of cottage L_04_06_0_3, set back from the central walk and driveway.
	var eyes: Array[Vector3] = []
	for i in 3:
		var x := -290.0 + 7.0 * i
		eyes.append(Vector3(x, Terrain.surface_at(x, 47.15) + .29 + 1.65, 47.15))
	await _series(city, "res://.godot/street-home/" + suffix, eyes,
			Vector3(-270.7, Terrain.surface_at(-270.7, 51.75) + 1.05, 51.75))
	var court := Waterfront.TIDE_COURT
	var floor_y := Waterfront._level(court, 44.0, 19.0)
	eyes.clear()
	for i in 3:
		eyes.append(Vector3(court.x + 20 - 7 * i, floor_y + 1.65, court.y + 8.5))
	await _series(city, "res://.godot/street-court/" + suffix, eyes,
			Vector3(court.x - 6, floor_y + 1.15, court.y + 3.8))


func _series(city: Node, destination: String, eyes: Array[Vector3], look: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination))
	for step in eyes.size():
		var eye := eyes[step]
		city._explorer.reveal(eye, look)
		city._streamer.warm_at(eye)
		var camera: Camera3D = city._explorer.camera
		camera.look_at_from_position(eye, look)
		for _warmup in 24:
			await RenderingServer.frame_post_draw
		var photo := root.get_texture().get_image()
		var error := photo.save_jpg("%s/approach-%d.jpg" % [destination, step], .94)
		if error != OK:
			push_error("Could not save " + destination)
			quit(error)
			return
