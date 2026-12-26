extends Control

## Lives in Overlay's logical 1280 × 720 canvas. Only the session changes
## pause, switches to the map, or advances a job.
signal command(id: String)

const Store := preload("res://scripts/game/campaign/store.gd")
const S := preload("res://scripts/game/session/style.gd")
const DIVIDER := Color("#a293784f")
const MUTED := Color("#c7b9a5")
const RED := Color("#ffad8b")
const BOARD := Vector2(1104, 576)
const TITLES := {"side_b": "Сторона Б", "encore": "На бис"}


## A record sleeve for the first job, a strip of film for the cinema.
class Print extends Control:
	var film := false

	func _draw() -> void:
		var paper := Color("#ffe4ac")
		var pivot := Vector2(98, 54)
		draw_circle(pivot, 52, Color("#0c0b09"), true, -1, true)
		for r in range(23, 53, 4):
			draw_arc(pivot, r, 0, TAU, 96, Color("#635543"), .65, true)
		draw_circle(pivot, 19, Color("#da8b47"), true, -1, true)
		draw_circle(pivot, 4, Color("#201913"), true, -1, true)
		draw_set_transform(Vector2(50, 54), -.09)
		draw_rect(Rect2(-52, -52, 104, 104), Color("#457577") if film else Color("#ab4e30"))
		draw_circle(Vector2(4, -10), 30, paper, true, -1, true)
		for i in range(6):
			var y := (i * 5) - 6.0
			draw_polyline(PackedVector2Array([Vector2(-52, y), Vector2(-30, y), Vector2(-5, y + 13),
					Vector2(31, y - 10), Vector2(52, y - 10)]), Color("#2d2925"), 3, true)
		if film:
			for x in range(-48, 48, 10):
				for y in [-47, 42]:
					draw_rect(Rect2(x, y, 5, 5), paper)
		else:
			draw_line(Vector2(-40, 41), Vector2(-12, 41), paper, 2, true)


var _store: Store
var _state: Dictionary
var _near := false
var _can_take := false
var _confirm := false
var _to_vault := true
var _primary_id := ""
var _other_id := ""

var _page := Control.new()
var _art := Print.new()
var _status: Label
var _title: Label
var _caption: Label
var _text: Label
var _reward: Label
var _contact: Label
var _note: Label
var _primary: Button
var _other: Button
var _close: Button

var _balance: Label
var _vault: Label
var _account: Label
var _deposit: Button
var _withdraw: Button
var _amount := LineEdit.new()
var _max: Button
var _send: Button
var _feedback: Label
var _entries: Array[Label] = []
var _changes: Array[Label] = []


func _init() -> void:
	name = "JobBook"
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	S.rule(self, 0, 0, 0, 0, Color("#08060470")).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	_page.set_anchors_preset(Control.PRESET_CENTER)
	_page.size = BOARD
	_page.position = (size - BOARD) * .5
	var paper := Panel.new()
	var bg := S.box(Color("#1b1612f9"), 9, DIVIDER)
	bg.shadow_color = Color("#07050496")
	bg.shadow_size = 24
	paper.add_theme_stylebox_override("panel", bg)
	S.place(_page, paper, 0, 0, BOARD.x, BOARD.y)
	S.rule(_page, 40, 112, 1024, 1, DIVIDER)
	S.rule(_page, 608, 144, 1, 392, DIVIDER)
	_display("LUMA BAY", 42, 19, 300, 17, 6)
	_display("Журнал дел", 40, 40, 590, 44)
	_close = _button("Закрыть", func(): command.emit("close"), 919, 38, 111)
	S.shortcut(_page, "J", 1030, 47, 32)
	_status = _line("", 42, 144, 358, 15, S.SUN)
	_title = _display("", 39, 170, 390, 46)
	_caption = _line("", 42, 265, 530, 22)
	_text = _line("", 42, 302, 526, 18, S.SALT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.max_lines_visible = 3
	_text.size.y = 82
	_reward = _line("", 42, 394, 525, 18, S.SUN)
	_contact = _line("", 42, 425, 525, 16, MUTED)
	_note = _line("", 42, 452, 525, 16, MUTED)
	_primary = _button("", _activate, 42, 492, 250, true)
	_other = _button("", _alternate, 307, 492, 188)
	S.place(_page, _art, 416, 140, 150, 110)
	_art.mouse_filter = MOUSE_FILTER_IGNORE
	_build_wallet()


func _line(text: String, x: int, y: int, w: int, font_size: int, tint := S.PAPER) -> Label:
	var label := S.label(_page, text, font_size, tint)
	label.position = Vector2(x, y)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size = Vector2(w, 0)
	return label


func _display(text: String, x: int, y: int, w: int, font_size: int, spacing := 0) -> Label:
	var result := _line(text, x, y, w, font_size)
	var face := FontVariation.new()
	face.base_font = get_theme_font("display", "Pacific")
	face.spacing_glyph = spacing
	result.add_theme_font_override("font", face)
	return result


func _button(text: String, action: Callable, x: int, y: int, w: int, primary := false) -> Button:
	var btn := S.button(_page, text, action, 17)
	btn.position = Vector2(x, y)
	btn.size = Vector2(w, 44)
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_stylebox_override("focus", S.box(Color.TRANSPARENT, 4, S.PAPER))
	if primary:
		btn.add_theme_stylebox_override("normal", S.box(S.SUN, 4))
		btn.add_theme_stylebox_override("hover", S.box(Color("#ffcd84"), 4))
		btn.add_theme_stylebox_override("pressed", S.box(Color("#e49b3f"), 4))
		btn.add_theme_stylebox_override("disabled", S.box(Color("#483c31"), 4))
		for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			btn.add_theme_color_override(key, S.INK)
	return btn


func _build_wallet() -> void:
	_line("ПРИ СЕБЕ", 650, 144, 196, 15, MUTED)
	_line("СЕМЕЙНЫЙ СЕЙФ", 866, 144, 198, 15, MUTED)
	_balance = _line("", 647, 167, 201, 30)
	_vault = _line("", 863, 167, 201, 30)
	_deposit = _button("В сейф", _direction.bind(true), 650, 223, 202)
	_withdraw = _button("Из сейфа", _direction.bind(false), 862, 223, 202)
	for btn: Button in [_deposit, _withdraw]:
		btn.toggle_mode = true
		btn.size.y = 35
		btn.add_theme_stylebox_override("normal", S.box(Color.TRANSPARENT, 4, DIVIDER))
		for key in ["pressed", "hover_pressed"]:
			btn.add_theme_stylebox_override(key, S.box(Color("#4b3824"), 4, S.SUN))
	S.place(_page, _amount, 650, 270, 162, 44)
	_amount.max_length = 10
	_amount.placeholder_text = "Сумма, $"
	_amount.add_theme_font_size_override("font_size", 17)
	_amount.add_theme_stylebox_override("normal", S.box(Color("#120f0d"), 4, DIVIDER, 10, 4))
	_amount.add_theme_stylebox_override("focus", S.box(Color.TRANSPARENT, 4, S.SUN))
	_amount.text_changed.connect(_typed)
	_amount.text_submitted.connect(func(_value: String): _transfer())
	_max = _button("Всё", _all, 815, 270, 62)
	_send = _button("Внести", _transfer, 885, 270, 179, true)
	_feedback = _line("", 650, 324, 414, 15, MUTED)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.max_lines_visible = 2
	_feedback.size.y = 44
	_line("ПОСЛЕДНИЕ ОПЕРАЦИИ", 650, 375, 210, 15, MUTED)
	_account = _line("", 860, 375, 204, 15, MUTED)
	_account.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	S.rule(_page, 650, 405, 414, 1, DIVIDER)
	for i in 4:
		_entries.append(_line("", 650, 416 + 31 * i, 283, 16, S.SALT))
		var delta := _line("", 939, 416 + 31 * i, 125, 16)
		delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_changes.append(delta)


func present(state: Dictionary, store: Store, near_base: bool, can_interact: bool) -> void:
	_state = state
	_store = store
	_near = near_base and store.ready
	_can_take = can_interact
	_confirm = false
	_story()
	_direction(store.balance() > 0 or store.vault() == 0)
	_wallet()
	if not store.last_error.is_empty():
		_message(store.last_error, RED)
	elif store.recovered:
		_message("Открыта резервная копия кампании.", S.SUN)
	show()
	_primary.grab_focus()


func _story() -> void:
	var stage: String = _state.stage
	var paid: bool = _state.get("replay", false) or _store.completed(_state.id)
	var progress := "ЭТАП   %d  /  %d" % [_state.step, _state.steps]
	_status.text = {"offer": "ПОВТОР" if paid else "НОВОЕ ДЕЛО", "task": progress,
			"pursuit": "РОЗЫСК    ·    " + progress, "done": "МАРЕА"}.get(stage, "")
	_status.add_theme_color_override("font_color", RED if stage == "pursuit" else S.SUN)
	_title.text = _state.title
	_art.film = _state.id != "side_b"
	_art.queue_redraw()
	_caption.text = _state.caption
	_text.text = _state.text
	_reward.text = "Награда уже получена" if paid else "Награда     %d $" % _state.reward
	_contact.text = "Лея   ·   Side B Records"
	if _store.has_contact("niko"):
		_contact.text = "Лея познакомила тебя с Нико, организатором кинопоказов."
	_note.text = ""
	_note.add_theme_color_override("font_color", MUTED)
	_primary_id = "map"
	_primary.position.x = 42
	_primary.text = "Показать на карте"
	_other_id = "cancel"
	_other.position.x = 307
	_other.text = "Отказаться"
	_other.visible = stage in ["task", "pursuit"]
	if stage == "done":
		_caption.text = "Знакомство с Нико"
		_text.text = "Запись вернулась в Side B. Нико получил афиши для вечернего показа."
		_reward.text = "За повторный выезд награда не начисляется."
		_contact.text = ""
		_primary_id = "replay"
		_primary.text = "Повторить эпизод"
	elif stage == "pursuit":
		_primary_id = "close"
		_primary.text = "Продолжить"
	elif stage == "offer" and _can_take:
		_primary_id = "interact"
		_primary.text = _state.action
		_other_id = "map"
		_other.text = "На карте"
		_other.show()
	elif stage == "offer":
		_note.text = "Начало у автодома." if _state.id == "side_b" else "Начало у входа в Side B Records."
	_primary.disabled = not _store.ready and _primary_id == "interact"


func _activate() -> void:
	if _confirm:
		_confirm = false
		_story()
	else:
		command.emit(_primary_id)


func _alternate() -> void:
	if _confirm or _other_id != "cancel":
		command.emit(_other_id)
		return
	_confirm = true
	_note.text = "Отказаться от дела? При следующем выезде начнёшь заново."
	_note.add_theme_color_override("font_color", RED)
	# Keep the old pointer position over the safe option. A double click
	# on the original cancel button must not discard progress.
	_primary.position.x = 255
	_primary.text = "Продолжить дело"
	_other.position.x = 42
	_other.text = "Да, отказаться"
	_primary.grab_focus()


func _wallet() -> void:
	_balance.text = "%d $" % _store.balance()
	_vault.text = "%d $" % _store.vault()
	_account.text = "Личный счёт   %d $" % _store.bank_balance()
	var recent := _store.history(true)
	for i in _entries.size():
		var label := _entries[i]
		var delta := _changes[i]
		if i >= recent.size():
			label.text = "Здесь появятся выплаты за дела." if i == 0 else ""
			delta.text = ""
			continue
		var row: Dictionary = recent[i]
		match row.kind:
			"reward": label.text = "Дело «%s»" % TITLES.get(row.id, row.id)
			"shift": label.text = Store.Shifts.TITLES.get(row.work, "Подработка")
			Store.Shifts.OPEN: label.text = "Принят заказ"
			Store.Shifts.VISIT: label.text = "Заказ готов к сдаче"
			Store.Shifts.CANCEL: label.text = "Отмена заказа"
			Store.Shifts.BOARD: label.text = "Пассажир в такси"
			Store.Shifts.LOAD: label.text = "Коробка в машине"
			Store.Shifts.IMPACT: label.text = "Сильный удар по кузову"
			Store.Shifts.RETURN: label.text = "Повторная выдача цветов"
			Store.Shifts.UNLOAD: label.text = "Коробка выгружена"
			"deposit": label.text = "В семейный сейф"
			"withdraw": label.text = "Из семейного сейфа"
			"bank_in": label.text = "На личный счёт"
			"bank_out": label.text = "С личного счёта"
			"purchase": label.text = Store.Goods.PRODUCTS[row.product].title
			"gift": label.text = "Подарен букет"
			"outfit": label.text = "Сохранён комплект"
		var debit: bool = row.kind in ["deposit", "bank_in", "purchase"]
		if row.amount == 0:
			delta.text = "Бесплатно" if row.kind == "purchase" else "—"
		else:
			delta.text = ("−" if debit else "+") + "%d $" % row.amount
		delta.add_theme_color_override("font_color", S.SALT if debit else S.SUN)
	_deposit.disabled = not _near or _store.balance() == 0
	_withdraw.disabled = not _near or _store.vault() == 0
	_amount.editable = _near and _available() > 0
	_max.disabled = not _amount.editable


func _direction(to_vault: bool) -> void:
	_to_vault = to_vault
	_deposit.set_pressed_no_signal(to_vault)
	_withdraw.set_pressed_no_signal(not to_vault)
	_send.text = "Внести" if to_vault else "Забрать"
	_amount.clear()
	_typed("")


func _available() -> int:
	return _store.balance() if _to_vault else _store.vault()


func _message(text: String, color := MUTED) -> void:
	_feedback.text = text
	_feedback.add_theme_color_override("font_color", color)


func _typed(value: String) -> void:
	_send.disabled = true
	if not _near:
		_message("Для переводов подойди к автодому.")
	elif _available() == 0:
		_message("Переводы станут доступны после первой выплаты.")
	elif value.is_empty():
		_message("Доступно для перевода    %d $" % _available())
	elif not value.is_valid_int() or value.to_int() < 1:
		_message("Введи целую сумму больше нуля.", RED)
	elif value.to_int() > _available():
		_message("Недостаточно денег. Доступно %d $." % _available(), RED)
	else:
		_send.disabled = false
		var line := "При себе останется %d $." if _to_vault else "В сейфе останется %d $."
		_message(line % (_available() - value.to_int()))


func _all() -> void:
	if _near and _available() > 0:
		_amount.text = str(_available())
		_typed(_amount.text)


func _transfer() -> void:
	if _send.disabled or not _near:
		return
	var amount := _amount.text.to_int()
	if _store.transfer(_store.next_transaction_id(), amount, _to_vault) != OK:
		_message(_store.last_error, RED)
		return
	var receipt := ("Внесено в сейф" if _to_vault else "Получено из сейфа") + "    %d $" % amount
	_direction(_to_vault if _available() > 0 else not _to_vault)
	_wallet()
	_message(_store.last_error if not _store.last_error.is_empty() else receipt, S.SUN)
