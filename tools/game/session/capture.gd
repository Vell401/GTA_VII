extends SceneTree

## godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tools/game/session/capture.gd
## Append -- --quick for the start, pause menu, garage and driving views only.
const Session := preload("res://scripts/game/session.gd")
const VIEWS := [
	["bakehouse", Vector3(16, 1.81, -9.4), Vector3(25, 2.4, 16)],
	["frontage-08m", Vector3(24, 1.81, -9.4), Vector3(33, 2.4, 16)],
	["frontage-16m", Vector3(32, 1.81, -9.4), Vector3(41, 2.4, 16)],
]
const TRANSPORT := ["brisa_runabout", "madrigal", "aster_sj90", "oriole_h3", "ocean_line_train"]
const LOOP := [
	["ring-west", Vector3(-85, 0.175, -9.8), Vector3(-161, 2.4, 0)],
	["ring-east", Vector3(84, 0.175, 9.8), Vector3(169, 2.4, 0)],
	["quay", Vector3(40, 0.165, 259), Vector3(34, 1.1, 268)],
]
const WARMUP := 12
var game := Session.new()
var output := ""
var frames := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Game captures require a display")
		quit(1)
		return
	var renderer := RenderingServer.get_current_rendering_method()
	output = "res://.godot/game-session/" + renderer
	if root.size != Vector2i(1280, 720):
		output += "-%dx%d" % [root.size.x, root.size.y]
	DirAccess.make_dir_recursive_absolute(output)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(game)
	game.drive_prefs_path = ""
	if game.start(null, false) != OK:
		push_error("Session failed to start")
		quit(1)
		return
	# Keep the scripted shots deterministic when the capture window loses focus.
	root.focus_exited.disconnect(game._focus_lost)
	game.player.set_process_unhandled_input(false)
	var quick := "--quick" in OS.get_cmdline_user_args()
	print("SESSION_CAMERA ", renderer, " ", root.size, " ", RenderingServer.get_video_adapter_name(),
		" warmup_frames=", WARMUP, " feet=", game.player.global_position, " route=", game.district.home)
	for evening in [false, true]:
		game.lighting.set_evening(evening)
		var time := "evening" if evening else "day"
		game.return_home()
		_view(false)
		await _shot("start-" + time)
		if not evening:
			game.pause_game()
			await _shot("pause")
			game.open_transport()
			await _shot("transport")
			game.resume()
		_view(true)
		await _shot("start-first-" + time)
		if not quick:
			if game.player.try_enter():
				await _shot("mesa-first-" + time)
				_view(false)
				await _shot("mesa-" + time)
			else:
				push_error("Cannot enter the motorhome from the start")
				failures += 1
			await _street_views(time)
		_view(false)
		if not game.select_vehicle("juniper"):
			failures += 1
			continue
		await _shot("juniper-" + time)
		_view(true)
		await _shot("juniper-first-" + time)
		_view(false)
		_throttle(true)
		for i in 115:
			await physics_frame
		await _shot("drive-" + time)
		_throttle(false)
		print("SESSION_DRIVE ", game.player.vehicle.global_position, " km/h=", game.player.vehicle.speed_kmh())
		if quick:
			break
		for id in TRANSPORT:
			if not game.select_vehicle(id):
				failures += 1
				continue
			await _shot("%s-%s" % [id, time])
			_view(true)
			await _shot("%s-first-%s" % [id, time])
			_view(false)
	game.free()
	print("GAME_SESSION_CAPTURE ", JSON.stringify({"frames": frames, "failures": failures,
		"folder": ProjectSettings.globalize_path(output), "renderer": renderer}))
	quit(0 if failures == 0 else 1)


func _street_views(time: String) -> void:
	game.return_home()
	_view(true)
	for offset in [0, 8, 16]:
		var feet := Vector3(-38 + offset, 0.172, -9.55)
		game.player.spawn_at(feet, feet + Vector3(20, 1.65, 2.8))
		await _shot("walk-%02dm-%s" % [offset, time])
	for view: Array in LOOP:
		game.player.spawn_at(view[1], view[2])
		await _shot(view[0] + "-" + time)
	game.player.enabled = false
	game.ui.hide()
	var camera := game.player.camera
	camera.fov = 52
	for view: Array in VIEWS:
		camera.look_at_from_position(view[1], view[2], Vector3.UP)
		await _shot(view[0] + "-" + time)
	game.ui.show()
	game.return_home()


func _view(first: bool) -> void:
	if game.player.first_person != first:
		game.player.toggle_view()


func _throttle(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_W
	event.physical_keycode = KEY_W
	event.pressed = pressed
	Input.parse_input_event(event)


func _shot(title: String) -> void:
	for i in WARMUP:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not image or image.save_jpg("%s/%s.jpg" % [output, title], 0.96) != OK:
		failures += 1
		push_error("Failed to save " + title)
	else:
		frames += 1
		print("SESSION_SHOT ", title, " ", game.player.camera.global_position)
