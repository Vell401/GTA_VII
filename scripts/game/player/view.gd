extends Camera3D

const Car := preload("res://scripts/game/cars/car.gd")
const EYE := 1.65
const SENSITIVITY := 0.00225
const WALK_BOOM := Vector3(0.52, 0, 3.45)

var heading := 0.0
var _pitch := 0.0
var _orbit := 0.0
var _return_delay := 0.0
var _reverse := false
var _limited_pan := false
var _arm := 0.0
var _course_rate := 0.0
var _elevation := 0.0
var _road_yaw := 0.0
var _bend := 0.0
var _road_height := 0.0
var _pace := 0.0
var _last_velocity := Vector3.ZERO
var _load_target := Vector3.ZERO
var _inertia := Vector3.ZERO
var _cab_tilt := Basis.IDENTITY
var _probe := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	top_level = true
	near = 0.05
	far = 2600.0
	var sphere := SphereShape3D.new()
	sphere.radius = 0.16
	_probe.shape = sphere
	_probe.collision_mask = 1 | 2
	make_current()


func turn(motion: Vector2, driving: bool, first_person: bool) -> void:
	var pan := -motion.x * SENSITIVITY
	if driving:
		_orbit = _orbit + pan if _limited_pan else wrapf(_orbit + pan, -PI, PI)
		if first_person:
			_orbit = clampf(_orbit, -2.05, 2.05)
		_return_delay = 1.25
	else:
		heading = wrapf(heading + pan, -PI, PI)
	_pitch = clampf(_pitch - motion.y * SENSITIVITY, -1.32, 1.32)


func on_foot(feet: Vector3, focus: Vector3, first_person: bool) -> void:
	var look := (feet + Vector3.UP * EYE).direction_to(focus)
	if Vector2(look.x, look.z).length_squared() > 0.0001:
		heading = atan2(-look.x, -look.z)
	_pitch = clampf(asin(look.y), -0.5, 0.5)
	_probe.exclude = [(get_parent() as CharacterBody3D).get_rid()]
	follow(feet, first_person, 0.0)


func follow(feet: Vector3, first_person: bool, delta: float) -> void:
	fov = 70.0 if first_person else 62.0
	var pitch := _pitch if first_person else _pitch - 0.115
	var facing := Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, pitch)
	if first_person:
		global_transform = Transform3D(facing, feet + Vector3.UP * EYE)
	else:
		_chase(feet + Vector3.UP * 1.35, facing, WALK_BOOM, delta)


func take_seat(vehicle: Node3D, first_person: bool) -> void:
	_orbit = 0.0
	_pitch = 0.0
	_return_delay = 0.0
	# A fast mouse sweep in the cockpit must stop at the driver's shoulder
	# before wrapping around to the other side.
	_limited_pan = first_person and (vehicle is Car or vehicle.has_method(&"flight_info"))
	var ignore: Array[RID] = [(get_parent() as CharacterBody3D).get_rid()]
	if vehicle is CollisionObject3D:
		ignore.append(vehicle.get_rid())
	for child: CollisionObject3D in vehicle.find_children("*", "CollisionObject3D", true, false):
		ignore.append(child.get_rid())
	_probe.exclude = ignore
	ride(vehicle, first_person, 0.0)


func ride(vehicle: Node3D, first_person: bool, delta: float) -> void:
	var info: Dictionary = vehicle.camera_info()
	var frame := vehicle.global_basis.orthonormalized()
	if vehicle.has_method(&"flight_info"):
		_fly(vehicle, frame, info, first_person, delta)
		return
	if vehicle is Car:
		_sample_load(vehicle, delta)
		_drive(vehicle, vehicle.global_transform, info, first_person, delta)
		return
	var reverse: bool = info.get("reverse", false)
	if reverse:
		frame *= Basis(Vector3.UP, PI)
	if reverse != _reverse:
		_reverse = reverse
		_orbit = 0.0
		_pitch = 0.0
		delta = 0.0
	var course := atan2(frame.z.x, frame.z.z)
	heading = lerp_angle(heading, course, 1.0 - exp(-10.0 * delta)) if delta > 0.0 else course
	_return_delay -= delta
	if _return_delay <= 0.0 and vehicle.speed_kmh() > 1.0:
		_orbit *= exp(-4.2 * delta)
		_pitch *= exp(-4.2 * delta)
	fov = 70.0 if first_person else 62.0
	if first_person:
		var facing := frame * Basis(Vector3.UP, _orbit) * Basis(Vector3.RIGHT, _pitch - 0.072)
		global_transform = Transform3D(facing, vehicle.to_global(info.eye))
	else:
		var offset := Vector2(info.distance, info.height)
		var pitch := clampf(_pitch - offset.angle(), -1.4, 0.75)
		var facing := Basis(Vector3.UP, heading + _orbit) * Basis(Vector3.RIGHT, pitch)
		_chase(vehicle.to_global(info.target), facing, Vector3.BACK * offset.length(), delta)


## Evaluate the usual cockpit or chase view at a fractional tick. Keep the
## pose, lens and collision sweep, but only full ticks advance the filters.
func present_car(car: Car, pose: Transform3D, first_person: bool, delta: float) -> void:
	var yaw := heading
	var pitch := _pitch
	var orbit := _orbit
	var delay := _return_delay
	var arm := _arm
	var road := _road_yaw
	var bend := _bend
	var height := _road_height
	var pace := _pace
	var inertia := _inertia
	var tilt := _cab_tilt
	_drive(car, pose, car.camera_info(), first_person, delta)
	heading = yaw
	_pitch = pitch
	_orbit = orbit
	_return_delay = delay
	_arm = arm
	_road_yaw = road
	_bend = bend
	_road_height = height
	_pace = pace
	_inertia = inertia
	_cab_tilt = tilt


func _sample_load(car: Car, delta: float) -> void:
	# Measure only solved physics ticks. Subtract world velocities before
	# projection so a steady turn still produces a lateral acceleration.
	var velocity := car.linear_velocity
	if delta <= 0.0:
		_load_target = Vector3.ZERO
		_inertia = Vector3.ZERO
	else:
		var pull := car.global_basis.transposed() * (_last_velocity - velocity) / (9.81 * delta)
		var speed := maxf(_last_velocity.length(), velocity.length())
		var moving := smoothstep(.4, 2.5, speed) if car.contacts >= 2 else 0.0
		# Cap the impulse before filtering so a collision or a hard landing
		# cannot build up a long-lived displacement.
		_load_target = _load_target.lerp(pull.limit_length(1.15) * moving, 1.0 - exp(-20.0 * delta))
	_last_velocity = velocity


func _drive(car: Car, pose: Transform3D, info: Dictionary, first_person: bool, delta: float) -> void:
	var frame := pose.basis.orthonormalized()
	var motion := Vector2(car.linear_velocity.x, car.linear_velocity.z)
	var nose := Vector2(-frame.z.x, -frame.z.z)
	var course := atan2(-nose.x, -nose.y) if nose.length_squared() > 0.01 else heading
	var speed := motion.length()
	var pace := smoothstep(3.0, 35.0, speed)
	_pace = lerpf(_pace, pace, 1.0 - exp(-3.5 * delta)) if delta > 0.0 else pace
	fov = 70.0 + 3.0 * _pace if first_person else 62.0 + 6.0 * _pace
	if speed > 0.35:
		_recenter(delta)
	else:
		_return_delay = maxf(0.0, _return_delay - delta)

	# Follow the turn of the chassis. In a slide the path matters more
	# than yaw rate. Reverse keeps the camera behind the car.
	var forward := smoothstep(2.0, 10.0, motion.dot(nose))
	var slip := angle_difference(course, atan2(-motion.x, -motion.y))
	# Build up the preview on sustained corners so a short lane correction
	# does not swing the view past the driver's new line.
	# Don't pan into a short impact spin or a locked rear axle. Rebuild
	# the corner preview only once the tyres can carry the turn again.
	var grip := 1.0 - maxf(car.tyre_slip, car.impact_recovery)
	var turn_side := clampf(car.angular_velocity.y * 8.0, -1.0, 1.0) * grip
	_bend = lerpf(_bend, turn_side, 1.0 - exp(-2.5 * delta)) if delta > 0.0 else 0.0
	var preview := 0.04 + (0.13 + 0.15 * _pace) * smoothstep(0.62, 0.90, absf(_bend))
	var bend := clampf(car.angular_velocity.y * preview, -0.15, 0.15) * grip
	# Track the excess sideslip continuously. Blending between opposing
	# look angles can swing the camera backwards as the driver catches it.
	var drift := slip - clampf(slip, -0.06, 0.06)
	var aim := course + forward * (bend + clampf(0.85 * drift, -0.56, 0.56))
	if delta > 0.0:
		var rate := lerpf(38.0, 11.0, smoothstep(2.0, 22.0, speed))
		var blend := 1.0 - exp(-rate * delta)
		_road_yaw = lerp_angle(_road_yaw, aim, blend)
		var turn := angle_difference(heading, _road_yaw) * blend
		heading = wrapf(heading + clampf(turn, -2.35 * delta, 2.35 * delta), -PI, PI)
	else:
		_road_yaw = aim
		heading = aim

	# The driver's head and the boom yield to the same acceleration. Only
	# translate them, keeping the horizon and the driver's aim independent.
	_inertia = _inertia.lerp(_load_target, 1.0 - exp(-11.0 * delta))
	var travel_per_g := Vector3(.016, .016, .018) if first_person else Vector3(.14, .043, .28)
	var shift := Basis(Vector3.UP, course) * (_inertia * travel_per_g)
	var mount := pose * Vector3(info.eye if first_person else info.target)
	var anchor := mount
	var travel := 0.024 if first_person else 0.24
	var response := lerpf(18.0, 6.0, _pace)
	if delta > 0.0:
		_road_height = lerpf(_road_height, anchor.y, 1.0 - exp(-response * delta))
		_road_height = clampf(_road_height, anchor.y - travel, anchor.y + travel)
	else:
		_road_height = anchor.y
	anchor.y = _road_height
	if first_person:
		anchor = mount + (anchor - mount + shift).limit_length(.030)
		var tilt := Basis(Vector3.UP, -course) * frame
		_cab_tilt = _cab_tilt.slerp(tilt, 1.0 - exp(-response * delta)) if delta > 0.0 else tilt
		var glance := clampf(0.5 * angle_difference(course, heading), -0.095, 0.095)
		var facing := Basis(Vector3.UP, course + glance) * _cab_tilt * Basis(Vector3.UP, _orbit)
		global_transform = Transform3D(facing * Basis(Vector3.RIGHT, _pitch - 0.072), anchor)
	else:
		var offset := Vector2(info.distance, info.height)
		var room := anchor.y - pose.origin.y - 0.24
		var limit := asin(clampf(room / offset.length(), 0.0, 0.75)) if car.contacts >= 2 else 0.75
		_vehicle_chase(anchor, offset.length(), offset.angle(), limit, _pace * 0.04, delta, shift)


func _fly(vehicle: Node3D, frame: Basis, info: Dictionary, first_person: bool, delta: float) -> void:
	var flight: Dictionary = vehicle.flight_info()
	var rotor: bool = flight.rotorcraft
	var velocity: Vector3 = vehicle.velocity
	var speed := velocity.length()
	var cruise := smoothstep(4.0, 40.0 if rotor else 84.0, speed)
	var width := 72.0 + cruise * 4.0 if first_person else 62.0 + cruise * 8.0
	fov = lerpf(fov, width, 1.0 - exp(-3.2 * delta)) if delta > 0.0 else width
	# Follow the jet's track through sideslip. Keep the helicopter's nose
	# leading, even when crabbing over a pad or backing up.
	var path := -frame.z
	if not rotor:
		path = path.lerp(velocity.normalized(), smoothstep(5.0, 24.0, speed) * 0.85)
	_track_course(path, delta)
	_recenter(delta)
	if first_person:
		# The eye and its local axes stay rigidly seated during aerobatics.
		var look := frame * Basis(Vector3.UP, _orbit) * Basis(Vector3.RIGHT, _pitch - 0.06)
		global_transform = Transform3D(look, vehicle.to_global(info.eye))
		return

	var offset := Vector2(info.distance, info.height)
	var altitude: float = flight.altitude
	var level_speed := Vector2(velocity.x, velocity.z).length()
	var elevation := offset.angle() - cruise * 0.06
	if rotor:
		var landing := (1.0 - smoothstep(2.0, 16.0, altitude)) * (1.0 - smoothstep(4.0, 14.0, level_speed))
		elevation += 0.13 * landing + 0.10 * smoothstep(0.6, 4.0, -velocity.y)
	else:
		var climb := atan2(velocity.y, maxf(1.0, level_speed))
		elevation -= clampf(climb * 0.83, -0.75, 0.60) * smoothstep(1.0, offset.length(), altitude)
	_elevation = lerpf(_elevation, elevation, 1.0 - exp(-5.0 * delta)) if delta > 0.0 else elevation
	var anchor := vehicle.to_global(info.target)
	var radius := offset.length()
	var room := altitude + anchor.y - vehicle.global_position.y - 0.25
	var above_ground := asin(clampf(room / radius, 0.0, 0.90))
	# Leave the lower HUD clear of the long tail boom on approach.
	_vehicle_chase(anchor, radius, _elevation, above_ground, 0.025 if rotor else 0.085, delta)


func _vehicle_chase(anchor: Vector3, radius: float, elevation: float, limit: float,
		lead: float, delta: float, shift := Vector3.ZERO) -> void:
	# Limit manual orbit at road level, instead of retracting through the
	# body. Look a little beyond the vehicle without moving the boom.
	_pitch = clampf(_pitch, elevation - 1.38, elevation + limit)
	var facing := Basis(Vector3.UP, heading + _orbit) * Basis(Vector3.RIGHT, _pitch - elevation + lead)
	# Sweep the shifted camera position, including under braking beside a wall.
	var boom := Basis(Vector3.RIGHT, -lead) * Vector3.BACK * radius
	_chase(anchor, facing, boom + facing.transposed() * shift, delta)


func _track_course(path: Vector3, delta: float) -> void:
	# The heading is undefined at the top of a vertical climb. Coast through
	# that region, then slew to the new heading without flipping the horizon.
	var planar := Vector2(-path.z, -path.x)
	var weight := smoothstep(0.08, 0.46, planar.length())
	if delta <= 0.0:
		_course_rate = 0.0
		if weight > 0.0:
			heading = planar.angle()
		return
	var error := angle_difference(heading, planar.angle())
	var rate := clampf(error * 6.0, -2.6, 2.6) * weight
	_course_rate = lerpf(_course_rate, rate, 1.0 - exp(-18.0 * delta))
	heading = wrapf(heading + _course_rate * delta, -PI, PI)


func _recenter(delta: float) -> void:
	_return_delay -= delta
	if _return_delay > 0.0:
		return
	var look := Vector2(_orbit, _pitch)
	var ramp := smoothstep(0.0, 0.32, -_return_delay)
	var step := minf(2.35 * delta, look.length() * (1.0 - exp(-4.5 * delta)))
	look = look.move_toward(Vector2.ZERO, step * ramp)
	_orbit = look.x
	_pitch = look.y


func _chase(anchor: Vector3, facing: Basis, boom: Vector3, delta: float) -> void:
	# Sweep the whole near plane, including the shoulder offset. Retract
	# immediately on contact, ease out when the obstacle clears.
	_probe.transform.origin = anchor
	_probe.motion = facing * boom
	var safe := get_world_3d().direct_space_state.cast_motion(_probe)[0] * boom.length()
	_arm = minf(safe, lerpf(_arm, safe, 1.0 - exp(-10.0 * delta))) if delta > 0.0 else safe
	global_transform = Transform3D(facing, anchor + _probe.motion.normalized() * _arm)
