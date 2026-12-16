extends CharacterBody3D

signal piloting_changed(active: bool)

const View := preload("res://scripts/game/player/view.gd")
const Avatar := preload("res://scripts/game/player/avatar.gd")
const Access := preload("res://scripts/game/player/access.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const WALK := 2.0
const RUN := 6.0
const STEP := 0.26

var camera := View.new()
var vehicle: Node3D
var first_person := false
var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			_use = false
			_operate_door = false
			_jump = 0.0
			_pilot_keys.clear()

var _capsule := CollisionShape3D.new()
var _avatar := Avatar.new()
var _access: Access
var _door := 0
var _use := false
var _operate_door := false
var _grounded := false
var _grace := 0.0
var _jump := 0.0
var _step_offset := 0.0
var _piloting := false
var _rotorcraft := false
var _pilot_keys: Dictionary[Key, bool] = {}


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(48)
	floor_snap_length = 0.29
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.80
	_capsule.shape = capsule
	_capsule.position.y = capsule.height * 0.5
	add_child(_capsule)
	_access = Access.new(self, capsule)
	_avatar.name = "Boardwalk"
	add_child(_avatar)
	camera.name = "Camera"
	add_child(camera)
	spawn_at(global_position, global_position + Vector3.UP * View.EYE - global_basis.z)


func spawn_at(feet: Vector3, focus: Vector3) -> void:
	var was_piloting := _piloting
	_leave_seat()
	_clear_motion()
	global_position = feet
	_capsule.disabled = false
	var floor_hit := KinematicCollision3D.new()
	_grounded = test_move(global_transform, Vector3.DOWN * 0.06, floor_hit) and floor_hit.get_normal().y > 0.7
	if _grounded:
		_grace = 0.085
	_avatar.show()
	camera.on_foot(feet, focus, first_person)
	camera.make_current()
	_avatar.reset(camera.heading)
	_update_visibility()
	reset_physics_interpolation()
	if was_piloting:
		piloting_changed.emit(false)


func board(target: Node3D) -> bool:
	if not is_instance_valid(target) or not target.is_inside_tree() or target.is_queued_for_deletion():
		return false
	if target.get_world_3d() != get_world_3d() or not target.has_method(&"set_driver"):
		return false
	# Resetting the same seat briefly releases it. Publish only the final state.
	var was_piloting := _piloting
	_leave_seat()
	_clear_motion()
	_capsule.disabled = true
	_avatar.hide()
	vehicle = target
	_door = 0
	_piloting = vehicle.has_method(&"flight_info")
	_rotorcraft = _piloting and vehicle.flight_info().rotorcraft
	vehicle.set_driver(true)
	vehicle.set_first_person(first_person)
	global_position = vehicle.global_position
	camera.take_seat(vehicle, first_person)
	camera.make_current()
	reset_physics_interpolation()
	if _piloting != was_piloting:
		piloting_changed.emit(_piloting)
	return true


func _leave_seat() -> void:
	_piloting = false
	_pilot_keys.clear()
	if is_instance_valid(vehicle):
		vehicle.set_first_person(false)
		vehicle.set_driver(false)
	vehicle = null


func _clear_motion() -> void:
	velocity = Vector3.ZERO
	_grounded = false
	_grace = 0.0
	_jump = 0.0
	_step_offset = 0.0
	_use = false
	_operate_door = false


func try_enter() -> bool:
	if is_instance_valid(vehicle) or not _grounded:
		return false
	var found := _access.nearest()
	if found.is_empty() or not board(found.vehicle):
		return false
	_door = found.door
	if vehicle is RigidBody3D:
		if vehicle.has_method(&"has_door") and vehicle.has_door():
			Sounds.one(self, "cloth", -22)
		else:
			Sounds.one(self, "car_in", -16)
	return true


func try_exit() -> bool:
	if not is_instance_valid(vehicle) or not Access.stopped(vehicle):
		return false
	var feet := _access.exit_point(vehicle, _door)
	if not feet.is_finite():
		return false
	var forward := Basis(Vector3.UP, camera.heading) * Vector3.FORWARD
	if vehicle is RigidBody3D:
		Sounds.one(self, "car_out", -15)
		if not vehicle.has_method(&"has_door") or not vehicle.has_door():
			var door := Sounds.source(vehicle, "shut", 17.0)
			door.position = vehicle.to_local(feet) + Vector3.UP
			door.volume_db = -13
			door.finished.connect(door.queue_free)
			door.create_tween().tween_interval(.83).finished.connect(door.play)
	elif vehicle.has_method(&"flight_info"):
		if vehicle.flight_info().rotorcraft:
			Sounds.nearby(vehicle, Vector3.UP * 1.6, "rotor_down", -12, 45)
	else:
		Sounds.one(self, "cloth", -26)
	spawn_at(feet, feet + Vector3.UP * View.EYE + forward)
	return true


func toggle_view() -> void:
	first_person = not first_person
	if is_instance_valid(vehicle):
		vehicle.set_first_person(first_person)
		camera.take_seat(vehicle, first_person)
	else:
		camera.follow(global_position, first_person, 0.0)
		_update_visibility()


func _can_operate(target: Node3D, index: int) -> bool:
	if not target.has_method(&"can_toggle_door") or not target.can_toggle_door():
		return false
	if vehicle == target:
		return true
	# Stay on the landing when folding stairs or swinging a long cabin door.
	var entry: Vector3 = target.access_points()[index]
	var offset := target.to_local(global_position) - entry
	return absf(offset.y) < .18 and offset.x * signf(entry.x) >= -.12 and \
			absf(offset.z) < (.65 if target is RigidBody3D else .24)


func _use_door() -> void:
	if is_instance_valid(vehicle):
		if _can_operate(vehicle, _door):
			vehicle.toggle_door()
	elif _grounded:
		var found := _access.nearest()
		if not found.is_empty() and _can_operate(found.vehicle, found.door):
			found.vehicle.toggle_door()


func hint() -> String:
	if not enabled:
		return ""
	if is_instance_valid(vehicle):
		if not Access.stopped(vehicle):
			return "Для выхода остановитесь"
		var action := "F  Выйти" if _access.exit_point(vehicle, _door).is_finite() else "Нет места для выхода"
		return action + ("    E  Дверь" if _can_operate(vehicle, _door) else "")
	if _grounded:
		var found := _access.nearest()
		if not found.is_empty():
			var action := "F  Сесть в %s" % found.vehicle.get_meta(&"title", "транспорт")
			return action + ("    E  Дверь" if _can_operate(found.vehicle, found.door) else "")
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera.turn(event.screen_relative, is_instance_valid(vehicle), first_person)
	elif event is InputEventKey and event.pressed and not event.echo:
		if _piloting and event.physical_keycode in [KEY_W, KEY_S, KEY_D, KEY_A, KEY_SPACE,
				KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_LEFT, KEY_KP_5, KEY_KP_8, KEY_KP_6, KEY_KP_4]:
			_pilot_keys[event.physical_keycode] = true
			get_viewport().set_input_as_handled()
			return
		match event.physical_keycode:
			KEY_F:
				_use = true
			KEY_E:
				_operate_door = true
			KEY_G:
				if _piloting:
					vehicle.toggle_gear()
			KEY_V:
				toggle_view()
			KEY_SPACE:
				if not is_instance_valid(vehicle):
					_jump = 0.13
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


static func _axis(positive: Key, negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))


func _down(code: Key) -> bool:
	# Only presses received in the pilot seat count. Keep even a tap between
	# two physics ticks for one sample, then use the physical held state.
	return _pilot_keys.has(code) and (_pilot_keys[code] or Input.is_physical_key_pressed(code))


func _pilot_input() -> Dictionary:
	var power := float(_down(KEY_W)) - float(_down(KEY_S))
	var nose_up := _down(KEY_KP_5) or _down(KEY_DOWN)
	var nose_down := _down(KEY_KP_8) or _down(KEY_UP)
	var bank_right := _down(KEY_KP_6) or _down(KEY_RIGHT)
	var bank_left := _down(KEY_KP_4) or _down(KEY_LEFT)
	var controls := {
		"lift": power if _rotorcraft else 0.0,
		"throttle": 0.0 if _rotorcraft else power,
		"steer": float(_down(KEY_D)) - float(_down(KEY_A)),
		"pitch": float(nose_up) - float(nose_down),
		"roll": float(bank_right) - float(bank_left),
		"brake": _down(KEY_SPACE),
	}
	for code in _pilot_keys:
		_pilot_keys[code] = false
	return controls


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if _operate_door:
		_operate_door = false
		_use_door()
	if _use:
		_use = false
		if is_instance_valid(vehicle):
			try_exit()
		else:
			try_enter()
	if is_instance_valid(vehicle):
		var controls := _pilot_input() if _piloting else {
			"throttle": _axis(KEY_W, KEY_S), "steer": _axis(KEY_D, KEY_A),
			"brake": Input.is_physical_key_pressed(KEY_SPACE),
		}
		vehicle.drive(controls, delta)
		global_position = vehicle.global_position
		camera.ride(vehicle, first_person, delta)
	else:
		if _capsule.disabled:
			spawn_at(global_position, global_position + Vector3.FORWARD + Vector3.UP * View.EYE)
		var forward := _axis(KEY_W, KEY_S)
		var side := _axis(KEY_D, KEY_A)
		var direction := Basis(Vector3.UP, camera.heading) * Vector3(side, 0, -forward).limit_length()
		_move(direction, Input.is_physical_key_pressed(KEY_SHIFT), delta)


func _move(direction: Vector3, running: bool, delta: float) -> void:
	var before := global_position
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var acceleration := 19.0 if _grounded else 6.5
	if direction.is_zero_approx() and _grounded:
		acceleration = 24.0
	flat = flat.move_toward(direction * (RUN if running else WALK), acceleration * delta)
	velocity = flat + Vector3.UP * maxf(-48.0, velocity.y - 21.0 * delta)
	if _jump > 0.0 and _grace > 0.0:
		velocity.y = 6.1
		_jump = 0.0
		_grace = 0.0
	elif _grounded and not flat.is_zero_approx():
		_step_up(flat * delta)
	move_and_slide()
	var motion := (global_position - before) / delta
	if _grounded and is_on_floor():
		_step_offset = clampf(_step_offset + before.y - global_position.y, -STEP, STEP)
	_step_offset *= exp(-14.0 * delta)
	_grounded = is_on_floor()
	_grace = 0.085 if _grounded else maxf(0.0, _grace - delta)
	_jump = maxf(0.0, _jump - delta)
	_avatar.animate(motion, _grounded, delta)
	camera.follow(global_position + Vector3.UP * _step_offset, first_person, delta)
	_update_visibility()


func _step_up(motion: Vector3) -> void:
	# Detect the tread only after the actual capsule has hit a riser.
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, motion, hit) or hit.get_normal().y > 0.70:
		return
	var toe := global_position + motion + motion.normalized() * 0.39
	var query := PhysicsRayQueryParameters3D.create(toe + Vector3.UP * STEP, toe, 1)
	var tread := get_world_3d().direct_space_state.intersect_ray(query)
	if tread.is_empty() or tread.normal.y < 0.72:
		return
	var up: Vector3 = Vector3.UP * (tread.position.y - global_position.y + 0.005)
	if not test_move(global_transform, up) and not test_move(global_transform.translated(up), motion):
		global_position += up


func _update_visibility() -> void:
	var offset := camera.global_position - global_position
	offset.y -= clampf(offset.y, 0.3, 1.5)
	_avatar.shadows_only(first_person or offset.length_squared() < 0.45)
