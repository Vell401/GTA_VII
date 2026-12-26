extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/session/check_drive_hud.gd
const Session := preload("res://scripts/game/session.gd")
const Car := Session.Fleet.Car
const SIZES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(960, 720), Vector2i(2560, 1080)]

var prefs := "res://.godot/drive-hud-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var screen := SubViewport.new()
var game: Session
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	screen.push_input(key, true)
	key.pressed = false
	screen.push_input(key, true)


func _start() -> bool:
	game = Session.new()
	game.drive_prefs_path = prefs
	screen.add_child(game)
	var ok := game.start(Session.Document.new(), false) == OK
	_check(ok and not game.ui.drive.is_visible_in_tree(), "Start on foot without instruments")
	if not ok:
		return false
	var boarded := game.select_vehicle("juniper")
	_check(boarded, "Select a car for the dashboard checks")
	return boarded


func _run() -> void:
	screen.size = SIZES[0]
	root.add_child(screen)
	if _start():
		_check(game.ui.drive.is_visible_in_tree() and not FileAccess.file_exists(prefs),
				"First run enables instruments without writing preferences")
		await _layout()
		await _drive()
		await _menus()
		game.free()
		if _start():
			_check(not game.ui.drive_toggle.button_pressed and not game.ui.drive.is_visible_in_tree(),
					"Next session remembers the opt-out")
			game.ui.drive_toggle.button_pressed = true
			_check(game.ui.drive.load_enabled(), "Re-enabling also persists")
			var malformed := ConfigFile.new()
			malformed.set_value("display", "instruments", "Выкл")
			_check(malformed.save(prefs) == OK and game.ui.drive.load_enabled(),
					"An invalid setting type falls back to the default")
			await _electric()
	screen.free()
	if FileAccess.file_exists(prefs):
		DirAccess.remove_absolute(prefs)
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("DRIVE_HUD_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _layout() -> void:
	var ui := game.ui
	game._notice = "F  Выйти · %s · Конечная    Tab  Обратный рейс    R  В начало" % "Ш".repeat(32)
	game._notice_left = 2.0
	game._update_hud()
	for size in SIZES:
		screen.size = size
		await process_frame
		await process_frame
		var panel := ui.drive.get_global_rect()
		var map := ui.minimap.get_global_transform() * ui.minimap.hud_rect()
		_check(panel.position.x > size.x * .78 and panel.position.y > size.y * .74
				and panel.end.x < size.x and panel.end.y < size.y, "Lower right corner at " + str(size))
		_check(ui._interaction.is_visible_in_tree() and not panel.intersects(map)
				and not panel.intersects(ui._interaction.get_global_rect()), "Space for wrapped prompt at " + str(size))
		var boxes: Array[Rect2] = []
		var labels := 0
		for item in ui.drive.get_children():
			if not item is Control:
				continue
			var box: Rect2 = item.get_global_rect()
			if item is Label:
				labels += 1
				_check(panel.encloses(box), "Readout %s inside the dial at %s" % [item.text, size])
			else:
				# Auxiliary indicators sit above the instrument panel.
				_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(box) and not box.intersects(map)
						and not box.intersects(ui._interaction.get_global_rect()),
						"Space for %s at %s" % [item.name, size])
			_check(boxes.all(func(other): return not box.intersects(other)),
					"Clear space for %s at %s" % [item.name, size])
			boxes.append(box)
		_check(labels >= 4, "Gear, dial, speed and units present at " + str(size))
	screen.size = SIZES[0]
	game._notice_left = 0.0
	game._update_hud()


func _drive() -> void:
	var car := game.player.vehicle as Car
	var panel := game.ui.drive
	var field := panel._speed.get_rect()
	var body := panel.get_rect()
	var first := car.revs
	var peak := 0.0
	var match_drive := true
	var match_rpm := true
	var stable := true
	# Drive the actual chassis and automatic transmission on an empty test lot.
	game.player.set_physics_process(false)
	await physics_frame
	for i in 480:
		car.drive({"throttle": 1.0}, 1.0 / 60.0)
		# Compare the display with values from the same render frame. A new
		# body state is already synchronized at the next physics_frame signal.
		await process_frame
		var speed := roundi(car.speed_kmh())
		var gear := car.gear
		var revs := car.revs
		var rpm := car.rpm
		await physics_frame
		peak = maxf(peak, panel._revs)
		match_drive = match_drive and panel._speed.text == str(speed) \
				and panel._gear.text == "D%d" % gear and is_equal_approx(panel._revs, revs)
		match_rpm = match_rpm and panel._dial.text == "%d об/мин" % (roundi(rpm / 100.0) * 100)
		stable = stable and panel._speed.get_rect() == field and panel.get_rect() == body
		if car.speed_kmh() >= 105:
			break
	_check(car.speed_kmh() >= 105 and car.gear > 1 and match_drive, "Speed and gears follow the live drivetrain")
	_check(first > 0.0 and first < .3 and peak >= panel.REDLINE, "Idle and upper range use the engine scale")
	_check(match_rpm, "RPM follows the engine profile from idle through each shift")
	_check(stable, "Readout stays fixed from zero to three digits")
	_key(KEY_V)
	_key(KEY_L)
	_check(game.player.first_person and game.lighting.evening and panel.is_visible_in_tree(),
			"Instruments in the cockpit at night")
	_key(KEY_R)
	_check(panel._speed.text == "0" and panel._gear.text == "D1" and is_equal_approx(panel._revs, first),
			"Reset clears old speed, gear and revs immediately")
	game.player.set_physics_process(true)


func _menus() -> void:
	var ui := game.ui
	_key(KEY_M)
	_check(ui.minimap.expanded and not ui.drive.is_visible_in_tree(), "Map hides instruments")
	_key(KEY_TAB)
	_check(ui.transport_menu.visible and not ui.drive.is_visible_in_tree(), "Garage hides instruments")
	_key(KEY_ESCAPE)
	_check(ui.drive.is_visible_in_tree(), "Resume restores instruments")
	_key(KEY_ESCAPE)
	for button: Button in ui.pause_menu.find_children("*", "Button", true, false):
		if button.text == "Настройки":
			button.pressed.emit()
	ui.drive_toggle.grab_focus()
	for size in SIZES:
		screen.size = size
		await process_frame
		await process_frame
		var row := ui.drive_toggle.get_global_rect()
		var clear := not row.intersects(ui.time_slider.get_global_rect())
		for button: Button in ui.pause_menu.find_children("*", "Button", true, false):
			if button != ui.drive_toggle and button.is_visible_in_tree():
				clear = clear and not row.intersects(button.get_global_rect())
		_check(paused and not ui.drive.is_visible_in_tree() and ui.drive_toggle.is_visible_in_tree()
				and clear and Rect2(Vector2.ZERO, size).encloses(row), "Accessible setting at " + str(size))
	ui.drive_toggle.button_pressed = false
	game.resume()
	_check(not ui.drive.is_visible_in_tree() and FileAccess.file_exists(prefs), "Disable without leaving the seat")


func _electric() -> void:
	_check(game.select_vehicle("kelp"), "Choose the Kelp EV")
	var car := game.player.vehicle as Car
	var panel := game.ui.drive
	_check(panel._electric and panel._gear.text == "D" and panel._dial.text == "EV" and panel._revs == 0.0,
			"Single-speed electric drive has no idle revs")
	game.player.set_physics_process(false)
	for i in 60:
		car.drive({"throttle": -1.0}, 1.0 / 60.0)
		await physics_frame
	await process_frame
	var revs := car.revs
	await physics_frame
	_check(car.gear == -1 and panel._gear.text == "R" and panel._speed.text.to_int() > 0
			and is_equal_approx(panel._revs, revs) and panel._revs > 0, "Reverse and EV motor speed")
	game.player.set_physics_process(true)
	game.reset_active()
	for i in 10:
		await physics_frame
	_key(KEY_F)
	for i in 3:
		await physics_frame
	_check(not game.player.vehicle and not panel.is_visible_in_tree(), "Leave the car with F")
	_check(game.select_vehicle("brisa_runabout") and not panel.is_visible_in_tree(), "No dashboard on a boat")
