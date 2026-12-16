extends RefCounted

## RPM is an acoustic estimate. It must not change the forces, the automatic
## reverse decision, or the real wheel rotations computed by car.gd.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Tyres := preload("res://scripts/game/cars/tyre_audio.gd")
const GEARS := [.268, .438, .613, .793, .959, 1.14]
const IDLE := .16
var _profile: String
var _motor: AudioStreamPlayer
var _mid: AudioStreamPlayer
var _pull: AudioStreamPlayer
var _coast: AudioStreamPlayer
var _reverse: AudioStreamPlayer
var _tyres: Tyres
var _pitch: float
var _sport: bool
var _heavy: bool
var _gear := 0
var _rpm := IDLE
var _throttle := 0.0
var _last_speed := 0.0
var _last_stroke := 0.0
var _cooldown := 0.0
var _shift := 0.0
var _hold := 0.0
var _backwards := false
var _charged := false
var _ignition := 0.0
var _lift_armed := false
var _lift_variant := 0
var cabin := false


func _init(car: RigidBody3D, model_id: String) -> void:
	_profile = Sounds.Profiles.for_model(model_id)
	_pitch = clampf(1.0 - (car.mass - 1700) * .000032, .9, 1.07)
	_sport = _profile in ["rally", "sport", "super", "heritage"]
	_heavy = _profile in ["bus", "diesel", "van", "mesa", "sweeper"]
	_motor = Sounds.voice(car, "motor_" + _profile, Sounds.CABIN)
	if _profile not in ["arc", "kelp"]:
		_mid = Sounds.voice(car, "load_" + _profile, Sounds.CABIN)
		_pull = Sounds.voice(car, "pull_" + _profile, Sounds.CABIN)
		var family := "heavy" if _heavy else ("deep" if _sport or _profile == "ute" else "light")
		_coast = Sounds.voice(car, "coast_" + family, Sounds.CABIN)
	_reverse = Sounds.voice(car, "reverse", Sounds.CABIN)
	_tyres = Tyres.new(car, _pitch)


func reset() -> void:
	_gear = 0
	_cooldown = .45
	_last_speed = 0.0
	_last_stroke = 0.0
	_shift = 0.0
	# Let the load estimator settle before picking a gear on a rolling start.
	_hold = .24
	_rpm = IDLE
	_throttle = 0.0
	_backwards = false
	_charged = false
	_ignition = 0.0
	_lift_armed = false
	_tyres.reset()
	for layer: AudioStreamPlayer in [_motor, _mid, _pull, _coast, _reverse]:
		if layer:
			layer.stop()
			layer.volume_db = -70
	for shot: AudioStreamPlayer in _motor.get_children():
		shot.stop()
		shot.queue_free()


func active(enabled: bool) -> void:
	reset()
	if enabled and _mid:
		var starter := "key"
		if _heavy:
			starter = "truck_key" if _profile in ["diesel", "mesa"] else "heavy_key"
		elif _profile == "heritage":
			starter = "old_key"
		elif _sport:
			starter = "sport_key"
		_ignition = .85 if starter == "old_key" else .52
		_shot(starter, -12)


func _shot(id: String, level: float) -> void:
	Sounds.one(_motor, id, level, _pitch, Sounds.CABIN)


func update(dt: float, car: RigidBody3D, longitudinal: float, load: float, brake: float, backwards: bool) -> void:
	var mps := car.linear_velocity.slide(car.global_basis.y).length()
	var drive := clampf(load, 0, 1)
	_throttle = lerpf(_throttle, drive, 1.0 - exp(-dt * (14 if drive > _throttle else 8)))
	if _mid:
		_transmission(dt, longitudinal, backwards)
		_combustion(dt, drive)
	else:
		var ev := smoothstep(.1, 3.5, mps) * (.062 + .135 * _throttle)
		Sounds.layer(_motor, ev, .54 + 1.61 * longitudinal, dt, .079, .13)
	_tyres.update(dt, car.wheels, mps, brake, cabin)
	var reverse := .126 * smoothstep(.32, 6, mps) if backwards else 0.0
	Sounds.layer(_reverse, reverse, .47 + .10 * mps, dt, .105, .094)
	_events(dt, car, mps, backwards)


func _transmission(dt: float, speed: float, backwards: bool) -> void:
	_shift = maxf(0, _shift - dt)
	_hold = maxf(0, _hold - dt)
	var fraction := speed / float(GEARS[_gear])
	if backwards:
		_gear = 0
	elif _hold == 0.0:
		# No upshift just because the accelerator was released. Re-engage
		# the lower gear at a different speed to avoid hunting near a boundary.
		if fraction > .72 + .24 * _throttle and _throttle > .13 and _gear + 1 < GEARS.size():
			_gear += 1
			_shift = .175 if _heavy else (.109 if _sport else .147)
			_hold = .38
			_shot("shift", -21.0 + 5.0 * _throttle)
			if _profile == "rally" and _throttle > .6:
				_shot("spill", -26)
		elif _gear > 0 and speed < float(GEARS[_gear - 1]) * (.46 + .25 * _throttle):
			_gear -= 1
			_hold = .19
	var coupled := .082 + .92 * speed / float(GEARS[_gear])
	var launch := IDLE + (.19 if _sport else .13) * _throttle
	var target := clampf(maxf(launch, coupled + _throttle * .045), IDLE, 1.01)
	var response := 17.0 if _shift > 0.0 else (7.2 if _heavy else 10.1)
	_rpm = lerpf(_rpm, target, 1.0 - exp(-response * dt))


func _combustion(dt: float, drive: float) -> void:
	_ignition = maxf(0, _ignition - dt * (1.0 + 2.0 * drive))
	var running := 1.0 - smoothstep(0.0, .29, _ignition)
	var cut := 1.0 - .68 * smoothstep(0.0, .084, _shift)
	var power := _throttle * cut
	# The two pulled takes have matching firing orders at .54 and .89.
	# Equal-power fades keep the crossover free of level dips.
	var moving := smoothstep(.17, .39, _rpm)
	var high := smoothstep(.568, .808, _rpm)
	var torque := moving * (.134 + .277 * power) * running
	var idle := (.201 + .094 * power) * sqrt(1.0 - moving) * running
	var coast := .192 * moving * (1.0 - _throttle) * running
	Sounds.layer(_motor, idle, _pitch * (.66 + _rpm * 2.1), dt, .068, .089)
	Sounds.layer(_mid, torque * sqrt(1.0 - high), _pitch * _rpm / .54, dt, .048, .057)
	Sounds.layer(_pull, torque * sqrt(high), _pitch * _rpm / .891, dt, .043, .048)
	Sounds.layer(_coast, coast, _pitch * (.36 + .99 * _rpm), dt, .083, .064)
	if _sport and drive > .68 and _rpm > .63:
		_lift_armed = true
	if _lift_armed and drive < .13:
		_lift_armed = false
		if _rpm > .49:
			if _profile in ["rally", "sport"]:
				_shot("spill", -24)
			else:
				_shot("lift" + str(_lift_variant), -20)
				_lift_variant = 1 - _lift_variant


func _events(dt: float, car: RigidBody3D, mps: float, backwards: bool) -> void:
	_cooldown = maxf(0.0, _cooldown - dt)
	var stroke := 0.0
	for wheel in car.wheels:
		if wheel.grounded:
			stroke = maxf(stroke, wheel.stroke)
	if _cooldown <= 0.0:
		if _last_speed - mps > maxf(3.2, 32.0 * dt):
			_shot("impact", -9)
			_cooldown = .73
		elif mps > 3.2 and stroke - _last_stroke > .052:
			_shot("shock", -16)
			_cooldown = .105
	_last_stroke = stroke
	_last_speed = mps
	if backwards != _backwards:
		_backwards = backwards
		_shot("shock", -24)
	if _profile in ["bus", "diesel"]:
		if mps > 5.0:
			_charged = true
		elif mps < .8 and _charged:
			_shot("release", -16)
			_charged = false
