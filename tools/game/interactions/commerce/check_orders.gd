extends "res://tools/game/interactions/commerce/play_case.gd"

const Shifts := Provider.Store.Shifts
var changes := 0


func _initialize() -> void:
	_run.call_deferred(_campaign, _plan, "ORDER_PLAY_CHECK")


func _marker(work: String) -> Dictionary:
	for mark in commerce.work_places():
		if mark.work == work:
			return mark
	return {}


func _counter(mark: Dictionary) -> Dictionary:
	for shop: Dictionary in game.interactions.targets("Магазин"):
		if shop.point.is_equal_approx(mark.point):
			return shop
	return {}


func _open(mark: Dictionary) -> bool:
	var shop := _counter(mark)
	if not _check(not shop.is_empty(), "Resolve marker " + str(mark)):
		return false
	return await _visit(shop.model, shop)


func _take(work: String, shot := "") -> bool:
	var start := _marker(work)
	if not _check(not start.is_empty() and not start.active, "Find available assignment " + work):
		return false
	if not await _open(start):
		return false
	_choose("work.start")
	_tap(KEY_ENTER)
	if not _check(menu.page == Menu.Page.CONFIRM and not _marker(work).active, "Preview the route"):
		return false
	if not shot.is_empty():
		await _shot(shot)
	_tap(KEY_ESCAPE)
	_check(not _marker(work).active, "Back before accepting leaves the offer available")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	return _check(not paused and commerce.work_places().size() == 1 and _marker(work).get("active", false),
			"Accept one assignment " + work)


func _collect() -> bool:
	var pickup := _marker(Shifts.BREAKFAST)
	if not await _open(pickup):
		return false
	_choose("work.collect")
	_tap(KEY_ENTER)
	var next := _marker(Shifts.BREAKFAST)
	return _check(not paused and next.active and next.approach != pickup.approach, "Collect food at the second counter")


func _finish(work: String, shot := "") -> bool:
	var last := _marker(work)
	if not await _open(last):
		return false
	var click := _choose("work.finish")
	var counter := _counter(last)
	if not shot.is_empty():
		await _shot(shot)
	_tap(KEY_ENTER)
	_check(not commerce.perform(counter, click, 0).ok, "Late second delivery is rejected")
	return _check(not paused and not _marker(work).get("active", true), "Refresh offers after delivery")


func _campaign() -> void:
	var store := game.outing.store
	commerce.work_changed.connect(func(): changes += 1)
	for tick in 12:
		await physics_frame
	_check(store.balance() == 0 and store.history().is_empty() and game.outing.state.stage == "offer",
			"Available before the episode")
	_tap(KEY_I)
	_choose("work.find.breakfast")
	_tap(KEY_ENTER)
	_check(menu.visible and menu._feedback.text.contains("Citrus") and store.history().is_empty(),
			"Directions from an empty backpack do not start a shift")
	await _shot("work-01-start")
	_tap(KEY_ESCAPE)
	var personal := Vector2(game.district.home.origin.x + 27, game.district.home.origin.z - 64)
	game.ui.minimap.set_waypoint(personal)
	if not await _take(Shifts.BREAKFAST, "work-02-breakfast"):
		return
	var first := store.shift_state().active as Dictionary
	_check(first.number == 1 and changes == 1 and store.balance() == 0, "Take juice without a charge")
	_tap(KEY_I)
	_choose("work.info")
	_tap(KEY_ENTER)
	_check(menu._subtitle.text.contains(_marker(Shifts.BREAKFAST).title), "Destination and distance in backpack")
	await _shot("work-03-route")
	_tap(KEY_ESCAPE)
	if not await _collect():
		return
	var destination := _marker(Shifts.BREAKFAST)
	_check(store.shift_state().active.step == 2 and changes == 2 and game.ui.minimap.navigation.waypoint == personal,
			"Save pickup and leave the manual pin intact")
	game.free()
	await process_frame
	if not _start(null):
		return
	commerce.work_changed.connect(func(): changes += 1)
	store = game.outing.store
	_check(_marker(Shifts.BREAKFAST) == destination and store.shift_state().active.step == 2,
			"Resume at the saved delivery address")
	if not await _finish(Shifts.BREAKFAST, "work-04-handover"):
		return
	_check(store.balance() == first.reward and store.history()[0].kind == "shift"
			and game.outing.state.stage == "offer" and changes == 3, "One first payment without a story action")
	if not await _take(Shifts.BREAKFAST):
		return
	var second := store.shift_state().active as Dictionary
	_check(second.number == 2 and second.stops[2] != first.stops[2] and second.stops[1] != first.stops[1],
			"Next order has a different pickup and recipient")
	_tap(KEY_I)
	_choose("work.cancel")
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and store.shift_state().active == second, "Confirm cancellation")
	_tap(KEY_ENTER)
	_check(store.shift_state().active.is_empty() and store.balance() == first.reward, "Cancellation pays nothing")
	# The actual first episode and the map keep their own state while a
	# reporter completes a separate order.
	game.return_home()
	for tick in 15:
		await physics_frame
	_tap(KEY_Q)
	var checkpoint := store.checkpoint()
	var nav := game.ui.minimap.navigation
	var objective := nav.objective
	game.ui.minimap.set_waypoint(personal)
	_check(not checkpoint.is_empty() and nav.mission, "Activate actual episode")
	if not await _take(Shifts.PRESS, "work-05-press"):
		return
	var report := store.shift_state().active as Dictionary
	if not await _shoot():
		return
	if not await _finish(Shifts.PRESS):
		return
	_check(store.balance() == first.reward + report.reward and store.shift_state().completed[Shifts.PRESS] == 1,
			"Separate reporter payment")
	_check(store.checkpoint() == checkpoint and nav.objective == objective and nav.waypoint == personal,
			"Retain active story step, story destination and personal pin")
	_tap(KEY_J)
	_check(game.outing.book._entries[0].text == "Свежий номер", "Name of paid assignment in journal")
	await _shot("work-08-receipt")
	_tap(KEY_J)


func _press_status(taking_photo: bool) -> void:
	var map := game.ui.minimap
	var nav := map.navigation
	var place := _marker(Shifts.PRESS)
	_check(place.get("viewfinder", false) == taking_photo and nav.on_shift and nav.shift == place.approach,
			"Only the assignment at the sign has a viewfinder")
	# Stay outside the arrival margin, inside the camera's nine-metre zone.
	nav.track(place.approach + Vector3.RIGHT * 6.0, "walk", false, 0.0)
	_check(nav.metres > 1.5 and map._show_status() == (nav.mission or not taking_photo),
			"Keep directions for a story or the return trip, hide them while framing the sign")
	map.track(game.player, game.ports, 0.0)


func _shoot() -> bool:
	_press_status(true)
	var mark := _marker(Shifts.PRESS)
	var at: Vector3 = mark.point
	var feet: Vector3 = mark.approach + Vector3.UP * .03
	# First point the camera too low, then put the whole sign inside the frame.
	game.player.spawn_at(feet, Vector3(at.x, feet.y + 1.65, at.z))
	for tick in 14:
		await physics_frame
	if not _check(game.interactions.current.get("kind") == "Фотозадание", "Find the special camera prompt"):
		return false
	_tap(KEY_E)
	_check(not menu.visible and _marker(Shifts.PRESS).point == at,
			"Aim matters, standing at the destination is insufficient")
	for tick in 6:
		await physics_frame
	var prompt := game.interactions.prompt
	var finder := game.ui._root.get_node_or_null("PressPhoto")
	_check(finder and finder.visible and not finder.advice().is_empty() and
			finder._note.text == finder.advice() and not prompt.reply.visible and not prompt.marker.visible,
			"Only live framing advice remains after missing the shot")
	var camera := game.player.camera
	var pitch := asin(camera.global_position.direction_to(at).y)
	camera.turn(Vector2(0, -pitch / camera.SENSITIVITY), false, true)
	for tick in 15:
		await physics_frame
	if not _check(finder and finder.visible and finder.advice().is_empty(),
			"All five sight lines reach the sign from the sidewalk"):
		return false
	_check(finder._note.text == "E   Снять вывеску" and not prompt.reply.visible and not prompt.marker.visible,
			"Correct aim immediately replaces the old advice with a single shutter shortcut")
	await _shot("work-06-photo")
	_tap(KEY_E)
	await physics_frame
	await _shot("work-07-ready")
	_press_status(false)
	return _check(not menu.visible and _marker(Shifts.PRESS).point != at, "Advance after the composed shot")


func _plan() -> void:
	var path := folder.path_join("slot-marea.json")
	var before := FileAccess.get_sha256(path)
	var plan := Session.Document.new()
	plan.new_starter()
	var snapshot := plan.objects.duplicate(true)
	if not _start(plan):
		return
	for mark in commerce.work_places():
		_check(mark.reward == 0, "No real payment in the rehearsal")
	if await _take(Shifts.BREAKFAST) and await _collect():
		await _finish(Shifts.BREAKFAST)
	if await _take(Shifts.PRESS) and await _shoot():
		await _finish(Shifts.PRESS)
	_check(not game.outing and before == FileAccess.get_sha256(path) and plan.objects == snapshot and not plan.dirty,
			"Rehearsal touches neither the city nor the campaign")
	game.free()
