extends "res://tools/game/interactions/neighbours/check_shop_talk.gd"

## Real gameplay camera and E. Use -- --capture [--evening] for matching
## views of each shop, then of a rotated cart and a raised Northspan shop.
const Hosts := Provider.Hosts
const Clerk := Hosts.Clerk
const Counters := Hosts.Counters
const STORES := ["sienna_tailor", "paper_nautilus", "citrus_market", "manta_diner",
		"bayglass_florist", "sunset_laundrette", "redwood_corner", "seafoam_cycles",
		"poppy_surf", "dawn_petrol", "tidal_fishmarket", "side_b_records"]


func _initialize() -> void:
	_run.call_deferred(_shops, _edited_plan, "SHOP_HOSTS_CHECK", "shop-hosts")


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _shops() -> void:
	var hosts := commerce._hosts
	_check(hosts.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"Visual cast adds no obstacles or interaction bodies")
	for model in STORES:
		await _counter_views(_target(model))
	await _checkout()
	_tap(KEY_ESCAPE)
	await _ticks(4)
	var clerk: Clerk = hosts.active.get(_target("citrus_market").id)
	if clerk:
		var before := clerk.clock
		await _ticks(18)
		_check(paused and before == clerk.clock, "Escape stops the clerk with the rest of the world")
	game.resume()
	_check(await _visit("solstice_cinema"), "An unstaffed ticket booth still works")
	_check(hosts.serving.is_empty(), "No person inside the solid box office")
	_tap(KEY_ESCAPE)


func _counter_views(shop: Dictionary) -> void:
	if not await _visit(shop.model, shop):
		return
	var hosts := commerce._hosts
	await _ticks(14)
	var clerk: Clerk = hosts.active.get(shop.id)
	if not _check(clerk != null and hosts.serving == shop.id, "E addresses the clerk at " + shop.model):
		_tap(KEY_ESCAPE)
		return
	var local: Vector3 = shop.owner.to_local(clerk.pose.origin)
	_check(local.distance_to(Counters.MARKS[shop.model][0]) < .03, "Soles on local floor in " + shop.model)
	_check(clerk.person.close_up and clerk.person.look not in [Counters.Look.LEA, Counters.Look.NIKO],
			"An ordinary resident has the close portrait")
	_check(clerk.greeting > .10 and clerk.greeting < .8 and clerk.person.jaw > .01,
			"Clerk responds while the sale menu is open")
	var at := clerk.clock
	var others := {}
	for id in hosts.active:
		if id != shop.id:
			others[id] = hosts.active[id].clock
	await _record(shop, clerk, "front")
	await _ticks(4)
	_check(paused and clerk.clock > at, "The selected clerk alone can keep talking")
	for id in others:
		_check(hosts.active.has(id) and is_equal_approx(others[id], hosts.active[id].clock),
				"No movement in another branch")
	_tap(KEY_ESCAPE)
	_tap(KEY_V)
	await _ticks(10)
	for tick in 125:
		if game.interactions.current.get("id") == shop.id:
			break
		await physics_frame
	_tap(KEY_E)
	for step in game.interactions._near.size():
		if not menu.visible or menu._title.text == shop.title:
			break
		_tap(KEY_RIGHT)
	if _check(not game.player.first_person and menu.visible and hosts.serving == shop.id,
			"Third person selects " + shop.model):
		await _ticks(14)
		await _record(shop, clerk, "chase")
	_tap(KEY_ESCAPE)


func _record(shop: Dictionary, clerk: Clerk, view: String) -> void:
	var head := clerk.pose * Vector3(0., Clerk.EYE, -.13)
	var camera := game.player.camera
	var screen := camera.unproject_position(head)
	_check(camera.is_position_in_frustum(head) and not menu._panel.get_global_rect().has_point(screen),
			shop.model + " face clear of sales menu in " + view)
	if not capture.is_empty():
		print("HOST_MARK ", shop.id, " ", shop.model, " ", view, " seller=", clerk.pose.origin,
				" face=", screen, " approach=", shop.approach, " visit=", game.player.global_position)
		await _shot(shop.model + "-" + view + ("-road" if shop.id.begins_with("shop.road.") else ""))


func _checkout() -> void:
	var store := game.outing.store
	_check(store.pay_shift("first_run", "courier", 18) == OK, "Fund the disposable slot")
	if not await _visit("citrus_market"):
		return
	await _ticks(12)
	var hosts := commerce._hosts
	var clerk: Clerk = hosts.active.get(_target("citrus_market").id)
	if not _check(clerk != null, "Market clerk still present"):
		return
	_choose("juice")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_check(menu.visible and clerk.thanks == Clerk.DONE and store.balance() == 18, "No handoff after cancel")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	await _ticks(24)
	_check(not paused and hosts.serving.is_empty() and clerk.thanks < .75 and store.balance() == 15,
			"Exactly one successful payment starts the outgoing gesture")
	await _shot("citrus_market-handoff")
	await _ticks(101)
	_check(clerk.thanks == Clerk.DONE, "The hand settles after payment")


func _edited_plan() -> void:
	var doc := Session.Document.new()
	doc.new_starter()
	var pitch := Transform3D(Basis(Vector3.UP, .58), Vector3(-38., .14, 14.4))
	doc.objects.append({"id": Counters.CART, "pose": pitch})
	# Another cart is backed directly onto a walking lane, a third hangs in
	# the air, and a fourth is backed against the library. All still trade.
	for at: Vector3 in [Vector3(-44., .14, 13.95), Vector3(-35., 5., 14.4), Vector3(-29., .14, 16.75)]:
		doc.objects.append({"id": Counters.CART, "pose": Transform3D(Basis.IDENTITY, at)})
	doc.presentation.walkers = [{"points": [[-48., .14, 14.9], [-42., .14, 14.9]], "count": 2, "lane": .33}]
	var plaza := Transform3D(Basis.IDENTITY, Vector3(140., .14, 30.))
	doc.objects.append({"id": Session.Document.Catalog.PAVING_ID, "pose": plaza})
	for i in 6:
		doc.objects.append({"id": Counters.CART, "pose": plaza.translated_local(Vector3.RIGHT * (i - 2.5) * 2.8)})
	doc.layout.add_piece("street_retail_64", Transform3D(Basis(Vector3.UP, -.56), Vector3(175, 3.5, 147)))
	var before := doc.objects.duplicate(true)
	if not _start(doc):
		return
	var hosts := commerce._hosts
	var cart := _target(Counters.CART)
	await _counter_views(cart)
	var rejected := 0
	for group: Array in hosts.counters.cells.values():
		for station: Counters.Station in group:
			if station.shop.model == Counters.CART and station.shop.id != cart.id:
				if station.checked and not station.clear:
					rejected += 1
	_check(rejected == 3, "Skip the walking lane, missing ground and blocked rear")
	await _adjacent(plaza.origin)
	var fitted := {}
	for shop in game.interactions.targets("Магазин"):
		if shop.id.begins_with("shop.road.") and shop.model == "sienna_tailor":
			fitted = shop
	if _check(not fitted.is_empty(), "Shop in a rotated Northspan street"):
		await _counter_views(fitted)
		_check(not hosts.active.has(cart.id), "Leaving a neighbourhood releases its cast")
		fitted.owner.hide()
		await _ticks(15)
		_check(not hosts.active.has(fitted.id), "A hidden shop cannot leave a floating person")
	_check(not DirAccess.dir_exists_absolute(game.campaign_directory) and before == doc.objects,
			"Editing a play copy never changes its source or the profile")
	game.free()


func _adjacent(center: Vector3) -> void:
	# The two middle carts share an approach. The FOV and height of their
	# service points must still determine E, despite the identical titles.
	var hosts := commerce._hosts
	if not game.player.first_person:
		game.player.toggle_view()
	game.player.spawn_at(center + Vector3(0, .03, -2.29), center + Vector3(0, 1.10, -.69))
	await _ticks(18)
	_check(hosts.active.size() == Counters.LIMIT and hosts._batches.near_count == Counters.LIMIT,
			"Only four sellers for six close counters")
	_check(hosts.active.values().filter(func(c): return c.person.close_up).size() == 2,
			"Only two portrait slots")
	var expected: String = game.interactions.current.get("id", "")
	_tap(KEY_E)
	await _ticks(15)
	if not _check(paused and hosts.active.has(expected) and hosts.serving == expected,
			"The nearest shop hint owns E"):
		game.resume()
		return
	var first := hosts.active[expected]
	var frozen := first.clock
	_tap(KEY_RIGHT)
	await _ticks(15)
	_check(hosts.active.has(hosts.serving) and hosts.serving != expected and first.clock == frozen,
			"Arrow moves the nod to the neighbouring seller")
	_tap(KEY_I)
	var clocks := hosts.active.values().map(func(c): return c.clock)
	await _ticks(15)
	_check(paused and hosts.serving.is_empty() and hosts.active.values().map(func(c): return c.clock) == clocks,
			"Bag tab releases the speaker and freezes both neighbours")
	_tap(KEY_ESCAPE)
