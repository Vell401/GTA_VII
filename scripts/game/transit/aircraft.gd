extends "res://scripts/game/transit/carrier.gd"

const Aircraft := preload("res://scripts/aircraft/aircraft_library.gd")
const RotorFlight := preload("res://scripts/game/transit/rotor_flight.gd")
const WingFlight := preload("res://scripts/game/transit/wing_flight.gd")
const Motion := preload("res://scripts/game/vehicle_motion.gd")
const MAX_STEP := 1.0 / 120.0
const SKIN := 0.002
const LANDING_UP := 0.78
const SWEEP_PADDING := 0.05

## Speeds in m/s, accelerations in m/s², angles and rates in degrees.
## Gear is the distance from the origin to the back of the main tyres.
const AIRFRAMES := {
	"aster_sj90": {"speed": 88.0, "thrust": 7.8, "takeoff": 32.0, "gear": 1.968,
			"spool": 0.90, "response": 4.7, "pitch": 37.0, "yaw": 15.0, "roll": 77.0,
			"eye": Vector3(-0.30, 2.36, -5.29), "door": Vector3(-3.42, 0, -4.11),
			"distance": 26.0, "height": 7.6, "clearance": 8.6},
	"cinder_m1": {"speed": 75.0, "thrust": 9.5, "takeoff": 22.0, "gear": 0.828,
			"spool": 1.18, "response": 5.9, "pitch": 51.0, "yaw": 20.0, "roll": 105.0,
			"eye": Vector3(0, 1.53, -0.39), "door": Vector3(-1.56, 0, -1.36),
			"distance": 10.1, "height": 3.2, "clearance": 3.4},
	"marisma_h7": {"speed": 44.0, "thrust": 7.1, "climb": 9.1, "yaw": 59.0,
			"spool": 0.98, "response": 4.6, "cyclic": 52.0, "tilt": 32.0,
			"eye": Vector3(0.58, 2.29, -2.35), "door": Vector3(2.78, 0, -0.45),
			"distance": 22.0, "height": 6.2, "clearance": 4.5},
	"oriole_h3": {"speed": 37.0, "thrust": 8.7, "climb": 10.4, "yaw": 73.0,
			"spool": 1.18, "response": 5.8, "cyclic": 64.0, "tilt": 36.0,
			"eye": Vector3(0.12, 1.72, -1.94), "door": Vector3(-2.35, 0, -2.91),
			"distance": 15.0, "height": 4.5, "clearance": 3.0},
}

var grounded := true
var _frame: Dictionary
var _rotorcraft := false
var _points: Array[Vector3] = []
var _parts: Dictionary[String, Node3D] = {}
var _wheels: Array[Node3D] = []
var _door: Motion
var _gear: Motion
var _hold_gear_down := false
var _engine := 0.0
var _altitude := 0.0
var _over_ground := true
var _crashed := false
var _rotor: RotorFlight
var _wing: WingFlight
var _down := PhysicsRayQueryParameters3D.new()
var _sweep := PhysicsShapeQueryParameters3D.new()
var _cover := BoxShape3D.new()


func configure(model_id: String) -> void:
	_frame = AIRFRAMES[model_id]
	_rotorcraft = _frame.has("climb")
	_down.collision_mask = collision_mask
	_down.exclude = [get_rid()]
	_sweep.shape = _cover
	_sweep.exclude = [get_rid()]
	_reset_flight()
	sound = TransitAudio.new(self, "rotor" if _rotorcraft else "jet", model_id)
	_load_model(Aircraft.MODELS[model_id].path, "AircraftCollision")
	_points.append(_frame.door)
	if model_id in ["oriole_h3", "cinder_m1"]:
		_points.append(_frame.door * Vector3(-1, 1, 1))
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_parts[part.name] = part
		if "Wheel" in part.name:
			_wheels.append(part)
	if _rotorcraft:
		# Protect the full rotor disc from contact with walls during hover.
		var radius := 6.86 if model_id == "marisma_h7" else 4.77
		var disc := CylinderShape3D.new()
		disc.height = 0.094
		disc.radius = radius
		var hub := CollisionShape3D.new()
		hub.position = _parts.MainRotor.position
		hub.shape = disc
		add_child(hub)
	var clips := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_door = Motion.new(clips, &"OpenDoor")
	if clips.has_animation(&"RetractGear"):
		_gear = Motion.new(clips, &"RetractGear")
	for child in get_children():
		if child is CollisionShape3D and child.has_meta(&"follows"):
			_door.bind(child, child.get_meta(&"follows"))
			if _gear:
				_gear.bind(child, child.get_meta(&"follows"))
	_door.reset(1.0)
	set_physics_process(false)


func camera_info() -> Dictionary:
	return {"eye": _frame.eye, "target": Vector3(0, _frame.eye.y, 0),
			"distance": _frame.distance, "height": _frame.height}


func flight_info() -> Dictionary:
	return {"rotorcraft": _rotorcraft, "grounded": grounded, "altitude": _altitude,
			"gear": _gear.amount if _gear else -1.0, "gear_down": _gear != null and _gear.target == 0.,
			"vertical_speed": velocity.y, "power": _rotor.power if _rotorcraft else _wing.power,
			"stall": not _rotorcraft and not grounded and not _crashed and _wing.stalled,
			"crashed": _crashed,
			"takeoff_kmh": _frame.get("takeoff", 0.0) * 3.6, "target_speed_kmh": _frame.speed * 3.6}


func access_points() -> Array[Vector3]:
	return _points


func can_exit() -> bool:
	return grounded and speed_kmh() <= 1.8


func set_driver(active: bool) -> void:
	super.set_driver(active)
	_door.target = 0.0 if active else 1.0
	# The pilot advances occupied aircraft. After exit finish opening the
	# entrance even if the engine never started.
	set_physics_process(not active and (_door.moving() or _engine > 0.0))
	if active and _rotorcraft:
		_rotor.rpm = _engine


func reset_at(pose: Transform3D) -> void:
	super.reset_at(pose)
	_door.reset(0. if driven else 1.)
	_hold_gear_down = false
	if _gear:
		_gear.reset(0.)


func can_toggle_door() -> bool:
	return grounded and not _crashed and speed_kmh() < .5 and (_rotorcraft or _wing.power < .05)


func toggle_door() -> void:
	if can_toggle_door():
		_door.target = 1.0 - _door.target
		if not driven:
			set_physics_process(true)


func toggle_gear() -> void:
	if _gear and not grounded and not _crashed:
		_hold_gear_down = _gear.target > 0.


func _update_gear(dt: float) -> void:
	if not _gear:
		return
	if grounded:
		_hold_gear_down = false
		if _gear.amount != 0.:
			_gear.reset(0.)
		return
	# Start the approach early enough for a full extension at the current
	# descent speed. Separate climb and landing heights avoid hunting in hover.
	var sink := maxf(0., -velocity.y)
	if _hold_gear_down or _altitude < 6.0 + 2.8 * sink:
		_gear.target = 0.
	elif _altitude >= 12.0 and sink < .45:
		_gear.target = 1.
	var rate := 1.0
	if _gear.target == 0.:
		rate = maxf(rate, _gear.amount * _gear.duration() * sink / maxf(.1, _altitude - 1.5))
	_gear.advance(dt, rate)


func _advance_door(delta: float, rate := 1.0) -> void:
	if not _door.moving():
		return
	var opening := _door.target > 0.0
	if _door.amount == 0.0 or _door.amount == 1.0:
		sound.door(self, _frame.door, opening, false)
	_door.advance(delta, rate)
	if not _door.moving():
		sound.door(self, _frame.door, opening, true)


func _physics_process(delta: float) -> void:
	_advance_door(delta)
	_engine = move_toward(_engine, 0.0, 0.41 * delta)
	_spin(delta)
	if is_zero_approx(_engine) and not _door.moving():
		set_physics_process(false)


func _reset_flight() -> void:
	if _rotorcraft:
		_rotor = RotorFlight.new(_frame)
	else:
		_wing = WingFlight.new(_frame)


func _stop() -> void:
	super._stop()
	_reset_flight()
	_altitude = 0.0
	_over_ground = true
	_crashed = false
	grounded = true
	if driven:
		_engine = 0.0
	_trim_surfaces()


func drive(controls: Dictionary, delta: float) -> void:
	if not driven or delta <= 0.0:
		return
	var depart: bool = not grounded or controls.get("lift", 0.) > 0. or controls.get("throttle", 0.) > 0.
	if depart:
		_door.target = 0.
	# Keep short taps, rotations and narrow obstacle sweeps consistent at
	# different physics tick rates. Bound recovery work after a long pause.
	var steps := clampi(ceili(delta / MAX_STEP), 1, 16)
	var dt := minf(MAX_STEP, delta / steps)
	for i in steps:
		if _crashed:
			_engine = move_toward(_engine, 0.0, 0.8 * dt)
			continue
		# With power applied finish securing the entrance during engine spool-up.
		_advance_door(dt, maxf(1., _door.duration() * _frame.spool) if depart else 1.)
		var pose: Basis
		if _rotorcraft:
			pose = _rotor.step(self, controls, grounded, _altitude if _over_ground else INF, dt)
			_engine = _rotor.rpm
		else:
			pose = _wing.step(self, controls, grounded, dt)
			_engine = move_toward(_engine, 0.23 + 0.77 * _wing.power, 1.35 * dt)
		# Allow spool-up during boarding, but keep the stair off the tarmac
		# and the glazing latched before rolling or lifting.
		if grounded and _door.amount > 0.:
			velocity = Vector3.ZERO
			pose = global_basis
		_update_gear(dt)
		_move(pose, dt)
	if _gear:
		sound.gear(delta, _gear.moving() and not _crashed, _gear.target == 0.0)
	_trim_surfaces()
	_spin(delta)
	if _rotorcraft:
		sound.mix_rotor(delta, velocity.length() / _frame.speed, _engine, _rotor.power, _altitude, velocity.y)
	else:
		sound.mix_jet(delta, velocity.length() / _frame.speed, _engine, grounded,
				velocity.dot(global_basis.x), velocity.dot(global_basis.y))


func _target_pose(attitude: Basis, dt: float) -> Transform3D:
	var pose := Transform3D(attitude, global_position)
	if not _rotorcraft:
		if grounded:
			# Rotate about the tyres, not the model origin. This keeps both
			# the imported boxes and the visible main wheels on the runway.
			pose.origin.y += (global_basis.z.y - attitude.z.y) * _frame.gear
		elif _over_ground and velocity.y < 0.0 and attitude.y.y > LANDING_UP and _altitude < _frame.clearance:
			var flat := _level(attitude)
			var angle := flat.get_rotation_quaternion().angle_to(attitude.get_rotation_quaternion())
			var allowed := atan2(maxf(0.0, _altitude + velocity.y * dt), _frame.clearance)
			if angle > allowed:
				pose.basis = flat.slerp(attitude, allowed / angle)
	return pose


func _overlaps(space: PhysicsDirectSpaceState3D, pose: Transform3D, bounds: AABB, limit := 1) -> Array[Dictionary]:
	_cover.size = bounds.size
	_sweep.transform = pose.translated_local(bounds.get_center())
	return space.intersect_shape(_sweep, limit)


func _part_bounds(id: int) -> AABB:
	var shape := shape_owner_get_shape(id, 0)
	var size: Vector3
	if shape is BoxShape3D:
		size = shape.size
	elif shape is CylinderShape3D:
		size = Vector3(2.0 * shape.radius, shape.height, 2.0 * shape.radius)
	else:
		return AABB()
	return shape_owner_get_transform(id) * AABB(-0.5 * size, size)


# null means clear flight. Use the complete aircraft on approach or whenever
# the imported one-shape-per-owner layout cannot be safely narrowed.
func _motion_body(pose: Transform3D, lateral: Vector3, drop: float) -> CharacterBody3D:
	if grounded or (_over_ground and _altitude < _frame.clearance):
		return self
	# In the proposed body frame, include the corner between the horizontal
	# and vertical sweeps. Their projections can have opposite signs.
	var inverse := pose.affine_inverse()
	var previous := inverse * global_transform
	var corner := inverse.basis * lateral
	var path := AABB().expand(corner).expand(corner + inverse.basis * (Vector3.UP * drop))
	var parts: Array[AABB] = []
	var whole := AABB()
	for id in get_shape_owners():
		if is_shape_owner_disabled(id):
			continue
		if shape_owner_get_shape_count(id) != 1:
			return self
		var part := _part_bounds(id)
		if not part.has_volume():
			return self
		var swept := AABB(part.position + path.position, part.size + path.size)
		swept = swept.merge(previous * part).grow(SWEEP_PADDING)
		whole = whole.merge(swept)
		parts.append(swept)
	if parts.is_empty():
		return self
	var space := get_world_3d().direct_space_state
	_sweep.collision_mask = collision_mask
	if _overlaps(space, pose, whole).is_empty():
		return null
	# A facade may be in the empty corner between the wing and the nose.
	for part in parts:
		if not _overlaps(space, pose, part).is_empty():
			if not get_collision_exceptions().is_empty():
				return self
			var probe := CharacterBody3D.new()
			probe.collision_layer = 0
			probe.collision_mask = collision_mask
			probe.motion_mode = motion_mode
			probe.add_collision_exception_with(self)
			add_child(probe, false, Node.INTERNAL_MODE_BACK)
			probe.top_level = true
			return probe
	return null


# Rebuild the candidate set after a rejected rotation or a shortened slide.
# The temporary body borrows the original shapes only for this substep.
func _select_parts(body: CharacterBody3D, pose: Transform3D, motion: Vector3) -> CharacterBody3D:
	if not body or body == self:
		return body
	var rid := body.get_rid()
	PhysicsServer3D.body_clear_shapes(rid)
	body.global_transform = pose
	var space := get_world_3d().direct_space_state
	var shift := pose.basis.inverse() * motion
	for id in get_shape_owners():
		if is_shape_owner_disabled(id):
			continue
		var part := _part_bounds(id)
		var swept := part.merge(AABB(part.position + shift, part.size)).grow(SWEEP_PADDING)
		var matches := _overlaps(space, pose, swept, 2)
		if matches.is_empty():
			continue
		# A proxy cannot inherit another body's exception for this aircraft.
		var other := matches[0].collider as PhysicsBody3D
		if matches.size() > 1 or not other or self in other.get_collision_exceptions():
			return self
		var shape := shape_owner_get_shape(id, 0)
		PhysicsServer3D.body_add_shape(rid, shape.get_rid(), shape_owner_get_transform(id))
	return body if PhysicsServer3D.body_get_shape_count(rid) > 0 else null


func _advance(probe: CharacterBody3D, motion: Vector3) -> KinematicCollision3D:
	var body := _select_parts(probe, global_transform, motion)
	if not body:
		global_position += motion
		return null
	var hit := body.move_and_collide(motion, false, 0.001)
	if body != self:
		# Even without a hit the native solver can apply contact recovery.
		var travel := body.global_position - global_position
		var nearest := Geometry3D.get_closest_point_to_segment(travel, Vector3.ZERO, motion)
		if travel.distance_to(nearest) > SWEEP_PADDING * 0.5:
			return move_and_collide(motion, false, 0.001)
		global_position = body.global_position
	return hit


func _move(attitude: Basis, dt: float) -> void:
	var pose := _target_pose(attitude, dt)
	var lateral := Vector3(velocity.x, 0, velocity.z) * dt
	var drop := velocity.y * dt
	var probe := _motion_body(pose, lateral, drop)
	var body := _select_parts(probe, pose, Vector3.ZERO)
	if not body or not body.test_move(pose, Vector3.ZERO, null, 0.0001, true):
		global_transform = pose
	# A wall may catch the rotor disc or a wingtip. Resolve its normal
	# component without cancelling the descent or lateral momentum.
	var hit := _advance(probe, lateral)
	if hit:
		var normal := hit.get_normal()
		normal.y = 0.0
		if not normal.is_zero_approx():
			velocity = velocity.slide(normal.normalized())

	# Sea level is a valid altimeter reference, but open water provides
	# neither wheel support nor a landing flare.
	_down.from = global_position + Vector3.UP * 0.08
	_down.to = global_position + Vector3.DOWN * 1300.0
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(_down)
	_over_ground = not floor_hit.is_empty()
	var surface: float = floor_hit.position.y if _over_ground else 0.0
	if grounded and drop <= 0.0:
		drop = -0.035
	var touchdown := false
	if drop <= 0.0 and _over_ground and floor_hit.normal.y > 0.995:
		var gap := global_position.y - surface - SKIN
		if not _rotorcraft and grounded:
			gap += global_basis.z.y * _frame.gear
		if -drop >= gap:
			drop = -gap
			touchdown = true
	var contact := _advance(self if touchdown else probe, Vector3.UP * drop)
	var was_grounded := grounded
	grounded = touchdown or (contact != null and drop <= 0.0 and contact.get_normal().y > 0.65)
	if probe and probe != self:
		probe.free()
	if contact or touchdown:
		velocity.y = 0.0
	if grounded and not _rotorcraft and global_basis.y.y <= LANDING_UP:
		# A wingtip or the roof hit first. Do not flip the aircraft upright
		# or unlock the doors as if it had landed on its wheels.
		grounded = false
		_crashed = true
		sound.event("crash", -7)
		_wing.power = 0.0
		velocity = Vector3.ZERO
	elif grounded and not was_grounded:
		if drop < -.0001 or velocity.length() > 2.0:
			sound.event("skids" if _rotorcraft else "touch", -11)
		var upright := Transform3D(_level(global_basis), global_position)
		if not test_move(upright, Vector3.ZERO, null, 0.0001, true):
			global_basis = upright.basis
	_altitude = 0.0 if grounded else maxf(0.0, global_position.y - surface)


static func _level(attitude: Basis) -> Basis:
	var course := Vector3(-attitude.z.x, 0.0, -attitude.z.z)
	if course.is_zero_approx():
		course = Vector3.UP.cross(attitude.x)
	return Basis.looking_at(course.normalized())


func _trim_surfaces() -> void:
	if not _parts.has("AileronL"):
		return
	_parts.AileronL.rotation.x = _wing.stick.z * 0.29
	_parts.AileronR.rotation.x = -_wing.stick.z * 0.29
	_parts.ElevatorL.rotation.x = -_wing.stick.x * 0.26
	_parts.ElevatorR.rotation.x = -_wing.stick.x * 0.26
	_parts.Rudder.rotation.y = _wing.stick.y * 0.22
	_parts.FlapL.rotation.x = _wing.flaps * 0.25
	_parts.FlapR.rotation.x = _wing.flaps * 0.25


func _spin(delta: float) -> void:
	if _rotorcraft:
		_parts.MainRotor.rotate_y(delta * _engine * 32.5)
		_parts.TailRotor.rotate_x(delta * _engine * 90.0)
	elif _parts.has("EngineFanL"):
		_parts.EngineFanL.rotate_z(delta * _engine * 64.0)
		_parts.EngineFanR.rotate_z(delta * _engine * 64.0)
	if grounded:
		var speed := velocity.dot(-global_basis.z)
		for wheel in _wheels:
			wheel.rotate_x(-speed * delta / wheel.position.y)
