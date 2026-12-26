extends "res://tools/game/interactions/journey/journey.gd"

## -- --walk runs the entire first shift on foot, including both crossings.
## The short run skips travel between businesses, but still walks from the
## starting point to Citrus and goes up the steps into the parked Mesa.
const Mesa := preload("res://scripts/game/interactions/mesa/provider.gd")
const ROUTES := {
	"manta_diner": [Vector2(-28, -10.8), Vector2(-24, -10.8), Vector2(-22, -10), Vector2(-15, -11.2),
			Vector2(19, -11.2)],
	"sienna_tailor": [Vector2(32.5, -10.5), Vector2(32.5, 9.7)],
	"paper_nautilus": [Vector2(40, 10.2), Vector2(48, 10.2)],
	"atm": [Vector2(40, 10.2), Vector2(32.5, 9.7), Vector2(32.5, -10.5), Vector2(19, -11.2),
			Vector2(-15, -11.2)],
	"mesa": [Vector2(-24, -10.8), Vector2(-30, -10.8)],
}
const REWARD := 18
const PRICE := 8
const BANK := 4
const VAULT := 3
const CASH := REWARD - PRICE - BANK - VAULT

var walk := "--walk" in OS.get_cmdline_user_args()
var metres := 0.
var store: Store:
	get: return game.outing.store


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	var reloaded := false
	if _start():
		await _ticks(14)
		if await _breakfast() and await _shopping() and await _savings():
			_verify()
			var history := store.history()
			game.free()
			await process_frame
			if _start():
				await _ticks(14)
				_check(store.history() == history and not store.recovered, "Reload the same receipts from the main slot")
				_verify()
				reloaded = true
	_check(reloaded, "Complete the journey and restart the game")
	await _finish("CITY_JOURNEY_CHECK", {"walk": walk, "metres": snappedf(metres, .1)})


func _start() -> bool:
	_isolate(Session.new())
	root.add_child(game)
	return _check(game.start(null, false) == OK and game.outing and store.ready, "Open isolated Marea")


func _walk_to(goal: Vector3) -> bool:
	var player := game.player
	var origin := player.global_position
	var running := origin.distance_to(goal) > 3.
	if running:
		_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	# Slow to walking speed before each turn and on the Suntrail stairs.
	# Steer towards the original target after an encounter with a pedestrian.
	for i in 180 + ceili(origin.distance_to(goal) * 15):
		var offset := (goal - player.global_position).slide(Vector3.UP)
		if offset.length() <= .095:
			break
		if running and offset.length() < 2.:
			_key(KEY_SHIFT, false)
			running = false
		player.camera.heading = atan2(-offset.x, -offset.z)
		await physics_frame
	_key(KEY_W, false)
	if running:
		_key(KEY_SHIFT, false)
	await _ticks(10)
	var end := player.global_position
	metres += (end - origin).slide(Vector3.UP).length()
	return _check(player.is_on_floor() and player.can_interact() and goal.distance_to(end) < .45,
			"Walk from %s to %s through the live district" % [origin, goal])


func _travel(id: String, goal: Vector3, point: Vector3) -> bool:
	if walk or id == "citrus_market":
		for corner: Vector2 in ROUTES.get(id, []):
			if not await _walk_to(Vector3(corner.x, .14, corner.y)):
				return false
		if not await _walk_to(goal):
			return false
	else:
		game.player.spawn_at(goal + Vector3.UP * .03, point)
	await _look(point)
	return true


func _look(point: Vector3) -> void:
	var camera := game.player.camera
	var aim := camera.global_position.direction_to(point)
	camera.heading = atan2(-aim.x, -aim.z)
	var pitch := asin(-camera.global_basis.z.y)
	camera.turn(Vector2(0, (pitch - asin(aim.y)) / camera.SENSITIVITY), false, true)
	await _ticks(12)


func _stop(model: String, caption := "") -> bool:
	var target := _shop(model)
	if model == "atm":
		var terminals := game.interactions.targets("Банкомат")
		if not _check(terminals.size() == 1, "One Luma Bank near Citrus"):
			return false
		target = terminals.front()
	if not _check(not target.is_empty(), "Missing destination " + model):
		return false
	if not caption.is_empty():
		var places: Array = game.interactions.inventory_provider().work_places()
		var found := places.any(func(place):
			return place.work == "breakfast" and place.caption == caption \
					and place.approach == target.approach and place.reward == REWARD)
		if not _check(found, "Route to " + caption):
			return false
	if not await _travel(model, target.approach, target.point):
		return false
	return await _open(target, model == "citrus_market")


func _story_untouched() -> bool:
	var story := game.outing.state
	return story.id == "side_b" and story.stage == "offer" and story.step == 0 and not story.tracked \
			and store.checkpoint().is_empty() and not store.completed("side_b") and not store.has_contact("niko")


func _breakfast() -> bool:
	_check(game.player.hint().contains("Suntrail") and store.balance() == 0 and store.vault() == 0
			and store.bank_balance() == 0 and store.history().is_empty() and _story_untouched(), "Fresh start by Mesa")
	_tap(KEY_I)
	if not _select("work.find.breakfast"):
		return false
	_tap(KEY_ENTER)
	_check(menu._feedback.text.contains("Citrus"), "Locate the first job with an empty backpack")
	_tap(KEY_ESCAPE)
	_tap(KEY_V)
	_check(game.player.first_person, "Walk in first person")
	if not await _stop("citrus_market", "Завтрак для смены"):
		return false
	if not _select("juice", false) or not _select("sample"):
		return false
	_tap(KEY_ENTER)
	_check(not paused and game.player.sprint_bonus_left == 15 and store.balance() == 0
			and store.bag().samples.has("citrus_market"), "A free tasting starts the sprint bonus")
	if not await _open(_shop("citrus_market")) or not _select("sample", false) or not _select("work.start"):
		return false
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and menu._details.text.contains("%d $" % REWARD)
			and store.shift_state().active.is_empty(), "Show the agreed payment before taking the order")
	_tap(KEY_ENTER)
	var order: Dictionary = store.shift_state().active
	if not _check(not paused and order.get("work") == "breakfast" and order.step == 1
			and order.reward == REWARD and store.balance() == 0, "Take juice without a fee"):
		return false
	if not await _stop("manta_diner", "Забрать выпечку") or not _select("work.collect"):
		return false
	_tap(KEY_ENTER)
	_check(not paused and store.shift_state().active.get("step") == 2 and store.balance() == 0,
			"Collect pastries before payment")
	if not await _stop("sienna_tailor", "Передать завтрак") or not _select("work.finish"):
		return false
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	if not _check(not paused and store.balance() == REWARD and store.shift_state().active.is_empty(),
			"Pay once even on a double confirmation"):
		return false
	if not await _open(_shop("sienna_tailor")):
		return false
	_check(not _has("work.finish") and store.balance() == REWARD and _story_untouched(),
			"No second delivery or story progress when revisiting Sienna")
	_tap(KEY_ESCAPE)
	return true


func _shopping() -> bool:
	if not await _stop("paper_nautilus") or not _select("guide"):
		return false
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and menu._details.text.contains("%d $" % PRICE)
			and store.balance() == REWARD and store.bag().owned.is_empty(), "Review price before paying")
	_tap(KEY_ENTER)
	_check(not paused and store.balance() == REWARD - PRICE and store.bag().owned.has("guide"),
			"Buy a guide with the first earnings")
	_tap(KEY_I)
	if not _select("guide"):
		return false
	_tap(KEY_ENTER)
	if not _select("pin.citrus_market"):
		return false
	_tap(KEY_ENTER)
	var door: Vector3 = _shop("citrus_market").approach
	_check(not paused and game.ui.minimap.navigation.waypoint.is_equal_approx(Vector2(door.x, door.z)),
			"The guide marks the nearest Citrus entrance for the return trip")
	_tap(KEY_L)
	return _check(game.lighting.evening, "Return to the bank in the evening")


func _savings() -> bool:
	if not await _stop("atm") or not await _review_transfer("bank_in", BANK):
		return false
	_check(store.bank_balance() == 0 and store.balance() == REWARD - PRICE, "Pending bank transfer")
	_tap(KEY_ENTER)
	_check(menu.visible and store.bank_balance() == BANK and store.balance() == CASH + VAULT
			and store.vault() == 0, "Deposit only into the personal account")
	_tap(KEY_ESCAPE)
	var car := game.district.find_car("mesa_suntrail")
	if not _check(is_instance_valid(car), "Parked family coach"):
		return false
	var inside := car.to_global(Vector3(.48, .72, -1.24))
	var landing := car.to_global(Vector3(3.38, .14, -1.24))
	if not await _travel("mesa", landing, inside + Vector3.UP * 1.65) or not await _walk_to(inside):
		return false
	await _look(car.to_global(Vector3(-.4, .91, -1.59)))
	var target := game.interactions.current
	if not _check(Mesa.inside(game.player, car) and target.get("feature") == "vault", "Focus the safe from inside"):
		return false
	if not await _open(target) or not await _review_transfer("deposit", VAULT):
		return false
	_check(store.vault() == 0 and store.balance() == CASH + VAULT, "Pending family transfer")
	_tap(KEY_ENTER)
	_check(menu.visible and store.vault() == VAULT and store.balance() == CASH and store.bank_balance() == BANK,
			"Family deposit leaves the bank account intact")
	_tap(KEY_ESCAPE)
	return true


func _verify() -> void:
	var history := store.history()
	_check(history.map(func(item): return item.kind) == ["deposit", "bank_in", "purchase", "shift",
			"shift_visit", "shift_start", "purchase"] and history[3].amount == REWARD
			and history[3].work == "breakfast", "Seven receipts with one payout")
	var shifts := store.shift_state()
	_check(shifts.number == 1 and shifts.completed == {"breakfast": 1} and shifts.active.is_empty()
			and _story_untouched(), "One completed order, no accepted episode")
	_check(store.balance() == CASH and store.bank_balance() == BANK and store.vault() == VAULT
			and store.bag().owned == {"guide": true} and store.bag().samples == {"citrus_market": true},
			"Persist cash, bank, family safe, guide and tasting")
	_tap(KEY_J)
	var book := game.outing.book
	_check(book.visible and book._balance.text == "%d $" % CASH and book._vault.text == "%d $" % VAULT
			and book._account.text.ends_with("%d $" % BANK) and book._title.text == "Сторона Б",
			"Journal agrees with all three balances and the first offer")
	_tap(KEY_J)
	_tap(KEY_I)
	_check(menu.visible and _has("guide") and _has("work.find.breakfast") and not _has("work.info"),
			"Reopen the backpack with the guide and the next offer")
	_tap(KEY_ESCAPE)
