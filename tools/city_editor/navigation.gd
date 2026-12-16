extends Node

signal walking_changed(active: bool)
signal camera_moved(position: Vector3)

const EYE_HEIGHT := 1.65
const BODY_HEIGHT := 1.80
const BODY_RADIUS := .36
const WALK_SPEED := 7.3
const WORLD_MASK := 1
const MAX_DISTANCE := 10500.0
const RAY_LENGTH := 28000.0
const STREET_PITCH := deg_to_rad(8.0)
const MOVE_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_SHIFT, KEY_SPACE]
const Footsteps := preload("res://scripts/game/player/footsteps.gd")

var walking := false
var walk_tools_open := false
var _enabled := true
var _window_focused := true
var _stage: Node3D
var _camera: Camera3D
var _canvas: Control
var _body: CharacterBody3D
var _footsteps: Footsteps
var walker: CharacterBody3D:
	get: return _body
var _collider: CollisionShape3D
var _keys := {}
var _jump := false
var _ignore_warp := false

var _focus := Vector3.ZERO
var _distance := 160.0
var _goal := 160.0
var _yaw := deg_to_rad(-22.0)
var _pitch := deg_to_rad(36.0) # Positive points down.
var _anchor := Vector3.ZERO
var _ground_anchor := false
var _drag := MOUSE_BUTTON_NONE


func setup(stage: Node3D, camera: Camera3D, canvas: Control) -> void:
	_stage = stage
	_camera = camera
	_canvas = canvas
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 52.0
	_camera.near = .10
	_camera.far = RAY_LENGTH
	_camera.make_current()
	_body = CharacterBody3D.new()
	_body.name = "EditorWalker"
	_body.collision_layer = 0
	_body.collision_mask = WORLD_MASK
	_body.floor_max_angle = deg_to_rad(49.0)
	_body.floor_snap_length = .30
	var capsule := CapsuleShape3D.new()
	capsule.height = BODY_HEIGHT
	capsule.radius = BODY_RADIUS
	_collider = CollisionShape3D.new()
	_collider.shape = capsule
	_collider.position.y = BODY_HEIGHT * .5
	_collider.disabled = true
	_body.add_child(_collider)
	if DisplayServer.get_name() != "headless":
		_footsteps = Footsteps.new()
		_body.add_child(_footsteps)
	_stage.add_child(_body)
	_canvas.get_window().focus_exited.connect(_focus_lost)
	_canvas.get_window().focus_entered.connect(_focus_gained)
	_canvas.get_viewport().gui_focus_changed.connect(_gui_focus_changed)
	frame(_focus, _distance)


func frame(point: Vector3, distance: float) -> void:
	if not is_instance_valid(_camera) or not point.is_finite() or not is_finite(distance):
		return
	var radius := clampf(distance, EYE_HEIGHT + .01, MAX_DISTANCE)
	var tilt := maxf(_pitch_at(radius), asin(EYE_HEIGHT / radius))
	var back := Basis.from_euler(Vector3(-tilt, _yaw, 0)).z
	frame_from(point + back * radius, point)
	_apply_orbit(true)


func frame_from(eye: Vector3, target: Vector3) -> void:
	if not is_instance_valid(_camera) or not eye.is_finite() or not target.is_finite():
		return
	var back := eye - target
	var radius := back.length()
	if radius < .001:
		return
	if walking:
		set_walking(false)
	var horizontal := Vector2(back.x, back.z).length()
	if horizontal > .0001:
		_yaw = atan2(back.x, back.z)
	_pitch = atan2(back.y, horizontal)
	_focus = target
	_anchor = target
	_ground_anchor = false
	_distance = radius
	_clear_input()
	_pose(eye, _view_basis())


func set_enabled(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	_clear_input()
	if walking:
		_capture(on and not walk_tools_open)


func set_walk_tools(open: bool) -> void:
	if not walking or walk_tools_open == open:
		return
	walk_tools_open = open
	_clear_input()
	_capture(_enabled and not open)


func set_walking(enabled: bool) -> bool:
	if enabled == walking:
		return true
	if not is_instance_valid(_body) or not _stage.is_inside_tree():
		return false
	if enabled:
		if not _enabled:
			return false
		var floor_point := _landing()
		if not floor_point.is_finite():
			return false
		var near_eye := _camera.global_position.distance_to(floor_point + Vector3.UP * EYE_HEIGHT) < 1.5
		_body.global_position = floor_point
		_body.reset_physics_interpolation()
		_collider.disabled = false
		if not near_eye:
			_pitch = clampf(_pitch, deg_to_rad(-12), STREET_PITCH)
	else:
		# A wall, the ground or an unobstructed view can all be the centre of the last walking frame.
		# Rebuild the orbit on this exact sight line so that releasing the mouse keeps the camera still.
		var eye := _camera.global_position
		var forward := -_camera.global_basis.z
		var hit := _ray(eye, eye + forward * RAY_LENGTH)
		_distance = clampf(eye.distance_to(hit.position), .4, MAX_DISTANCE) if not hit.is_empty() else 12.0
		_focus = eye + forward * _distance
		_collider.disabled = true
	walking = enabled
	if _footsteps: _footsteps.reset()
	walk_tools_open = false
	_body.velocity = Vector3.ZERO
	_clear_input()
	_capture(enabled)
	if enabled:
		_canvas.get_viewport().gui_release_focus()
		_apply_walk()
	walking_changed.emit(enabled)
	return true


func handle_view(event: InputEvent) -> bool:
	if not _enabled or not is_instance_valid(_camera):
		return false
	if walking:
		# Project tools handle the left button in both first-person and cursor editing.
		return not walk_tools_open and not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	if event is InputEventMouseButton:
		if event.pressed and _typing():
			_canvas.get_viewport().gui_release_focus()
		if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				_drag = event.button_index
				_goal = _distance
				if _drag == MOUSE_BUTTON_MIDDLE:
					_pick_anchor(event.position)
			elif _drag == event.button_index:
				_drag = MOUSE_BUTTON_NONE
			return true
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_pick_anchor(event.position)
			var ticks: float = event.factor if event.factor > 0 else 1.0
			var direction := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			_goal = clampf(_goal * pow(1.30, direction * minf(ticks, 12.0)), _minimum_zoom(), MAX_DISTANCE)
			return true
	if event is InputEventMouseMotion:
		if _drag == MOUSE_BUTTON_RIGHT and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_yaw -= event.relative.x * .006
			var floor_hit := _ray(_focus + Vector3.UP * .30, _focus - Vector3.UP * .30)
			var low := deg_to_rad(-85)
			if not floor_hit.is_empty() and floor_hit.normal.y >= cos(_body.floor_max_angle):
				low = asin(clampf((floor_hit.position.y + EYE_HEIGHT - _focus.y) / _distance, -1.0, .9999))
			_pitch = clampf(_pitch + event.relative.y * .005, low, deg_to_rad(89.5))
			_apply_orbit()
			return true
		if _drag == MOUSE_BUTTON_MIDDLE and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_pan(event.position, event.relative)
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed:
		_keys.erase(_key(event))
	if not walking or not _enabled or walk_tools_open or _typing():
		return
	if event is InputEventMouseMotion:
		if _ignore_warp:
			_ignore_warp = false
		else:
			_yaw -= event.screen_relative.x * .00225
			_pitch = clampf(_pitch + event.screen_relative.y * .00225, -1.51, 1.51)
			_apply_walk()
	elif event is InputEventKey:
		var code := _key(event)
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
			return
		if code == KEY_ESCAPE and event.pressed and not event.echo:
			set_walking(false)
		elif code in MOVE_KEYS:
			_record_key(event)
		else:
			return
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			return
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if walking or not _enabled or _typing() or not event is InputEventKey:
		return
	if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return
	if _key(event) in MOVE_KEYS and _key(event) != KEY_SPACE:
		_record_key(event)
		get_viewport().set_input_as_handled()


static func _key(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


func _record_key(event: InputEventKey) -> void:
	if event.echo:
		return
	var code := _key(event)
	if event.pressed:
		_keys[code] = true
		if walking and code == KEY_SPACE:
			_jump = true
	else:
		_keys.erase(code)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_body):
		return
	var right := float(_keys.has(KEY_D)) - float(_keys.has(KEY_A))
	var back := float(_keys.has(KEY_S)) - float(_keys.has(KEY_W))
	var lateral := Vector3(right, 0, back).rotated(Vector3.UP, _yaw).limit_length()
	if walking:
		var speed := WALK_SPEED * (1.55 if _keys.has(KEY_SHIFT) else 1.0)
		_body.velocity.x = lateral.x * speed
		_body.velocity.z = lateral.z * speed
		_body.velocity.y -= 21.0 * delta
		if _jump and _body.is_on_floor():
			_body.velocity.y = 6.6
		_jump = false
		_body.move_and_slide()
		if _footsteps: _footsteps.travel(_body, delta, _keys.has(KEY_SHIFT))
		_apply_walk()
	elif _enabled:
		lateral.y = float(_keys.has(KEY_E)) - float(_keys.has(KEY_Q))
		if not lateral.is_zero_approx():
			_goal = _distance
			var speed := clampf(_distance * .76, 5.0, 3600.0) * (2.5 if _keys.has(KEY_SHIFT) else 1.0)
			_focus += lateral.limit_length() * speed * delta
			_apply_orbit()


func _process(delta: float) -> void:
	if not _enabled or walking or _goal == _distance:
		return
	# Interpolating log distance gives the same wheel response for a doorway and a district.
	var next := exp(lerpf(log(_distance), log(_goal), 1.0 - exp(-14.0 * delta)))
	if absf(log(next / _goal)) < .00015:
		next = _goal
	var ratio := next / _distance
	var local_offset := _camera.global_basis.transposed() * (_camera.global_position - _anchor)
	_pitch = move_toward(_pitch, _pitch_at(next), absf(log(ratio)) * .65)
	if _ground_anchor:
		# Keep the point under the cursor through the pitch change, including at the height of a pedestrian.
		var vertical_radius := Vector2(local_offset.y, local_offset.z).length() * ratio
		var angle := asin(clampf(EYE_HEIGHT / maxf(.001, vertical_radius), 0.0, 1.0))
		_pitch = maxf(_pitch, angle - atan2(local_offset.y, local_offset.z))
	_pitch = clampf(_pitch, deg_to_rad(-85), deg_to_rad(89.5))
	_distance = next
	var basis := _view_basis()
	var eye := _anchor + basis * (local_offset * ratio)
	_focus = eye - basis.z * _distance
	_apply_orbit()


static func _pitch_at(distance: float) -> float:
	var scale := log(maxf(1.0, distance))
	var district := smoothstep(log(22.0), log(240.0), scale)
	var city := smoothstep(log(240.0), log(3400.0), scale)
	return STREET_PITCH + district * deg_to_rad(34.0) + city * deg_to_rad(19.0)


func _view_basis() -> Basis:
	return Basis.from_euler(Vector3(-_pitch, _yaw, 0))


func _apply_orbit(framing := false) -> void:
	var basis := _view_basis()
	var eye := _focus + basis.z * _distance
	# Follow floors crossed by continuous descent. Framing a new location may intentionally target
	# the lower level of a bridge, so start that probe at the new eye rather than the old altitude.
	var probe := eye + Vector3.UP * .32
	if not framing:
		probe.y = maxf(probe.y, _camera.global_position.y + .32)
	var floor_hit := _ray(probe, eye - Vector3.UP * EYE_HEIGHT)
	if not floor_hit.is_empty() and floor_hit.normal.y >= cos(_body.floor_max_angle):
		var lift: float = floor_hit.position.y + EYE_HEIGHT - eye.y
		_focus.y += lift
		eye.y += lift
	_pose(eye, basis)


func _apply_walk() -> void:
	_pose(_body.global_position + Vector3.UP * EYE_HEIGHT, _view_basis())


func _pose(eye: Vector3, basis: Basis) -> void:
	var pose := Transform3D(basis, eye)
	if not _camera.global_transform.is_equal_approx(pose):
		_camera.global_transform = pose
		camera_moved.emit(eye)


func _minimum_zoom() -> float:
	if not _ground_anchor:
		return minf(_distance, 1.0)
	var offset := _camera.global_basis.transposed() * (_camera.global_position - _anchor)
	var radial := Vector2(offset.y, offset.z).length()
	var angle := maxf(STREET_PITCH, STREET_PITCH + atan2(offset.y, offset.z))
	return minf(_distance, maxf(1.0, _distance * EYE_HEIGHT / maxf(.01, radial * sin(angle))))


func _pick_anchor(local: Vector2) -> void:
	var pixel := _pixel(local)
	var start := _camera.project_ray_origin(pixel)
	var ray := _camera.project_ray_normal(pixel)
	var hit := _ray(start, start + ray * RAY_LENGTH)
	if not hit.is_empty():
		_anchor = hit.position
		_ground_anchor = hit.normal.y >= cos(_body.floor_max_angle)
		return
	var on_plane := _plane_point(start, ray, _focus.y)
	_anchor = on_plane if on_plane.is_finite() else _focus
	_ground_anchor = false


func _pan(local: Vector2, relative: Vector2) -> void:
	var pixel := _pixel(local)
	var at := _plane_point(_camera.project_ray_origin(pixel), _camera.project_ray_normal(pixel), _anchor.y)
	if at.is_finite():
		_focus += _anchor - at
	else:
		var per_pixel := 2.0 * _distance * tan(deg_to_rad(_camera.fov) * .5) / maxf(1.0, _canvas.size.y)
		_focus -= Vector3(relative.x, 0, relative.y).rotated(Vector3.UP, _yaw) * per_pixel
	_apply_orbit()


func _pixel(local: Vector2) -> Vector2:
	return local * _camera.get_viewport().get_visible_rect().size / _canvas.size.max(Vector2.ONE)


static func _plane_point(start: Vector3, ray: Vector3, level: float) -> Vector3:
	if absf(ray.y) < .035:
		return Vector3.INF
	var depth := (level - start.y) / ray.y
	return start + ray * depth if depth > 0.0 and depth < RAY_LENGTH else Vector3.INF


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	if not _stage.is_inside_tree():
		return {}
	var query := PhysicsRayQueryParameters3D.create(a, b, WORLD_MASK)
	return _stage.get_world_3d().direct_space_state.intersect_ray(query)


func _landing() -> Vector3:
	var eye := _camera.global_position
	var nearby := _walkable(_ray(eye, eye - Vector3.UP * (EYE_HEIGHT + .8)))
	if nearby.is_finite():
		return nearby
	var hit := _ray(eye, eye - _camera.global_basis.z * RAY_LENGTH)
	var landing := _walkable(hit)
	if landing.is_finite():
		return landing
	# When framing a wall, try the paving on its visible side with room for the whole capsule.
	var point := _focus
	if not hit.is_empty():
		point = hit.position + hit.normal * (BODY_RADIUS + .16)
	var start := point + Vector3.UP * .55
	return _walkable(_ray(start, start - Vector3.UP * RAY_LENGTH))


func _walkable(hit: Dictionary) -> Vector3:
	if hit.is_empty() or hit.normal.y < cos(_body.floor_max_angle):
		return Vector3.INF
	var clearance: float = .04 + BODY_RADIUS * (1.0 / hit.normal.y - 1.0)
	var feet: Vector3 = hit.position + Vector3.UP * clearance
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collider.shape
	query.collision_mask = WORLD_MASK
	query.transform.origin = feet + Vector3.UP * (BODY_HEIGHT * .5)
	if not _stage.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	return feet


func _typing() -> bool:
	if not is_instance_valid(_canvas):
		return false
	var focus := _canvas.get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


func _gui_focus_changed(control: Control) -> void:
	if control is LineEdit or control is TextEdit:
		_clear_input()


func _clear_input() -> void:
	_keys.clear()
	_jump = false
	_drag = MOUSE_BUTTON_NONE
	_goal = _distance


func _capture(on: bool) -> void:
	if DisplayServer.get_name() != "headless":
		var captured := on and _window_focused
		_ignore_warp = captured
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _focus_lost() -> void:
	_window_focused = false
	_clear_input()
	if walking:
		_capture(false)


func _focus_gained() -> void:
	_window_focused = true
	if walking and _enabled and not walk_tools_open:
		_capture(true)


func _exit_tree() -> void:
	if walking:
		_capture(false)
	if is_instance_valid(_body):
		_body.queue_free()
