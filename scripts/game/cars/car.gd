extends RigidBody3D

signal parking_pose_changed(parent_changed: bool)

## Car-local coordinates are identical to the vehicle catalogue: origin on the
## road, +X right, -Z forward. Inputs never directly rotate or translate the car.
const Catalogue := preload("res://scripts/vehicles/vehicle_catalog.gd")
const Handling := preload("res://scripts/game/cars/handling.gd")
const Rig := preload("res://scripts/game/cars/rig.gd")
const Wheel := preload("res://scripts/game/cars/wheel.gd")
const HullContact := preload("res://scripts/game/cars/hull_contact.gd")
const MotorAudio := preload("res://scripts/game/cars/motor_audio.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const PARKING_THRESHOLD := .35 # m/s of velocity change at the parked car
const MAX_OVERLAP := .32 # m of bumper travel into another chassis per tick
## Idle and full-scale RPM for the engine profiles used by MotorAudio.
## These calibrate the instruments. The recordings carry no crank telemetry.
const RPM_RANGES := {
	"compact": Vector2(850, 6800), "sedan": Vector2(750, 6500),
	"rally": Vector2(1000, 8200), "sport": Vector2(900, 7800),
	"super": Vector2(950, 9000), "heritage": Vector2(750, 5900),
	"ute": Vector2(700, 5800), "van": Vector2(750, 5200),
	"mesa": Vector2(700, 4400), "sweeper": Vector2(800, 3600),
	"diesel": Vector2(700, 3400), "bus": Vector2(650, 2900),
}

var handling: Handling
# Visible wheels can leave the scene while the suspension keeps running.
# Only moving vehicles need tyre queries and wheel integrators.
var _wheels: Array[Wheel] = []
var wheels: Array[Wheel]:
	get:
		if _rig:
			if _rig.proxy and not _rig.visuals:
				_rig.restore()
			if _wheels.is_empty():
				_prepare_axles()
		return _wheels
var contacts := 0
var steering := 0.0
var tyre_slip := 0.0
var impact_recovery: float:
	get:
		return _impact.recovery
## The sound and instruments share one estimate of engine speed. Gear selection
## for the display never changes wheel torque or the direction of travel.
var gear: int:
	get:
		if not _occupied:
			return 0
		return -1 if _direction < 0 else _audio._gear + 1
var revs: float:
	get:
		if not _occupied:
			return 0.0
		var ratio := absf(_local_speed.z) / handling.top_speed if handling.electric else _audio._rpm
		return clampf(ratio, 0.0, 1.0)
var rpm: float:
	get:
		if not _occupied or handling.electric:
			return 0.0
		var span: Vector2 = RPM_RANGES.get(_audio._profile, RPM_RANGES.sedan)
		return remap(revs, MotorAudio.IDLE, 1.0, span.x, span.y)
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
var _impact := HullContact.new()
var _sweep: PhysicsShapeQueryParameters3D


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED or what == NOTIFICATION_TRANSFORM_CHANGED:
		parking_pose_changed.emit(false)
	elif what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE:
		parking_pose_changed.emit(true)


func configure(model_id: String, parked := false) -> void:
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
	physics_material_override.friction = .040
	physics_material_override.bounce = 0.
	_rig = Rig.new(self, model, parked)
	if _rig.proxy:
		_rig.assembled.connect(_bind_wheels)


func _bind_wheels() -> void:
	for i in _wheels.size():
		var wheel := _wheels[i]
		wheel.wheel = _rig.wheels[i]
		wheel.show_pose()


func release_parked_details() -> bool:
	if not freeze or _occupied or not _rig.can_release():
		return false
	if _audio:
		_audio.dispose()
		_audio = null
	for wheel in _wheels:
		wheel.wheel = null
	_rig.release()
	return true


func _prepare_axles() -> void:
	var model := Catalogue.model(_model_id)
	_sweep = PhysicsShapeQueryParameters3D.new()
	_sweep.shape = _rig._hull.shape
	_sweep.collision_mask = 2
	_sweep.exclude = [get_rid()]
	# A remote impact can wake the chassis during the physics solver.
	# Use the authored mounts without editing the scene tree in that callback.
	for i in model.wheel_positions.size():
		var mount: Vector3 = model.wheel_positions[i]
		var node := _rig.wheels[i] if not _rig.wheels.is_empty() else null
		var front := mount.z < 0
		var weight := handling.front_weight if front else 1.0 - handling.front_weight
		var drive_weight := handling.front_drive if front else 1.0 - handling.front_drive
		_wheels.append(Wheel.new(node, get_rid(), .5 * weight, .5 * drive_weight, model.tire, mount))


func _ready() -> void:
	set_physics_process(_rig != null and _rig.door != null and _rig.door.moving())


func prepare_audio() -> void:
	if _wheels.is_empty():
		_prepare_axles()
	if not _audio:
		_audio = MotorAudio.new(self, _model_id)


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
		prepare_audio()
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
		# Wheel torque falls with speed and rear lock. An open intake remains
		# audible through both, but braking to change direction is not throttle.
		var request := absf(_pedal) if not _service and signf(_pedal) == _direction else 0.0
		_audio.update(delta, self, absf(_local_speed.z) / handling.top_speed,
			request, absf(_thrust) / handling.acceleration, _handbrake, _direction < 0)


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
	_impact.reset()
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
	for wheel in _wheels:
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
	var arm := offset - global_basis * center_of_mass
	_impact.traffic(impulse / mass, arm.cross(impulse).y / inertia.y)


func _release_parking(impulse: float) -> void:
	# The parked Suntrail provides a walkable floor, ramp and cabin.
	if _rig.door or impulse < PARKING_THRESHOLD * mass:
		return
	if _wheels.is_empty():
		_prepare_axles()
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
		# A second active car may not yet have received its node transform
		# this tick. Use the same solver instant for both sides of the pair.
		var peer := PhysicsServer3D.body_get_direct_state(other.get_rid()) if not other.freeze else null
		# A previous pair in this sweep may already have absorbed momentum.
		var relative := state.linear_velocity - (peer.linear_velocity if peer else other.linear_velocity)
		if not other.freeze and relative.length() * state.step < MAX_OVERLAP:
			continue
		_vehicle_contact(state, other, relative, peer.transform if peer else other.global_transform)


func _vehicle_contact(state: PhysicsDirectBodyState3D, other: RigidBody3D, relative: Vector3, pose: Transform3D) -> void:
	# Project both footprints onto their four face normals. Only closing speed
	# on the nearest face releases a parked car, never a fast parallel pass.
	var a := state.transform.basis
	var b := pose.basis
	var other_size: Vector3 = other._rig.half_size
	var next := pose.origin - state.transform.origin - relative * state.step
	var depth := INF
	var normal := Vector3.ZERO
	for face: Vector3 in [a.x, a.z, b.x, b.z]:
		var axis := face.slide(Vector3.UP).normalized()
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
		_impact.reset()
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


func _catch_spin(state: PhysicsDirectBodyState3D, support: float) -> void:
	# Dampen the burst of impact yaw while the tyres regain grip. Don't
	# resist the initial rotation that aligns a bumper with a sliding wall.
	var up := state.transform.basis.y
	var spin := state.angular_velocity.dot(up)
	# Preserve yaw the driver requests, up to what grip can sustain.
	var cornering := handling.grip * 9.81 / maxf(6., absf(_local_speed.z))
	var request := clampf(_local_speed.z * tan(steering) / handling.wheelbase, -cornering, cornering)
	spin -= clampf(request, minf(spin, 0.), maxf(spin, 0.))
	var gain := impact_recovery * minf(1., support) * (1. - .75 * _handbrake)
	if spin * _local_speed.x * _local_speed.z > 0.:
		# Ease up when yaw already reduces the slip. At a standstill tiny
		# changes in forward speed must not switch that assistance on and off.
		var correcting := smoothstep(.25, 2., absf(_local_speed.z)) * smoothstep(.05, .6, absf(_local_speed.x))
		gain *= lerpf(1., .45 * smoothstep(.3, 1.2, absf(spin)), correcting)
	var loss := spin * (1. - exp(-19. * gain * state.step))
	var limit := 30. * state.step * gain
	state.apply_torque_impulse(-up * inertia.y * clampf(loss, -limit, limit))


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if freeze:
		return
	# Physics can commit a new pose with transform notifications suppressed.
	parking_pose_changed.emit(false)
	if _wheels.is_empty():
		_prepare_axles()
	var against_wall := _impact.resolve(self, state, _steer_input)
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
	for wheel in _wheels:
		wheel.sample(space, pose, steering, handling.wheelbase)
		if wheel.grounded:
			contacts += 1
	var com := pose.basis * center_of_mass
	# A ray can still touch the road when its spring has fully unloaded.
	var support := 0.
	for i in _wheels.size():
		var wheel := _wheels[i]
		if wheel.grounded:
			var speed := v + w.cross(wheel.offset - com)
			wheel.prepare(handling, _wheels[i ^ 1], speed, dt)
			support += wheel.static_share * wheel.normal_load
	for i in _wheels.size():
		var wheel := _wheels[i]
		if wheel.grounded:
			var force := _contact_force(wheel, _wheels[i ^ 1], wheel.velocity, pose.basis, dt, support)
			state.apply_impulse(force * dt, wheel.offset)
		wheel.animate(dt, 0.0 if wheel.front else _handbrake)
	if contacts >= 2 and _occupied:
		_stabilise(state, pose.basis.y, forward, w, dt, support)
	if contacts >= 2 and impact_recovery > 0. and not against_wall:
		_catch_spin(state, support)
	# Aerodynamic drag remains in the air. Downforce only acts close to the road.
	var drag := -v * v.length() * .00048
	if contacts >= 2:
		drag -= pose.basis.y * minf(3.2, .00084 * forward * forward)
	state.apply_central_impulse(drag * mass * dt)
	_wake_ahead(state)
	_impact.remember(state)
	if not _occupied:
		if v.slide(Vector3.UP).length_squared() < .01 and absf(v.y) < .3 and w.length_squared() < .01:
			_still_time += dt
			if _still_time >= .4:
				_park_if_still.call_deferred()
		else:
			_still_time = 0.
	_rig.instruments(steering, _service or _handbrake > .15, _direction < 0)


func _steer(forward: float, dt: float) -> void:
	var speed := Vector2(forward, _local_speed.x).length()
	var fast := smoothstep(3.0, 17.0, speed)
	var slip := atan2(absf(_local_speed.x), maxf(absf(forward), 4.0))
	var sliding := smoothstep(.045, .18, slip) * smoothstep(5.0, 12.0, speed)
	var rate := lerpf(handling.steering_rate, 3.8, fast * .40) * 1.10
	# At road speed give the last part of the rack more travel and centre
	# faster on release. The first few frames of a tap stay near centre.
	var sweep := smoothstep(13., 25., forward)
	if _requested_steer * _steer_input < 0.0:
		rate *= 2.7 + .25 * sweep
	elif absf(_requested_steer) < absf(_steer_input):
		rate *= 1.6 + .40 * sweep
	rate *= 1.0 + .38 * sliding
	_steer_input = move_toward(_steer_input, _requested_steer, rate * dt)
	# Small taps trim the line. In a slide the front wheels need to reach
	# the direction of travel promptly, even before full opposite lock.
	var curve := smoothstep(.10, .94 + .06 * sweep, absf(_steer_input))
	var command := _steer_input * lerpf(1.0, curve, .82 * fast * (1.0 - sliding))
	var limit := atan(handling.wheelbase * 11.2 * handling.grip / (speed * speed + 1.0))
	limit += .072 / (1.0 + .026 * speed) + .06 * _handbrake
	limit *= 1.0 + .20 * sweep * smoothstep(.56, .96, absf(command))
	# Keep full parking lock. At speed the steering axle trails in reverse.
	var lock := handling.steering_lock * (1.0 - .41 * smoothstep(3., 8., -forward))
	steering = command * minf(limit, lock)
	if _steer_input * _local_speed.x > 0.0:
		var opposite := clampf(command * 1.65, -1.0, 1.0)
		steering = lerpf(steering, opposite * minf(slip + .04, lock), sliding)


func _transmission(forward: float, dt: float) -> void:
	var request := signf(_pedal)
	var speed := absf(forward)
	_service = request * forward < -.28
	if request != 0.0 and request != _direction:
		_service = true
		if speed < .35:
			_shift_wait += dt
			if _shift_wait >= .16:
				_direction = int(request)
				_shift_wait = 0.0
				_service = false
		else:
			_shift_wait = 0.0
	else:
		_shift_wait = 0.0
	if _service:
		_thrust = 0.0
		return
	var cap := handling.top_speed if _direction > 0 else minf(11.0, handling.top_speed * .26)
	var engine := handling.acceleration if _direction > 0 else minf(4.0, .72 * handling.acceleration)
	var demand := 0.0
	if request == _direction:
		# Torque plateau, then a power-limited region and a soft speed limiter.
		var fraction := speed / cap
		demand = engine * _pedal / (1.0 + 1.7 * fraction * fraction)
		demand *= 1.0 - smoothstep(.91, 1.02, fraction)
		demand *= 1.0 - _handbrake * (1.0 - .38 * smoothstep(2.0, 9.0, speed))
	var rise := .10 if handling.electric else .17
	var response := rise if absf(demand) > absf(_thrust) else .075
	_thrust = move_toward(_thrust, demand, dt * handling.acceleration / response)


func _contact_force(wheel: Wheel, opposite: Wheel, speed: Vector3, axes: Basis,
		dt: float, total_load: float) -> Vector3:
	var n := wheel.normal
	var load := mass * wheel.static_share
	var support := load * 9.81 * wheel.normal_load
	var ahead := (axes.x * sin(wheel.angle) - axes.z * cos(wheel.angle)).slide(n).normalized()
	var across := ahead.cross(n)
	var longitudinal := speed.dot(ahead)
	var side := speed.dot(across)
	wheel.rolling_speed = longitudinal
	wheel.lateral_speed = side
	if wheel.normal_load <= 0.0:
		return Vector3.ZERO
	var lock := 0.0 if wheel.front else _handbrake
	var hold := 0.0
	if _service or _handbrake > .5 or absf(_pedal) < .01:
		hold = 1.0 - smoothstep(.08, .9, Vector2(longitudinal, side).length())
	var stopping := handling.coast if absf(_pedal) < .01 else .13
	# Brake pressure follows the instantaneous wheel load, including pitch.
	if _service:
		stopping = absf(_pedal) * handling.grip * 9.81 * wheel.normal_load
	if not _occupied:
		stopping = 5.8
	stopping += 7.6 * lock + 3.2 * hold
	var decel := clampf(longitudinal * .45 / dt - 9.81 * ahead.y * hold, -stopping, stopping)
	# Bias torque towards the loaded wheel in a turn, but unload the
	# differential over a kerb to avoid steering on a single driven tyre.
	var split := 2.0 * wheel.normal_load / maxf(.01, wheel.normal_load + opposite.normal_load)
	var bump := maxf(wheel.bump, opposite.bump) if opposite.grounded else 1.0
	var bias := lerpf(lerpf(1.0, split, .65), minf(1.0, 1.4 * opposite.normal_load), bump)
	var drive := mass * wheel.drive_share * _thrust * (1.0 - lock) * bias
	var pressure := clampf(1.0 + .06 * (1.0 - wheel.normal_load), .85, 1.05)
	var budget := support * handling.grip * pressure * wheel.surface_grip
	var split_surface := opposite.grounded and opposite.surface_grip != wheel.surface_grip
	var traction := .96
	# Keep the stronger half of a driven axle from pulling the nose off
	# course. The service brakes can use the full grip on either side.
	if not _service and split_surface and opposite.surface_grip < wheel.surface_grip:
		traction *= lerpf(1.0, opposite.surface_grip / wheel.surface_grip, .9)
	var slip := side / maxf(3.5, absf(longitudinal))
	var sweep := smoothstep(13., 25., -_local_speed.z)
	var corner := (12.1 if wheel.front else 13.3) * (1.0 + .18 * sweep) * slip
	# Keep room in the friction ellipse for steering and recovery. Strong
	# rear drive can consume this reserve under power in a sustained bend.
	var reserve := .78 if wheel.front else .88
	if not wheel.front and not _service:
		var power := handling.power_oversteer(-_local_speed.z, _pedal, _steer_input, _local_speed.x)
		reserve = lerpf(reserve, .38, power * (1.0 - impact_recovery))
	reserve = lerpf(reserve, .94, maxf(impact_recovery, bump)) * absf(tanh(corner)) * (1.0 - lock)
	var limit := budget * minf(traction, sqrt(1.0 - reserve * reserve))
	var along := clampf(drive - load * decel, -limit, limit)
	# Keep small-angle stiffness as torque rises. A tyre near its drive
	# limit reaches saturation earlier but still corrects small deviations.
	var ratio := along / maxf(1.0, budget)
	var remaining := sqrt(1.0 - ratio * ratio)
	var lateral_budget := budget * remaining
	lateral_budget *= 1.0 + handling.corner_grip * sweep
	lateral_budget *= (1.0 if wheel.front else 1.06) * (1.0 - .72 * lock)
	var lateral := -lateral_budget * tanh(corner / remaining)
	if _service and split_surface and opposite.normal_load > .05:
		# Estimate brake pull by comparing the same load on both surfaces.
		# Split the correction between the tyres. Use each axle's share of
		# the actual weight, including brake dive and aerodynamic downforce.
		var other_limit := limit * opposite.surface_grip / wheel.surface_grip
		var other_brake := clampf(-load * decel, -other_limit, other_limit)
		var moment := wheel.mount.x * (along - other_brake)
		var gain := 1.0 - smoothstep(.02, .38, absf(_steer_input))
		gain *= 1.0 - _handbrake
		var axle_load := wheel.static_share * (wheel.normal_load + opposite.normal_load)
		var trim := .5 * moment * gain * total_load / (maxf(.25, axle_load) * handling.wheelbase)
		lateral = clampf(lateral + (trim if wheel.front else -trim), -lateral_budget, lateral_budget)
	if hold > 0.0:
		var static_force := load * (9.81 * across.y - side * .45 / dt)
		lateral = lerpf(lateral, clampf(static_force, -lateral_budget, lateral_budget), hold)
	var skid := maxf(absf(slip), .42 * lock) * smoothstep(2.0, 7.0, speed.length())
	tyre_slip = maxf(tyre_slip, smoothstep(.115, .45, skid))
	return n * support + ahead * along + across * lateral


func _stabilise(state: PhysicsDirectBodyState3D, up: Vector3, forward: float, spin: Vector3, dt: float, support: float) -> void:
	# Limit sustained yaw by the lateral acceleration the road can supply.
	# A locked rear or a deliberate power slide may turn past that rate
	# briefly. On lift or opposite lock the full restoring moment returns.
	var speed := Vector2(forward, _local_speed.x).length()
	var slip := atan2(_local_speed.x, maxf(3.0, absf(forward)))
	var power := handling.power_oversteer(forward, _pedal, _requested_steer, _local_speed.x)
	power *= 1.0 - impact_recovery
	var target := -forward * tan(steering) / handling.wheelbase
	var cap := 10.6 * handling.grip / maxf(6.5, speed)
	var lift := smoothstep(.08, .20, absf(slip)) * (1.0 - maxf(absf(_pedal), _handbrake))
	cap *= 1.0 + .18 * power - .28 * _handbrake - .45 * lift
	target = clampf(target, -cap, cap)
	var recovery := smoothstep(.05, .20, absf(slip) - .11 * power)
	# Opposite lock first catches the rear. It commands a new turn as the
	# tyres line up with the chassis, avoiding a second flick on recovery.
	if steering * slip > 0.0:
		target *= 1.0 - recovery
	var gain := lerpf(1.9, 5.8, maxf(recovery, _handbrake))
	var assist := (target - up.dot(spin)) * gain
	# A broadside shove has no clear direction of travel. Dampen yaw,
	# but don't pick a direction to turn from a tiny forward velocity.
	var direction := signf(forward) * smoothstep(1.0, 5.0, absf(forward))
	assist -= direction * slip * recovery * (6.0 + 5.0 * _handbrake)
	var authority := minf(1.0, support) * smoothstep(1.0, 5.0, speed)
	state.apply_torque_impulse(up * inertia.y * clampf(assist, -5.2, 5.2) * authority * dt)
