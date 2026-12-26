extends SceneTree

## Exercise public input and the actual physics space of an isolated plan.
const Session := preload("res://scripts/game/session.gd")
const Menu := Session.Interactions.Menu
const FEET := Vector3(12, .02, 2)


class Counter extends RefCounted:
	var target := {"id": "test.counter", "title": "Касса", "kind": "Магазин", "hint": "Посмотреть",
			"quick": "paid", "point": Vector3(12, 1.5, 0), "front": Vector3.BACK}
	var choices: Array[Dictionary] = []
	var moving: Array[Dictionary] = []
	var opened_count := 0
	var closed_count := 0
	var receipt := 0
	var reading := false

	func setup(_session, hub) -> void:
		hub.add_target(self, target)
		var high := target.duplicate()
		high.id = "test.above"
		high.point += Vector3(0, 3.2, 1)
		hub.add_target(self, high)

	func nearby(_feet: Vector3) -> Array:
		return moving

	func opened(_target: Dictionary) -> void:
		opened_count += 1

	func closed(_target: Dictionary) -> void:
		closed_count += 1
		reading = false

	func back(_target: Dictionary) -> bool:
		var nested := reading
		reading = false
		return nested

	func actions(_target: Dictionary) -> Array:
		if reading:
			return [{"id": "size", "label": "Выбрать размер"}]
		receipt += 1
		return [{"id": "paid", "label": "Книга", "price": 12, "receipt": receipt},
				{"id": "amount", "label": "Внести на счёт", "amount": true, "confirm": "Внести эту сумму?"},
				{"id": "disabled", "label": "Закончились", "disabled": "Нет в наличии"},
				{"id": "item4", "label": "Вода"}, {"id": "item5", "label": "Чай"},
				{"id": "item6", "label": "Кофе"}, {"id": "item7", "label": "Эспрессо"}]

	func perform(_target: Dictionary, action: Dictionary, amount: int) -> Dictionary:
		choices.append({"id": action.id, "amount": amount, "receipt": action.get("receipt", 0)})
		if action.id == "item7":
			reading = true
		return {"stay": true, "message": "Готово"}


var game := Session.new()
var hub: Session.Interactions
var counter := Counter.new()
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _settle(count := 9) -> void:
	for i in count:
		await physics_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	if pressed and code >= KEY_0 and code <= KEY_9:
		event.unicode = code
	event.pressed = pressed
	root.push_input(event, true)


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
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


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	var plan := Session.Document.new()
	plan.add_object("aster_wayfinder", Vector3.ZERO)
	plan.add_object("ocean_bus_shelter", Vector3(-12, 0, 0))
	plan.add_object("juniper_stop_post", Vector3(-20, 0, 0))
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	if game.start(plan, false) != OK:
		push_error("Cannot build interaction test plan")
		quit(1)
		return
	hub = game.interactions
	hub.register(counter)
	_controls()
	await _replies()
	await _signs()
	await _visibility()
	await _choices()
	await _interruptions()
	_check(plan.objects.size() == 3 and not game.outing, "Play copy never starts a campaign")
	game.free()
	_check(not paused and not has_group(&"game_transport"), "Return to unpaused host")
	for i in 10:
		OS.delay_msec(12)
		await process_frame
	print("GAME_INTERACTIONS_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _controls() -> void:
	# Check the actual key labels in the HUD or in the pause settings.
	var walking := PackedStringArray()
	var bar := game.ui.get("_movement") as Control
	if bar:
		for label: Label in bar.find_children("*", "Label", true, false):
			walking.append(label.text)
	else:
		var guide := game.ui.get("_controls") as Label
		if guide:
			walking = guide.text.replace("·", " ").replace("\n", " ").split(" ", false)
	_check(walking.slice(0, 10) == PackedStringArray(["WASD", "шаг", "Shift", "бег", "Пробел", "прыжок",
			"C", "образ", "K", "гардероб"]), "Show each walking key with the corresponding action")
	var prompt := hub.prompt
	var cab := {"id": "test.cab", "title": "Sunline Taxi", "hint": "Посигналить", "screen_pin": true,
			"driving": true, "driver_help": "Удерживайте E · Меню Sunline"}
	prompt.track(game.player.camera, cab, 0, false, .016)
	_check(prompt._hint.text == "Посигналить" and prompt._more.visible and prompt._more.text == cab.driver_help,
			"One prompt explains the horn and held E even with optional hints off")
	cab.erase("driver_help")
	prompt.track(game.player.camera, cab, 0, false, .016)
	_check(prompt._more.text == "Удерживайте E для выбора", "Clear the taxi hint in an ordinary car")
	prompt.clear()


func _replies() -> void:
	const LONG := "Спасибо за букет! До книжной лавки идите вдоль витрин, а у сквера поверните направо. " + \
			"Под синим навесом будет вход. Если увидите остановку, вы уже прошли поворот."
	var prompt := hub.prompt
	for i in 4:
		var mark := counter.target if i % 2 == 0 else hub.targets("Указатель")[0]
		var at: Vector3 = mark.point
		game.player.spawn_at(Vector3(at.x, .02, at.z + 1.65), at)
		await _settle()
		var line := LONG if i % 2 == 0 else "Здравствуйте!"
		prompt.answer({"speaker": i != 2, "message": line}, mark)
		for view in 2:
			game.player.toggle_view()
			await _settle(5)
			var bounds := prompt.reply.get_global_rect()
			_check(prompt.reply.is_visible_in_tree() and prompt._message.text == line and
					prompt.reply.size.y < (188 if line == LONG else 85) and
					prompt.get_global_rect().encloses(bounds) and
					bounds.encloses(prompt._name.get_global_rect()) and
					bounds.encloses(prompt._message.get_global_rect()) and
					prompt._message.get_visible_line_count() == prompt._message.get_line_count(),
					"Keep the entire reply visible after changing targets and cameras")
		prompt.clear()
		_check(not prompt.reply.visible, "Hide the previous reply")
	var next := counter.target.duplicate()
	next.screen_pin = true
	prompt.answer({"message": LONG}, {"id": "old", "title": "Прохожий"})
	prompt.track(game.player.camera, next, 0, true, .016)
	_check(prompt.marker.visible and prompt.reply.visible and
			not prompt.marker.get_rect().intersects(prompt.reply.get_rect()),
			"Keep a lower prompt clear of a reply to the previous target")
	prompt.clear()


func _signs() -> void:
	var signs := hub.targets("Указатель")
	var stops := hub.targets("Остановка")
	_check(signs.size() == 1 and stops.size() == 2, "Survey real sign and stops")
	if signs.size() != 1 or stops.size() != 2:
		return
	for mark in signs + stops:
		var at: Vector3 = mark.point
		game.player.spawn_at(Vector3(at.x, .02, at.z - 1.55), at)
		await _settle()
		_check(hub.current.get("id") == mark.id and hub.prompt.marker.visible, "In-world prompt at " + mark.title)
		_tap(KEY_E)
		_check(hub.prompt.reply.visible and not paused, "Read " + mark.title + " without a menu")
	_tap(KEY_V)
	var destination: Vector3 = signs[0].point
	game.player.spawn_at(Vector3(0, .02, 2), destination)
	await _settle()
	_check(game.player.first_person and hub.current.get("id") == signs[0].id, "Target in first person")
	_key(KEY_E, true)
	await _settle(28)
	_key(KEY_E, false)
	_check(paused and hub.menu.visible and not game.player.enabled, "Hold for actions and release without choosing")
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	var approach: Vector3 = stops[0].approach
	_check(not paused and game.ui.minimap.navigation.waypoint.is_equal_approx(Vector2(approach.x, approach.z)),
			"Pin closest actual stop on the existing map")
	_key(KEY_E, true)
	await _settle(28)
	_key(KEY_E, false)
	_tap(KEY_UP)
	_tap(KEY_ENTER)
	_check(hub.menu.page == Menu.Page.CONFIRM and game.ui.minimap.navigation.waypoint.is_equal_approx(
			Vector2(approach.x, approach.z)), "Confirm before replacing the old map pin")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	_tap(KEY_V)


func _visibility() -> void:
	game.player.spawn_at(FEET, counter.target.point)
	await _settle()
	_check(hub.current.get("id") == counter.target.id and hub._near.size() == 1, "Exclude higher floor")
	game.player.spawn_at(FEET, FEET + Vector3.UP * 1.65 + Vector3.BACK)
	await _settle()
	_check(hub.current.is_empty(), "Chase camera cannot select a point behind the player")
	game.player.spawn_at(Vector3(12, .02, -2), counter.target.point)
	await _settle()
	_check(hub.current.is_empty(), "Respect outward normal of the frontage")
	game.player.spawn_at(FEET, counter.target.point)
	await _settle()
	_key(KEY_E, true)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(6, 4, .12)
	wall.add_child(shape)
	wall.position = Vector3(12, 2, 1)
	game.district.add_child(wall)
	await _settle()
	_key(KEY_E, false)
	_check(hub.current.is_empty() and not paused and not hub.prompt.marker.visible,
			"Cancel a held action when a wall blocks line of sight")
	wall.position.z = 3.0
	wall.force_update_transform()
	# Force a chase pose behind the blocker before the boom can retract.
	var camera := game.player.camera
	camera.look_at_from_position(Vector3(12, 1.65, 5), counter.target.point)
	_check(not hub.can_see(counter.target.point), "Eye alone cannot see through a chase-camera blocker")
	wall.free()
	await _settle()
	var other := counter.target.duplicate()
	other.id = "test.second"
	other.title = "Вторая касса"
	other.point += Vector3(.35, 0, .08)
	counter.moving.append(other)
	await _settle()
	_check(hub.current.get("id") == counter.target.id, "Keep selection over a small score change")
	_tap(KEY_E)
	_tap(KEY_RIGHT)
	_check(hub.menu.visible and hub.menu._title.text == other.title, "Switch close targets")
	_tap(KEY_ENTER)
	counter.moving.clear()
	await _settle(15)
	_check(not paused and counter.choices.is_empty() and not hub.menu.visible,
			"Removed target cannot leave an active confirmation")


func _choices() -> void:
	_tap(KEY_E)
	var menu := hub.menu
	_check(menu.visible and menu.page == Menu.Page.LIST and counter.choices.is_empty(),
			"Never quick-buy a priced action")
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and counter.choices.is_empty(), "Explicit price confirmation")
	_tap(KEY_ESCAPE)
	_check(menu.page == Menu.Page.LIST and paused and counter.choices.is_empty(), "Back leaves funds untouched")
	var receipt := counter.receipt
	_tap(KEY_ENTER)
	_tap(KEY_E)
	_check(counter.choices.is_empty(), "E cannot approve a payment")
	_tap(KEY_ENTER)
	_check(counter.choices.size() == 1 and counter.choices[0].receipt == receipt and menu.visible,
			"One commit receives the originally selected receipt")
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.AMOUNT and menu.amount.has_focus(), "Focused amount input")
	for invalid: String in ["", "-1", "0", "1.5", "1000000001", "6e2"]:
		menu.amount.text = invalid
		menu.amount.text_changed.emit(invalid)
		_tap(KEY_ENTER)
		_check(counter.choices.size() == 1 and menu.page == Menu.Page.AMOUNT, "Reject amount " + invalid)
	menu.amount.text_changed.emit("1000000000")
	_check(not menu.accept.disabled, "Allow the full supported balance")
	menu.amount.clear()
	for key: Key in [KEY_3, KEY_7, KEY_5, KEY_BACKSPACE]:
		_tap(key)
	_check(menu.amount.text == "37" and not menu.accept.disabled, "Type and edit the amount")
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and menu._details.text.contains("37 $"), "Confirm exact amount")
	_tap(KEY_ESCAPE)
	_check(menu.page == Menu.Page.AMOUNT and menu.amount.text == "37", "Keep amount for corrections")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_check(counter.choices.size() == 2 and counter.choices[1].amount == 37, "Submit amount once")
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	_check(counter.choices.size() == 2 and menu.accept.disabled, "Locked rows cannot be selected")
	for i in 4:
		_tap(KEY_DOWN)
	_check(menu.cursor == 6 and menu._first == 2, "Scroll through a longer product list")
	root.size = Vector2i(2560, 1440)
	await _settle()
	_check(menu.get_global_rect().encloses(menu._panel.get_global_rect()), "Card within 1440p canvas")
	var full_height := menu._panel.size.y
	_click(menu.rows[4])
	_check(counter.choices.size() == 3 and counter.choices[2].id == "item7", "Pick visible row with mouse")
	_check(counter.reading and menu.cursor == 0, "Start a nested list at its first row")
	await _settle()
	_check(menu._panel.size.y < full_height - 150, "Shorter lists shrink the card after reflow")
	_tap(KEY_ESCAPE)
	_check(paused and menu.visible and not counter.reading, "Escape steps out of the nested list")
	_tap(KEY_ESCAPE)
	_check(not paused and not hub.menu.visible and game.player.enabled, "Escape resumes game")


func _interruptions() -> void:
	_key(KEY_E, true)
	_tap(KEY_ESCAPE)
	_key(KEY_E, false)
	_check(paused and game.ui.pause_menu.visible and not hub.menu.visible, "Pause cancels the pending hold")
	_tap(KEY_ESCAPE)
	_tap(KEY_E)
	_tap(KEY_M)
	_check(game.ui.minimap.expanded and not hub.menu.visible, "Map replaces interaction menu")
	_tap(KEY_M)
	_tap(KEY_E)
	_tap(KEY_TAB)
	_check(game.ui.transport_menu.visible and not hub.menu.visible, "Garage replaces interaction menu")
	_tap(KEY_ESCAPE)
	_tap(KEY_E)
	root.focus_exited.emit()
	_check(paused and game.ui.pause_menu.visible and not hub.menu.visible, "Window focus loss always pauses")
	_tap(KEY_ESCAPE)
	_check(counter.closed_count >= counter.opened_count and not paused, "Every menu releases the provider")
