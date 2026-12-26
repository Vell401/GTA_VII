extends "res://tools/game/interactions/journey/check_journey.gd"

## Walk from the Suntrail to the bank twice. In between, leave the
## conversation mid-reply and restart with the same isolated receipt.
const Slot := preload("res://tools/game/interactions/session_slot.gd")
const Neighbours := preload("res://scripts/game/interactions/neighbours/provider.gd")


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	if await _restart():
		_check(store.complete_job("donor_test", 20) == OK and
				store.purchase("peonies", "bayglass_florist", "bouquet") == OK,
				"Begin with one paid bouquet")
		var first := await _meet()
		if not first.is_empty() and await _give(first):
			var recipient := Neighbours._recipient(first.actor)
			var history := store.history()
			await _depart(first)
			if await _restart():
				_check(store.history() == history, "Returning does not duplicate the purchase or gift")
				var second := await _meet()
				if not second.is_empty():
					_check(Neighbours._recipient(second.actor) == recipient and second.id != first.id,
							"Meet the same person in a newly instantiated crowd")
					await _continue_to_bank(second)
					_check(store.history() == history, "Free directions never alter the ledger")
	await _finish("NEIGHBOUR_REUNION_CHECK", {"metres": snappedf(metres, .1)})


func _restart() -> bool:
	var next := Session.new()
	Slot.isolate(next)
	if game:
		var file := "slot-marea.json"
		DirAccess.make_dir_recursive_absolute(next.campaign_directory)
		_check(DirAccess.copy_absolute(game.campaign_directory.path_join(file),
				next.campaign_directory.path_join(file)) == OK, "Restore the same journal")
		game.free()
		await process_frame
	game = next
	root.add_child(game)
	if not _check(game.start(null, false) == OK, "Start a fresh Marea"):
		return false
	game.player.toggle_view()
	await _ticks(14)
	return true


func _meet() -> Dictionary:
	var player := game.player
	var origin := player.global_position
	var bank: Dictionary = game.interactions.targets("Банкомат")[0]
	var mark := {}
	_key(KEY_W, true)
	for i in 350:
		var gap: Vector3 = bank.approach - player.global_position
		player.camera.heading = atan2(-gap.x, -gap.z)
		await physics_frame
		if game.interactions.current.has("actor"):
			mark = game.interactions.current
			break
	_key(KEY_W, false)
	metres += origin.distance_to(player.global_position)
	_check(not mark.is_empty(), "A walker crosses the real route to Luma Bank")
	return mark


func _give(first: Dictionary) -> bool:
	if not await _open(first, true) or not _select("gift"):
		return false
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	await _ticks(25)
	return _check(game.interactions.prompt.speaker == first.id and
			store.bouquet_recipients().has(Neighbours._recipient(first.actor)), "Give the live walker the bouquet")


func _depart(first: Dictionary) -> void:
	var at := game.player.global_position
	_key(KEY_S, true)
	await _ticks(82)
	_key(KEY_S, false)
	await _ticks(8)
	metres += at.distance_to(game.player.global_position)
	var prompt := game.interactions.prompt
	_check(not prompt.reply.visible and prompt.speaker.is_empty() and not paused,
			"Leaving mid-reply removes the speech bubble")
	_check(game.district.motion._contacts._listener != first.actor and first.actor.speed > 0,
			"The speaker leaves the exchange without an extra key")


func _continue_to_bank(second: Dictionary) -> void:
	_tap(KEY_E)
	await _ticks(14)
	var prompt := game.interactions.prompt
	_check(prompt.speaker == second.id and prompt._message.text.contains("пионы"),
			"The recipient, and only that recipient, recognises the returning donor")
	if not await _open(second, true) or not _select("Банкомат"):
		return
	_tap(KEY_ENTER)
	var bank: Dictionary = game.interactions.targets("Банкомат")[0]
	_check(game.ui.minimap.navigation.goal.is_equal_approx(bank.approach),
			"Ask for the actual bank's standing point")
	# Pass the produce racks on the same stretch of pavement as the
	# breakfast run, leaving space for the other walkers.
	for corner: Vector2 in ROUTES.manta_diner.slice(0, 3):
		if not await _walk_to(Vector3(corner.x, .14, corner.y)):
			return
	if not await _walk_to(bank.approach):
		return
	await _look(bank.point)
	if await _open(bank):
		_check(_has("statement") and not prompt.reply.visible, "Reach the bank without a stale reply")
		_tap(KEY_ESCAPE)
