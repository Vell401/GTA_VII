extends SceneTree

const Picker := preload("res://tools/city_editor/route_picker.gd")
var _picker := Picker.new()
var _camera := Camera3D.new()
var _size := Vector2(1920, 1080)
var _lines: Array[PackedVector3Array] = []
var _cells := {}
var _rng := RandomNumberGenerator.new()
var _checks := 0
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.size = Vector2i(_size)
	root.add_child(view)
	view.add_child(_camera)
	_camera.set_orthogonal(1080.0, 0.1, 28000.0)
	_examples()
	_rng.seed = 18791
	_network()
	_compare("orthogonal")
	_camera.set_perspective(52.0, 0.05, 28000.0)
	_compare("perspective")
	_camera.look_at_from_position(Vector3(346, 100, 106), Vector3(130, 23, -100))
	_compare("orbit")
	view.size = Vector2i(1280, 720)
	_size = Vector2(903.25, 641.5)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.look_at_from_position(Vector3(0, 3900, 1000), Vector3(0, 0, -200))
	_compare("overview")
	_camera.h_offset = 2.5
	_camera.v_offset = -1.3
	_camera.set_frustum(0.25, Vector2(0.025, -0.02), 0.1, 28000.0)
	_compare("off center")
	view.free()
	print("ROUTE_PICKER_CHECK ", JSON.stringify({"checks": _checks, "errors": _errors}))
	quit(0 if _errors.is_empty() else 1)


func _examples() -> void:
	var center := _size * 0.5
	_expect("empty", center, Vector3.INF)
	# Exact ties across cells prefer the left cell, even when its line is
	# later in the graph. Ties inside it prefer the first line.
	_lines.append(PackedVector3Array([Vector3(7.5, 0, -10)]))
	_lines.append(PackedVector3Array([Vector3(-7.5, 0, -20)]))
	_lines.append(PackedVector3Array([Vector3(-7.5, 0, -30)]))
	_picker.clear()
	_expect("seed opposite cell", center + Vector2(7.5, 0), _lines[0][0])
	_expect("cell order", center, _lines[1][0])
	_expect("graph order", center - Vector2(7.5, 0), _lines[1][0])
	_lines.clear()
	var long_link := PackedVector3Array()
	for i in 16:
		long_link.append(Vector3(-23, 0, -10))
	long_link.append(Vector3(110, 0, -10))
	_lines.append(long_link)
	_picker.clear()
	_expect("segment between stretches", center + Vector2(10, 0), long_link[15])
	_expect("beyond adjacent cells", center + Vector2(25, 0), Vector3.INF)
	_lines[0] = PackedVector3Array([Vector3(-23, 0, -10), Vector3(110, 0, 10)])
	_picker.clear()
	_expect("behind camera", center + Vector2(10, 0), Vector3.INF)
	_lines[0] = PackedVector3Array([Vector3(0, 0, -10)])
	_picker.clear()
	_expect("inside penalty-adjusted radius", center + Vector2(14.99, 0), _lines[0][0])
	_expect("outside penalty-adjusted radius", center + Vector2(15, 0), Vector3.INF)


func _network() -> void:
	_lines.clear()
	_lines.append(PackedVector3Array())
	for i in 260:
		var line := PackedVector3Array()
		var p := Vector3(_rng.randf_range(-640, 640), _rng.randf_range(-10, 40), _rng.randf_range(-880, 120))
		for j in (599 if i == 0 else _rng.randi_range(1, 23)):
			line.append(p)
			p += Vector3(_rng.randf_range(-24, 24), _rng.randf_range(-2, 2), _rng.randf_range(-18, 18))
		_lines.append(line)
	_picker.clear()


func _expect(label: String, pixel: Vector2, expected: Vector3) -> void:
	_checks += 1
	var point := _picker.pick(_lines, _camera, _size, pixel)
	if point != expected and _errors.size() < 12:
		_errors.append("%s at %s expected %s got %s" % [label, pixel, expected, point])


func _compare(label: String) -> void:
	_picker.invalidate()
	_project()
	var keys := _cells.keys()
	_expect(label, _size * 0.5, _reference(_size * 0.5))
	for i in 512:
		var pixel := Vector2(_rng.randf(), _rng.randf()) * _size
		if i % 2 == 0 and not keys.is_empty():
			var grid: PackedVector4Array = _cells[keys[_rng.randi_range(0, keys.size() - 1)]]
			var sample := grid[_rng.randi_range(0, grid.size() - 1)]
			pixel = Vector2(sample.x, sample.y) + Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-18, 18))
		if i % 7 == 0:
			pixel.x = snappedf(pixel.x, 24.0)
		var expected := _reference(pixel)
		_expect(label, pixel, expected)
		if i % 64 == 0:
			_expect(label + " repeat", pixel, expected)


## Independent reference. Recreate the original full 24 px screen grid
## and compare the selected sample before station snapping or raycasts.
func _screen(world: Vector3) -> Vector2:
	if _camera.is_position_behind(world):
		return Vector2.INF
	return _camera.unproject_position(world) * _size / _camera.get_viewport().get_visible_rect().size


func _project() -> void:
	_cells.clear()
	var canvas := Rect2(Vector2.ZERO, _size).grow(24.0)
	for id in _lines.size():
		var line := _lines[id]
		for i in line.size():
			var p := _screen(line[i])
			if p.is_finite() and canvas.has_point(p):
				var cell := Vector2i((p / 24.0).floor())
				if not _cells.has(cell):
					_cells[cell] = PackedVector4Array()
				_cells[cell].append(Vector4(p.x, p.y, id, i))


func _reference(pixel: Vector2) -> Vector3:
	var cell := Vector2i((pixel / 24.0).floor())
	var best := 15.0 * 15.0
	var point := Vector3.INF
	for x in range(-1, 2):
		for y in range(-1, 2):
			for candidate: Vector4 in _cells.get(cell + Vector2i(x, y), []):
				var current := Vector2(candidate.x, candidate.y)
				var distance := pixel.distance_squared_to(current)
				if distance * 0.001 >= best:
					continue
				var line := _lines[int(candidate.z)]
				var index := int(candidate.w)
				var cost := distance
				for adjacent: int in [index - 1, index + 1]:
					if adjacent < 0 or adjacent >= line.size():
						continue
					var other := _screen(line[adjacent])
					if not other.is_finite():
						continue
					var nearest := Geometry2D.get_closest_point_to_segment(pixel, current, other)
					cost = minf(cost, pixel.distance_squared_to(nearest))
				cost += distance * 0.001
				if cost < best:
					best = cost
					point = line[index]
	return point
