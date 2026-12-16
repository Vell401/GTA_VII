extends Node3D

## Only the closest moving participants get spatial voices. Estimate the
## listener's radial speed too, so passing a car going the same way stays calm.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Actor := preload("res://scripts/mobility/motion_actor.gd")
var _engine: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _load: AudioStreamPlayer3D
var _last_range := -1.0
var _last_speed := 0.0
var _acceleration := 0.0
var _moving := false
var _rail := false
var _electric := false


func configure(actor: Actor, profile: String, rng: RandomNumberGenerator) -> void:
	_rail = actor.mode == "rail"
	_electric = profile in ["arc", "kelp"]
	_last_speed = absf(actor.speed)
	position = actor.at + Vector3.UP * .68
	_engine = _start("motor_" + profile, rng)
	_roll = _start("track" if _rail else "passby", rng)
	if not _rail and not _electric:
		_load = _start("load_" + profile, rng)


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
	_acceleration = lerpf(_acceleration, (speed - _last_speed) / maxf(.001, dt), blend)
	_last_speed = speed
	var rolling := smoothstep(.18, 12.0, speed)
	var gain := .35 if inside else 1.0
	var engine := .09 * (1.0 - rolling * .8)
	var pitch := .95 + .38 * rolling
	if _rail or _electric:
		engine = rolling * (.19 if _rail else .109)
		pitch = .49 + .95 * smoothstep(.0, 23, speed)
	if _load:
		var throttle := smoothstep(-1.7, 2.1, _acceleration)
		var rpm := .61 + .45 * rolling + .19 * throttle
		var amount := (.072 + .125 * throttle) * smoothstep(.18, 6, speed)
		_apply(_load, gain * amount, rpm * doppler, blend)
	_apply(_engine, gain * engine, pitch * doppler, blend)
	_apply(_roll, gain * .156 * rolling, (.75 + .34 * rolling) * doppler, blend)
	if actor.mode == "bus":
		if speed > 5.0:
			_moving = true
		elif speed < .6 and _moving:
			_moving = false
			Sounds.nearby(self, Vector3.ZERO, "release", -17, 23)


static func _apply(layer: AudioStreamPlayer3D, gain: float, pitch: float, blend: float) -> void:
	layer.pitch_scale = lerpf(layer.pitch_scale, pitch, blend)
	layer.volume_linear = lerpf(layer.volume_linear, gain, blend)
