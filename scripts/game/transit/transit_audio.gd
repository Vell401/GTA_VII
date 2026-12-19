extends RefCounted

## Seat-relative layers stay audible even with the chase camera 145 m astern.
const Sounds := preload("res://scripts/audio/sounds.gd")
var _profile: String
var _engine: AudioStreamPlayer
var _rush: AudioStreamPlayer
var _detail: AudioStreamPlayer
var _compressor: AudioStreamPlayer
var _rolling: AudioStreamPlayer
var _pump: AudioStreamPlayer
var _pumping := false
var _torque := 0.0
var _fan := 0.0
var _inside := 0.0
var _gust := 0.0
var _gust_target := 0.0
var _gust_in := 0.0
var _rng := RandomNumberGenerator.new()
var _prior_speed := 0.0
var _rigging_in := 4.0
var _joints := PackedFloat32Array()
var _car_spacing := 0.0
var _last_distance := -1.0
var _last_warning := ""
var _stall := false
var _locked := 0.0
var cabin := false


func _init(carrier: Node3D, kind: String, model_id: String) -> void:
	_profile = Sounds.Profiles.for_model(model_id)
	_engine = Sounds.voice(carrier, "motor_" + _profile, Sounds.CABIN)
	var bed := "wake" if kind == "marine" else ("track" if kind == "rail" else "wind")
	_rush = Sounds.voice(carrier, bed, Sounds.CABIN)
	_detail = Sounds.voice(carrier, detail_for(_profile), Sounds.CABIN)


static func detail_for(profile: String) -> String:
	match profile:
		"aster", "cinder":
			return "fan_" + profile
		"marisma", "oriole":
			return "rotor_cabin"
		"rail":
			return "inverter"
		"brisa", "rib", "launch":
			return "idle_outboard"
		"sloop", "yacht":
			return "idle_yacht"
		_:
			return "idle_ship"


func active(enabled: bool) -> void:
	_last_distance = -1.0
	_stall = false
	_last_warning = ""
	_locked = 0.0
	_rigging_in = 4.0
	_torque = 0.0
	_fan = 0.0
	_inside = 0.0
	_gust = 0.0
	_gust_in = 0.0
	_prior_speed = 0.0
	_compressor = null
	_rolling = null
	_pump = null
	_pumping = false
	for shot: AudioStreamPlayer in _engine.get_children():
		shot.stop()
		shot.queue_free()
	for layer: AudioStreamPlayer in [_engine, _rush, _detail]:
		if enabled:
			# Independent tapes. Keep their playheads running through changes of view.
			layer.volume_db = -70.0
			layer.play(_rng.randf() * layer.stream.get_length())
		else:
			layer.stop()


func event(id: String, db := -13.0, pitch := 1.0) -> void:
	if _engine.playing:
		Sounds.one(_engine, id, db, pitch, _engine.bus)


func warning(boundary: String, stalling: bool) -> void:
	if stalling and not _stall:
		event("stall", -15)
	if not stalling and boundary != _last_warning and not boundary.is_empty():
		event(boundary, -17)
	_stall = stalling
	_last_warning = "" if stalling else boundary


func bump(severity: float) -> void:
	if _locked <= 0.0 and severity > .68:
		event("berth", -17.0 if severity < 3.0 else -11.0)
		_locked = .81


func gear(delta: float, moving: bool, lowering: bool) -> void:
	if moving and not _pump:
		_pump = Sounds.voice(_engine, "hydraulic", _engine.bus)
	if _pump:
		Sounds.layer(_pump, .105 if moving else 0., .92 if lowering else 1.07, delta, .036, .063)
	if _pumping and not moving:
		event("gear_lock", -15.0)
	_pumping = moving


func door(body: Node3D, at: Vector3, opening: bool, complete: bool) -> void:
	var id := "latch" if opening else "shut"
	if not complete:
		if _profile == "aster":
			id = "stairs"
		elif not opening:
			return
	elif opening or _profile == "aster":
		return
	var level := -16.0 if complete else -19.0
	if _engine.playing:
		event(id, level)
	else:
		Sounds.nearby(body, at + Vector3.UP, id, level, 17.0)


func _view(delta: float) -> void:
	_inside = lerpf(_inside, 1.0 if cabin else 0.0, 1.0 - exp(-delta * 8.5))


static func _blend(layer: AudioStreamPlayer, gain: float, pitch: float, weight: float) -> void:
	# Don't sweep down from the pitch left by the previous driver on entry.
	if layer.volume_linear < .001:
		layer.pitch_scale = pitch
	Sounds.blend(layer, gain, pitch, weight)


func _wind(delta: float, gain: float, pitch: float) -> void:
	# Vary the airflow between gusts without detuning a governed rotor or turbine.
	_gust_in -= delta
	if _gust_in <= 0.0:
		_gust_in = _rng.randf_range(.43, 1.64)
		_gust_target = _rng.randf_range(-1., 1.)
	_gust = lerpf(_gust, _gust_target, 1.0 - exp(-delta * 3.8))
	_blend(_rush, gain * (1.0 + .18 * _gust), pitch + .036 * _gust, 1.0 - exp(-delta * 6.2))


func _turbine(delta: float, gain: float, pitch: float) -> void:
	# The gas generator responds before the heavier fan or main rotor.
	# Keep its brief whine distinct from the sustained note at cruise.
	if not _compressor:
		var clip := "fan_cinder" if _profile in ["aster", "oriole"] else "fan_aster"
		_compressor = Sounds.voice(_engine, clip, _engine.bus)
	Sounds.layer(_compressor, gain, pitch, delta, .075, .22)


func mix_marine(delta: float, speed: float, throttle: float, turn: float, wave: float) -> void:
	_view(delta)
	_locked = maxf(0.0, _locked - delta)
	var s := clampf(speed, 0., 1.)
	var ship := _profile in ["cargo", "ferry"]
	var outboard := _profile in ["brisa", "rib"]
	# Signed shaft speed passes through neutral when the prop reverses.
	# Closing the throttle leaves the hull moving long after the motor settles.
	var target := clampf(throttle, -1., 1.) * (.78 if throttle < 0.0 else 1.0)
	var inertia := .74 if ship else (.16 if outboard else .32)
	if absf(target) < absf(_torque):
		inertia *= 1.55
	_torque = lerpf(_torque, target, 1.0 - exp(-delta / inertia))
	var load := absf(_torque)
	var shaft := load * (.52 + .38 * s) + .1 * s
	var drive := smoothstep(.08, .68, shaft)
	var pitch := .74 + .44 * shaft if ship else .56 + .81 * shaft
	var motor := (.135 + .215 * load + .069 * s) * sqrt(drive)
	var idle := (.18 + .04 * load) * sqrt(1.0 - .95 * drive)
	# The propeller labours as the bow lifts. Planing frees the shaft and
	# putting the helm over loads it again, even before hull speed changes.
	var drag := .48 * s * absf(turn)
	if outboard or _profile == "yacht":
		drag += smoothstep(.08, .29, s) * (1.0 - smoothstep(.31, .62, s))
	pitch *= 1.0 - load * (.062 * drag + (.003 if ship else .011) * sin(wave))
	motor *= 1.0 + .11 * drag
	# Prop wash builds at the stern under power. Spray along the hull follows
	# the actual turn and the same wave phase as the visible pitch and heave.
	var spray := .235 * sqrt(s) * (1.0 + .25 * absf(turn) + .094 * sin(wave))
	var wash := (.12 if _torque < 0. else .055) * load * (1.0 - s)
	wash += (.034 if ship else .11) * sqrt(load) * maxf(0., absf(target) - load)
	if _profile == "sloop":
		motor *= .58
		spray *= 1.2
		_rigging_in -= delta * smoothstep(.08, .42, s)
		if _rigging_in <= 0.0:
			event("rigging", -24)
			_rigging_in = _rng.randf_range(8.0, 17.0)
	elif ship:
		spray *= .51 if _profile == "cargo" else .76
	# The small runabouts have an open helm. A high bridge hears less wake.
	var helm := _inside * (.44 if outboard or _profile == "sloop" else 1.0)
	var blend := 1.0 - exp(-delta * 13.0)
	_blend(_engine, motor * (1.0 - .32 * helm), pitch, blend)
	_blend(_detail, idle * (1.0 + .19 * helm), .88 + .31 * shaft, blend)
	var water := (wash + spray) * (1.0 - .56 * helm)
	var tail := .12 if water > _rush.volume_linear else (.77 if ship else .42)
	_blend(_rush, water, (.68 if ship else .83) + .28 * s + .06 * load, 1.0 - exp(-delta / tail))


func mix_jet(delta: float, speed: float, rpm: float, grounded: bool, slip: float, normal: float) -> void:
	_view(delta)
	# Fan inertia trails the core. The intake is most prominent during a
	# run-up and stays audible briefly as the exhaust dies back on approach.
	var small := _profile == "cinder"
	var s := clampf(speed, 0., 1.25)
	var spool := .31 if small else .44
	_torque = lerpf(_torque, rpm, 1.0 - exp(-delta / (spool if rpm > _torque else spool * 1.7)))
	_fan = lerpf(_fan, _torque, 1.0 - exp(-delta / (spool * 1.4)))
	var surge := clampf((rpm - _torque) * 3.2, -1., 1.)
	var transient := minf(1.0, absf(_torque - _fan) * 5.0)
	var ram := smoothstep(.06, .87, s)
	var flow := smoothstep(.2, 4.5, absf(slip) + .76 * absf(normal))
	# Crossflow changes the inlet tone during a turn. In steady flight
	# turbulence shifts the balance between the intake and the airframe.
	var pressure := ram * (.21 * _gust - .31 * flow)
	var exhaust := pow(_torque, 1.3) * lerpf(.343 - .067 * ram, .206, _inside)
	exhaust *= 1.0 + .18 * surge
	var inlet := sqrt(_fan) * (.106 + .117 * transient + .042 * _inside) * (1.0 - pressure)
	var whine := sqrt(rpm) * (.036 + .129 * absf(surge))
	_turbine(delta, whine, (.48 + .84 * rpm) * (1.19 if small else .95))
	var blend := 1.0 - exp(-delta * 14.0)
	_blend(_engine, exhaust, .62 + .44 * _torque, blend)
	_blend(_detail, inlet, .39 + (.74 + .115 * ram + .038 * pressure) * _fan, blend)
	# Tyre rumble drops away on rotation. Crossflow stays with the airframe.
	var air := .052 * _torque + s * (.153 if grounded else .239 + .15 * flow)
	_wind(delta, air * (1.0 - .24 * _inside), .72 + .34 * s + .09 * flow)
	if grounded and s > .01 and not _rolling:
		_rolling = Sounds.voice(_engine, "road", _engine.bus)
	if _rolling:
		var roll := smoothstep(.007, .30 if small else .37, s) if grounded else 0.0
		Sounds.layer(_rolling, roll * (.283 + .025 * _inside), .64 + 1.28 * s, delta, .063, .092)


func mix_rotor(delta: float, speed: float, rpm: float, power: float, height: float, climb: float) -> void:
	_view(delta)
	# Use the animated rotor speed for blade cadence. Collective changes
	# blade loading while the gearbox and the air under the disc respond.
	var load := smoothstep(.55, 1., power)
	_torque = lerpf(_torque, load, 1.0 - exp(-delta * 3.4))
	var collective := absf(load - _torque)
	var sink := smoothstep(0., 6., -climb)
	var slap := (.164 + .216 * load + .075 * sink + .066 * collective) * rpm
	slap *= (1.0 - .48 * _inside) * (1.0 + .105 * _gust)
	var drive := (.11 + .16 * _inside) * rpm * (.83 + .17 * load)
	var ratio := 1.07 if _profile == "oriole" else .93
	var turbine := sqrt(rpm) * (.044 + .085 * collective + .057 * (1.0 - rpm))
	_turbine(delta, turbine, .46 + .49 * sqrt(rpm) + .19 * _torque)
	_engine.pitch_scale = maxf(.12, rpm)
	_engine.volume_linear = lerpf(_engine.volume_linear, slap, 1.0 - exp(-delta * 11.0))
	_blend(_detail, drive, ratio * (.41 + .54 * rpm + .064 * load), 1.0 - exp(-delta * 6.0))
	var s := clampf(speed, 0., 1.18)
	var ground := 1.0 - smoothstep(.4, 13., height)
	var wash := rpm * rpm * (.042 + .141 * ground + .057 * load + .065 * sink + .1 * collective)
	_wind(delta, (.18 * s + wash) * (1.0 - .53 * _inside), .63 + .19 * rpm + .31 * s)


func track(stops: Array, spacing: float) -> void:
	# Match viaduct.gd. Each station occupies 23.3 m on either side of the
	# stop and the remaining beam is divided into equal spans up to 16 m.
	_car_spacing = spacing
	_last_distance = -1.0
	_joints.clear()
	for i in range(1, stops.size()):
		var start: float = stops[i - 1] + 23.3
		var length: float = stops[i] - 23.3 - start
		if length <= 0.0:
			continue
		var count := ceili(length / 16.0)
		for j in count + 1:
			_joints.append(start + j * length / count)


func _bogie(distance: float, center: float, level: float) -> void:
	# Trigger each tyre at its crossing, including in reverse. The 1.02 m
	# wheelbase gives a 43 ms doublet at line speed and a wider pair on departure.
	for axle: float in [-.51, .51]:
		var offset := center + axle
		if _joints.bsearch(distance + offset) != _joints.bsearch(_last_distance + offset):
			event("joint", level + _rng.randf_range(-1., 1.), _rng.randf_range(.94, 1.06))


func mix_rail(delta: float, speed: float, distance: float, reverse: bool) -> void:
	_view(delta)
	# Signed acceleration separates traction, coasting and regenerative
	# braking, including automatic station approaches with the lever held.
	var accel := (speed - _prior_speed) / maxf(.001, delta)
	_prior_speed = speed
	var demand := smoothstep(.016, .09, accel) - smoothstep(.018, .11, -accel)
	_torque = lerpf(_torque, demand, 1.0 - exp(-delta * 6.8))
	# Traction eases at high speed. Regeneration fades into the friction
	# brakes near the platform, leaving the last few metres to the tyres.
	var pull := maxf(_torque, 0.) * (1.0 - .37 * smoothstep(.42, 1., speed))
	var regen := maxf(-_torque, 0.) * smoothstep(.025, .24, speed)
	var motor := (.11 + .16 * pull + .074 * regen + .056 * speed) * smoothstep(0., .31, speed)
	var inverter := (.032 + .174 * pull + .131 * regen) * smoothstep(0., .11, speed)
	var rumble := (.264 + .034 * regen) * sqrt(speed)
	var blend := 1.0 - exp(-delta * 10.0)
	_blend(_engine, motor * (1.0 - .29 * _inside), .46 + .95 * speed, blend)
	_blend(_detail, inverter * (1.0 + .11 * _inside), .52 + .94 * speed + .026 * _torque, blend)
	_blend(_rush, rumble * (1.0 - .38 * _inside), .78 + .39 * speed, blend)
	# A route wrapping from the end back to zero is not a seam crossing.
	if _last_distance >= 0.0 and speed > .01 and absf(distance - _last_distance) < _car_spacing:
		var direction := -1.0 if reverse else 1.0
		var level := -31.0 + 11.0 * sqrt(speed) - 2.0 * _inside
		_bogie(distance, direction * (_car_spacing + 2.8), level)
		_bogie(distance, direction * (_car_spacing - 2.8), level - 7.0)
	_last_distance = distance
