extends Control

## Independent of the optional driving instruments and action hints. A stop
## sign can sit several metres behind the actual doors on a wide pavement.
const S := preload("res://scripts/game/session/style.gd")
var _host: Node
var _title: Label
var _status: Label
var _help: Label
var _marker: Label
var waiting_at := Vector3.INF


func _init(session: Node) -> void:
	_host = session
	name = "Baylink"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := S.panel(self, Color("#18130ff2"), 15, 9, 6, Color("#ffe4bf61"))
	panel.set_anchors_preset(PRESET_CENTER_TOP)
	panel.offset_left = -219
	panel.offset_right = 219
	panel.offset_top = 23
	var stack := S.column(panel, 4)
	var row := S.row(stack, 12)
	_title = S.label(row, "", 17, S.PAPER, true)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_help = S.label(row, "", 15, S.SUN, true)
	_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status = S.label(stack, "", 15, S.SALT)
	_marker = S.label(self, "Посадка", 16, S.INK, true)
	_marker.add_theme_stylebox_override("normal", S.box(S.SUN, 4, S.CLEAR, 9, 4))
	for control: Control in find_children("*", "Control", true, false):
		control.mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)


func present(destination: String, status: String, waiting: bool) -> void:
	_title.text = "Baylink   →   " + destination
	_status.text = status
	_help.text = "E   Отменить" if waiting else "V   Вид"
	set_process(true)


func clear() -> void:
	waiting_at = Vector3.INF
	set_process(false)
	hide()


func _process(_delta: float) -> void:
	visible = _host.player.enabled and not get_tree().paused
	if not visible:
		return
	var camera: Camera3D = _host.player.camera
	_marker.visible = waiting_at.is_finite() and not camera.is_position_behind(waiting_at)
	if _marker.visible:
		var point := camera.unproject_position(waiting_at + Vector3.UP * .38)
		var at := get_global_transform_with_canvas().affine_inverse() * point
		_marker.position = (at - _marker.size * .5).clamp(Vector2(24, 110), size - _marker.size - Vector2(24, 96)).round()
