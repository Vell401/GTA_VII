extends RefCounted

## Seat-relative layers stay audible even with the chase camera 145 m astern.
const Sounds := preload("res://scripts/audio/sounds.gd")
var _kind: String
var _profile: String
var _engine: AudioStreamPlayer
var _rush: AudioStreamPlayer
var _detail: AudioStreamPlayer
var _rolling: AudioStreamPlayer
var _pump: AudioStreamPlayer
var _torque := 0.0
var _prior_speed := 0.0
var _rigging_in := 4.0
var _joints := -1
var _last_warning := ""
var _stall := false
var _locked := 0.0
var cabin := false


func _init(carrier: Node3D, kind: String, model_id: String) -> void:
	_kind = kind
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
	_joints = -1
	_stall = false
	_last_warning = ""
	_locked = 0.0
	_rigging_in = 4.0
	_torque = 0.0
	_prior_speed = 0.0
	_rolling = null
	_pump = null
	for layer in [_engine, _rush, _detail]:
		if enabled:
			layer.volume_db = -70.0
			layer.play()
		else:
			layer.stop()
	if not enabled:
		for shot: AudioStreamPlayer in _engine.get_children():
			shot.stop()
			shot.queue_free()


func event(id: String, db := -13.0) -> void:
	if _engine.playing:
		Sounds.one(_engine, id, db, 1.0, Sounds.CABIN)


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


func gear(moving: bool, lowering: bool) -> void:
	if moving:
		if not _pump:
			_pump = Sounds.voice(_engine, "hydraulic", Sounds.CABIN)
		if not _pump.playing:
			_pump.volume_db = -20.0
			_pump.play()
		_pump.pitch_scale = .92 if lowering else 1.07
	elif _pump and _pump.playing:
		_pump.stop()
		event("gear_lock", -15.0)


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


func joint(distance: float) -> void:
	var index := floori(distance / 23.0)
	if index != _joints and _joints >= 0:
		event("joint", -19)
	_joints = index


func mix_motion(delta: float, speed: float, power: float, rpm := 1.0, grounded := false) -> void:
	var s := clampf(speed, 0, 1)
	var p := clampf(power, 0, 1)
	var blend := 1.0 - exp(-7.0 * delta)
	var pitch := 1.0
	var gain := 0.0
	var rush := 0.0
	var detail_gain := 0.0
	var detail_pitch := 1.0
	var air_pitch := .83 + .28 * s
	_locked = maxf(0.0, _locked - delta)
	match _kind:
		"marine":
			# The shaft comes under load well before the hull reaches speed.
			var inertia := .73 if _profile in ["cargo", "ferry"] else .22
			_torque = lerpf(_torque, p, 1.0 - exp(-delta / inertia))
			var plane := smoothstep(.0, .48, s + .19 * _torque)
			pitch = .59 + .41 * s + .31 * _torque
			gain = (.12 + .13 * s + .16 * _torque) * sqrt(plane)
			detail_gain = .176 * (1.0 - .78 * plane)
			detail_pitch = .91 + .21 * _torque + .09 * s
			rush = .34 * sqrt(s)
			air_pitch = .8 + .32 * s
			if _profile == "sloop":
				gain *= .58
				rush *= 1.2
				_rigging_in -= delta * smoothstep(.08, .42, s)
				if _rigging_in <= 0.0:
					event("rigging", -24)
					_rigging_in = randf_range(8.0, 17.0)
			elif _profile == "cargo":
				rush *= .49
		"jet":
			_torque = lerpf(_torque, p, 1.0 - exp(-delta * (4.8 if p > _torque else 2.8)))
			pitch = .67 + .41 * _torque
			gain = .389 * pow(_torque, 1.24)
			detail_gain = .146 * sqrt(_torque)
			detail_pitch = .42 + .83 * p
			rush = .27 * s
			if grounded:
				rush *= .35
			if grounded and s > .015 and not _rolling:
				_rolling = Sounds.voice(_engine, "road", Sounds.CABIN)
				_rolling.play()
			if _rolling:
				var roll_gain := .21 * smoothstep(.01, .38, s) if grounded else 0.0
				Sounds.blend(_rolling, roll_gain, .69 + s, blend)
				if roll_gain == 0.0 and _rolling.volume_linear < .001:
					_rolling.stop()
					_rolling.queue_free()
					_rolling = null
		"rotor":
			# Blade cadence follows the visual rotor. More collective changes
			# its level, not its speed, once the governor has caught up.
			pitch = maxf(.12, rpm)
			gain = (.12 + .292 * p) * rpm * (.62 if cabin else 1.0)
			detail_pitch = .41 + .56 * rpm + .046 * p
			detail_gain = (.268 if cabin else .081) * rpm
			rush = .209 * s
		"rail":
			var demand := clampf(absf(s - _prior_speed) / maxf(.001, delta * .11), 0.0, 1.0)
			_torque = lerpf(_torque, demand, blend)
			_prior_speed = s
			pitch = .46 + .95 * s
			gain = .245 * smoothstep(0, .34, s)
			detail_pitch = .59 + .93 * s
			detail_gain = (.058 + .153 * _torque) * smoothstep(0, .12, s)
			rush = .244 * sqrt(s)
	Sounds.blend(_engine, gain, pitch, blend)
	Sounds.blend(_detail, detail_gain, detail_pitch, blend)
	Sounds.blend(_rush, rush * (.62 if cabin else 1.0), air_pitch, blend)
