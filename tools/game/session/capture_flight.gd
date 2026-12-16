extends SceneTree

## godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tools/game/session/capture_flight.gd
## Options after -- are --ground for the starting views, --qhd for a native
## 2560x1440 render independent of desktop work area, and a list of model IDs.
const Session := preload("res://scripts/game/session.gd")
const Air := preload("res://scripts/game/transit/aircraft.gd")
const DT := 1.0 / 60.0
const WARMUP := 12
var game := Session.new()
var screen: Viewport
var aircraft: Air
var folder := ""
var frames := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Flight captures require a display")
		quit(1)
		return
	var renderer := RenderingServer.get_current_rendering_method()
	var args := OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	screen = root
	if "--qhd" in args:
		var native := SubViewport.new()
		native.size = Vector2i(2560, 1440)
		native.msaa_3d = root.msaa_3d
		native.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(native)
		screen = native
	var size := Vector2i(screen.get_visible_rect().size)
	folder = "res://.godot/flight/%s/%dx%d" % [renderer, size.x, size.y]
	DirAccess.make_dir_recursive_absolute(folder)
	screen.add_child(game)
	if game.start(null, false) != OK:
		push_error("Could not start play mode")
		quit(1)
		return
	root.focus_exited.disconnect(game._focus_lost)
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	game.player.set_process_unhandled_input(false)
	print("FLIGHT_CAMERA ", renderer, " ", size, " ", RenderingServer.get_video_adapter_name(),
			" warmup_frames=", WARMUP)
	var models := Air.AIRFRAMES.keys().filter(func(id: String) -> bool: return id in args)
	for id: String in Air.AIRFRAMES if models.is_empty() else models:
		if not game.select_vehicle(id):
			failures += 1
			continue
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		aircraft = game.player.vehicle
		await physics_frame
		_drive({}, 12)
		await _views("day")
		if "--ground" in args:
			continue
		if aircraft.flight_info().rotorcraft:
			await _helicopter()
		else:
			await _jet()
	game.free()
	if screen != root:
		screen.free()
	# Let the audio thread release stopped WAV streams at fixed FPS.
	for block in 12:
		OS.delay_msec(12)
		await process_frame
	print("FLIGHT_CAPTURE ", JSON.stringify({"frames": frames, "failures": failures,
			"folder": ProjectSettings.globalize_path(folder)}))
	quit(0 if failures == 0 else 1)


func _helicopter() -> void:
	_drive({"lift": 1.0}, 245)
	_drive({"pitch": -1.0}, 110)
	_drive({}, 40)
	await _views("flight")
	_drive({"roll": -1.0, "steer": -1.0}, 34)
	await _views("turn")
	_drive({"brake": true}, 160)
	for i in 720:
		_drive({"brake": true, "lift": -1.0}, 1)
		if aircraft.flight_info().altitude < 5.0:
			break
	await _views("approach")


func _jet() -> void:
	for i in 600:
		_drive({"throttle": 1.0}, 1)
		if aircraft.speed_kmh() >= aircraft.flight_info().takeoff_kmh:
			break
	await _shot("rotate")
	_drive({"throttle": 1.0, "pitch": 1.0}, 42)
	_drive({}, 200)
	await _views("flight")
	_drive({"roll": -1.0}, 35)
	await _views("turn")
	for i in 220:
		_drive({"roll": -1.0}, 1)
		if aircraft.global_basis.y.y < 0.0 and absf(aircraft.global_basis.x.y) < 0.02:
			break
	await _views("inverted")
	_takeoff()
	for i in 720:
		var pitch := -1.0 if aircraft.global_basis.z.y < 0.08 else 0.0
		_drive({"throttle": -1.0, "pitch": pitch}, 1)
		if aircraft.flight_info().altitude < 10.0 and aircraft.velocity.y < 0.0:
			break
	await _views("approach")
	if aircraft.name == "aster_sj90":
		_takeoff()
		for i in 2400:
			_drive({}, 1)
			if not game._airfield_warning(aircraft).is_empty():
				break
		await _shot("boundary")
		for i in 900:
			_drive({"brake": true}, 1)
			if aircraft.flight_info().stall:
				break
		await _shot("stall")


func _takeoff() -> void:
	game.reset_active()
	for i in 540:
		var rotate: bool = aircraft.flight_info().altitude < 0.6
		_drive({"throttle": 1.0, "pitch": 1.0 if rotate else 0.0}, 1)


func _drive(input: Dictionary, ticks: int) -> void:
	for tick in ticks:
		aircraft.drive(input, DT)
		game.player.global_position = aircraft.global_position
		game.player.camera.ride(aircraft, false, DT)


func _views(label: String) -> void:
	await _shot(label)
	game.player.toggle_view()
	await _shot("first-" + label)
	game.player.toggle_view()


func _shot(label: String) -> void:
	# Freeze one simulation sample for both cameras and for shader warmup.
	game._update_hud()
	var info := aircraft.flight_info()
	var valid := not game.ports.out_of_bounds(aircraft.global_position)
	match label.trim_prefix("first-"):
		"day": valid = valid and info.grounded
		"rotate": valid = valid and info.grounded and aircraft.speed_kmh() >= info.takeoff_kmh
		"approach": valid = valid and not info.grounded and aircraft.velocity.y < 0.0 and info.altitude <= 10.0
		"turn": valid = valid and absf(aircraft.global_basis.x.y) > 0.20
		"inverted": valid = valid and aircraft.global_basis.y.y < -0.85
		"boundary": valid = valid and game.ui.flight._boundary.is_visible_in_tree()
		"stall": valid = valid and info.stall
		"flight": valid = valid and info.altitude > 10.0
	if not valid:
		failures += 1
		push_error("Unexpected flight condition for %s %s" % [aircraft.name, label])
	for i in WARMUP:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := screen.get_texture().get_image()
	var name := "%s-%s" % [aircraft.name, label]
	if not image or image.save_jpg("%s/%s.jpg" % [folder, name], 0.96) != OK:
		failures += 1
		push_error("Failed to save " + name)
	else:
		frames += 1
		print("FLIGHT_SHOT ", name, " camera=", game.player.camera.global_position, " at=",
				aircraft.global_position, " km/h=", snappedf(aircraft.speed_kmh(), 0.1),
				" up=", game.ui.flight.horizon.up, " ",
				game.ui.flight._phase.text if game.ui.flight._tip_panel.visible else "")
