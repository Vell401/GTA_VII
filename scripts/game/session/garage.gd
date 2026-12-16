extends CenterContainer

signal back
signal browsed
signal chosen(id: String)

const Fleet := preload("res://scripts/game/session/fleet.gd")
const Showroom := preload("res://scripts/game/session/showroom.gd")
const S := preload("res://scripts/game/session/style.gd")
const DESTINATIONS := {"vessel": "Причал Джунипер", "aircraft": "Аэродром Джунипер", "rail": "Линия Ocean Line"}
const ACTIONS := {"vehicle": "За руль", "vessel": "На борт", "aircraft": "За штурвал", "rail": "В кабину"}

var selection := ""
var _opening := false
var _fleet: Fleet
var _city := ""
var _group := ""
var _tabs: Dictionary[String, Button] = {}
var _items: Array[String] = []
var _search := LineEdit.new()
var _list := ItemList.new()
var _viewer := Showroom.new()
var _title: Label
var _kind: Label
var _dimensions: Label
var _destination: Label
var _choose: Button


func configure(fleet: Fleet) -> void:
	_fleet = fleet
	var frame := S.panel(self, Color("#0b222dfc"), 28, 22, 16)
	frame.custom_minimum_size = Vector2(984, 568)
	var content := S.column(frame, 16)
	var header := S.row(content)
	header.add_child(S.Mark.new())
	S.label(header, "Транспорт", 31, S.PAPER, true)
	S.space(header)
	var close := S.button(header, "Назад    Esc", back.emit)
	close.custom_minimum_size.y = 34
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.add_theme_font_size_override("font_size", 15)
	var tabs := S.row(content, 8)
	for group: String in Fleet.GROUPS:
		var count := 0
		for model: Dictionary in fleet.entries.values():
			if model.group == group:
				count += 1
		var text := "%s    %d" % [Fleet.GROUPS[group], count]
		var tab := S.button(tabs, text, _select_group.bind(group))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 40
		_tabs[group] = tab
	var body := S.row(content, 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_list(S.column(body, 8))
	var details := S.column(body, 8)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kind = S.label(details, "", 14, S.SUN, true)
	_kind.uppercase = true
	_title = S.label(details, "", 28, S.PAPER, true)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var stage := S.panel(details, Color("#223f4b"), 5, 5)
	stage.custom_minimum_size.y = 234
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(_viewer)
	_viewer.tooltip_text = "Удерживайте левую кнопку мыши, чтобы повернуть модель"
	_dimensions = S.label(details, "", 14, S.SALT)
	_dimensions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var footer := S.row(details, 14)
	var destination := S.column(footer, 1)
	destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	S.label(destination, "МЕСТО СТАРТА", 12, S.SALT, true)
	_destination = S.label(destination, "", 17, S.PAPER, true)
	_destination.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_choose = S.button(footer, "", _accept, true)
	_choose.custom_minimum_size.x = 204


func _build_list(left: VBoxContainer) -> void:
	left.custom_minimum_size.x = 356
	_search.placeholder_text = "Найти модель"
	_search.clear_button_enabled = true
	_search.add_theme_stylebox_override("normal", S.box(Color("#112d39"), 6, S.LINE, 14, 8))
	_search.add_theme_stylebox_override("focus", S.box(S.CLEAR, 6, S.TEAL))
	_search.add_theme_color_override("font_color", S.PAPER)
	_search.add_theme_color_override("font_placeholder_color", S.SALT)
	left.add_child(_search)
	_search.text_changed.connect(func(_value: String) -> void: _filter())
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.auto_height = false
	_list.allow_reselect = true
	_list.add_theme_stylebox_override("panel", S.box(S.CLEAR, 0, S.CLEAR, 3, 5))
	_list.add_theme_stylebox_override("focus", S.box(S.CLEAR))
	_list.add_theme_stylebox_override("hovered", S.box(S.FIELD, 6))
	var selected := S.box(Color("#285963"), 6)
	selected.border_color = S.TEAL
	selected.border_width_left = 3
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		_list.add_theme_stylebox_override(state, selected)
	_list.add_theme_color_override("font_color", S.SALT)
	_list.add_theme_color_override("font_selected_color", S.PAPER)
	_list.add_theme_color_override("font_hovered_color", S.PAPER)
	_list.add_theme_font_size_override("font_size", 17)
	_list.add_theme_constant_override("v_separation", 13)
	_list.add_theme_constant_override("line_separation", 3)
	left.add_child(_list)
	_list.item_selected.connect(_preview)
	_list.item_activated.connect(func(_index: int) -> void: _accept())


func open(id: String, city: String) -> void:
	show()
	_city = city
	if not id.is_empty():
		selection = id
	elif selection.is_empty():
		selection = "juniper"
	_opening = true
	_select_group(_fleet.entries[selection].group)
	_opening = false
	_list.grab_focus()


func close() -> void:
	hide()
	_viewer.clear()


func _select_group(group: String) -> void:
	_group = group
	for name_: String in _tabs:
		var tab := _tabs[name_]
		var active := group == name_
		var background := S.box(S.TEAL if active else S.FIELD, 7, S.CLEAR, 12, 6)
		tab.add_theme_stylebox_override("normal", background)
		tab.add_theme_stylebox_override("hover", background if active else S.box(Color("#315766"), 7))
		tab.add_theme_color_override("font_color", S.INK if active else S.PAPER)
		tab.add_theme_color_override("font_hover_color", S.INK if active else S.PAPER)
		tab.add_theme_color_override("font_focus_color", S.INK if active else S.PAPER)
	_search.text = ""
	_filter()


func _filter() -> void:
	_list.clear()
	_items.clear()
	var query := _search.text.strip_edges().to_lower()
	for id: String in _fleet.entries:
		var model := _fleet.entries[id]
		if model.group != _group:
			continue
		if not query.is_empty() and not query in ("%s %s %s" % [id, model.title, model.kind]).to_lower():
			continue
		_items.append(id)
		var row := _list.add_item("   " + model.title)
		_list.set_item_tooltip(row, model.kind)
	_choose.disabled = _items.is_empty()
	if _items.is_empty():
		_viewer.clear()
		_title.text = "Моделей не найдено"
		_kind.text = ""
		_dimensions.text = "Попробуйте другое название"
		_destination.text = "—"
		return
	_select(maxi(0, _items.find(selection)))


func _select(index: int) -> void:
	_list.select(index)
	_list.ensure_current_is_visible()
	_preview(index)


func _preview(index: int) -> void:
	if not _opening and selection != _items[index]:
		browsed.emit()
	selection = _items[index]
	var model := _fleet.entries[selection]
	_title.text = model.title
	_kind.text = model.kind
	var size: Vector3 = model.bounds.size
	_dimensions.text = ("Длина %.1f м      Ширина %.1f м      Высота %.1f м" % [size.z, size.x, size.y]).replace(".", ",")
	_destination.text = DESTINATIONS.get(model.group, _city)
	_choose.text = ACTIONS[model.group] + "    Enter"
	_viewer.preview(model)


func navigate(key: Key) -> bool:
	match key:
		KEY_ENTER, KEY_KP_ENTER:
			_accept()
		KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN:
			if not _items.is_empty():
				var step := 8 if key in [KEY_PAGEUP, KEY_PAGEDOWN] else 1
				var direction := -1 if key in [KEY_UP, KEY_PAGEUP] else 1
				_select(clampi(_items.find(selection) + step * direction, 0, _items.size() - 1))
		KEY_LEFT, KEY_RIGHT:
			if _search.has_focus():
				return false
			var groups := Fleet.GROUPS.keys()
			var offset := 1 if key == KEY_RIGHT else -1
			_select_group(groups[posmod(groups.find(_group) + offset, groups.size())])
		_:
			return false
	return true


func _accept() -> void:
	if not _items.is_empty():
		chosen.emit(selection)
