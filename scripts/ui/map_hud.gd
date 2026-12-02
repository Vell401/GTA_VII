extends CanvasLayer

signal district_selected(index: int)
signal station_selected(index: int)
signal place_selected(index: int)
signal overview_closed

const Layout := preload("res://scripts/world/city_layout.gd")
const MapCanvas := preload("res://scripts/ui/map_canvas.gd")
const OceanLine := preload("res://scripts/transit/ocean_line.gd")
const INK := Color("#172e35")
const PAPER := Color("#f6ecd9")
const SAND := Color("#e8bf90")
const MIST := Color("#aeccc7")

var explorer: CharacterBody3D
var transit: Node3D
var estate: Node3D
var roads: Array
var places: Array
var overview := false
var _hud: Control
var _map: Control
var _mode: Label
var _district: Label
var _details: Label
var _hidden := false


func _ready() -> void:
	var elevation := MapCanvas.make_elevation_texture()
	_hud = _canvas()
	_make_badge(_hud)
	_make_controls(_hud)
	var mini := _map_canvas(elevation, false)
	_hud.add_child(mini)
	mini.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	mini.offset_left = -241.0
	mini.offset_top = -170.0
	mini.offset_right = -24.0
	mini.offset_bottom = -23.0
	_map = _canvas()
	_make_overview(_map, elevation)
	_map.hide()


func _process(_delta: float) -> void:
	if not _hud.visible:
		return
	var location := Vector2(explorer.position.x, explorer.position.z)
	var closest: Dictionary = Layout.DISTRICTS[0]
	var distance := INF
	for district: Dictionary in Layout.DISTRICTS:
		var point: Vector2 = district.at
		if location.distance_squared_to(point) < distance:
			closest = district
			distance = location.distance_squared_to(point)
	_district.text = closest.name
	_mode.text = "МОНОРЕЛЬС" if explorer.riding else ("ПОЛЁТ" if explorer.flying else "ПЕШКОМ")
	var prompt: String = transit.prompt(explorer)
	if not explorer.flying and not explorer.riding:
		var home_prompt: String = estate.interaction_hint(explorer)
		if not home_prompt.is_empty():
			prompt = home_prompt
	_details.text = ("Скорость %.0f м/с  ·  Q / E высота  ·  Колесо скорость" % explorer.flight_speed
			if explorer.flying else "Пробел прыжок  ·  Shift бег")
	if not prompt.is_empty():
		_details.text = prompt


func toggle_overview() -> void:
	overview = not overview
	_map.visible = overview
	_hud.visible = not overview and not _hidden
	explorer.set_map_open(overview)


func toggle_hud() -> void:
	_hidden = not _hidden
	_hud.visible = not overview and not _hidden


func _canvas() -> Control:
	var canvas := Control.new()
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return canvas


func _make_badge(parent: Control) -> void:
	var badge := PanelContainer.new()
	badge.position = Vector2(24, 23)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", _panel(Color(0.956, 0.919, 0.84, 0.95), SAND, 12, 14))
	parent.add_child(badge)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 1)
	badge.add_child(stack)
	_label(stack, "Luma Bay", 30, INK)
	_district = _label(stack, "Палома · набережная", 14, Color("#476068"))
	_mode = _label(stack, "ПОЛЁТ", 12, Color("#986844"))


func _make_controls(parent: Control) -> void:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _panel(Color(0.055, 0.122, 0.146, 0.89), Color("#5d7979"), 11, 12))
	parent.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	card.offset_left = 24
	card.offset_bottom = -23
	card.offset_top = -107
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 2)
	card.add_child(rows)
	_label(rows, "WASD движение  ·  Клик и мышь обзор  ·  F пешком / полёт", 15, PAPER)
	_details = _label(rows, "", 13, MIST)
	_label(rows, "M карта  ·  1–%d районы  ·  L день / вечер  ·  Tab скрыть интерфейс" % Layout.DISTRICTS.size(), 13, MIST)


func _make_overview(parent: Control, elevation: Texture2D) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.026, 0.067, 0.085, 0.84)
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame := PanelContainer.new()
	parent.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 55.0
	frame.offset_top = 54.0
	frame.offset_right = -55.0
	frame.offset_bottom = -54.0
	frame.add_theme_stylebox_override("panel", _panel(Color("#18353f"), Color("#547875"), 17, 24))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	frame.add_child(columns)
	var map_view := _map_canvas(elevation, true)
	map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(map_view)
	map_view.district_clicked.connect(_select)
	map_view.station_clicked.connect(_select_station)
	map_view.place_clicked.connect(_select_place)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 292.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 8)
	scroll.add_child(stack)
	_label(stack, "Карта Luma Bay", 26, PAPER)
	_label(stack, "5,2 × 3,58 км  ·  Север вверху", 14, MIST)
	for i in places.size():
		if places[i].get("home", false):
			var home := Button.new()
			home.name = "VisitHome"
			home.text = "Дом героя · к воротам"
			home.tooltip_text = "Каса-де-ла-Гарса, Ломас-дель-Соль"
			home.custom_minimum_size.y = 36.0
			home.add_theme_color_override("font_color", Color("#ffda97"))
			home.pressed.connect(_select_place.bind(i))
			stack.add_child(home)
	_label(stack, "Выберите район", 14, MIST)
	for i in Layout.DISTRICTS.size():
		var district: Dictionary = Layout.DISTRICTS[i]
		var button := Button.new()
		button.text = "%d   %s" % [i + 1, district.name]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.y = 38.0
		button.add_theme_font_size_override("font_size", 15)
		button.add_theme_color_override("font_color", district.color)
		button.add_theme_color_override("font_hover_color", PAPER)
		button.add_theme_stylebox_override("normal", _panel(Color("#234650"), Color("#3d6268"), 8, 10))
		button.add_theme_stylebox_override("hover", _panel(Color("#35616a"), district.color, 8, 10))
		button.pressed.connect(_select.bind(i))
		stack.add_child(button)
	_label(stack, "Монорельс · Ocean Line", 15, MapCanvas.ROUTE_COLOR)
	for i in OceanLine.STOPS.size():
		var button := Button.new()
		button.text = "%02d   %s" % [i + 1, OceanLine.STOPS[i].name]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.y = 28.0
		button.add_theme_font_size_override("font_size", 13)
		button.add_theme_color_override("font_color", MapCanvas.ROUTE_COLOR)
		button.add_theme_stylebox_override("normal", _panel(Color("#20474d"), Color("#436b6c"), 6, 8))
		button.add_theme_stylebox_override("hover", _panel(Color("#35616a"), MapCanvas.ROUTE_COLOR, 6, 8))
		button.pressed.connect(_select_station.bind(i))
		stack.add_child(button)
	_label(stack, "◆ Достопримечательности на карте", 13, MIST)
	var close := Button.new()
	close.text = "Закрыть карту   M / Esc"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: overview_closed.emit())
	stack.add_child(close)


func _select(index: int) -> void:
	district_selected.emit(index)


func _select_station(index: int) -> void:
	station_selected.emit(index)


func _select_place(index: int) -> void:
	place_selected.emit(index)


func _map_canvas(elevation: Texture2D, interactive: bool) -> Control:
	var canvas := MapCanvas.new()
	canvas.elevation = elevation
	canvas.routes = roads
	canvas.places = places
	canvas.explorer = explorer
	canvas.interactive = interactive
	return canvas


func _label(parent: Control, words: String, points: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _panel(fill: Color, outline: Color, radius: int, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = outline
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding * 0.67
	box.content_margin_bottom = padding * 0.67
	return box
