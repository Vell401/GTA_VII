extends AudioStreamPlayer3D

## A four-bar original take for Side B. All timings below are in sixteenths.
## Notes and tape echoes wrap into the next pass so no tails are cut at the seam.
const Sounds := preload("res://scripts/audio/sounds.gd")
const RATE := 22050
const STEP := 3528 # 93.75 bpm
const FRAMES := STEP * 64
const CHORDS := [
	[54, 57, 61, 64], [53, 56, 59, 62], [57, 61, 64, 68], [55, 59, 62, 66], [55, 59, 61, 66]
]
const MELODY := [
	[2.15,66,2.4], [5.12,69,1.3], [6.9,73,3.8], [11.1,71,1.6], [14,69,1.8],
	[16.1,68,4.2], [22.1,71,1.5], [24,74,1.5], [26,73,3.6], [30.1,68,1.7],
	[33,69,2.6], [36,73,1.4], [38,76,2.1], [41.15,73,1.3], [43,69,2.2], [46,68,1.6],
	[48,67,2.7], [51,71,1.6], [54,67,1.9], [56.1,66,2.5], [59,64,1.2], [62,61,1.5]
]
const BASS := [
	[0,38,5.1], [6.1,45,2], [9,50,2.7], [14,45,1.7],
	[16,37,5.1], [22.1,44,2], [25,49,3], [30,41,1.6],
	[32,42,5], [38.1,49,1.8], [41,52,2.1], [44,42,2],
	[48,40,4.6], [54,47,1.8], [56,45,4.4], [62,37,1.8]
]
enum Voice { KEYS, BASSLINE, LEAD }
static var _record: AudioStreamWAV
static var _task := -1
static var _samples: PackedByteArray


func _init() -> void:
	name = "SideBRecord"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	bus = Sounds.WORLD
	unit_size = 3.0
	max_distance = 21.0
	max_db = -5.0
	volume_db = -8.0
	attenuation_filter_cutoff_hz = 5700.0


func _enter_tree() -> void:
	# The first win must not stall the handover at the shop. Only the sound
	# samples are synthesised off-thread, never scene or audio-server objects.
	if not _record and _task < 0:
		_task = WorkerThreadPool.add_task(_render, false, "Side B Records")
	set_process(true)


func _process(_delta: float) -> void:
	if _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		return
	stream = clip()
	play()
	set_process(false)


func _exit_tree() -> void:
	# The player may leave the district before the worker gets another frame.
	if _task >= 0:
		clip()


static func clip() -> AudioStreamWAV:
	if _record:
		return _record
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	else:
		_render()
	_record = AudioStreamWAV.new()
	_record.format = AudioStreamWAV.FORMAT_16_BITS
	_record.mix_rate = RATE
	_record.data = _samples
	_record.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_record.loop_end = FRAMES
	_samples = PackedByteArray()
	return _record


static func _note(mix: PackedFloat32Array, start: float, key: int, length: float, gain: float, voice: Voice) -> void:
	var pos := roundi(start * STEP)
	var samples := roundi(length * STEP)
	var pitch := TAU * 440.0 * pow(2.0, (key - 69) / 12.0) / RATE
	var decay := exp((-2.5 if voice == Voice.KEYS else -1.32) / samples)
	var envelope := 1.0
	for i in samples:
		var phase := i * pitch
		var wave: float
		match voice:
			Voice.BASSLINE:
				wave = sin(phase) + .27 * sin(phase * 2.0)
			Voice.KEYS:
				wave = sin(phase + envelope * .41 * sin(2.003 * phase)) + .19 * sin(1.004 * phase)
			Voice.LEAD:
				phase += .085 * sin(i * TAU * 4.7 / RATE)
				wave = sin(phase) + .36 * envelope * sin(2.0 * phase) + .21 * envelope * sin(3.0 * phase)
		var value := wave * gain * envelope * minf(1, i / 102.0) * minf(1, (samples - i) / 940.0)
		mix[(pos + i) % FRAMES] += value
		if voice == Voice.LEAD:
			mix[(pos + i + 3 * STEP) % FRAMES] += .22 * value
		envelope *= decay


static func _rhythm(mix: PackedFloat32Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	for eighth in 32:
		var pos := int((eighth * 2 + .12 * (eighth % 2)) * STEP)
		if eighth % 8 in [0, 3, 5]:
			for i in 5600:
				var t := float(i) / RATE
				mix[pos + i] += .38 * exp(-24 * t) * sin(TAU * (51 * t + 1.6 * (1 - exp(-52 * t))))
		var backbeat := eighth % 4 == 2
		var level := .11 if backbeat else rng.randf_range(.017, .039)
		var noise := 0.0
		for i in (3600 if backbeat else 1250):
			var t := float(i) / RATE
			var sample := rng.randf_range(-1, 1)
			var sound := sample - noise
			noise = sample
			if backbeat:
				sound = .95 * sample + sin(198 * TAU * t) * exp(-45 * t)
			mix[pos + i] += level * sound * exp((-34 if backbeat else -106) * t) * minf(1, i / 15.0)


static func _render() -> void:
	var mix := PackedFloat32Array()
	mix.resize(FRAMES)
	for bar in 4:
		for offset: float in [0.0, 6.1, 10.1]:
			var chord: Array = CHORDS[4 if bar == 3 and offset > 8 else bar]
			for i in chord.size():
				_note(mix, bar * 16 + offset + .05 * i, chord[i], 5.9 if offset == 0 else 3.2,
						.094 if offset == 0 else .071, Voice.KEYS)
	for row in BASS:
		_note(mix, row[0], row[1], row[2], .31, Voice.BASSLINE)
	for row in MELODY:
		_note(mix, row[0], row[1], row[2], .185, Voice.LEAD)
	_rhythm(mix)
	var bytes := PackedByteArray()
	bytes.resize(FRAMES * 2)
	for i in FRAMES:
		var sample := mix[i] + .10 * mix[(FRAMES + i - 1067) % FRAMES]
		bytes.encode_s16(i * 2, int(31500 * tanh(sample * 1.25)))
	_samples = bytes
