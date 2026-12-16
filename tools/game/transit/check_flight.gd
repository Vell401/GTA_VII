extends SceneTree

## Fly the same production bodies and imported collision shapes at three
## physics rates. No pose or velocity changes between departure and landing.
const Air := preload("res://scripts/game/transit/aircraft.gd")
const DECK := 6.0
const START := Transform3D(Basis.IDENTITY, Vector3(0, DECK + 0.002, 0))
const UP := {"lift": 1.0}
const DOWN := {"lift": -1.0}
const GAS := {"throttle": 1.0}
const PULL := {"throttle": 1.0, "pitch": 1.0}
const BRAKE := {"brake": true}

var _air: Air
var _id: String
var _rate: int
var _dt: float
var _errors: Array[String] = []
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_errors.append("%s %d Hz %s" % [_id, _rate, what])
		push_error(_errors.back())


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	block.add_child(shape)
	block.position = center
	root.add_child(block)
	return block


func _run() -> void:
	var floor_body := _box(Vector3(0, DECK - 1.0, 0), Vector3(4000, 2, 6000))
	var wall := _box(Vector3(-100, DECK + 15.0, -22), Vector3(30, 30, 1))
	var slope := _box(Vector3(120, DECK + 1.5, 0), Vector3(50, 1, 80))
	slope.rotate_x(0.035)
	for id: String in Air.Aircraft.MODELS:
		_id = id
		_air = Air.new()
		_air.configure(id)
		root.add_child(_air)
		await physics_frame
		await physics_frame
		_air.set_driver(true)
		var rotor: bool = _air.flight_info().rotorcraft
		var reference := Vector3.ZERO
		for hz in [30, 60, 120]:
			_rate = hz
			_dt = 1.0 / hz
			_air.reset_at(START)
			var sample := _helicopter() if rotor else _jet()
			if hz == 30:
				reference = sample
			else:
				_check(sample.distance_to(reference) < 0.15, "position after timed inputs %s" % sample)
			_air.reset_at(START)
			var info := _air.flight_info()
			_check(_air.can_exit() and _air.global_transform.is_equal_approx(START)
					and _air.velocity.is_zero_approx() and not info.stall
					and info.power == 0.0 and info.altitude == 0.0, "clean reset")
			_fly({}, 0.5)
			_check(_air.position.distance_to(START.origin) < 0.01, "no retained trim after reset")
			if hz == 60:
				_contact(rotor)
				if rotor:
					_pad()
					for height in [40.0, 180.0]:
						for brake in [false, true]:
							_descend(height, brake)
				else:
					_runway()
					_inverted_impact()
					if _id == "aster_sj90":
						await _wing_clearance()
		_air.set_driver(false)
		_air.free()
	floor_body.free()
	wall.free()
	slope.free()
	print("FLIGHT_DYNAMICS_CHECK ", JSON.stringify({"checks": _checks, "errors": _errors}))
	quit(0 if _errors.is_empty() else 1)


func _fly(command: Dictionary, seconds: float) -> void:
	for i in roundi(seconds * _rate):
		_air.drive(command, _dt)


func _telemetry() -> void:
	var info := _air.flight_info()
	_check(not _air.can_exit() and not info.grounded and info.power >= 0.0 and info.power <= 1.0
			and is_equal_approx(info.vertical_speed, _air.velocity.y)
			and absf(_air.position.y - DECK - info.altitude) < 0.01,
			"above ground telemetry %s at %s" % [info, _air.position])
	_check(info.gear == 1.0 if _id != "oriole_h3" else info.gear < 0., "cruise gear position")


func _helicopter() -> Vector3:
	_fly(UP, 3.2)
	_fly({}, 3.0)
	var hover := _air.position
	_telemetry()
	_check(hover.y - DECK > 12.0 and _air.speed_kmh() < 0.05, "stationary hover")
	_fly({"roll": 1.0}, 0.1)
	var angle := -_air.basis.x.y
	_fly({}, 0.9)
	_check(angle > 0.005 and angle < 0.05 and -_air.basis.x.y > angle * 3.0
			and _air.velocity.x > 0.4, "gentle cyclic onset, retained bank")
	_fly({"roll": -1.0}, 0.1)
	_fly({}, 0.9)
	var slip := _air.velocity.x
	_check(absf(_air.basis.x.y) < 0.005 and slip > 0.7, "level by hand, keep momentum")
	_fly({"steer": 1.0}, 0.9)
	_check(-_air.basis.z.x > 0.55 and _air.basis.y.y > 0.999 and _air.velocity.x > slip * 0.80
			and absf(_air.velocity.z) < 0.1, "pedals do not redirect velocity")
	_fly(BRAKE, 2.5)
	_check(_air.speed_kmh() < 0.05 and _air.basis.y.y > 0.999, "stabilize after yaw")
	_fly({"pitch": -1.0}, 2.0)
	var speed := _air.velocity.length()
	var sample := _air.position
	_fly({}, 1.0)
	_check(_air.basis.z.y > 0.45 and _air.velocity.length() > speed + 3.0, "tilt sustains acceleration")
	_fly(BRAKE, 0.3)
	_check(_air.velocity.length() > speed * 0.8, "braking requires time")
	_fly(BRAKE, 4.0)
	_check(_air.speed_kmh() < 0.1 and _air.basis.y.y > 0.999, "arrest forward drift")
	_fly(DOWN, 8.0)
	_check(_air.can_exit() and absf(_air.position.y - DECK) < 0.01, "land without stabilization")
	return sample


func _descend(height: float, brake: bool) -> void:
	_air.reset_at(START)
	for i in 30 * _rate:
		_air.drive(UP, _dt)
		if _air.flight_info().altitude >= height - 5.0:
			break
	_fly({}, 3.0)
	var start: float = _air.flight_info().altitude
	var speed := 0.0
	var final := 0.0
	var checked_gear := false
	for i in 45 * _rate:
		speed = _air.velocity.y
		if _air.flight_info().altitude > 5.0:
			final = speed
		_air.drive({"lift": -1.0, "brake": brake}, _dt)
		if _air.grounded:
			break
		if not checked_gear and _air.position.y < DECK + 1.0:
			checked_gear = true
			_check(_air.flight_info().gear <= 0., "wheels out before contact")
	_check(checked_gear, "sample gear on approach")
	print("FLIGHT_DESCENT %s %.1f m brake=%s 5m=%.2f touchdown=%.2f m/s" % [_id, start, brake, final, speed])
	_check(absf(start - height) < 2.0 and final < -2.0 and speed > -2.0 and speed < -0.5, "cushioned descent")
	_fly(DOWN, 1.0)
	_fly({}, 1.0)
	_check(_air.can_exit() and absf(_air.position.y - DECK) < 0.01, "remain on pad after release")


func _jet() -> Vector3:
	# Pull until just clear of the main wheels. Release both keys, leaving
	# the previous power setting and elevator trim in effect.
	var duration := 5.566667 if _id == "aster_sj90" else 3.266667
	var vr: float = _air.flight_info().takeoff_kmh
	var rotate := false
	var liftoff := 0.0
	for i in roundi(duration * _rate):
		_air.drive(PULL, _dt)
		if _air.grounded and -_air.basis.z.y > 0.04:
			rotate = true
		if not _air.grounded and liftoff == 0.0:
			liftoff = _air.speed_kmh()
	_check(rotate and liftoff >= vr and liftoff < vr + 1.5, "main gear rotation at %.2f km/h" % liftoff)
	_fly({}, 7.0)
	var sample := _air.position
	_telemetry()
	_check(_air.flight_info().power == 1.0 and _air.speed_kmh() > vr * 1.5 and sample.y > DECK + 55.0,
			"retain throttle and pitch on release")
	_circuit(true)
	_circuit(false)
	_fly({"steer": 1.0}, 0.4)
	if _id == "aster_sj90":
		var rudder := _air.model.find_child("Rudder", true, false) as Node3D
		var aileron := _air.model.find_child("AileronL", true, false) as Node3D
		var flap := _air.model.find_child("FlapL", true, false) as Node3D
		_check(rudder.rotation.y > 0.1 and absf(aileron.rotation.x) < 0.01
				and flap.rotation.x < 0.01, "independent rudder, aileron and cruise flaps")
	_stall()
	return sample


func _circuit(loop: bool) -> void:
	var axis := Vector3.RIGHT if loop else Vector3.FORWARD
	var command := {"pitch": 1.0} if loop else {"roll": 1.0}
	var start := _air.global_basis
	var low := _air.position.y
	var initial := _air.velocity.length()
	var angle := 0.0
	var top := 0.0
	var inverted := false
	var high := low
	var clean := true
	var released := 0
	for i in 18 * _rate:
		var before := _air.global_basis
		# Let the last few degrees unwind at the measured angular rate.
		if angle >= deg_to_rad(352.0 if loop else 343.0) or released > 0:
			released += 1
		_air.drive({} if released else command, _dt)
		var q := (before.inverse() * _air.global_basis).get_rotation_quaternion()
		angle += 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w)
		clean = clean and not _air.grounded and not _air.flight_info().stall
		high = maxf(high, _air.position.y)
		if not inverted and angle > PI:
			inverted = start.y.dot(_air.basis.y) < -0.95
			top = _air.velocity.length()
		if released >= _rate:
			break
	var speed := _air.velocity.length()
	var label := "loop" if loop else "roll"
	print("FLIGHT_ARC %s %d Hz %s %.2f deg peak=%.1f m speed=%.1f/%.1f/%.1f m/s" %
			[_id, _rate, label, rad_to_deg(angle), high - DECK, initial, top, speed])
	_check(clean and inverted and absf(angle - TAU) < 0.11 and start.y.dot(_air.basis.y) > 0.985
			and start.z.dot(_air.basis.z) > 0.98, "complete " + label)
	if loop:
		_check(high > low + 65.0 and top < initial - 2.0 and speed > top + 8.0, "trade airspeed for altitude")


func _stall() -> void:
	for i in 10 * _rate:
		_air.drive(BRAKE, _dt)
		if _air.flight_info().stall and _air.velocity.y < -2.0:
			break
	_check(_air.flight_info().stall and _air.velocity.y < -2.0 and not _air.can_exit(), "stall and sink")
	var speed := _air.speed_kmh()
	for i in 9 * _rate:
		_air.drive(PULL, _dt)
		if not _air.flight_info().stall and _air.velocity.y > 1.0:
			break
	_check(not _air.flight_info().stall and _air.speed_kmh() > speed and _air.velocity.y > 1.0
			and not _air.grounded, "recover under power")


func _runway() -> void:
	_air.reset_at(START)
	_fly(GAS, 1.4)
	_fly({}, 5.5)
	_check(_air.grounded and _air.speed_kmh() > _air.flight_info().takeoff_kmh,
			"speed alone does not raise nosewheel")
	_fly({"throttle": -1.0}, 9.0)
	_fly({}, 1.0)
	_check(_air.can_exit(), "no reverse on held deceleration")
	_air.reset_at(START.translated(Vector3.FORWARD * 2985))
	_fly(GAS, 1.4)
	_air.drive(BRAKE, _dt)
	_fly({}, 3.5)
	_check(not _air.grounded and not _air.can_exit() and _air.velocity.y < -1.0,
			"lose wheel contact beyond runway edge %s %s" % [_air.position, _air.velocity])


func _pad() -> void:
	_air.reset_at(START.translated(Vector3(120, 6, 0)))
	_fly(DOWN, 4.0)
	var rest := _air.position
	_fly({}, 1.0)
	_check(_air.can_exit() and _air.position.distance_to(rest) < 0.01 and rest.y > DECK + 1.9,
			"remain on sloping pad %s" % rest)
	_air.reset_at(START.translated(Vector3(2200, 0, 0)))
	_fly(DOWN, 3.0)
	_check(not _air.can_exit() and not _air.grounded and _air.position.y < -0.5,
			"no phantom surface over open water")


func _inverted_impact() -> void:
	_air.reset_at(START)
	_fly(PULL, 5.566667 if _id == "aster_sj90" else 3.266667)
	_fly({}, 3.0)
	_fly({"roll": 1.0}, 180.0 / Air.AIRFRAMES[_id].roll)
	_fly({}, 0.9)
	_check(_air.basis.y.y < -0.93, "hold inverted")
	_fly({"pitch": 1.0}, 1.0)
	_fly({}, 8.0)
	_check(_air.flight_info().crashed and not _air.can_exit() and _air.basis.y.y < 0.0,
			"inverted impact is not a landing %s" % _air.position)
	_air.reset_at(START)
	_fly(GAS, 0.4)
	var power: float = _air.flight_info().power
	_fly({}, 0.5)
	_check(not _air.flight_info().crashed and _air.speed_kmh() > 2.0 and power > 0.0
			and power < 1.0 and _air.flight_info().power == power, "restart and hold partial thrust")


func _contact(rotor: bool) -> void:
	_air.reset_at(START.translated(Vector3.LEFT * 100.0))
	if rotor:
		_fly(UP, 2.3)
		_fly({"pitch": -1.0}, 4.0)
	else:
		_fly(GAS, 3.5)
	_check(_air.position.z > -20.0 and _air.position.z < -8.0 and absf(_air.velocity.z) < 0.2,
			"wall stops disc or nose %s" % _air.position)


func _wing_clearance() -> void:
	# At 60° bank the raised Aster winglet spans z=3.53..4.25 and reaches
	# y=8.71. The empty upper corner of the enclosing box reaches y=10.33.
	var bank := Basis(Vector3.BACK, PI / 3.0)
	var origin := Vector3(0, DECK + 50, 0)
	var lintel := StaticBody3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(12, 2, 0.04)
	mesh.subdivide_width = 7
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	lintel.add_child(shape)
	lintel.position = origin + Vector3(0, 9.40, 3.44)
	root.add_child(lintel)

	# A 0.90 m substep puts the winglet entirely past the 4 cm lintel.
	# Endpoint overlap alone would miss the second pass.
	for clear in [true, false]:
		var start := origin + Vector3.DOWN * (0.50 if clear else 0.0)
		_air.reset_at(Transform3D(bank, start))
		_air.grounded = false
		await physics_frame
		_air._move(bank, Air.MAX_STEP) # Establish height above the deck.
		_air.velocity = Vector3.FORWARD * 108.0
		_air.drive({}, Air.MAX_STEP)
		var travel := start.z - _air.position.z
		if clear:
			_check(absf(travel - 0.90) < 0.01 and _air.velocity.z < -107.0,
					"banked wing clears lintel inside enclosing box")
		else:
			_check(travel > 0.01 and travel < 0.20 and absf(_air.velocity.z) < 0.2,
					"winglet catches thin lintel mid-step, travel %.3f" % travel)

	# The same lintel also blocks rolling the tip into it without translation.
	var shallow := Basis(Vector3.BACK, PI / 4.0)
	_air.reset_at(Transform3D(shallow, origin + Vector3.FORWARD * 0.45))
	_air.grounded = false
	await physics_frame
	_air._move(shallow, Air.MAX_STEP)
	_air._move(bank, Air.MAX_STEP)
	_check(_air.global_basis.is_equal_approx(shallow), "bank rejected at winglet contact")
	lintel.free()
