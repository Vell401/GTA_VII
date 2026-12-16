extends RefCounted

## No artificial longitudinal slip from normal service braking. Rear wheel
## rotation already loses a fraction of rolling speed with handbrake lock.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Wheel := preload("res://scripts/game/cars/wheel.gd")
var _road: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _scrub: AudioStreamPlayer
var _squeal: AudioStreamPlayer
var _loose: AudioStreamPlayer
var _bite: AudioStreamPlayer
var _released := true
var _offset := 0.0
var _pitch: float
var _wear := 0.0


func _init(car: RigidBody3D, size: float) -> void:
	_pitch = size
	_road = Sounds.voice(car, "road", Sounds.CABIN)
	_wind = Sounds.voice(car, "air_car", Sounds.CABIN)
	_scrub = Sounds.voice(car, "scrub", Sounds.CABIN)
	_squeal = Sounds.voice(car, "rubber", Sounds.CABIN)
	_loose = Sounds.voice(car, "loose", Sounds.CABIN)
	_bite = Sounds.voice(car, "bite", Sounds.CABIN)


func reset() -> void:
	_released = true
	for voice in [_road, _wind, _scrub, _squeal, _loose, _bite]:
		voice.stop()
		voice.volume_db = -70.0
	_wear = 0.0


func update(dt: float, wheels: Array[Wheel], speed: float, brake: float, cabin: bool) -> void:
	var road := 0.0
	var dirt := 0.0
	var friction := 0.0
	var squeal := 0.0
	var gravel := 0.0
	var lateral := 0.0
	for wheel in wheels:
		if not wheel.grounded:
			continue
		var pressure := smoothstep(.04, .94, wheel.normal_load)
		var roll := absf(wheel.rolling_speed)
		var side := absf(wheel.lateral_speed)
		# Allow a small slip angle for normal cornering. The two rear wheels
		# can be locked even with the steering perfectly straight.
		var sliding := maxf(0.0, side - .067 * roll)
		var lock := 0.0 if wheel.front else roll * brake
		var slip := sqrt(sliding * sliding + .53 * lock * lock)
		var rough := smoothstep(.38, 4.2, slip) * pressure
		if wheel.loose_surface:
			dirt += pressure
			gravel += rough
		else:
			road += pressure
			friction += rough
			squeal += smoothstep(2.25, 9.5, slip) * pressure
			lateral = maxf(lateral, sliding * pressure)

	var fast := smoothstep(4.4, 14.0, speed)
	var travel := smoothstep(.25, 4.0, speed) * (.17 + .83 * smoothstep(1, 33, speed))
	var stress := minf(1, squeal * .52) * fast
	var drag := minf(1, friction * .44) * smoothstep(1.7, 9.0, speed)
	_wear = lerpf(_wear, stress, 1.0 - exp(-dt * 3.2))
	if stress >= .005 and not _squeal.playing:
		_offset = fmod(_offset + 2.754, _squeal.stream.get_length())
	var pitch := _pitch * (.915 + .092 * fast - .089 * _wear + .044 * smoothstep(2, 16, lateral))
	var near := .66 if cabin else 1.0
	# Hysteresis prevents another chirp while a wheel bounces in a long drift.
	if _released and stress > .54:
		_released = false
		_bite.volume_linear = .077 * near
		_bite.pitch_scale = pitch * (.93 + .017 * _offset)
		_bite.play()
	elif stress < .04 and _wear < .13:
		_released = true
	var rubber := (.177 + .020 * _wear) * stress * near
	Sounds.layer(_squeal, rubber, pitch, dt, .082, .095, _offset)
	Sounds.layer(_scrub, drag * .172 * near, .79 + .18 * fast + .09 * drag, dt, .046, .127)
	var stones := minf(1, .32 * dirt) * travel + .85 * gravel * .25
	Sounds.layer(_loose, stones * .20 * near, .77 + .27 * fast, dt, .047, .104)
	var rolling := .223 * minf(1, .30 * road) * travel * (1.0 - .41 * drag)
	Sounds.layer(_road, rolling * near, .76 + .47 * smoothstep(0, 48, speed), dt, .12, .09)
	var air := smoothstep(8.0, 56.0, speed) * (.096 if cabin else .149)
	Sounds.layer(_wind, air, .84 + .33 * smoothstep(7, 63, speed), dt, .20, .31)
