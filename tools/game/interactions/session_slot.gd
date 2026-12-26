extends RefCounted

## For tests that never carry a save from one Session to the next.
## Do not open the player's wardrobe even in free play.
static func isolate(game: Node) -> void:
	var folder := "res://.godot/interactions-26/slot-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	while DirAccess.dir_exists_absolute(folder):
		folder += "-new"
	game.campaign_directory = folder
	game.wardrobe_path = folder.path_join("wardrobe.json")
	game.drive_prefs_path = ""
	game.tree_exited.connect(_cleanup.bind(folder), CONNECT_ONE_SHOT)


static func _cleanup(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in ["slot-marea.json", "slot-marea.json.bak", "wardrobe.json"]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			push_error("Cannot remove test receipt " + path)
	if DirAccess.remove_absolute(folder) != OK:
		push_error("Test directory is not empty " + folder)
