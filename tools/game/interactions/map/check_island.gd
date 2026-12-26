extends "res://tools/game/interactions/commerce/play_case.gd"

## Optional full-island run. Pass -- --routes to log individual approaches,
## including places where the street network can only give a bearing.
const Slot := preload("res://tools/game/interactions/session_slot.gd")
const Map := Session.Overlay.Minimap
const Places := Map.Directory.Places
var _paths := 0
var _direct := 0


func _initialize() -> void:
	_island.call_deferred()


func _island() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(2560, 1440)
	var plan := Session.Document.new()
	if not _check(plan.load_json("res://locations/luma_bay/island.json") == OK, "Read the current island"):
		push_error(plan.load_problem)
		quit(1)
		return
	game = Session.new()
	Slot.isolate(game)
	root.add_child(game)
	var targets := 0
	if _check(game.start(plan, false) == OK, "Launch the full island"):
		root.focus_exited.disconnect(game._focus_lost)
		for tick in WARMUP:
			await physics_frame
		targets = game.interactions.targets().size()
		_tap(KEY_M)
		var map := game.ui.minimap
		var panel := map._places
		if _check(paused and panel.visible and not panel.rows.is_empty(), "Map lists the current district"):
			_check(panel.rows.size() <= Places.Kind.size() and panel.rows.size() < targets,
					"Keep one entry per category on a dense plan")
			await _browse(map)
			_tap(KEY_ESCAPE)
			await _move(map)
	game.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("MAP_ISLAND_CHECK ", JSON.stringify({"checks": checks, "errors": errors,
			"objects": plan.objects.size(), "targets": targets, "paths": _paths, "bearings": _direct}))
	quit(0 if errors.is_empty() else 1)


func _browse(map: Map) -> void:
	var panel := map._places
	var nav := map.navigation
	var detailed := "--routes" in OS.get_cmdline_user_args()
	var geometry := map._chart._drawing
	var work := 0
	for i in panel.rows.size():
		var place := panel.rows[i]
		if place.reward >= 0:
			work += 1
		_check(panel.selected == i, "Keyboard selection " + place.label)
		_tap(KEY_ENTER)
		var deadline := Time.get_ticks_msec() + 30000
		while nav.pending() and Time.get_ticks_msec() < deadline:
			await process_frame
		if not _check(not nav.pending() and nav.goal == place.at, "Resolved address " + place.title):
			return
		if nav.points.is_empty():
			_direct += 1
			_check(is_equal_approx(nav.metres, nav.origin.distance_to(place.at)), "Exact bearing to " + place.title)
		else:
			_paths += 1
			_check(nav.points.size() > 1 and nav.metres + .1 >= place.distance
					and absf(nav.points[-1].y - place.at.y) <= Map.Navigation.Network.Graph.HEIGHT_TOLERANCE,
					"Follow the correct level to " + place.title)
		if detailed:
			print("MAP_ISLAND_ROUTE ", JSON.stringify({"place": place.label, "name": place.title,
					"at": str(place.at), "mode": "direct" if nav.points.is_empty() else nav.mode,
					"metres": snappedf(nav.metres, .1), "points": nav.points.size()}))
		_tap(KEY_DOWN)
	_check(panel.selected == 0 and geometry == map._chart._drawing and not map.is_processing(),
			"Wrap the list without rebuilding the island or leaving an idle worker poll")
	_check(work == game.interactions.inventory_provider().work_places().size(),
			"Only shifts offered on this edition of the island are shown")


func _move(map: Map) -> void:
	# Relocate to a real counter well outside the starting neighbourhood.
	# The farthest qualifying branch survives changes to the island layout.
	var far := {}
	var gap := 0.0
	for shop in game.interactions.targets("Магазин"):
		if shop.get("model") in ["sienna_tailor", "sunset_laundrette"]:
			continue
		var distance := game.player.global_position.distance_squared_to(shop.approach)
		if distance > gap:
			far = shop
			gap = distance
	if not _check(not far.is_empty(), "Another retail address on the island"):
		return
	var saved := map.navigation.waypoint
	game.player.spawn_at(far.approach, far.point)
	_tap(KEY_M)
	await process_frame
	var found := false
	for place in map._places.rows:
		if place.kind == Places.Kind.SHOP:
			found = place.at.is_equal_approx(far.approach) and place.distance < .1
	_check(found and map.navigation.waypoint == saved, "A new neighbourhood changes nearby places, not the pin")
	_tap(KEY_DELETE)
	_tap(KEY_ESCAPE)
	_check(not paused and not map.expanded and not map.navigation.manual().is_finite(), "Return to play")
