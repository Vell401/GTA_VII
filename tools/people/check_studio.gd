extends SceneTree

## Run from the unpacked Studio, which has its own user directory.

const Studio := preload("res://scenes/boardwalk_studio.tscn")
const Styles := preload("res://scripts/life/style_book.gd")
const Avatar := preload("res://scripts/game/player/avatar.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	assert(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/boardwalk_studio.tscn")
	assert(ProjectSettings.get_setting("application/config/name") == "Luma Bay Boardwalk")
	assert(OS.get_user_data_dir().ends_with("Luma Bay Boardwalk"))
	assert(AudioServer.get_bus_index(Sounds.WORLD) >= 1)
	var room := Studio.instantiate()
	room.file_path = "user://boardwalk-smoke-%d.json" % OS.get_process_id()
	root.add_child(room)
	var avatar := Avatar.new()
	root.add_child(avatar)
	await physics_frame
	await physics_frame
	assert(room.studio.actor != null)
	assert(Styles.ORDER.size() == 17)
	room._open_gallery()
	assert(room._gallery.visible)
	room._pick(Styles.ORDER[0])
	assert(not room._gallery.visible)
	assert(Styles.RESIDENTS.size() == 18)
	for i in Styles.RESIDENTS.size():
		room._show_page(true)
		room._pick_resident(i)
		assert(Styles.resident_index(room.draft) == i)
		avatar.apply_style(room.draft)
		assert(avatar.style() == room.draft)
		room.studio.actor.sample(.1,true)
		await process_frame
	for id in Styles.ORDER:
		room._choose("look",id)
		assert(room.draft.look == id)
		assert(room.studio.actor.person.look == id)
		for i in 3:
			room._select_tab(i)
			room._lighting()
		room.studio.greet()
		for i in 5:
			room.studio.actor.sample(.06, false)
		room._walking()
		room.studio.actor.sample(.1, true)
		room._walking()
		avatar.apply_style(room.draft)
		assert(avatar.style().look == id)
		avatar.animate(Vector3.FORWARD * 2.8, true, .0167)
		assert(Styles.parse_code(Styles.code(room.draft)) == room.draft)
		if id < 4:
			room._select_slot(id)
			room._choose("look",id)
			room._accept()
			assert(room.book.slots[id].look == id)
		await process_frame
	var other := Styles.new()
	other.restore(room.file_path)
	for i in 4:
		assert(other.slots[i].look == i)
	assert(Paving.hits_trail({"pose": Transform3D.IDENTITY, "bounds": AABB(Vector3(-2,-.1,-.5),Vector3(4,.2,1)),
		"controls": PackedVector3Array([Vector3.LEFT, Vector3.RIGHT]), "width": 1.0}, Vector3.ZERO))
	var count := 0
	for file in DirAccess.get_files_at("res://assets/audio/"):
		if file.ends_with(".wav"):
			var clip := Sounds.clip(file.get_basename())
			assert(clip != null and clip.get_length() > .001)
			count += 1
	assert(count == 45)
	avatar._steps.contact(.3, false)
	avatar._steps.takeoff()
	avatar._steps.contact(.88, true)
	assert(avatar._steps.playing and avatar._steps.get_child_count() >= 2)
	avatar._steps.reset()
	var cleanup := DirAccess.remove_absolute(room.file_path)
	assert(cleanup == OK)
	avatar.free()
	room.free()
	# Mixer ticks use wall time even with --fixed-fps. Give the sound
	# driver time to release its playback buffers before closing the tree.
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("STUDIO_SMOKE looks=",Styles.ORDER.size()," residents=",Styles.RESIDENTS.size()," audio=",count," saves=",other.slots.size())
	quit(0)
