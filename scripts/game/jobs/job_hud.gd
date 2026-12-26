extends Control

## The navigation line and off-screen direction live on the minimap.
## This overlay only marks a visible screen location and the next action.
const S := preload("res://scripts/game/session/style.gd")
const ALARM := Color("#ff9374")
const SEARCH := Color("#8acfff")
const FLASH_TIME := 4.6


class Card extends PanelContainer:
	var heading: Label
	var action: Label
	var key: Label
	var journal: HBoxContainer
	var row: HBoxContainer
	var bar := ProgressBar.new()
	var fill := S.box(S.SUN, 2)
	var background := S.box(Color("#161310df"), 5, S.CLEAR, 13, 9)

	func _init() -> void:
		background.border_width_left = 3
		background.shadow_size = 3
		background.shadow_color = Color("#07050448")
		add_theme_stylebox_override("panel", background)
		var stack := S.column(self, 5)
		var first := S.row(stack, 6)
		heading = S.label(first, "", 16, S.SUN, true)
		heading.size_flags_horizontal = SIZE_EXPAND_FILL
		heading.clip_text = true
		heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		journal = S.row(first, 6)
		_keycap(journal, "J")
		var hint := S.label(journal, "Журнал", 14, S.SALT)
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row = S.row(stack, 8)
		key = _keycap(row, "Q")
		action = S.label(row, "", 15)
		action.size_flags_horizontal = SIZE_EXPAND_FILL
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		action.max_lines_visible = 3
		action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.size_flags_vertical = SIZE_SHRINK_BEGIN
		stack.add_child(bar)
		bar.custom_minimum_size.y = 4
		bar.max_value = 1.0
		bar.step = .001
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", S.box(Color("#524840"), 2))
		bar.add_theme_stylebox_override("fill", fill)
		hide()

	func _keycap(parent: Control, glyph: String) -> Label:
		var cap := S.label(parent, glyph, 13, S.PAPER)
		cap.add_theme_stylebox_override("normal", S.box(Color("#130e0950"), 3, S.LINE))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.custom_minimum_size = Vector2(22, 21)
		cap.size_flags_vertical = SIZE_SHRINK_CENTER
		return cap

	func present(title: String, text: String, tone: Color, interact := false, book := false, progress := -1.0) -> void:
		if heading.text != title:
			heading.text = title
		if action.text != text:
			action.text = text
		if background.border_color != tone:
			background.border_color = tone
			heading.add_theme_color_override("font_color", tone)
			fill.bg_color = tone
		journal.visible = book
		row.visible = not text.is_empty()
		key.visible = interact
		bar.visible = progress >= 0
		if bar.visible:
			bar.value = clampf(progress, 0, 1)


var _camera: Camera3D
var _stack := S.column(self, 7)
var _job := Card.new()
var _flash := Card.new()
var _left := 0.0
var _available := false
var _urgent := false
var _witness := false
var _target := Vector3.INF
var _pin := Vector2.INF


func _init() -> void:
	name = "JobHUD"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_stack.name = "StoryCards"
	_stack.position = Vector2(26, 24)
	_stack.size = Vector2(286, 254)
	_stack.add_child(_job)
	_stack.add_child(_flash)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func bind(camera: Camera3D) -> void:
	_camera = camera
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Leave room for the district sign if the HUD shows one.
	var layer := get_canvas_layer_node()
	var district := layer.get("_place") as Label if layer else null
	if district and district.is_visible_in_tree():
		_stack.position.y = 80


func update_job(state: Dictionary, can_interact: bool, driving: bool, near_base: bool, patrol: Dictionary) -> void:
	var stage: String = state.get("stage", "")
	var distance: float = state.get("distance", INF)
	var near := can_interact or distance <= 8.0
	var tracked: bool = state.get("tracked", false)
	_available = true
	_urgent = stage == "pursuit" or near
	_target = Vector3.INF
	_witness = false
	# A fast arrival or the witness call supersedes the last instruction.
	# Keep payment notices when the next job starts at this same shop.
	if _left > 0.0 and (stage == "pursuit" or (near and _flash.heading.text == state.get("caption"))):
		_left = 0.0
		_flash.hide()
	if stage == "pursuit":
		var phase: String = patrol.get("phase", "warning")
		var color := S.SUN
		if phase == "search":
			color = SEARCH
		elif phase in ["chase", "danger"]:
			color = ALARM
		_job.present(patrol.get("title", "Розыск"), patrol.get("text", state.get("text", "")),
				color, false, false, clampf(patrol.get("progress", 0.0), 0, 1))
		if phase == "warning":
			_witness = true
			_target = state.get("witness", Vector3.INF)
	elif stage == "task" or (stage == "offer" and (near or tracked)):
		var prompt: String = state.action
		var title: String = state.caption if stage == "task" else state.title
		if driving and near:
			prompt = "Выйди из машины"
		elif stage == "offer" and state.id == "side_b" and near_base and not can_interact:
			prompt = "Подойди к двери снаружи"
		elif stage == "offer" and not can_interact:
			prompt = "Подойди к автодому" if state.id == "side_b" else "Подойди к Side B Records"
		_job.present(title, prompt, S.SUN, can_interact and not driving, true)
		_target = state.at
	elif near_base:
		_job.present("Семейный сейф", "", S.SUN, false, true)
	else:
		_available = false
	_sync()


func flash(title: String, message: String, good := true) -> void:
	_left = FLASH_TIME
	_flash.present(title, message, S.SUN if good else ALARM)
	_flash.modulate.a = 1.0
	_flash.show()
	_sync()


func _sync() -> void:
	_job.visible = _available and (_urgent or _left <= 0.0)
	set_process(_left > 0.0 or _target.is_finite())
	if not _target.is_finite() and _pin.is_finite():
		_pin = Vector2.INF
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _left > 0.0:
		_left = maxf(0.0, _left - delta)
		_flash.modulate.a = smoothstep(0, .35, _left)
		if _left == 0.0:
			_flash.hide()
			_sync()
	var screen := _project()
	if screen != _pin:
		_pin = screen
		queue_redraw()


func _project() -> Vector2:
	if not _target.is_finite() or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return Vector2.INF
	var top := _target + Vector3.UP * 2.28
	if _camera.is_position_behind(top):
		return Vector2.INF
	# Camera uses viewport pixels. Invert the full CanvasLayer transform,
	# including Overlay's scale on 1440p displays and non-16:9 windows.
	var p := get_global_transform_with_canvas().affine_inverse() * _camera.unproject_position(top)
	if not Rect2(Vector2(18, 18), size - Vector2(36, 104)).has_point(p):
		return Vector2.INF
	if (p.x < 275 and p.y > size.y - 245) or (p.x > size.x - 190 and p.y < 84):
		return Vector2.INF
	for card: Control in [_job, _flash]:
		if card.visible and card.get_rect().grow(18).has_point(p - _stack.position):
			return Vector2.INF
	# Keep the marker above the player's shoulders in a close chase view.
	if absf(p.x - size.x * .5) < 54.0 and p.y > size.y * .55 and not _witness:
		return Vector2.INF
	return p.round()


func _draw() -> void:
	if not _pin.is_finite():
		return
	var edge := PackedVector2Array([_pin + Vector2.UP * 11, _pin + Vector2.RIGHT * 10,
			_pin + Vector2.DOWN * 11, _pin + Vector2.LEFT * 10, _pin + Vector2.UP * 11])
	draw_colored_polygon(edge.slice(0, 4), S.INK)
	draw_polyline(edge, S.INK, 5.0, true)
	draw_polyline(edge, ALARM if _witness else S.SUN, 2.0, true)
	if _witness:
		draw_line(_pin + Vector2.UP * 5, _pin + Vector2.DOWN, S.PAPER, 2.0, true)
		draw_circle(_pin + Vector2.DOWN * 4, 1.2, S.PAPER, true, -1, true)
	else:
		draw_circle(_pin, 3.0, S.SUN, true, -1, true)
