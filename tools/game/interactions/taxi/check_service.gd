extends "res://tools/game/interactions/commerce/check_cargo_street.gd"

## Passenger, receipts and shortcuts on a live session. The restart
## imports only the bytes saved in the preceding disposable test slot.
const Slot := preload("res://tools/game/interactions/session_slot.gd")
const Taxi := Flow.Taxi
const Places := preload("res://scripts/game/interactions/map/places.gd")
var _saved := PackedByteArray()


func _initialize() -> void:
	if "--island" in OS.get_cmdline_user_args():
		_island.call_deferred()
	else:
		_run.call_deferred(_campaign, _plans, "TAXI_SERVICE_CHECK", "sunline")


func _start(plan: Session.Document, _expect_bank := true) -> bool:
	game = Session.new()
	Slot.isolate(game)
	if not _saved.is_empty():
		DirAccess.make_dir_recursive_absolute(game.campaign_directory)
		var file := FileAccess.open(game.campaign_directory.path_join("slot-marea.json"), FileAccess.WRITE)
		file.store_buffer(_saved)
		file.close()
		_saved.clear()
	root.add_child(game)
	if not _check(game.start(plan, evening) == OK, "Open isolated game"):
		game.free()
		return false
	root.focus_exited.disconnect(game._focus_lost)
	commerce = game.interactions.inventory_provider()
	menu = game.interactions.menu
	return true


func _hold_menu() -> bool:
	_down(KEY_E, true)
	await _ticks(25)
	_down(KEY_E, false)
	return _check(paused and menu.visible and menu._actions.any(func(row): return row.id == "horn"),
			"Hold E for the regular driving menu")


func _hire(cab: Car, shot := "") -> bool:
	if not await _enter(cab):
		return false
	var work := commerce._work
	var hub := game.interactions
	var map := game.ui.minimap
	_check(not work._taxi and hub.current.quick == "horn", "No survey when entering Sunline")
	_tap(KEY_E)
	_check(not work._taxi and not menu.visible and cab.has_node("Horn"), "Short E still sounds the horn")
	if not await _hold_menu():
		return false
	var action := _choose(Taxi.START)
	if not _check(action.has("stops") and not action.has("disabled"), "Two accessible shops and a passenger stop"):
		print("SUNLINE_OFFER ", action)
		return false
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and _order().is_empty() and work._taxi.rider.finished,
			"No passenger or assignment before confirmation")
	_check(menu._details.text.contains("→") and menu._details.text.contains("правым")
			and menu._details.text.contains("$") == (game.outing != null), "Offer gives addresses, curb side and terms")
	if not shot.is_empty():
		await _shot(shot)
	_tap(KEY_ENTER)
	if not _check(not paused and _order().get("work") == Shifts.TAXI and _order().step == 1
			and _order().stops == action.stops, "Accept with Enter at the wheel"):
		return false
	var mark := commerce.work_places()
	var start := Shifts.point(action.stops[1])
	_check(mark.size() == 1 and mark[0].active and mark[0].approach == start
			and map.navigation.on_shift and map.navigation.shift == start, "Only the agreed pickup bay is tracked")
	_check(not commerce.taxi_perform(cab, action).ok and not work._taxi.rider.finished, "No duplicate start")
	_check(work._taxi._route.pickup.feet.y > start.y + .07 and cab.global_position.distance_to(start) < 6.,
			"Waiting on the raised sidewalk beside the actual cab")
	_check(work.counter_action(work._routes.resolve(action.stops[3])).is_empty(), "A counter cannot advance the fare")
	_tap(KEY_M)
	await _ticks(2)
	_check(map.expanded and map._places.rows[0].kind == Places.Kind.TAXI and map._places.rows[0].active,
			"The city map lists the same fare")
	if not shot.is_empty():
		await _shot("02-route")
	_tap(KEY_M)
	await _ticks()
	return _check(not paused and game.player.vehicle == cab, "Return to the wheel")


func _invite(cab: Car) -> bool:
	for i in 180:
		if game.interactions.current.get("quick") == Taxi.BOARD:
			break
		await physics_frame
	var target := game.interactions.current
	if not _check(target.get("quick") == Taxi.BOARD, "Invite the passenger from " + str(cab.global_position)):
		return false
	var button := commerce.taxi_action(cab)
	var previous: String = _order().ride
	_tap(KEY_E)
	if not _check(not menu.visible and _order().step == 2 and _order().ride != previous
			and not _order().ride.is_empty(), "Tap E assigns one new boarding receipt"):
		return false
	_check(not commerce.taxi_perform(cab, button).ok and commerce._work._taxi._cab == cab,
			"Stale boarding and second invitations refused")
	_check(game.ui.minimap.navigation.shift == Shifts.point(_order().stops[2])
			and commerce.work_places()[0].title == commerce._work._routes.resolve(_order().stops[3]).title,
			"Now follow the actual drop-off instead")
	return true


func _wall(cab: Car) -> StaticBody3D:
	var obstacle := StaticBody3D.new()
	var shell := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.10, 1.8, 4.)
	shell.shape = box
	obstacle.add_child(shell)
	obstacle.transform = cab.global_transform.translated_local(Vector3(1.86, 1., .98))
	game.district.add_child(obstacle)
	return obstacle


func _campaign() -> void:
	var cab := game.district.find_car(Shifts.TAXI_MODEL) as Car
	if not await _hire(cab):
		return
	var store := game.outing.store
	var button := commerce.taxi_action(cab)
	var wall := _wall(cab)
	await _ticks()
	_check(not commerce.taxi_perform(cab, button).ok and game.interactions.current.quick == "horn"
			and game.interactions.current.get("driver_help", "").contains("выход"),
			"Barrier after opening the menu blocks the path to the door")
	_tap(KEY_E)
	_check(_order().step == 1 and not menu.visible, "Short E by a blocked door remains a signal")
	wall.queue_free()
	await _ticks()
	var start := cab.global_transform
	cab.reset_at(start.rotated_local(Vector3.UP, PI))
	await _ticks(25)
	_check(not commerce.taxi_perform(cab, button).ok and game.interactions.current.quick == "horn"
			and game.interactions.current.get("driver_help", "").contains("справа"),
			"Facing the other way cannot board through the driver's door")
	cab.reset_at(start)
	await _ticks(25)
	var saved_velocity := cab.linear_velocity
	cab.linear_velocity = -cab.global_basis.z * 2.
	_check(not commerce.taxi_perform(cab, button).ok, "No boarding while moving")
	cab.linear_velocity = saved_velocity
	var path := store._path
	var stamp := store._stamp
	store._path = game.campaign_directory
	store._stamp = Provider.Store._fingerprint(store._path)
	_check(not commerce.taxi_perform(cab, button).ok and not store.last_error.is_empty() and _order().step == 1
			and not commerce._work._taxi._cab, "Failed receipt leaves the customer on the pavement")
	store._path = path
	store._stamp = stamp
	if not await _invite(cab):
		return
	await _ticks(160)
	_check(commerce._work._taxi.rider.seated and store.balance() == 0, "In the back seat without advance payment")
	var prior := _order()
	_saved = FileAccess.get_file_as_bytes(path)
	game.free()
	await process_frame
	if not _start(null):
		return
	await _ticks()
	_check(_order() == prior and commerce.work_places()[0].approach == Shifts.point(prior.stops[1])
			and not commerce._work._taxi._cab, "Restart returns to the original pickup without cloning the taxi")
	cab = game.district.find_car(Shifts.TAXI_MODEL) as Car
	if not await _enter(cab) or not await _invite(cab):
		return
	await _ticks(160)
	var ride: String = _order().ride
	var parked := cab.global_transform
	var bay: Dictionary = commerce._work._taxi._route.drop
	cab.reset_at(Transform3D(Basis.looking_at(bay.forward), bay.at))
	await _ticks(65)
	_check(_order().ride == ride and not commerce._work._taxi._cab and game.outing.store.balance() == 0
			and game.ui.minimap.navigation.shift == Shifts.point(prior.stops[1]),
			"A jump to the destination neither pays nor advances the customer")
	cab.reset_at(parked)
	await _ticks(25)
	if not await _invite(cab):
		return
	await _ticks(140)
	_tap(KEY_F)
	await _ticks()
	_tap(KEY_I)
	_choose("work.info")
	_tap(KEY_ENTER)
	_check(menu._feedback.text.contains("→") and menu._subtitle.text.contains("Высадить"),
			"The backpack retains the two addresses and current stage")
	await _shot("03-order")
	_choose("work.cancel")
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and _order().id == prior.id, "Cancellation asks first")
	_tap(KEY_ENTER)
	_check(_order().is_empty() and not game.ui.minimap.navigation.on_shift and commerce._work._taxi.rider.finished
			and game.outing.store.balance() == 0, "Cancel once without payment or an orphan passenger")
	_check(commerce.work_places().all(func(place): return place.work != Shifts.TAXI and not place.active),
			"Regular offers return without a global taxi marker")
	if _check(game.select_vehicle(Shifts.TAXI_MODEL), "Call a Sunline from the fleet"):
		await _ticks(24)
		if await _hold_menu():
			var offer := _choose(Taxi.START)
			if _check(offer.has("stops"), "A second shift starts from the fleet spawn"):
				cab = game.player.vehicle
				var first := Shifts.point(offer.stops[1]) - cab.global_position
				var second := Shifts.point(offer.stops[2]) - cab.global_position
				_check(-first.dot(cab.global_basis.z) > 0. and first.length() < 130.
						and -second.dot(cab.global_basis.z) > first.length(),
						"Avoid a long detour to the nearest counter behind a newly selected cab")
			_tap(KEY_ESCAPE)


func _plan(broken := "") -> Session.Document:
	var plan := Session.Document.new()
	var base := Transform3D(Basis(Vector3.UP, .87), Vector3(-165, 0, 237))
	for i in 4:
		if i != 2 or broken != "gap":
			plan.layout.add_piece("avenue_straight_32", base.translated_local(Vector3.RIGHT * i * 32))
	plan.objects.append({"id": "manta_diner", "pose": base * Transform3D(Basis(Vector3.UP, PI),
			Vector3(110, .14, -19.2))})
	if broken != "missing":
		plan.objects.append({"id": "paper_nautilus", "pose": base * Transform3D(Basis(Vector3.UP, PI),
				Vector3(16, 8.14 if broken == "floor" else .14, -19.90))})
	plan.objects.append({"id": Shifts.TAXI_MODEL, "pose": base * Transform3D(Basis(Vector3.UP, PI * .5),
			Vector3(105, .012, -5.93))})
	return plan


func _plans() -> void:
	for broken in ["missing", "gap", "floor", ""]:
		var plan := _plan(broken)
		if not _start(plan):
			return
		var cab := game.district.find_car(Shifts.TAXI_MODEL) as Car
		if broken.is_empty():
			if not await _hire(cab) or not await _invite(cab):
				game.free()
				return
			await _ticks(180)
			_check(not game.outing and commerce.work_places()[0].reward == 0 and commerce._work._taxi.rider.seated,
					"Rotated rehearsal street needs no florist or campaign")
		elif await _enter(cab) and await _hold_menu():
			_check(menu._actions.all(func(item): return item.id != Taxi.START or item.has("disabled")),
					"No impossible fare on plan with " + broken)
			_tap(KEY_ESCAPE)
		_check(not FileAccess.file_exists(game.campaign_directory.path_join("slot-marea.json")), "No preview save")
		game.free()


func _island() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	var plan := Session.Document.new()
	if _check(plan.load_json("res://locations/luma_bay/island.json") == OK, "Open the full island") and _start(plan):
		if _check(game.select_vehicle(Shifts.TAXI_MODEL), "Call a Sunline on this plan"):
			await _ticks(30)
			var cab := game.player.vehicle as Car
			_tap(KEY_E)
			_check(not commerce._work._taxi and cab.has_node("Horn"), "No island survey on entering or signalling")
			if await _hold_menu():
				var button := _choose(Taxi.START)
				if _check(button.has("stops"), "Two connected island shops"):
					var begin := Time.get_ticks_usec()
					var repeat := commerce.taxi_action(cab)
					var micros := Time.get_ticks_usec() - begin
					print("TAXI_SURVEY ", DisplayServer.get_name(), " ", RenderingServer.get_current_rendering_method(),
							" ", root.size, " ", OS.get_processor_name(), " ", RenderingServer.get_video_adapter_name(),
							" warmup_ticks=30 shops=", game.interactions.targets("Магазин").size(),
							" repeat_usec=", micros, " stops=", button.stops)
					_check(repeat.get("stops") == button.stops, "Stable choice in a paused city")
					_tap(KEY_ENTER)
					_tap(KEY_ENTER)
					var fare := commerce.work_places()
					_check(fare.size() == 1 and fare[0].active and fare[0].reward == 0
							and game.ui.minimap.navigation.shift == Shifts.point(button.stops[1]),
							"Map follows the real rehearsal bay")
					_check(not commerce._work._taxi.rider.finished and not game.outing, "One waiting customer")
		game.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("TAXI_ISLAND_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)
