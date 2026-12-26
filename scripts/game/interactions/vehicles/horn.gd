extends RefCounted

## A pair of electromechanical diaphragms, with a slower second attack,
## a sharp edge to each cycle and a short ring after the contact opens.
const Sounds := preload("res://scripts/audio/sounds.gd")
const RATE := 24000
const DURATION := .34
static var _sample: AudioStreamWAV


static func _diaphragm(t: float, fundamental: float) -> float:
	var phase := TAU * fundamental * (t - .00081 * (1.0 - exp(-90.0 * t)))
	var envelope := smoothstep(0, .016, t) * exp(-51.0 * maxf(0, t - .225))
	var metal := sin(phase) + .36 * sin(phase * 2.0) + .28 * sin(phase * 3.0) + .14 * sin(phase * 5.0)
	return envelope * tanh(1.42 * metal)


static func clip() -> AudioStreamWAV:
	if not _sample:
		var data := PackedByteArray()
		data.resize(roundi(RATE * DURATION) * 2)
		for i in data.size() / 2:
			var t := float(i) / RATE
			var tone := _diaphragm(t, 395.0) + .78 * _diaphragm(maxf(0, t - .006), 498.0)
			data.encode_s16(i * 2, roundi(tone * 16500.0))
		_sample = AudioStreamWAV.new()
		_sample.mix_rate = RATE
		_sample.format = AudioStreamWAV.FORMAT_16_BITS
		_sample.data = data
	return _sample


static func play(car: RigidBody3D, size: Vector3, motion: Node3D) -> void:
	var source := AudioStreamPlayer3D.new()
	source.name = "Horn"
	source.stream = clip()
	source.position = Vector3(0, minf(.78, size.y * .45), -.46 * size.z)
	source.bus = Sounds.WORLD
	source.unit_size = 6.5
	source.volume_db = -13
	source.max_db = -10
	source.max_distance = 42.0
	source.pitch_scale = clampf(1.13 - size.z * .03, .76, 1.04)
	source.finished.connect(source.queue_free)
	car.add_child(source)
	source.play()
	if not motion or not motion._contacts:
		return
	for crowd in [motion._crowd, motion._contacts.promenade]:
		if crowd and crowd.notice_horn(source.global_position, car.get_rid()):
			break
