extends "res://tools/game/interactions/shop_hosts/check_hosts.gd"

## -- --capture [--evening] for the fridge during an outing. Optional
## -- --island checks the same three offers on a real editor play copy.
const Mesa := preload("res://scripts/game/interactions/mesa/provider.gd")
var fridge: Mesa.Fridge


func _initialize() -> void:
	if "--island" in OS.get_cmdline_user_args():
		_island.call_deferred()
	else:
		_run.call_deferred(_memories, _practice, "MAGNETS_CHECK", "magnets")


func _enter(car: Mesa.Car, first := true, shot := "") -> bool:
	game.resume()
	var player := game.player
	if first != player.first_person:
		player.toggle_view()
	var at := car.to_global(Vector3(-.06, .74, 1.77))
	var look := car.to_global(Vector3(.441, 2.25 if first else 2.40, 2.09 if first else 1.98))
	player.spawn_at(at, look)
	await _ticks(20)
	var current := game.interactions.current
	if not _check(current.get("feature") == "magnets" and current.owner == car,
			"Face the actual fridge, saw %s from %s" % [current.get("title"), car.to_local(player.global_position)]):
		return false
	for provider in game.interactions._providers:
		if provider is Mesa:
			fridge = provider._fridge
	if not _check(fridge and is_instance_valid(fridge.display), "Mount souvenirs when entering"):
		return false
	var display := fridge.display
	var local := car.to_local(display.global_position)
	_check(local.distance_to(Vector3(.466, 2.335, 2.01)) < .015
			and display.global_basis.z.dot(-car.global_basis.x) > .99, "Face the aisle on this parked coach")
	_check(car.find_children("ShiftMagnets", "Sprite3D", true, false).size() == 1, "Reuse one fridge surface")
	var prompt := game.interactions.prompt.marker
	var top := prompt.get_global_transform_with_canvas().origin.y
	for z: float in [1.67, 2.35]:
		var bottom := player.camera.unproject_position(car.to_global(Vector3(.466, 2.284, z))).y
		_check(prompt.visible and top > bottom, "Put the E caption below the full row of souvenirs")
	if not shot.is_empty():
		await _shot(shot + "-prompt")
	_tap(KEY_E)
	if not _check(paused and menu.visible and menu._title.text == current.title, "Open notes on E"):
		return false
	if not shot.is_empty():
		await _shot(shot)
	return true


func _memories() -> void:
	var car := game.district.find_car("mesa_suntrail")
	var map := game.ui.minimap
	var nav := map.navigation
	var store := game.outing.store
	if not await _enter(car, true, "01-first-job"):
		return
	var first := _marker(Shifts.BREAKFAST)
	_check(menu._subtitle.text.contains(first.title) and menu._actions.size() == commerce.work_places().size(),
			"A first lead at an actual market")
	_check(fridge.display.stamps.all(func(item): return not item.count), "No gifts before completing work")
	_tap(KEY_ENTER)
	_check(not paused and nav.goal == first.approach and store.history().is_empty(),
			"One click pins an offer without accepting it")
	if not await _enter(car, false, "02-over-shoulder"):
		return
	var stale := _choose("route." + Shifts.PRESS)
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and nav.goal == first.approach, "Protect the existing personal pin")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	if not await _take(Shifts.BREAKFAST) or not await _enter(car, true, "03-order"):
		return
	var marker := _marker(Shifts.BREAKFAST)
	var pin := nav.manual()
	_check(menu._actions.size() == 1 and menu._actions[0].place.active and menu._actions[0].place == marker,
			"Only the current destination while working")
	_check(not fridge.choose(stale).ok, "Do not replace an active job with an obsolete offer")
	_tap(KEY_ENTER)
	_check(not paused and nav.manual() == pin and nav.shift == marker.approach,
			"Leave the order and personal marker intact")
	if not await _collect() or not await _finish(Shifts.BREAKFAST):
		return
	var first_card: Dictionary = fridge.display.stamps[0]
	_check(first_card.count == 1 and first_card.title == _target("sienna_tailor").title,
			"Breakfast magnet names the actual shift recipient")
	if not await _take(Shifts.PRESS) or not await _shoot() or not await _finish(Shifts.PRESS):
		return
	if not await _take(Shifts.FLOWERS) or not _cargo_receipts(store) or not await _finish(Shifts.FLOWERS):
		return
	var history := store.history()
	var reload := Provider.Store.new()
	_check(reload.open("marea", "solo", game.campaign_directory) == OK and
			reload.shift_state() == store.shift_state(), "Recover the three completed routes from existing receipts")
	if not await _enter(car, true, "04-keepsakes"):
		return
	for card in fridge.display.stamps:
		_check(card.count == 1 and not card.title.is_empty() and menu._subtitle.text.contains(card.title),
				"Show a thank-you for " + card.title)
	_check(history == store.history(), "Visiting the fridge creates no transactions")
	_tap(KEY_ESCAPE)
	if not await _take(Shifts.BREAKFAST) or not await _collect() or not await _finish(Shifts.BREAKFAST):
		return
	var latest: Dictionary = fridge.display.stamps[0]
	_check(latest.count == 2 and latest.title != first_card.title,
			"Keep one magnet with the new recipient and completed count")
	if await _enter(car, false, "05-return"):
		_tap(KEY_ESCAPE)
	await _neighbours_of_fridge(car)


func _neighbours_of_fridge(car: Mesa.Car) -> void:
	var player := game.player
	if not player.first_person:
		player.toggle_view()
	player.spawn_at(car.to_global(Vector3(0, .74, .96)), car.to_global(Vector3(.82, 1.87, .96)))
	await _ticks(14)
	_check(game.interactions.current.get("feature") == "kettle", "Keep the kettle hint beside the fridge")
	player.spawn_at(car.to_global(Vector3(0, .74, 1.93)), car.to_global(Vector3(-.506, 1.61, 2.03)))
	await _ticks(14)
	_check(game.interactions.current.get("feature") == "closet", "Face the opposite cupboard")
	player.spawn_at(car.to_global(Vector3(1.95, .035, 1.98)), car.to_global(Vector3(.44, 2.26, 1.98)))
	await _ticks(14)
	_check(game.interactions.current.get("feature") != "magnets", "No E through the coach wall")


func _cargo_receipts(store: Provider.Store) -> bool:
	# Cargo road tests cover the drive. Supply its valid loading and unloading
	# receipts here, then do the final handover at the counter through E.
	var order: Dictionary = store.shift_state().active
	var start := Shifts.address("car", Shifts.point(order.stops[1]))
	var end := Shifts.address("car", Shifts.point(order.stops[2]))
	if not _check(store.move_cargo("load_flowers", Shifts.LOAD, order, "harbor_van", start) == OK,
			"Store the loading receipt"):
		return false
	order = store.shift_state().active
	if not _check(store.move_cargo("unload_flowers", Shifts.UNLOAD, order, "harbor_van", end,
			Shifts.required_metres(start, end)) == OK, "Store the unloading receipt"):
		return false
	commerce._work._refresh()
	return true


func _practice() -> void:
	var doc := Session.Document.new()
	doc.new_starter()
	doc.add_object("mesa_suntrail", Vector3(130, .012, 10), 31.)
	if not _start(doc):
		return
	var car := game.district.find_car("mesa_suntrail")
	if await _enter(car):
		_check(menu._actions.size() == commerce.work_places().size() and
				menu._actions.all(func(item): return item.detail.contains("Без оплаты")), "Only rehearsal offers")
		_tap(KEY_ESCAPE)
	if await _take(Shifts.BREAKFAST) and await _collect() and await _finish(Shifts.BREAKFAST):
		_check(fridge.display.stamps[0].count == 1, "Remember a rehearsal in this outing")
	_check(not DirAccess.dir_exists_absolute(game.campaign_directory), "No rehearsal slot on disk")
	game.free()
	if _start(doc):
		_check(commerce.keepsakes().is_empty(), "A new play copy starts with clean magnets")
		game.free()


func _island() -> void:
	var plan := Session.Document.new()
	if _check(plan.load_json("res://locations/luma_bay/island.json") == OK, "Load the full island") and _start(plan):
		if _check(game.select_vehicle("mesa_suntrail"), "Choose a Mesa from the fleet"):
			var car := game.player.vehicle as Mesa.Car
			if await _enter(car):
				var live := commerce.work_places()
				_check(menu._actions.size() == live.size() and not live.is_empty(), "Live island offers")
				for i in live.size():
					_check(menu._actions[i].place == live[i], "Same address and terms as the island map")
				_tap(KEY_ENTER)
				_check(game.ui.minimap.navigation.goal == live[0].approach, "Pin the exact branch on this map")
		game.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("MAGNETS_ISLAND_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)
