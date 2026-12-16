extends RefCounted

## Fixed-wing flight in body axes. The airframe faces -Z, with positive
## elevator input pitching up and positive aileron input rolling right.
const G := 9.81
const ROTATION := 0.105
var power := 0.0
var stalled := false
var stick := Vector3.ZERO
var flaps := 1.0
var _frame: Dictionary
var _separation := 0.0


func _init(frame: Dictionary) -> void:
	_frame = frame


func step(body: CharacterBody3D, controls: Dictionary, grounded: bool, dt: float) -> Basis:
	var brake: bool = controls.get("brake", false)
	var throttle := clampf(controls.get("throttle", 0.0), -1.0, 1.0)
	# The throttle stays where the pilot left it. Applying the airbrake
	# closes it, so releasing the brake after touchdown cannot restart a roll.
	power = 0.0 if brake else clampf(power + throttle * _frame.spool * dt, 0.0, 1.0)
	var input := Vector3(controls.get("pitch", 0.0), controls.get("steer", 0.0), controls.get("roll", 0.0))
	input = input.clampf(-1.0, 1.0)
	stick = stick.lerp(input, 1.0 - exp(-_frame.response * dt))
	var ratio: float = body.velocity.dot(-body.global_basis.z) / _frame.takeoff
	flaps = move_toward(flaps, 1.0 - smoothstep(1.0, 1.55, ratio), 0.95 * dt)
	if grounded:
		return _runway(body, brake, throttle, dt)

	var pose := _attitude(body.global_basis, ratio, body.velocity, dt)
	body.velocity += _forces(pose, body.velocity, brake) * dt
	body.velocity = body.velocity.limit_length(_frame.speed * 1.25)
	return pose


func _runway(body: CharacterBody3D, brake: bool, throttle: float, dt: float) -> Basis:
	stalled = false
	var nose := -body.global_basis.z
	var course := Vector3(nose.x, 0.0, nose.z).normalized()
	if course.is_zero_approx():
		course = Vector3.UP.cross(body.global_basis.x).normalized()
	var speed := maxf(0.0, body.velocity.dot(course))
	var rolling: float = 0.44 + _frame.thrust * pow(speed / _frame.speed, 2.0)
	var braking := 13.0 if brake else 8.0 * maxf(0.0, -throttle)
	speed = maxf(0.0, speed + (_frame.thrust * power - rolling - braking) * dt)
	var steering := smoothstep(0.0, 5.0, speed) / (1.0 + speed * 0.055)
	var heading := Basis(Vector3.UP, -stick.y * steering * dt) * Basis.looking_at(course)
	body.velocity = -heading.z * speed

	# The nosewheel can rise before the mains leave the pavement. With
	# neutral elevator even a long run at full throttle stays on the runway.
	var ratio: float = speed / _frame.takeoff
	var goal := ROTATION * maxf(0.0, stick.x) * smoothstep(0.72, 1.0, ratio)
	var pitch := move_toward(asin(clampf(nose.y, -1.0, 1.0)), goal, 0.36 * dt)
	if ratio >= 1.0 and pitch > 0.01 and not brake:
		var lift := G * ratio * ratio * (0.38 + pitch / ROTATION)
		body.velocity.y = maxf(0.0, minf(lift - G, 1.6 * G) * dt)
	return heading * Basis(Vector3.RIGHT, pitch)


func _attitude(frame: Basis, ratio: float, velocity: Vector3, dt: float) -> Basis:
	var speed := velocity.length()
	var alignment := -frame.z.dot(velocity.normalized())
	_separation = 1.0 - minf(smoothstep(0.47, 0.84, ratio), smoothstep(0.42, 0.84, alignment))
	stalled = _separation > 0.025
	var authority := smoothstep(0.28, 1.0, ratio)
	var elevator := lerpf(0.41, 1.0, smoothstep(1.0, 1.95, ratio))
	var rate := Vector3(stick.x * _frame.pitch * elevator, -stick.y * _frame.yaw, -stick.z * _frame.roll)
	rate *= PI / 180.0 * authority
	# Integrate angular velocity about all three local axes without a
	# horizon clamp, including through the vertical and inverted portions.
	if not rate.is_zero_approx():
		frame *= Basis(rate.normalized(), rate.length() * dt)
	# A bank redirects the lift vector into the turn. Coordinate heading
	# with the resulting arc, fading the aid at knife edge and inverted.
	var turn := G * frame.x.y / (maxf(0.60, frame.y.y) * maxf(speed, 1.0))
	turn *= smoothstep(0.0, 0.45, frame.y.y) * authority
	frame = Basis(Vector3.UP, turn * dt) * frame
	if stalled:
		var tip := (-frame.z).cross(Vector3.DOWN)
		if tip.is_zero_approx() and frame.z.y < 0.0:
			tip = -frame.x
		if not tip.is_zero_approx():
			var drop := (0.08 + 0.67 * _separation) * tip.length()
			frame = Basis(tip.normalized(), drop * dt) * frame
	return frame.orthonormalized()


func _forces(pose: Basis, velocity: Vector3, brake: bool) -> Vector3:
	var speed := velocity.length()
	if speed < 0.001:
		return Vector3.DOWN * G - pose.z * (_frame.thrust * power)
	var flow := velocity.normalized()
	var forward := -pose.z
	var along := maxf(0.0, velocity.dot(forward))
	var pressure := pow(along / _frame.takeoff, 2.0)
	# Pressure limits available lift. Angle of attack loads the wing as
	# the nose rotates ahead of the actual flight path. Project both lift
	# and the fin force off the flow so neither can supply engine power.
	var limit := G * minf(6.7, pressure * 1.86) * (1.0 - 0.65 * _separation)
	var trim := G * minf(1.0, pressure * 1.08)
	var load := clampf(trim - velocity.dot(pose.y) * 5.0, -limit, limit)
	var lift := pose.y.slide(flow) * load
	var slip := velocity.dot(pose.x)
	var fin := -pose.x.slide(flow) * slip * minf(2.4, pressure * 1.5)
	var drag: float = _frame.thrust * pow(speed / _frame.speed, 2.0) + 0.028 * absf(load - G)
	drag += 0.055 * absf(slip) + (0.115 * speed if brake else 0.0)
	return forward * (_frame.thrust * power) + Vector3.DOWN * G + lift + fin - flow * drag
