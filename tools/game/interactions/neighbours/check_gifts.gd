extends "res://tools/game/interactions/neighbours/check_neighbours.gd"

const Store := preload("res://scripts/game/campaign/store.gd")


func _run() -> void:
	var plan := Document.new()
	plan.add_road("street_straight_32", Vector3.ZERO)
	plan.routes.append({"mode": "walk", "points": [[2, .15, 5.4], [30, .15, 5.4]]})
	plan.add_object("bayglass_flower_stand", Vector3(-4, 0, 3), -40.)
	if _start(plan):
		await _ticks(8)
		await _gift(game.district.motion.actors[0], "bayglass_flower_stand")
		_check(not FileAccess.file_exists(game.campaign_directory.path_join("slot-marea.json")),
				"No save for the free gift")
		game.free()
	if _start(null):
		await _ticks(8)
		var store := game.outing.store
		_check(store.complete_job("gift_test", 20) == OK, "Fund the isolated test campaign")
		var actor := game.district.motion._contacts.promenade.walkers[0]
		await _gift(actor, "bayglass_florist")
		var saved := Store.new()
		_check(saved.open("marea", "solo", game.campaign_directory) == OK and saved.balance() == 11,
				"Only the original bouquet purchase was charged")
		var last := saved.history()[0]
		_check(last.kind == "gift" and last.recipient == "walker_%08x" % actor.variant_key and
				not saved.bag().owned.has("bouquet"), "Persist the recipient and consume only one bouquet")
		var folder := game.campaign_directory
		game.free()
		_check(not DirAccess.dir_exists_absolute(folder), "Remove the isolated bouquet slot")
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("NEIGHBOUR_GIFTS_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _gift(actor: Actor, model: String) -> void:
	var inventory = game.interactions.inventory_provider()
	var shops := game.interactions.targets("Магазин")
	var index := shops.find_custom(func(t): return t.model == model)
	_check(index >= 0 and not inventory.has_bouquet(), "Find Bayglass without a starting gift")
	if index < 0:
		return
	var shop := shops[index]
	var stock: Array = inventory.actions(shop)
	var item := stock.find_custom(func(a): return a.id == "bouquet")
	_check(item >= 0 and inventory.perform(shop, stock[item], 0).ok and inventory.has_bouquet(),
			"Pick up a real bouquet from the shop")
	var target := await _approach(actor)
	if target.is_empty():
		return
	_key(KEY_E)
	await _ticks(26)
	_key(KEY_E, false)
	var menu := game.interactions.menu
	var slot := menu._actions.find_custom(func(a): return a.id == "gift")
	_check(menu.visible and slot >= 0, "A nearby walker can receive the flowers")
	if slot < 0:
		return
	var gift: Dictionary = menu._actions[slot]
	for i in slot:
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(inventory.has_bouquet() and menu.visible, "Confirm before giving away an item")
	_key(KEY_ESCAPE)
	_check(inventory.has_bouquet(), "Back leaves the bouquet in the bag")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_check(not paused and not inventory.has_bouquet() and game.interactions.prompt.speaker == target.id,
			"The intended person thanks the player")
	_check(not neighbours.perform(target, gift, 0).ok, "Do not duplicate a hand-off")
	await _ticks(54)
	var holder := game.district.motion._contacts.promenade if game.outing else game.district.motion._crowd
	var flowers: Provider.Bouquet
	for node in holder.get_children():
		if node is Provider.Bouquet:
			flowers = node
	_check(flowers and flowers.visible and flowers.mesh.get_surface_count() == 4, "Keep paper, petals and both leaf colours")
	if not flowers:
		return
	var hand := flowers.to_global(Provider.Bouquet.GRIP)
	_check(hand.distance_to(actor.at + Vector3.UP * 1.15) < .68, "The gift reaches the selected hand")
	await _ticks(225)
	_check(is_instance_valid(flowers) and flowers.to_global(Provider.Bouquet.GRIP).distance_to(hand) > .3,
			"The bouquet travels with its recipient after walking resumes")
	game.player.spawn_at(Vector3(38, .2, 0), Vector3(39, 1.8, 0))
	await _ticks(5)
	_check(not is_instance_valid(flowers), "A distant recipient does not keep a close-up mesh")
