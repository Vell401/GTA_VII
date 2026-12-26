extends Node

signal hint_changed(text: String)
signal commit_road(id: String, pose: Transform3D, course: Dictionary)

const Parts := preload("res://scripts/roads/road_parts.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const Overlap := preload("res://tools/roads/road_overlap.gd")
const Preview := preload("res://tools/city_editor/road_preview.gd")
const Frontage := preload("res://tools/city_editor/frontage.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const Shoreline := preload("res://scripts/roads/shoreline.gd")
const GEOMETRY_DELAY := .10

var active := false
var curve_mode := false
var part_id := "avenue_straight_32"
var profile := "avenue"
var step := 0
var rise := 0.0
var input_slot := 0
var preview: Preview
var hint := ""

var _stage: Node3D
var _camera: Camera3D
var _doc: Variant
var _ground: Ground
var _overlap := Overlap.new()
var _world := Vector3.INF
var _cursor := Vector2.INF
var _inside := false
var _after_drop := false
var _yaw := 0.0
var _grid_spacing := 0.0
var _last_view := Transform3D.IDENTITY
var _last_projection := Projection()
var _last_size := Vector2.ZERO
var _socket: Dictionary = {}
var _matching: Array[int] = []
var _start := Vector3.ZERO
var _origin_socket: Dictionary = {}
var _ports: Array[Dictionary] = []
var _reverse := false
var _handle := Vector3.ZERO
var _point := Vector3.INF
var _id := ""
var _pose := Transform3D.IDENTITY
var _course := {}
var _curve: RoadCurve
var _problem := ""
var _check_in := -1.0
var _checked_id := ""
var _checked_pose := Transform3D.IDENTITY
var _checked_course := {}
var _check_error := ""


func setup(stage: Node3D, camera: Camera3D, canvas: Control, doc: Variant, ground: Ground = null) -> void:
	_stage = stage
	_camera = camera
	_doc = doc
	_ground = ground
	preview = Preview.new()
	preview.setup(stage, camera, canvas, _accepts)
	preview.hide()
	_doc.changed.connect(_document_changed)
	set_process(false)


func select_part(id: String) -> void:
	if not Parts.PARTS.has(id):
		return
	part_id = id
	curve_mode = false
	input_slot = 0
	_yaw = 0.0
	set_tool(true)


func set_curve(profile_id: String) -> void:
	if not RoadCurve.TEMPLATES.has(profile_id):
		return
	profile = profile_id
	curve_mode = true
	input_slot = 0
	set_tool(true)


func set_tool(enabled: bool) -> void:
	# While another tool is active, even an unrelated edit can renumber
	# garages. Resolve the current document on entry to either road mode.
	if enabled and not active:
		_ports = Frontage.open_ports(_doc)
	elif not enabled:
		_ports.clear()
	active = enabled
	_reset_steps()
	_after_drop = false
	set_process(enabled)
	preview.visible = enabled
	_refresh()


func set_rise(metres: float) -> void:
	if is_finite(metres) and not is_equal_approx(metres, rise):
		rise = metres
		if active and curve_mode:
			_refresh()


func set_grid(enabled: bool, spacing: float) -> void:
	var next := spacing if enabled and is_finite(spacing) and spacing > 0 else 0.0
	if next != _grid_spacing:
		_grid_spacing = next
		if active:
			_refresh()


## World hit on the construction surface and cursor in canvas-local pixels.
## A missing surface may be Vector3.INF; a projected socket can still be picked.
func move(world: Vector3, cursor: Vector2) -> void:
	if not active:
		return
	if _inside and world == _world and cursor == _cursor and not _view_changed():
		return
	_inside = true
	_after_drop = false
	_world = world
	_cursor = cursor
	_refresh()


func leave() -> void:
	if _inside:
		_inside = false
		_after_drop = false
		_refresh()


func rotate() -> void:
	if not active:
		return
	_after_drop = false
	if curve_mode:
		var anchor := _origin_socket if step > 0 else _socket
		var slots := _slots(anchor)
		if slots.size() > 1:
			input_slot = slots[(slots.find(input_slot) + 1) % slots.size()]
			_reverse = input_slot == 1
	elif _socket.is_empty():
		_yaw = wrapf(_yaw + PI / 4.0, -PI, PI)
	elif _matching.size() > 1:
		input_slot = _matching[(_matching.find(input_slot) + 1) % _matching.size()]
	_refresh()


## Escape removes the last construction point. At step zero the caller can
## switch back to selection when this returns false.
func back() -> bool:
	if not active or not curve_mode or step == 0:
		return false
	step -= 1
	if step == 0:
		_reset_steps()
	_after_drop = false
	_refresh()
	return true


func drop(world: Vector3, cursor: Vector2) -> bool:
	if not active:
		return false
	_inside = true
	_after_drop = false
	_world = world
	_cursor = cursor
	_refresh()
	if not _problem.is_empty():
		return false
	if curve_mode and step < 2:
		if not _point.is_finite():
			return false
		if step == 0:
			_start = _point
			_origin_socket = _socket
			_reverse = input_slot == 1
		else:
			if Vector2(_point.x - _start.x, _point.z - _start.z).length() < 1.0:
				_say("Отнесите точку направления хотя бы на метр от начала.")
				return false
			_handle = _point
		step += 1
		_refresh()
		return true
	if _id.is_empty():
		if curve_mode and step == 2 and _point.is_finite():
			_say("Отнесите конец дороги от точки направления.")
		return false
	_check_geometry()
	if not _check_error.is_empty():
		return false
	var id := _id
	var pose := _pose
	var course := _course
	_reset_steps()
	_after_drop = true
	commit_road.emit(id, pose, course)
	_refresh()
	_say("Дорога добавлена. Выберите следующий стык или свободное место.")
	return true


func _process(delta: float) -> void:
	if _view_changed():
		_refresh()
	if _check_in >= 0.0:
		_check_in -= delta
		if _check_in <= 0.0:
			_check_geometry()


func _view_changed() -> bool:
	return _camera.get_camera_transform() != _last_view or _camera.get_camera_projection() != _last_projection or preview.size != _last_size


func _document_changed() -> void:
	_checked_id = ""
	if not active:
		return
	_ports = Frontage.open_ports(_doc)
	if not _origin_socket.is_empty():
		# Undo, deletion or a newly occupied socket invalidates the first click.
		if not _ports.has(_origin_socket) or not Layout.mates(
				_origin_socket, Parts.PARTS[RoadCurve.TEMPLATES[profile][1]].ports[1 if _reverse else 0]):
			_reset_steps()
	_refresh()


func _reset_steps() -> void:
	step = 0
	_origin_socket = {}
	_handle = Vector3.ZERO
	_reverse = false


func _slots(port: Dictionary) -> Array[int]:
	var result: Array[int] = []
	var id: String = RoadCurve.TEMPLATES[profile][1] if curve_mode else part_id
	var entries: Array = Parts.PARTS[id].ports
	for i in entries.size():
		if port.is_empty() or Layout.mates(port, entries[i]):
			result.append(i)
	return result


func _accepts(port: Dictionary) -> bool:
	if curve_mode and step == 2:
		var id: String = RoadCurve.TEMPLATES[profile][1]
		return not _same_socket(port, _origin_socket) and Layout.mates(port, Parts.PARTS[id].ports[0 if _reverse else 1])
	return not _slots(port).is_empty()


func _same_socket(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a.piece == b.piece and a.slot == b.slot


func _refresh() -> void:
	preview.clear_preview()
	_socket = {}
	_point = Vector3.INF
	_id = ""
	_course = {}
	_curve = null
	_problem = ""
	_check_in = -1.0
	if not active:
		return
	_last_view = _camera.get_camera_transform()
	_last_projection = _camera.get_camera_projection()
	_last_size = preview.size
	var layout: Layout = _doc.layout
	preview.ports = _ports
	if not _inside or _after_drop:
		if curve_mode and step > 0:
			preview.guides.append(_start)
			if step == 2:
				preview.guides.append(_handle)
		_update_feedback()
		return
	if not curve_mode or step != 1:
		preview.hovered = preview.pick_port(_cursor)
		if preview.hovered >= 0:
			_socket = preview.ports[preview.hovered]
	if curve_mode:
		_preview_curve()
	else:
		_preview_part()
	if not _id.is_empty() and _problem.is_empty() and not _has_check():
		if layout.pieces.is_empty():
			_check_geometry()
		else:
			# Full collider generation for a long moving curve is only needed when
			# the mouse rests or a click explicitly commits the current position.
			_check_in = GEOMETRY_DELAY
	_update_feedback()


func _preview_part() -> void:
	_matching = _slots(_socket)
	if _matching.is_empty():
		_problem = _profile_hint()
		return
	if not input_slot in _matching:
		input_slot = _matching[0]
	if not _socket.is_empty():
		_pose = Layout.snap(part_id, input_slot, _socket)
	elif _world.is_finite():
		var dock := Shoreline.dock(part_id, _stage.to_local(_world), _doc.harbor_poses())
		_pose = Transform3D(Basis(Vector3.UP, _yaw), _surface_point()) if dock.is_empty() else dock.pose
	else:
		return
	_id = part_id
	preview.show_section(part_id, _pose)


func _preview_curve() -> void:
	if step == 0:
		_matching = _slots(_socket)
		if _matching.is_empty():
			_problem = _profile_hint()
			return
		if not input_slot in _matching:
			input_slot = _matching[0]
		if not _socket.is_empty():
			_point = _socket.pose.origin
		elif _world.is_finite():
			_point = _surface_point()
			if profile == "canal":
				var dock := Shoreline.dock("canal_32", _stage.to_local(_world), _doc.harbor_poses())
				if not dock.is_empty():
					_point = dock.pose.origin
					_socket = {"profile": "canal", "piece": -1, "slot": 1, "pose": dock.pose}
		if _point.is_finite():
			preview.guides.append(_point)
		return

	preview.guides.append(_start)
	if step == 1:
		_point = _at_level(_start.y)
		if _point.is_finite():
			preview.guides.append(_point)
		return

	preview.guides.append(_handle)
	var level := _start.y if profile == "canal" else _start.y + rise
	_point = _socket.pose.origin if not _socket.is_empty() else _at_level(level)
	if not _point.is_finite():
		return
	preview.guides.append(_point)
	var h := Vector2(_handle.x - _start.x, _handle.z - _start.z)
	var end := Vector2(_point.x - _start.x, _point.z - _start.z)
	if _socket.is_empty() and end.distance_squared_to(h) < .05:
		return
	var first := h.normalized()
	if not _origin_socket.is_empty():
		var axis: Vector3 = _origin_socket.pose.basis.x
		first = Vector2(axis.x, axis.z)
	var last := (end - h).normalized()
	if not _socket.is_empty():
		var axis: Vector3 = -_socket.pose.basis.x
		last = Vector2(axis.x, axis.z)
	# Elevate the quadratic construction (start, handle, end) to a cubic.
	# Snapped ends preserve these handle lengths but take the socket tangent.
	var a := first * (h.length() * 2.0 / 3.0)
	var b := end - last * (h.distance_to(end) * 2.0 / 3.0)
	_course = {"profile": profile, "a": [a.x, a.y], "b": [b.x, b.y],
			"end": [end.x, _point.y - _start.y, end.y], "reverse": _reverse, "ground": -_start.y}
	_curve = RoadCurve.new(_course)
	_problem = _curve.error
	if _same_socket(_socket, _origin_socket):
		_problem = "Начало и конец требуют двух разных стыков."
	elif not _socket.is_empty() and not _accepts(_socket):
		_problem = _profile_hint()
	preview.show_curve(_curve, _start)
	_id = "drawn"
	_pose = Transform3D(Basis.IDENTITY, _start)


func _at_level(height: float) -> Vector3:
	var pixel := preview.viewport_at(_cursor)
	var from := _stage.to_local(_camera.project_ray_origin(pixel))
	var direction := _stage.global_basis.inverse() * _camera.project_ray_normal(pixel)
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(from, direction)
	return _on_grid(hit) if hit is Vector3 else Vector3.INF


func _on_grid(p: Vector3) -> Vector3:
	if _grid_spacing > 0.0:
		p.x = snappedf(p.x, _grid_spacing)
		p.z = snappedf(p.z, _grid_spacing)
	return p


func _surface_point() -> Vector3:
	var raw := _stage.to_local(_world)
	var point := _on_grid(raw)
	if point == raw:
		return raw
	if _ground and absf(raw.y - _ground.height_at(raw.x, raw.z)) < .01:
		point.y = _ground.height_at(point.x, point.z)
	# Rounding horizontally can move a point off a kerb. Re-sample just the
	# current level so that an overhead deck cannot capture a placement below it.
	var height := clampf(_grid_spacing * .3, .5, 3.0)
	var query := PhysicsRayQueryParameters3D.create(_stage.to_global(point + Vector3.UP * height),
			_stage.to_global(point - Vector3.UP * height), 1)
	var hit := _stage.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		point.y = _stage.to_local(hit.position).y
		if hit.collider.has_meta(&"editor_ground"):
			point.y -= Ground.LEVEL
	return point


func _has_check() -> bool:
	return not _id.is_empty() and _checked_id == _id and _checked_pose == _pose and _checked_course == _course


func _check_geometry() -> void:
	_check_in = -1.0
	if _id.is_empty() or not _problem.is_empty():
		return
	if not _has_check():
		var layout: Layout = _doc.layout
		_check_error = ""
		if not layout.pieces.is_empty():
			_check_error = _check_other_ends(layout)
			if _check_error.is_empty() and _overlap.conflicts(_id, _pose, layout.pieces, _course):
				_check_error = "Проезд перекрыт. Сместите участок или измените высоту."
		_checked_id = _id
		_checked_pose = _pose
		_checked_course = _course
	_update_feedback()


func _check_other_ends(layout: Layout) -> String:
	var ports: Array = _curve.ports() if _id == "drawn" else Parts.PARTS[_id].ports
	for endpoint: Dictionary in ports:
		var pose := _pose * Layout.port_transform(endpoint)
		for port: Dictionary in layout.open_ports:
			var other: Transform3D = port.pose
			if pose.origin.distance_squared_to(other.origin) < .000025 and pose.basis.x.dot(other.basis.x) < -.99999:
				if not Layout.mates(endpoint, port):
					return "На соседнем конце секции не совпадают профили стыков."
	return ""


func _profile_hint() -> String:
	var socket_name: String = Layout.PROFILE_NAMES.get(_socket.profile, _socket.profile)
	return "Для этого стыка нужен профиль «%s»." % socket_name


func _update_feedback() -> void:
	var checked := _has_check()
	var blocked := not _problem.is_empty() or (checked and not _check_error.is_empty())
	preview.set_tint(Preview.BLOCKED if blocked else (Preview.PENDING if _check_in >= 0.0 else Preview.CLEAR))
	if not _problem.is_empty():
		_say(_problem)
	elif blocked:
		_say(_check_error)
	elif curve_mode:
		if step == 0:
			_say("1 / 3   ЛКМ · Начало на поверхности или свободном стыке")
		elif step == 1:
			_say("2 / 3   ЛКМ · Точка направления изгиба")
		elif _curve and _curve.sampled:
			_say("3 / 3   ЛКМ · Завершить     %.1f м  ·  перепад %+.1f м" % [_curve.length, _curve.rise])
		else:
			_say("3 / 3   ЛКМ · Конец на заданной высоте или на свободном стыке")
	elif not _socket.is_empty():
		_say("ЛКМ · Стыковать   R · Сменить конец" if _matching.size() > 1 else "ЛКМ · Стыковать")
	else:
		_say("ЛКМ · Поставить секцию   R · Поворот на 45°")


func _say(message: String) -> void:
	if hint != message:
		hint = message
		hint_changed.emit(hint)
