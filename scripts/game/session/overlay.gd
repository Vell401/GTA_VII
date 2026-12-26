extends CanvasLayer

signal resume_requested
signal home_requested
signal time_requested
signal transport_requested
signal back_requested
signal chosen(id: String)

const Fleet := preload("res://scripts/game/session/fleet.gd")
const S := preload("res://scripts/game/session/style.gd")
const Garage := preload("res://scripts/game/session/garage.gd")
const DriveHud := preload("res://scripts/game/session/drive_hud.gd")
const FlightHud := preload("res://scripts/game/session/flight_hud.gd")
const FpsCounter := preload("res://scripts/game/fps_counter.gd")
const TimeSlider := preload("res://scripts/world/time_slider.gd")
const Clock := preload("res://scripts/world/time_of_day.gd")
const Minimap := preload("res://scripts/game/session/minimap.gd")
const BAR_CLEARANCE := 43

var sounds := preload("res://scripts/audio/menu_sounds.gd").new()
var pause_menu := Control.new()
var transport_menu := Garage.new()
var return_button: Button
var time_slider := TimeSlider.new(S.SUN, S.SALT, 20)
var minimap := Minimap.new()
var hud := Control.new()
var drive := DriveHud.new()
var drive_toggle := CheckButton.new()
var flight := FlightHud.new()
var fps_counter: FpsCounter
var fps_toggle := CheckButton.new()
var _root := Control.new()
var _place: Label
var _speedometer: PanelContainer
var _current: Label
var _speed: Label
var _movement: HBoxContainer
var _interaction: PanelContainer
var _prompt: Label
var _key: Control
var _commands := ""
var _time: Button
var _paused_at: Label
var _transport_dim: ColorRect


func configure(fleet: Fleet, counter: FpsCounter = null) -> void:
	layer = 12
	add_child(sounds)
	fps_counter = counter if counter else FpsCounter.new()
	_root.theme = S.theme()
	_root.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	get_viewport().size_changed.connect(_resize)
	_resize()
	_root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_root.add_child(pause_menu)
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_pause()
	_transport_dim = ColorRect.new()
	_transport_dim.color = Color("#021420a8")
	_root.add_child(_transport_dim)
	_transport_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(transport_menu)
	transport_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transport_menu.configure(fleet)
	transport_menu.back.connect(back_requested.emit)
	transport_menu.browsed.connect(sounds.cue.bind("browse"))
	transport_menu.chosen.connect(chosen.emit)
	fps_counter.attach(_root)
	fps_counter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 26)
	fps_counter.position.y = 76
	_root.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close_menus()
	flight.reserve_map_space(minimap.hud_rect())


func _resize() -> void:
	var actual := get_viewport().get_visible_rect().size
	var zoom := maxf(0.1, minf(actual.x / 1280.0, actual.y / 720.0))
	_root.scale = Vector2.ONE * zoom
	_root.size = (actual / zoom).round()


func _build_hud() -> void:
	var badge := S.panel(hud, Color("#0c202ad9"), 13, 5, 9)
	badge.position = Vector2(26, 22)
	var district := S.row(badge)
	district.add_child(S.Mark.new())
	_place = S.label(district, "", 17, S.PAPER, true)
	var bottom := S.fade(hud, Color("#07182100"), Color("#071821ee"), true)
	bottom.anchor_top = 1.0
	bottom.offset_top = -112
	var bar := S.row(hud, 12)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 28
	bar.offset_right = -28
	bar.offset_top = -48
	bar.offset_bottom = -18
	_movement = S.row(bar, 16)
	S.space(bar)
	_key_hints(bar, "V • камера    R • сброс    Tab • транспорт    Esc • пауза")
	_speedometer = S.panel(hud, Color("#0a202bdb"), 18, 8, 10)
	_speedometer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_speedometer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_speedometer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_speedometer.offset_right = -26
	_speedometer.offset_bottom = -67
	var meters := S.column(_speedometer, -6)
	_current = S.label(meters, "", 15, S.TEAL, true)
	_current.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var readout := S.row(meters, 8)
	S.space(readout)
	_speed = S.label(readout, "0", 40, S.PAPER, true)
	_speed.custom_minimum_size.x = 75
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	S.label(readout, "км/ч", 17, S.PAPER, true)
	hud.add_child(drive)
	drive.position.y -= BAR_CLEARANCE
	hud.add_child(flight)
	flight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	# Let a second line grow upward, away from the bottom controls.
	center.grow_vertical = Control.GROW_DIRECTION_BEGIN
	center.offset_left = minimap.hud_rect().end.x + 12.0
	center.offset_right = -center.offset_left
	center.offset_top = -129
	center.offset_bottom = -68
	_interaction = S.panel(center, S.GLASS, 14, 8)
	var action := S.row(_interaction, 11)
	S.keycap(action, "F", true)
	_key = action.get_child(0)
	_prompt = S.label(action, "", 17, S.PAPER, true)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _key_hints(parent: Control, commands: String) -> void:
	for pair in commands.split("    ", false):
		var fields := pair.split(" • ")
		var item := S.row(parent, 6)
		if fields.size() > 1:
			S.keycap(item, fields[0])
		S.label(item, fields[-1], 15, S.PAPER)


func _build_pause() -> void:
	S.fade(pause_menu, Color("#051925f8"), Color("#0c233533"))
	var anchor := CenterContainer.new()
	pause_menu.add_child(anchor)
	anchor.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	anchor.offset_left = 72
	anchor.offset_right = 444
	var stack := S.column(anchor, 8)
	stack.custom_minimum_size.x = 344
	var branding := S.row(stack)
	branding.add_child(S.Mark.new())
	S.label(branding, "L U M A   B A Y", 16, S.TEAL, true)
	S.label(stack, "Пауза", 54, S.PAPER, true)
	_paused_at = S.label(stack, "", 18, S.SALT)
	var space := Control.new()
	space.custom_minimum_size.y = 11
	stack.add_child(space)
	S.button(stack, "Продолжить    Esc", resume_requested.emit, true)
	S.button(stack, "Выбрать транспорт    Tab", transport_requested.emit)
	_time = S.button(stack, "", time_requested.emit)
	S.button(stack, "К началу маршрута пешком", home_requested.emit)
	return_button = S.button(stack, "В редактор", Callable())
	S.label(stack, "Настройки", 16, S.TEAL, true)
	var settings := S.column(S.panel(stack, S.FIELD, 10, 5, 7), 8)
	settings.add_child(time_slider)
	drive_toggle.text = DriveHud.CAPTION
	drive_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	drive_toggle.set_pressed_no_signal(drive.load_enabled())
	drive_toggle.toggled.connect(drive.save_enabled)
	drive_toggle.toggled.connect(func(_value: bool) -> void: sounds.cue("browse"))
	settings.add_child(drive_toggle)
	fps_toggle.text = FpsCounter.CAPTION
	fps_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fps_toggle.set_pressed_no_signal(fps_counter.visible)
	fps_toggle.toggled.connect(fps_counter.set_enabled)
	fps_toggle.toggled.connect(func(_value: bool) -> void: sounds.cue("browse"))
	settings.add_child(fps_toggle)


func hints_enabled() -> bool:
	return true


func track_driver(car: Fleet.Car) -> void:
	drive.visible = car != null and drive_toggle.button_pressed
	if drive.visible:
		drive.update_instruments(car)


func update_hud(location: String, model: Dictionary, speed: float, hint: String, commands: String,
		info := {}) -> void:
	_place.text = location.left(42)
	flight.visible = not info.is_empty()
	if flight.visible:
		flight.update_instruments(model.title, speed, info)
	_speedometer.visible = not model.is_empty() and not flight.visible and model.group != "vehicle"
	if _speedometer.visible:
		_current.text = model.title
		_speed.text = str(roundi(speed))
	_interaction.visible = not hint.is_empty()
	_key.visible = hint.begins_with("F  ")
	var text := hint.trim_prefix("F  ")
	if _prompt.text != text:
		# The 1280-wide canvas leaves 756 px between margins, including the F key and padding.
		var font := _prompt.get_theme_font("font")
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _prompt.get_theme_font_size("font_size")).x
		_prompt.custom_minimum_size.x = minf(ceilf(width), 680.0)
		_prompt.text = text
	if commands != _commands:
		_commands = commands
		for child in _movement.get_children():
			child.free()
		_key_hints(_movement, commands)


func set_time_minutes(minutes: int) -> void:
	time_slider.set_time_minutes(minutes)
	_time.text = "Включить день    L" if Clock.is_evening(minutes) else "Включить вечер    L"


func open_map() -> void:
	hud.hide()
	minimap.offset_bottom = 0
	minimap.expanded = true


func open_pause(location: String, minutes: int) -> void:
	hud.hide()
	minimap.expanded = false
	minimap.hide()
	transport_menu.close()
	_transport_dim.hide()
	_paused_at.text = location.left(32)
	set_time_minutes(minutes)
	pause_menu.show()


func open_transport(id: String, city: String) -> void:
	hud.hide()
	minimap.expanded = false
	minimap.hide()
	pause_menu.hide()
	_transport_dim.show()
	transport_menu.open(id, city)


func close_menus() -> void:
	pause_menu.hide()
	transport_menu.close()
	_transport_dim.hide()
	minimap.expanded = false
	minimap.offset_bottom = -BAR_CLEARANCE
	minimap.show()
	hud.show()


func navigate(key: Key) -> bool:
	return transport_menu.navigate(key)
