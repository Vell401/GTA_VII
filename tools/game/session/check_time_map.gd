extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Clock := Session.Clock
var game := Session.new()
var screen := SubViewport.new()
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _key(code: Key, echo := false) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	key.echo = echo
	screen.push_input(key, true)
	key.pressed = false
	screen.push_input(key, true)


func _run() -> void:
	screen.size = Vector2i(1280, 720)
	root.add_child(screen)
	screen.add_child(game)
	var plan := Session.Document.new()
	plan.title = "Лагуна"
	plan.add_road("avenue_straight_32", Vector3(412, 0, 85))
	var counter := Session.Overlay.FpsCounter.new(false)
	var error := game.start(plan, true, counter, 12 * 60 + 17)
	if not counter.get_parent():
		counter.free()
	_check(error == OK, "Start a custom plan")
	if error == OK:
		game.set_physics_process(false)
		game.player.set_physics_process(false)
		await _settings()
		await _navigation()
		await _blocked_exit()
		await _flight()
		_key(KEY_M)
		_check(paused, "Open the map before returning to the editor")
	screen.free()
	_check(not paused, "Closing a session with an open map restores the host")
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("TIME_MAP_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _settings() -> void:
	var ui := game.ui
	var time := ui.time_slider
	_check(not game.lighting.evening and time.readout.text == "12:17", "Minutes override the evening preset")
	_check(ui.minimap.is_visible_in_tree() and not ui.minimap.expanded, "Map visible on the first frame")
	_key(KEY_ESCAPE)
	for button: Button in ui.pause_menu.find_children("*", "Button", true, false):
		if button.text == "Настройки":
			button.pressed.emit()
		elif button.text in ["Приборы в полёте", "Подсказки действий"]:
			button.button_pressed = true
	ui.fps_toggle.button_pressed = true
	await process_frame
	await process_frame
	_check(paused and time.is_visible_in_tree() and not ui.minimap.visible, "Time slider in pause settings")
	_check(not time.get_global_rect().intersects(ui.fps_toggle.get_global_rect()), "Time and FPS controls fit")
	time.slider.grab_focus()
	_key(KEY_RIGHT)
	_check(game.time_minutes == 12 * 60 + 18 and time.readout.text == "12:18", "Arrow adjusts one minute")
	var day := game.lighting._sun.global_transform
	time.slider.value = 1439
	_check(paused and game.time_minutes == 1439 and time.readout.text == "23:59"
			and game.lighting.evening and not day.is_equal_approx(game.lighting._sun.global_transform),
			"Preview lighting while the simulation stays paused")
	_key(KEY_L)
	_check(time.slider.value == Clock.DAY_MINUTES and not game.lighting.evening, "L synchronizes the slider")
	time.slider.value = 0
	_key(KEY_M)
	_check(time.readout.text == "00:00" and paused and not ui.minimap.visible, "Settings keep focus at midnight")
	game.resume()
	_check(game.time_minutes == 0 and not paused, "Keep the selected minute after resume")


func _navigation() -> void:
	var ui := game.ui
	var map := ui.minimap
	var bottom := (ui._interaction.get_parent() as Control).get_global_rect().end.y
	game._notice = "F  Выйти · %s · Конечная    Tab  Обратный рейс    R  В начало" % "Ш".repeat(32)
	game._notice_left = 1.0
	game._update_hud()
	await process_frame
	await process_frame
	var prompt := ui._interaction.get_global_rect()
	_check(prompt.position.x > map.hud_rect().end.x and prompt.end.x < screen.size.x,
			"Wide station prompts stay between the map and the right edge")
	_check(ui._prompt.get_line_count() > 1 and prompt.end.y <= bottom,
			"Wide station prompts wrap upward within the original bottom margin")
	var at := game.player.global_position + Vector3(6, 0, 3)
	game.player.global_position = at
	_key(KEY_M)
	_check(paused and map.expanded and not ui.hud.visible and not game.player.enabled
			and map.location.is_equal_approx(Vector2(at.x, at.z)), "M freezes the world at the latest position")
	_key(KEY_M, true)
	for code: Key in [KEY_V, KEY_R, KEY_L, KEY_SPACE]:
		_key(code)
	root.focus_exited.emit()
	_check(map.expanded and paused and not game.player.first_person and game.time_minutes == 0
			and game.player.global_position.is_equal_approx(at), "Map consumes gameplay shortcuts and survives focus loss")
	_key(KEY_ESCAPE)
	_check(not paused and game.player.enabled and map.visible and not map.expanded, "Esc returns directly to play")
	_key(KEY_M)
	_key(KEY_M)
	_check(not paused and not map.expanded, "M also closes the map")
	_key(KEY_M)
	_key(KEY_TAB)
	_key(KEY_M)
	_check(paused and ui.transport_menu.visible and not map.visible and not map.expanded, "Garage owns the keyboard")
	_key(KEY_ESCAPE)
	_check(not paused and map.visible, "Return from transport to the corner map")


func _blocked_exit() -> void:
	var ui := game.ui
	var bottom := (ui._interaction.get_parent() as Control).get_global_rect().end.y
	if not game.select_vehicle("ocean_line_train"):
		_check(false, "Board a train to test a blocked landing")
		return
	var train := game.player.vehicle as Session.Fleet.Train
	var obstacles := StaticBody3D.new()
	obstacles.collision_layer = 2
	game.ports.add_child(obstacles)
	obstacles.global_transform = train.global_transform
	for door in train.access_points():
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		box.position = door + Vector3.UP
		obstacles.add_child(box)
	await physics_frame
	var message := game.player.hint()
	_check(message == "Нет места для выхода", "All train landings are obstructed")
	# The demonstration line has no named terminal. Use a maximum-length station name.
	game._notice = "%s · %s · Конечная    Tab  Обратный рейс    R  В начало" % [message, "Щ".repeat(32)]
	game._notice_left = 1.0
	game._update_hud()
	await process_frame
	await process_frame
	var prompt := ui._interaction.get_global_rect()
	_check(ui._prompt.text == game._notice and ui._prompt.get_line_count() > 1
			and prompt.position.x > ui.minimap.hud_rect().end.x and prompt.end.x < screen.size.x
			and prompt.end.y <= bottom, "Blocked exit prompt wraps above the lower controls without clipping")
	game.return_home()


func _flight() -> void:
	var ui := game.ui
	var map := ui.minimap
	_check(game.select_vehicle("aster_sj90") and map.data.title == "Аэродром Juniper", "Show the airfield on dispatch")
	if not game.player.vehicle:
		return
	for size in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		screen.size = size
		await process_frame
		await process_frame
		var bounds := map.get_global_transform() * map.hud_rect()
		_check(bounds.position.x < size.x * .05 and bounds.position.y > size.y * .65 and bounds.end.y < size.y
				and not bounds.intersects(ui.flight._tip_panel.get_global_rect())
				and not bounds.intersects(ui._interaction.get_global_rect()), "Map clears flight guidance at " + str(size))
	game.player.vehicle.global_position.y = 1000
	game._update_hud()
	await process_frame
	var alert := ui.flight._boundary.get_parent() as Control
	_check(alert.is_visible_in_tree() and ui.fps_counter.is_visible_in_tree()
			and not alert.get_global_rect().intersects(ui.fps_counter.get_global_rect()), "Flight warning clears FPS")
	game.return_home()
	_check(map.data.title == game.district.plan.title and map.location.is_equal_approx(map.data.home),
			"Restore the plan and the starting point after a flight")
