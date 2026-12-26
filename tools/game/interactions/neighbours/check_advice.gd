extends "res://tools/game/interactions/neighbours/check_neighbours.gd"

const Store := preload("res://scripts/game/campaign/store.gd")
const Slot := preload("res://tools/game/interactions/session_slot.gd")
const Street := Provider.StreetObjects


func _run() -> void:
	await _no_work()
	if _start(null):
		await _ticks(8)
		var walkers := game.district.motion._contacts.promenade.walkers
		await _ask(walkers[0])
		await _flowers(walkers[0], walkers[1])
		if is_instance_valid(game):
			game.free()
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("NEIGHBOUR_ADVICE_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _tap(key: Key) -> void:
	_key(key)
	_key(key, false)


func _choose(id: String) -> Dictionary:
	_key(KEY_E)
	await _ticks(25)
	_key(KEY_E, false)
	var menu := game.interactions.menu
	var i := menu._actions.find_custom(func(row): return row.id == id)
	_check(paused and menu.visible and i >= 0, "Ask about " + id)
	if i < 0:
		_tap(KEY_ESCAPE)
		return {}
	var choice: Dictionary = menu._actions[i]
	for j in i:
		_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	return choice


func _no_work() -> void:
	var doc := Document.new()
	doc.add_road("street_straight_32", Vector3.ZERO)
	doc.routes.append({"mode": "walk", "points": [[2, .15, 5.4], [30, .15, 5.4]]})
	if not _start(doc):
		return
	await _ticks(8)
	var actor := game.district.motion.actors[0]
	var mark := Vector2(-14., -4.)
	game.ui.minimap.set_waypoint(mark)
	if not (await _approach(actor)).is_empty():
		var question := await _choose("work")
		_check(not paused and not question.has("place") and game.interactions.prompt.reply.visible,
				"No fictional job on an empty street")
		_check(game.ui.minimap.navigation.manual() == mark and not game.outing and neighbours._familiar.is_empty(),
				"The answer leaves the player's pin intact without campaign memories")
		_check(neighbours._people[actor].attention._gesture == Provider.Gesture.UNSURE,
				"An uncertain answer has its own gesture")
	game.free()


func _ask(actor: Actor) -> void:
	var target := await _approach(actor)
	if target.is_empty():
		return
	var hub := game.interactions
	var shop = hub.inventory_provider()
	var map := game.ui.minimap
	var nav := map.navigation
	var origin := game.player.global_position
	var old := Vector2(-71., 9.)
	map.set_waypoint(old)
	var nearest := Street.nearest(shop.work_places(), origin)
	var question := await _choose("work")
	_check(not nearest.is_empty() and question.get("place") == nearest,
			"Recommend an available counter by its live approach")
	if question.is_empty() or nearest.is_empty():
		return
	_check(paused and nav.manual() == old, "Show confirmation before replacing the old pin")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	_check(not paused and nav.manual() == old, "Back leaves the pin unchanged")
	await _choose("work")
	_tap(KEY_ENTER)
	_check(not nav.on_shift and nav.goal.is_equal_approx(nearest.approach) and
			nav.waypoint_title == nearest.title and hub.prompt._message.text.contains(nearest.title),
			"Give a real name and 3D pin without accepting a paid order")
	_check(neighbours._people[actor].attention._gesture == Provider.Gesture.POINT,
			"Look and gesture towards the real counter")
	var another := await _choose("work")
	_check(another.place.id != nearest.id and another.has("confirm"), "Another job if asked again")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	var stop := Street.nearest(hub.targets("Остановка"), origin)
	await _choose("Остановка")
	_tap(KEY_ENTER)
	var text := hub.prompt._message.text
	_check(text.contains(stop.title) and text.contains(stop.get("plate", stop.title)) and
			nav.goal.is_equal_approx(stop.approach), "Match the nearest stop and the sign on that platform")
	var offers: Array[Dictionary] = shop.work_places()
	var item := offers[offers.find_custom(func(p): return p.work == Store.Shifts.BREAKFAST)]
	var counter := Street.nearest(hub.targets("Магазин"), item.approach)
	var actions: Array = shop.actions(counter)
	var start: Dictionary = actions[actions.find_custom(func(row): return row.id == "work.start")]
	_check(shop.perform(counter, start, 0).ok and nav.on_shift, "Accept the order at the counter")
	var task := Vector3(30, .15, 5.4)
	map.set_objective(task, "Test")
	map.set_waypoint(old)
	var pending := nav.shift
	neighbours.perform(target, question, 0)
	_check(nav.manual() == old and nav.shift == pending, "Discard an obsolete recommendation")
	var next := await _choose("work")
	_check(not paused and next.place.active and next.place.approach == pending and
			hub.prompt._message.text.contains(next.place.title), "Remind the player of the current stop")
	_check(nav.objective == task and nav.shift == pending and nav.manual() == old,
			"Preserve both the story and personal pin during a shift")
	map.clear_objective()


func _flowers(recipient: Actor, stranger: Actor) -> void:
	var store := game.outing.store
	var folder := game.campaign_directory
	var name := Provider._recipient(recipient)
	var other := Provider._recipient(stranger)
	_check(store.complete_job("seed", 100) == OK and
			store.purchase("flowers", "bayglass_florist", "bouquet") == OK and
			store.give_bouquet("handover", name) == OK, "Give the exact resident the peonies")
	for i in Store.HISTORY_SIZE + 1:
		_check(store.purchase("juice_%d" % i, "citrus_market", "juice") == OK, "Populate the recent journal")
	var guest := Store.new()
	_check(guest.open("marea", "guest", folder) == OK and guest.bouquet_recipients().is_empty() and
			guest.complete_job("other_seed", 20) == OK and
			guest.purchase("guest_flowers", "bayglass_florist", "bouquet") == OK and
			guest.give_bouquet("other_handover", other) == OK, "A different hero has a different recipient")
	# Each session keeps its own isolated directory and cleanup callback.
	var second := Session.new()
	Slot.isolate(second)
	DirAccess.make_dir_recursive_absolute(second.campaign_directory)
	var file := "slot-marea.json"
	_check(DirAccess.copy_absolute(folder.path_join(file), second.campaign_directory.path_join(file)) == OK,
			"Carry the verified slot into a fresh district")
	game.free()
	game = second
	root.add_child(game)
	_check(game.start(null, false) == OK, "Restore the campaign")
	for provider in game.interactions._providers:
		if provider is Provider:
			neighbours = provider
	await _ticks(8)
	var people := game.district.motion._contacts.promenade.walkers
	_check(Provider._recipient(people[0]) == name and Provider._recipient(people[1]) == other,
			"Appearance order and new scene instance IDs do not affect a route key")
	_check(neighbours._familiar.size() == 1 and neighbours._familiar.has(people[0]),
			"Only this hero's recipient remembers a gift older than eight receipts")
	if not (await _approach(people[0])).is_empty():
		_tap(KEY_E)
		var reply := game.interactions.prompt._message.text
		_check(reply.contains("пионы") and neighbours._people[people[0]].attention._gesture == Provider.Gesture.THANK,
				"Greet the returning donor personally")
		_tap(KEY_E)
		_check(game.interactions.prompt._message.text != reply, "Do not repeat the same line immediately")
	if not (await _approach(people[1])).is_empty():
		_tap(KEY_E)
		_check(not game.interactions.prompt._message.text.contains("пионы"), "No borrowed memory for the next walker")
	var similar := Document.new()
	var route: Dictionary = game.district.plan.presentation.walkers[0].duplicate(true)
	route.points[0][0] += .25
	similar.presentation.walkers = [route]
	game.free()
	if _start(similar):
		var changed := game.district.motion._contacts.promenade.walkers[0]
		_check(Provider._recipient(changed) != name and neighbours._familiar.is_empty(),
				"Moving a path changes its key, and a free plan inherits no campaign memories")
