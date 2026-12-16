extends RefCounted

## Cyclic sets disc tilt, pedals rotate it about the world vertical. The
## helicopter keeps its momentum in world space even when the nose turns.
const G := 9.81
var rpm := 0.0
var power := 0.0
var _frame: Dictionary
var _trim := Vector2.ZERO
var _disc := Vector2.ZERO
var _yaw_rate := 0.0
var _collective := 0.0


func _init(frame: Dictionary) -> void:
	_frame = frame


func step(body: CharacterBody3D, controls: Dictionary, grounded: bool, height: float, dt: float) -> Basis:
	rpm = minf(1.0, rpm + _frame.spool * dt)
	var lift := clampf(controls.get("lift", 0.0), -1.0, 1.0)
	var pedals := clampf(controls.get("steer", 0.0), -1.0, 1.0)
	var cyclic := Vector2(controls.get("pitch", 0.0), controls.get("roll", 0.0)).limit_length(1.0)
	var brake: bool = controls.get("brake", false)
	var velocity := body.velocity
	var drift := Vector3(velocity.x, 0.0, velocity.z)
	var heading := Basis(Quaternion(body.global_basis.y, Vector3.UP)) * body.global_basis
	var yaw := 0.0 if grounded else -deg_to_rad(_frame.yaw) * pedals
	_yaw_rate = lerpf(_yaw_rate, yaw, 1.0 - exp(-_frame.response * dt))
	heading = Basis(Vector3.UP, _yaw_rate * dt) * heading
	var tilt := _tilt(heading, drift, cyclic, grounded, brake, dt)
	# Roll on the gear/skids is constrained by actual clearance on approach.
	tilt = tilt.limit_length(atan2(height, _frame.clearance))
	var pose := heading
	if not tilt.is_zero_approx():
		pose *= Basis(Vector3(tilt.x, 0, -tilt.y).normalized(), tilt.length())

	var force := _thrust(lift, pose.y.y, velocity.y, height, brake, dt)
	var acceleration := pose.y * force + Vector3.DOWN * G
	# Profile drag and the larger cross section in sideslip limit speed.
	var speed: float = _frame.speed
	var cruise_force := G * tan(deg_to_rad(_frame.tilt))
	var drag := 0.032 + (cruise_force / speed - 0.032) * drift.length() / speed
	acceleration -= drift * drag + heading.x * drift.dot(heading.x) * 0.11
	body.velocity = (velocity + acceleration * dt).limit_length(1.18 * speed)
	if grounded:
		var rolling := drift.move_toward(Vector3.ZERO, (8.5 if brake else 4.5) * dt)
		body.velocity.x = rolling.x
		body.velocity.z = rolling.z
	return pose.orthonormalized()


func _tilt(heading: Basis, drift: Vector3, cyclic: Vector2, grounded: bool, brake: bool, dt: float) -> Vector2:
	if grounded:
		_trim = Vector2.ZERO
		_disc = Vector2.ZERO
		return _disc
	# A short press changes the retained tilt. Damping the angular motion
	# rather than recentring on release allows small corrections in flight.
	var limit := deg_to_rad(_frame.tilt)
	if brake:
		_trim = Vector2.ZERO
		var counter := Vector2(-drift.dot(heading.z), -drift.dot(heading.x))
		_disc = _disc.lerp((counter * 0.24).limit_length(limit), 1.0 - exp(-7.2 * dt))
	else:
		_trim = (_trim + cyclic * deg_to_rad(_frame.cyclic) * dt).limit_length(limit)
		_disc = _disc.lerp(_trim, 1.0 - exp(-_frame.response * dt))
	return _disc


func _thrust(lift: float, vertical: float, climb: float, height: float, brake: bool, dt: float) -> float:
	_collective = lerpf(_collective, lift, 1.0 - exp(-8.5 * dt))
	# Cushion the last metres. Centring the collective damps heave without
	# arresting horizontal motion. A hard bank still costs vertical lift.
	var flare := smoothstep(0.5, 13.0, height)
	var climb_force: float = _frame.thrust
	var extra := _collective * climb_force
	if _collective < 0.0:
		extra *= lerpf(0.25, 0.76, flare)
	var rate: float = _frame.climb
	var damping := 0.30 + (climb_force / rate - 0.30) * absf(climb) / rate
	var heave := lerpf(2.85, damping, absf(_collective))
	if climb < 0.0:
		heave += (1.0 - flare) * 1.4
	var trim := lerpf(G, G / vertical, 1.0 if brake else 0.72)
	var capacity := (G + climb_force * 1.14) * rpm * rpm
	var force := clampf(trim + extra - heave * climb, 0.0, capacity)
	power = clampf((0.52 + 0.17 * _collective) * rpm + 0.45 * force / (G + climb_force), 0.0, 1.0)
	return force
