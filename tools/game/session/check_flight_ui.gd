extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Air := preload("res://scripts/game/transit/aircraft.gd")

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


func _run() -> void:
	screen.size = Vector2i(1280, 720)
	root.add_child(screen)
	screen.add_child(game)
	game.drive_prefs_path = ""
	_check(game.start(Session.Document.new(), false) == OK, "Start a playable plan")
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	_check(not game.ui.flight.visible, "No flight instruments while walking")
	for id in ["aster_sj90", "oriole_h3"]:
		_check(game.select_vehicle(id), "Choose " + id)
		var craft := game.player.vehicle as Air
		var info := craft.flight_info()
		var ui := game.ui
		var hud := ui.flight
		_check(hud.visible and not ui._speedometer.visible and hud._title.text == game.fleet.entries[id].title,
				"Flight instruments replace the car speedometer on " + id)
		_check(ui._commands.contains("Num 8/5 · ↑/↓") and ui._commands.contains("Num 4/6 · ←/→")
				and ui._commands.contains("A/D") and not ui._commands.contains("Shift"), "Two control layouts on " + id)
		_check(hud._phase.text == "Взлёт" and hud._advice.text.contains("W"), "Takeoff instructions on " + id)
		for size in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
			screen.size = size
			await process_frame
			await process_frame
			_layout(id)
		if info.rotorcraft:
			_check(ui._commands.contains("зависнуть"), "Hover assist shown only on a helicopter")
			info.merge({"grounded": false, "altitude": 3.28, "vertical_speed": -1.6}, true)
			hud.update_instruments(hud._title.text, 6.0, info)
			_check(hud._phase.text == "Посадка" and hud._climb.text == "↓1,6" and hud._altitude.text == "3,3",
					"Descent direction, landing help and precision near the pad")
			info.vertical_speed = -5.0
			hud.update_instruments(hud._title.text, 18.0, info)
			_check(hud._advice.text.contains("Отпустите S"), "Warn about a fast descent close to the ground")
			info.vertical_speed = 0.0
			hud.horizon.set_attitude(Basis(Vector3.RIGHT, -0.55))
			hud.update_instruments(hud._title.text, 25.0, info)
			_check(not hud._tip_panel.visible, "No forward pitch prompt while already pitched forward")
		else:
			_jet(craft)
			_boundary(craft)
			_horizon()
			_impact(craft)
		game.reset_active()
		_check(hud._phase.text == "Взлёт" and hud._altitude.text == "0" and not hud._boundary.get_parent().visible,
				"Reset clears landing or boundary notices on " + id)
		game.return_home()
		_check(not hud.is_visible_in_tree() and not ui._speedometer.visible, "Hide instruments when leaving " + id)
	_check(game.select_vehicle("juniper") and game.ui.drive.is_visible_in_tree() and not game.ui._speedometer.visible
			and not game.ui.flight.visible
			and game.ui._commands == Session.DRIVE, "Restore the car HUD")
	game.ui.drive_toggle.button_pressed = false
	game._update_hud()
	_check(not game.ui.drive.is_visible_in_tree() and not game.ui._speedometer.visible,
			"Restore clean driving view")
	screen.free()
	for block in 12:
		OS.delay_msec(12)
		await process_frame
	print("FLIGHT_UI_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _layout(id: String) -> void:
	var ui := game.ui
	var zoom := screen.size.y / 720.0
	var label := "%s %s" % [id, screen.size]
	_check(is_equal_approx(ui._root.scale.x, zoom)
			and ui._movement.get_parent().get_global_rect().end.x < screen.size.x,
			"Control bar fits " + label)
	var tip := ui.flight._tip_panel
	var instruments := ui.flight.horizon.get_parent().get_parent() as Control
	var action := ui._interaction.get_global_rect()
	_check(action.position.x > tip.get_global_rect().end.x and instruments.get_global_rect().position.x > action.end.x,
			"Exit prompt, flight tip and instruments do not overlap " + label)
	var bounds := instruments.get_global_rect()
	_check(bounds.end.y < ui._movement.get_global_rect().position.y and bounds.end.x < screen.size.x
			and bounds.position.y > screen.size.y * 0.70, "Flight display stays below the sight line " + label)


func _jet(craft: Air) -> void:
	var hud := game.ui.flight
	var info := craft.flight_info()
	_check(hud._advice.text.contains(str(ceili(info.takeoff_kmh))) and game.ui._commands.contains("тормоз"),
			"The runway cue uses this model's rotation speed")
	info.power = 1.0
	hud.update_instruments("Aster LX", info.takeoff_kmh + 1.0, info)
	_check(hud._phase.text == "Отрыв" and hud._advice.text.contains("↓"), "Show when to lift the nose")
	info.merge({"grounded": false, "altitude": 186.2, "vertical_speed": 5.1, "power": 0.63}, true)
	hud.update_instruments("Aster LX", 151.7, info)
	_check(hud._speed.text == "152" and hud._altitude.text == "186" and hud._climb.text == "↑5,1"
			and hud._power.value == 63 and hud._percent.text == "63%", "Units and climb direction")
	_check(not hud._tip_panel.visible, "No persistent tutorial during normal flight")
	hud.horizon.set_attitude(Basis(Vector3.FORWARD, PI))
	hud.update_instruments("Aster LX", 151.7, info)
	_check(hud._tip_panel.visible and hud._phase.text == "Переворот", "Inverted recovery prompt")
	info.stall = true
	hud.update_instruments("Aster LX", 80.0, info)
	_check(hud._phase.text == "Сваливание" and hud._advice.text.contains("W"), "Stall takes priority over tips")


func _boundary(craft: Air) -> void:
	var alert := game.ui.flight._boundary
	_check(not game.ports.out_of_bounds(Vector3(2500, 1050, -3050))
			and game.ports.out_of_bounds(Vector3(-2501, 200, 0))
			and game.ports.out_of_bounds(Vector3(0, 100, 2151)), "Original Juniper limits")
	craft.global_position = Vector3(0, 280, -2100)
	craft.velocity = Vector3.FORWARD * 88.0
	game._update_hud()
	_check(alert.is_visible_in_tree() and alert.text.contains("950 м") and alert.text.contains("позади"),
			"Allow a jet time to turn before reaching the north edge")
	craft.velocity = Vector3.BACK * 88.0
	game._update_hud()
	_check(not alert.is_visible_in_tree(), "Advisory clears on a safe course")
	craft.global_position = Vector3(-2420, 300, 0)
	game._update_hud()
	_check(alert.text.contains("справа"), "Direction home is relative to the nose")
	craft.global_position = Vector3(0, 1000, 0)
	game._update_hud()
	_check(alert.text.contains("потолка"), "Warn before the altitude limit")
	game.pause_game()
	_check(not alert.is_visible_in_tree() and not game.ui.flight.is_visible_in_tree(), "No flying HUD on pause")
	game.resume()


func _horizon() -> void:
	var dial := game.ui.flight.horizon
	for axis in [Vector3.RIGHT, Vector3.FORWARD]:
		var smooth := true
		var previous := Vector3.UP
		for degree in 361:
			var frame := Basis(Vector3.UP, 1.1) * Basis(axis, deg_to_rad(degree))
			dial.set_attitude(frame)
			smooth = smooth and dial.up.distance_to(previous) < 0.02 and (frame * dial.up).is_equal_approx(Vector3.UP)
			previous = dial.up
			if degree == 180:
				_check(dial.up.is_equal_approx(Vector3.DOWN), "Sky is below the marker when inverted")
		_check(smooth, "Continuous horizon through a full turn around " + str(axis))


func _impact(craft: Air) -> void:
	game.reset_active()
	craft.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(0, 9.0, -40))
	craft.grounded = false
	craft.velocity = Vector3(0, -12.0, -38.0)
	for tick in 90:
		craft.drive({}, 1.0 / 60.0)
		if craft.flight_info().crashed:
			break
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	game._input(key)
	game._update_hud()
	var hud := game.ui.flight
	_check(craft.flight_info().crashed and not game.ui._interaction.visible and game._hint().is_empty()
			and hud._phase.text == "Авария" and hud._advice.text.contains("R"), "F after an inverted impact only suggests R")
	key.physical_keycode = KEY_R
	game._input(key)
	_check(not craft.flight_info().crashed and hud._phase.text == "Взлёт", "R clears the crash prompt")
