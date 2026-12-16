extends SceneTree

## Walk past the same shopfronts in both renderers. The district's visitor
## is disabled by photo mode so all views use the playable camera.
const District := preload("res://tools/architecture/district.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Car := preload("res://scripts/game/cars/car.gd")
var _directory: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var renderer := RenderingServer.get_current_rendering_method()
	_directory = "res://.godot/game-player/" + renderer + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_directory))
	var district := District.new()
	district.photo_mode = true
	root.add_child(district)
	var player := Player.new()
	district.add_child(player)
	district.lighting.follow(player.camera, district.emitters, null)
	for i in 3:
		var feet := Vector3(-8.0 + i * 8.0, 0.3, 10.1)
		player.spawn_at(feet, feet + Vector3(12, 1.65, 0))
		await _ticks(14)
		player.enabled = false
		var speed := [0.0, Player.WALK, Player.RUN]
		for frame in 26:
			player._avatar.animate(Vector3.RIGHT * speed[i], true, 1.0 / 60.0)
		await _save(["idle", "walk", "run"][i])
		player.toggle_view()
		await _save("eye-" + str(i))
		player.toggle_view()
		if i == 2:
			player.camera.turn(Vector2(1110, 55), false, false)
			player.camera.follow(player.global_position, false, 0)
			await _save("front")
		player.enabled = true
	var car := Car.new()
	car.configure("juniper")
	district.add_child(car)
	car.reset_at(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(2, 0.15, 2.4)))
	player.board(car)
	await _ticks(35)
	await _save("car")
	player.toggle_view()
	await _save("cab")
	print("GAME_PLAYER_CAPTURE ", renderer, " ", root.size, " ", RenderingServer.get_video_adapter_name())
	quit()


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _save(frame: String) -> void:
	for i in 8:
		await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_jpg(_directory + frame + ".jpg", 0.95)
	if error != OK:
		quit(error)
