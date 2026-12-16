extends Label

signal toggled(on: bool)

const S := preload("res://scripts/game/session/style.gd")
const CAPTION := "Показывать FPS"
const PREFS := "user://fps_counter.cfg"

var _config: ConfigFile
var _timer := Timer.new()


func _init(remember := true) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(76, 25)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 14)
	add_theme_color_override("font_color", S.TEAL)
	add_theme_stylebox_override("normal", S.box(S.GLASS, 6, S.CLEAR, 8, 2))
	_timer.wait_time = 0.5
	_timer.ignore_time_scale = true
	_timer.timeout.connect(_refresh)
	add_child(_timer)
	hide()
	if remember:
		_config = ConfigFile.new()
		if _config.load(PREFS) == OK:
			visible = bool(_config.get_value("display", "show_fps", false))


func attach(parent: Control) -> void:
	if get_parent():
		reparent(parent, false)
	else:
		parent.add_child(self)
	_sync_timer()


func set_enabled(on: bool) -> void:
	if visible == on:
		return
	visible = on
	_sync_timer()
	toggled.emit(on)
	if _config:
		_config.set_value("display", "show_fps", on)
		var error := _config.save(PREFS)
		if error != OK:
			push_warning("Не удалось сохранить настройку FPS. %s" % error_string(error))


func _sync_timer() -> void:
	if visible:
		_refresh()
		_timer.start()
	else:
		_timer.stop()


func _refresh() -> void:
	text = "%d FPS" % roundi(Engine.get_frames_per_second())
