extends CharacterBody3D

signal map_toggled
signal hud_toggled
signal district_selected(index: int)
signal interaction_requested
signal lighting_toggled

const Terrain := preload("res://scripts/world/terrain.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const EYE_HEIGHT := 1.65
const WALK_SPEED := 7.3
const FLY_SPEED := 36.0
const FLY_ACCELERATION := 5.0
const SENSITIVITY := 0.00225

var camera := Camera3D.new()
var flying := true
var overview_open := false
var riding := false
var flight_speed := FLY_SPEED
var _capsule := CollisionShape3D.new()
var _last_spawn := Vector2(-60.0, -1048.0)
var _pitch := 0.0


func _ready() -> void:
	name = "MapExplorer"
	var shape := CapsuleShape3D.new()
	shape.height = 1.80
	shape.radius = 0.36
	_capsule.shape = shape
	_capsule.position.y = 0.9
	_capsule.disabled = true
	add_child(_capsule)
	floor_max_angle = deg_to_rad(49.0)
	floor_snap_length = 0.3
	camera.name = "ExplorerCamera"
	camera.position.y = EYE_HEIGHT
	camera.fov = 66.0
	camera.near = 0.14
	camera.far = 13000.0
	add_child(camera)
	camera.make_current()


func reveal(at: Vector3, focus: Vector3) -> void:
	_set_flight(true)
	global_position = at - Vector3.UP * EYE_HEIGHT
	_face(focus)


func visit(district: Dictionary) -> void:
	_last_spawn = district.at
	if flying:
		reveal(district.eye, district.look)
	else:
		_land(_last_spawn)
		_face(district.look)


func land_at(at: Vector3, focus: Vector3) -> void:
	_set_flight(false)
	global_position = at
	_face(focus)


func board_transit(at: Vector3, focus: Vector3) -> void:
	_set_flight(false)
	riding = true
	_capsule.set_deferred("disabled", true)
	follow_transit(at)
	_face(focus)


func follow_transit(at: Vector3) -> void:
	global_position = at


func set_map_open(open: bool) -> void:
	overview_open = open
	velocity = Vector3.ZERO
	_capture_mouse(not open)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key == KEY_M or (key == KEY_ESCAPE and overview_open):
			map_toggled.emit()
			get_viewport().set_input_as_handled()
			return
		if key >= KEY_1 and key < KEY_1 + Layout.DISTRICTS.size():
			district_selected.emit(key - KEY_1)
			get_viewport().set_input_as_handled()
			return
		if key == KEY_TAB:
			hud_toggled.emit()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_L and not overview_open:
			lighting_toggled.emit()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_ESCAPE:
			_capture_mouse(false)
		if key == KEY_E and not flying and not overview_open:
			interaction_requested.emit()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_F and not overview_open and not riding:
			_swap_mode()
	if overview_open:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * SENSITIVITY)
		_pitch = clampf(_pitch - event.relative.y * SENSITIVITY, -1.51, 1.51)
		camera.rotation.x = _pitch
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_capture_mouse(true)
			MOUSE_BUTTON_WHEEL_UP:
				flight_speed = minf(130.0, flight_speed * 1.24)
			MOUSE_BUTTON_WHEEL_DOWN:
				flight_speed = maxf(9.0, flight_speed / 1.24)


func _physics_process(delta: float) -> void:
	if overview_open or riding:
		return
	var longitudinal := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	var lateral := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var boost := Input.is_physical_key_pressed(KEY_SHIFT)
	if flying:
		var rise := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
		var heading := camera.global_basis
		var motion := -heading.z * longitudinal + heading.x * lateral + Vector3.UP * rise
		var speed := flight_speed * (3.4 if boost else 1.0)
		velocity = velocity.lerp(motion.limit_length() * speed, 1.0 - exp(-FLY_ACCELERATION * delta))
		global_position += velocity * delta
		var p := global_position
		p.x = clampf(p.x, Terrain.WEST + 2.0, Terrain.EAST - 2.0)
		p.z = clampf(p.z, Terrain.NORTH + 2.0, Terrain.SOUTH - 2.0)
		p.y = clampf(p.y, maxf(1.0, Terrain.height_at(p.x, p.z) + 0.2), 1050.0)
		global_position = p
		return
	var ground_motion := (-global_basis.z * longitudinal + global_basis.x * lateral).limit_length()
	var speed := WALK_SPEED * (1.55 if boost else 1.0)
	velocity.x = ground_motion.x * speed
	velocity.z = ground_motion.z * speed
	velocity.y -= 21.0 * delta
	if is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = 6.6
	move_and_slide()
	if global_position.y < Terrain.SEA_LEVEL - 0.8:
		_land(_last_spawn)


func _swap_mode() -> void:
	if flying:
		var point := Vector2(global_position.x, global_position.z)
		if Terrain.height_at(point.x, point.y) < Terrain.SEA_LEVEL + 0.2:
			point = _last_spawn
		_land(point)
		_pitch = clampf(_pitch, -0.5, 0.53)
		camera.rotation.x = _pitch
	else:
		_set_flight(true)
		global_position.y += 1.0
	_capture_mouse(true)


func _land(point: Vector2) -> void:
	_set_flight(false)
	var surface := Terrain.height_at(point.x, point.y)
	var origin := Vector3(point.x, surface + 465.0, point.y)
	var end := Vector3(point.x, surface - 3.0, point.y)
	var ray := PhysicsRayQueryParameters3D.create(origin, end)
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		surface = hit.position.y
	global_position = Vector3(point.x, surface + 0.08, point.y)


func _set_flight(enabled: bool) -> void:
	flying = enabled
	riding = false
	_capsule.set_deferred("disabled", enabled)
	velocity = Vector3.ZERO


func _face(target: Vector3) -> void:
	var delta := target - camera.global_position
	if delta.is_zero_approx():
		return
	rotation.y = atan2(-delta.x, -delta.z)
	_pitch = clampf(atan2(delta.y, Vector2(delta.x, delta.z).length()), -1.51, 1.51)
	camera.rotation.x = _pitch


func _capture_mouse(capture: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
