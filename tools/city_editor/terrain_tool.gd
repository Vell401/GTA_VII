extends Control

## The live brush edits a temporary ground preview. Only mouse release writes
## the complete stroke to the city document (one undo item).
const Terrain := preload("res://scripts/terrain/terrain.gd")
const Style := preload("res://tools/city_editor/ui_style.gd")
const TITLES := {"raise": "Поднять", "lower": "Опустить", "smooth": "Сгладить", "flatten": "Площадка",
		"wall": "Стена", "rock": "Скала", "embankment": "Насыпь", "roads": "Подгон дорог"}
const MATERIALS := ["concrete", "stone", "brick"]
const PREVIEW_INTERVAL := 70

var _editor: Variant
var _op := "raise"
var _cursor := Vector3.INF
var _points: Array = []
var _held := false
var _last_preview := 0
var _drag_height := 0.0
var _options := {}
var _buttons := {}
var _groups := {}
var _material := OptionButton.new()
var _fit := CheckBox.new()
var _records := OptionButton.new()
var _remove := Style.button("Удалить", "Удалить выбранную запись рельефа")
var _building := Style.button("По выбранному зданию", "Выровнять площадку по основанию выделенной модели")


func setup(editor: Variant, panel: VBoxContainer) -> void:
	_editor = editor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	for modes: Array in [Terrain.BRUSHES, ["flatten", "wall"], ["rock", "embankment"]]:
		var line := HBoxContainer.new()
		box.add_child(line)
		for mode: String in modes:
			var button := Style.button(TITLES[mode])
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.toggle_mode = true
			button.pressed.connect(_choose.bind(mode))
			line.add_child(button)
			_buttons[mode] = button
	box.add_child(Style.rule())
	_spin(box, "radius", "Радиус, м", 1, 128, .5, 8, Terrain.BRUSHES)
	_spin(box, "strength", "Перепад, м", .05, 100, .05, 1, ["raise", "lower"])
	_spin(box, "blur", "Сглаживание, %", 1, 100, 1, 80, ["smooth"])
	_spin(box, "x", "Ширина, м", .5, 512, .5, 18, ["flatten"])
	_spin(box, "z", "Глубина, м", .5, 512, .5, 12, ["flatten"])
	_spin(box, "y", "Отметка Y, м", -1000, 1000, .05, 0, ["flatten"])
	_spin(box, "yaw", "Поворот, °", -360, 360, 1, 0, ["flatten"])
	_spin(box, "feather", "Переход, м", 0, 128, .5, 4, ["flatten"])
	_building.pressed.connect(_level_selection)
	box.add_child(_building)
	_groups[_building] = ["flatten"]
	_spin(box, "height", "Высота, м", .25, 40, .25, 3, Terrain.EDGES)
	_spin(box, "width", "Ширина, м", 1, 100, .5, 5, Terrain.EDGES)
	for label: String in ["Бетон", "Камень", "Кирпич"]:
		_material.add_item(label)
	box.add_child(_material)
	_groups[_material] = ["wall"]
	var apply := Style.button("Завершить линию  ·  Enter")
	apply.pressed.connect(finish)
	box.add_child(apply)
	_groups[apply] = Terrain.EDGES
	box.add_child(Style.rule())
	_fit.text = "Подгон к дорогам"
	_fit.tooltip_text = "Учитывать высоту полотна и ширину тротуаров при изменении дорог."
	_fit.focus_mode = Control.FOCUS_NONE
	_fit.toggled.connect(_set_fit.unbind(1))
	box.add_child(_fit)
	_spin(box, "blend", "Обочина, м", 1, 128, .5, 5, [])
	_options.blend.value_changed.connect(_set_fit.unbind(1))
	box.add_child(Style.rule())
	box.add_child(Style.label("Изменения рельефа", 12, Style.QUIET))
	_records.fit_to_longest_item = false
	_records.clip_text = true
	_records.item_selected.connect(func(_i: int) -> void: queue_redraw())
	box.add_child(_records)
	_remove.pressed.connect(_remove_row)
	box.add_child(_remove)
	_editor.doc.changed.connect(_sync)
	_editor.doc.selection_changed.connect(_selection)
	_show_fields()
	_sync()


func _spin(parent: Control, id: String, title: String, low: float, high: float, step: float, value: float, modes: Array) -> void:
	var line := HBoxContainer.new()
	line.add_child(Style.label(title))
	line.add_child(Style.spacer())
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.custom_minimum_size.x = 94
	spin.value_changed.connect(func(_v: float) -> void: queue_redraw())
	line.add_child(spin)
	parent.add_child(line)
	_options[id] = spin
	if not modes.is_empty():
		_groups[line] = modes


func _choose(mode: String) -> void:
	_reset()
	_op = mode
	_show_fields()
	if not visible:
		_editor.command("terrain")
	_editor.notice(hint())


func _show_fields() -> void:
	for key: String in _buttons:
		_buttons[key].set_pressed_no_signal(_op == key)
	for line: Control in _groups:
		line.visible = _op in _groups[line]


func _sync() -> void:
	_held = false
	_points.clear()
	_records.clear()
	var rows: Array = _editor.doc.terrain
	var enabled := not rows.is_empty()
	var blend := 5.0
	for i in rows.size():
		var row: Dictionary = rows[i]
		if row.op == "roads":
			enabled = row.get("enabled", true)
			blend = row.get("feather", 5)
	for i in range(rows.size() - 1, -1, -1):
		var row: Dictionary = rows[i]
		var label := "%d  ·  %s" % [i + 1, TITLES[row.op]]
		if row.op != "roads":
			var at: Array = row.center if row.op == "flatten" else row.points[0]
			label += "  (%d, %d)" % [at[0], at[1]]
		_records.add_item(label, i)
	_remove.disabled = rows.is_empty()
	_records.disabled = rows.is_empty()
	if rows.is_empty(): _records.add_item("Нет изменений")
	_fit.set_pressed_no_signal(enabled)
	_options.blend.set_value_no_signal(blend)
	_options.blend.editable = enabled
	_selection()
	queue_redraw()


func _selection() -> void:
	_building.disabled = _editor.doc.selection.get("kind") != "object"


func _remove_row() -> void:
	var rows: Array = _editor.doc.terrain.duplicate()
	var index := _records.get_selected_id()
	if index < 0 or index >= rows.size(): return
	_reset()
	rows.remove_at(index)
	_editor.doc.replace_layer("terrain", rows)


func _set_fit() -> void:
	_reset()
	var rows: Array = _editor.doc.terrain.duplicate()
	var row := {"op": "roads", "enabled": _fit.button_pressed, "feather": _options.blend.value}
	for i in range(rows.size() - 1, -1, -1):
		if rows[i].op == "roads":
			rows[i] = row
			_editor.doc.replace_layer("terrain", rows)
			return
	rows.append(row)
	_editor.doc.replace_layer("terrain", rows)


func _level_selection() -> void:
	var selection: Dictionary = _editor.doc.selection
	if selection.get("kind") != "object": return
	var record: Dictionary = _editor.doc.objects[selection.index]
	var bounds: AABB = _editor.doc.local_bounds("object", selection.index)
	var scale_factor: float = record.get("scale", 1.0)
	var pose: Transform3D = record.pose
	var center := pose * (bounds.get_center() * scale_factor)
	_commit({"op": "flatten", "center": _pair(center), "height": pose.origin.y,
			"size": [bounds.size.x * scale_factor + 2.0, bounds.size.z * scale_factor + 2.0],
			"yaw": atan2(-pose.basis.x.z, pose.basis.x.x), "feather": _options.feather.value})


func set_active(value: bool) -> void:
	if not value:
		_reset()
		_cursor = Vector3.INF
	visible = value
	queue_redraw()


func dragging() -> bool:
	return _held


func hint() -> String:
	if _op == "flatten": return "ЛКМ — центр площадки. Размеры и высоту задай в панели рельефа."
	if _op in Terrain.EDGES: return "ЛКМ — точка у подножия. Золотая линия — верх. Enter — построить, Esc — назад."
	return "Веди с зажатой ЛКМ. Один мазок — один шаг отмены. Esc — отменить мазок."


func _reset() -> void:
	if _held:
		_held = false
		_editor.ground.refresh(_editor.doc.layout, _editor.doc.harbor_poses(), _editor.doc.terrain)
	_points.clear()
	queue_redraw()


func cancel() -> bool:
	if _held:
		_reset()
		return true
	if _points.is_empty(): return false
	_points.pop_back()
	queue_redraw()
	return true


func leave() -> void:
	_cursor = Vector3.INF
	queue_redraw()


static func _pair(p: Vector3) -> Array:
	return [snappedf(p.x, .01), snappedf(p.z, .01)]


static func _xz(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


func _project(pixel: Vector2) -> Vector3:
	if _held:
		# A fixed drag plane keeps a stationary pointer from walking uphill
		# when the live mesh is raised underneath it.
		var camera: Camera3D = _editor.camera
		var uv := pixel * camera.get_viewport().get_visible_rect().size / size.max(Vector2.ONE)
		var p: Variant = Plane(Vector3.UP, _drag_height).intersects_ray(camera.project_ray_origin(uv), camera.project_ray_normal(uv))
		if p is Vector3:
			return p
	var hit: Dictionary = _editor.placement.hit(pixel, 1)
	return hit.get("position", Vector3.INF)


func hover(pixel: Vector2) -> void:
	var p := _project(pixel)
	if not p.is_finite() or maxf(absf(p.x), absf(p.z)) > Terrain.LIMIT:
		leave()
		return
	if not _op in Terrain.BRUSHES and _editor.placement.snap:
		var step: float = _editor.placement.grid_step
		p.x = snappedf(p.x, step)
		p.z = snappedf(p.z, step)
	p.y = _editor.ground.height_at(p.x, p.z)
	_cursor = p
	if _held and _points.size() < Terrain.MAX_POINTS:
		var step := maxf(.4, _options.radius.value * .12)
		if Vector2(p.x, p.z).distance_to(_xz(_points[-1])) >= step:
			_points.append(_pair(p))
			if Time.get_ticks_msec() - _last_preview >= PREVIEW_INTERVAL:
				_preview()
	queue_redraw()


func click(pixel: Vector2, pressed: bool, twice: bool = false) -> void:
	if not pressed:
		if _held:
			hover(pixel)
			finish()
		return
	hover(pixel)
	if not _cursor.is_finite(): return
	if _op == "flatten":
		_commit({"op": "flatten", "center": _pair(_cursor), "height": _options.y.value,
				"size": [_options.x.value, _options.z.value], "yaw": deg_to_rad(_options.yaw.value),
				"feather": _options.feather.value})
	elif _op in Terrain.BRUSHES:
		_points = [_pair(_cursor)]
		_held = true
		_drag_height = _cursor.y
		_preview()
	elif twice:
		finish()
	elif _points.size() < Terrain.MAX_POINTS and (_points.is_empty() or _points[-1] != _pair(_cursor)):
		_points.append(_pair(_cursor))
	queue_redraw()


func _brush() -> Dictionary:
	return {"op": _op, "points": _points.duplicate(), "radius": _options.radius.value,
			"strength": _options.blur.value / 100.0 if _op == "smooth" else _options.strength.value}


func _preview() -> void:
	var rows: Array = _editor.doc.terrain.duplicate()
	rows.append(_brush())
	_editor.ground.refresh(_editor.doc.layout, _editor.doc.harbor_poses(), rows)
	_last_preview = Time.get_ticks_msec()


func finish() -> void:
	if _held:
		_commit(_brush())
	elif _op in Terrain.EDGES:
		if _points.size() < 2:
			_editor.notice("Укажи хотя бы две разные точки.")
			return
		var row := {"op": _op, "points": _points.duplicate(), "height": _options.height.value, "width": _options.width.value}
		if _op == "wall": row.material = MATERIALS[_material.selected]
		_commit(row)


func _commit(row: Dictionary) -> void:
	if not Terrain.validate(row):
		_reset()
		_editor.notice("Проверь размеры и координаты участка.")
		return
	var rows: Array = _editor.doc.terrain.duplicate()
	rows.append(row)
	if not _editor.doc.replace_layer("terrain", rows):
		_reset()
		_editor.notice("Не удалось сохранить изменение рельефа.")
	else:
		_held = false
		_points.clear()
	queue_redraw()


func _at(p: Vector2, rise := 0.0) -> Vector3:
	return Vector3(p.x, _editor.ground.height_at(p.x, p.y) + rise, p.y)


func _stroke(a: Vector3, b: Vector3, tint: Color, width := 2.0) -> void:
	if _editor.camera.is_position_behind(a) or _editor.camera.is_position_behind(b): return
	var start: Vector2 = _editor.outline.screen(a)
	var end: Vector2 = _editor.outline.screen(b)
	draw_line(start, end, Color(0, 0, 0, .52), width + 2.0, true)
	draw_line(start, end, tint, width, true)


func _draw() -> void:
	if not visible: return
	var color := Style.ACCENT
	var center := Vector2(_cursor.x, _cursor.z)
	if _op in Terrain.EDGES:
		var path := _points.duplicate()
		if _cursor.is_finite(): path.append(_pair(_cursor))
		for i in range(1, path.size()):
			var a := _xz(path[i - 1])
			var b := _xz(path[i])
			var normal := Vector2(a.y - b.y, b.x - a.x).normalized()
			var offset: Vector2 = normal * (2.0 if _op == "wall" else _options.width.value)
			var p := _at(a + offset, _options.height.value)
			var q := _at(b + offset, _options.height.value)
			_stroke(_at(a), _at(b), color)
			_stroke(p, q, Style.GOLD)
			_stroke(_at(a), p, Style.GOLD, 1.0)
			_stroke(_at(b), q, Style.GOLD, 1.0)
	elif not _cursor.is_finite():
		return
	elif _op == "flatten":
		var half := Vector2(_options.x.value, _options.z.value) * .5
		var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		var rim := PackedVector3Array()
		for sign_: Vector2 in corners:
			var p := center + (sign_ * half).rotated(-deg_to_rad(_options.yaw.value))
			var top := Vector3(p.x, _options.y.value, p.y)
			rim.append(top)
			_stroke(_at(p), top, Style.GOLD, 1.0)
		for i in 4:
			_stroke(rim[i - 1], rim[i], color)
	else:
		if _op == "lower": color = Color("#ffb198")
		if _op == "smooth": color = Color("#93caff")
		var radius: float = _options.radius.value
		var last := _at(center + Vector2(radius, 0))
		for i in range(1, 49):
			var p := _at(center + Vector2.from_angle(i * TAU / 48) * radius)
			_stroke(last, p, color)
			last = p
		for i in range(1, _points.size()):
			_stroke(_at(_xz(_points[i - 1])), _at(_xz(_points[i])), color, 1.2)
	if _cursor.is_finite() and not _editor.camera.is_position_behind(_cursor):
		var pixel: Vector2 = _editor.outline.screen(_cursor)
		draw_circle(pixel, 4.0, color)
		var label := "Y %.2f м" % _cursor.y
		if _op in Terrain.BRUSHES: label = "R %.1f м   " % _options.radius.value + label
		var font := get_theme_default_font()
		var at := pixel + Vector2(12, -9)
		draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#152123"))
		draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
