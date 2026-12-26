extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Vehicles := preload("res://scripts/game/interactions/vehicles/provider.gd")
const Car := Vehicles.Car
const Crowd := preload("res://scripts/life/pedestrians.gd")
var game := Session.new()
var hub: Session.Interactions
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _ticks(count := 10) -> void:
	for i in count:
		await physics_frame


func _key(code: Key, down: bool, held := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = down
	if held:
		Input.parse_input_event(key)
	else:
		root.push_input(key, true)


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _hold() -> void:
	_key(KEY_E, true)
	await _ticks(25)
	_key(KEY_E, false)
	_check(paused and hub.menu.visible, "Hold for vehicle controls without firing the quick action")


func _select(id: String) -> void:
	for i in hub.menu._actions.size():
		if hub.menu._actions[hub.menu.cursor].id == id:
			_tap(KEY_ENTER)
			return
		_tap(KEY_DOWN)
	_check(false, "Missing action " + id)


func _approach(car: Car) -> void:
	var entry: Vector3 = car.access_points()[0]
	var at := car.to_global(entry + .02 * Vector3.UP)
	game.player.spawn_at(at, car.to_global(Vector3(0, 1.14, entry.z)))
	await _ticks()
	_check(game.player.is_on_floor() and hub.current.get("owner") == car, "Approach " + car.name)


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	var plan := Session.Document.new()
	plan.add_object("juniper", Vector3.ZERO)
	plan.add_object("arcflash", Vector3(12, 0, 0))
	plan.add_object("mesa_suntrail", Vector3(24, 0, 0))
	plan.presentation.walkers = [{"points": [[4, 0, -8], [4, 0, 6]], "lane": .12, "count": 6}]
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	if game.start(plan, false) != OK:
		push_error("Build parking test")
		quit(1)
		return
	hub = game.interactions
	await _ticks()
	_check(hub._focus.driver is Vehicles, "Vehicle provider installed")
	await _parked(game.district.find_car("juniper"))
	await _drive(game.district.find_car("juniper"))
	await _electric(game.district.find_car("arcflash"))
	await _coach(game.district.find_car("mesa_suntrail"))
	await _replace()
	_check(plan.objects.size() == 3 and not game.outing, "Temporary controls never edit the authored plan")
	game.free()
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("VEHICLE_ACTIONS_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _parked(car: Car) -> void:
	await _approach(car)
	_tap(KEY_E)
	_check(paused and hub.menu._title.text == car.get_meta(&"title"), "Identify the actual car")
	_select("specs")
	_check(not paused and hub.prompt._message.text.contains("кг"), "Show vehicle dimensions and weight")
	_tap(KEY_E)
	_select("remember")
	_check(not paused and hub._focus.driver._parked == car, "Remember an undriven car")
	game.ui.minimap.set_waypoint(Vector2(19, 8))
	_tap(KEY_I)
	_select("vehicle.find")
	_check(paused and game.ui.minimap.navigation.manual() == Vector2(19, 8), "Never overwrite a pin implicitly")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	_tap(KEY_I)
	_select("vehicle.find")
	_tap(KEY_ENTER)
	_check(not paused and game.ui.minimap.navigation.manual().is_zero_approx(), "Locate the remembered car")
	_check(game.ui.minimap.navigation.goal.is_equal_approx(car.global_position) and
			game.ui.minimap.navigation.waypoint_title == car.get_meta(&"title"),
			"Parking pins retain the model and the actual deck height")
	game.ui.minimap.clear_waypoint()


func _drive(car: Car) -> void:
	_tap(KEY_F)
	await _ticks()
	_check(game.player.vehicle == car and hub.current.get("driving", false), "F boards the highlighted car")
	var crowd := game.district.motion._contacts.promenade
	var voice_count := car.get_child_count()
	_tap(KEY_E)
	_tap(KEY_E)
	var source := car.get_node_or_null(^"Horn") as AudioStreamPlayer3D
	_check(source and source.stream.get_length() > .25 and car.get_child_count() == voice_count + 1,
			"One positional horn, rate-limited on a double tap")
	_check(crowd._heard_car and crowd._glancing, "A nearby walker glances at the horn")
	_key(KEY_W, true, true)
	_key(KEY_A, true, true)
	await _ticks(52)
	var steer := car.steering
	_tap(KEY_E)
	await _ticks(2)
	_check(car.speed_kmh() > 5 and absf(steer) > .05 and absf(car.steering - steer) < .1,
			"Tap keeps acceleration and steering")
	await _hold()
	_check(hub._near.size() == 1, "Driver cannot use nearby objects through glass")
	var pose := car.global_transform
	_select("remember")
	_check(paused and hub.menu.accept.disabled, "No parking action at speed")
	_key(KEY_A, false, true)
	_key(KEY_W, false, true)
	await _ticks()
	_check(car.global_transform.is_equal_approx(pose), "Selection freezes the moving vehicle")
	_tap(KEY_ESCAPE)
	await _ticks(45)
	_check(not paused and absf(car.steering) < .02, "Wheel recentres normally on release")
	_check(not crowd._heard_car and not crowd._glancing, "Glance ends without a second event")
	await _ticks(120)
	_check(not hub.prompt.marker.visible, "Driver hint is transient")
	game.return_home()
	# A fresh encounter on clear ground, independent of which walker happened
	# to pass the car. Use the same crowd and clock as the preceding horn.
	var witness := Crowd.Walker.new()
	witness.at = Vector3(7, 0, 3)
	witness.heading = Vector3.BACK
	witness.gait = 1.0
	witness.scale = 1.0
	crowd._portraits.assign([witness])
	crowd._notice_player(witness.at + witness.heading * 1.35)
	_check(crowd._glancing == witness and not crowd._heard_car, "Ordinary glances resume after the horn")


func _electric(car: Car) -> void:
	await _approach(car)
	_tap(KEY_V)
	_tap(KEY_F)
	await _ticks()
	await _hold()
	_check(game.player.first_person and hub.menu._subtitle.text.contains("Электромобиль"),
			"Electric car in cockpit view")
	_tap(KEY_ESCAPE)
	_tap(KEY_F)
	await _ticks()
	_check(not game.player.vehicle and hub._focus.driver._parked == car, "Last exit updates parking memory")
	_tap(KEY_I)
	_select("vehicle.find")
	_check(not paused and game.ui.minimap.navigation.manual().distance_to(Vector2(12, 0)) < .1,
			"Find the last car instead of the previous car")
	_tap(KEY_V)


func _coach(car: Car) -> void:
	await _approach(car)
	var door := car._rig.door
	var duration := ceili(door.duration() * Engine.physics_ticks_per_second) + 5
	_check(door.target == 1 and hub.current.get("quick") == "door", "Coach entry retains E")
	_tap(KEY_E)
	await _ticks(duration)
	_check(door.amount == 0 and not paused, "Close the parked coach door")
	await _hold()
	_check(door.target == 0, "Opening the list does not move the door")
	_select("door")
	await _ticks(duration)
	_check(door.amount == 1, "Open the door explicitly from the list")
	_tap(KEY_F)
	await _ticks(duration)
	_check(game.player.vehicle == car and door.amount == 0, "F boards and closes")
	_tap(KEY_E)
	await _ticks(duration)
	_check(door.amount == 1 and not paused, "Driver can still open the door")


func _replace() -> void:
	_check(game.select_vehicle("kelp"), "Temporary electric loan")
	await _ticks()
	_check(game.select_vehicle("agave_lx"), "Replace a temporary car")
	await _ticks()
	game.return_home()
	await _ticks()
	_tap(KEY_I)
	_check(not hub.menu._actions.any(func(row): return row.id == "vehicle.find"),
			"Removed loan cannot leave stale keys")
	_tap(KEY_ESCAPE)
