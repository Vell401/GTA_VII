extends CharacterBody3D

signal district_selected(index: int)
signal hud_toggled
signal lighting_toggled
signal interaction_requested

const EYE_HEIGHT := 1.65
const WALK_SPEED := 7.3
var bounds := Rect2()
var minimum_flight_y := .12
var maximum_flight_y := 480.0
var minimum_landing_y := -3.0
var viewpoint_count := 4
var camera := Camera3D.new()
var flying := true
var _footsteps := preload("res://scripts/game/player/footsteps.gd").new()
var _capsule := CollisionShape3D.new()
var _speed := 36.0
var _pitch := 0.0


func _ready() -> void:
	name = "Visitor"
	add_child(_footsteps)
	var shape := CapsuleShape3D.new()
	shape.height = 1.8
	shape.radius = .36
	_capsule.shape = shape
	_capsule.position.y = .90
	_capsule.disabled = true
	add_child(_capsule)
	floor_max_angle = deg_to_rad(49)
	floor_snap_length = .30
	camera.name = "Eye"
	camera.position.y = EYE_HEIGHT
	camera.near = .10
	camera.far = 2600
	camera.fov = 66
	add_child(camera)
	camera.make_current()


func reveal(eye: Vector3, focus: Vector3) -> void:
	_flight(true)
	global_position = eye - Vector3.UP * EYE_HEIGHT
	_face(focus)


func land_at(feet: Vector3, focus: Vector3) -> void:
	_flight(false)
	global_position = feet
	_face(focus)


func _face(focus: Vector3) -> void:
	var direction := camera.global_position.direction_to(focus)
	if direction.is_zero_approx():
		return
	rotation.y = atan2(-direction.x, -direction.z)
	_pitch = asin(clampf(direction.y, -1, 1))
	camera.rotation.x = _pitch


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key >= KEY_1 and key < KEY_1 + viewpoint_count:
			district_selected.emit(key - KEY_1)
		elif key == KEY_F:
			if flying:
				_land()
			else:
				_flight(true)
				global_position.y += 1.0
			_mouse(true)
		elif key == KEY_L:
			lighting_toggled.emit()
		elif key == KEY_E and not flying:
			interaction_requested.emit()
		elif key == KEY_TAB:
			hud_toggled.emit()
		elif key == KEY_ESCAPE:
			_mouse(false)
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * .00225)
		_pitch = clampf(_pitch - event.relative.y * .00225, -1.51, 1.51)
		camera.rotation.x = _pitch
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT: _mouse(true)
			MOUSE_BUTTON_WHEEL_UP: _speed = minf(130.0, _speed * 1.24)
			MOUSE_BUTTON_WHEEL_DOWN: _speed = maxf(9.0, _speed / 1.24)


func _physics_process(delta: float) -> void:
	var forward := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	var side := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var boost := Input.is_physical_key_pressed(KEY_SHIFT)
	if flying:
		var rise := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
		var direction := -camera.global_basis.z * forward + camera.global_basis.x * side + Vector3.UP * rise
		var target := direction.limit_length() * _speed * (3.4 if boost else 1.0)
		velocity = velocity.lerp(target, 1.0 - exp(-5.0 * delta))
		global_position += velocity * delta
		global_position.y = clampf(global_position.y, minimum_flight_y, maximum_flight_y)
	else:
		var direction := (-global_basis.z * forward + global_basis.x * side).limit_length()
		var speed := WALK_SPEED * (1.55 if boost else 1.0)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		velocity.y -= 21.0 * delta
		if is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = 6.6
		move_and_slide()
		_footsteps.travel(self, delta, boost)
	if bounds.has_area():
		global_position.x = clampf(global_position.x, bounds.position.x + .5, bounds.end.x - .5)
		global_position.z = clampf(global_position.z, bounds.position.y + .5, bounds.end.y - .5)


func _land() -> void:
	var top := camera.global_position + Vector3.UP * .15
	var query := PhysicsRayQueryParameters3D.create(top, Vector3(top.x, minimum_landing_y, top.z))
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	_flight(false)
	global_position = hit.position + Vector3.UP * .07
	_pitch = clampf(_pitch, -.50, .53)
	camera.rotation.x = _pitch


func _flight(enabled: bool) -> void:
	flying = enabled
	_footsteps.reset()
	_capsule.set_deferred("disabled", enabled)
	velocity = Vector3.ZERO


static func _mouse(capture: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
