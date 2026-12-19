extends RigidBody3D

## Car-local coordinates are identical to the vehicle catalogue: origin on the
## road, +X right, -Z forward. Inputs never directly rotate or translate the car.
const Catalogue := preload("res://scripts/vehicles/vehicle_catalog.gd")
const Handling := preload("res://scripts/game/cars/handling.gd")
const Rig := preload("res://scripts/game/cars/rig.gd")
const Wheel := preload("res://scripts/game/cars/wheel.gd")
const MotorAudio := preload("res://scripts/game/cars/motor_audio.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const PARKING_THRESHOLD := .35 # m/s of velocity change at the parked car
const MAX_OVERLAP := .32 # m of bumper travel into another chassis per tick

var handling: Handling
var wheels: Array[Wheel] = []
var contacts := 0
var steering := 0.0
var tyre_slip := 0.0
var _rig: Rig
var _audio: MotorAudio
var _model_id: String
var _occupied := false
var _pedal := 0.0
var _requested_steer := 0.0
var _handbrake := 0.0
var _service := false
var _direction := 1
var _shift_wait := 0.0
var _thrust := 0.0
var _steer_input := 0.0
var _local_speed := Vector3.ZERO
var _still_time := 0.0
var _incoming := Vector3.ZERO
var _incoming_yaw := 0.
var _sweep := PhysicsShapeQueryParameters3D.new()


func configure(model_id: String) -> void:
	var model := Catalogue.model(model_id)
	if model.is_empty():
		push_error("Unknown vehicle " + model_id)
		return
	_model_id = model_id
	handling = Handling.new(model)
	freeze = true
	can_sleep = false
	continuous_cd = true
	collision_layer = 2
	collision_mask = 3
	max_contacts_reported = 6
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = .16
	mass = handling.mass
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = handling.center
	inertia = handling.inertia
	physics_material_override = PhysicsMaterial.new()
	# The hull slides on paint and metal. Tyre grip belongs to the individual
	# patches below, and a hard stop must not spring the car back into traffic.
	physics_material_override.friction = .045
	physics_material_override.bounce = 0.
	_rig = Rig.new(self, model)
	_sweep.shape = _rig._hull.shape
	_sweep.collision_mask = 2
	_sweep.exclude = [get_rid()]
	for node in _rig.wheels:
		var front := node.position.z < 0
		var weight := handling.front_weight if front else 1.0 - handling.front_weight
		var drive_weight := handling.front_drive if front else 1.0 - handling.front_drive
		wheels.append(Wheel.new(node, get_rid(), .5 * weight, .5 * drive_weight))


func _ready() -> void:
	set_physics_process(_rig != null and _rig.door != null and _rig.door.moving())


func set_driver(active: bool) -> void:
	if active == _occupied:
		return
	_occupied = active
	_still_time = 0.
	if not active:
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_clear_controls()
		set_first_person(false)
	_rig.occupy(active)
	if _rig.door:
		set_physics_process(_rig.door.moving())
	if active:
		freeze = false
	if active and not _audio:
		_audio = MotorAudio.new(self, _model_id)
	if _audio:
		_audio.active(active)


func has_door() -> bool:
	return _rig.door != null


func can_toggle_door() -> bool:
	return has_door() and can_exit() and speed_kmh() < .5


func toggle_door() -> void:
	if can_toggle_door():
		_rig.door.target = 1.0 - _rig.door.target
		set_physics_process(true)


func _physics_process(delta: float) -> void:
	_rig.move_door(delta)
	if not _rig.door.moving():
		if _rig.door.amount == 0.:
			Sounds.nearby(self, _rig.aisle[0] + Vector3.UP, "shut", -13, 17.)
		set_physics_process(false)


func drive(controls: Dictionary, delta: float) -> void:
	if not _occupied:
		return
	_pedal = clampf(controls.get("throttle", 0.0), -1.0, 1.0)
	_requested_steer = clampf(controls.get("steer", 0.0), -1.0, 1.0)
	var lock := 1.0 if controls.get("brake", false) else 0.0
	if _rig.door and (_rig.door.amount > 0. or _rig.door.target > 0.):
		if not is_zero_approx(_pedal):
			_rig.door.target = 0.
			set_physics_process(true)
		_pedal = 0.
		lock = 1.
	_handbrake = move_toward(_handbrake, lock, delta * (9.5 if lock > 0 else 3.8))
	if _audio:
		_audio.update(delta, self, absf(_local_speed.z) / handling.top_speed,
			absf(_thrust) / handling.acceleration, _handbrake, _direction < 0)


func speed_kmh() -> float:
	# A speedometer should not register the suspension's vertical impulses.
	return linear_velocity.slide(global_basis.y).length() * 3.6


func camera_info() -> Dictionary:
	return _rig.camera


func access_points() -> Array[Vector3]:
	return _rig.entries


func interior_access_points() -> Array[Vector3]:
	return _rig.aisle


func can_exit() -> bool:
	return speed_kmh() <= 4.0 and global_basis.y.y > .60 and (contacts >= 2 or not _occupied)


func set_first_person(enabled: bool) -> void:
	_rig.cockpit(enabled)
	if _audio:
		_audio.cabin = enabled


func reset_at(pose: Transform3D) -> void:
	if _rig.door:
		_rig.reset_door(_occupied)
		set_physics_process(false)
	if _audio:
		_audio.reset()
	freeze = not _occupied
	_still_time = 0.
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = pose
	sleeping = false
	_clear_controls()
	reset_physics_interpolation()


func _clear_controls() -> void:
	contacts = 0
	_incoming = Vector3.ZERO
	steering = 0.0
	tyre_slip = 0.0
	_pedal = 0.0
	_requested_steer = 0.0
	_steer_input = 0.0
	_handbrake = 0.0
	_service = false
	_direction = 1
	_shift_wait = 0.0
	_thrust = 0.0
	_local_speed = Vector3.ZERO
	for wheel in wheels:
		wheel.reset()
	_rig.instruments(0.0, false, false)


## Route traffic simulates contact in plan view. Keep the impact at the
## car's centre-of-mass height, with the actual lever arm for yaw.
func receive_traffic_impulse(impulse: Vector3, point: Vector3) -> void:
	if freeze:
		_release_parking(impulse.length())
	if freeze:
		return
	var offset := point - global_position
	offset.y = (global_basis * center_of_mass).y
	apply_impulse(impulse, offset)


func _release_parking(impulse: float) -> void:
	# The parked Suntrail provides a walkable floor, ramp and cabin.
	if _rig.door or impulse < PARKING_THRESHOLD * mass:
		return
	_still_time = 0.
	freeze = false


func _wake_ahead(state: PhysicsDirectBodyState3D) -> void:
	# Only query vehicle hulls, never sweep against the entire road mesh.
	var velocity := state.linear_velocity
	if velocity.length_squared() < PARKING_THRESHOLD * PARKING_THRESHOLD:
		return
	var travel := velocity * state.step
	# Two fast cars can cover their separation within the same tick.
	var lookahead := 2. if travel.length() > MAX_OVERLAP * .5 else 1.05
	_sweep.transform = state.transform.translated(travel * lookahead)
	for hit in state.get_space_state().intersect_shape(_sweep, 4):
		var other := hit.collider as RigidBody3D
		if not other or not other.has_method(&"_release_parking"):
			continue
		var relative := velocity - other.linear_velocity
		if not other.freeze and relative.length() * state.step < MAX_OVERLAP:
			continue
		_vehicle_contact(state, other, relative)


func _vehicle_contact(state: PhysicsDirectBodyState3D, other: RigidBody3D, relative: Vector3) -> void:
	# Project both footprints onto their four face normals. Only closing speed
	# on the nearest face releases a parked car, never a fast parallel pass.
	var a := state.transform.basis
	var b := other.global_basis
	var other_size: Vector3 = other._rig.half_size
	var next := other.global_position - state.transform.origin - relative * state.step
	var depth := INF
	var normal := Vector3.ZERO
	for axis: Vector3 in [a.x, a.z, b.x, b.z]:
		var reach := _rig.half_size.dot((axis * a).abs()) + other_size.dot((axis * b).abs())
		var gap := next.dot(axis)
		if reach - absf(gap) < depth:
			depth = reach - absf(gap)
			normal = axis * signf(gap)
	var approach := relative.dot(normal)
	if depth < -.02 or approach <= 0.:
		return
	var reduced_mass := 1. / (1. / mass + 1. / other.mass)
	if other.freeze:
		other._release_parking(approach * reduced_mass)
	# If two bumpers would overlap by more than their height in one tick,
	# the solver may treat one as a ramp. Exchange only the excess normal
	# momentum early. The solver still takes the residual impact and yaw.
	if not other.freeze and depth > MAX_OVERLAP and depth <= approach * state.step + .02:
		var impulse := normal * ((depth - MAX_OVERLAP) / state.step) * reduced_mass
		state.apply_central_impulse(-impulse)
		other.apply_central_impulse(impulse)


func _park_if_still() -> void:
	if not _occupied and _still_time >= .4:
		freeze = true
		_incoming = Vector3.ZERO
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


func _panel_seam(state: PhysicsDirectBodyState3D) -> void:
	# Two flush wall panels may report both a face and the hidden end of
	# the next panel. Verify the same plane continues beyond their join.
	var count := state.get_contact_count()
	if count < 2 or _incoming.length_squared() < 4.:
		return
	for i in count:
		if not state.get_contact_collider_object(i) is StaticBody3D:
			return
	for i in count:
		var normal := state.get_contact_local_normal(i)
		if absf(normal.y) > .1 or _incoming.dot(normal) >= 0.:
			continue
		normal = normal.slide(Vector3.UP).normalized()
		var point := state.get_contact_collider_position(i)
		var tangent := _incoming.slide(normal).normalized()
		var retained := _incoming.dot(tangent) + _incoming.dot(normal) * physics_material_override.friction
		if retained - state.linear_velocity.dot(tangent) < .5:
			continue
		for j in count:
			var edge := state.get_contact_local_normal(j)
			if edge.dot(normal) < .7 or edge.dot(tangent) > -.1:
				continue
			var delta := state.get_contact_collider_position(j) - point
			if absf(delta.dot(normal)) > .01 or delta.length() > .5:
				continue
			var ahead := point + tangent * .55
			var ray := PhysicsRayQueryParameters3D.create(ahead + normal * .15, ahead - normal * .15, 1)
			var face := state.get_space_state().intersect_ray(ray)
			if face.is_empty() or normal.dot(face.normal) < .999 or ahead.distance_to(face.position) > .015:
				continue
			# Recompute the single inelastic planar impact on the continuous
			# face. Its effective mass includes the lever arm for yaw.
			var arm := point - state.transform.origin - state.center_of_mass
			var lever := arm.cross(normal).y
			var closing := -_incoming.dot(normal) - _incoming_yaw * lever
			var change := normal * maxf(0., closing) / (1. + lever * lever * mass / inertia.y)
			var target := _incoming + change
			var yaw := _incoming_yaw + arm.cross(change).y * mass / inertia.y
			state.apply_central_impulse((target - state.linear_velocity).slide(Vector3.UP) * mass)
			state.apply_torque_impulse(Vector3.UP * ((yaw - state.angular_velocity.y) * inertia.y))
			return


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if freeze:
		return
	_panel_seam(state)
	var dt := state.step
	var pose := state.transform
	var v := state.linear_velocity
	var w := state.angular_velocity
	_local_speed = pose.basis.inverse() * v
	var forward := -_local_speed.z
	_steer(forward, dt)
	_transmission(forward, dt)
	contacts = 0
	tyre_slip = move_toward(tyre_slip, 0.0, dt * 3.8)
	var space := state.get_space_state()
	for wheel in wheels:
		wheel.sample(space, pose, steering, handling.wheelbase)
		if wheel.grounded:
			contacts += 1
	var com := pose.basis * center_of_mass
	for i in wheels.size():
		var wheel := wheels[i]
		if wheel.grounded:
			var speed := v + w.cross(wheel.offset - com)
			var force := _contact_force(wheel, wheels[i ^ 1], speed, pose.basis, dt)
			state.apply_impulse(force * dt, wheel.offset)
		wheel.animate(dt, 0.0 if wheel.front else _handbrake)
	if contacts >= 2 and _occupied:
		_stabilise(state, pose.basis.y, forward, w, dt)
	# Aerodynamic drag remains in the air. Downforce only acts close to the road.
	var drag := -v * v.length() * .00048
	if contacts >= 2:
		drag -= pose.basis.y * minf(3.2, .00084 * forward * forward)
	state.apply_central_impulse(drag * mass * dt)
	_wake_ahead(state)
	_incoming = state.linear_velocity.slide(Vector3.UP)
	_incoming_yaw = state.angular_velocity.y
	if not _occupied:
		if v.slide(Vector3.UP).length_squared() < .01 and absf(v.y) < .3 and w.length_squared() < .01:
			_still_time += dt
			if _still_time >= .4:
				_park_if_still.call_deferred()
		else:
			_still_time = 0.
	_rig.instruments(steering, _service or _handbrake > .15, _direction < 0)


func _steer(forward: float, dt: float) -> void:
	var speed := absf(forward)
	var fast := smoothstep(5.5, 24.0, speed)
	var slip := atan2(absf(_local_speed.x), maxf(speed, 4.0))
	var sliding := smoothstep(.065, .22, slip)
	var rate := lerpf(handling.steering_rate, 3.4, fast * .42)
	if _requested_steer * _steer_input < 0.0:
		rate *= 2.32
	elif absf(_requested_steer) < absf(_steer_input):
		rate *= 1.45
	rate *= 1.0 + .42 * sliding
	_steer_input = move_toward(_steer_input, _requested_steer, rate * dt)
	# Keep some immediate response near centre, then ease into full lock on
	# held input. The same curve softens the last part of the return to zero.
	var x := absf(_steer_input)
	var curve := x * x * (4.0 - 3.0 * x)
	var command := _steer_input * lerpf(1.0, curve, .68 * fast * (1.0 - sliding))
	# Limit full-lock curvature as speed builds, leaving some angle for tyre
	# slip and for countersteering when the rear axle is sliding.
	var limit := atan(handling.wheelbase * 11.6 * handling.grip / (speed * speed + 1.0))
	limit += .077 / (1.0 + .026 * speed) + .11 * _handbrake
	if _steer_input * _local_speed.x > 0.0:
		limit += sliding * minf(absf(_local_speed.x) * .046, .36)
	steering = command * minf(limit, handling.steering_lock)


func _transmission(forward: float, dt: float) -> void:
	var request := signf(_pedal)
	var speed := absf(forward)
	_service = request * forward < -.28
	if request != 0.0 and request != _direction:
		_service = true
		if speed < .54:
			_shift_wait += dt
			if _shift_wait >= .16:
				_direction = int(request)
				_shift_wait = 0.0
				_service = false
	else:
		_shift_wait = 0.0
	var cap := handling.top_speed if _direction > 0 else minf(11.0, handling.top_speed * .26)
	var engine := handling.acceleration if _direction > 0 else minf(4.0, .72 * handling.acceleration)
	var demand := 0.0
	if not _service and request == _direction:
		# Torque plateau, then a power-limited region and a soft speed limiter.
		var fraction := speed / cap
		demand = engine * _pedal / (1.0 + 1.7 * fraction * fraction)
		demand *= 1.0 - smoothstep(.91, 1.02, fraction)
		demand *= 1.0 - _handbrake * (1.0 - .38 * smoothstep(2.0, 9.0, speed))
	_thrust = move_toward(_thrust, demand, dt * (80.0 if _service else 35.0))


func _contact_force(wheel: Wheel, opposite: Wheel, speed: Vector3, axes: Basis, dt: float) -> Vector3:
	var n := wheel.normal
	var load := mass * wheel.static_share
	var spring := handling.spring * wheel.stroke
	if opposite.grounded:
		spring += .25 * handling.spring * (wheel.stroke - opposite.stroke)
	# Preload supports static corner weight at the exact GLB ride height.
	var support := load * clampf(9.81 + spring - handling.damper * speed.dot(n), 0.0, 59.0)
	var ahead := (axes.x * sin(wheel.angle) - axes.z * cos(wheel.angle)).slide(n).normalized()
	var across := ahead.cross(n)
	var longitudinal := speed.dot(ahead)
	var side := speed.dot(across)
	wheel.rolling_speed = longitudinal
	wheel.lateral_speed = side
	wheel.normal_load = support / (load * 9.81)
	var lock := 0.0 if wheel.front else _handbrake
	var coast := .13 + (.52 if absf(_pedal) < .01 else 0.0)
	var stopping := 10.5 if _service else coast
	if not _occupied:
		stopping = 5.8
	stopping += (9.0 if speed.length_squared() < 4.0 else 7.6) * lock
	if _handbrake > .5 and absf(longitudinal) < 1.5:
		stopping += 7.0
	var decel := clampf(longitudinal / (2.0 * dt), -stopping, stopping)
	var drive_force := mass * wheel.drive_share * _thrust * (1.0 - lock) - load * decel
	# A friction ellipse shares each contact's finite grip between acceleration,
	# service braking and cornering. The rear loses lateral authority under lock.
	var budget := support * handling.grip
	var along := clampf(drive_force, -.96 * budget, .94 * budget)
	var ratio := along / maxf(1.0, budget)
	var lateral_budget := budget * sqrt(maxf(0.0, 1.0 - ratio * ratio))
	lateral_budget *= (1.0 if wheel.front else 1.07) * (1.0 - .72 * lock)
	var slip := side / maxf(3.5, absf(longitudinal))
	var stiffness := 10.4 if wheel.front else 11.8
	var lateral := -lateral_budget * tanh(stiffness * slip)
	var skid := maxf(absf(slip), .42 * lock) * smoothstep(2.0, 7.0, speed.length())
	tyre_slip = maxf(tyre_slip, smoothstep(.115, .45, skid))
	return n * support + ahead * along + across * lateral


func _stabilise(state: PhysicsDirectBodyState3D, up: Vector3, forward: float, spin: Vector3, dt: float) -> void:
	# A bounded yaw moment helps catch an oversteering rear. The driver still
	# needs tyre grip: this never snaps the velocity to the direction of travel.
	var speed := absf(forward)
	var yaw := up.dot(spin)
	var slip := atan2(_local_speed.x, maxf(3.0, speed))
	var target := -forward * tan(steering) / handling.wheelbase
	var cap := 11.3 * handling.grip / maxf(6.5, speed) + .12 + .72 * _handbrake
	target = clampf(target, -cap, cap)
	var recovery := smoothstep(.06, .33, absf(slip))
	var gain := lerpf(1.4, 4.7, recovery) * (1.0 - .44 * _handbrake)
	var assist := (target - yaw) * gain
	assist -= signf(forward) * slip * recovery * (5.0 - 3.3 * _handbrake)
	assist *= minf(1.0, contacts * .30) * smoothstep(1.0, 5.0, speed)
	state.apply_torque_impulse(up * inertia.y * clampf(assist, -4.8, 4.8) * dt)
