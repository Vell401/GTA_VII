extends SceneTree

const Terrain := preload("res://scripts/world/terrain.gd")
const DEFAULT_OUTPUT := "res://.godot/review"
const SCENE := preload("res://scenes/luma_bay.tscn")
const District := preload("res://scripts/districts/luxury_district.gd")
const Site := preload("res://scripts/world/estate_site.gd")


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Visual review needs a rendering display.")
		quit(1)
		return
	var output := DEFAULT_OUTPUT
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-dir="):
			output = arg.trim_prefix("--review-dir=")
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if error != OK:
		push_error("Cannot create " + output + ": " + error_string(error))
		quit(error)
		return
	var game := SCENE.instantiate()
	root.add_child(game)
	var explorer: CharacterBody3D = game._explorer
	if explorer == null:
		push_error("The city did not finish loading.")
		quit(1)
		return
	explorer.set_physics_process(false)
	game._hud.toggle_hud()
	await physics_frame
	await physics_frame
	var dock := maxf(4.25, Terrain.height_at(1610, -843) + 0.85)
	var views := [
		["street-walk", _ground(112.7, -815.2, 1.95), _ground(129, -777, 4.3)],
		["street-crossing", _ground(113.3, -750.2, 1.99), _ground(81.0, -764.9, 6.1)],
		["aster-avenue", _ground(87, -845, 13.0), _ground(105, -731, 6.7)],
		["aster-sunward", _ground(112.6, -727, 11.6), _ground(82, -864, 9.0)],
		["paloma-fronts", _ground(74, -752.2, 2.0), _ground(43.1, -786, 5.2)],
		["paloma-west", _ground(-250, -768.6, 1.98), _ground(-318, -783, 6.0)],
		["paloma-facing-south", _ground(-254.2, -768.6, 1.98), _ground(-299, -729, 6.0)],
		["paloma-repair", _ground(-254.1, -770.2, 1.93), _ground(-266, -775.7, 2.45)],
		["pacific-facing-south", _ground(-202, -615.6, 1.98), _ground(-155, -573, 5.4)],
		["pacific-gallery", _ground(-176.1, -584.9, 1.93), _ground(-186.5, -579.5, 2.27)],
		["bay-laurel", _ground(-211.4, -815.5, 1.98), _ground(-191, -848, 5.2)],
		["coral-transition", _ground(281.5, -585.8, 1.98), _ground(326, -568.5, 5.2)],
		["aster-garden", _ground(78, -743.9, 1.9), _ground(67.0, -721.0, 3.2)],
		["market-walk", _ground(77, -994, 1.93), _ground(81, -1018, 2.6)],
		["station-approach", _ground(-109, -985, 1.95), _ground(-99, -948, 5.2)],
		["market-to-pier", _ground(55, -1040.6, 2.12), _ground(22, -1045, 2.95)],
		["pier-threshold", _ground(-51, -1046.0, 2.12), _ground(-60, -1075, 3.1)],
		["tide-pools", _ground(-47, -1078, 2.15), _ground(-32, -1090, 1.35)],
		["egret-bandstand", _ground(105.4, -1110.4, 1.84), _ground(125, -1118, 3.07)],
		["paloma-reading-garden", _ground(-226.8, -1097.6, 1.83), _ground(-242, -1104, 3.01)],
		["beach-walk", _ground(451, -1207, 2.0), _ground(469, -1188, 3.0)],
		["beach-overview", _ground(393, -1289, 38), _ground(467, -1162, 2)],
		["dunes-west", _ground(258, -1195, 1.93), _ground(269.5, -1216, 2.3)],
		["tide-lookout", _ground(681.5, -1188.5, 1.93), _ground(683, -1199, 2.1)],
		["bay-skyline", Vector3(552, 108, -1520), Vector3(-118, 47, -975)],
		["bay-from-sea", Vector3(404, 45, -1718), Vector3(170, 15, -1373)],
		["harbor-channel", Vector3(1305, 28, -1425), Vector3(1580, 9, -1140)],
		["harbor-walk", Vector3(1623, dock + 1.8, -887.8), Vector3(1558, dock + 5.8, -871)],
		["harbor-yard", Vector3(1592, dock + 1.83, -884.2), Vector3(1630, dock + 3.4, -875)],
		["harbor-dispatch", Vector3(1590.5, dock + 1.9, -883.8), Vector3(1616, dock + 2.5, -885)],
		["mirador-walk", Vector3(-1672, 93.86001, 497), Vector3(-1699, 99.85551, 481)],
		["marina-walk", Vector3(1183, 3.01, -1110), Vector3(1167, 3.1, -1115)],
		["marina-berth", Vector3(1179.5, 3.04, -1132), Vector3(1171, 2.85, -1140.2)],
	]
	var args := OS.get_cmdline_user_args()
	if "--estate-only" in args:
		views = _estate_views(game)
	else:
		var sequences := _walk_views(game)
		if sequences.is_empty():
			quit(1)
			return
		if "--walk-only" in args:
			views = sequences
		else:
			views.append_array(sequences)
			views.append_array(_estate_views(game))
	for arg in args:
		if arg.begins_with("--review-only="):
			var names := arg.trim_prefix("--review-only=").split(",", false)
			views = views.filter(func(view: Array) -> bool: return view[0] in names)
			if views.size() != names.size() or views.is_empty():
				push_error("Select known, distinct views with --review-only.")
				quit(1)
				return
	for view: Array in views:
		if view[0] in ["garza-pool-open", "garza-archive"]:
			if not await _open_passage(game, view[0] == "garza-pool-open"):
				push_error("The passage did not open for " + str(view[0]))
				quit(1)
				return
		explorer.reveal(view[1], view[2])
		game._streamer.warm_at(explorer.camera.global_position)
		var settle := 48 if String(view[0]).begins_with("walk-") else 36
		for i in settle:
			await RenderingServer.frame_post_draw
		var file := output.path_join(view[0] + ".png")
		error = root.get_texture().get_image().save_png(file)
		if error != OK:
			push_error("Cannot save " + file + ": " + error_string(error))
			quit(error)
			return
		print("ART_REVIEW_SHOT ", file)
	print("ART_REVIEW_COMPLETE ", views.size())
	quit()


static func _ground(x: float, z: float, eye_height: float) -> Vector3:
	return Vector3(x, Terrain.surface_at(x, z) + eye_height, z)


static func _estate_views(game: Node3D) -> Array:
	var result := []
	for view: Dictionary in District.review_views():
		result.append([view.name, view.eye, view.target])
	result.append(["lomas-bluff", Vector3(-2054, 57, 354), Vector3(-1942, 67, 241)])
	var estate: Dictionary = game._estate.report().views
	for room: String in ["gate", "courtyard", "sala"]:
		result.append(["garza-" + room, estate[room][0], estate[room][1]])
	var at := Site.ORIGIN
	result.append_array([
		["garza-estate", at + Vector3(-30.0, 20.5, 47.0), at + Vector3(1.0, 1.1, -3.2)],
		["garza-mural", at + Vector3(3.2, 1.8, 11.6), at + Vector3(13.5, 2.0, 3.8)],
		["garza-kitchen", at + Vector3(-5.4, 1.65, -17.5), at + Vector3(0.9, 1.4, -24.4)],
		["garza-garage", at + Vector3(-17.7, 1.65, 8.9), at + Vector3(-24.4, 1.07, -0.5)],
		["garza-launch", at + Vector3(-22.5, 1.65, -3.8), at + Vector3(-27.1, 1.16, 1.1)],
		["garza-pool-open", at + Vector3(4.0, 2.1, 13.5), at + Vector3(-2.2, -2.8, -3.2)],
		["garza-studio", estate.studio[0], estate.studio[1]],
		["garza-optics", at + Vector3(4.8, -3.15, -6.8), at + Vector3(6.7, -2.90, -10.52)],
		["garza-archive", estate.archive[0], estate.archive[1]],
	])
	return result


func _open_passage(game: Node3D, pool: bool) -> bool:
	var estate: Node3D = game._estate
	var report: Dictionary = estate.report()
	var switches: Array = report.pool_controls if pool else report.archive_controls
	var point: Vector3 = switches[0] + Vector3(-0.5, 0.06, 0.4)
	game._explorer.land_at(point, point + Vector3.FORWARD)
	game._interact()
	for i in 240:
		await physics_frame
		if is_equal_approx(estate.pool_amount if pool else estate.shelf_amount, 1.0):
			return true
	return false


static func _walk_views(game: Node3D) -> Array:
	var result: Array = []
	var gallery := _ground(-190, -582.0, 2.60)
	var courtyard := _ground(-195, -839, 3.20)
	var surf_stop := _ground(267.0, -1216.8, 2.34)
	var routes := [
		["pacific", [Vector2(-164, -586.3), Vector2(-172, -586.3), Vector2(-180, -586.3)],
			[gallery, gallery, gallery]],
		["bay-laurel", [Vector2(-212.8, -808), Vector2(-212.8, -816), Vector2(-212.8, -824)],
			[courtyard, courtyard, courtyard]],
		["station", [Vector2(-112.1, -982), Vector2(-112.1, -973.5), Vector2(-112.1, -965)],
			[Vector3(-112.1, 9.155, -954), Vector3(-112.2, 9.351, -944.6), Vector3(-112.0, 9.694, -938.5)]],
		["dunes", [Vector2(252.0, -1190.4), Vector2(255.0, -1197.7), Vector2(261.0, -1203.4)],
			[surf_stop, surf_stop, surf_stop]],
		["port", [Vector2(1590.6, -883.72), Vector2(1599, -883.72), Vector2(1607.5, -883.72)],
			[Vector3(1618.4, 11.805, -882.7), Vector3(1628, 11.805, -882.8), Vector3(1636.3, 11.870, -882)]],
	]
	for route: Array in routes:
		var points: Array = route[1]
		for i in points.size():
			var at: Vector2 = points[i]
			if i > 0:
				var spacing := at.distance_to(points[i - 1])
				if not is_finite(spacing) or spacing < 6.0 or spacing > 10.0:
					push_error("Unexpected sample spacing on " + str(route[0]))
					return []
			var floor_y: float = game._surface_y(at, Terrain.surface_at(at.x, at.y) + 4.5)
			if not is_finite(floor_y):
				push_error("No walking floor at " + str(at))
				return []
			result.append(["walk-%s-%02d" % [route[0], i + 1], Vector3(at.x, floor_y + 1.65, at.y), route[2][i]])
	return result
