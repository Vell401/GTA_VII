extends "res://tools/game/interactions/shop_hosts/check_hosts.gd"

## Walk from the pavement to each counter in an unsaved plan. The gallery
## is on a raised terrace. -- --capture [--evening] also records both views.
const SHOPS := {
	"alameda_mercado": Vector4(-17, .14, -13, -21.2),
	"arena_surf_club": Vector4(14, .14, -14, 59.6),
	"lirio_atelier": Vector4(-16, 1.64, 17, 26.9),
	"rosal_courtyard": Vector4(16, .14, 18, -64.7),
	"huerta_fruit_stall": Vector4(-48, .14, -12, 31.7),
	"rivet_toolroom": Vector4(45, .14, -18, 19.5),
	"sol_gelato": Vector4(48, .14, 16, -43.2),
}
const WALKS := {
	"alameda_mercado": [Vector3(0, 0, -8.13), Vector3(0, .054, -4.48)],
	"arena_surf_club": [Vector3(.17, 0, -4.62)],
	"lirio_atelier": [Vector3(0, 0, -8.29), Vector3(0, .09, -4.60),
			Vector3(-1.07, .09, -3.1), Vector3(-1.07, .09, 2.15)],
	"rosal_courtyard": [Vector3(-5.65, 0, -9.05)],
	"huerta_fruit_stall": [Vector3(.06, 0, -5.15)],
	"rivet_toolroom": [Vector3(0, 0, -6.05), Vector3(0, .04, -3.64)],
	"sol_gelato": [Vector3(-.09, 0, -4.7)],
}


func _initialize() -> void:
	_run.call_deferred(_baseline, _custom_shops, "PLAN_SHOPS_CHECK", "plan-shops")


func _baseline() -> void:
	for id in SHOPS:
		_check(_target(id).is_empty(), "No extra campaign branch for " + id)
	_check(not commerce.has_mug(), "No mug in the empty slot")
	await _brew(false)
	var store := game.outing.store
	if not await _take(Shifts.BREAKFAST) or not await _open(_marker(Shifts.BREAKFAST)):
		return
	_check(menu._title.text == "Manta Diner" and menu._actions[menu.cursor].id == "work.collect",
			"Picking up breakfast takes priority over new goods")
	_tap(KEY_ENTER)
	if not await _finish(Shifts.BREAKFAST) or not await _visit("manta_diner"):
		return
	var mug := _choose("mug")
	_check(mug.price == 10 and store.balance() == 18, "The first shift covers the Lirio mug")
	await _shot("manta-mug")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_check(not commerce.has_mug() and store.balance() == 18, "Cancel before paying")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_check(not paused and commerce.has_mug() and store.balance() == 8 and store.vault() == 0,
			"Take the mug home with the rest of the breakfast pay")
	await _brew(true)


func _custom_shops() -> void:
	var doc := Session.Document.new()
	for id in SHOPS:
		var coords: Vector4 = SHOPS[id]
		var at := Vector3(coords.x, coords.y, coords.z)
		var apron := at + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(coords.w)) * 1.55
		doc.add_object(Session.Document.Catalog.PAVING_ID, apron, coords.w)
		_check(doc.add_object(id, at, coords.w) >= 0, "Place shop " + id)
	doc.add_object("mesa_suntrail", Vector3(0, .012, 0), 16.)
	var before := doc.objects.duplicate(true)
	if not _start(doc):
		return
	for model in SHOPS:
		var shop := _target(model)
		if not _check(not shop.is_empty(), "Shop in the play copy " + model):
			continue
		await _counter_views(shop)
		if not await _walk_in(shop):
			continue
		match model:
			"huerta_fruit_stall", "sol_gelato":
				var fruit: bool = model == "huerta_fruit_stall"
				_buy("strawberry" if fruit else "gelato_double")
				_check(game.player.sprint_bonus_left == (55. if fruit else 70.), "Food at " + model)
			"rivet_toolroom":
				_buy("wardrobe")
				_check(commerce._bag().owned.has("wardrobe"), "Garment bag from the workwear counter")
				if await _visit(model):
					var outfit := game.player.get_outfit()
					_choose("fit")
					_tap(KEY_ENTER)
					_check(game.player.get_outfit() != outfit, "Try on a different set of clothes in Rivet")
			"alameda_mercado", "rosal_courtyard":
				_buy("sample")
				_check(game.player.sprint_bonus_left == 15., "Free tasting at " + model)
				if await _visit(model):
					_buy("guide" if model == "alameda_mercado" else "croissant")
					if model == "rosal_courtyard":
						_check(game.player.sprint_bonus_left == 55., "Pastry replaces the shorter tasting bonus")
			"arena_surf_club":
				_choose("look")
				_tap(KEY_ENTER)
				await _ticks(3)
				_check(game.player.camera.fov < 40. and not commerce._bag().owned.has("binoculars"),
						"A trial does not give the binoculars away")
				_tap(KEY_V)
				await _ticks(3)
				if await _visit(model):
					_buy("binoculars")
					_check(commerce._bag().owned.has("binoculars"), "Arena binoculars belong to this outing")
			"lirio_atelier":
				_buy("mug")
				_check(commerce.has_mug(), "Mug goes into the backpack")
				if await _visit(model):
					_check(not _choose("mug").get("disabled", "").is_empty(), "No duplicate mug")
					_tap(KEY_ESCAPE)
	await _directory()
	await _brew(true)
	_check(doc.dirty and before == doc.objects and not DirAccess.dir_exists_absolute(game.campaign_directory),
			"No writes to the editor plan or profile")
	game.free()
	if _start(doc):
		_check(not commerce.has_mug() and commerce._bag().owned.is_empty(), "No purchases carried into a new preview")
		game.free()
	await _market_crew()


func _market_crew() -> void:
	var doc := Session.Document.new()
	for side in 2:
		var model: String = ["huerta_fruit_stall", "sol_gelato"][side]
		for i in Counters.LIMIT:
			var at := Vector3((i - 1.5) * 4.4, .14, side * 64.)
			doc.add_object(Session.Document.Catalog.PAVING_ID, at + Vector3.FORWARD, 0.)
			doc.add_object(model, at, 0.)
	if not _start(doc):
		return
	var hosts := commerce._hosts
	var visits := {}
	for side in [0, 1, 0, 1]:
		var center := Vector3(0, .14, side * 64.)
		game.player.spawn_at(center + Vector3(.0, .03, -3.1), center + Vector3.UP)
		await _ticks(14)
		var outfits := {}
		for id in hosts.active:
			var person := hosts.active[id].person
			outfits[person.look] = id
		_check(outfits.size() == Counters.LIMIT, "Different staff at nearby food stands")
		if visits.has(side):
			_check(visits[side] == outfits, "Same faces when the customer returns")
		visits[side] = outfits
	game.free()


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _walk_in(shop: Dictionary) -> bool:
	var player := game.player
	game.resume()
	if not player.first_person:
		player.toggle_view()
	var route: Array = WALKS[shop.model]
	var model: Node3D = shop.owner
	player.spawn_at(model.to_global(route.front()) + Vector3.UP * .04, shop.point)
	await _ticks(12)
	for i in range(1, route.size() + 1):
		var goal: Vector3 = shop.approach if i == route.size() else model.to_global(route[i])
		_key(KEY_W, true)
		for tick in 240:
			var offset := (goal - player.global_position).slide(Vector3.UP)
			if offset.length() <= .095:
				break
			player.camera.heading = atan2(-offset.x, -offset.z)
			await physics_frame
		_key(KEY_W, false)
		await _ticks(10)
		if not _check(player.is_on_floor() and player.global_position.distance_to(goal) < .33,
				"Walk to %s at %s, ended at %s" % [shop.model, model.to_local(goal), model.to_local(player.global_position)]):
			return false
	player.sprint_bonus_left = 0.
	player.camera.on_foot(player.global_position, shop.point, true)
	await _ticks(12)
	if not _check(game.interactions.current.get("id") == shop.id, "Reach the real prompt at " + shop.model):
		return false
	_tap(KEY_E)
	return _check(paused and menu.visible and commerce._hosts.serving == shop.id, "E after walking into " + shop.model)


func _buy(id: String) -> void:
	var row := _choose(id)
	_check(row.get("price") == 0 and not menu.accept.disabled, "Available on the plan " + id)
	_tap(KEY_ENTER)
	if Menu.needs_confirmation(row):
		_check(menu.page == Menu.Page.CONFIRM, "Confirm replacing an active bonus")
		_tap(KEY_ENTER)
	_check(not paused, "Finish the order for " + id)


func _directory() -> void:
	_tap(KEY_I)
	_choose("mug")
	_tap(KEY_ENTER)
	_check(menu.visible and menu._feedback.text.contains("чайника"), "Explain the mug in the backpack")
	await _shot("lirio-mug")
	_choose("guide")
	_tap(KEY_ENTER)
	for model in SHOPS:
		var row := _choose("pin." + model)
		_check(row.get("marker") == _target(model).get("approach"), "Guide points to " + model)
	_choose("pin.lirio_atelier")
	_tap(KEY_ENTER)
	var nav := game.ui.minimap.navigation
	_check(not paused and nav.goal == _target("lirio_atelier").approach, "Pin the actual raised workbench")


func _brew(mug: bool) -> void:
	var player := game.player
	var car := game.district.find_car("mesa_suntrail")
	if not player.first_person:
		player.toggle_view()
	player.spawn_at(car.to_global(Vector3(0, .74, .96)), car.to_global(Vector3(.82, 1.87, .96)))
	player.sprint_bonus_left = 0.
	await _ticks(12)
	if not _check(game.interactions.current.get("feature") == "kettle", "Focus the Suntrail kettle"):
		return
	_key(KEY_E, true)
	await _ticks(25)
	_key(KEY_E, false)
	var tea := _choose("tea")
	_check(tea.label.contains("Lirio") == mug, "Kettle reflects current ownership")
	if mug:
		await _shot("mesa-tea-marea" if game.outing else "mesa-tea")
	_tap(KEY_ENTER)
	_check(not paused and player.sprint_bonus_left == (30. if mug else 20.), "Tea duration follows the mug")
	player.sprint_bonus_left = 46.
	_tap(KEY_E)
	_check(player.sprint_bonus_left == 46. and commerce.has_mug() == mug,
			"Keep stronger effects and reuse the cup")
