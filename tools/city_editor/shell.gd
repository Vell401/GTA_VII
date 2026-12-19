extends Control

const UI := preload("res://tools/city_editor/ui_style.gd")
const Glyph := preload("res://tools/city_editor/glyph.gd")
const FpsCounter := preload("res://scripts/game/fps_counter.gd")
const PANELS := {"catalog": "Каталог", "scene": "Сцена", "inspector": "Инспектор", "road": "Дороги",
		"paving": "Покрытия", "terrain": "Рельеф", "plantings": "Растительность", "routes": "Маршруты", "view": "Вид"}
const TOOLS := {"select": "Выбрать", "place": "Поставить", "move": "Переместить", "rotate": "Повернуть",
		"curve": "Кривая", "pave": "Уложить покрытие", "terrain": "Рельеф", "plantings": "Растительность", "routes": "Маршруты"}
const TIPS := {
	"terrain": "Поднять или сгладить землю, выровнять площадку, построить стену или откос",
	"plantings": "Высадить рощу кистью, провести аллею или убрать лишние растения",
	"routes": "Проложить путь для людей и транспорта или включить автодвижение",
}
const RIGHT_WIDTH := 258
const PREFS := "user://city_editor_panels.cfg"
signal command(id: String)
signal panel_changed(id: String, opened: bool)
signal focus_view_changed(on: bool)

var panes := {}
var opened := {}
var active := ["catalog", ""]
var docks := []
var strips := []
var containers := []
var tool_buttons := {}
var menu := {}
var mode_buttons := {}
var fps_counter: FpsCounter
var title: Label
var status: Label
var coords: Label
var header: PanelContainer
var footer: PanelContainer
var toolbox: PanelContainer
var restore_button: Button
var focus_view := false
var walking := false
var walk_tools := false
var persist := true


func setup(use_preferences := true) -> void:
	persist = use_preferences
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.editor_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for id: String in PANELS:
		opened[id] = id == "catalog"
	if persist:
		var config := ConfigFile.new()
		if config.load(PREFS) == OK:
			for key: String in opened:
				opened[key] = bool(config.get_value("panels", key, opened[key]))
			for i in 2:
				active[i] = str(config.get_value("dock", str(i), active[i]))
	fps_counter = FpsCounter.new(persist)
	_header()
	_dock(0)
	_dock(1)
	_toolbar()
	_footer()
	place_fps()
	restore_button = UI.button("Вернуть панели  ·  Tab", "Выйти из чистого вида")
	add_child(restore_button)
	restore_button.position = Vector2(12, 12)
	restore_button.add_theme_stylebox_override("normal", UI.box(UI.HEADER, 5, UI.LINE, 10, 5))
	restore_button.pressed.connect(func() -> void: set_focus_view(false))
	resized.connect(_arrange)
	_rebuild_docks()
	_arrange()
	set_tool("select")
	set_walking(false)


func _bar(parent: Control, background: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(background))
	parent.add_child(panel)
	return panel


func _header() -> void:
	header = _bar(self, UI.HEADER)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = 32
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	header.add_child(UI.margins(row, 10, 2))
	var brand := Glyph.new("brand", UI.ACCENT)
	brand.custom_minimum_size = Vector2(18,18)
	row.add_child(brand)
	row.add_child(UI.label("Luma Bay", 14))
	_divider(row)
	_menu(row, "Файл", "file", [["Новый план", "new"], ["Квартал Мареа", "starter"],
			["Улицы и каналы Northspan", "northspan_example"], [],
			["Открыть…", "open"], ["Сохранить", "save"], ["Сохранить как…", "save_as"],
			["Экспорт сцены .tscn…", "export"]])
	_menu(row, "Правка", "edit", [["Отменить     Ctrl+Z", "undo"], ["Повторить     Ctrl+Y", "redo"], [],
			["Дублировать     Ctrl+D", "duplicate"], ["Удалить     Delete", "delete"], ["К выделению     F", "frame"]])
	_menu(row, "Панели", "panels", [])
	var actions := []
	for id: String in TIPS:
		actions.append([_caption(id), id])
	actions.append_array([[], ["3D-каталог", "catalog_3d"], ["Дорожная мастерская", "workshop"], [],
			["Прогулка по выставочному кварталу", "district"], ["Вилла Каса-де-ла-Гарса", "villa"]])
	_menu(row, "Инструменты", "tools", actions)
	_menu(row, "Game", "game", [["Играть", "play"], ["Играть на плане", "play_plan"]])
	menu.game.set_item_tooltip(0, "Начать в квартале Мареа у автодома")
	menu.game.set_item_tooltip(1, "Проверить открытый план со всеми несохранёнными правками")
	_menu(row, "Настройки", "settings", [[FpsCounter.CAPTION, "show_fps"], ["Время суток", "time_of_day"]])
	menu.settings.set_item_as_checkable(0, true)
	menu.settings.set_item_checked(0, fps_counter.visible)
	fps_counter.toggled.connect(func(on: bool) -> void: menu.settings.set_item_checked(0, on))
	_divider(row)
	title = UI.label("Квартал Мареа", 12, UI.QUIET)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	for id: String in ["flight","walk"]:
		var b := _icon_button(id, "Полёт" if id == "flight" else "Пешком", true)
		b.pressed.connect(func() -> void: command.emit(id))
		mode_buttons[id] = b
		row.add_child(b)
	_divider(row)
	var sun := _icon_button("sun", "День / вечер     L", false)
	sun.pressed.connect(func() -> void: command.emit("evening"))
	mode_buttons.sun = sun
	row.add_child(sun)


func _divider(row: HBoxContainer) -> void:
	var s := VSeparator.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(s)


func _menu(row: HBoxContainer, text_: String, key: String, actions: Array) -> void:
	var b := MenuButton.new()
	b.text = text_
	b.focus_mode = Control.FOCUS_NONE
	row.add_child(b)
	var popup := b.get_popup()
	menu[key] = popup
	for option: Array in actions:
		if option.is_empty():
			popup.add_separator()
		else:
			popup.add_item(option[0])
			popup.set_item_metadata(popup.item_count - 1, option[1])
			if TIPS.has(option[1]):
				popup.set_item_tooltip(popup.item_count - 1, TIPS[option[1]])
	popup.index_pressed.connect(func(i: int) -> void: command.emit(popup.get_item_metadata(i)))


func _dock(side: int) -> void:
	var panel := PanelContainer.new()
	add_child(panel)
	docks.append(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	panel.add_child(stack)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 2)
	stack.add_child(UI.margins(strip, 6, 3))
	strips.append(strip)
	stack.add_child(UI.rule())
	var contents := VBoxContainer.new()
	contents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(contents)
	containers.append(contents)
	for id: String in PANELS:
		if _side(id) != side:
			continue
		var body := VBoxContainer.new()
		body.name = id.capitalize()
		body.add_theme_constant_override("separation", 8)
		var margin := UI.margins(body, 11, 10)
		margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(margin)
		panes[id] = body


static func _side(id: String) -> int:
	return 0 if id in ["catalog","scene"] else 1


func _icon_button(id: String, caption: String, with_text: bool) -> Button:
	var b := UI.button("", caption)
	b.toggle_mode = true
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var glyph := Glyph.new(id)
	glyph.custom_minimum_size = Vector2(16,16)
	row.add_child(glyph)
	if with_text:
		row.add_child(UI.label(caption, 12))
	b.custom_minimum_size = Vector2(65 if with_text else 27, 24)
	return b


static func _caption(id: String) -> String:
	return "%s   ·   %d" % [TOOLS[id], TOOLS.keys().find(id) + 1]


func _toolbar() -> void:
	toolbox = PanelContainer.new()
	add_child(toolbox)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	toolbox.add_child(UI.margins(row, 4, 3))
	for key: String in TOOLS:
		var b := _icon_button(key, _caption(key), false)
		if TIPS.has(key):
			b.tooltip_text += "\n" + TIPS[key]
		b.custom_minimum_size = Vector2(34,30)
		b.pressed.connect(func() -> void: command.emit(key))
		row.add_child(b)
		tool_buttons[key] = b
	_divider(row)
	for id: String in ["undo","redo"]:
		var b := _icon_button(id, "Отменить   ·   Ctrl+Z" if id == "undo" else "Повторить   ·   Ctrl+Y", false)
		b.toggle_mode = false
		b.pressed.connect(func() -> void: command.emit(id))
		row.add_child(b)
		tool_buttons[id] = b


func _footer() -> void:
	footer = _bar(self, UI.HEADER)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -23
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	footer.add_child(UI.margins(row, 14, 2))
	status = UI.label("", 11, UI.QUIET)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(status)
	coords = UI.label("", 11, UI.QUIET)
	row.add_child(coords)


func place_fps() -> void:
	fps_counter.attach(self)
	fps_counter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	fps_counter.offset_top = -54
	fps_counter.offset_bottom = -29


func _arrange() -> void:
	if docks.size() < 2:
		return
	var left_width := clampf(size.x * .16, 222, 254)
	if size.x < 850:
		left_width = clampf(size.x * .30, 190, 226)
	var w := toolbox.get_combined_minimum_size().x
	for i in 2:
		var width: float = left_width if i == 0 else RIGHT_WIDTH
		var p: PanelContainer = docks[i]
		p.anchor_top = 0
		p.anchor_bottom = 1
		p.anchor_left = i
		p.anchor_right = i
		p.offset_left = 10 if i == 0 else -width - 10
		p.offset_right = width + 10 if i == 0 else -10
		p.offset_top = 42
		p.offset_bottom = -82 if size.x < w + (width + 16) * 2 else -60
	toolbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toolbox.offset_left = -w * .5
	toolbox.offset_right = w * .5
	toolbox.offset_top = -72
	toolbox.offset_bottom = -34


func set_panel(id: String, on: bool, focus := true) -> void:
	if not PANELS.has(id):
		return
	opened[id] = on
	if on and focus:
		active[_side(id)] = id
		if focus_view:
			set_focus_view(false)
	_rebuild_docks()
	if persist:
		var config := ConfigFile.new()
		for key: String in opened:
			config.set_value("panels", key, opened[key])
		for i in 2:
			config.set_value("dock", str(i), active[i])
		config.save(PREFS)
	panel_changed.emit(id, on)


func _rebuild_docks() -> void:
	for side in 2:
		var strip: HBoxContainer = strips[side]
		for child in strip.get_children():
			strip.remove_child(child)
			child.queue_free()
		var keys: Array[String] = []
		for key: String in PANELS:
			if _side(key) == side and opened[key]:
				keys.append(key)
		if active[side] not in keys:
			active[side] = "" if keys.is_empty() else keys[0]
		for key: String in PANELS:
			if _side(key) == side:
				panes[key].get_parent().visible = key == active[side]
		# Keep the active tab readable even with all seven right-hand tabs open.
		var compact := keys.size() > 2
		strip.add_theme_constant_override("separation", 1 if compact else 2)
		for key in keys:
			var tip := _caption(key) if TIPS.has(key) else "Открыть вкладку «%s»" % PANELS[key]
			var b: Button
			if compact and key != active[side]:
				b = _icon_button(key, tip, false)
				b.custom_minimum_size.x = 19 if keys.size() == 7 else 24
				b.toggle_mode = false
			else:
				b = UI.button(PANELS[key], tip)
				if compact:
					b.clip_text = true
					b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				b.add_theme_stylebox_override("normal", UI.box(Color.TRANSPARENT, 3, Color.TRANSPARENT, 4, 4))
				b.add_theme_color_override("font_color", UI.ACCENT if key == active[side] else UI.QUIET)
			b.pressed.connect(set_panel.bind(key, true))
			strip.add_child(b)
		if not compact: strip.add_child(UI.spacer())
		var close := _icon_button("close", "Закрыть активную вкладку", false)
		close.custom_minimum_size = Vector2(24,25)
		close.toggle_mode = false
		close.pressed.connect(func() -> void: set_panel(active[side], false))
		strip.add_child(close)
	var popup: PopupMenu = menu.panels
	popup.clear()
	for id: String in PANELS:
		popup.add_check_item(_caption(id) if TIPS.has(id) else PANELS[id])
		if TIPS.has(id):
			popup.set_item_tooltip(popup.item_count - 1, TIPS[id])
		popup.set_item_checked(popup.item_count - 1, opened[id])
		popup.set_item_metadata(popup.item_count - 1, "toggle_" + id)
	popup.add_separator()
	popup.add_item("Чистый вид     Tab")
	popup.set_item_metadata(popup.item_count - 1, "focus_view")
	_visibility()


func set_tool(id: String) -> void:
	for key: String in TOOLS:
		(tool_buttons[key] as Button).set_pressed_no_signal(key == id)


func set_history(can_undo: bool, can_redo: bool) -> void:
	for key: String in ["undo","redo"]:
		var on := can_undo if key == "undo" else can_redo
		tool_buttons[key].disabled = not on
		tool_buttons[key].modulate.a = 1.0 if on else .4
	var p: PopupMenu = menu.edit
	p.set_item_disabled(0, not can_undo)
	p.set_item_disabled(1, not can_redo)


func set_focus_view(on: bool) -> void:
	focus_view = on
	_visibility()
	focus_view_changed.emit(on)


func set_walking(on: bool) -> void:
	walking = on
	walk_tools = false
	mode_buttons.walk.set_pressed_no_signal(on)
	mode_buttons.flight.set_pressed_no_signal(not on)
	_visibility()


func set_walk_tools(on: bool) -> void:
	walk_tools = walking and on
	_visibility()


func _visibility() -> void:
	var edit := not focus_view and (not walking or walk_tools)
	header.visible = edit
	footer.visible = not focus_view or walking
	toolbox.visible = edit
	restore_button.visible = focus_view and not walking
	for i in 2:
		docks[i].visible = edit and active[i] != ""
