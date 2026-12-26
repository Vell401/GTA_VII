extends SceneTree

## Monitor a temporary game audio bus without accessing the system microphone.
const Air := preload("res://scripts/game/transit/aircraft.gd")
const Boat := preload("res://scripts/game/transit/boat.gd")
const Train := preload("res://scripts/game/transit/train.gd")
const CASES := {"brisa_runabout": Boat, "cinder_m1": Air, "marisma_h7": Air, "ocean_line_train": Train}
const BUS := &"TransitCheck"
var _capture := AudioEffectCapture.new()
var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error(label)


func _run() -> void:
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, BUS)
	_capture.buffer_length = 1.0
	AudioServer.add_bus_effect(bus, _capture)
	var tones: Array[int] = []
	for id: String in CASES:
		var body = CASES[id].new()
		body.configure(id)
		root.add_child(body)
		var voices: Array[Node] = body.find_children("*", "AudioStreamPlayer", true, false)
		_check(voices.size() == 3, id + " motor, motion and mechanical layers")
		_check(voices.has(body.sound._detail) and body.sound._detail.stream != body.sound._engine.stream,
				id + " independent mechanical recording")
		for voice: AudioStreamPlayer in voices:
			voice.bus = BUS
			_check(not voice.playing, id + " parked")
		var sample: AudioStreamWAV = voices[0].stream
		var signature := hash(sample.data)
		_check(signature not in tones, id + " unique timbre")
		tones.append(signature)
		body.set_driver(true)
		var command := {"throttle": 1.0}
		if body is Air:
			command = {"lift": 1.0} if body.flight_info().rotorcraft else {"throttle": 1.0, "pitch": 1.0}
		for i in 240:
			body.drive(command, 1.0 / 60.0)
		if body is Air:
			var turbine: AudioStreamPlayer = body.sound._compressor
			_check(turbine and turbine.playing and turbine.bus == BUS, id + " turbine follows aircraft bus")
			_check(turbine.stream != body.sound._detail.stream, id + " independent compressor")
		for layer: AudioStreamPlayer in body.sound._engine.get_children():
			_check(layer.bus == BUS, id + " extra layers routed through capture")
		var moving := await _peak()
		_check(moving > 0.001 and moving < 0.48, "%s level %.4f" % [id, moving])
		paused = true
		var muted := await _peak()
		_check(muted < 0.0001, "%s paused %.5f" % [id, muted])
		paused = false
		_check(await _peak() > 0.001, id + " resumed")
		if body is Train:
			_check_seams(body.sound)
		body.set_driver(false)
		var stopped := await _peak()
		_check(stopped < 0.0001, "%s disembarked %.5f" % [id, stopped])
		print("TRANSIT_AUDIO ", id, " peak %.4f, paused %.5f, stopped %.5f" % [moving, muted, stopped])
		for voice: AudioStreamPlayer in voices:
			_check(not voice.playing, id + " playback stopped")
		body.free()
	AudioServer.remove_bus(bus)
	print("TRANSIT_AUDIO_CHECK ", JSON.stringify({"checks": _checks, "errors": _failures}))
	quit(0 if _failures.is_empty() else 1)


func _check_seams(sound: RefCounted) -> void:
	# Two axles 1.02 m apart traverse the first joint 23.3 m from the stop.
	sound.track([0.0, 360.0, 820.0], Train.CAR_SPACING)
	var voices: int = sound._engine.get_child_count()
	var first := 23.3 - Train.CAR_SPACING - 2.8
	for i in 12:
		sound.mix_rail(1.0 / 60, .5, first - 1.1 + .2 * i, false)
	_check(sound._engine.get_child_count() == voices + 2, "Two impacts for one bogie")
	# Resetting the path or wrapping at the line boundary is silent.
	sound.track([0.0, 360.0, 820.0], Train.CAR_SPACING)
	sound.mix_rail(1.0 / 60, .5, 819.8, false)
	sound.mix_rail(1.0 / 60, .5, .1, false)
	_check(sound._engine.get_child_count() == voices + 2, "No simultaneous hits at route wrap")


func _peak() -> float:
	# Flush the previous mix block before collecting the new one.
	_capture.clear_buffer()
	await _mix_for(210)
	_capture.clear_buffer()
	await _mix_for(140)
	var available := _capture.get_frames_available()
	var level := 0.0
	for frame: Vector2 in _capture.get_buffer(available):
		level = maxf(level, maxf(absf(frame.x), absf(frame.y)))
	return level


func _mix_for(milliseconds: int) -> void:
	# The mixer can fall behind under load, even at a fixed frame rate.
	# An empty buffer must never count as a successful silence check.
	var frames := ceili(AudioServer.get_mix_rate() * milliseconds / 1000.0)
	var deadline := Time.get_ticks_msec() + 2000
	while _capture.get_frames_available() < frames and Time.get_ticks_msec() < deadline:
		OS.delay_msec(8)
		await process_frame
	var available := _capture.get_frames_available()
	_check(available >= frames, "Audio capture received %d of %d required frames" % [available, frames])
