extends "res://tools/city_editor/check_editor.gd"

## Send real viewport events through the F5 scene. The layer tests separately
## cover the geometry, network, export and simulation algorithms.
var terrain: Editor.TerrainTool
var plantings: Editor.PlantingsTool
var routes: Editor.RoutesTool


func _run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	if headless: root.size = Vector2i(1440, 900)
	app = SCENE.instantiate()
	app.remember_panels = false
	root.add_child(app)
	terrain = app.placement.planners.terrain
	plantings = app.placement.planners.plantings
	routes = app.placement.planners.routes
	await _settle()
	_check(is_instance_valid(app._sounds) != headless and is_instance_valid(app.navigation._footsteps) != headless,
			"Windowed editing enables UI sounds and footsteps, headless runs skip optional playback")
	_check(app.motion.get_parent() == app.stage and app.lighting._traffic == app.motion
			and app.motion._player == app.navigation.walker, "Street life uses the editor stage, walker and lights")
	_check(not app.motion.actors.is_empty() and not app.motion.headlight_candidates(Vector3.ZERO, Vector3.ZERO, 180, 4).is_empty(),
			"Marea starts with traffic and vehicles available for evening lights")
	if "--capture" in OS.get_cmdline_user_args() and not headless:
		output = "res://.godot/planning".path_join(RenderingServer.get_current_rendering_method())
		DirAccess.make_dir_recursive_absolute(output)
		await _pictures()
	else:
		await _routes()
		await _brushes()
		await _hills()
		await _walk_tools()
	print("CITY_PLANNING_CHECK ", JSON.stringify({"checks": checks, "errors": errors, "output": output,
			"window": [app.viewport.size.x, app.viewport.size.y], "renderer": RenderingServer.get_current_rendering_method()}))
	app.free()
	quit(0 if errors.is_empty() else 1)


func _button(button: Control) -> void:
	_click(button.get_global_rect().get_center())


func _ground_pixel(x: float, z: float) -> Vector2:
	return app.outline.screen(Vector3(x, app.ground.height_at(x, z) + Editor.Ground.LEVEL, z))


func _routes() -> void:
	await _marea_route()
	var existing := app.outline.screen(Vector3(-36, .041, 1.8))
	_move(existing, existing)
	_check(routes._trial.is_empty() and routes._points.size() == 4, "Hovering an existing handle leaves the draft alone")
	var against := app.outline.screen(Vector3(29, .041, -1.8))
	_move(against, existing)
	_check(not routes._trial.get("ok", true) and routes._preview.ok and routes._points.size() == 4,
			"An unreachable opposing lane warns about the proposed leg only")
	_key(KEY_1)
	app.navigation.frame_from(Vector3(15, 80, 31), Vector3(15, 0, 0))
	_key(KEY_9)
	await _settle()
	_check(routes.visible and routes._traffic.button_pressed and app.shell.active[1] == "routes",
			"9 activates the route editor with the plan's traffic setting")
	_button(routes._traffic)
	_check(app.motion.actors.is_empty() and not app.doc.presentation.get("traffic", false), "Traffic switch refreshes the stage")
	_button(routes._buttons.car)
	var begin := app.outline.screen(Vector3(-19, .028, 1.8))
	var end := app.outline.screen(Vector3(52, .028, 1.8))
	_click(begin)
	_move(end, begin)
	_check(routes._trial.get("ok", false) and app.doc.routes.is_empty(), "Moving the cursor previews a route without committing it")
	_click(end)
	_key(KEY_ESCAPE)
	_check(routes.visible and routes._points.size() == 1, "Esc steps back within a route")
	_click(end)
	routes._name.text = "По авеню"
	routes._count.value = 2
	_key(KEY_ENTER)
	_check(app.doc.routes.size() == 1 and app.motion.actors.size() == 2, "Enter starts the authored route instantly")
	_key(KEY_1)
	_key(KEY_Z, true)
	_check(app.doc.routes.is_empty() and app.motion.actors.is_empty() and routes._list.item_count == 1,
			"Inactive route panel follows undo without reactivating")
	_key(KEY_Y, true)
	_check(routes._list.item_count == 2 and app.motion.actors.size() == 2, "Route and motion return together")
	routes._list.item_selected.emit(1)
	_check(app.placement.mode == "routes" and routes._points.size() == 2, "Selecting a route resumes editing")
	_motion_controls()
	_key(KEY_Z, true)
	_key(KEY_Z, true)
	_check(not app.doc.dirty and not app.motion.actors.is_empty(), "Undoing the traffic switch restores Marea")


func _motion_controls() -> void:
	var doc := app.doc
	var motion := app.motion
	var graph: Object = motion._plan.network._graphs.car
	var preview_graph: Object = routes._net._graphs.car
	var saved := doc.routes.duplicate(true)
	var revision := doc.route_revision
	var original := motion.actors[0]
	routes._name.text = "Черновик"
	routes._count.value = 7
	var slider := routes._variation.get_global_rect()
	var start := slider.get_center() + Vector2.RIGHT * slider.size.x * .38
	var end := slider.get_center() - Vector2.RIGHT * slider.size.x * .2
	_move(start, start)
	_event(start, true)
	_move(slider.get_center(), start, true)
	_move(end, slider.get_center(), true)
	_check(doc.route_revision == revision and motion.actors[0] == original and routes._percent.text != "100 %",
			"Dragging shows the percentage without restarting participants")
	_event(end, false)
	var spread := doc.traffic_variation
	_check(spread > 0.0 and spread < .5 and doc.route_revision == revision + 1 and motion.traffic_variation == spread
			and original != motion.actors[0] and original.variant_key == motion.actors[0].variant_key,
			"Release applies one change to an authored route with automatic traffic off")
	_button(routes._shuffle)
	var shuffled := doc.traffic_seed
	var actor := motion.actors[0]
	_check(shuffled != routes.Plan.SEED and routes._seed.text == str(shuffled) and shuffled == motion.traffic_seed
			and motion.actors.size() == 2, "Shuffle replays the saved count with a new variant")
	_key(KEY_Z, true)
	_check(doc.traffic_seed == routes.Plan.SEED and spread == doc.traffic_variation, "Undo just the shuffle")
	_key(KEY_Y, true)
	_check(doc.traffic_seed == shuffled and actor.id == motion.actors[0].id and actor.at == motion.actors[0].at
			and actor.cruise == motion.actors[0].cruise, "Redo reproduces model, position and pace")
	var manual := 0 if shuffled else routes.Plan.MAX_SEED
	_button(routes._seed)
	routes._seed.text = str(manual)
	_key(KEY_ENTER)
	_check(doc.traffic_seed == manual and not routes._seed.has_focus(), "Enter applies the variant and returns shortcuts")
	actor = motion.actors[0]
	for value: String in [str(manual), "2147483648", "3.5", "x"]:
		_button(routes._seed)
		routes._seed.text = value
		_key(KEY_ENTER)
		_check(routes._seed.text == str(manual) and actor == motion.actors[0],
				"Invalid or repeated input keeps the current simulation for " + value)
	_button(routes._reset)
	_check(doc.traffic_seed == routes.Plan.SEED and doc.traffic_variation == 1.0 and routes._reset.disabled,
			"Restore defaults together")
	_key(KEY_Z, true)
	_check(doc.traffic_seed == manual and doc.traffic_variation == spread, "One undo restores both parameters")
	for i in 3:
		_key(KEY_Z, true)
	_check(not doc.presentation.has("traffic_seed") and not doc.presentation.has("traffic_variation")
			and doc.routes == saved and routes._points == saved[0].points and routes._edit == 0
			and routes._name.text == "Черновик" and routes._count.value == 7 and routes._preview.ok
			and motion._plan.network._graphs.car == graph and routes._net._graphs.car == preview_graph,
			"Undo preserves the draft, current route and both AStar graphs")


func _brushes() -> void:
	app.command("new")
	app.navigation.frame_from(Vector3(0, 48, 9), Vector3.ZERO)
	_key(KEY_7)
	await _settle()
	_check(terrain.visible and app.shell.active[1] == "terrain" and not routes.visible, "7 opens the terrain tab and hides routes")
	var a := _ground_pixel(-4, 0)
	var b := _ground_pixel(4, 0)
	for interruption: String in ["escape", "focus", "switch", "close"]:
		_key(KEY_7)
		await _settle()
		_move(a, a)
		_event(a, true)
		_move(b, a, true)
		_check(terrain.dragging() and app.ground.height_at(-4, 0) > .95 and app.doc.terrain.is_empty(),
				"Live ground is temporary before " + interruption)
		match interruption:
			"escape": _key(KEY_ESCAPE)
			"focus":
				root.focus_exited.emit()
				root.focus_entered.emit()
			"switch": _key(KEY_8)
			"close": app.shell.set_panel("terrain", false)
		_event(b, false)
		_check(not terrain.dragging() and app.doc.terrain.is_empty() and is_zero_approx(app.ground.height_at(-4, 0))
				and not app.doc.dirty, "No hidden stroke after " + interruption)
	_key(KEY_8)
	await _settle()
	_check(plantings.visible and app.shell.active[1] == "plantings", "8 opens the planting brush")
	_event(a, true)
	_key(KEY_TAB)
	_event(b, false)
	_check(app.shell.focus_view and not plantings.dragging() and not plantings.visible and app.doc.plantings.is_empty(),
			"Clean view cancels active planting")
	_key(KEY_TAB)
	_button(app.shell.tool_buttons.plantings)
	_event(a, true)
	_move(b, a, true)
	_event(b, false)
	_check(app.doc.plantings.size() == 1 and app.doc._planting_node.count > 0, "Toolbar and canvas create a visible planting stroke")
	_key(KEY_Z, true)
	_check(app.doc.plantings.is_empty() and not app.doc.dirty, "The whole planting stroke is one command")
	_key(KEY_7)
	await _settle()
	terrain._options.strength.value = 4
	_event(a, true)
	_move(b, a, true)
	_event(b, false)
	_check(app.doc.terrain.size() == 1 and app.ground.height_at(0, 0) > 3.95, "Mouse release builds one continuous hill")
	_key(KEY_Z, true)
	_check(app.doc.terrain.is_empty() and is_zero_approx(app.ground.height_at(0, 0)), "Terrain undo rebuilds the surface")
	_key(KEY_Y, true)
	_check(app.ground.height_at(0, 0) > 3.95, "Terrain redo restores its height")
	_button(terrain._buttons.wall)
	_click(_ground_pixel(-4, 11))
	_click(_ground_pixel(4, 11))
	_key(KEY_ENTER)
	_check(app.doc.terrain.size() == 2 and app.ground._walls.size() == 1, "Enter commits a wall and updates the stage")


func _hills() -> void:
	await _settle()
	var pixel := _ground_pixel(.37, 3.41)
	var expected := Vector3(0, app.ground.height_at(0, 3), 3)
	var point := app.placement.surface(pixel)
	_check(absf(point.y - app.ground.height_at(point.x, point.z)) < .01 and point.y > 1, "Ground hits preserve the sculpted grade")
	_check(app.placement._object_position(pixel).distance_to(expected) < .02, "Objects use terrain at the snapped X/Z")
	app._choose_asset("street_straight_32")
	_move(pixel, pixel)
	_check(app.roads._pose.origin.distance_to(expected) < .02, "Road preview uses the same snapped grade")
	app._choose_asset("palisade_bench")
	_click(_ground_pixel(0, 0))
	_check(app.doc.objects.size() == 1 and absf(app.doc.objects[0].pose.origin.y - 4.0) < .02, "Real placement on a hill")
	if app.doc.objects.is_empty(): return
	_key(KEY_3)
	app.placement._begin_drag(app.outline.screen(app.doc.objects[0].pose.origin), -1)
	var destination := _ground_pixel(0, 5)
	_move(destination, pixel, true)
	await _settle()
	app.placement.click(destination, false)
	_check(app.doc.objects[0].pose.origin.distance_to(Vector3(0, app.ground.height_at(0, 5), 5)) < .02,
			"A free drag of a grounded prop follows the slope")
	var deck := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, .2, 8)
	shape.shape = box
	deck.add_child(shape)
	deck.position.y = 7.9
	app.stage.add_child(deck)
	await _settle()
	pixel = app.outline.screen(Vector3(2.4, 8, .3))
	_check(app.placement._object_position(pixel).distance_to(Vector3(2, 8, 0)) < .02, "Grid snapping stays on a bridge deck")
	app.doc.set_transform("object", 0, Vector3(2, 8, 0), 0)
	app.placement._begin_drag(app.outline.screen(Vector3(2, 8, 0)), -1)
	app.placement.click(app.outline.screen(Vector3(-2, 8, 3)), false)
	_check(app.doc.objects[0].pose.origin.distance_to(Vector3(-2, 8, 3)) < .02, "Dragging across a bridge keeps deck elevation")
	deck.free()
	var house := app.doc.add_object("mesa_starter", Vector3(-16, 1.75, -7), 27)
	_key(KEY_7)
	await _settle()
	_button(terrain._buttons.flatten)
	await _settle()
	_check(terrain._building.is_visible_in_tree() and not terrain._building.disabled, "Selected building enables the footprint action")
	_button(terrain._building)
	_check(app.doc.selection == {"kind": "object", "index": house} and app.doc.terrain[-1].op == "flatten"
			and app.doc.terrain[-1].height == 1.75, "The pad keeps the building selected at its actual height")


func _walk_tools() -> void:
	app._replace_plan("new")
	await _settle()
	app.command("walk")
	_key(KEY_8)
	_check(app.navigation.walking and app.navigation.walk_tools_open and plantings.visible and app.shell.header.visible,
			"A painting shortcut releases the first-person cursor")
	_key(KEY_TAB)
	_check(not app.navigation.walk_tools_open and app.outline.reticle and not plantings.visible, "Tab restores the reticle without a hidden brush")
	_key(KEY_ESCAPE)
	_check(not app.navigation.walking and app.shell.header.visible and app.placement.mode == "select", "Esc returns to flight")


func _pictures() -> void:
	app.shell.set_panel("catalog", false)
	app.panels.controls.grid.button_pressed = false
	app._set_evening(false)
	app.navigation.frame_from(Vector3(10.3, 3.4, 10.1), Vector3(-7, 1.6, -5))
	await _scene_picture("marea-day")
	app.command("evening")
	await _scene_picture("marea-evening")
	app.command("evening")
	await _marea_route()
	await _capture("routes")
	app.navigation.frame_from(Vector3(83, 30, 86), Vector3(60, 0, 59))
	_key(KEY_8)
	plantings._preset.select(3)
	plantings._preset.item_selected.emit(3)
	await _settle()
	var pixel := _ground_pixel(65, 59)
	_move(pixel, pixel)
	await _capture("plantings")
	app.command("northspan_example")
	await _settle()
	_check(app.doc.title == "Улицы и каналы Northspan", "Open the Northspan example")
	await _scene_picture("northspan")
	app.navigation.frame_from(Vector3(386, 42, 18), Vector3(349, 3, -21))
	_key(KEY_7)
	await _settle()
	pixel = _ground_pixel(341, -32)
	_move(pixel, pixel)
	await _capture("terrain")


func _marea_route() -> void:
	app.navigation.frame_from(Vector3(23, 68, 61), Vector3(12, 0, 0))
	_key(KEY_9)
	await _settle()
	_button(routes._buttons.car)
	routes._name.text = "По авеню к парку"
	routes._count.value = 3
	for x: float in [-36, -14, 14, 40]:
		var pixel := app.outline.screen(Vector3(x, .028, 1.8))
		_move(pixel, pixel)
		_check(not routes._cursor.is_empty() and absf(routes._cursor.point.z - 1.8) < .02,
				"Straight lane wins over a nearby turn at x=%s" % x)
		if x > -36:
			_check(routes._trial.get("ok", false), "Valid next leg at x=%s" % x)
		_event(pixel, true)
		_event(pixel, false)
	_check(routes._points.size() == 4 and routes._preview.get("ok", false) and not routes._apply.disabled
			and routes._trial.get("ok", true), "Four connected, saveable points across Marea without an invalid trial")


func _scene_picture(id: String) -> void:
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	var frame := app.viewport.get_texture().get_image()
	_check(frame and frame.get_size() == app.viewport.size and frame.save_jpg(output.path_join(id + ".jpg"), .96) == OK,
			"Native scene screenshot " + id)
