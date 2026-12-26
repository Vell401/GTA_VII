extends "res://tools/game/interactions/rides/check_rides.gd"

## Return to an unsaved editor plan from the passenger seat.
## -- --island additionally boards a live service in the full island.
const Editor := preload("res://tools/city_editor/city_editor.gd")


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	await _editor()
	if "--island" in OS.get_cmdline_user_args() and errors.is_empty():
		await _island()
	await _finish("BUS_PLAN_CHECK")


func _editor() -> void:
	var editor := (load("res://scenes/city_editor.tscn") as PackedScene).instantiate() as Editor
	editor.remember_panels = false
	root.add_child(editor)
	await process_frame
	await process_frame
	var draft := _custom()
	var plan := editor.doc
	plan.new_empty()
	for road in draft.layout.pieces:
		plan.add_road_pose(road.id, road.pose)
	for row in draft.objects:
		plan.add_object(row.id, row.pose.origin, rad_to_deg(row.pose.basis.get_euler().y))
	_check(plan.replace_layer("routes", draft.routes), "Add the moved route through the editor")
	plan.select("object", 0)
	await _ticks(10)
	var before := [plan.objects, plan.routes, plan.presentation, plan.selection].duplicate(true)
	root.child_entered_tree.connect(preload("res://tools/game/interactions/session_slot.gd").isolate, CONNECT_ONE_SHOT)
	editor.modes.open("play_plan")
	game = editor.modes.current as Session
	if not _check(game and not game.outing, "Play the unsaved route without a campaign"):
		editor.free()
		return
	var folder := game.campaign_directory
	if await _choose(game.interactions.targets("Остановка")[0]):
		for tick in 630:
			await physics_frame
			if game.player.vehicle:
				break
		_check(game.player.vehicle is Passenger, "Board a bus reusing a suspended editor itinerary")
		_tap(KEY_ESCAPE)
		_check(paused and game.ui.pause_menu.visible, "Pause while aboard")
		_check(not DirAccess.dir_exists_absolute(folder), "No slot written before leaving the seat")
	game.request_return()
	await _ticks(10)
	_check(not paused and editor.visible and not editor.modes.current and plan.dirty and plan.file_path.is_empty()
			and [plan.objects, plan.routes, plan.presentation, plan.selection] == before,
			"Restore the same editor draft and selection")
	_check(plan.can_undo() and plan.undo() and plan.routes.is_empty() and plan.redo() and plan.routes == draft.routes,
			"The last undo step still belongs to the edited bus line")
	editor.free()


func _walk(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = pressed
	Input.parse_input_event(key)


func _island() -> void:
	var plan := Session.Document.new()
	if not _check(plan.load_json("res://locations/luma_bay/island.json") == OK, "Load the full island") or not _start(plan):
		return
	var motion := game.district.motion
	if DisplayServer.get_name() == "headless":
		var clock := SignalClock.new()
		clock.motion = motion
		motion.set_physics_process(false)
		motion.add_child(clock)
	var hub := game.interactions
	var target := {}
	var nearest := INF
	for sign in hub.targets("Остановка"):
		for option: Dictionary in hub.rides.options(signs.stops.departures(sign)):
			if option.trip.gap < nearest and option.trip.gap > 20:
				nearest = option.trip.gap
				target = sign
	if not _check(not target.is_empty(), "An approaching island service") or not await _choose(target):
		return
	var trip := hub.rides.trip
	print("BUS_BOARD ", trip.leg.line," from=",target.title," to=",trip.leg.destination.title,
			" approach=", trip.gap, " walk=",game.player.global_position.distance_to(trip.boarding))
	await _ticks(4)
	_check(hub.rides._hud.waiting_at.is_finite() and hub.rides._hud._marker.visible,
			"Guide a passenger from a setback timetable to the actual kerb")
	_walk(true)
	for tick in 240:
		await physics_frame
		if game.player.global_position.distance_to(trip.boarding) < .68 or not hub.rides.waiting:
			break
	_walk(false)
	await _ticks(6)
	if not _check(hub.rides.waiting and game.player.global_position.distance_to(trip.boarding) < 1.0,
			"Walk to the doors with ordinary movement"):
		print("BUS_PLAYER ",game.player.global_position, " destination ", trip.boarding)
		return
	for tick in 5400:
		await physics_frame
		if not hub.rides.waiting:
			break
	if not _check(game.player.vehicle is Passenger and trip.bus.dwell > 0, "Take the actual island bus"):
		print("BUS_STALL ",trip.bus.at," gap=",trip.gap," player=",game.player.global_position)
		return
	_window()
	await _pause(KEY_M)
	await _arrive(trip)
	_check(not DirAccess.dir_exists_absolute(game.campaign_directory) and not game.outing,
			"An island ride never opens the campaign slot")
