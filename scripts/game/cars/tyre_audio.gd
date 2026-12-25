extends RefCounted

## Mix each side from its own contact patches. Only the handbrake locks
## rear rotation. A normal stop on straight wheels produces no skid.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Wheel := preload("res://scripts/game/cars/wheel.gd")
static var _left_loop: AudioStreamWAV
static var _right_loop: AudioStreamWAV
static var _period: float
var _road: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _scrub: AudioStreamPlayer
var _squeal: AudioStreamPlayer
var _right: AudioStreamPlayer
var _loose: AudioStreamPlayer
var _bite: AudioStreamPlayer
var _released := true
var _catch := false
var _offset := 0.0
var _pitch: float
var _wear := 0.0


func _init(car: RigidBody3D, size: float, model_id := "") -> void:
	_pitch = size
	_road = Sounds.voice(car, "road_car", Sounds.CABIN)
	_wind = Sounds.voice(car, "air_car", Sounds.CABIN)
	_scrub = Sounds.voice(car, "scrub", Sounds.CABIN)
	_squeal = Sounds.voice(car, "rubber", Sounds.CABIN)
	_right = Sounds.voice(car, "rubber", Sounds.CABIN)
	# rubber.wav contains two equal-length, independently looped stereo
	# takes, panned towards opposite sides. Share loop regions across cars.
	if not _left_loop:
		var source := _squeal.stream as AudioStreamWAV
		var half := (source.loop_end + 1) >> 1
		_period = float(half) / source.mix_rate
		_left_loop = source.duplicate()
		_left_loop.loop_end = half - 1
		_right_loop = source.duplicate()
		_right_loop.loop_begin = half
	_squeal.stream = _left_loop
	_right.stream = _right_loop
	_offset = fmod(model_id.hash() * .001, _period)
	_loose = Sounds.voice(car, "loose", Sounds.CABIN)
	_bite = Sounds.voice(car, "bite", Sounds.CABIN)


func reset() -> void:
	_released = true
	_catch = false
	for voice in [_road, _wind, _scrub, _squeal, _right, _loose, _bite]:
		voice.stop()
		voice.volume_db = -70.0
	_wear = 0.0


func update(dt: float, wheels: Array[Wheel], speed: float, brake: float, cabin: bool) -> void:
	var road := 0.0
	var rotation := 0.0
	var dirt := 0.0
	var friction := 0.0
	var squeal := Vector2.ZERO
	var gravel := 0.0
	var lateral := Vector2.ZERO
	for wheel in wheels:
		if not wheel.grounded:
			continue
		# Keep the transfer onto the outside tyre above its static load.
		var pressure := clampf(wheel.normal_load, 0.0, 1.65)
		var roll := absf(wheel.rolling_speed)
		var side := absf(wheel.lateral_speed)
		# Allow a small slip angle for normal cornering. The two rear wheels
		# can be locked even with the steering perfectly straight.
		var sliding := maxf(0.0, side - .058 * roll)
		var lock := 0.0 if wheel.front else roll * brake
		var slip := sqrt(sliding * sliding + .53 * lock * lock)
		var rough := smoothstep(.26, 3.42, slip) * pressure
		if wheel.loose_surface:
			dirt += pressure
			gravel += rough
		else:
			road += pressure
			# A locked rear or sideways slide loses its normal rolling sound
			# while the body and airflow still travel at chassis speed.
			rotation += (roll - lock) * pressure
			friction += rough
			var index := 0 if wheel.mount.x < 0.0 else 1
			# Tread scuffs first. A small sideways scrub has no pitched note.
			squeal[index] += smoothstep(2.05, 7.4, slip) * pressure
			lateral[index] = maxf(lateral[index], sliding * minf(1, pressure))

	var fast := smoothstep(5.5, 13.8, speed)
	var near := .66 if cabin else 1.0
	if road < .05 and _bite.playing:
		_bite.stop()
	var can_catch := road > 2.5 and dirt < .05 and fast > .24 and brake < .25
	_slide(dt, squeal, lateral, speed, fast, brake, near, can_catch)
	var drag := minf(1, friction * .39) * smoothstep(2.45, 8.6, speed)
	var rasp := .78 + .13 * fast + .09 * smoothstep(13, 35, speed) + .08 * drag + .04 * _wear
	rasp *= lerpf(1.0, _pitch, .55)
	Sounds.layer(_scrub, drag * (.13 + .014 * _wear) * near, rasp, dt, .031, .114, _offset)
	var travel := smoothstep(.25, 4.0, speed) * (.17 + .83 * smoothstep(1, 33, speed))
	var stones := minf(1, .28 * dirt) * travel + .19 * gravel * smoothstep(2, 8, speed)
	Sounds.layer(_loose, stones * .20 * near, .82 + .28 * travel, dt, .047, .104, _offset)
	var tread := minf(speed, rotation / maxf(.01, road))
	var rolling := .18 * minf(1, .30 * road) * travel * sqrt(tread / maxf(.1, speed))
	rolling *= 1.0 - .27 * drag
	Sounds.layer(_road, rolling * near, .80 + .39 * smoothstep(0, 48, tread), dt, .12, .09, _offset)
	var air := smoothstep(8.0, 56.0, speed) * (.081 if cabin else .125)
	Sounds.layer(_wind, air, .84 + .33 * smoothstep(7, 63, speed), dt, .20, .31)


func _slide(dt: float, squeal: Vector2, lateral: Vector2, speed: float, fast: float,
		brake: float, near: float, can_catch: bool) -> void:
	# Advance the silent take with distance from its model-specific start.
	if not _squeal.playing and not _right.playing:
		_offset = fmod(_offset + speed * dt * .06, _period)
		if squeal == Vector2.ZERO and _released and _wear < .001:
			_wear = 0.0
			return
	# Limit the combined power while letting the loaded side move across
	# the stereo field. The initial lock gives way to softer lateral slip.
	var level := squeal.length()
	var stress := minf(1, level * .64) * fast
	_wear = lerpf(_wear, stress, 1.0 - exp(-dt * 3.4))
	# Let the dry scuff carry a held slide and outlast the sharper tone.
	var tone := .12 - .052 * smoothstep(.32, .94, _wear)
	var gains := squeal * (tone * stress * near / maxf(.001, level))
	var pitch := .86 + .08 * fast + .065 * smoothstep(12, 42, speed) + .036 * brake - .064 * _wear
	var transfer := clampf((squeal.x - squeal.y) * .45, -1.0, 1.0)
	var left := _pitch * (pitch + .10 * smoothstep(1.0, 15.0, lateral.x) - .026 * transfer)
	var right := _pitch * (pitch + .10 * smoothstep(1.0, 15.0, lateral.y) + .026 * transfer)
	Sounds.layer(_squeal, gains.x, left, dt, .065, .054, _offset)
	var opposite := fmod(_offset + .37 * _period, _period)
	Sounds.layer(_right, gains.y, right, dt, .065, .054, _period + opposite)

	# Let a handbrake lock build from the continuous tyre recordings alone.
	# Reserve the short attack for a sudden side breakaway on rolling wheels.
	if _released and stress > .54:
		_released = false
		_catch = true
		var onset := smoothstep(.12, .45, stress - _wear)
		if brake < .05 and lateral.length() > 6.2 and onset > .10:
			_bite.volume_linear = .024 * onset * near
			_bite.pitch_scale = _pitch * (.92 + .12 * onset + .04 * transfer)
			_bite.play()
	elif not _released and stress < .13:
		if _catch and can_catch and _wear > .33 and not _bite.playing:
			_bite.volume_linear = .056 * _wear * near
			_bite.pitch_scale = _pitch * (.77 + .12 * fast)
			_bite.play(.14)
		_catch = false
		_released = _wear < .13
