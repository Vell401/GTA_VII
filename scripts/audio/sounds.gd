extends RefCounted

## Shared decoded resources, never player instances. Loops are authored in .import.
const Profiles := preload("res://scripts/audio/profiles.gd")
const STEREO := ["district", "evening", "surf", "airfield"]
const WORLD := &"BayWorld"
const CABIN := &"BayVehicle"
static var _cache: Dictionary[String, AudioStream] = {}


static func clip_path(id: String) -> String:
	return "res://assets/audio/" + id + (".ogg" if id in STEREO else ".wav")


static func clip(id: String) -> AudioStream:
	if not _cache.has(id):
		_cache[id] = load(clip_path(id))
	return _cache[id]


static func voice(parent: Node, id: String, bus := WORLD) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.stream = clip(id)
	player.volume_db = -70.0
	player.bus = bus
	parent.add_child(player)
	return player


static func blend(player: AudioStreamPlayer, gain: float, pitch: float, weight: float) -> void:
	player.pitch_scale = lerpf(player.pitch_scale, pitch, weight)
	player.volume_linear = lerpf(player.volume_linear, maxf(.0001, gain), weight)


## Gate occasional loops at silence. Start at a fresh point in the recording
## to avoid replaying the same attack on every turn or throttle application.
static func layer(player: AudioStreamPlayer, gain: float, pitch: float, dt: float,
		attack: float, release: float, offset := 0.0) -> void:
	if not player.playing:
		if gain < .001:
			return
		player.pitch_scale = pitch
		player.volume_db = -70
		# A shared clock can outlive short loops. Keep offsets that address
		# a distinct loop region (starter intro, second tyre) untouched.
		var length := player.stream.get_length()
		if offset >= length and length > 0.0:
			offset = fmod(offset, length)
		player.play(offset)
	var tau := attack if gain > player.volume_linear else release
	blend(player, gain, pitch, 1.0 - exp(-dt / tau))
	if gain < .001 and player.volume_linear < .001:
		player.stop()


static func one(parent: Node, id: String, db: float, pitch := 1.0, bus := WORLD) -> AudioStreamPlayer:
	var player := voice(parent, id, bus)
	player.finished.connect(player.queue_free)
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()
	return player


static func source(parent: Node3D, id: String, reach: float, radius := 3.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = clip(id)
	player.bus = WORLD
	player.unit_size = radius
	player.max_distance = reach
	player.max_db = 0.0
	player.volume_db = -70
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	parent.add_child(player)
	return player


static func nearby(parent: Node3D, at: Vector3, id: String, db: float, reach: float) -> void:
	var sound := source(parent, id, reach)
	sound.position = at
	sound.volume_db = db
	sound.finished.connect(sound.queue_free)
	sound.play()
