extends "res://tools/game/interactions/mesa/check_mesa.gd"

## The journal is available all around the parked home. Starting the
## episode still requires its original point outside the entrance.
func _run() -> void:
	if _start(null):
		var card := game.outing.hud._job
		await _tick()
		_check(card.key.visible and card.action.text == "Взять дело", "Q at the original door")
		if await _visit("kettle"):
			_check(not card.key.visible and card.action.text == "Подойди к двери снаружи",
					"Inside the home, direct the visitor to the correct side of the door")
			_tap(KEY_Q)
			_check(game.outing.state.stage == "offer", "The kitchen cannot start the episode")
		game.return_home()
		await _tick()
		game.player.receive_traffic_impulse(Vector3.RIGHT * 4.1)
		await _tick(35)
		_check(game.player._reaction.locked and game.player.is_on_floor() and not card.key.visible
				and game.outing.jobs.can_interact(game.player.global_position), "Down within reach of the door")
		_tap(KEY_J)
		_check(game.outing.book.visible and not game.outing.book._can_take, "Journal waits for recovery")
		_tap(KEY_ESCAPE)
		_tap(KEY_Q)
		_check(game.outing.state.stage == "offer" and game.outing.store.checkpoint().is_empty(),
				"No story checkpoint while down")
		await _tick(85)
		_check(game.player.can_interact() and card.key.visible, "Restore Q after standing up")
		_tap(KEY_Q)
		_check(game.outing.state.stage == "task" and game.outing.state.place == "records",
				"The same exterior Q starts Side B")
		var folder := game.campaign_directory
		game.free()
		_check(not DirAccess.dir_exists_absolute(folder), "Remove the isolated story checkpoint")
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("MESA_HOME_HINT_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)
