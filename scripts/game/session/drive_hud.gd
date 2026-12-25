extends Control

## The dial, automatic shifts and sound all use the same normalized engine
## speed. Display the engine profile's estimate to the nearest 100 rpm.
const S := preload("res://scripts/game/session/style.gd")
const Car := preload("res://scripts/game/cars/car.gd")
const CAPTION := "Приборы в машине"
const PREFS := "user://drive_hud.cfg"
const CENTER := Vector2(49, 45)
const RADIUS := 32.0
const START := PI * 5.0 / 6.0
const SWEEP := PI * 4.0 / 3.0
const REDLINE := .94 # MotorAudio's limiter threshold
const CORAL := Color("#ff705d")

var preferences_path := PREFS
var _frame := S.box(Color("#191410e8"), 6, Color("#f3debc99"))
var _gear: Label
var _speed: Label
var _dial: Label
var _kmh := -1
var _rpm := -1
var _range := 0
var _electric := false
var _revs := 0.0


func load_enabled() -> bool:
	var config := ConfigFile.new()
	if preferences_path.is_empty() or config.load(preferences_path) != OK:
		return true
	var enabled: Variant = config.get_value("display", "instruments", true)
	return enabled if enabled is bool else true


func save_enabled(enabled: bool) -> void:
	if preferences_path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("display", "instruments", enabled)
	var error := config.save(preferences_path)
	if error != OK:
		push_warning("Не удалось сохранить настройку приборов. %s" % error_string(error))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -234
	offset_top = -118
	offset_right = -26
	offset_bottom = -24
	_frame.shadow_color = Color("#070d1099")
	_frame.shadow_size = 5
	_gear = _label("D1", 26, S.SUN, Vector2(49, 44), 52, true)
	_dial = _label("об/мин", 14, S.SALT, Vector2(49, 76), 92)
	_speed = _label("0", 54, S.PAPER, Vector2(150, 34), 108, true)
	_label("км/ч", 17, S.SALT, Vector2(150, 75), 70)


func _label(text: String, height: int, color: Color, center: Vector2, width: int, bold := false) -> Label:
	var label := S.label(self, text, height, color)
	if bold:
		# Digits have no descenders. Leave the lower line for units and
		# keep a fixed-width field when changing between 9, 10 and 100.
		var digits := FontVariation.new()
		digits.base_font = get_theme_default_font()
		digits.variation_embolden = .6
		digits.spacing_top = -roundi(height * .16)
		digits.spacing_bottom = digits.spacing_top
		label.add_theme_font_override("font", digits)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(width, label.get_combined_minimum_size().y)
	label.position = (center - label.size * .5).round()
	return label


func update_instruments(car: Car) -> void:
	var kmh := roundi(car.speed_kmh())
	if _kmh != kmh:
		_kmh = kmh
		_speed.text = str(kmh)
	var gear := car.gear
	if _range != gear or _electric != car.handling.electric:
		_range = gear
		_electric = car.handling.electric
		_gear.text = "R" if _range < 0 else ("D" if _electric else "D%d" % _range)
		_gear.add_theme_color_override("font_color", CORAL if _range < 0 else (S.TEAL if _electric else S.SUN))
		queue_redraw()
	var rpm := roundi(car.rpm / 100.0) * 100
	if _rpm != rpm:
		_rpm = rpm
		_dial.text = "EV" if _electric else "%d об/мин" % rpm
	var revs := car.revs
	if not is_equal_approx(_revs, revs):
		_revs = revs
		queue_redraw()


func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	draw_arc(CENTER, RADIUS, START, START + SWEEP, 80, S.FIELD, 5.0, true)
	if not _electric:
		draw_arc(CENTER, RADIUS, START + SWEEP * REDLINE, START + SWEEP, 8, CORAL, 5.0, true)
	if _revs > 0.0:
		var color := S.TEAL if _electric else (CORAL if _revs >= REDLINE else S.SUN)
		draw_arc(CENTER, RADIUS, START, START + SWEEP * _revs, 80, color, 5.0, true)
	for i in 21:
		var unit := Vector2.from_angle(START + SWEEP * i / 20.0)
		var major := i % 2 == 0
		draw_line(CENTER + unit * 37, CENTER + unit * (41 if major else 39),
				S.SALT if major else S.LINE, 1.25, true)
	var pointer := Vector2.from_angle(START + SWEEP * _revs)
	draw_line(CENTER + pointer * 26, CENTER + pointer * 36, S.PAPER, 2.5, true)
