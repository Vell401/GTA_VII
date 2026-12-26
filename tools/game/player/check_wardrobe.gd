extends SceneTree

## Exercise the same keys that open and close the fitting room in a session.
## This check never reads or writes the player's real outfit book.
const Game := preload("res://scripts/game/session.gd")
const Room := preload("res://scripts/life/wardrobe.gd")
const Styles := Room.Styles
const Look := Styles.Look

var errors: Array[String] = []
var count := 0
var prefs := "res://.godot/test-boardwalk-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var session: Game


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, label: String) -> void:
	count += 1
	if not passed:
		errors.append(label)
		push_error(label)


func _key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event,true)


func _start() -> bool:
	session = Game.new()
	session.drive_prefs_path = ""
	session.wardrobe_path = prefs
	root.add_child(session)
	var result := session.start(Game.Document.new(),false)
	_check(result == OK,"Start a spare plan")
	for i in 12:
		await physics_frame
	return result == OK


func _run() -> void:
	var book := Styles.new()
	_check(book.restore(prefs) == Styles.DEFAULT,"Clean wardrobe defaults")
	var bad := Styles.validated({"look":97,"build":1e30,"hair":-1,"skin":null,"shape":true,"eyes":[]})
	_check(bad == Styles.DEFAULT,"Reject invalid outfit values")
	_check(Styles.parse_code("LB1-ZZZZ-ZZZZ-ZZZZ").is_empty() and
			Styles.parse_code("LB1-8900-1000-0000-extra").is_empty(),"Reject invalid shared profiles")
	var sample := Styles.fresh(Look.LEA)
	_check(book.save(-1,sample) == ERR_INVALID_PARAMETER,"Reject invalid slot")
	var saved := book.save(3,sample)
	_check(saved == OK,"Initial save "+error_string(saved))
	if saved != OK:
		quit(1)
		return
	var restored := Styles.new()
	_check(restored.restore(prefs) == sample and restored.active == 3,"Selected slot and all colours round-trip")
	_check(book.save(0,Styles.DEFAULT) == OK,"Replace save on disk")
	# The second window was opened before slot zero changed.
	_check(restored.save(2,sample) == OK and restored.slots[0] == Styles.DEFAULT,
			"Merge concurrent changes to separate slots")
	var bytes := FileAccess.get_file_as_bytes(prefs)
	var guard := prefs + ".writing"
	var guarded := DirAccess.make_dir_absolute(guard) == OK
	_check(guarded and book.save(1, sample) == ERR_ALREADY_IN_USE
			and FileAccess.get_file_as_bytes(prefs) == bytes, "Leave the book intact while another writer owns it")
	if guarded:
		DirAccess.remove_absolute(guard)
	_check(book.save(2,Styles.DEFAULT) == ERR_BUSY and FileAccess.get_file_as_bytes(prefs) == bytes,
			"Reject a stale write to the same slot")
	_check(book.save(2,sample) == OK and book.save(0,Styles.DEFAULT) == OK and book.slots[2] == sample,
			"Accept identical concurrent edits and preserve the other slots")
	if await _start():
		await _play()
	session.free()
	_check(not paused,"Release paused world on exit")
	for i in 2:
		await process_frame
	if FileAccess.file_exists(prefs):
		var damaged := FileAccess.open(prefs,FileAccess.WRITE)
		if damaged:
			damaged.store_string("{")
			damaged.close()
		_check(damaged != null and book.save(0,Styles.DEFAULT) == ERR_FILE_CORRUPT
				and FileAccess.get_file_as_string(prefs) == "{", "Never replace an unreadable book")
		DirAccess.remove_absolute(prefs)
	for i in 8:
		OS.delay_msec(12)
		await process_frame
	print("WARDROBE_CHECK ",JSON.stringify({"checks":count,"errors":errors}))
	quit(0 if errors.is_empty() else 1)


func _play() -> void:
	var player := session.player
	var avatar := player._avatar
	var before := avatar.style()
	_key(KEY_K)
	await process_frame
	_check(paused and not player.enabled and is_instance_valid(session._wardrobe),"K opens on foot")
	if not is_instance_valid(session._wardrobe):
		return
	var menu := session._wardrobe.get_child(0) as Room
	var original_time := session.time_minutes
	var place := player.position
	_key(KEY_L)
	_check(menu._mode == 1 and session.time_minutes == original_time,"Studio light is independent")
	_key(KEY_TAB)
	_check(menu._tab == 1 and not session.ui.transport_menu.visible,"Modal keyboard focus")
	for i in Room.FittingRoom.EXPRESSIONS.size():
		_key(KEY_M)
		_check(menu.studio.expression==(i+1)%Room.FittingRoom.EXPRESSIONS.size() and
				menu.studio.actor.expression==menu.studio.expression and menu.studio.close,
				"Facial preview "+str(i))
	_check(menu.draft==before and avatar.style()==before,"Expression preview is not persisted")
	menu._open_gallery()
	_key(KEY_TAB)
	_check(menu._gallery.visible and menu._residents,"Second page of the catalog")
	var codes := PackedStringArray()
	for i in Styles.RESIDENTS.size():
		menu._pick_resident(i)
		var code := Styles.code(menu.draft)
		_check(Styles.resident_index(menu.draft)==i and code not in codes and
				not menu._gallery.visible and code==Styles.RESIDENTS[i][2],"Resident "+str(i))
		codes.append(code)
		menu.studio.actor.sample(.1,false)
		_check(menu.studio.actor.person.look==menu.draft.look and
				menu.studio.actor.person.haircut==menu.draft.haircut and
				menu.studio.actor.near_count()==1,"Resident model "+str(i))
	_key(KEY_RIGHT)
	_check(Styles.resident_index(menu.draft)==0,"Next resident wraps to the first")
	menu._open_gallery()
	_key(KEY_LEFT)
	_check(not menu._residents and menu._gallery.visible,"Return to the first catalog page")
	_key(KEY_ESCAPE)
	_check(not menu._gallery.visible and paused,"First Escape closes only catalog")
	menu._choose("look", Look.MARKET)
	menu._choose("jacket", 4)
	_key(KEY_ESCAPE)
	await process_frame
	_check(not paused and player.enabled and avatar.style() == before,"Cancel discards changes")
	_check(player.position.is_equal_approx(place),"Still on the pavement")
	_check(Styles.new().restore(prefs) == before,"Cancel does not persist")
	_key(KEY_V)
	_key(KEY_K)
	await process_frame
	if not is_instance_valid(session._wardrobe):
		_check(false,"Reopen in first person")
		return
	menu = session._wardrobe.get_child(0)
	var choices: Array[int] = []
	for model: int in Styles.ORDER:
		menu._choose("look",model)
		menu.studio.actor.sample(.016,false)
		_check(menu.studio.actor.person.look == model and menu.studio.actor.near_count() == 1,
				"Studio drew model %d" % model)
		for key: String in ["Look%d" % model,"Hair%d" % menu.draft.haircut]:
			var node := menu.studio.actor.get_node(key) as MultiMeshInstance3D
			_check(node.multimesh.visible_instance_count == 1,"Exactly one "+key)
		var data := menu.draft.duplicate()
		Styles.randomize_style(data,menu._rng)
		_check(Styles.validated(data) == data,"Constrained random profile %d" % model)
		_check(Styles.parse_code(Styles.code(data).to_lower()) == data,"Transfer profile %d" % model)
	for id: int in Styles.hair_choices(Look.BAY):
		_check(id not in choices and id >= 0 and id < Styles.Cast.CUT_COUNT,"Unique hair %d" % id)
		choices.append(id)
	_check(choices.size() == Styles.Cast.CUT_COUNT,"All hair available")
	menu._choose("look",Look.SKATER)
	menu._choose("jacket",7)
	menu._choose("shape",2)
	menu._choose("build",3)
	menu._choose("eyes",4)
	menu._choose("haircut",12)
	menu._choose("detail",1)
	var selected := menu.draft.duplicate()
	_key(KEY_2)
	_key(KEY_ENTER)
	await process_frame
	_check(not paused and not is_instance_valid(session._wardrobe),"Apply returns to game")
	_check(player.first_person and avatar._shadow_only,"Preserve first person")
	_check(avatar.style() == selected and avatar._outfit == 0,"Wear resident in the city slot")
	_check(Styles.new().restore(prefs) == selected,"Persist choice")
	_check(avatar.scale.x > 1.14,"Apply build")
	for item in avatar._parts:
		if item.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_check(item.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
					"First-person body hidden")
	_key(KEY_V)
	for id in [Look.SHORE,Look.GARAGE,Look.SKATER]:
		_key(KEY_C)
		await physics_frame
		await physics_frame
		var node := avatar.get_node_or_null("Look%d" % id) as MultiMeshInstance3D
		_check(is_instance_valid(node) and node.multimesh.visible_instance_count == 1 and avatar.style().look == id,
				"Three quick outfits stay compatible")
	var saved := Styles.new()
	_check(saved.restore(prefs) == selected and saved.slots[3].look == Look.LEA,"Keep previous slots")
	_check(session.select_vehicle("juniper"),"Spawn vehicle")
	_key(KEY_K)
	_check(not paused and not is_instance_valid(session._wardrobe),"No outfit switching while driving")
	session.free()
	await process_frame
	if await _start():
		_check(session.player._avatar.style() == selected,"Restore outfit in a fresh session")
		_key(KEY_K)
		await process_frame
		_check(paused and session._wardrobe != null,"Session can exit with studio open")
