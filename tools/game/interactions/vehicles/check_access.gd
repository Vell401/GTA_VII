extends "res://tools/game/interactions/vehicles/check_actions.gd"

const Access := Session.Player.Access


func _run() -> void:
	_doors()
	if _start(Session.Document.new()):
		await _empty()
	game.free()
	game = Session.new()
	var plan := Session.Document.new()
	plan.add_road("street_straight_32", Vector3(0, 8, 0))
	plan.add_object("sunline_taxi", Vector3(16, 0, 0))
	plan.add_object("juniper", Vector3(16, 8.02, 0))
	plan.add_object("baylink_shuttle", Vector3(-20, 0, -10), 30)
	var snapshot := plan.objects.duplicate(true)
	if _start(plan):
		await _decks()
		_check(plan.objects == snapshot and not DirAccess.dir_exists_absolute(game.campaign_directory),
				"Moving a playable vehicle leaves the plan and the campaign alone")
	game.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("VEHICLE_ACCESS_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _start(plan: Session.Document) -> bool:
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	var ok := game.start(plan, false) == OK
	_check(ok, "Launch the private plan")
	return ok


func _doors() -> void:
	# Include the actual aisle of the motorhome and the offset bus doors.
	for model in game.fleet.entries.values():
		if model.group != "vehicle":
			continue
		var car := game.fleet.create(model.id, Transform3D.IDENTITY) as Car
		var doors := car.access_points() + car.interior_access_points()
		_check(not doors.is_empty() and doors.all(func(p: Vector3): return p.length() <= Access.CAR_DOOR_RADIUS),
				"Every boarding point fits the distance bound for " + model.id)
		car.free()


func _empty() -> void:
	await _ticks()
	_tap(KEY_F)
	await _ticks()
	_check(not game.player.vehicle and game.player.hint().is_empty(), "No F prompt on an empty plan")
	var last: Car
	for id in ["sunline_taxi", "juniper", "sunline_taxi"]:
		_tap(KEY_TAB)
		var garage := game.ui.transport_menu
		garage._search.text = id
		garage._search.text_changed.emit(id)
		_tap(KEY_ENTER)
		await _ticks()
		_check(not is_instance_valid(last) and game.player.vehicle and game.player.vehicle.get_meta(&"model_id") == id,
				"Tab replaces the loan with " + id)
		last = game.player.vehicle
		_tap(KEY_F)
		await _ticks()
		_check(not game.player.vehicle and game.player.hint().contains(game.fleet.entries[id].title),
				"F exits beside the new " + id)


func _at_door(car: Car, offset := 0.) -> void:
	var door := car.access_points()[0]
	var at := car.to_global(door + door.normalized() * offset)
	game.player.spawn_at(at + Vector3.UP * .04, car.global_position + Vector3.UP)
	await _ticks()


func _decks() -> void:
	var taxi := game.district.find_car("sunline_taxi") as Car
	var top := game.district.find_car("juniper") as Car
	var bus := game.district.find_car("baylink_shuttle") as Car
	_check(taxi and top and bus, "Three physical vehicles on two levels")
	if not taxi or not top or not bus:
		return
	var player := game.player
	await _at_door(taxi)
	var pose := taxi.global_transform
	taxi.reset_at(pose.translated(Vector3.RIGHT * 18))
	_check(player.hint().is_empty(), "No stale door or car from the upper deck")
	await _ticks()
	taxi.reset_at(pose)
	_check(player.hint().contains("Sunline"), "Find a moved parked car before the next physics step")
	_tap(KEY_F)
	await _ticks()
	_check(player.vehicle == taxi, "Board the moved taxi below the bridge")
	_tap(KEY_F)
	await _ticks()
	_check(not player.vehicle and player.global_position.y < .1, "Exit onto the same deck")
	await _at_door(top)
	_check(player.hint().contains("Juniper") and player.global_position.y > 7.9, "Use the upper deck")
	await _at_door(bus, Access.REACH - .06)
	_check(player._access.nearest().get("vehicle") == bus, "Reach the forward door of the rotated bus")
	await _at_door(bus, Access.REACH + .08)
	_check(player._access.nearest().is_empty(), "Keep the exact reach limit")
