extends Control

signal back
signal shift(direction: int)
signal choose(action: Dictionary, amount: int)
signal browse

const S := preload("res://scripts/game/session/style.gd")
const Store := preload("res://scripts/game/campaign/store.gd")
const WIDTH := 418
const ROWS := 5
const MUTED := Color("#cebcaa")
const ALERT := Color("#ffa388")
enum Page { LIST, AMOUNT, CONFIRM }

var page := Page.LIST
var cursor := 0
var rows: Array[Button] = []
var amount := LineEdit.new()
var accept: Button
var previous: Button
var following: Button
var _panel: PanelContainer
var _kind: Label
var _title: Label
var _subtitle: Label
var _selection: Label
var _actions: Array = []
var _first := 0
var _details: Label
var _feedback: Label
var _list: VBoxContainer
var _counter: Label
var _cancel: Button


func _init() -> void:
	name = "InteractionMenu"
	hide()
	var shade := ColorRect.new()
	shade.color = Color("#120b052f")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# A container follows the actual wrapped text height. A manually sized
	# panel can keep the height measured before the labels knew their width.
	var dock := CenterContainer.new()
	add_child(dock)
	dock.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	dock.offset_left = -WIDTH - 42
	dock.offset_right = -42
	_panel = S.panel(dock, Color("#18130ff7"), 18, 15, 7, Color("#ffe4bf61"))
	_panel.custom_minimum_size.x = WIDTH
	var stack := S.column(_panel, 9)
	var top := S.row(stack, 7)
	_kind = S.label(top, "", 13, S.SUN, true)
	_kind.size_flags_horizontal = SIZE_EXPAND_FILL
	_kind.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	previous = _button(top, "←", func(): shift.emit(-1))
	_selection = S.label(top, "", 14, S.SALT)
	_selection.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	following = _button(top, "→", func(): shift.emit(1))
	_title = S.label(stack, "", 30)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle = _wrap(stack, 16, S.SALT)
	_list = S.column(stack, 3)
	for slot in ROWS:
		var row := _button(_list, "", _click.bind(slot))
		row.custom_minimum_size.y = 56
		row.mouse_entered.connect(_hover.bind(slot))
		var across := S.row(row, 10)
		across.mouse_filter = MOUSE_FILTER_IGNORE
		across.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		across.offset_left = 11
		across.offset_right = -11
		var captions := S.column(across, 0)
		captions.size_flags_horizontal = SIZE_EXPAND_FILL
		captions.size_flags_vertical = SIZE_SHRINK_CENTER
		captions.mouse_filter = MOUSE_FILTER_IGNORE
		for font_size in [17, 14]:
			var text := S.label(captions, "", font_size, S.PAPER, font_size == 17)
			text.clip_text = true
			text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var price := S.label(across, "", 17, S.SUN, true)
		price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rows.append(row)
	_details = _wrap(stack, 17)
	amount.placeholder_text = "Сумма в долларах"
	amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	amount.context_menu_enabled = false
	amount.add_theme_font_size_override("font_size", 22)
	amount.add_theme_color_override("font_color", S.PAPER)
	amount.add_theme_color_override("font_placeholder_color", MUTED)
	amount.add_theme_color_override("caret_color", S.SUN)
	amount.add_theme_stylebox_override("normal", S.box(Color("#302820"), 4, S.LINE, 10, 8))
	amount.add_theme_stylebox_override("focus", S.box(Color.TRANSPARENT, 4, S.SUN))
	amount.text_changed.connect(_check_amount)
	stack.add_child(amount)
	_feedback = _wrap(stack, 16, S.SUN)
	var footer := S.row(stack, 8)
	_cancel = _button(footer, "Esc   Закрыть", go_back)
	_counter = S.label(footer, "", 13, S.SALT)
	_counter.size_flags_horizontal = SIZE_EXPAND_FILL
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	accept = _button(footer, "", _accept, true)


static func _wrap(parent: Control, font_size: int, color := S.PAPER) -> Label:
	var label := S.label(parent, "", font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func _button(parent: Control, title: String, callback: Callable, strong := false) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_stylebox_override("normal", S.box(S.SUN if strong else Color("#ffffff0e"), 4, S.CLEAR, 10, 6))
	button.add_theme_stylebox_override("hover", S.box(Color("#ffc774") if strong else Color("#ffffff28"), 4, S.CLEAR, 10, 6))
	button.add_theme_stylebox_override("pressed", S.box(Color("#eaa754") if strong else S.FIELD, 4, S.CLEAR, 10, 6))
	button.add_theme_stylebox_override("disabled", S.box(Color("#ffffff0b"), 4, S.CLEAR, 10, 6))
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(key, S.INK if strong else S.PAPER)
	parent.add_child(button)
	button.pressed.connect(callback)
	return button


func present(target: Dictionary, index: int, count: int, actions: Array, subtitle: String, reply := {}) -> void:
	var keep := ""
	if not reply.is_empty() and cursor < _actions.size():
		keep = _actions[cursor].id
	_actions = actions
	_title.text = target.title
	if has_theme_font("display", "Pacific"):
		_title.add_theme_font_override("font", get_theme_font("display", "Pacific"))
	_kind.text = str(target.kind).to_upper()
	_selection.text = "%d / %d" % [index + 1, count] if count > 1 else ""
	_subtitle.text = subtitle
	_subtitle.visible = not subtitle.is_empty()
	_first = 0
	cursor = 0
	for index_in_list in actions.size():
		if actions[index_in_list].id == keep:
			cursor = index_in_list
			break
	amount.clear()
	page = Page.LIST
	show()
	_refresh()
	_feedback.text = reply.get("message", "")
	_feedback.visible = not _feedback.text.is_empty()
	_feedback.add_theme_color_override("font_color", S.SUN if reply.get("ok", true) else ALERT)


func _refresh() -> void:
	_feedback.hide()
	_list.visible = page == Page.LIST
	_details.visible = not _list.visible
	amount.visible = page == Page.AMOUNT
	previous.visible = _list.visible and not _selection.text.is_empty()
	following.visible = previous.visible
	_selection.visible = previous.visible
	_cancel.text = "Esc   Назад"
	if _list.visible:
		_move(0)
	else:
		var action: Dictionary = _actions[cursor]
		_counter.text = ""
		_details.text = action.label
		if amount.visible:
			accept.text = "Enter   Далее"
			_check_amount(amount.text)
			amount.grab_focus()
			amount.caret_column = amount.text.length()
		else:
			var value := int(amount.text) if action.get("amount", false) else int(action.get("price", 0))
			if value > 0:
				_details.text += "    %d $" % value
			var prompt: String = action.get("confirm", "")
			if not prompt.is_empty():
				_details.text += "\n" + prompt
			accept.text = "Enter   Подтвердить"
			accept.disabled = false


func _check_amount(value: String) -> void:
	# A deferred text_changed from the LineEdit must not disable the next
	# product after the amount form has already closed.
	if page != Page.AMOUNT:
		return
	accept.disabled = value.is_empty() or value.length() > 10 or not value.is_valid_int() or \
			value.begins_with("+") or int(value) <= 0 or int(value) > Store.LIMIT
	_feedback.visible = accept.disabled and not value.is_empty()
	if _feedback.visible:
		_feedback.text = "Введите целое число от 1 до 1 000 000 000."
		_feedback.add_theme_color_override("font_color", ALERT)


func _move(step: int) -> void:
	var n := _actions.size()
	if step:
		browse.emit()
	cursor = wrapi(cursor + step, 0, n) if step and n else clampi(cursor, 0, maxi(0, n - 1))
	_first = clampi(_first, maxi(0, cursor + 1 - ROWS), mini(cursor, maxi(n - ROWS, 0)))
	_counter.text = "↑ ↓    %d / %d" % [cursor + 1, n] if n > 1 else ""
	accept.visible = n > 0
	accept.text = "Enter   Выбрать"
	accept.disabled = not n or not str(_actions[cursor].get("disabled", "")).is_empty()
	for slot in ROWS:
		var button := rows[slot]
		var i := _first + slot
		button.visible = i < n
		if not button.visible:
			continue
		var data: Dictionary = _actions[i]
		var disabled: String = data.get("disabled", "")
		var selected := cursor == i
		var across := button.get_child(0)
		var name_label := across.get_child(0).get_child(0) as Label
		var detail_label := across.get_child(0).get_child(1) as Label
		var price := across.get_child(1) as Label
		name_label.text = data.label
		name_label.add_theme_color_override("font_color", S.PAPER if disabled.is_empty() else MUTED)
		detail_label.text = data.get("detail", "") if disabled.is_empty() else disabled
		detail_label.visible = not detail_label.text.is_empty()
		detail_label.add_theme_color_override("font_color", MUTED if disabled.is_empty() else ALERT)
		price.text = "%d $" % data.price if data.get("price", 0) > 0 else ""
		price.visible = not price.text.is_empty()
		var background := S.box(Color("#ffb65326") if selected else Color("#ffffff0b"),
				4, S.SUN if selected else S.CLEAR)
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, background)


func _hover(slot: int) -> void:
	if page == Page.LIST and cursor != _first + slot:
		_move(_first + slot - cursor)


func _click(slot: int) -> void:
	_hover(slot)
	_accept()


static func needs_confirmation(action: Dictionary) -> bool:
	return action.get("price", 0) > 0 or action.get("amount", false) or not str(action.get("confirm", "")).is_empty()


func _accept() -> void:
	if accept.disabled or not visible:
		return
	var action: Dictionary = _actions[cursor]
	if page == Page.LIST and action.get("amount", false):
		amount.clear()
		page = Page.AMOUNT
	elif page != Page.CONFIRM and needs_confirmation(action):
		page = Page.CONFIRM
	else:
		choose.emit(action, int(amount.text) if action.get("amount", false) else 0)
		return
	browse.emit()
	_refresh()


func go_back() -> void:
	if page == Page.LIST:
		back.emit()
		return
	if page == Page.CONFIRM and _actions[cursor].get("amount", false):
		page = Page.AMOUNT
	else:
		page = Page.LIST
	browse.emit()
	_refresh()


func navigate(key: Key) -> bool:
	if key == KEY_ESCAPE:
		go_back()
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		_accept()
	elif page == Page.AMOUNT:
		return false # Let the focused LineEdit receive editing keys.
	elif page == Page.LIST:
		match key:
			KEY_UP, KEY_W: _move(-1)
			KEY_DOWN, KEY_S: _move(1)
			KEY_LEFT, KEY_A: shift.emit(-1)
			KEY_RIGHT, KEY_D: shift.emit(1)
			KEY_E: _accept()
	return true
