extends VBoxContainer

## Plan bookmarks are camera poses. Browsing them never edits a placement,
## changes the clock or restarts services in the live preview.
const UI := preload("res://tools/city_editor/ui_style.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")

signal requested(eye: Vector3, focus: Vector3, title: String)

var choices := OptionButton.new()
var _items: Array = []
var _counter := UI.label("", 12, UI.QUIET)


func _init() -> void:
	hide()
	var bar := HBoxContainer.new()
	bar.add_child(UI.label("Места на карте", 13))
	bar.add_child(UI.spacer())
	bar.add_child(_counter)
	add_child(bar)
	choices.fit_to_longest_item = false
	choices.clip_text = true
	choices.focus_mode = Control.FOCUS_NONE
	choices.allow_reselect = true
	choices.item_selected.connect(visit)
	add_child(choices)
	var buttons := HBoxContainer.new()
	add_child(buttons)
	for direction in [-1, 1]:
		var tip := "Предыдущий вид" if direction < 0 else "Следующий вид"
		var button := UI.button("←  PgUp" if direction < 0 else "PgDn  →", tip)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(step.bind(direction))
		buttons.add_child(button)
	add_child(UI.rule())


func configure(view: Dictionary) -> void:
	var items: Array = view.get("views", [])
	if is_same(items, _items) or items.is_empty() and _items.is_empty():
		return
	_items = items
	choices.clear()
	visible = not items.is_empty()
	if not visible:
		return
	var camera: Dictionary = view.get("camera", {})
	var initial := -1
	for i in items.size():
		var item: Dictionary = items[i]
		choices.add_item(item.name)
		if camera.get("eye") == item.eye and camera.get("focus") == item.focus:
			initial = i
	choices.select(initial)
	if initial < 0:
		choices.text = "Выбрать место"
	_label(initial)


func _label(index: int) -> void:
	_counter.text = "%d / %d" % [index + 1, _items.size()] if index >= 0 else str(_items.size())
	choices.tooltip_text = choices.get_item_text(index) if index >= 0 else "Перейти к выбранному виду"


func visit(index: int) -> void:
	if index < 0 or index >= _items.size():
		return
	choices.select(index)
	_label(index)
	var item: Dictionary = _items[index]
	requested.emit(Layout.point(item.eye), Layout.point(item.focus), item.name)


func step(direction: int) -> void:
	if _items.is_empty():
		return
	var first := 0 if direction > 0 else _items.size() - 1
	visit(first if choices.selected < 0 else posmod(choices.selected + direction, _items.size()))
