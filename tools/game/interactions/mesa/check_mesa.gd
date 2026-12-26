extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Mesa := preload("res://scripts/game/interactions/mesa/provider.gd")
const Store := preload("res://scripts/game/campaign/store.gd")
const VIEWS := {
	"vault": [Vector3(.48, .74, -1.24), Vector3(-.4, .91, -1.59)],
	"light": [Vector3(0, .74, -1.79), Vector3(0, 2.64, -.99)],
	"kettle": [Vector3(0, .74, .96), Vector3(.82, 1.87, .96)],
	"closet": [Vector3(0, .74, 1.38), Vector3(-.51, 1.61, 2.03)],
	"bed": [Vector3(0, .74, 1.63), Vector3(0, 1.37, 2.72)],
}

var game: Session
var car: Mesa.Car
var mesa: Mesa
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures.append(what)
		push_error(what)
	return ok


func _run() -> void:
	var doc := Session.Document.new()
	doc.add_object("mesa_suntrail", Vector3(6, 0, -12), 31.)
	if _start(doc):
		await _plan()
		game.free()
	if _start(null):
		await _campaign()
		var folder := game.campaign_directory
		game.free()
		_check(not DirAccess.dir_exists_absolute(folder), "Remove the isolated family slot")
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("MESA_INTERACTIONS_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _start(doc: Session.Document) -> bool:
	game = Session.new()
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	if not _check(game.start(doc, true) == OK, "Start a playable district"):
		game.free()
		return false
	car = game.district.find_car("mesa_suntrail")
	mesa = null
	for provider in game.interactions._providers:
		if provider is Mesa:
			mesa = provider
	if not _check(mesa != null and car != null, "Register the provider and instantiate Mesa"):
		game.free()
		return false
	return true


func _tick(count := 10) -> void:
	for i in count:
		await physics_frame


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _visit(feature: String, first := true) -> bool:
	var view: Array = VIEWS[feature]
	if first != game.player.first_person:
		game.player.toggle_view()
	game.player.spawn_at(car.to_global(view[0]), car.to_global(view[1]))
	await _tick()
	_check(Mesa.inside(game.player, car), "The parked floor supports the player at " + feature)
	return _check(game.interactions.current.get("feature") == feature, "Focus the real " + feature)


func _select(id: String) -> Dictionary:
	var menu := game.interactions.menu
	var index := menu._actions.find_custom(func(a): return a.id == id)
	if not _check(menu.visible and index >= 0, "Select " + id):
		return {}
	var action: Dictionary = menu._actions[index]
	for i in posmod(index - menu.cursor, menu._actions.size()):
		_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	return action


func _amount(id: String, value: int) -> Dictionary:
	var menu := game.interactions.menu
	var action := _select(id)
	if not _check(menu.amount.visible, "Ask for an amount"):
		return {}
	menu.amount.text = str(value)
	menu.amount.text_changed.emit(menu.amount.text)
	_tap(KEY_ENTER)
	_check(menu.visible and menu.page == menu.Page.CONFIRM, "Show confirmation before transfer")
	return action


func _plan() -> void:
	var player := game.player
	var menu := game.interactions.menu
	for outside: Vector3 in [Vector3(2.9, .02, -1.24), Vector3(0, 3.17, 0)]:
		player.spawn_at(car.to_global(outside), car.to_global(VIEWS.vault[1]))
		await _tick()
		_check(not Mesa.inside(player, car) and mesa.nearby(player.global_position).is_empty(),
				"No cabin actions from the pavement or roof")
	if await _visit("vault", false):
		var lid := car.find_child("CashBoxLid", true, false) as Node3D
		_tap(KEY_E)
		await _tick(24)
		_check(paused and menu.visible and lid.rotation_degrees.z > 80., "The real lid pivots independently of the door")
		_amount("deposit", 17)
		_tap(KEY_ENTER)
		_check(menu._feedback.text.contains("Пример") and not game.outing, "Label the simulated transfer")
		_tap(KEY_ESCAPE)
		await _tick(24)
		_check(not paused and absf(lid.rotation.z) < .02, "Close the lid and return movement")
	if await _visit("light"):
		var lamp := car.find_child("CabinLight0", true, false)
		var second := car.find_child("CabinLight1", true, false)
		var entrance := car.find_child("CabinLight2", true, false)
		_tap(KEY_E)
		_check(not lamp.visible and second.visible and entrance.visible, "Switch only the selected ceiling fixture")
		_key(KEY_E, true)
		await _tick(25)
		_key(KEY_E, false)
		_select("porch")
		_check(not entrance.visible and second.visible, "Control the porch independently")
	if await _visit("kettle"):
		_tap(KEY_E)
		await _tick(5)
		_check(car.has_node("KettleSteam") and player.sprint_bonus_left > 19., "Tea steams inside the coach")
		player.sprint_bonus_left = 45.
		_tap(KEY_E)
		_check(player.sprint_bonus_left == 45., "A longer bonus is preserved")
	if await _visit("closet"):
		var before := player.get_outfit()
		_check(mesa.actions(game.interactions.current).all(func(item): return item.id == "outfit"),
				"Free-play closet offers changes without editing the saved profile")
		_tap(KEY_E)
		_check(player.get_outfit() != before, "Change clothes by the wardrobe")
	if await _visit("bed"):
		var then := game.time_minutes
		_tap(KEY_E)
		_select("hours")
		_check(menu.visible and menu._actions.size() >= 23, "Choose an arbitrary hour")
		_tap(KEY_ESCAPE)
		_check(menu.visible and game.time_minutes == then, "Back cancels the time choice")
		_select("hours")
		_select("wake.3")
		_check(not paused and game.time_minutes == 180 and Mesa.inside(player, car), "Rest in place to the selected hour")
		await _tick(180)
		_check(not car.has_node("KettleSteam"), "The steam dissipates")
	_check(not FileAccess.file_exists(game.campaign_directory.path_join("slot-marea.json")),
			"Free-play cabin actions never write a campaign")


func _campaign() -> void:
	var store := game.outing.store
	_check(store.complete_job("mesa_test", 90) == OK and store.bank_transfer("atm_test", 15, true) == OK,
			"Fund the isolated test campaign")
	if not await _visit("vault"):
		return
	var target := game.interactions.current
	# A wall in the cabin blocks even an already selected action.
	var wall := StaticBody3D.new()
	var panel := CollisionShape3D.new()
	panel.shape = BoxShape3D.new()
	panel.shape.size = Vector3(.04, 1.65, 1.05)
	wall.add_child(panel)
	wall.transform = car.transform.translated_local(Vector3(.04, 1.66, -1.42))
	game.district.add_child(wall)
	await _tick()
	_check(game.interactions.current.get("feature") != "vault" and
			not mesa.perform(target, mesa.actions(target)[0], 10).ok and store.balance() == 75,
			"Cannot transfer through an obstruction")
	wall.free()
	await _tick()
	_tap(KEY_E)
	var receipt := _amount("deposit", 24)
	_check(store.vault() == 0 and store.balance() == 75, "Confirmation has no side effects")
	_tap(KEY_ENTER)
	_check(store.vault() == 24 and store.balance() == 51 and store.bank_balance() == 15,
			"Deposit uses cash, not the personal account")
	mesa.perform(target, receipt, 24)
	_check(store.vault() == 24 and store.balance() == 51, "A repeated receipt cannot double charge")
	_tap(KEY_J)
	var book := game.outing.book
	if not _check(book.visible and book._vault.text == "24 $" and book._balance.text == "51 $",
			"The J journal sees the deposit immediately"):
		return
	book._direction(false)
	book._amount.text = "7"
	book._amount.text_changed.emit("7")
	book._send.pressed.emit()
	_tap(KEY_J)
	_tap(KEY_E)
	_check(game.interactions.menu._subtitle.text.contains("17 $") and store.balance() == 58,
			"The lid sees a journal withdrawal immediately")
	_amount("withdraw", 50)
	_tap(KEY_ENTER)
	_check(store.balance() == 58 and store.vault() == 17, "Reject overdrafts")
	_amount("withdraw", 4)
	var old := car.global_position
	car.reset_at(car.global_transform.translated(Vector3.LEFT * 7.5))
	car.force_update_transform()
	await _tick(16)
	_check(not paused and not game.interactions.menu.visible and store.vault() == 17,
			"Moving the home cancels a stale confirmation")
	_check(not Mesa.inside(game.player, car) and not mesa.perform(target, receipt, 24).ok,
			"The old parking bay cannot reach a moved safe")
	if not await _visit("vault"):
		return
	_check(car.global_position.distance_to(old) > 7 and game.outing._near_base(), "Journal follows the moved coach")
	_tap(KEY_E)
	_amount("withdraw", 10)
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	var saved := Store.new()
	_check(saved.open("marea", "solo", game.campaign_directory) == OK and saved.vault() == 7 and
			saved.balance() == 68 and saved.bank_balance() == 15, "Persist the correct balances at the new stop")
	var other := game.fleet.create("mesa_suntrail", car.global_transform.translated(Vector3.LEFT * 10.))
	game.district.add_child(other)
	game.player.spawn_at(other.to_global(VIEWS.vault[0]), other.to_global(VIEWS.vault[1]))
	await _tick()
	_check(Mesa.inside(game.player, other) and mesa.nearby(game.player.global_position).all(
			func(t): return t.feature != "vault"), "A second coach has no access to the family account")
	other.free()
	if not await _visit("vault"):
		return
	_check(game.player.board(car), "Use the driver seat after a transaction")
	await _tick()
	_check(not Mesa.inside(game.player, car) and mesa.nearby(game.player.global_position).is_empty(),
			"No furniture actions while driving")
