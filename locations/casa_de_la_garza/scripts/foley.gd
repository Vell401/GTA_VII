extends RefCounted

## Keep the transients at the mechanism, including the last drops after closing.
static func play(source: AudioStreamPlayer3D, clip: AudioStream, db: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = clip
	sound.unit_size = source.unit_size
	sound.max_distance = source.max_distance
	sound.volume_db = db
	sound.finished.connect(sound.queue_free)
	source.add_child(sound)
	sound.play()
