extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Fleet := preload("res://scripts/game/session/fleet.gd")
const ANCHOR := Vector3(412, 0, 85)

var game: Session
var checks := 0
var models := 0
var failures: Array[String] = []
var requested := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var taa := root.use_taa
	if _start(null):
		await _starter()
		await _fleet()
		_check(game.select_vehicle("aster_sj90") and _sun_matches(true), "Piloting before editor return")
		_key(KEY_ESCAPE)
		game.return_requested.connect(func() -> void: requested = true)
		game.ui.return_button.pressed.emit()
		_check(requested and not paused and root.use_taa == taa and _sun_matches(false),
			"Release pause and rendering state before host return")
		_end()
	await _sparse()
	await _landscape()
	await _custom()
	await _from_preview()
	await _placed_flight()
	await _quay()
	await _street_modules()
	# The final session releases its players synchronously, but the dummy
	# mixer drains the stopped streams on a real-time thread, even at fixed FPS.
	for block in 12:
		OS.delay_msec(12)
		await process_frame
	print("GAME_SESSION_CHECK ", JSON.stringify({"checks": checks, "models": models, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _street_modules() -> void:
	var doc := Document.new()
	doc.add_object(Catalog.WATER_ID, Vector3(0, -1.05, 152))
	doc.add_road("canal_32", Vector3.ZERO, 90)
	doc.add_road("street_taxi_bay", Vector3(20, 0, -16), 0)
	if not _start(doc):
		return
	await _ticks()
	var plan := game.district.plan
	_check(plan.node_for("object", 0).get("inlets").size() == 1, "The playable copy opens the sea wall")
	_check(game.district.find_car("sunline_taxi") != null and doc.objects.size() == 1,
			"A taxi belongs to the playable fleet while the editor keeps the compact road record")
	_end()


func _start(doc: Document) -> bool:
	game = Session.new()
	game.drive_prefs_path = ""
	root.add_child(game)
	var result := game.start(doc, false)
	_check(result == OK, "Build playable world from %s" % (doc.title if doc else "Marea"))
	if result != OK:
		_end()
	return result == OK


func _end() -> void:
	game.free()
	_check(not paused and not has_group(&"game_transport") and not has_group(&"coastal_light_host"),
		"Session frees actors, environment, lights and pause state")


func _ticks(count := 8) -> void:
	for i in count:
		await physics_frame


func _key(code: Key, held := false, release := false) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = not release
	if held:
		Input.parse_input_event(key)
	else:
		root.push_input(key, true)


func _driver_id() -> String:
	return str(game.player.vehicle.get_meta(&"model_id")) if game.player.vehicle else ""


func _starter() -> void:
	await _ticks()
	var player := game.player
	_check(player.is_on_floor() and player.vehicle == null and not player.first_person and
		root.get_camera_3d() == player.camera, "Third person on foot from first physics frames")
	var cars := game.district.parked.filter(func(v: Node3D) -> bool: return v is Fleet.Car)
	_check(cars.size() == 7 and player.hint().contains("Mesa Suntrail"),
		"Six parked cars plus the motorhome at the accessible door")
	_check(not game.district.ground.material.get_shader_parameter("show_grid")
		and game.district.find_child("PedestrianLife", true, false) != null, "Marea has pedestrians and no grid")
	_key(KEY_V)
	_check(player.first_person and is_equal_approx(player.camera.global_position.y - player.global_position.y, 1.65),
		"V on foot puts the camera at eye level")
	_key(KEY_F)
	await _ticks()
	_check(_driver_id() == "mesa_suntrail" and player.first_person, "Board with F at the starting point")
	_key(KEY_V)
	_check(not player.first_person, "Switch to the chase camera without leaving the seat")
	_key(KEY_F)
	await _ticks()
	_check(player.vehicle == null and player.is_on_floor() and player.hint().contains("Mesa Suntrail"),
		"Exit and stand clear of the motorhome")
	_key(KEY_ESCAPE)
	_check(paused and game.ui.pause_menu.visible and not player.enabled, "Esc pauses simulation")
	_key(KEY_L)
	_check(game.lighting.evening, "Change time in the pause menu")
	_key(KEY_TAB)
	_check(game.ui.transport_menu.visible and paused, "Choose from pause")
	_key(KEY_ESCAPE)
	_check(game.ui.pause_menu.visible and paused, "Close selection back to pause")
	_key(KEY_ESCAPE)
	_key(KEY_L)
	_check(not paused and not game.lighting.evening and player.enabled, "Resume and restore daylight")
	root.focus_exited.emit()
	_check(game.ui.pause_menu.visible and not player.enabled and paused, "Loss of focus pauses input")
	_key(KEY_ESCAPE)
	_key(KEY_TAB)
	var menu := game.ui.transport_menu
	_check(menu.visible and menu.selection == "juniper" and menu._items.size() == 43, "Garage defaults to Juniper")
	_key(KEY_RIGHT)
	_check(menu._items.size() == 10, "All boats and working ships are selectable")
	_key(KEY_RIGHT)
	_check(menu._items.size() == 4, "Aircraft tab")
	_key(KEY_RIGHT)
	_check(menu._items == [Catalog.TRAIN_ID], "Rail tab uses the city ID")
	_key(KEY_RIGHT)
	menu._search.text = "Juniper"
	menu._search.text_changed.emit(menu._search.text)
	_check(menu._items == ["juniper"], "Filter the car list")
	_key(KEY_ENTER)
	await _ticks()
	_check(_driver_id() == "juniper" and not paused and player.vehicle == game.district.find_car("juniper"),
		"Dispatch the existing Juniper onto a free lane")
	if not player.vehicle:
		return
	var initial := player.vehicle.global_position
	_key(KEY_W, true)
	await _ticks(66)
	_key(KEY_W, true, true)
	_check(player.vehicle.speed_kmh() > 8 and player.vehicle.global_position.x > initial.x + 1,
		"Accelerate a real car down the avenue")
	_check(game.ui.drive.is_visible_in_tree() and not game.ui._speedometer.visible and not game.ui.flight.visible,
			"Only driving instruments are enabled by default")
	_key(KEY_ESCAPE)
	game.ui.drive_toggle.button_pressed = false
	_key(KEY_ESCAPE)
	_check(not game.ui.drive.is_visible_in_tree() and not game.ui._speedometer.visible
			and not game.ui.pause_menu.visible and not menu.visible, "Hide the dashboard while driving")
	_key(KEY_ESCAPE)
	var stopped := player.vehicle.global_transform
	await _ticks()
	_check(stopped.is_equal_approx(player.vehicle.global_transform), "Physics freezes while the menu is open")
	_key(KEY_ESCAPE)
	_key(KEY_R)
	await _ticks()
	_check(player.vehicle.global_position.distance_to(initial) < 0.25 and player.vehicle.speed_kmh() < 1,
		"R resets pose, wheel state and speed")
	_key(KEY_F)
	await _ticks()
	_check(not player.vehicle and player.is_on_floor(), "Exit Juniper")
	player.global_position.y = -100
	await _ticks()
	_check(player.global_position.distance_to(game.district.home.origin) < 0.15, "Recover after a fall")
	await _outside()


func _outside() -> void:
	var doc := game.district.plan
	_check(doc.layout.open_ports.size() == 2 and doc.layout.open_ports.all(
		func(port: Dictionary) -> bool: return port.profile == "park"), "Both street circuits close at all vehicle sockets")
	for side in 4:
		var axes := Basis(Vector3.UP, -side * PI / 2)
		var road := true
		for i in range(-120, 121, 4):
			road = road and _on_road(axes * Vector3(i, 0, -158.2))
		for i in 16:
			var radial := Vector3.FORWARD.rotated(Vector3.UP, -PI * i / 30.0)
			road = road and _on_road(axes * (Vector3(120, 0, -120) + radial * 38.2))
		for i in range(84, 161, 4):
			road = road and _on_road(axes * Vector3(1.8, 0, -i))
		_check(road, "Continuous driving surface along side and corner %d" % side)
	var pier := Vector3(39.8, 0.16, 263)
	game.player.spawn_at(pier, pier + Vector3.LEFT)
	await _ticks()
	_key(KEY_F)
	await _ticks()
	_check(_driver_id() == "brisa_runabout" and not game.ports, "Board a boat at the Marea waterfront")
	_key(KEY_F)
	await _ticks()
	_check(not game.player.vehicle and game.player.is_on_floor(), "Step back onto the raised pier")
	game.return_home()


func _on_road(at: Vector3) -> bool:
	var hit := root.world_3d.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at + Vector3.UP, at - Vector3.UP, 1))
	return not hit.is_empty() and game.district.plan.identify_node(hit.collider).get("kind") == "road"


func _sun_matches(piloting: bool, evening := false) -> bool:
	var sun := game.lighting._sun
	var mode := (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if piloting
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	var angle := 0.0 if piloting and game.lighting._forward_plus else 0.54
	return (game.lighting.evening == evening and sun.shadow_enabled != evening
		and sun.directional_shadow_mode == mode and sun.directional_shadow_blend_splits
		and is_equal_approx(sun.directional_shadow_max_distance, 320.0 if piloting else 680.0)
		and is_equal_approx(sun.directional_shadow_split_1, 0.15 if piloting else 0.045)
		and is_equal_approx(sun.directional_shadow_fade_start, 0.75 if piloting else 0.8)
		and is_equal_approx(sun.light_angular_distance, angle))


func _fleet() -> void:
	_check(game.fleet.entries.size() == 58, "43 cars, 10 vessels, 4 aircraft, one train")
	_check(_sun_matches(false), "City sun before travelling")
	for id: String in game.fleet.entries:
		var record := game.fleet.entries[id]
		var success := game.select_vehicle(id)
		_check(success and _driver_id() == id and not paused, "Select and drive " + id)
		if not success:
			continue
		models += 1
		await _ticks(5)
		var target := game.player.vehicle
		_check(target and target.is_in_group(&"game_transport") and target.global_transform.is_finite()
			and game.player.camera.global_transform.is_finite(), "Live controller and camera for " + id)
		_check(_sun_matches(target is Fleet.Aircraft), "Sun follows the active vehicle " + id)
		if record.group == "vehicle":
			_check(target.contacts == 4 and target.global_position.x > -40.0 and target.global_position.x < -38.0,
				"All four tyres on the free lane for " + id)
		else:
			_check(not game.district.is_inside_tree() and get_nodes_in_group(&"game_transport").size() == 1
				and game.ui._movement.get_child_count() >= 3, "Isolated zone with controls for " + id)
			_key(KEY_F)
			await _ticks()
			_check(not game.player.vehicle and game.player.is_on_floor() and _sun_matches(false),
				"Exit to a supported surface with normal shadows " + id)
			_key(KEY_F)
			await _ticks()
			_check(_driver_id() == id and _sun_matches(target is Fleet.Aircraft), "Board again at the zone start " + id)
	_check(models == 58, "Every menu entry has a working controller")
	game.return_home()
	var home := game.district.home.origin
	var support := root.world_3d.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(home + Vector3.UP, home - Vector3.UP, 1))
	_check(not support.is_empty() and not game.ports and game.district.is_inside_tree(), "Reattach the city with physics")
	await _ticks()
	_check(game.player.global_position.distance_to(home) < 0.12 and game.player.hint().contains("Mesa"),
		"No displacement left over from the train platform")


func _sparse() -> void:
	for point in [Vector3.ZERO, ANCHOR, Vector3(2200, 0, -1400)]:
		var doc := Document.new()
		if point != Vector3.ZERO:
			doc.add_object("palisade_bench", point)
		if not _start(doc):
			continue
		await _ticks()
		_check(game.player.is_on_floor() and game.player.global_position.distance_to(point) < 15,
			"Walk on a sparse or empty map near its authoring origin")
		_check(game.select_vehicle("juniper"), "Spawn on bare ground even without roads")
		await _ticks()
		_check(game.player.vehicle and game.player.vehicle.contacts == 4 and
			game.player.global_position.distance_to(point) < 20.0, "Stay on the shifted map")
		_end()


func _landscape() -> void:
	for level: float in [-32, 800]:
		var doc := Document.new()
		var pad := {"op": "flatten", "center": [ANCHOR.x, ANCHOR.z], "size": [40, 40], "height": level}
		var slope := {"op": "raise", "points": [[ANCHOR.x + 8, ANCHOR.z]], "radius": 16, "strength": 1.5}
		_check(doc.replace_layer("terrain", [pad, slope]), "Author a sloped site before entering play")
		if not _start(doc):
			continue
		await _ticks()
		var expected := Vector3(ANCHOR.x, level + 0.75 + Document.Ground.LEVEL, ANCHOR.z)
		_check(game.player.is_on_floor() and game.player.global_position.distance_to(expected) < .15 and
				not game.district.spawns.out_of_bounds(expected), "Start on the offset landscape at Y %s" % level)
		_check(game.select_vehicle("juniper"), "Dispatch onto shaped ground without any roads")
		await _ticks()
		_check(game.player.vehicle and game.player.vehicle.contacts == 4 and
				game.player.vehicle.global_position.distance_to(expected) < 3, "All four tyres follow the sculpted grade")
		_end()


func _custom() -> void:
	var doc := Document.new()
	doc.title = "Несохранённый план"
	doc.add_road("avenue_straight_32", ANCHOR, 90)
	var anchor := ANCHOR
	doc.replace_layer("terrain", [{"op": "raise", "points": [[490, 60]], "radius": 6, "strength": 2}])
	doc.replace_layer("plantings", [{"species": ["live_oak"], "points": [[490, 60]], "radius": 1,
			"pattern": "row", "spacing": 6}])
	doc.replace_layer("routes", [{"mode": "walk", "points": [[421.6, 82], [421.6, 57]]},
			{"mode": "car", "points": [[413.8, 82], [413.8, 57]]}])
	var path := "res://.godot/session-layers-%d.json" % OS.get_process_id()
	_check(doc.save_json(path) == OK and doc.load_json(path, true) == OK, "Reopen the terrain, grove and traffic as a template")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var car := doc.add_object("caprietta", anchor + Vector3(5.85, 0.012, -12))
	doc.add_surface({"style": "lawn", "rect": [435, 50, 455, 80]})
	doc.add_surface({"style": "worn_path", "strip": [[437, 67], [454, 72]], "width": 1.5})
	var scaled := doc.add_object("juniper", anchor + Vector3(-20, 0, 0))
	doc.set_object_scale(scaled, 1.5)
	var train := doc.add_object(Catalog.TRAIN_ID, anchor + Vector3(-40, 0, -15))
	var boat := doc.add_object("brisa_runabout", anchor + Vector3(-60, 0, 0))
	doc.select("object", car)
	var selection := doc.selection.duplicate()
	var objects := doc.objects.duplicate(true)
	var surfaces := doc.surfaces.duplicate(true)
	var pieces := doc.layout.pieces.duplicate(true)
	if not _start(doc):
		return
	await _ticks()
	_check(game.district.plan.surfaces.size() == 2 and game.district.plan.trail_at(Vector3(437, 0, 67)) == 1,
		"Unsaved worn path is still attached to its lawn")
	var play := game.district.plan
	_check(play.terrain == doc.terrain and play.routes == doc.routes and game.district.ground.height_at(490, 60) == 2
			and play.plantings == doc.plantings and play._planting_node and play._planting_node.count == 1
			and not is_same(play.plantings[0].points, doc.plantings[0].points)
			and not is_same(play.terrain[0].points, doc.terrain[0].points)
			and not is_same(play.routes[0].points, doc.routes[0].points), "Play uses independent terrain, grove and route geometry")
	var motion := game.district.motion
	var traffic := game.district.headlight_candidates(anchor, anchor, 100, 2)
	_check(motion and motion.actors.size() == 2 and traffic.size() == 1 and traffic[0] in motion.actors
			and traffic[0].mode == "car" and traffic[0].metres > 0, "A visitor on foot sees the moving car's headlight")
	_check(game.player.hint().contains("Caprietta"), "Start beside the placed, full-size car")
	_key(KEY_F)
	await _ticks()
	_check(_driver_id() == "caprietta", "Drive a parked plan vehicle")
	var lights := game.district.headlight_candidates(anchor, anchor, 100, 3)
	_check(lights.size() == 3 and lights[0].target == game.player.vehicle and lights[1].target == game.player.vehicle
			and lights[0].mount.origin.x < 0 and lights[1].mount.origin.x > 0 and lights[2] == traffic[0],
			"Both player headlights take priority, then nearby traffic fills the remaining slots")
	for limit in 3:
		var limited := game.district.headlight_candidates(anchor, anchor, 100, limit)
		_check(limited.size() == limit and limited.all(func(light) -> bool: return light.target == game.player.vehicle),
				"Player headlights respect the lighting budget of %d" % limit)
	game.return_home()
	for index: int in [scaled, train, boat]:
		var row := doc.objects[index]
		var bounds: AABB = game.fleet.entries[row.id].bounds
		var point: Vector3 = row.pose.origin
		var offset := bounds.end.x * float(row.get("scale", 1.0)) + 1.0
		var feet := point + Vector3(offset, 0.015, 0)
		game.player.spawn_at(feet, point + Vector3.UP)
		await _ticks()
		_check(game.district.transfer_at(game.player.global_position) == row.id,
			"Proximity offers a transfer at the side of " + row.id)
		if index == train:
			var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP, point + Vector3.UP, 3)
			_check(not root.world_3d.direct_space_state.intersect_ray(ray).is_empty(), "A displayed train blocks a pedestrian")
		_key(KEY_F)
		await _ticks()
		_check(_driver_id() == row.id and game.player.vehicle.scale.is_equal_approx(Vector3.ONE),
			"F transfers to a full-size " + row.id)
		if index == scaled:
			var lane := game.player.global_position - anchor
			_check(absf(lane.x) < 2.2 and lane.z < -5.0 and lane.z > -29.0,
				"Dispatch onto the rotated, shifted road")
		else:
			_check(game.ports != null, "Launch the correct separate zone")
		game.return_home()
		await _ticks()
	_check(game.district.plan.node_for("object", scaled).scale.is_equal_approx(Vector3.ONE * 1.5),
		"Keep original display geometry at its authored scale")
	_check(doc.selection == selection and doc.can_undo() and doc.dirty and doc.file_path.is_empty()
		and doc.objects == objects and doc.surfaces == surfaces and doc.layout.pieces == pieces,
		"Preserve unsaved plan, selection, layout, undo history and file path")
	_end()
	_check(doc.undo() and doc.redo() and doc.objects == objects, "Original history remains usable")


func _from_preview() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)
	var doc := Document.new()
	var ground := Document.Ground.new()
	var motion := Document.CityMotion.new()
	stage.add_child(ground)
	stage.add_child(motion)
	doc.add_road("avenue_straight_32", ANCHOR, 90)
	doc.add_surface({"style": "lawn", "rect": [435, 50, 442, 56]})
	doc.add_surface({"style": "worn_path", "strip": [[435, 51], [441, 55]], "width": 1.1})
	doc.replace_layer("terrain", [{"op": "raise", "points": [[490, 60]], "radius": 6, "strength": 2}])
	doc.replace_layer("routes", [{"mode": "car", "points": [[413.8, 82], [413.8, 57]]}])
	_check(doc.bind_stage(stage, ground, motion) == OK, "Bind the editable preview")
	ground.refresh(doc.layout, [], doc.terrain)
	motion.refresh(doc, null, null)
	var key := Vector2i(20, 2)
	var original: MeshInstance3D = ground._tiles[key]
	var grass := doc.node_for("surface", 0).get_node("ParkGrassTufts") as MultiMeshInstance3D
	if _start(doc):
		await _ticks()
		var district := game.district
		var tile: MeshInstance3D = district.ground._tiles[key]
		_check(tile != original and tile.mesh == original.mesh and tile.get_active_material(0) == district.ground.material
				and original.get_active_material(0) == ground.material, "Reuse terrain with separate editor grid")
		var body := tile.get_node("GroundCollision") as StaticBody3D
		_check(body != original.get_node("GroundCollision") and body.get_world_3d() == root.world_3d
				and body.get_node("Surface").shape == original.get_node("GroundCollision/Surface").shape,
				"Share collision shapes across independent physics worlds")
		var cover := district.plan.node_for("surface", 0).get_node("ParkGrassTufts") as MultiMeshInstance3D
		_check(cover != grass and cover.multimesh == grass.multimesh, "Reuse worn grass buffers")
		_check(district.motion.itineraries == motion.itineraries and district.motion.actors.size() == 1
				and district.motion.actors[0] != motion.actors[0], "Replay routes with independent drivers")
		_end()
		_check(is_instance_valid(original) and is_instance_valid(grass) and doc.undo() and doc.redo(),
				"Returning from play leaves the editor content editable")
	viewport.free()


func _placed_flight() -> void:
	var doc := Document.new()
	var heli := doc.add_object("oriole_h3", ANCHOR + Vector3.UP * 0.002)
	var plane := doc.add_object("cinder_m1", ANCHOR + Vector3(30, 0.002, 0))
	var tower := doc.add_object("vermilion_tower", ANCHOR + Vector3(95, 0, 0))
	var palm := doc.add_object("palm", ANCHOR + Vector3(60, 0, 25))
	# Keep the editor instances outside the live physics world.
	var stage := Node3D.new()
	if doc.bind_stage(stage) != OK:
		_check(false, "Build the editable flight plan")
		stage.free()
		return
	var source_palm := doc.node_for("object", palm) as MeshInstance3D
	_check(source_palm and is_zero_approx(source_palm.visibility_range_end)
		and not stage.find_child("DistantBuilding", true, false), "Initial editor model ranges")
	if _start(doc):
		var building := game.district.plan.node_for("object", tower)
		var distant := building.find_child("DistantBuilding", true, false) as MeshInstance3D
		var linked := false
		for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
			if not mesh.visibility_parent.is_empty() and mesh.get_node_or_null(mesh.visibility_parent) == distant:
				linked = true
		_check(distant and distant.visibility_range_begin > 0.0 and linked,
			"Only the playable tower links to its distant mesh")
		var plant := game.district.plan.node_for("object", palm) as MeshInstance3D
		_check(plant and plant.visibility_range_end > 0.0 and plant.has_node("Trunk/Shape"),
			"Limit distant foliage while preserving the trunk collider")
		await _board_placed(heli, "juniper")
		await _board_placed(plane, "brisa_runabout")
		_end()
	_check(source_palm and is_zero_approx(source_palm.visibility_range_end)
		and not stage.find_child("DistantBuilding", true, false), "Game leaves the editor instances unchanged")
	stage.free()


func _board_placed(index: int, next_vehicle: String) -> void:
	var craft := game.district.plan.node_for("object", index) as Fleet.Aircraft
	_check(craft != null and craft in game.district.parked, "Placed aircraft is directly usable")
	if not craft:
		return
	var transitions: Array[bool] = []
	var record := func(active: bool) -> void: transitions.append(active)
	game.player.piloting_changed.connect(record)
	var door := craft.to_global(craft.access_points()[0])
	game.player.spawn_at(door + Vector3.UP * 0.02, craft.global_position + Vector3.UP)
	await _ticks()
	_key(KEY_F)
	await _ticks()
	_check(not game.ports and game.player.vehicle == craft and _sun_matches(true), "Pilot the placed aircraft in situ")
	_key(KEY_R)
	await _ticks()
	_check(transitions == [true] and _sun_matches(true), "Reset keeps the same flight shadows")
	_key(KEY_L)
	_check(_sun_matches(true, true), "Keep the flight profile through nightfall")
	_key(KEY_F)
	await _ticks()
	_check(transitions == [true, false] and not game.player.vehicle and _sun_matches(false, true),
		"Restore normal shadows when stepping out at night")
	_key(KEY_F)
	await _ticks()
	_key(KEY_L)
	_check(game.player.vehicle == craft and _sun_matches(true), "Return to daylight in the pilot seat")
	_check(game.select_vehicle(next_vehicle) and _sun_matches(false), "Leave the pilot seat for " + next_vehicle)
	game.player.piloting_changed.disconnect(record)
	game.return_home()


func _quay() -> void:
	var doc := Document.new()
	_check(doc.load_json("res://locations/juniper_quay/juniper_quay.json") == OK, "Read real quay plan")
	if not _start(doc):
		return
	var count := 0
	for vehicle in game.district.parked:
		if vehicle is Fleet.Boat:
			count += 1
	_check(count == 8 and not doc.dirty, "Turn moored vessels into physical boats only on water")
	await _ticks()
	_check(game.player.is_on_floor(), "Stand on the real waterfront map")
	_end()
