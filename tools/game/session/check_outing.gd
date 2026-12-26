extends SceneTree

## End-to-end controls and persistence. The job, patrol and wallet suites
## exercise their internal rules separately. Never read a player's save.
const Session := preload("res://scripts/game/session.gd")
const Document := Session.Document
const Music := Session.JobController.Record

var folder := "res://.godot/outing_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var slot := folder.path_join("slot-marea.json")
var game: Session
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		errors.append(label)
		push_error(label)
	return condition


func _start(plan: Document = null) -> bool:
	game = Session.new()
	game.campaign_directory = folder
	root.add_child(game)
	if not _check(game.start(plan, false) == OK, "Build the playable city"):
		return false
	await _settle()
	if plan:
		return true
	return _check(game.outing != null and game.outing.store.ready and not game.outing.state.is_empty(),
			"Attach the episode to Marea")


func _leave() -> void:
	game.request_return()
	game.free()
	_check(not paused and not has_group(&"game_transport"), "Release pause and all vehicles")


func _settle() -> void:
	for i in 8:
		await physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _click(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _visit(place: String) -> void:
	var feet := game.outing.jobs.place(place)
	game.player.spawn_at(feet, feet + Vector3.UP * 1.65 + Vector3.RIGHT * 4.0)
	await _settle()
	_check(game.player.is_on_floor() and game.player.global_position.distance_to(feet) < .35,
			"Walkable interaction at " + place)
	if game.outing.state.place == place:
		match place:
			"records", "clock":
				var id := "Lea" if place == "records" else "Niko"
				var contact := game.district.get_node_or_null("JobContacts/" + id) as Node3D
				_check(contact and contact.is_visible_in_tree() and contact.position.distance_to(feet) < 2,
						"Meet " + id + " at the assigned entrance")
			"hall": _pickup("CoastlightCase")
			"cinema": _pickup("PosterBox")
	_key(KEY_Q)


func _pickup(id: String) -> void:
	var prop := game.district.get_node_or_null(id) as Node3D
	if not _check(prop and prop.is_visible_in_tree(), "The player can see " + id):
		return
	var body := prop.get_node("StreetCollision") as StaticBody3D
	var center := prop.global_position
	var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * .1,
			center - Vector3.UP * .1, 1, [body.get_rid()])
	var ground := prop.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not ground.is_empty() and ground.position.distance_to(center) < .01,
			"Prop rests at the real paving level " + id)
	if id == "CoastlightCase":
		_check(prop.get_node("concert_reel_case/Extension").is_visible_in_tree(), "Tape in the case before pickup")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = Vector2i(1280, 720)
	if not _check(not DirAccess.dir_exists_absolute(folder), "Private campaign folder"):
		quit(1)
		return
	for phase in [_departure, _return_and_finish, _reload_and_replay]:
		if await _start():
			await phase.call()
		_leave()
		if not errors.is_empty():
			break
	if errors.is_empty():
		await _free_play()
	for file in [slot, slot + ".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(folder):
		DirAccess.remove_absolute(folder)
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("OUTING_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _departure() -> void:
	var run := game.outing
	var map := game.ui.minimap
	var nav := map.navigation
	if DisplayServer.get_name() == "headless":
		await _hud_layout()
	_check(run.state.stage == "offer" and not nav.mission and run.store.history().is_empty(),
			"Free roam until the player accepts the offer")
	_key(KEY_J)
	await process_frame
	_check(paused and not game.player.enabled and run.book.is_visible_in_tree() and not run.hud.visible,
			"Journal suspends play")
	_key(KEY_Q)
	_check(run.state.stage == "offer", "No action from behind the journal")
	_key(KEY_ESCAPE)
	_key(KEY_Q)
	_check(not paused and nav.objective == run.jobs.place("records") and nav.mode == "walk"
			and not nav.points.is_empty() and run.state.step == 1, "Q routes to Side B on foot")
	_key(KEY_F)
	await _settle()
	_check(game.player.vehicle == game.district.find_car("mesa_suntrail") and nav.mode == "car"
			and nav.mission and not nav.points.is_empty(), "Keep the job while switching to the camper")
	_key(KEY_F)
	await _settle()
	_check(not game.player.vehicle and nav.mode == "walk", "Return to pedestrian directions")
	_key(KEY_J)
	await process_frame
	_click(run.book._primary)
	_check(paused and map.expanded and map.visible and not run.book.visible and not run.hud.visible,
			"Journal opens the map without resuming")
	_key(KEY_M)
	_check(not paused and run.hud.visible and not map.expanded, "Map returns to the job")
	await _visit("records")
	_check(nav.objective == run.jobs.place("hall") and run.patrol and run.patrol._witness.visible,
			"The record pickup has a witness")
	await _visit("hall")
	if not _check(run.state.stage == "pursuit" and run.patrol and not nav.mission, "Pick up the tape"):
		return
	_check(not game.district.get_node("CoastlightCase/concert_reel_case/Extension").visible
			and not run.hud._flash.visible, "The empty case stays behind and the call replaces the previous prompt")
	var before := run.patrol.status()
	_key(KEY_M)
	await process_frame
	_check(paused and before.phase == "warning" and before == run.patrol.status(),
			"Map freezes the witness call")
	_key(KEY_ESCAPE)
	run.advance(6.5)
	_check(map._patrol.is_finite() and run.patrol._car.visible and run.patrol._car._siren.playing,
			"Dispatcher starts the real marked patrol")
	_key(KEY_ESCAPE)
	_check(paused and game.ui.pause_menu.visible and FileAccess.file_exists(slot), "Leave mid-chase via pause")


func _hud_layout() -> void:
	var original := root.size
	var hud := game.outing.hud
	var map := game.ui.minimap
	var prompt := game.interactions.prompt
	var place := game.ui.get("_place") as Label
	var marker := PanelContainer.new()
	marker.size = Vector2(220, 56)
	hud.flash("Адрес", "Загляните в ателье после доставки.\nВ журнале останется запись\nо встрече.")
	for screen in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(800, 600)]:
		root.size = screen
		await _settle()
		var title := hud._job.get_global_rect()
		var notice := hud._flash.get_global_rect()
		var chart := map.get_global_transform_with_canvas() * map.hud_rect()
		var frame := Rect2(Vector2.ZERO, Vector2(screen))
		_check(hud._job.is_visible_in_tree() and hud._flash.is_visible_in_tree() and map.is_visible_in_tree()
				and frame.encloses(chart) and frame.encloses(title) and frame.encloses(notice)
				and not title.intersects(notice) and not title.intersects(chart) and not notice.intersects(chart),
				"Two job cards and map fit at " + str(screen))
		if place and place.is_visible_in_tree():
			_check(not title.intersects(place.get_global_rect()), "Leave the district name visible at " + str(screen))
		var clear := true
		for y in range(0, int(prompt.size.y), 4):
			prompt._place(marker, Vector2(100, y), 48)
			var bounds := prompt.get_global_transform_with_canvas() * marker.get_rect()
			if title.intersects(bounds) or notice.intersects(bounds) or chart.intersects(bounds) or not frame.encloses(bounds):
				clear = false
				break
		_check(clear, "Projected E marker clears both cards and the minimap at " + str(screen))
	marker.free()
	hud._process(hud.FLASH_TIME)
	root.size = original
	await _settle()


func _escape() -> void:
	# Advance the live pursuit in its normal fixed substeps with the player
	# beyond sight. The police suite covers pursuit around individual corners.
	var run := game.outing
	await _visit("records")
	_check(run.state.stage == "pursuit", "Q cannot hand over the tape during a chase")
	run.advance(13.0)
	_check(run.state.stage == "task" and run.state.step == 4 and not game.ui.minimap._patrol.is_finite()
			and game.ui.minimap.navigation.objective == run.jobs.place("records"), "Escape enables handover")
	_key(KEY_Q)


func _music() -> void:
	var record := game.district.get_node_or_null("SideBRecord") as Music
	if not _check(record != null, "Install the concert recording in the shop"):
		return
	var limit := Time.get_ticks_msec() + 5000
	while not record.playing and Time.get_ticks_msec() < limit:
		await process_frame
	_check(record.playing and record.stream == Music.clip()
			and record.global_position.distance_to(game.outing.jobs.place("records")) < 3,
			"Side B plays its local loop")


func _return_and_finish() -> void:
	var run := game.outing
	var map := game.ui.minimap
	_check(run.state.stage == "task" and run.state.step == 2 and run.store.balance() == 0
			and map.navigation.objective == run.jobs.place("hall")
			and not map._patrol.is_finite(), "Reload requires another pickup, never an automatic escape")
	await _visit("hall")
	run.advance(18.0)
	if not _check(run.state.stage == "offer" and run.store.history().is_empty()
			and not map._patrol.is_finite() and not map.navigation.mission, "Standing still fails without payment"):
		return
	_key(KEY_R)
	await _settle()
	_key(KEY_J)
	await process_frame
	_click(run.book._primary)
	_check(not paused and run.state.step == 1, "Retry from the offer in the journal")
	await _visit("records")
	await _visit("hall")
	await _escape()
	_check(run.store.balance() == 240 and run.store.has_contact("niko") and run.state.id == "encore"
			and run.state.stage == "offer", "Unlock Niko and pay for the tape once")
	await _music()
	_key(KEY_J)
	await process_frame
	_check(not run.book._amount.editable and run.book._contact.text.contains("Нико"),
			"Niko is visible at the shop, the safe is not available here")
	_key(KEY_J)
	_key(KEY_Q)
	_check(map.navigation.objective == run.jobs.place("cinema"), "Accept the second errand")
	await _visit("cinema")
	_check(map.navigation.objective == run.jobs.place("clock"), "Take posters to the clock tower")
	await _visit("clock")
	_key(KEY_Q)
	_check(not game.district.has_node("PosterBox"), "Remove the box and its collision after pickup")
	_check(run.state.stage == "done" and not map.navigation.mission and run.store.balance() == 400
			and run.store.history().size() == 2, "Two rewards, no duplicate on extra Q")
	_key(KEY_R)
	await _settle()
	_key(KEY_J)
	await process_frame
	_click(run.book._max)
	_click(run.book._send)
	_check(run.store.vault() == 400 and run.store.balance() == 0, "Store both rewards at the camper")
	_click(run.book._withdraw)
	run.book._amount.text = "125"
	run.book._amount.text_changed.emit("125")
	_click(run.book._send)
	_check(run.store.vault() == 275 and run.store.balance() == 125, "Withdraw a personal share")


func _reload_and_replay() -> void:
	var run := game.outing
	_check(run.state.stage == "done" and run.store.has_contact("niko") and run.store.balance() == 125
			and run.store.vault() == 275, "Restore both balances and the completed episode")
	await _music()
	_key(KEY_J)
	await process_frame
	_click(run.book._primary)
	_check(not paused and run.state.replay and run.state.reward == 0, "Replay from the journal")
	_key(KEY_Q)
	await _visit("records")
	await _visit("hall")
	await _escape()
	_key(KEY_Q)
	await _visit("cinema")
	await _visit("clock")
	_check(run.state.stage == "done" and run.store.balance() == 125 and run.store.vault() == 275
			and run.store.history().size() == 4, "Replay cannot pay out either job twice")


func _free_play() -> void:
	var before := FileAccess.get_file_as_bytes(slot)
	var plan := Document.new()
	plan.add_road("avenue_straight_32", Vector3.ZERO)
	if await _start(plan):
		_key(KEY_J)
		_key(KEY_Q)
		_check(not paused and not game.outing and not game.district.has_node("SideBRecord")
				and not game.ui.minimap.navigation.mission, "Play-on-plan contains no Marea campaign")
	_leave()
	_check(not before.is_empty() and FileAccess.get_file_as_bytes(slot) == before,
			"Free play leaves the campaign file intact")
