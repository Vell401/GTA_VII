extends RefCounted

## RPM is an acoustic estimate. It must not change the forces, the automatic
## reverse decision, or the real wheel rotations computed by car.gd.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Tyres := preload("res://scripts/game/cars/tyre_audio.gd")
const GEARS := [.268, .438, .613, .793, .959, 1.14]
const IDLE := .16
const LOAD_RPM := .54
const PULL_RPM := .891
var _profile: String
var _motor: AudioStreamPlayer
var _mid: AudioStreamPlayer
var _pull: AudioStreamPlayer
var _coast: AudioStreamPlayer
var _exhaust: AudioStreamPlayer
var _intake: AudioStreamPlayer
var _approach: AudioStreamPlayer
var _pipe_rate: float
var _coast_rate: float
var _enclosed := false
var _manifold := 0.0
var _blip := 0.0
var _starter: AudioStreamPlayer
var _fading_key := false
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
var _shift_time: float
var _shift_from := IDLE
var _boost := 0.0
var _cursor := 0.0
var _hold := 0.0
var _backwards := false
var _charged := false
var _ignition := 0.0
var _lift_armed := false
var _lift_variant := 0
var cabin := false


func _init(car: RigidBody3D, model_id: String) -> void:
	_profile = Sounds.Profiles.for_model(model_id)
	# A consistent tune and starting point for each model, even at equal mass.
	var trim := (model_id.hash() % 101) * .0007 - .035
	_pitch = clampf(1.0 + trim - (car.mass - 1700) * .000032, .88, 1.09)
	_cursor = (model_id.hash() % 997) * .003
	_sport = _profile in ["rally", "sport", "super", "heritage"]
	_heavy = _profile in ["bus", "diesel", "van", "mesa", "sweeper"]
	_enclosed = model_id not in Sounds.Profiles.OPEN_SEATS
	_motor = Sounds.voice(car, "motor_" + _profile, Sounds.CABIN)
	if _profile not in ["arc", "kelp"]:
		_mid = Sounds.voice(car, "load_" + _profile, Sounds.CABIN)
		_pull = Sounds.voice(car, "pull_" + _profile, Sounds.CABIN)
		_shift_time = .292 if _heavy else (.154 if _sport else .224)
		if _profile == "heritage":
			_shift_time = .252
		var engine: Dictionary = Sounds.Profiles.ENGINES[_profile]
		_exhaust = Sounds.voice(car, "exhaust_" + engine.pipe, Sounds.CABIN)
		_intake = Sounds.voice(car, "intake_" + engine.pipe, Sounds.CABIN)
		_coast = Sounds.voice(car, "coast_" + engine.coast, Sounds.CABIN)
		_pipe_rate = float(engine.hz) / Sounds.Profiles.EXHAUST_HZ[engine.pipe]
		_coast_rate = float(engine.hz) / Sounds.Profiles.COAST_HZ[engine.coast]
	else:
		_approach = Sounds.voice(car, "ev_approach", Sounds.CABIN)
	_reverse = Sounds.voice(car, "reverse", Sounds.CABIN)
	_tyres = Tyres.new(car, _pitch, model_id)


func reset() -> void:
	_gear = 0
	_cooldown = .45
	_last_speed = 0.0
	_last_stroke = 0.0
	_shift = 0.0
	_boost = 0.0
	_manifold = 0.0
	_blip = 0.0
	_starter = null
	_fading_key = false
	# Let the load estimator settle before picking a gear on a rolling start.
	_hold = .24
	_rpm = IDLE
	_throttle = 0.0
	_backwards = false
	_charged = false
	_ignition = 0.0
	_lift_armed = false
	_tyres.reset()
	for layer: AudioStreamPlayer in [_motor, _mid, _pull, _coast, _exhaust, _intake, _approach, _reverse]:
		if layer:
			layer.stop()
			layer.volume_db = -70
	for shot: AudioStreamPlayer in _motor.get_children():
		shot.stop()
		shot.queue_free()


func active(enabled: bool) -> void:
	reset()
	if enabled and _mid:
		var starter: String = Sounds.Profiles.STARTERS.get(_profile, "key")
		var cranking := .85 if _profile in ["heritage", "super", "rally"] else .65
		_ignition = cranking / _pitch
		var level := -16.5 if _profile == "rally" else -13.5
		_starter = Sounds.one(_motor, starter, level, _pitch, Sounds.CABIN)


func _shot(id: String, level: float, rate := 1.0) -> void:
	Sounds.one(_motor, id, level, _pitch * rate, Sounds.CABIN)


func update(dt: float, car: RigidBody3D, longitudinal: float, pedal: float,
		torque: float, brake: float, backwards: bool) -> void:
	var mps := car.linear_velocity.slide(car.global_basis.y).length()
	var drive := clampf(lerpf(torque, pedal, .62), 0, 1)
	_throttle = lerpf(_throttle, drive, 1.0 - exp(-dt * (14 if drive > _throttle else 8)))
	if _mid:
		var side := absf(car.linear_velocity.dot(car.global_basis.x))
		var slip := maxf(brake, smoothstep(2.5, 12.0, side))
		_transmission(dt, longitudinal, backwards, slip, pedal)
		_combustion(dt, pedal)
	else:
		_electric(dt, mps, longitudinal)
	_tyres.update(dt, car.wheels, mps, brake, cabin)
	var reverse := .126 * smoothstep(.32, 6, mps) if backwards else 0.0
	Sounds.layer(_reverse, reverse, .47 + .10 * mps, dt, .105, .094)
	_events(dt, car, mps, backwards)


func _electric(dt: float, mps: float, speed: float) -> void:
	# The low-speed pedestrian warning fades into the reduction gear.
	# Inverter pitch follows road speed even on regenerative braking.
	var rolling := smoothstep(.12, 1.6, mps)
	var alert := rolling * (1.0 - smoothstep(4.0, 9.0, mps))
	var ratio := .68 if _profile == "kelp" else .85
	Sounds.layer(_approach, alert * (.045 if cabin else .085), ratio + .026 * mps, dt, .12, .23)
	var regen := smoothstep(1.0, 5.0, (_last_speed - mps) / maxf(dt, .001))
	var motor := .064 + .133 * _throttle + .048 * regen * (1.0 - _throttle)
	Sounds.layer(_motor, rolling * motor, .49 + 2.08 * minf(1, speed), dt, .068, .14)


func _transmission(dt: float, speed: float, backwards: bool, slip: float, pedal: float) -> void:
	_shift = maxf(0, _shift - dt)
	_hold = maxf(0, _hold - dt)
	_blip *= exp(-dt * 9.5)
	var fraction := speed / float(GEARS[_gear])
	if backwards != _backwards:
		_gear = 0
		_shift = 0.0
		_hold = .22
	elif not backwards and _hold == 0.0:
		# Use pedal intent for the shift decision. The smoothed torque still
		# holds for a moment on lift and would trigger a spurious upshift.
		var up := .56 + .4 * maxf(_throttle, pedal)
		if pedal > .08 and slip < .28 and fraction > up and _gear + 1 < GEARS.size():
			_gear += 1
			_shift = _shift_time
			_shift_from = _rpm
			_hold = _shift_time + .19
			_shot("shift", -30.0 + 7.0 * _throttle, 1.04 - .034 * _gear)
		elif _gear > 0 and speed < float(GEARS[_gear - 1]) * (.36 + .34 * pedal):
			_gear -= 1
			_hold = .26
			_blip = smoothstep(.23, .62, _rpm) * (.8 if _sport else .36)
	# Take up drive smoothly on launch. In a powered slide the wheel speed
	# alone understates crank speed. Only the sound follows this estimate.
	var coupled := .077 + .905 * speed / float(GEARS[_gear])
	var free := IDLE + ((.218 if _sport else .14) + .36 * slip) * _throttle
	var target := maxf(free, coupled + _throttle * .037)
	target += .051 * _blip + .105 * slip * _throttle * (1.0 - target)
	target = clampf(target, IDLE, 1.01)
	if _shift > 0:
		var progress := 1.0 - _shift / _shift_time
		_rpm = lerpf(_shift_from, target, smoothstep(.09, .94, progress))
	else:
		var response := 6.8 if _heavy else (12.2 if _sport else 9.1)
		_rpm = lerpf(_rpm, target, 1.0 - exp(-response * dt))


func _start_gain(dt: float, drive: float) -> float:
	_ignition = maxf(0, _ignition - dt * (1.0 + 3.0 * drive))
	if drive > .1:
		_fading_key = true
	if _fading_key and is_instance_valid(_starter):
		_starter.volume_db -= dt * 110.0
		if _starter.volume_db < -60.0:
			_starter.queue_free()
			_starter = null
	return 1.0 - smoothstep(0.0, .28, _ignition)


func _combustion(dt: float, drive: float) -> void:
	var running := _start_gain(dt, drive)
	var phase := 1.0 - _shift / _shift_time
	var cut := smoothstep(0, .26, phase) * (1.0 - smoothstep(.45, .96, phase))
	var power := _throttle * (1.0 - .78 * cut)
	# The pressure in the manifold trails the pedal. Opening the throttle or
	# taking up the next gear produces a short intake bark, never a fixed sample.
	var opening := maxf(power - _manifold, 0.0)
	var closing := maxf(_manifold - power, 0.0)
	_manifold = lerpf(_manifold, power, 1.0 - exp(-dt * (4.4 if _heavy else 6.8)))
	var moving := smoothstep(.17, .395, _rpm)
	var high := smoothstep(.53, .84, _rpm)
	var idle := (.18 + .102 * power) * sqrt(1.0 - moving)
	var load := moving * (.045 + (.201 if _sport else .185) * power + .04 * _manifold)
	var closed := (1.0 - _throttle) * (1.0 - _throttle)
	var coast := moving * ((.127 + .079 * _rpm) * closed + .108 * closing + .043 * cut)
	var intake := .094 * power * power + .162 * opening + .067 * _blip
	intake *= smoothstep(.135, .315, _rpm) * lerpf(.76, 1.17, high)
	var pipe := .058 + (.198 if _sport else .167) * power + .061 * _manifold
	pipe = (pipe + .065 * _blip) * smoothstep(.175, .38, _rpm)
	if cabin:
		pipe *= .48 if _enclosed else .86
		intake *= 1.28 if _enclosed else 1.04
	_cursor = fmod(_cursor + dt, 3.0)
	# One RPM drives all registers, independent of their gain envelopes.
	var rate := _rpm / LOAD_RPM
	_layer(_motor, idle * running, .73 + _rpm * 1.68, dt)
	_layer(_mid, load * sqrt(1.0 - high) * running, rate, dt)
	_layer(_pull, load * sqrt(high) * running, _rpm / PULL_RPM, dt)
	_layer(_exhaust, pipe * running, rate * _pipe_rate, dt)
	_layer(_intake, intake * running, rate * _pipe_rate / 1.25, dt)
	_layer(_coast, coast * running, rate * _coast_rate / 1.21, dt)
	if _sport:
		_overrun(dt, drive, power)


func _layer(player: AudioStreamPlayer, gain: float, rate: float, dt: float) -> void:
	player.pitch_scale = rate * _pitch
	Sounds.layer(player, gain, player.pitch_scale, dt, .036, .048, _cursor)


func _overrun(dt: float, drive: float, power: float) -> void:
	# A shift interrupts torque briefly, but only a real pedal release vents
	# accumulated pressure. Repeated short taps cannot retrigger a full blast.
	if drive > .6 and _rpm > .54:
		_lift_armed = true
	if _lift_armed and drive < .13:
		_lift_armed = false
		if _rpm > .44 and _boost > .24:
			var rate := .78 + .32 * _rpm + .063 * _lift_variant
			if _profile in ["rally", "sport"]:
				_shot("spill" if _lift_variant == 0 else "vent", -37 + 9 * _boost, rate)
			else:
				_shot("lift" + str(_lift_variant), -32 + 8 * _boost, rate)
			_lift_variant = 1 - _lift_variant
		_boost = 0.0
	var charge := power * smoothstep(.32, .76, _rpm)
	_boost = lerpf(_boost, charge, 1.0 - exp(-dt * 3.1))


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
			_shot("release", -21.0, .92 + .06 * _pitch)
			_charged = false
