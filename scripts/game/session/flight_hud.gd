extends Control

const S := preload("res://scripts/game/session/style.gd")


class Horizon extends Control:
	const SKY := Color("#397e96")
	const EARTH := Color("#89573f")
	const RADIUS := 38.0
	var up := Vector3.UP

	func _init() -> void:
		custom_minimum_size = Vector2(84, 84)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_attitude(frame: Basis) -> void:
		# Project world up into the aircraft axes. No Euler angles or wrap at
		# 180 degrees, and the horizon leaves the dial before a vertical loop.
		var local_up := frame.orthonormalized().transposed() * Vector3.UP
		if not up.is_equal_approx(local_up):
			up = local_up
			queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var normal := Vector2(up.x, -up.y)
		# A 50-degree half-scale keeps the line visible even at full cyclic.
		var offset := asin(clampf(up.z, -1.0, 1.0)) / deg_to_rad(50.0)
		draw_circle(center, RADIUS, SKY if offset <= -1.0 else EARTH, true, -1.0, true)
		if absf(offset) < 1.0:
			var arc := acos(offset)
			var edge := PackedVector2Array()
			for i in 65:
				var angle := normal.angle() + arc * (i / 32.0 - 1.0)
				edge.append(center + Vector2.from_angle(angle) * RADIUS)
			draw_colored_polygon(edge, SKY)
			draw_line(edge[0], edge[-1], S.PAPER, 2.0, true)
		if absf(offset) < 1.4:
			var sky := normal.normalized()
			for mark in [-2, -1, 1, 2]:
				var height: float = offset + mark * 0.20
				if absf(height) > 0.92:
					continue
				var tick := center + sky * height * RADIUS
				var wing := sky.orthogonal() * (9.0 if absi(mark) == 2 else 5.0)
				draw_line(tick - wing, tick + wing, S.SALT, 1.5, true)
		draw_circle(center, RADIUS, S.SALT, false, 1.5, true)
		for side in [-1, 1]:
			var wing := PackedVector2Array([center + Vector2(25 * side, 0),
					center + Vector2(9 * side, 0), center + Vector2(6 * side, 4)])
			draw_polyline(wing, S.INK, 5.0, true)
			draw_polyline(wing, S.SUN, 2.8, true)
		draw_circle(center, 3.5, S.INK, true, -1.0, true)
		draw_circle(center, 2.3, S.SUN, true, -1.0, true)


var horizon := Horizon.new()
var _title: Label
var _gear: Label
var _power: ProgressBar
var _percent: Label
var _speed: Label
var _altitude: Label
var _climb: Label
var _tip_panel: PanelContainer
var _phase: Label
var _advice: Label
var _boundary: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	var instruments := S.panel(self, S.GLASS, 13, 8)
	instruments.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	instruments.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	instruments.grow_vertical = Control.GROW_DIRECTION_BEGIN
	instruments.offset_right = -26
	instruments.offset_bottom = -67
	var row := S.row(instruments, 14)
	row.add_child(horizon)
	var readout := S.column(row, 2)
	var top := S.row(readout, 7)
	_title = S.label(top, "", 15, S.TEAL, true)
	S.space(top)
	_gear = S.label(top, "", 14, S.SALT)
	S.label(top, "Тяга", 14, S.SALT)
	_power = ProgressBar.new()
	_power.show_percentage = false
	_power.custom_minimum_size = Vector2(72, 7)
	_power.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_power.add_theme_stylebox_override("background", S.box(S.FIELD, 3))
	_power.add_theme_stylebox_override("fill", S.box(S.TEAL, 3))
	top.add_child(_power)
	_percent = S.label(top, "", 14, S.PAPER, true)
	_percent.custom_minimum_size.x = 40
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var values := S.row(readout, 17)
	_speed = _meter(values, "Скорость", "км/ч", 50)
	_altitude = _meter(values, "Высота", "м", 62)
	_climb = _meter(values, "По вертикали", "м/с", 82)

	_tip_panel = S.panel(self, S.GLASS, 14, 8)
	_tip_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_tip_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var advice := S.row(_tip_panel)
	_phase = S.label(advice, "", 15, S.TEAL, true)
	_advice = S.label(advice, "", 15)

	var alert := S.panel(self, S.GLASS, 14, 9)
	alert.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	alert.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	alert.offset_top = 22
	alert.offset_right = -26
	_boundary = S.label(alert, "", 17, S.SUN, true)


func reserve_map_space(rect: Rect2) -> void:
	_tip_panel.offset_left = rect.position.x
	_tip_panel.offset_bottom = rect.position.y - size.y - 12.0


func _meter(parent: Control, heading: String, units: String, width: int) -> Label:
	var column := S.column(parent, -3)
	var title := S.label(column, heading, 14, S.SALT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var line := S.row(column, 4)
	line.alignment = BoxContainer.ALIGNMENT_END
	var value := S.label(line, "", 25, S.PAPER, true)
	value.custom_minimum_size.x = width
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	S.label(line, units, 14)
	return value


func update_instruments(title: String, speed: float, info: Dictionary) -> void:
	_title.text = title
	var travel: float = info.get("gear", -1.)
	_gear.visible = travel >= 0.0
	if _gear.visible:
		var state := "выпущены" if travel == 0. else "убраны"
		var moving := travel > 0. and travel < 1.
		if moving:
			state = "выпуск" if info.gear_down else "уборка"
		_gear.text = ("Шасси " if info.grounded else "G · Шасси ") + state
		_gear.add_theme_color_override("font_color", S.SUN if moving else S.SALT)
	_speed.text = str(roundi(speed))
	_altitude.text = str(roundi(info.altitude))
	if not info.grounded and info.altitude < 10.0:
		_altitude.text = ("%.1f" % info.altitude).replace(".", ",")
	var vertical := roundi(info.vertical_speed * 10.0)
	var arrow := "↑" if vertical > 0 else ("↓" if vertical < 0 else "")
	_climb.text = arrow + ("%.1f" % (absi(vertical) * 0.1)).replace(".", ",")
	_power.value = roundi(info.power * 100.0)
	_percent.text = "%d%%" % _power.value
	_boundary.text = info.get("boundary", "")
	_boundary.get_parent().visible = not _boundary.text.is_empty()
	_guidance(speed, info)


func _guidance(speed: float, info: Dictionary) -> void:
	if info.crashed:
		_tip("Авария", "R — вернуться на старт", true)
	elif info.rotorcraft:
		if info.grounded:
			_tip("Взлёт", "Удерживайте W, пока вертолёт не поднимется")
		elif info.vertical_speed < -3.0 and info.altitude < 16.0:
			_tip("Снижение", "Отпустите S · Короткое нажатие W смягчит посадку", true)
		elif info.vertical_speed < -0.3 and info.altitude < 15.0:
			_tip("Посадка", "Удерживайте пробел, чтобы погасить снос")
		elif info.altitude < 24.0 and speed < 35.0 and horizon.up.y > 0.98:
			_tip("Разгон", "Слегка опустите нос клавишей ↑ или Num 8")
		else:
			_tip_panel.hide()
	elif info.grounded:
		if speed > 5.0 and info.power < 0.1:
			_tip("Торможение", "Удерживайте пробел до остановки")
		elif speed >= info.takeoff_kmh:
			_tip("Отрыв", "Слегка поднимите нос клавишей ↓ или Num 5")
		else:
			_tip("Взлёт", "W до %d км/ч, затем ↓ или Num 5 — нос вверх" % ceili(info.takeoff_kmh))
	elif info.stall:
		_tip("Сваливание", "Выровняйте крылья и добавьте тягу W", true)
	elif horizon.up.y < -0.15:
		_tip("Переворот", "Верните синий сектор вверх клавишей ← или →")
	elif absf(horizon.up.x) > 0.55:
		_tip("Вираж", "Для выхода дайте крен в другую сторону")
	elif info.vertical_speed < -0.3 and info.altitude < 35.0:
		_tip("Посадка", "Выровняйте крылья · После касания пробел")
	elif info.altitude < 12.0 and info.vertical_speed > 0.3:
		_tip("Набор высоты", "Отпустите ↓ или Num 5, чтобы сохранить наклон")
	else:
		_tip_panel.hide()


func _tip(phase: String, advice: String, warning := false) -> void:
	_tip_panel.show()
	_phase.add_theme_color_override("font_color", S.SUN if warning else S.TEAL)
	_phase.text = phase
	_advice.text = advice
