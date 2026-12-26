extends "res://tools/game/interactions/commerce/play_case.gd"

## Playback with real input. Add -- --capture [--evening] for the map,
## route, order and unsaved editor plan at the current window resolution.
const Map := Session.Overlay.Minimap
const Places := Map.Directory.Places
const Kind := Places.Kind
const Editor := preload("res://tools/city_editor/city_editor.gd")


func _initialize() -> void:
	_run.call_deferred(_campaign, _plans, "MAP_PLACES_CHECK", "map")


## Renderers dress storefronts on the deferred queue after loading a
## district. Let that finish before a test swaps out the entire district.
func _settle() -> void:
	await process_frame
	await process_frame


func _button(at: Vector2, code := MOUSE_BUTTON_LEFT, pressed := true) -> void:
	var button := InputEventMouseButton.new()
	button.position = at
	button.global_position = at
	button.button_index = code
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and code == MOUSE_BUTTON_LEFT else 0
	button.pressed = pressed
	root.push_input(button, true)


func _click(control: Control, at: Vector2, code := MOUSE_BUTTON_LEFT) -> void:
	var point := control.get_global_transform_with_canvas() * at
	_button(point, code)
	_button(point, code, false)


func _row(panel: Map.Directory, kind: Kind) -> int:
	for i in panel.rows.size():
		if panel.rows[i].kind == kind:
			return i
	return -1


func _controls(map: Map) -> void:
	var panel := map._places
	var nav := map.navigation
	await _shot("00-start")
	_tap(KEY_M)
	await _settle()
	if not _check(map.expanded and panel.visible and paused and panel.rows.size() >= 6,
			"M shows a paused Marea with local actions"):
		return
	_check(panel.rows.size() <= Kind.size() and not panel.get_rect().intersects(map._clip.get_rect())
			and panel.TOP + panel.STEP * panel.rows.size() < panel._button().position.y,
			"The entire key fits beside the map and above its action")
	_check(panel.rows[0].kind == Kind.BREAKFAST and panel.rows[1].kind == Kind.PRESS
			and panel.rows[0].reward > 0 and panel.rows[1].reward > 0, "Both paid offers lead at zero cash")
	_check(panel.rows[2].kind == Kind.FLOWERS and panel.rows[2].reward >= 24 and panel.rows[2].tip == 5,
			"Delivery has its own symbol, base payment and optional gratuity")
	_check(_row(panel, Kind.SERVICE) >= 0 and _row(panel, Kind.SHOP) >= 0
			and _row(panel, Kind.WATER) >= 0 and _row(panel, Kind.BENCH) >= 0,
			"Useful local services have distinct rows")
	var home := game.district.find_car("mesa_suntrail")
	var door: Vector3 = home.to_global(home.access_points()[0])
	_check(_row(panel, Kind.HOME) >= 0 and panel.rows[_row(panel, Kind.HOME)].at == door,
			"The Suntrail row targets its outside step")
	var separated := panel._hits.has(0) and panel._hits.has(1)
	for i in panel._hits:
		for j in panel._hits:
			if i != j and panel._hits[i].distance_to(panel._hits[j]) < 32:
				separated = false
	_check(separated, "Separate nearby symbols, keeping both opportunities clickable")
	await _shot("01-marea")
	_tap(KEY_DOWN)
	_check(panel.selected == 1 and not nav.manual().is_finite(), "Arrow previews without creating a pin")
	_tap(KEY_ENTER)
	var report := panel.rows[1]
	_check(nav.goal == report.at and nav.waypoint_title == report.title and not nav.points.is_empty()
			and not nav.on_shift and game.outing.store.history().is_empty(), "Enter routes to the publisher without hiring")
	await _shot("02-route")
	var atm := _row(panel, Kind.BANK)
	if not _check(atm >= 0, "Bank row exists"):
		return
	var row_at := Vector2(70, panel.TOP + panel.STEP * atm + 10)
	_click(panel, row_at, MOUSE_BUTTON_RIGHT)
	_click(panel, row_at)
	_check(panel.selected == atm and nav.goal == report.at, "The side panel owns its clicks")
	_click(panel, panel._button().get_center())
	_check(nav.goal == _target("atm").approach, "Mouse action pins the floor at the terminal")
	_tap(KEY_DELETE)
	_check(not nav.manual().is_finite(), "Delete removes only the personal pin")
	_tap(KEY_SPACE)
	var center := map._clip.size * .5
	_check(map.project(map.location).is_equal_approx(center), "Space recentres inside the reduced chart area")
	var before := map._zoom
	_click(map._clip, center, MOUSE_BUTTON_WHEEL_UP)
	var pose := map._clip.get_global_transform_with_canvas()
	var press := pose * center
	_button(press)
	var drag := InputEventMouseMotion.new()
	drag.relative = pose.basis_xform(Vector2(24, -10))
	drag.position = press + drag.relative
	drag.global_position = drag.position
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)
	_button(drag.position, MOUSE_BUTTON_LEFT, false)
	_check(map._zoom > before and (pose * map.project(map.location)).distance_to(drag.position) < .1
			and panel.selected == atm, "Drag and wheel leave the list selection intact")
	var loose := center + Vector2(127, 43)
	_click(map._clip, loose, MOUSE_BUTTON_RIGHT)
	_check(map.project(nav.manual()).distance_to(loose) < .1, "Free pin follows the pointer after panning")
	_click(map._clip, loose, MOUSE_BUTTON_RIGHT)
	_check(not nav.manual().is_finite(), "Second right click removes that pin")
	await _settle()
	if _check(panel._hits.has(0), "Breakfast marker in the neighbourhood view"):
		_click(map._clip, panel._hits[0])
		_check(panel.selected == 0 and not nav.manual().is_finite(), "Pick a marker by its displayed symbol")
		_tap(KEY_ENTER)
		_check(nav.goal == panel.rows[0].at, "Select the exact Citrus entrance and not the displaced symbol")
	_tap(KEY_ESCAPE)
	_check(not paused and not map.expanded and not panel.visible and game.player.enabled, "Esc restores the HUD")
	await _shot("03-hud")
	_tap(KEY_I)
	_tap(KEY_M)
	_check(paused and not menu.visible and panel.visible, "Inventory to map releases the action menu")
	_tap(KEY_M)
	game.player.spawn_at(report.at, report.at + Vector3.FORWARD)
	_tap(KEY_M)
	_check(panel.rows[_row(panel, Kind.SHOP)].at == report.at,
			"Reopening in another block selects the nearest shop to the current player")
	_tap(KEY_ESCAPE)


func _order(action: String) -> bool:
	var site := commerce.work_places()[0]
	for shop in game.interactions.targets("Магазин"):
		if not shop.point.is_equal_approx(site.point):
			continue
		if not await _visit(shop.model, shop) or _choose(action).is_empty():
			return false
		_tap(KEY_ENTER)
		if menu.visible and menu.page == Menu.Page.CONFIRM:
			_tap(KEY_ENTER)
		return _check(not paused and not menu.visible, "Complete " + action)
	return _check(false, "Missing counter " + site.title)


func _campaign() -> void:
	for tick in 14:
		await physics_frame
	var map := game.ui.minimap
	var nav := map.navigation
	await _controls(map)
	if not errors.is_empty():
		return
	var bank: Vector3 = _target("atm").approach
	map.set_place(bank, "Luma Bank")
	if not await _order("work.start"):
		return
	var pickup := commerce.work_places()[0]
	_check(nav.on_shift and nav.goal == pickup.approach and nav.waypoint == Map.Data.xz(bank)
			and not nav.points.is_empty(), "Taking an order starts directions from the actual counter")
	_tap(KEY_M)
	_tap(KEY_ENTER)
	_check(map._places.rows[0].active and nav.waypoint == Map.Data.xz(bank),
			"Inspect the active order without replacing the private pin")
	await _shot("04-order")
	_tap(KEY_M)
	if not await _order("work.collect"):
		return
	var delivery := commerce.work_places()[0]
	_check(delivery.approach != pickup.approach and nav.goal == delivery.approach and not nav.points.is_empty(),
			"Collecting changes the route to the recipient")
	_check(game.select_vehicle("juniper") and nav.mode == "car" and nav.goal == delivery.approach,
			"Take the delivery into a real car")
	_check(game.select_vehicle("aster_sj90") and nav.in_port and not nav.on_shift and not nav.destination.is_finite(),
			"Transfer to the airfield without city guidance")
	await _settle()
	_tap(KEY_M)
	_check(not map._places.visible and map._clip.size.x == map.size.x, "No city services in the port")
	_click(map._clip, map._clip.size * .5 + Vector2(55, 33), MOUSE_BUTTON_RIGHT)
	_check(nav.manual().is_finite() and nav.manual() != nav.waypoint and nav.points.is_empty(), "Local flight bearing")
	_tap(KEY_TAB)
	_check(game.ui.transport_menu.visible and not map.expanded, "Map to garage via Tab")
	_tap(KEY_ESCAPE)
	game.return_home()
	for tick in 15:
		await physics_frame
	_check(nav.on_shift and nav.goal == delivery.approach and nav.waypoint == Map.Data.xz(bank),
			"Return to the delivery and original bank pin")
	_tap(KEY_Q)
	var story := nav.objective
	_check(nav.mission and nav.goal == story and nav.shift == delivery.approach,
			"The real first episode leads without erasing the order")
	_tap(KEY_J)
	var book := game.outing.book
	_click(book._primary, book._primary.size * .5)
	_check(map.expanded and map._places.visible and not book.visible, "The journal opens the same city map")
	await _shot("05-story")
	_tap(KEY_ESCAPE)
	_tap(KEY_J)
	_click(book._other, book._other.size * .5)
	_click(book._other, book._other.size * .5)
	_check(not nav.mission and nav.goal == delivery.approach, "Cancel only the story and resume delivery")
	game.free()
	await process_frame
	if not _start(null):
		return
	for tick in 14:
		await physics_frame
	map = game.ui.minimap
	nav = map.navigation
	_check(nav.goal == delivery.approach and nav.on_shift and not nav.manual().is_finite(),
			"A saved order is restored at startup without a stale personal pin")
	map.set_place(bank, "Luma Bank")
	_tap(KEY_I)
	_choose("work.cancel")
	_tap(KEY_ENTER)
	_check(nav.on_shift and menu.page == Menu.Page.CONFIRM, "Keep directions until cancellation is confirmed")
	_tap(KEY_ENTER)
	_check(not nav.on_shift and nav.goal == bank and game.outing.store.balance() == 0,
			"Cancelling an order restores the bank route without payment")


func _plans() -> void:
	var slot := folder.path_join("slot-marea.json")
	var before := FileAccess.get_sha256(slot)
	var plan := Session.Document.new()
	plan.add_road("avenue_straight_32", Vector3(412, 0, 85))
	if _start(plan, false):
		_tap(KEY_M)
		var map := game.ui.minimap
		_check(not map._places.visible and map._places.rows.is_empty() and not map.navigation.on_shift,
				"No fictional work or shops on an isolated road")
		_click(map._clip, map._clip.size * .5, MOUSE_BUTTON_RIGHT)
		_check(map.navigation.manual().is_finite(), "A sparse plan retains free navigation")
		game.free()
	await _editor()
	_check(before == FileAccess.get_sha256(slot), "Editor play and rehearsal leave the campaign unchanged")


func _editor() -> void:
	var editor := (load("res://scenes/city_editor.tscn") as PackedScene).instantiate() as Editor
	editor.remember_panels = false
	root.add_child(editor)
	await _settle()
	editor.set_time_minutes(Session.Clock.EVENING_MINUTES if evening else Session.Clock.DAY_MINUTES)
	var plan := editor.doc
	plan.new_empty()
	var frame := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(1180, 0, -862))
	for i in 3:
		plan.add_road("avenue_straight_32", frame * Vector3(32 * i, 0, 0), 90)
	plan.add_road("avenue_cross", frame * Vector3(-24, 0, 0), 90)
	plan.add_object("citrus_market", frame * Vector3(27, .14, -14.4), -90)
	plan.add_object("redwood_corner", frame * Vector3(52, .14, -14.3), -90)
	plan.add_object("side_b_records", frame * Vector3(77, .14, -15.9), -90)
	plan.add_object("paseo_refill", frame * Vector3(39, .14, -10.4), -90)
	for tick in 10:
		await process_frame
	var original := plan.objects.duplicate(true)
	var selected := plan.selection.duplicate()
	root.child_entered_tree.connect(preload("res://tools/game/interactions/session_slot.gd").isolate, CONNECT_ONE_SHOT)
	editor.modes.open("play_plan")
	game = editor.modes.current as Session
	if not _check(game and not game.outing, "Play an unsaved rotated plan from the live editor"):
		editor.free()
		return
	menu = game.interactions.menu
	commerce = game.interactions.inventory_provider()
	for tick in 14:
		await physics_frame
	_tap(KEY_M)
	var map := game.ui.minimap
	var panel := map._places
	_check(panel.visible and _row(panel, Kind.PRESS) < 0 and _row(panel, Kind.HOME) < 0,
			"No press offer or Suntrail without corresponding targets")
	if _check(_row(panel, Kind.BREAKFAST) == 0 and panel.rows[0].reward == 0,
			"The three placed counters support a rehearsal without payment"):
		_tap(KEY_ENTER)
		var start: Vector3 = _target("citrus_market").approach
		var nav := map.navigation
		_check(nav.goal == start and nav.goal.x > 1100 and not nav.points.is_empty(),
				"Route to the real rotated threshold in the new district")
		await _shot("06-plan")
		_tap(KEY_ESCAPE)
		for action in ["work.start", "work.collect", "work.finish"]:
			if not await _order(action):
				break
			_check(nav.on_shift == (action != "work.finish") and not nav.points.is_empty(),
					"Rehearsal follows each change of address")
		_check(nav.goal == start, "Complete the rehearsal and recover the original address")
	game.request_return()
	for tick in 8:
		await process_frame
	_check(not editor.modes.current and editor.visible and plan.dirty and plan.file_path.is_empty()
			and plan.objects == original and plan.selection == selected and plan.can_undo(),
			"The editor retains the unsaved plan, selection and history")
	editor.free()
