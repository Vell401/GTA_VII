extends Control

## Project into Overlay's scaled canvas, not into unscaled window pixels.
const S := preload("res://scripts/game/session/style.gd")
const ALARM := Color("#ffa388")

var marker: PanelContainer
var reply: PanelContainer
var speaker := ""
var _hint: Label
var _more: Label
var _cap: Label
var _bar := ColorRect.new()
var _name: Label
var _message: Label
var _time := 0.0
var _reply_id := ""


func _init() -> void:
	name = "InteractionPrompt"
	mouse_filter = MOUSE_FILTER_IGNORE
	marker = S.panel(self, Color("#18130ff2"), 9, 7, 5, Color("#ffe4bf73"))
	var row := S.row(marker, 9)
	_cap = S.label(row, "E", 16, S.INK, true)
	_cap.add_theme_stylebox_override("normal", S.box(S.SUN, 3))
	_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cap.custom_minimum_size = Vector2(26, 26)
	_cap.size_flags_vertical = SIZE_SHRINK_CENTER
	var caption := S.column(row, 0)
	_hint = S.label(caption, "", 16, S.PAPER, true)
	_more = S.label(caption, "", 13, S.SALT)
	_bar.color = S.SUN
	add_child(_bar)
	reply = S.panel(self, Color("#18130ff2"), 15, 10, 5, Color("#ffe4bf73"))
	reply.minimum_size_changed.connect(reply.reset_size)
	var body := S.column(reply, 2)
	_name = S.label(body, "", 15, S.SUN, true)
	_message = S.label(body, "", 17)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for control: Control in find_children("*", "Control", true, false):
		control.mouse_filter = MOUSE_FILTER_IGNORE
	clear()


func clear() -> void:
	speaker = ""
	_reply_id = ""
	_time = 0
	marker.hide()
	_bar.hide()
	reply.hide()


func answer(result: Dictionary, target: Dictionary) -> void:
	var message: String = result.get("message", "")
	if message.is_empty():
		return
	speaker = target.id if result.get("speaker", false) else ""
	_reply_id = target.id
	_name.text = result.get("title", target.title)
	_name.add_theme_color_override("font_color", S.SUN if result.get("ok", true) else ALARM)
	var face := _message.get_theme_font("font")
	var width := 176.0
	for line in message.split("\n"):
		width = maxf(width, face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 4)
	_message.custom_minimum_size.x = minf(428, ceilf(width))
	# Resolve width before shaping a hidden label. Otherwise the very first
	# reply can be measured at zero width, with a line for every glyph.
	_message.size.x = _message.custom_minimum_size.x
	_message.text = message
	_time = clampf(message.length() * .052, 3.2, 8.0)
	reply.modulate.a = 1.0
	reply.show()
	reply.reset_size()


func _place(card: PanelContainer, at: Vector2, gap: float) -> void:
	var corner := at - Vector2(card.size.x / 2, gap + card.size.y)
	if corner.y < 18:
		corner.y = at.y + gap
	corner = corner.clamp(Vector2(18, 18), size - card.size - Vector2(18, 85))
	if corner.x < 268 and corner.y + card.size.y > size.y - 206:
		corner.y = size.y - 206 - card.size.y
	if corner.x < 318 and corner.y < 176:
		corner.x = 318
	card.position = corner.round()


func track(camera: Camera3D, target: Dictionary, progress: float, help: bool, delta: float) -> void:
	var project := get_global_transform_with_canvas().affine_inverse()
	if reply.visible:
		_time -= delta
		if _time <= 0 or (not speaker.is_empty() and target.get("id") != speaker):
			reply.hide()
			speaker = ""
		elif speaker.is_empty():
			reply.position = Vector2((size.x - reply.size.x) / 2, size.y - 94 - reply.size.y).round()
		else:
			_place(reply, project * camera.unproject_position(target.point), 72)
		reply.modulate.a = smoothstep(0, .28, _time)
	if target.is_empty() or is_instance_valid(target.get("custom_prompt")) or \
			(progress <= 0 and ((reply.visible and target.id == _reply_id)
			or not target.get("brief", true))):
		marker.hide()
		_bar.hide()
		return
	var at := size * Vector2(.5, .90) if target.get("screen_pin", false) else project * camera.unproject_position(target.point)
	if not Rect2(Vector2.ZERO, size).has_point(at):
		marker.hide()
		_bar.hide()
		return
	var hint: String = target.hint
	var more := "%s    ·    Удерживайте E для выбора" % target.title
	var driving: bool = target.get("driving", false)
	if driving:
		help = true
		more = target.get("driver_help", "Удерживайте E для выбора")
	if hint != _hint.text or _more.text != more or _more.visible != help:
		_hint.text = hint
		_more.text = more
		_more.visible = help
		marker.reset_size()
	marker.show()
	# Leave a gap above the separate F exit prompt on the 720p canvas.
	_place(marker, at, 56 if driving else 48)
	# A reply to a previous target can still be visible as the player
	# approaches a lower sign, a bench or a new vehicle.
	if reply.visible and marker.get_rect().grow(8).intersects(reply.get_rect()):
		marker.position.y = maxf(18, reply.position.y - marker.size.y - 8)
	_bar.visible = progress > 0
	if _bar.visible:
		_bar.position = marker.position + Vector2(3, marker.size.y - 3)
		_bar.size = Vector2((marker.size.x - 6) * progress, 2)
