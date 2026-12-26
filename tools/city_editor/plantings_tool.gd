extends Control

const Plantings := preload("res://scripts/world/plantings.gd")
const Terrain := preload("res://scripts/terrain/terrain.gd")
const Style := preload("res://tools/city_editor/ui_style.gd")
const MODES := {"scatter": "Кисть", "row": "Ряд", "erase": "Ластик"}
const TITLES := {
	"live_oak": "Дуб", "jacaranda": "Жакаранда", "sycamore": "Платан", "eucalyptus": "Эвкалипт",
	"italian_cypress": "Кипарис", "magnolia": "Магнолия", "shore_pine": "Сосна", "palm": "Пальмы",
	"fan_palm": "Веерная", "tall_palm": "Высокая", "agave": "Агава", "coastal_shrub": "Кустарник",
	"dune_grass": "Дюнная трава",
}
const PRESETS := [
	["Роща", "scatter", 13, 7, ["live_oak", "sycamore", "eucalyptus", "shore_pine"]],
	["Аллея", "row", 4, 8, ["italian_cypress", "jacaranda"]],
	["Побережье", "scatter", 10, 4, ["palm", "shore_pine", "agave", "coastal_shrub"]],
	["Цветущий сквер", "scatter", 10, 6, ["jacaranda", "magnolia", "coastal_shrub"]],
	["Дюны", "scatter", 5, 1.5, ["dune_grass", "agave", "coastal_shrub"]],
]
const PREVIEW_INTERVAL := 70

var _editor: Variant
var _mode := "scatter"
var _cursor := Vector3.INF
var _points := []
var _buttons := {}
var _species := {}
var _options := {}
var _preset := OptionButton.new()
var _mix := CheckBox.new()
var _settings := VBoxContainer.new()
var _history := OptionButton.new()
var _history_revision := -1
var _remove := Style.button("Удалить мазок")
var _site: Plantings.Site
var _preview: Array[Dictionary] = []
var _last_preview := 0
var _preview_at := Vector3.INF
var _too_dense := false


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
	var modes := HBoxContainer.new()
	box.add_child(modes)
	for id: String in MODES:
		var button := Style.button(MODES[id])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.pressed.connect(_choose.bind(id))
		modes.add_child(button)
		_buttons[id] = button
	_spin(box, "radius", "Радиус, м", .5, Plantings.MAX_RADIUS, .5, 10)
	box.add_child(_settings)
	_settings.add_theme_constant_override("separation", 5)
	for preset: Array in PRESETS: _preset.add_item(preset[0])
	_preset.add_item("Свой набор")
	_preset.item_selected.connect(_use_preset)
	_settings.add_child(_preset)
	_mix.text = "Смешивать виды"
	_mix.tooltip_text = "Сними галочку, чтобы выбрать только один вид."
	_mix.focus_mode = Control.FOCUS_NONE
	_mix.toggled.connect(_toggle_mix)
	_settings.add_child(_mix)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("v_separation", 2)
	_settings.add_child(grid)
	for id: String in TITLES:
		var item: Dictionary = editor.doc.catalog.entry(id)
		if item.is_empty(): continue
		var button := Style.button(TITLES[id], "Все варианты пальм" if id == "palm" else item.name)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.pressed.connect(_pick.bind(id))
		grid.add_child(button)
		_species[id] = button
	_settings.add_child(Style.rule())
	_spin(_settings, "spacing", "Шаг, м", Plantings.MIN_STEP, 48, .25, 6)
	_spin(_settings, "scale", "Размер, %", 25, 200, 5, 100)
	_spin(_settings, "variation", "Разброс, ±%", 0, 50, 1, 18)
	_spin(_settings, "seed", "Зерно", 0, 2147483647, 1, 42)
	_options.seed.tooltip_text = "Одно зерно повторяет состав, размер и поворот растений на том же месте."
	box.add_child(Style.rule())
	box.add_child(Style.label("Мазки озеленения", 12, Style.QUIET))
	_history.fit_to_longest_item = false
	_history.clip_text = true
	box.add_child(_history)
	_remove.pressed.connect(_remove_row)
	box.add_child(_remove)
	_editor.doc.changed.connect(_sync)
	_use_preset(0, false)
	_sync()


func _spin(parent: Control, id: String, title: String, low: float, high: float, step: float, value: float) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	line.add_child(Style.label(title))
	line.add_child(Style.spacer())
	var spin := SpinBox.new()
	spin.max_value = high
	spin.min_value = low
	spin.step = step
	spin.value = value
	spin.custom_minimum_size.x = 116
	spin.value_changed.connect(_invalidate.unbind(1))
	line.add_child(spin)
	_options[id] = spin


func _use_preset(index: int, activate := true) -> void:
	if index >= PRESETS.size(): return
	var preset: Array = PRESETS[index]
	for id: String in _species:
		_species[id].set_pressed_no_signal(id in preset[4])
	_mix.set_pressed_no_signal(_selected().size() > 1)
	_options.radius.value = preset[2]
	_options.spacing.value = preset[3]
	_choose(preset[1], activate)


func _choose(id: String, activate := true) -> void:
	cancel()
	_mode = id
	_settings.visible = id != "erase"
	_options.radius.get_parent().visible = id != "row"
	for key: String in _buttons: _buttons[key].set_pressed_no_signal(id == key)
	if activate:
		if not visible: _editor.command("plantings")
		_editor.notice(hint())
	_invalidate()


func _selected() -> Array:
	return _species.keys().filter(func(id: String) -> bool: return _species[id].button_pressed)


func _toggle_mix(enabled: bool) -> void:
	if not enabled: _pick(_selected()[0])


func _pick(id: String) -> void:
	if not _mix.button_pressed:
		for key: String in _species: _species[key].set_pressed_no_signal(id == key)
	elif _selected().is_empty():
		_species[id].set_pressed_no_signal(true)
	_preset.select(PRESETS.size())
	if not visible: _editor.command("plantings")
	_invalidate()


func _sync() -> void:
	var layer: Plantings = _editor.doc._planting_node
	if not layer or _history_revision == _editor.doc.planting_revision or not layer.owns_brush(_site):
		_site = null
	cancel()
	_invalidate()
	if _history_revision == _editor.doc.planting_revision:
		return
	_history_revision = _editor.doc.planting_revision
	_history.clear()
	var rows: Array = _editor.doc.plantings
	for i in range(rows.size() - 1, -1, -1):
		var row: Dictionary = rows[i]
		var key: String = "erase" if row.get("erase", false) else row.get("pattern", "scatter")
		var p: Array = row.points[0]
		_history.add_item("%d  ·  %s  (%d, %d)" % [i + 1, MODES[key], p[0], p[1]], i)
	_history.disabled = rows.is_empty()
	_remove.disabled = rows.is_empty()
	if rows.is_empty(): _history.add_item("Нет мазков")


func _remove_row() -> void:
	var rows: Array = _editor.doc.plantings.duplicate()
	var index := _history.get_selected_id()
	if index < 0 or index >= rows.size(): return
	rows.remove_at(index)
	_editor.doc.replace_layer("plantings", rows)


func set_active(value: bool) -> void:
	if not value:
		cancel()
		leave()
		_site = null
	visible = value


func hint() -> String:
	if _mode == "erase": return "ЛКМ — стереть посадки кисти. Отдельно поставленные модели сохранятся."
	if _mode == "row": return "Веди с зажатой ЛКМ вдоль аллеи. Шаг задаёт расстояние между растениями."
	return "ЛКМ — посадить. Веди кисть для непрерывного мазка. Esc — отменить мазок."


func dragging() -> bool:
	return not _points.is_empty()


func cancel() -> bool:
	if not dragging(): return false
	_points.clear()
	_invalidate()
	return true


func leave() -> void:
	_cursor = Vector3.INF
	_invalidate()


func _invalidate() -> void:
	_preview.clear()
	_too_dense = false
	_last_preview = 0
	queue_redraw()


func _pair() -> Array:
	return [snappedf(_cursor.x, .01), snappedf(_cursor.z, .01)]


func _stroke() -> Dictionary:
	var points := _points if dragging() else [_pair()]
	var radius: float = _options.radius.value
	if _mode == "erase": return {"erase": true, "points": points, "radius": radius}
	return {"pattern": _mode, "points": points, "species": _selected(), "radius": radius,
			"spacing": _options.spacing.value, "scale": _options.scale.value * .01,
			"variation": _options.variation.value * .01, "seed": int(_options.seed.value)}


func _show_preview() -> void:
	var row := _stroke()
	_too_dense = not Plantings.validate(row)
	_preview.clear()
	if not _too_dense:
		if not _site:
			var layer: Plantings = _editor.doc._planting_node
			_site = layer.preview_site(_editor.doc, true) if layer else Plantings.Site.new(_editor.doc)
		_preview = _site.paint(row, false)
	_last_preview = Time.get_ticks_msec()
	_preview_at = _cursor
	queue_redraw()


func hover(pixel: Vector2) -> void:
	var hit: Dictionary = _editor.placement.hit(pixel, 1)
	var p: Vector3 = hit.get("position", Vector3.INF)
	if not p.is_finite() or maxf(absf(p.x), absf(p.z)) > Terrain.LIMIT:
		leave()
		return
	# Clicking the side of a thick trunk with a small eraser should still
	# remove the plant rooted directly under that trunk.
	if _mode == "erase" and hit.collider.has_meta(&"planting_trunks"):
		var body: StaticBody3D = hit.collider
		var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
		if shape: p = shape.global_position
	p.y = _editor.ground.height_at(p.x, p.z)
	if _site:
		var y := _site.height(Vector2(p.x, p.z))
		if is_finite(y): p.y = y
	_cursor = p
	if dragging() and _points.size() < Terrain.MAX_POINTS:
		var step := .35 if _mode == "row" else maxf(.2, _options.radius.value * .12)
		if Vector2(p.x, p.z).distance_to(Terrain._xz(_points[-1])) >= step:
			_points.append(_pair())
	if _last_preview == 0 or (p != _preview_at and Time.get_ticks_msec() - _last_preview >= PREVIEW_INTERVAL):
		_show_preview()
	queue_redraw()


func click(pixel: Vector2, pressed: bool, _twice := false) -> void:
	if pressed:
		hover(pixel)
		if not _cursor.is_finite(): return
		_points = [_pair()]
		_show_preview()
	elif dragging():
		hover(pixel)
		finish()


func finish() -> void:
	if not dragging(): return
	_show_preview()
	var n := _preview.size()
	if _too_dense:
		_editor.notice("Слишком плотный мазок. Увеличь шаг или уменьши радиус и длину.")
	elif n == 0:
		_editor.notice("Под ластиком нет посадок." if _mode == "erase" else "Нет свободного места для посадки.")
	else:
		var rows: Array = _editor.doc.plantings.duplicate()
		rows.append(_stroke())
		if _editor.doc.replace_layer("plantings", rows):
			_editor.notice(("Убрано растений — %d" if _mode == "erase" else "Высажено растений — %d") % n)
		else:
			_editor.notice("Не удалось сохранить посадки.")
	cancel()


func _at(p: Vector2) -> Vector3:
	var y := _site.height(p) if _site else -INF
	if not is_finite(y): y = _editor.ground.height_at(p.x, p.y)
	return Vector3(p.x, y, p.y)


func _segment(a: Vector3, b: Vector3, color: Color) -> void:
	if _editor.camera.is_position_behind(a) or _editor.camera.is_position_behind(b): return
	var start: Vector2 = _editor.outline.screen(a)
	var end: Vector2 = _editor.outline.screen(b)
	draw_line(start, end, Color(0, 0, 0, .52), 4, true)
	draw_line(start, end, color, 2, true)


func _draw() -> void:
	if not visible or not _cursor.is_finite(): return
	var tint := Color("#ffa48b") if _mode == "erase" or _too_dense else Style.ACCENT
	var center := Vector2(_cursor.x, _cursor.z)
	var radius: float = .35 if _mode == "row" else _options.radius.value
	var last := _at(center + Vector2(radius, 0))
	for i in range(1, 49):
		var p := _at(center + Vector2.from_angle(i * TAU / 48) * radius)
		_segment(last, p, tint)
		last = p
	for i in range(1, _points.size()):
		_segment(_at(Terrain._xz(_points[i - 1])), _at(Terrain._xz(_points[i])), tint)
	for plant in _preview:
		if _editor.camera.is_position_behind(plant.position): continue
		var dot: Vector2 = _editor.outline.screen(plant.position)
		draw_circle(dot, 3.8, Color("#162127"))
		draw_circle(dot, 2.5, tint)
	if _editor.camera.is_position_behind(_cursor): return
	var pixel: Vector2 = _editor.outline.screen(_cursor)
	draw_circle(pixel, 4, tint)
	var label := "Шаг %.2f м" % _options.spacing.value if _mode == "row" else "R %.1f м" % radius
	label += "  ·  " + ("Увеличь шаг" if _too_dense else "%d раст." % _preview.size())
	var font := get_theme_default_font()
	var at := pixel + Vector2(12, -9)
	draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#152123"))
	draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
