extends Node3D

## Only the closest moving participants get spatial voices. Estimate the
## listener's radial speed too, so passing a car going the same way stays calm.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Actor := preload("res://scripts/mobility/motion_actor.gd")
# Shift points in m/s for traffic following the city routes.
const SHIFT_AT := [7.6, 13.4, 20.5, 29.0]
var _gear := 0
var _engine: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _load: AudioStreamPlayer3D
var _tail: AudioStreamPlayer3D
var _pipe_rate := 1.0
var _tune := Vector3.ONE
var _shift_cut := 0.0
var _last_range := -1.0
var _last_speed := 0.0
var _acceleration := 0.0
var _moving := false
var _rail := false
var _electric := false


func configure(actor: Actor, profile: String, rng: RandomNumberGenerator) -> void:
	_rail = actor.mode == "rail"
	_electric = profile in ["arc", "kelp"]
	_tune = Sounds.Profiles.TUNES.get(actor.id, Vector3.ONE)
	_last_speed = absf(actor.speed)
	position = actor.at + Vector3.UP * .68
	_engine = _start("motor_" + profile, rng)
	_roll = _start("track" if _rail else "passby", rng)
	if _electric:
		_load = _start("ev_approach", rng)
	elif not _rail:
		# A car entering earshot at speed already has the right gear.
		while _gear < SHIFT_AT.size() - 1 and _last_speed > SHIFT_AT[_gear] * _tune.z:
			_gear += 1
		var engine: Dictionary = Sounds.Profiles.ENGINES[profile]
		_load = _start("load_" + profile, rng)
		_tail = _start("exhaust_" + engine.pipe, rng)
		_pipe_rate = float(engine.hz) / Sounds.Profiles.EXHAUST_HZ[engine.pipe]


func _start(id: String, rng: RandomNumberGenerator) -> AudioStreamPlayer3D:
	var voice := Sounds.source(self, id, 52.0, 5.0)
	voice.max_db = -12.0
	voice.play(rng.randf() * voice.stream.get_length())
	return voice


func follow(actor: Actor, eye: Vector3, dt: float, inside: bool) -> void:
	position = actor.at + Vector3.UP * .68
	var distance := position.distance_to(eye)
	var speed := absf(actor.speed)
	var blend := 1.0 - exp(-10.0 * dt)
	var closing := (_last_range - distance) / maxf(.001, dt)
	if _last_range < 0 or absf(closing) > 95.0:
		closing = 0.0
	_last_range = distance
	var doppler := 343.0 / (343.0 - clampf(closing, -55.0, 55.0))
	var delta_speed := clampf((speed - _last_speed) / maxf(.001, dt), -8.0, 8.0)
	_acceleration = lerpf(_acceleration, delta_speed, blend)
	_last_speed = speed
	var rolling := smoothstep(.18, 12.0, speed)
	var gain := .35 if inside else 1.0
	var engine := .09 * (1.0 - smoothstep(1.2, 6.0, speed))
	var pitch := _tune.x * (.98 + .10 * rolling)
	if _rail:
		engine = rolling * .19
		pitch = .49 + .95 * smoothstep(.0, 23, speed)
	if _electric:
		engine = smoothstep(.32, 6.0, speed) * .085 * _tune.y
		pitch = _tune.x * (.91 + .23 * smoothstep(0, 29, speed))
		var alert := smoothstep(.12, 1.6, speed) * (1.0 - smoothstep(4, 9, speed))
		_apply(_load, gain * .035 * alert, (.97 + .006 * speed) * doppler, blend)
	if _tail:
		# The power unit approaches first. Let the exhaust carry the low
		# firing order as the rear of the car turns towards the listener.
		var axle := actor.forward * actor.half_length * .61
		_engine.position = -axle if actor.mode == "bus" else axle
		_load.position = _engine.position
		_tail.position = -axle
		var throttle := smoothstep(-.75, 2.25, _acceleration)
		var geared := speed / _tune.z
		_shift_cut = maxf(0.0, _shift_cut - dt)
		while _gear < SHIFT_AT.size() - 1 and geared > SHIFT_AT[_gear]:
			_gear += 1
			_shift_cut = .18
		while _gear > 0 and geared < .72 * SHIFT_AT[_gear - 1]:
			_gear -= 1
		var ratio := minf(1.13, geared / float(SHIFT_AT[_gear]))
		var rpm := _tune.x * (.865 + .26 * ratio + .085 * throttle)
		var rear := .5 + .5 * actor.forward.dot(eye.direction_to(position))
		var amount := (.058 + .117 * throttle) * smoothstep(.18, 5, speed)
		amount *= 1.0 - .52 * smoothstep(0.0, .14, _shift_cut)
		_apply(_load, gain * amount * (1.0 - .34 * rear), rpm * doppler, blend)
		var tail := amount * (.52 + .74 * rear) * _tune.y * Sounds.Profiles.shared_weight(rpm * _pipe_rate)
		_apply(_tail, gain * tail, rpm * _pipe_rate * doppler, blend)
	_apply(_engine, gain * engine, pitch * doppler, blend)
	_apply(_roll, gain * .156 * rolling, (.75 + .34 * rolling) * doppler, blend)
	if actor.mode == "bus":
		if speed > 5.0:
			_moving = true
		elif speed < .6 and _moving:
			_moving = false
			Sounds.nearby(self, Vector3.ZERO, "release", -22 if not inside else -29, 23)


static func _apply(layer: AudioStreamPlayer3D, gain: float, pitch: float, blend: float) -> void:
	layer.pitch_scale = lerpf(layer.pitch_scale, pitch, blend)
	layer.volume_linear = lerpf(layer.volume_linear, gain, blend)
