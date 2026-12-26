extends RefCounted

## RPM is an acoustic estimate. It must not change the forces, the automatic
## reverse decision, or the real wheel rotations computed by car.gd.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Tyres := preload("res://scripts/game/cars/tyre_audio.gd")
const GEARS := [.268, .438, .613, .793, .959, 1.14]
const IDLE := .16
const LOW_RATE := .875
const FULL_PEDAL := .96
const LIMITER_DWELL := .36
var _voices: Array[AudioStreamPlayer] = []
var _profile: String
var _motor: AudioStreamPlayer
var _mid: AudioStreamPlayer
var _pull: AudioStreamPlayer
var _limiter: AudioStreamPlayer
var _time_at_limit := 0.0
var _coast: AudioStreamPlayer
var _exhaust: AudioStreamPlayer
var _intake: AudioStreamPlayer
var _approach: AudioStreamPlayer
var _pipe_rate: float
var _coast_rate: float
var _enclosed := false
var _manifold := 0.0
var _blip := 0.0
var _launch: AudioStreamPlayer
var _gentle: AudioStream
var _hard: AudioStream
var _launch_ready := false
var _launch_time := 0.0
var _launch_gain := 0.0
var _idle_at: float
var _idle_rate: float
var _catch_time: float
var _reverse: AudioStreamPlayer
var _tyres: Tyres
var _pitch: float
var _tail_gain: float
var _gearing: float
var _sport: bool
var _heavy: bool
var _gear := 0
var _rpm := IDLE
var _rate := LOW_RATE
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
	var start := car.get_child_count()
	_profile = Sounds.Profiles.for_model(model_id)
	var tune: Vector3 = Sounds.Profiles.TUNES[model_id]
	_pitch = tune.x
	_tail_gain = tune.y
	_gearing = tune.z
	_cursor = (model_id.hash() % 997) * .003
	_sport = _profile in Sounds.Profiles.TURBO_PROFILES or _profile in ["super", "heritage"]
	_heavy = _profile in ["bus", "diesel", "van", "mesa", "sweeper"]
	_enclosed = model_id not in Sounds.Profiles.OPEN_SEATS
	_idle_rate = lerpf(1.0, _pitch, .75)
	if _profile not in ["arc", "kelp"]:
		var key := Sounds.Profiles.startup(model_id)
		_motor = Sounds.voice(car, key.clip, Sounds.CABIN)
		var clip := _motor.stream as AudioStreamWAV
		_idle_at = float(clip.loop_begin) / clip.mix_rate
		_catch_time = key.catch / _idle_rate
		_mid = Sounds.voice(car, "load_" + _profile, Sounds.CABIN)
		_pull = Sounds.voice(car, "pull_" + _profile, Sounds.CABIN)
		if Sounds.Profiles.LIMITERS.has(model_id):
			_limiter = Sounds.voice(car, Sounds.Profiles.LIMITERS[model_id], Sounds.CABIN)
		_shift_time = .292 if _heavy else (.154 if _sport else .224)
		if _profile == "heritage":
			_shift_time = .252
		var engine: Dictionary = Sounds.Profiles.ENGINES[_profile]
		_exhaust = Sounds.voice(car, "exhaust_" + engine.pipe, Sounds.CABIN)
		_intake = Sounds.voice(car, "intake_" + engine.pipe, Sounds.CABIN)
		_launch = Sounds.voice(car, key.depart, Sounds.CABIN)
		_gentle = _launch.stream
		_hard = Sounds.clip("launch_" + engine.pipe)
		_coast = Sounds.voice(car, "coast_" + engine.coast, Sounds.CABIN)
		_pipe_rate = float(engine.hz) / Sounds.Profiles.EXHAUST_HZ[engine.pipe]
		_coast_rate = float(engine.hz) / Sounds.Profiles.COAST_HZ[engine.coast]
	else:
		_motor = Sounds.voice(car, "motor_" + _profile, Sounds.CABIN)
		_approach = Sounds.voice(car, "ev_approach", Sounds.CABIN)
	_reverse = Sounds.voice(car, "reverse", Sounds.CABIN)
	# Wheel size and engine tune are unrelated. Use the same rolling radius
	# as the contact solver, with a small downward trim for heavier loads.
	var radius: float = car.wheels[0].mount.y
	var tread := clampf(1.0 + .68 * (.325 - radius) - (car.mass - 1650.0) * .000017, .90, 1.08)
	_tyres = Tyres.new(car, tread, model_id)
	for i in range(start, car.get_child_count()):
		var voice := car.get_child(i) as AudioStreamPlayer
		if voice:
			_voices.append(voice)


func dispose() -> void:
	for voice in _voices:
		if is_instance_valid(voice):
			voice.free()
	_voices.clear()


func reset() -> void:
	_gear = 0
	_cooldown = .45
	_last_speed = 0.0
	_last_stroke = 0.0
	_shift = 0.0
	_boost = 0.0
	_manifold = 0.0
	_blip = 0.0
	_launch_ready = true
	_launch_time = 0.0
	_launch_gain = 0.0
	# Let the load estimator settle before picking a gear on a rolling start.
	_hold = .24
	_rpm = IDLE
	_rate = LOW_RATE
	_time_at_limit = 0.0
	_throttle = 0.0
	_backwards = false
	_charged = false
	_ignition = 0.0
	_lift_armed = false
	_tyres.reset()
	for layer: AudioStreamPlayer in [_motor, _mid, _pull, _limiter, _coast, _exhaust, _intake, _launch, _approach, _reverse]:
		if layer:
			layer.stop()
			layer.volume_db = -70
	for shot: AudioStreamPlayer in _motor.get_children():
		shot.stop()
		shot.queue_free()


func active(enabled: bool) -> void:
	reset()
	if not enabled:
		return
	if _mid:
		_ignition = _catch_time
		_motor.volume_linear = .23
		_motor.pitch_scale = _idle_rate
		_motor.play()
	else:
		_shot("contactor", -21.0)


func _shot(id: String, level: float, rate := 1.0) -> void:
	Sounds.one(_motor, id, level, _pitch * rate, Sounds.CABIN)


func update(dt: float, car: RigidBody3D, longitudinal: float, pedal: float,
		torque: float, brake: float, backwards: bool) -> void:
	var mps := car.linear_velocity.slide(car.global_basis.y).length()
	_cursor += dt
	# The inlet closes before residual torque disappears at the wheels.
	var drive := clampf(lerpf(torque, pedal, .62), 0, minf(1.0, pedal + .08))
	_throttle = lerpf(_throttle, drive, 1.0 - exp(-dt * (14 if drive > _throttle else 12)))
	if _mid:
		var side := absf(car.linear_velocity.dot(car.global_basis.x))
		var slip := maxf(brake, smoothstep(2.5, 12.0, side))
		_transmission(dt, longitudinal / _gearing, backwards, slip, pedal)
		var held := brake > .05 and mps < 1.0
		_combustion(dt, pedal, mps, backwards, held)
	else:
		_electric(dt, mps, longitudinal)
	_tyres.update(dt, car.wheels, mps, brake, cabin)
	var reverse := .095 * smoothstep(.32, 6, mps) if backwards else 0.0
	Sounds.layer(_reverse, reverse, .86 + .032 * minf(mps, 11.0), dt, .105, .094)
	_events(dt, car, mps, backwards)


func _electric(dt: float, mps: float, speed: float) -> void:
	# The low-speed pedestrian warning fades into the reduction gear.
	# Inverter pitch follows road speed even on regenerative braking.
	var rolling := smoothstep(.32, 5.2, mps)
	var alert := smoothstep(.12, 1.6, mps) * (1.0 - smoothstep(4.0, 9.0, mps))
	var ratio := .94 if _profile == "kelp" else 1.02
	Sounds.layer(_approach, alert * (.021 if cabin else .037), ratio + .006 * mps, dt, .14, .21)
	var regen := smoothstep(1.0, 5.0, (_last_speed - mps) / maxf(dt, .001))
	var motor := .039 + .079 * _throttle + .035 * regen * (1.0 - _throttle)
	var pitch := _pitch * (.915 + .32 * minf(1, speed))
	Sounds.layer(_motor, rolling * motor * _tail_gain, pitch, dt, .088, .18, _cursor)


func _transmission(dt: float, speed: float, backwards: bool, slip: float, pedal: float) -> void:
	_shift = maxf(0, _shift - dt)
	_hold = maxf(0, _hold - dt)
	_blip *= exp(-dt * 9.5)
	var fraction := speed / float(GEARS[_gear])
	var pinned := _limiter != null and not backwards and pedal >= FULL_PEDAL
	if backwards != _backwards:
		_gear = 0
		_shift = 0.0
		_hold = .22
	elif not backwards and _hold == 0.0:
		# Use pedal intent for the shift decision. The smoothed torque still
		# holds for a moment on lift and would trigger a spurious upshift.
		var up := .56 + .4 * maxf(_throttle, pedal)
		# Let a couple of cuts through on a full-throttle upshift. A rolling
		# start above this gear's range still needs to catch up immediately.
		var wait_for_cut := pinned and fraction < 1.16 and _time_at_limit < LIMITER_DWELL
		if pedal > .08 and slip < .28 and fraction > up and _gear + 1 < GEARS.size() and not wait_for_cut:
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
	if _limiter and _gear == GEARS.size() - 1:
		# The actual soft speed cap is reached before the end of sixth.
		coupled = lerpf(coupled, .98, smoothstep(.925, .958, speed))
	var takeup := (.19 if _sport else .13) * (1.0 - smoothstep(.1, .61, coupled))
	var free := IDLE + (takeup + .36 * slip) * _throttle
	var engaged := coupled + _throttle * .037
	var target := maxf(free, engaged)
	if _gear == 0:
		# The clutch closes progressively, avoiding a sustained note at launch.
		target += smoothstep(.035, .28, coupled) * .056 * _throttle * (1.0 - smoothstep(.28, .55, coupled))
	target += .051 * _blip + .105 * slip * _throttle * (1.0 - target)
	target = clampf(target, IDLE, 1.01)
	if _ignition > .09:
		_rpm = IDLE
	elif _shift > 0:
		var progress := 1.0 - _shift / _shift_time
		_rpm = lerpf(_shift_from, target, smoothstep(.09, .94, progress))
	elif pinned and _gear == 0 and slip > .8 and speed < .08:
		# With the wheels held, let the engine rev independently of road speed.
		if _ignition <= 0.0:
			_rpm = move_toward(_rpm, 1.0, dt * .58)
	else:
		var response := 6.8 if _heavy else (12.2 if _sport else 9.1)
		_rpm = lerpf(_rpm, target, 1.0 - exp(-response * dt))


func _start_gain(dt: float, drive: float) -> float:
	# With the pedal already down, skip part of the starter turns. Keep the
	# actual catch intact instead of fading away a half-played crank.
	if drive > .1 and _ignition > .315 and is_equal_approx(_ignition, _catch_time):
		_ignition = .315
		_motor.seek((_catch_time - _ignition) * _idle_rate)
	_ignition = maxf(0, _ignition - dt)
	return 1.0 - smoothstep(0, .09, _ignition)


func _take_up(dt: float, mps: float, pedal: float, running: float, blocked: bool) -> float:
	# A complete pull-away recorded under the corresponding load owns the
	# first part of first gear. Never replay it at speed, in reverse or on lift.
	if mps < .68 and _throttle < .05 and not _launch.playing:
		_launch_ready = true
	if mps > 4.0 or (blocked and pedal > .11):
		_launch_ready = false
	if _launch_ready and _gear == 0 and pedal > .11 and running > .84:
		_launch_ready = false
		_launch_time = 0.0
		_launch_gain = 0.0
		_launch.stream = _hard if pedal >= .73 else _gentle
		_launch.pitch_scale = _idle_rate
		_launch.volume_db = -70
		_launch.play()
	if not _launch.playing:
		return 0.0

	# Keep the recorded firing rhythm near its native speed. Transfer to
	# RPM-driven playback as the driver changes input or approaches a shift.
	var hard := _launch.stream == _hard
	var demand := pedal - (.92 if hard else .48)
	var rate := _idle_rate * clampf(1.0 + .22 * demand, .92, 1.09)
	_launch.pitch_scale = lerpf(_launch.pitch_scale, rate, 1.0 - exp(-dt * 8.0))
	_launch_time += dt * _launch.pitch_scale
	var fraction := _launch_time / _launch.stream.get_length()
	var attack := smoothstep(.0, .11 if hard else .23, _launch_time)
	var weight := attack * smoothstep(.055, .39, pedal) * (1.0 - smoothstep(.58, .92, fraction))
	weight *= 1.0 - smoothstep(.57, .81, _rpm)
	if blocked or _gear != 0 or pedal < .07 or (hard and pedal < .44):
		weight = 0.0
	elif not hard:
		weight *= 1.0 - smoothstep(.68, .97, pedal)
	_launch_gain = lerpf(_launch_gain, weight, 1.0 - exp(-dt * (14.0 if weight > _launch_gain else 10.0)))
	var level := (.161 + .132 * _throttle) * lerpf(1.0, _tail_gain, .33)
	_launch.volume_linear = maxf(.0001, level * _launch_gain)
	if fraction >= 1.0 or (_launch_time > .14 and _launch_gain < .008 and weight < .008):
		_launch.stop()
		return 0.0
	return _launch_gain


func _combustion(dt: float, drive: float, mps: float, backwards: bool, held: bool) -> void:
	var running := _start_gain(dt, drive)
	var phase := 1.0 - _shift / _shift_time
	var cut := smoothstep(0, .26, phase) * (1.0 - smoothstep(.45, .96, phase))
	var power := _throttle * (1.0 - .68 * cut)
	# The pressure in the manifold trails the pedal. Opening the throttle or
	# taking up the next gear produces a short intake bark, never a fixed sample.
	var opening := maxf(power - _manifold, 0.0)
	var closing := maxf(_manifold - power, 0.0)
	_manifold = lerpf(_manifold, power, 1.0 - exp(-dt * (4.4 if _heavy else 6.8)))
	var attack := _take_up(dt, mps, drive, running, backwards or held)
	var moving := smoothstep(.188, .357, _rpm)
	# Smooth the shaft speed once. Interpolating each player at different
	# attack/release rates makes the two recordings beat during a shift.
	_rate = lerpf(_rate, LOW_RATE + .90 * (_rpm - IDLE), 1.0 - exp(-dt * 38.0))
	var mid_rate := _rate * _pitch
	var top_rate := mid_rate / Sounds.Profiles.PULL_RATIO
	var high := smoothstep(.815 * Sounds.Profiles.PULL_RATIO, 1.36, mid_rate)
	var idle := lerpf(.226, .177, running) * sqrt(1.0 - moving * running) * (1.0 - .78 * attack)
	var closed := (1.0 - _throttle) * (1.0 - _throttle) * (1.0 - smoothstep(.01, .19, power))
	var load := sqrt(moving) * (.067 + (.213 if _sport else .193) * power + .049 * _manifold)
	load *= 1.0 - .68 * closed
	var coast := moving * ((.127 + .079 * _rpm) * closed + .108 * closing + .043 * cut)
	var intake := .056 * power * power + .16 * opening + .062 * _blip
	intake *= smoothstep(.135, .315, _rpm) * lerpf(.76, 1.17, high)
	var pipe := .044 + (.133 if _sport else .107) * power + .038 * _manifold
	pipe = (pipe + .057 * _blip) * smoothstep(.183, .39, _rpm)
	pipe *= _tail_gain * (1.0 - .55 * closed)
	if cabin:
		pipe *= .48 if _enclosed else .86
		intake *= 1.28 if _enclosed else 1.04
	# Start and idle share one take. If it goes silent and restarts, enter
	# beyond the non-looping intro so ignition cannot replay at a stop.
	var idle_speed := _idle_rate * (1.0 + .148 * moving * running)
	Sounds.layer(_motor, idle, idle_speed, dt, .071, .091, _idle_at)
	# Retain the energy in the main motor as the shared tailpipe reaches
	# its usable range. On a closed throttle the coast can carry it alone.
	var pipe_rate := mid_rate * _pipe_rate
	var pipe_mix := Sounds.Profiles.shared_weight(pipe_rate)
	load = sqrt(load * load + .75 * pipe * pipe * (1.0 - pipe_mix * pipe_mix))
	pipe *= pipe_mix
	var coast_rate := mid_rate * _coast_rate
	var coast_mix := Sounds.Profiles.shared_weight(coast_rate)
	coast *= lerpf(coast_mix, 1.0, closed)
	var weight := running * sqrt(maxf(0.0, 1.0 - .965 * attack * attack))
	weight *= lerpf(1.0, coast_mix, closed)
	if _limiter:
		var cutting := drive >= FULL_PEDAL and _rpm >= .94 and _shift == 0.0 and not backwards and running >= .99
		_time_at_limit = _time_at_limit + dt if cutting else 0.0
		var gain := .30 if cabin else .41
		Sounds.layer(_limiter, gain if cutting else 0.0, 1.0, dt, .023, .017)
		# The recording already includes the engine between cuts.
		var mix := clampf(_limiter.volume_linear / gain, 0.0, 1.0)
		weight *= 1.0 - .87 * mix
		intake *= 1.0 - .75 * mix
	_layer(_mid, load * sqrt(1.0 - high) * weight, mid_rate, dt)
	_layer(_pull, load * sqrt(high) * weight, top_rate, dt)
	_layer(_exhaust, pipe * weight, pipe_rate, dt)
	_layer(_intake, intake * running * (1.0 - .66 * attack), (.84 + .33 * _rpm) * _pitch, dt)
	_layer(_coast, coast * running, coast_rate, dt)
	if _sport and not backwards:
		_overrun(dt, drive, power)
	elif backwards:
		_lift_armed = false
		_boost = 0.0


func _layer(player: AudioStreamPlayer, gain: float, rate: float, dt: float) -> void:
	player.pitch_scale = clampf(rate, .8, 1.52)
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
			if _profile in Sounds.Profiles.TURBO_PROFILES:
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
		var loss := _last_speed - mps
		if loss > maxf(3.2, 32.0 * dt):
			_shot("impact", -20.0 + 12.0 * smoothstep(3.2, 14.0, loss))
			_cooldown = .73
		elif mps > 3.2 and stroke - _last_stroke > .052:
			_shot("shock", -21.0 + 8.0 * smoothstep(.052, .15, stroke - _last_stroke))
			_cooldown = .105
	_last_stroke = stroke
	_last_speed = mps
	if backwards != _backwards:
		_backwards = backwards
		_shot("shift" if _mid else "contactor", -24, .93)
	if _profile in ["bus", "diesel"]:
		if mps > 5.0:
			_charged = true
		elif mps < .8 and _charged:
			_shot("release", -21.0, .92 + .06 * _pitch)
			_charged = false
