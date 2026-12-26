extends "res://tools/game/interactions/taxi/check_service.gd"

## F into the parked cab, hold E for a fare, E for boarding, then drive
## with the normal controls. -- --capture [--evening] for camera checks.
var _contact := false


func _initialize() -> void:
	_run.call_deferred(_campaign, _practice, "TAXI_DRIVE_CHECK", "sunline-drive")


func _campaign() -> void:
	_sync_clock(8.)
	await _ticks()
	var cab := game.district.find_car(Shifts.TAXI_MODEL) as Car
	var origin := cab.global_position
	if not await _hire(cab, "01-offer"):
		return
	var contract := _order()
	var store := game.outing.store
	_check(origin.distance_to(cab.global_position) < .1 and game.district.motion.actors.size() > 0,
			"Start in the original parked Sunline, with traffic")
	var funds := store.balance()
	if not await _ride(cab):
		return
	var payments := store.history().filter(func(entry): return entry.kind == "shift")
	_check(payments.size() == 1 and payments[0].id == "pay_" + contract.id
			and store.balance() == funds + contract.reward and payments[0].metres >= 65,
			"One fare for the drive, without another handover")
	_check(store.shift_state().last[Shifts.TAXI] == contract.stops
			and not commerce.keepsakes().has(Shifts.TAXI), "Remember the last pair without a shop souvenir")
	if await _hold_menu():
		var again := _choose(Taxi.START)
		print("SUNLINE_NEXT ", again.get("stops", []))
		_check(again.has("stops") and again.stops[3] != contract.stops[3],
				"Offer a different receiver at the end of the first ride")
		_tap(KEY_ESCAPE)


func _practice() -> void:
	if not _start(_plan()):
		return
	var cab := game.district.find_car(Shifts.TAXI_MODEL) as Car
	if await _hire(cab) and await _ride(cab):
		_check(commerce._work._state.completed.get(Shifts.TAXI) == 1 and not game.outing
				and not FileAccess.file_exists(game.campaign_directory.path_join("slot-marea.json")),
				"Finish in memory with no paid receipt on the rotated preview")
	game.free()
	_cleanup()


func _look(first: bool, orbit: float, pitch := 0.) -> void:
	if game.player.first_person != first:
		game.player.toggle_view()
	var camera := game.player.camera
	camera.turn(Vector2(camera._orbit - orbit, camera._pitch - pitch) / camera.SENSITIVITY, true, first)


func _view(id: String) -> void:
	# Consume the same simulation time with and without a renderer.
	if not capture.is_empty() and game.outing:
		await _shot(id)
	else:
		await _ticks(WARMUP)


func _ride(cab: Car) -> bool:
	var service := commerce._work._taxi
	var start := Shifts.point(_order().stops[1])
	_look(true, -1.78, .08)
	await _ticks(255)
	await _view("03-wave")
	_look(false, .83, .36)
	await _ticks(22)
	await _view("04-stop")
	if not await _invite(cab):
		return false
	await _ticks(26)
	await _view("05-door")
	await _ticks(95)
	_look(true, -2.05)
	await _view("06-rear-seat")
	_check(service.rider.seated and service._metres < .8, "Actual customer on the rear bench before departure")
	_look(false, 0)
	if not await _trip(cab):
		return false
	_look(false, 2.15, .31)
	if not game.outing:
		var barrier := _wall(cab)
		await _ticks(70)
		_check(not _order().is_empty() and service.rider.seated
				and game.interactions.current.quick == "horn", "Do not step through a wall on arrival")
		barrier.queue_free()
		await _ticks(10)
		if not _check(game.interactions.current.get("quick") == Taxi.LEAVE, "Explicit E is also available on arrival"):
			return false
		_tap(KEY_E)
	elif "--retry" in OS.get_cmdline_user_args():
		var store := game.outing.store
		var slot := store._path
		var stamp := store._stamp
		store._path = game.campaign_directory
		store._stamp = Provider.Store._fingerprint(store._path)
		await _ticks(75)
		store._path = slot
		store._stamp = stamp
		_check(not store.last_error.is_empty() and not _order().is_empty() and service.rider.seated
				and store.balance() == 0 and game.interactions.current.quick == Taxi.LEAVE,
				"An interrupted payment leaves the passenger in place and E available")
		_tap(KEY_E)
	else:
		for i in 200:
			if _order().is_empty():
				break
			await physics_frame
	if not _check(_order().is_empty() and not game.ui.minimap.navigation.on_shift
			and game.player.vehicle == cab, "Complete at the kerb without leaving the wheel"):
		return false
	await _ticks(58)
	await _view("07-exit")
	await _ticks(30)
	await _view("08-thanks")
	_check(not service.rider.seated and start.distance_to(cab.global_position) >= Shifts.TAXI_MIN_DISTANCE - 6,
			"Passenger got out on the destination side")
	await _ticks(210)
	return _check(service.rider.finished and game.interactions.current.get("quick") == "horn",
			"Passenger walks away and E returns to the horn")


func _trip(cab: Car) -> bool:
	var start := cab.global_position
	var finish := Shifts.point(_order().stops[2])
	var heading := -cab.global_basis.z.slide(Vector3.UP).normalized()
	var right := heading.cross(Vector3.UP)
	var peak := 0.
	var braking := false
	for tick in 2800:
		await physics_frame
		var speed := cab.speed_kmh() / 3.6
		var gap := finish - cab.global_position
		var ahead := gap.dot(heading)
		peak = maxf(peak, speed)
		if cab.impact_recovery > .94 and not _contact:
			_contact = true
			print("SUNLINE_CONTACT ", tick, " at=", cab.global_position, " speed=", speed)
		# Follow the outer lane through the junction. Move left to pass
		# the two parked vehicles, come back to the kerb at Paper Nautilus.
		var lane := .73 if game.outing and ahead > 26. else 0.
		if game.outing and ahead < 107. and ahead > 58.:
			lane = 4.12
		var offset := gap.dot(right) - lane
		var target := clampf(offset * .29, -.48, .48) * smoothstep(1.6, 4.5, ahead)
		var error := target + cab.global_basis.z.dot(right) + .24 * cab.angular_velocity.y
		_steer(int(signf(error)) if absf(error) > .016 else 0)
		var pace := minf(_pace(cab, heading), 6.6 if ahead < 38. else 13.5)
		braking = braking or ahead < speed * speed / 17.5 + .55
		_pedals(speed, pace, braking)
		if braking and speed < .65:
			break
	_steer(0)
	_pedals(0., 0.)
	_down(KEY_SPACE, true)
	await _ticks(15)
	_down(KEY_SPACE, false)
	var service := commerce._work._taxi
	print("SUNLINE_DRIVE start=", start, " parked=", cab.global_position, " goal=", finish,
			" driven=", service._metres, " peak_kmh=", 3.6 * peak, " access=", service.quick(cab, _order()))
	return _check(cab.global_position.distance_to(finish) < 1.8 and service._metres > 65.
			and peak > 10. and cab.can_exit() and not _contact, "Drive the agreed distance without a hard impact")
