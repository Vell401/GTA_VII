extends Control

## One row per useful service, one key shared by mouse and keyboard.
## Browsing only previews an address. Enter or a deliberate click on the
## action button changes the personal pin, never a job or order.
signal preview(at: Vector3)
signal pin(at: Vector3, title: String)

const Places := preload("res://scripts/game/interactions/map/places.gd")
const Icons := preload("res://scripts/game/interactions/map/icons.gd")
const Navigation := preload("res://scripts/game/session/map_navigation.gd")
const S := preload("res://scripts/game/session/style.gd")
const WIDTH := 342
const TOP := 50
const STEP := 42
const DIM := Color("#b3c5c6")
const FIELD := Color("#1b272c")
const RULE := Color("#a3c2c32e")
const OFFSETS := [Vector2.ZERO, Vector2(0, -40), Vector2(40, 0), Vector2(-40, 0), Vector2(0, 40),
		Vector2(33, -33), Vector2(-33, -33), Vector2(33, 33), Vector2(-33, 33)]

var rows: Array[Places.Place] = []
var selected := 0
var _navigation: Navigation
var _hits: Dictionary[int, Vector2] = {}
var _hover := -1
var _button_hot := false
var _action := S.box(S.SUN, 4)
var _hover_action := S.box(S.PAPER, 4)
var _key := S.box(Color.TRANSPARENT, 3, Color("#19262a88"))


func _init() -> void:
	name = "Places"
	mouse_exited.connect(_leave)
	hide()
	set_process_input(false)


func close() -> void:
	hide()
	set_process_input(false)
	_navigation = null
	rows.clear()
	_hits.clear()
	_leave()


func open(session: Node, nav: Navigation, work: Array[Dictionary]) -> void:
	close()
	if not session or nav.in_port:
		return
	rows = Places.collect(session, nav.origin, work)
	if rows.is_empty():
		return
	_navigation = nav
	selected = 0
	if nav.manual().is_finite() and not nav.on_shift:
		for i in rows.size():
			if not nav.replaces_pin(rows[i].at):
				selected = i
				break
	show()
	set_process_input(true)
	queue_redraw()


func _select(index: int) -> void:
	selected = wrapi(index, 0, rows.size())
	preview.emit(rows[selected].at)
	queue_redraw()


func _accept() -> void:
	var place := rows[selected]
	if not place.active:
		pin.emit(place.at, place.title)
	preview.emit(place.at)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	match code:
		KEY_UP: _select(selected - 1)
		KEY_DOWN: _select(selected + 1)
		KEY_ENTER, KEY_KP_ENTER: _accept()
		_: return
	get_viewport().set_input_as_handled()


func _leave() -> void:
	_hover = -1
	_button_hot = false
	queue_redraw()


func _button() -> Rect2:
	return Rect2(105, size.y - 47, WIDTH - 120, 35)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var index := floori((event.position.y - TOP) / STEP)
	var row := index if index >= 0 and index < rows.size() else -1
	var hot := _button().has_point(event.position)
	if event is InputEventMouseMotion:
		if row != _hover or hot != _button_hot:
			_hover = row
			_button_hot = hot
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if hot or row >= 0 else CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _select(selected - 1)
			MOUSE_BUTTON_WHEEL_DOWN: _select(selected + 1)
			MOUSE_BUTTON_LEFT:
				if hot:
					_accept()
				elif row >= 0:
					_select(row)
			_: return
		accept_event()


func _draw() -> void:
	if rows.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), FIELD)
	draw_line(Vector2.ZERO, Vector2(0, size.y), RULE)
	var face := get_theme_font("display", "Pacific")
	draw_string(face, Vector2(17, 33), "Места", HORIZONTAL_ALIGNMENT_LEFT, -1, 29, S.PAPER)
	_right(30, "по прямой", 14, DIM)
	draw_line(Vector2(15, TOP - 1), Vector2(WIDTH - 15, TOP - 1), RULE)
	for i in rows.size():
		_row(i)
	_footer()


func _right(y: float, text: String, pixels: int, color: Color) -> void:
	draw_string(get_theme_default_font(), Vector2(0, y), text, HORIZONTAL_ALIGNMENT_RIGHT, WIDTH - 17, pixels, color)


func _row(i: int) -> void:
	var place := rows[i]
	var top := TOP + i * STEP
	var accent := Icons.tint(place.kind)
	var focus := selected == i
	if focus or _hover == i:
		draw_rect(Rect2(1, top, WIDTH - 1, STEP), Color(accent, .13 if focus else .06))
	if focus:
		draw_rect(Rect2(1, top, 3, STEP), accent)
	if i > 0 and rows[i - 1].reward >= 0 and place.reward < 0:
		draw_line(Vector2(15, top), Vector2(WIDTH - 15, top), RULE)
	Icons.draw(self, Vector2(29, top + 21), place.kind, focus)
	var font := get_theme_default_font()
	var main := accent if focus or place.active else S.PAPER
	draw_string(font, Vector2(54, top + 18), place.label, HORIZONTAL_ALIGNMENT_LEFT, 192, 16, main)
	draw_string(font, Vector2(54, top + 35), place.title, HORIZONTAL_ALIGNMENT_LEFT, 192, 14, DIM)
	var gap := place.distance
	var metres := "%d м" % roundi(gap) if gap < 999.5 else ("%.1f км" % (gap * .001)).replace(".", ",")
	_right(top + 18, metres, 15, S.PAPER)
	if place.reward >= 0:
		var reward := "+%d $" % place.reward if place.reward > 0 else "Репетиция"
		if place.tip > 0:
			reward = "%d $ + %d $" % [place.reward, place.tip]
		_right(top + 35, reward, 13, accent)
	elif absf(place.rise) > 2.5:
		_right(top + 35, "%s%d м" % ["↑ " if place.rise > 0 else "↓ ", roundi(absf(place.rise))], 13, accent)


func _footer() -> void:
	var font := get_theme_default_font()
	var place := rows[selected]
	var note: String
	if _navigation.mission:
		note = "Сейчас маршрут ведёт по делу"
	elif place.tip > 0:
		note = "Без сильных ударов · %d $ чаевых" % place.tip
	elif _navigation.on_shift:
		note = "Сейчас маршрут ведёт по заказу"
	elif place.reward >= 0:
		note = "Заказ можно взять на месте по E"
	elif _navigation.manual().is_finite() and not _navigation.replaces_pin(place.at):
		note = "Место отмечено на карте"
	elif place.kind == Places.Kind.SHOP:
		note = "По названию ищите в путеводителе"
	else:
		note = "Ближайшее место этой категории"
	draw_string(font, Vector2(17, size.y - 57), note, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 32, 14, DIM)
	var button := _button()
	draw_style_box(_hover_action if _button_hot else _action, button)
	var base := button.position + Vector2.DOWN * 23
	draw_string(font, Vector2(17, base.y), "↑ ↓  Выбор", HORIZONTAL_ALIGNMENT_LEFT, 84, 15, S.PAPER)
	draw_style_box(_key, Rect2(button.position + Vector2(9, 6), Vector2(48, 23)))
	draw_string(font, base + Vector2(9, -1), "Enter", HORIZONTAL_ALIGNMENT_CENTER, 48, 14, Icons.INK)
	var action := "Заменить метку" if _navigation.replaces_pin(place.at) else "Поставить метку"
	if place.active:
		action = "К заказу"
	elif _navigation.manual().is_finite() and not _navigation.replaces_pin(place.at):
		action = "К метке"
	draw_string(font, base + Vector2(61, 0), action, HORIZONTAL_ALIGNMENT_CENTER, button.size.x - 67, 16, Icons.INK)


func pick_marker(cursor: Vector2) -> bool:
	for index in _hits:
		if cursor.distance_squared_to(_hits[index]) <= 16.0 * 16.0:
			_select(index)
			return true
	return false


## Keep the actual entrance as the anchor. A short leader separates an
## ATM beside a pickup window from that window at neighbourhood scale.
func draw_markers(canvas: CanvasItem, transform_to_map: Transform2D, frame: Rect2,
		occupied: Array[Rect2], label: Callable) -> void:
	_hits.clear()
	var focus := Vector2.INF
	var shown := {}
	for step in rows.size():
		var i := selected if step == 0 else (step - 1 if step <= selected else step)
		var place := rows[i]
		if place.active or (_navigation.manual().is_finite() and not _navigation.replaces_pin(place.at)):
			continue
		if shown.has(place.at):
			continue
		if i != selected and place.kind > Places.Kind.BANK and transform_to_map.x.x < .55:
			continue
		var anchor := transform_to_map * Vector2(place.at.x, place.at.z)
		if not frame.has_point(anchor):
			continue
		var center := _position(anchor, frame, occupied, i == selected or place.kind <= Places.Kind.BANK)
		if not center.is_finite():
			continue
		_hits[i] = center
		shown[place.at] = true
		if center != anchor:
			canvas.draw_line(anchor, center, Icons.INK, 3.5, true)
			canvas.draw_line(anchor, center, Icons.tint(place.kind), 1.5, true)
			canvas.draw_circle(anchor, 2.5, Icons.tint(place.kind), true, -1, true)
		Icons.draw(canvas, center, place.kind, i == selected)
		if i == selected:
			focus = center
	if focus.is_finite():
		for offset: float in [-29, 29]:
			if label.call(occupied, focus + Vector2(0, offset), rows[selected].title, 15, S.PAPER):
				break


static func _position(at: Vector2, frame: Rect2, occupied: Array[Rect2], important: bool) -> Vector2:
	for offset: Vector2 in OFFSETS:
		if offset != Vector2.ZERO and not important:
			break
		var mark := Rect2(at + offset, Vector2.ZERO).grow(17)
		if not frame.encloses(mark):
			continue
		var blocked := false
		for other in occupied:
			if mark.intersects(other):
				blocked = true
				break
		if not blocked:
			occupied.append(mark)
			return at + offset
	return Vector2.INF
