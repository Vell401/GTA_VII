extends SceneTree

## Compare the projected lanes with the route editor's CPU polylines. Run
## with a graphics driver to exercise texelFetch and instancing on both APIs.
const Lines := preload("res://tools/city_editor/route_lines.gd")
const Tool := preload("res://tools/city_editor/routes_tool.gd")
const INK := Color("#93c8ff")
var _camera := Camera3D.new()
var _reference := Control.new()
var _lanes := Lines.new()
var _lines: Array[PackedVector3Array] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Run the route overlay check with a display")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	RenderingServer.set_default_clear_color(Color.BLACK)
	root.add_child(_camera)
	root.add_child(_reference)
	root.add_child(_lanes)
	_reference.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reference.draw.connect(_draw_reference)
	_camera.fov = 52.0
	# Introduce a page boundary inside the first visible line.
	var hidden := PackedVector3Array()
	hidden.resize(1022)
	hidden.fill(Vector3(0, 0, 250))
	_lines.append(hidden)
	for i in 12:
		var x := i * 2.0 - 11.0
		_lines.append(PackedVector3Array([Vector3(x, .1, 12), Vector3(x, .1, 4), Vector3(x, .1, -5),
				Vector3(x * 1.5, .1, -10), Vector3(x * 1.5, .1, -18)]))
	_lines.append(PackedVector3Array([Vector3(-12, 0, 9), Vector3(-3, 0, -1), Vector3(1, 0, -3), Vector3(10, 0, -5)]))
	_lanes.prepare(_lines, Color(INK, .46), true)
	for frame in 12:
		await process_frame
	await _compare("above", Vector3(1, 16, 12), Vector3(0, 0, -3))
	await _compare("crossing", Vector3(0, 1.8, 8), Vector3(0, .1, 1))
	_lanes.clear()
	print("ROUTE_LINES_CHECK ", JSON.stringify({"errors": _errors,
			"renderer": RenderingServer.get_current_rendering_method(), "size": str(root.size)}))
	quit(0 if _errors.is_empty() else 1)


func _compare(label: String, eye: Vector3, focus: Vector3) -> void:
	_camera.position = eye
	_camera.look_at(focus)
	_reference.show()
	_reference.queue_redraw()
	_lanes.hide()
	await RenderingServer.frame_post_draw
	var previous := root.get_texture().get_image()
	_reference.hide()
	_lanes.project(_camera, _reference.size)
	_lanes.show()
	await RenderingServer.frame_post_draw
	var current := root.get_texture().get_image()
	var total := 0.0
	var change := 0.0
	var large := 0
	for y in previous.get_height():
		for x in previous.get_width():
			var blue := previous.get_pixel(x, y).b
			var diff := absf(current.get_pixel(x, y).b - blue)
			total += blue
			change += diff
			large += int(diff > .16)
	# Ignore subpixel AA differences. A missing or rotated row of arrows
	# changes several hundred bright pixels in these two fixed views.
	if total < 1000.0 or change > total * .09 or large > 180:
		_errors.append("%s brightness=%f delta=%f large=%d" % [label, total, change, large])


func _draw_reference() -> void:
	for line in _lines:
		var span := PackedVector2Array()
		for p in line:
			if _camera.is_position_behind(p):
				_draw_span(span)
				span.clear()
			else:
				span.append(_camera.unproject_position(p))
		_draw_span(span)


func _draw_span(span: PackedVector2Array) -> void:
	if span.size() < 2:
		return
	_reference.draw_polyline(span, Color(INK, .46), 1.45, true)
	if span[0].distance_to(span[-1]) > 50.0:
		var i := span.size() / 2
		Tool._arrow(_reference, span[i - 1], span[i], Color(INK, .85), 5.0)
