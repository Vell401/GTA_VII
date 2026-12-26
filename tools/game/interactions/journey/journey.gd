extends SceneTree

## Input shared by the standalone outing and the editor round trip. Redirect
## each Session *before* start(), including ones constructed by ModeHost.
const Session := preload("res://scripts/game/session.gd")
const Menu := Session.Interactions.Menu
const Store := preload("res://scripts/game/campaign/store.gd")

var folder := "res://.godot/journey-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var game: Session
var menu: Menu:
	get: return game.interactions.menu
var checks := 0
var errors: Array[String] = []


func _isolate(node: Node) -> void:
	if node is Session:
		game = node
		game.campaign_directory = folder
		game.drive_prefs_path = ""
		game.wardrobe_path = folder.path_join("wardrobe.json")


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		if is_instance_valid(game) and is_instance_valid(game.player):
			message += " at %s" % game.player.global_position
		errors.append(message)
		push_error(message)
	return ok


func _finish(label: String, report := {}) -> void:
	if is_instance_valid(game):
		game.free()
	for file in ["slot-marea.json", "slot-marea.json.bak"]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(folder):
		DirAccess.remove_absolute(folder)
	await preload("res://tools/game/finish_audio.gd").drain(self)
	report.checks = checks
	report.errors = errors
	print(label, " ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	if pressed and code >= KEY_0 and code <= KEY_9:
		event.unicode = code
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _shop(model: String) -> Dictionary:
	var nearest := {}
	var distance := INF
	for row in game.interactions.targets("Магазин"):
		if row.model == model:
			var d := game.player.global_position.distance_squared_to(row.approach)
			if d < distance:
				nearest = row
				distance = d
	return nearest


func _open(target: Dictionary, hold := false) -> bool:
	# A passer-by can briefly cross the sight line. Wait for the advertised
	# target before a tap so we never trigger a different quick action.
	for tick in 150:
		if game.interactions.current.get("id") == target.id:
			break
		await physics_frame
	if not _check(game.interactions.current.get("id") == target.id,
			"Face %s, got %s" % [target.title, game.interactions.current.get("title", "no prompt")]):
		return false
	_key(KEY_E, true)
	if hold:
		await _ticks(25)
		_check(paused and menu.visible, "Hold E opens the picker before release at " + target.title)
	else:
		_check(not paused and not menu.visible, "Wait for E release at " + target.title)
	_key(KEY_E, false)
	if not _check(paused and menu.visible and menu._title.text == target.title, "Open " + target.title):
		return false
	if hold:
		_tap(KEY_LEFT)
		_check(menu._title.text != target.title, "Left arrow switches targets")
		_tap(KEY_RIGHT)
		_check(menu._title.text == target.title, "Right arrow returns to " + target.title)
	return true


func _has(id: String) -> bool:
	return menu._actions.any(func(row): return row.id == id)


func _select(id: String, enabled := true) -> bool:
	if not _check(paused and menu.visible and menu.page == Menu.Page.LIST and _has(id),
			"Find %s at %s" % [id, menu._title.text]):
		return false
	for i in menu._actions.size():
		if menu._actions[menu.cursor].id == id:
			return _check(menu.accept.disabled != enabled, "Expected %s enabled=%s" % [id, enabled])
		_tap(KEY_DOWN)
	return _check(false, "Cannot reach %s with arrow keys" % id)


func _review_transfer(id: String, dollars: int) -> bool:
	if not _select(id):
		return false
	_tap(KEY_ENTER)
	if not _check(menu.page == Menu.Page.AMOUNT and menu.amount.has_focus(), "Amount field for " + id):
		return false
	for digit in str(dollars):
		_tap(digit.unicode_at(0) as Key)
	await process_frame
	if not _check(menu.amount.text == str(dollars) and not menu.accept.disabled, "Type amount for " + id):
		return false
	_tap(KEY_ENTER)
	return _check(menu.page == Menu.Page.CONFIRM and menu._details.text.contains("%d $" % dollars),
			"Review %s for %d $" % [id, dollars])
