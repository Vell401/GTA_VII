extends "res://tools/game/interactions/journey/journey.gd"

## Alternate the two Game commands in a single live editor. The first
## campaign visit leaves both a story step and a breakfast order in progress.
const Editor := preload("res://tools/city_editor/city_editor.gd")
const SCENE := preload("res://scenes/city_editor.tscn")
const PAPER := Vector3(166, 0, 37)
const EVENING := 20 * 60 + 17
const Sounds := preload("res://scripts/audio/sounds.gd")


class PauseProbe extends Node:
	var resumed := 0
	var cues: Array[AudioStream] = []

	func _notification(what: int) -> void:
		if what == NOTIFICATION_UNPAUSED:
			resumed += 1

	func heard(voice: Node) -> void:
		if voice is AudioStreamPlayer:
			cues.append(voice.stream)


var editor: Editor
var objects: Array[Dictionary]
var selection: Dictionary
var saved := {}
var hashes := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	root.child_entered_tree.connect(_isolate)
	editor = SCENE.instantiate()
	editor.remember_panels = false
	root.add_child(editor)
	await _settle()
	editor.command("new")
	editor.set_time_minutes(EVENING)
	await _settle()
	_check(await _round_trip(), "Complete both Game modes and return to the same editor")
	editor.free()
	await _finish("EDITOR_JOURNEY_CHECK")


func _round_trip() -> bool:
	var doc := editor.doc
	if not _check(doc.objects.is_empty() and not doc.dirty, "Start with a blank plan"):
		return false
	if not await _enter(true):
		return false
	_check(game.interactions.targets("Магазин").is_empty() and game.interactions.targets("Банкомат").is_empty(),
			"No phantom shops or terminals on a blank plan")
	_no_orders()
	_tap(KEY_K)
	await _settle()
	_tap(KEY_M)
	_tap(KEY_J)
	_tap(KEY_TAB)
	_check(paused and is_instance_valid(game._wardrobe) and not game.ui.minimap.expanded
			and not game.ui.transport_menu.visible, "Wardrobe keeps its own controls")
	_tap(KEY_ESCAPE)
	await _settle()
	_check(not paused and game.player.enabled, "Leave the wardrobe normally")
	if not await _return_to_editor():
		return false
	_check(not DirAccess.dir_exists_absolute(folder), "An empty plan creates no slot")
	if not await _enter(false) or not await _start_campaign():
		return false
	saved = _journal()
	if not await _return_to_editor():
		return false
	hashes = _fingerprints()
	_check(hashes.size() == 2, "Both campaign copies exist before the rehearsal")

	# The bakery alone does not provide a recipient. Add Paper Nautilus as
	# one unsaved edit, then prove Ctrl+Z and Ctrl+Y still target that edit.
	if not _check(doc.add_object("citrus_market", Vector3(111, 0, 37), 25) == 0
			and doc.add_object("redwood_corner", Vector3(138, 0, 37), 90) == 1, "Place two shops"):
		return false
	if not await _enter(true):
		return false
	_no_orders()
	if not await _visit(_shop("citrus_market")):
		return false
	_check(not _has("work.start"), "No breakfast order without a recipient")
	_tap(KEY_J)
	_tap(KEY_K)
	_check(menu.visible and paused and not is_instance_valid(game._wardrobe), "No journal or wardrobe over a shop")
	_handoff(KEY_TAB)
	if not await _return_to_editor():
		return false
	var partial := doc.objects.duplicate(true)
	if not _check(doc.add_object("paper_nautilus", PAPER, -35) == 2 and doc.select("object", 2),
			"Add the missing recipient and select it"):
		return false
	var selected := doc.node_for("object", 2)
	editor.command("move")
	editor.command("frame")
	await _settle()
	var camera := editor.camera.global_transform
	if not await _enter(true) or not await _rehearsal() or not await _return_to_editor():
		return false
	_check(doc.dirty and doc.file_path.is_empty() and doc.can_undo() and doc.node_for("object", 2) == selected
			and editor.placement.mode == "move" and editor.camera.global_transform.is_equal_approx(camera),
			"Restore the live selection, camera, tool and unsaved edit")
	_shortcut(KEY_Z)
	_check(doc.can_redo() and doc.objects == partial, "Undo just the Paper Nautilus edit")
	_shortcut(KEY_Y)
	_check(doc.objects == objects and doc.selection == selection and doc.dirty, "Redo and restore the selection")

	if not await _enter(false):
		return false
	_check(_journal() == saved and not game.outing.store.recovered, "Identical campaign journal after plan play")
	_tap(KEY_I)
	_check(menu.visible and _has("work.info") and not _has("guide") and menu._subtitle.text.contains("Manta"),
			"Resume at Manta Diner without the free guide")
	_tap(KEY_ESCAPE)
	return await _return_to_editor()


func _settle() -> void:
	await process_frame
	await process_frame


func _click(button: Control) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size / 2)
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)


func _shortcut(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.keycode = code
		key.ctrl_pressed = true
		key.pressed = pressed
		root.push_input(key, true)


func _enter(on_plan: bool) -> bool:
	objects = editor.doc.objects.duplicate(true)
	selection = editor.doc.selection.duplicate()
	editor.canvas.grab_focus()
	var popup: PopupMenu = editor.shell.menu.game
	_click(popup.get_parent())
	await process_frame
	var index := 1 if on_plan else 0
	if not _check(popup.visible and popup.get_item_metadata(index) == ("play_plan" if on_plan else "play"),
			"Open the Game popup"):
		return false
	popup.set_focused_item(index)
	_tap(KEY_ENTER)
	await _settle()
	if not _check(is_instance_valid(game) and game.interactions and game == editor.modes.current and game.campaign_directory == folder
			and not editor.visible and not editor.can_process(), "The editor hands its window to Game"):
		return false
	await _ticks(14)
	_check(game.time_minutes == EVENING and game.player.is_on_floor(), "Inherit editor time and reach the ground")
	_tap(KEY_V)
	if not on_plan:
		return _check(game.outing != null and game.outing.store.ready and game.district.find_car("mesa_suntrail"),
				"Ordinary Game opens Marea, regardless of the current plan")
	_check(game.district.plan != editor.doc and game.district.plan.objects == objects and not game.outing,
			"Play exactly the current plan in a private world")
	_tap(KEY_J)
	_tap(KEY_Q)
	_check(not paused and not game.outing and game.player.enabled, "No campaign book or story shortcut on a plan")
	_tap(KEY_I)
	_check(menu.visible and not _has("guide") and not _has("work.info"), "Begin with a clean rehearsal backpack")
	_tap(KEY_ESCAPE)
	return true


func _return_to_editor() -> bool:
	_tap(KEY_ESCAPE)
	await _settle()
	if not _check(paused and game.ui.return_button.is_visible_in_tree(), "Pause offers a return to the editor"):
		return false
	_click(game.ui.return_button)
	await _settle()
	if not _check(not editor.modes.current and not paused and editor.visible and editor.can_process(),
			"Return to the same editor window"):
		return false
	_check(editor.doc.objects == objects and editor.doc.selection == selection and editor.time_minutes == EVENING,
			"No edits, time change or lost selection")
	if not hashes.is_empty():
		_check(_fingerprints() == hashes, "Campaign and backup bytes are unchanged")
	return true


func _fingerprints() -> Dictionary:
	var result := {}
	for file in ["slot-marea.json", "slot-marea.json.bak"]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path):
			result[file] = [FileAccess.get_sha256(path), FileAccess.get_modified_time(path)]
	return result


func _visit(target: Dictionary) -> bool:
	if not _check(not target.is_empty(), "Resolve a live counter"):
		return false
	game.player.spawn_at(target.approach + Vector3.UP * .03, target.point)
	await _ticks(14)
	return await _open(target)


func _start_campaign() -> bool:
	_tap(KEY_I)
	_handoff(KEY_J)
	_tap(KEY_Q)
	if not await _visit(_shop("citrus_market")) or not _select("sample"):
		return false
	_tap(KEY_ENTER)
	if not await _open(_shop("citrus_market")) or not _select("work.start"):
		return false
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	var store := game.outing.store
	return _check(not paused and game.outing.state.stage == "task" and not store.checkpoint().is_empty()
			and store.shift_state().active.get("step") == 1 and store.bag().samples.has("citrus_market"),
			"Save a story step, a tasting and an unfinished delivery in ordinary Game")


func _journal() -> Dictionary:
	var store := game.outing.store
	_tap(KEY_J)
	var book := game.outing.book
	_check(paused and book.visible and game.outing.state.stage == "task", "Open the saved story in J")
	# Jobs validates the numeric step from JSON and converts it back to an
	# integer. Compare the restored step as well as both files on disk.
	var snapshot := {"checkpoint": game.outing.jobs.checkpoint(), "history": store.history(), "shifts": store.shift_state(),
			"bag": store.bag(), "title": book._title.text, "step": book._caption.text,
			"entries": book._entries.map(func(row): return row.text),
			"wallet": [book._balance.text, book._account.text, book._vault.text]}
	_tap(KEY_J)
	return snapshot


func _no_orders() -> void:
	_tap(KEY_I)
	_check(menu.visible and game.interactions.inventory_provider().work_places().is_empty()
			and not menu._actions.any(func(row): return row.id.begins_with("work.")),
			"No offers, directions or work markers without real destinations")
	_handoff(KEY_M)


func _handoff(key: Key) -> void:
	# A final paused state alone would miss a resume/pause pair in one event.
	var probe := PauseProbe.new()
	game.player.add_child(probe)
	game.ui.sounds.child_entered_tree.connect(probe.heard)
	_tap(key)
	var opened := false
	match key:
		KEY_M: opened = game.ui.minimap.expanded and game.ui.minimap.is_visible_in_tree()
		KEY_J: opened = game.outing.book.is_visible_in_tree()
		KEY_TAB: opened = game.ui.transport_menu.is_visible_in_tree()
	var name := OS.get_keycode_string(key)
	_check(opened and not menu.visible and paused and not game.player.enabled and probe.resumed == 0,
			"Switch to %s without waking the world" % name)
	_check(probe.cues == [Sounds.clip("ui_close"), Sounds.clip("ui_open")], "Preserve the two cues for " + name)
	_tap(KEY_ESCAPE)
	_check(not paused and game.player.enabled and probe.resumed == 1 and not game.ui.pause_menu.visible,
			"Esc resumes exactly once after " + name)
	probe.free()


func _rehearsal() -> bool:
	var places: Array = game.interactions.inventory_provider().work_places()
	if not _check(places.size() == 1 and places[0].work == "breakfast" and places[0].reward == 0,
			"Only breakfast is feasible and it pays no campaign money"):
		return false
	for stop in [["citrus_market", "work.start"], ["redwood_corner", "work.collect"], ["paper_nautilus", "work.finish"]]:
		var shop := _shop(stop[0])
		if not await _visit(shop):
			return false
		if stop[1] == "work.start" and not _select("sample"):
			return false # Rehearsal must not inherit the campaign tasting.
		if not _select(stop[1]):
			return false
		if stop[1] == "work.start":
			_tap(KEY_ENTER)
			_check(menu.page == Menu.Page.CONFIRM and menu._details.text.contains("без оплаты"),
					"Show rehearsal terms")
		_tap(KEY_ENTER)
		_check(not paused, "Finish " + stop[1])
	var bookshop := _shop("paper_nautilus")
	_check(bookshop.owner.global_position.is_equal_approx(PAPER), "Reach the unsaved shop placement")
	if not await _open(bookshop) or not _select("guide"):
		return false
	_tap(KEY_ENTER)
	_tap(KEY_I)
	if not _select("guide"):
		return false
	_tap(KEY_ENTER)
	_check(not _has("pin.side_b_records"), "No Marea-only addresses in the plan guide")
	if not _select("pin.citrus_market"):
		return false
	_tap(KEY_ENTER)
	var at: Vector3 = _shop("citrus_market").approach
	_check(game.ui.minimap.navigation.waypoint.is_equal_approx(Vector2(at.x, at.z)), "Pin the rotated plan entrance")
	var banks := game.interactions.targets("Банкомат")
	if not _check(banks.size() == 1, "ATM installed in the play copy") or not await _visit(banks.front()):
		return false
	if not await _review_transfer("bank_in", 17):
		return false
	_tap(KEY_ENTER)
	_check(menu._feedback.text.contains("Пример") and not game.outing, "Demonstrate a transfer without a wallet")
	_tap(KEY_ESCAPE)
	_tap(KEY_L)
	return _check(game.time_minutes != EVENING and editor.time_minutes == EVENING, "Independent game clock")
