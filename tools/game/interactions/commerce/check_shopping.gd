extends "res://tools/game/interactions/commerce/play_case.gd"


func _initialize() -> void:
	_run.call_deferred(_campaign, _plan, "SHOPPING_CHECK")


func _amount(id: String, value: int) -> Dictionary:
	var action := _choose(id)
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.AMOUNT and menu.amount.has_focus(), "Amount input for " + id)
	menu.amount.text = str(value)
	menu.amount.text_changed.emit(menu.amount.text)
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and menu._details.text.contains(str(value)), "Review " + id)
	return action


func _campaign() -> void:
	var store := game.outing.store
	_check(store.balance() == 0 and store.bank_balance() == 0 and store.history().is_empty()
			and not DirAccess.dir_exists_absolute(folder), "No money or writes at launch")
	if not await _visit("citrus_market"):
		return
	_choose("juice")
	_check(menu.accept.disabled, "No credit before the first payment")
	_choose("sample")
	await _shot("01-citrus")
	_tap(KEY_ENTER)
	_check(not paused and game.player.sprint_bonus_left == 15 and store.balance() == 0,
			"Free tasting applies immediately")
	_check(store.pay_shift("first_run", "courier", 80) == OK, "Isolated shift payment")
	if not await _visit("citrus_market"):
		return
	var order := _choose("juice")
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and store.balance() == 80, "Review order before paying")
	await _shot("02-confirm")
	_tap(KEY_ESCAPE)
	_check(menu.page == Menu.Page.LIST and store.balance() == 80, "Cancel before payment")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_check(not paused and store.balance() == 77 and game.player.sprint_bonus_left == 40,
			"Purchase and replace, never stack, the effect")
	await physics_frame
	await physics_frame
	var remaining := game.player.sprint_bonus_left
	commerce.perform(_target("citrus_market"), order, 0)
	_check(store.balance() == 77 and remaining < 40 and game.player.sprint_bonus_left == remaining,
			"Duplicate orders grant neither money nor time")
	if not await _visit("atm"):
		return
	var deposit := _amount("bank_in", 50)
	await _shot("04-deposit")
	_tap(KEY_ENTER)
	_check(menu.visible and store.bank_balance() == 50 and store.balance() == 27 and store.vault() == 0,
			"Deposit changes only personal balances")
	commerce.perform(_target("atm"), deposit, 50)
	_check(store.bank_history().size() == 1 and store.balance() == 27, "No duplicate deposit")
	_amount("bank_out", 51)
	_tap(KEY_ENTER)
	_check(not menu._feedback.text.is_empty() and store.balance() == 27 and store.bank_balance() == 50,
			"Refuse overdraft")
	_amount("bank_out", 10)
	_tap(KEY_ENTER)
	_choose("statement")
	_tap(KEY_ENTER)
	_check(menu._feedback.text.contains("+50") and menu._feedback.text.contains("−10")
			and store.balance() == 37 and store.bank_balance() == 40, "Statement agrees with balances")
	await _shot("05-statement")
	_tap(KEY_ESCAPE)
	_tap(KEY_J)
	_check(game.outing.book.visible and game.outing.book._account.text.ends_with("40 $")
			and game.outing.book._changes[0].text == "+10 $" and game.outing.book._changes[1].text == "−50 $"
			and game.outing.book._changes[2].text == "−3 $", "Job book shows the matching cash amounts")
	await _shot("06-journal")
	_tap(KEY_J)
	if not await _visit("paper_nautilus"):
		return
	_choose("guide")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_check(store.balance() == 29 and store.bag().owned.has("guide"), "Buy guide")
	_tap(KEY_I)
	_choose("guide")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_check(menu.visible and menu._actions[menu.cursor].id == "guide", "Return to backpack from directory")
	_tap(KEY_ENTER)
	_choose("pin.side_b_records")
	await _shot("07-guide")
	_tap(KEY_ENTER)
	var at: Vector3 = _target("side_b_records").approach
	_check(not paused and game.ui.minimap.navigation.waypoint.is_equal_approx(Vector2(at.x, at.z)),
			"Guide pins the safe approach to the selected shop")
	if not await _visit("bayglass_florist"):
		return
	_choose("bouquet")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	var receipt := commerce.gift_receipt()
	_check(commerce.has_bouquet() and commerce.give_bouquet(receipt, "walker_test").ok
			and not commerce.give_bouquet(receipt, "walker_test").ok and not commerce.has_bouquet()
			and store.balance() == 20, "Single bouquet handover")
	if await _visit("sienna_tailor"):
		_choose("wardrobe")
		_tap(KEY_ENTER)
		_tap(KEY_ENTER)
		_tap(KEY_C)
		_tap(KEY_I)
		_choose("save")
		_tap(KEY_ENTER)
		_check(store.bag().outfit == 1 and store.balance() == 8, "Pay once and remember a quick-change outfit")
		_tap(KEY_C)
		_check(game.player.get_outfit() == 2, "Free outfit cycling still works")
		_tap(KEY_I)
		_choose("wear")
		_tap(KEY_ENTER)
		_check(game.player.get_outfit() == 1 and store.balance() == 8, "Reuse favourite without a charge")
		if game.has_method("open_wardrobe"):
			await _style()


func _style() -> void:
	# The full fitting room is optional. Only its explicit Apply command
	# writes to the temporary profile. The backpack belongs to this campaign.
	if not await _visit("sienna_tailor"):
		return
	_choose("atelier")
	_tap(KEY_ENTER)
	await process_frame
	await process_frame
	if not _check(paused and is_instance_valid(game.get("_wardrobe")) and not menu.visible,
			"Open the full fitting room from the shop"):
		return
	_tap(KEY_RIGHT)
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await process_frame
	await process_frame
	var avatar: Node = game.player.get_node("Boardwalk")
	var favourite: Dictionary = avatar.call("style")
	_tap(KEY_I)
	_choose("save")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_check(game.outing.store.bag().style == favourite and game.outing.store.balance() == 8,
			"Remember the actual fitting room appearance")
	_tap(KEY_K)
	await process_frame
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await process_frame
	await process_frame
	var path := folder.path_join("wardrobe.json")
	var stamp := FileAccess.get_sha256(path)
	_check(not stamp.is_empty() and avatar.call("style") != favourite, "Change the independent style profile")
	_tap(KEY_I)
	_choose("wear")
	_tap(KEY_ENTER)
	_check(avatar.call("style") == favourite and FileAccess.get_sha256(path) == stamp,
			"Wear the saved look without replacing the new profile")


func _plan() -> void:
	var path := folder.path_join("slot-marea.json")
	var before := FileAccess.get_sha256(path)
	var plan := Session.Document.new()
	plan.new_starter()
	var snapshot := plan.objects.duplicate(true)
	if not _start(plan):
		return
	if await _visit("atm"):
		_amount("bank_in", 55)
		_tap(KEY_ENTER)
		_check(menu._feedback.text.contains("Пример") and not game.outing, "Illustrative operations on a plan")
		await _shot("08-demo")
		_tap(KEY_ESCAPE)
	if await _visit("bayglass_florist"):
		_choose("bouquet")
		_tap(KEY_ENTER)
		_check(commerce.has_bouquet() and commerce.give_bouquet(commerce.gift_receipt(), "walker_test").ok,
				"Free play bouquet")
	if await _visit("sienna_tailor"):
		_check(not menu._actions.any(func(row): return row.id == "atelier"), "Free fitting never opens a profile writer")
		_choose("fit")
		_tap(KEY_ENTER)
		_check(game.player.get_outfit() == 1, "Fitting changes clothes on the spot")
	if await _visit("side_b_records"):
		_choose("single")
		_tap(KEY_ENTER)
		_tap(KEY_I)
		_choose("single")
		_tap(KEY_ENTER)
		_check(is_instance_valid(commerce._equipment._record), "Listen to the local Side B recording")
		_tap(KEY_I)
		_choose("single")
		_tap(KEY_ENTER)
		_check(not commerce._equipment._record, "Stop the recording")
	if await _visit("poppy_surf"):
		_choose("binoculars")
		_tap(KEY_ENTER)
		game.player.spawn_at(game.player.global_position, _target("citrus_market").point + Vector3.UP * 3)
		await physics_frame
		await physics_frame
		_tap(KEY_V)
		_tap(KEY_I)
		_choose("binoculars")
		_tap(KEY_ENTER)
		await process_frame
		await process_frame
		_check(game.player.first_person and game.player.camera.fov < 40, "Use binoculars")
		await _shot("09-lenses")
		_tap(KEY_ESCAPE)
		await process_frame
		await process_frame
		_check(paused and not game.player.first_person and game.player.camera.fov > 60,
				"Pause restores view and camera")
		_tap(KEY_ESCAPE)
		for first: bool in [false, true]:
			var fov := game.player.camera.fov
			_tap(KEY_I)
			_choose("binoculars")
			_tap(KEY_ENTER)
			await physics_frame
			var key := InputEventKey.new()
			key.physical_keycode = KEY_V
			key.keycode = KEY_V
			key.pressed = true
			root.push_input(key, true)
			await physics_frame
			await physics_frame
			key.echo = true
			root.push_input(key, true)
			key.echo = false
			key.pressed = false
			root.push_input(key, true)
			_check(game.player.first_person == first and is_equal_approx(game.player.camera.fov, fov),
					"Holding V puts the binoculars away and restores the previous view")
			_tap(KEY_V)
			_check(game.player.first_person != first, "A new press changes the camera normally")
		_tap(KEY_I)
		_choose("binoculars")
		_tap(KEY_ENTER)
		await physics_frame
		var car := game.district.find_car("juniper")
		_check(car and game.player.board(car), "Enter a car while using the binoculars")
		await physics_frame
		await physics_frame
		_check(not game.player.first_person and game.player.camera.fov > 50,
				"Driving uses the original camera")
	_check(plan.objects == snapshot and not plan.dirty and FileAccess.get_sha256(path) == before
			and not FileAccess.file_exists(folder.path_join("plan-look.json")),
			"Untouched city and campaign")
	game.free()
