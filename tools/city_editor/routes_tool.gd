extends Control

## Route drafts live outside the document. Enter commits the whole change as
## one undo step. Separate the static, projected network from the live draft.
const Network := preload("res://scripts/mobility/route_network.gd")
const Plan := preload("res://scripts/mobility/traffic_plan.gd")
const UI := preload("res://tools/city_editor/ui_style.gd")
const TITLES := {"walk": "Пешком", "car": "Автомобиль", "bus": "Автобус", "rail": "Монорельс"}
const UNITS := {"walk": "Пешеходов", "car": "Машин", "bus": "Автобусов", "rail": "Поездов"}
const COLORS := {"walk": Color("#98e5bd"), "car": Color("#93c8ff"),
		"bus": Color("#ffc675"), "rail": Color("#dabaed")}
const WARNING := Color("#ff9082")
const OUTLINE := Color("#121D25")
const CELL := 24.0
const RADIUS := 15.0

var _editor: Variant
var _panel: VBoxContainer
var _net := Network.new()
var _mode := "walk"
var _revision := -1
var _posts: Array = []
var _saved: Array = []
var _resolved: Array[Dictionary] = []
var _edit := -1
var _points: Array = []
var _preview := {}
var _trial := {}
var _cursor := {}
var _last_pixel := Vector2.INF
var _handle := -1
var _original: Array = []
var _map := Control.new()
var _cells := {}
var _spans: Array[PackedVector2Array] = []
var _dirty := true
var _buttons := {}
var _traffic := CheckBox.new()
var _variation := HSlider.new()
var _percent := UI.label("", 12, UI.ACCENT)
var _adjusting := false
var _seed := LineEdit.new()
var _shuffle := UI.button("Перемешать", "Новый вариант движения. Ctrl+Z вернёт предыдущий.")
var _reset := UI.button("Сбросить", "Вернуть вариант %d и разброс 100 %%." % Plan.SEED)
var _random := RandomNumberGenerator.new()
var _show_network := CheckBox.new()
var _list := OptionButton.new()
var _name := LineEdit.new()
var _count := SpinBox.new()
var _loop := CheckBox.new()
var _unit := UI.label("")
var _status := UI.label("")
var _warning := UI.label("", 12, WARNING)
var _remove := UI.button("Удалить", "Удалить выбранный маршрут")
var _frame := UI.button("Показать", "Поместить весь маршрут в кадр")
var _back := UI.button("Убрать точку", "Убрать последнюю точку")
var _apply := UI.button("Сохранить", "Записать маршрут в план города  ·  Enter")


func setup(editor: Variant, panel: VBoxContainer) -> void:
	_editor = editor
	_panel = panel
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	hide()
	add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.show_behind_parent = true
	_map.draw.connect(_draw_network)
	resized.connect(_camera_changed)
	_editor.navigation.camera_moved.connect(_camera_changed.unbind(1))
	_editor.doc.changed.connect(_sync)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	_check(box, _traffic, "Автодвижение", "Добавить жителей и транспорт на доступные участки сети")
	_traffic.toggled.connect(func(on: bool) -> void: _editor.doc.set_traffic(on))
	_motion_controls(box)
	box.add_child(UI.rule())
	_check(box, _show_network, "Показывать сеть", "Подсветить доступные пути и направления для текущего вида движения")
	_show_network.button_pressed = true
	_show_network.toggled.connect(func(_value: bool) -> void: _map.queue_redraw())
	_list.fit_to_longest_item = false
	_list.clip_text = true
	_list.focus_mode = Control.FOCUS_NONE
	_list.item_selected.connect(func(index: int) -> void: _choose(index - 1))
	box.add_child(_list)
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_warning)
	var actions := _row(box)
	var new_button := UI.button("Новый", "Начать другой маршрут")
	new_button.pressed.connect(_choose.bind(-1))
	_frame.pressed.connect(_frame_route)
	_remove.pressed.connect(_delete)
	for button: Button in [new_button, _frame, _remove]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
	box.add_child(UI.rule())
	for pair: Array in [["walk", "car"], ["bus", "rail"]]:
		var line := _row(box)
		for mode: String in pair:
			var b := UI.button(TITLES[mode])
			b.toggle_mode = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_color_override("font_pressed_color", COLORS[mode])
			b.pressed.connect(_set_mode.bind(mode))
			line.add_child(b)
			_buttons[mode] = b
	_name.placeholder_text = "Название маршрута"
	_name.clear_button_enabled = true
	_name.text_submitted.connect(finish.unbind(1))
	box.add_child(_name)
	var amount := _row(box)
	amount.add_child(_unit)
	amount.add_child(UI.spacer())
	_count.min_value = 1
	_count.max_value = 64
	_count.custom_minimum_size.x = 82
	amount.add_child(_count)
	_check(box, _loop, "Замкнуть маршрут", "Построить обратный участок до первой точки по сети")
	_loop.toggled.connect(_update_preview.unbind(1))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	var edit := _row(box)
	_back.pressed.connect(_pop)
	_apply.pressed.connect(finish)
	_apply.add_theme_color_override("font_color", UI.ACCENT)
	for b: Button in [_back, _apply]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.add_child(b)
	var help := UI.label("ЛКМ добавляет точку. Перетащи её для правки. Enter сохраняет маршрут.", 11, UI.QUIET)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(help)
	# Tabs can be restored at launch or revealed when another tab closes.
	# Keep their list current without switching away from the selection tool.
	panel.visibility_changed.connect(_sync)
	_sync()


func _motion_controls(box: VBoxContainer) -> void:
	_random.randomize()
	var spread := _row(box)
	spread.add_child(UI.label("Разброс"))
	_variation.tooltip_text = "Насколько различаются темп и траектории на всех маршрутах, включая твои."
	_variation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_variation.scrollable = false
	_variation.drag_started.connect(func() -> void: _adjusting = true)
	_variation.drag_ended.connect(func(changed: bool) -> void:
		_adjusting = false
		if changed: _vary(_variation.value))
	_variation.value_changed.connect(_vary)
	spread.add_child(_variation)
	_percent.custom_minimum_size.x = 45
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	spread.add_child(_percent)
	var variant := _row(box)
	variant.add_child(UI.label("Вариант"))
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_seed.select_all_on_focus = true
	_seed.tooltip_text = "Введи число от 0 до %d и нажми Enter, чтобы повторить вариант движения." % Plan.MAX_SEED
	_seed.text_submitted.connect(_seed.release_focus.unbind(1))
	_seed.focus_exited.connect(_enter_seed)
	variant.add_child(_seed)
	var actions := _row(box)
	_shuffle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shuffle.add_theme_color_override("font_color", UI.ACCENT)
	_shuffle.pressed.connect(_randomize)
	_reset.pressed.connect(_restore)
	actions.add_child(_shuffle)
	actions.add_child(_reset)


func _vary(value: float) -> void:
	_percent.text = "%d %%" % value
	if not _adjusting:
		_editor.doc.set_traffic_options(_editor.doc.traffic_seed, value / 100.0)


func _enter_seed() -> void:
	var input := _seed.text.strip_edges()
	if input.length() > 10 or not input.is_valid_int() or not (
			_editor.doc.set_traffic_options(input.to_int(), _editor.doc.traffic_variation)):
		_editor.notice("Введи целый номер варианта от 0 до %d." % Plan.MAX_SEED)
	_seed.text = str(_editor.doc.traffic_seed)


func _randomize() -> void:
	var value := _random.randi_range(0, Plan.MAX_SEED - 1)
	if value >= _editor.doc.traffic_seed:
		value += 1
	_editor.doc.set_traffic_options(value, _editor.doc.traffic_variation)
	_seed.release_focus()


func _restore() -> void:
	_editor.doc.set_traffic_options(Plan.SEED, Plan.VARIATION)
	_seed.release_focus()


static func _row(parent: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	parent.add_child(line)
	return line


static func _check(box: Control, button: CheckBox, title: String, tip: String) -> void:
	button.text = title
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	box.add_child(button)


func set_active(on: bool) -> void:
	if on == visible:
		return
	visible = on
	if on:
		_sync()
		_choose(-1)
	else:
		_handle = -1
		_cursor.clear()
		_cells.clear()
		_choose(-1, false)


func _sync() -> void:
	if not visible and not _panel.is_visible_in_tree():
		return
	var doc: Variant = _editor.doc
	_traffic.set_pressed_no_signal(doc.presentation.get("traffic", false))
	_seed.text = str(doc.traffic_seed)
	_variation.set_value_no_signal(doc.traffic_variation * 100.0)
	_percent.text = "%d %%" % _variation.value
	_reset.disabled = doc.traffic_seed == Plan.SEED and doc.traffic_variation == Plan.VARIATION
	var posts := []
	for item: Dictionary in doc.objects:
		if item.id == "juniper_stop_post":
			posts.append(item.pose.origin)
	var rebuild: bool = _revision != doc.road_revision or posts != _posts
	if rebuild:
		_revision = doc.road_revision
		_posts = posts
		_net.build(doc.layout, doc.objects)
		_camera_changed()
	var changed: bool = _saved != doc.routes
	if not rebuild and not changed and _list.item_count > 0:
		return
	_saved = doc.routes.duplicate(true)
	_resolved.clear()
	_list.clear()
	_list.add_item("Новый маршрут")
	var failed := 0
	for row: Dictionary in _saved:
		var route := _net.resolve(row)
		_resolved.append(route)
		var title: String = row.get("name", TITLES[row.mode])
		if not route.ok:
			failed += 1
			title = "!  " + title
		_list.add_item(title)
		_list.get_popup().set_item_tooltip(_list.item_count - 1, title if route.ok else route.error)
	_warning.visible = failed > 0
	_warning.text = "Разрывы на маршрутах (%d). Выбери строку со знаком ! для правки." % failed
	if changed or not visible:
		_choose(-1, false)
	else:
		_list.select(_edit + 1)
		_update_preview()
	_map.queue_redraw()


func _choose(index: int, activate := true) -> void:
	if activate and not visible:
		_editor.command("routes")
	_edit = index
	_list.select(index + 1)
	_handle = -1
	var row: Dictionary = _saved[index] if index >= 0 else {}
	_points = row.get("points", []).duplicate(true)
	_name.text = row.get("name", "")
	_count.value = row.get("count", 1)
	_loop.set_pressed_no_signal(row.get("loop", false))
	_remove.disabled = index < 0
	_set_mode(row.get("mode", _mode), activate)


func _set_mode(mode: String, activate := true) -> void:
	if activate and not visible:
		_editor.command("routes")
	_mode = mode
	for key: String in _buttons:
		_buttons[key].set_pressed_no_signal(key == mode)
	_unit.text = UNITS[mode]
	_cursor = {}
	_handle = -1
	_camera_changed()
	_update_preview()
	if activate: _editor.notice(hint())


func _row_data(points: Array, loop: bool) -> Dictionary:
	var row: Dictionary = _saved[_edit].duplicate() if _edit >= 0 else {}
	row.mode = _mode
	row.name = _name.text.strip_edges()
	if row.name.is_empty():
		row.name = "%s %d" % [TITLES[_mode], _saved.size() + 1 if _edit < 0 else _edit + 1]
	row.points = points
	row.count = int(_count.value)
	row.loop = loop
	return row


func _update_preview() -> void:
	_trial = {}
	_preview = _net.resolve(_row_data(_points, _loop.button_pressed)) if _points.size() >= 2 else {}
	_apply.disabled = not _preview.get("ok", false)
	_frame.disabled = _points.is_empty()
	_back.disabled = _points.is_empty()
	_feedback()


func _feedback() -> void:
	var current := _trial if not _trial.is_empty() else _preview
	var warning: bool = not current.get("ok", true)
	var text := ""
	if warning:
		text = current.error
	elif _net.lines(_mode).is_empty():
		text = "Для этого вида движения нет подходящих секций."
	elif not current.is_empty():
		text = "%d точ.  ·  %.0f м" % [_points.size(), current.length]
		if current.stops.size() > 0:
			text += "  ·  ост. %d" % current.stops.size()
	else:
		text = "Выбери начало пути" if _points.is_empty() else "Выбери следующую точку"
		if _mode in ["bus", "rail"]:
			text += ". Точки задают остановки"
	if not _cursor.is_empty():
		text += "  ·  Y %.1f м" % _cursor.point.y
	_status.text = text
	_status.add_theme_color_override("font_color", WARNING if warning else COLORS[_mode])
	queue_redraw()


func _delete() -> void:
	if _edit < 0:
		return
	var rows := _saved.duplicate()
	rows.remove_at(_edit)
	_editor.doc.replace_layer("routes", rows)


func _frame_route() -> void:
	if _points.is_empty():
		return
	var bounds := AABB(_position(_points[0]), Vector3.ZERO)
	for at: Array in _points:
		bounds = bounds.expand(_position(at))
	for point: Vector3 in _preview.get("points", []):
		bounds = bounds.expand(point)
	_editor.navigation.frame(bounds.get_center(), maxf(12, bounds.size.length() * 1.2))


func finish() -> void:
	if _apply.disabled:
		_editor.notice(_status.text)
		return
	if _count.get_line_edit().has_focus():
		_count.apply()
	var rows := _saved.duplicate()
	var draft := _row_data(_points.duplicate(true), _loop.button_pressed)
	if _edit < 0:
		rows.append(draft)
	else:
		rows[_edit] = draft
	if _editor.doc.replace_layer("routes", rows):
		_choose(-1)
		_editor.notice("Сохранён маршрут «%s»" % draft.name)


func _pop() -> void:
	if not _points.is_empty():
		_points.pop_back()
		_cursor = {}
		_update_preview()


func cancel() -> bool:
	if _handle >= 0:
		_points[_handle] = _original
		_handle = -1
		_update_preview()
	elif _edit >= 0:
		_choose(-1)
	elif not _points.is_empty():
		_pop()
	else:
		return false
	return true


func hint() -> String:
	if _edit >= 0:
		return "Перетащи точку или добавь новую. Enter — сохранить, Esc — отменить правку."
	return "ЛКМ — точка маршрута, Enter — сохранить, Esc — убрать точку."


func dragging() -> bool:
	return _handle >= 0


func leave() -> void:
	_cursor = {}
	_trial = {}
	_feedback()


func _camera_changed() -> void:
	_dirty = true
	_last_pixel = Vector2.INF
	if visible:
		_map.queue_redraw()
		queue_redraw()


func _screen(p: Vector3) -> Vector2:
	if _editor.camera.is_position_behind(p):
		return Vector2.INF
	return _editor.outline.screen(p)


func _position(at: Array) -> Vector3:
	if at.size() == 3:
		return Vector3(at[0], at[1], at[2])
	var point := Vector3(at[0], 0, at[1])
	return _net.snap(_mode, point, 10.0, true).get("point", point)


func _pick(pixel: Vector2) -> Dictionary:
	if _dirty:
		_project()
	var cell := Vector2i((pixel / CELL).floor())
	var best := RADIUS * RADIUS
	var point := Vector3.INF
	var lines := _net.lines(_mode)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for candidate: Vector4 in _cells.get(cell + Vector2i(x, y), []):
				var current := Vector2(candidate.x, candidate.y)
				var distance := pixel.distance_squared_to(current)
				if distance * .001 >= best: continue
				var line := lines[int(candidate.z)]
				var index := int(candidate.w)
				# At an intersection a turn can have much denser samples than the
				# through lane. Pick the closest projected line, then its nearest node.
				var cost := distance
				for adjacent: int in [index - 1, index + 1]:
					if adjacent < 0 or adjacent >= line.size(): continue
					var other := _screen(line[adjacent])
					if not other.is_finite(): continue
					var nearest := Geometry2D.get_closest_point_to_segment(pixel, current, other)
					cost = minf(cost, pixel.distance_squared_to(nearest))
				cost += distance * .001
				if cost < best:
					best = cost
					point = line[index]
	if point.is_finite():
		return _net.snap(_mode, point, .1)
	# At street scale adjacent samples can be several dozen pixels apart.
	var hit: Dictionary = _editor.placement.hit(pixel, 1)
	return {} if hit.is_empty() else _net.snap(_mode, hit.position, 2.5)


func hover(pixel: Vector2) -> void:
	if pixel == _last_pixel and not _cursor.is_empty(): return
	_last_pixel = pixel
	var current := _pick(pixel)
	if _cursor.get("id", -1) == current.get("id", -1):
		return
	_cursor = current
	_trial = {}
	if not _cursor.is_empty():
		if _handle >= 0:
			_points[_handle] = _cursor.at
			_update_preview()
			return
		if not _points.is_empty() and _cursor.at not in _points:
			_trial = _net.resolve(_row_data(_points + [_cursor.at], false))
	_feedback()


func click(pixel: Vector2, pressed: bool, twice: bool) -> void:
	if not pressed:
		if _handle >= 0:
			hover(pixel)
			_handle = -1
			_update_preview()
		return
	if twice and _points.size() >= 2:
		finish()
		return
	for i in _points.size():
		if pixel.distance_to(_screen(_position(_points[i]))) <= 9:
			_handle = i
			_original = _points[i]
			_cursor = {}
			_trial = {}
			return
	hover(pixel)
	if _cursor.is_empty():
		_editor.notice("Укажи точку на линии движения.")
	elif not _trial.get("ok", true):
		_editor.notice(_trial.error)
	elif _points.is_empty() or _points[-1] != _cursor.at:
		_points.append(_cursor.at)
		_update_preview()


func _project() -> void:
	# Index visible samples in screen space only when the view changes. The
	# picker checks nine bins, even on a large plan with several elevations.
	_dirty = false
	_cells.clear()
	_spans.clear()
	var canvas := Rect2(Vector2.ZERO, size).grow(CELL)
	var lines := _net.lines(_mode)
	for line_id in lines.size():
		var line := lines[line_id]
		var span := PackedVector2Array()
		for i in line.size():
			var pixel := _screen(line[i])
			if not pixel.is_finite():
				if span.size() > 1:
					_spans.append(span)
				span = PackedVector2Array()
				continue
			span.append(pixel)
			if not canvas.has_point(pixel):
				continue
			var key := Vector2i((pixel / CELL).floor())
			if not _cells.has(key):
				_cells[key] = PackedVector4Array()
			_cells[key].append(Vector4(pixel.x, pixel.y, line_id, i))
		if span.size() > 1:
			_spans.append(span)


static func _arrow(layer: Control, a: Vector2, b: Vector2, color: Color, scale: float) -> void:
	var along := a.direction_to(b) * scale
	var side := along.orthogonal() * .63
	var mid := a.lerp(b, .5)
	layer.draw_polyline([mid - along + side, mid, mid - along - side], color, 1.8, true)


func _draw_network() -> void:
	if not visible:
		return
	if _dirty:
		_project()
	if _show_network.button_pressed:
		var color: Color = COLORS[_mode]
		for span in _spans:
			_map.draw_polyline(span, Color(color, .46), 1.45, true)
			if _mode != "walk" and span[0].distance_to(span[-1]) > 50:
				var i := span.size() / 2
				_arrow(_map, span[i - 1], span[i], Color(color, .85), 5.0)
		for stop in _net.stations(_mode):
			var p := _screen(stop)
			if p.is_finite():
				_map.draw_circle(p, 5, OUTLINE, true, -1, true)
				_map.draw_circle(p, 3.5, color, false, 1.8, true)
	for i in _resolved.size():
		if i == _edit:
			continue
		var route := _resolved[i]
		if route.ok:
			_path(_map, route.points, Color(COLORS[route.mode], .77), false)
		else:
			_broken(_map, _saved[i].points, route.error_index)


func _path(layer: Control, path: PackedVector3Array, color: Color, active: bool) -> void:
	var segment := PackedVector2Array()
	var travelled := 0.0
	for p in path:
		var pixel := _screen(p)
		if not pixel.is_finite():
			if segment.size() > 1:
				layer.draw_polyline(segment, color, 3.0 if active else 2.0, true)
			segment = PackedVector2Array()
			continue
		if active and not segment.is_empty():
			travelled += segment[-1].distance_to(pixel)
			if travelled > 78:
				_arrow(layer, segment[-1], pixel, color, 9.0)
				travelled = 0.0
		segment.append(pixel)
	if segment.size() > 1:
		if active:
			layer.draw_polyline(segment, OUTLINE, 5.8, true)
		layer.draw_polyline(segment, color, 3.0 if active else 2.0, true)


func _broken(layer: Control, points: Array, index: int) -> void:
	if index < 0 or index >= points.size():
		return
	var p := _screen(_position(points[index]))
	if not p.is_finite():
		return
	layer.draw_circle(p, 13, WARNING, false, 2.5, true)
	var q := _screen(_position(points[index - 1]))
	if q.is_finite():
		layer.draw_dashed_line(q, p, WARNING, 1.8, 6)


func _draw() -> void:
	if not visible or _editor == null:
		return
	var color: Color = COLORS[_mode]
	if _preview.get("ok", false):
		_path(self, _preview.points, color, true)
	elif not _preview.is_empty():
		_broken(self, _points, _preview.error_index)
	if _trial.get("ok", false):
		_path(self, _trial.points, Color(color, .8), false)
	var font := get_theme_default_font()
	var hovered := _screen(_cursor.point) if not _cursor.is_empty() else Vector2.INF
	for i in _points.size():
		var p := _screen(_position(_points[i]))
		if not p.is_finite():
			continue
		if hovered.distance_squared_to(p) <= 81:
			draw_circle(p, 11, color, false, 1.5, true)
			hovered = Vector2.INF
		var number := str(i + 1)
		var w := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_circle(p, 9, OUTLINE, true, -1, true)
		draw_circle(p, 8, color, false, 1.6, true)
		draw_string(font, p + Vector2(-w * .5, 4), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.TEXT)
	if hovered.is_finite():
		draw_circle(hovered, 6, color if _trial.get("ok", true) else WARNING, true, -1, true)
		draw_circle(hovered, 6.5, OUTLINE, false, 1.4, true)
