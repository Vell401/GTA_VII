extends SceneTree

## Physical checks on fitted workshop geometry; deliberately omit the terrain
## collider so that every sample must hit a road, kerb, deck or planted median.
const Roads := preload("res://scripts/roads/city_road_network.gd")
var space: PhysicsDirectSpaceState3D
var errors := PackedStringArray()
var samples := 0


func _initialize() -> void:
	_run.call_deferred()


static func _road(id: String, kind: String, lanes: int, width: float, walk: float, path: Array) -> Dictionary:
	return {"id": id, "kind": kind, "lanes": lanes, "width": width, "sidewalk": walk, "points": PackedVector3Array(path)}


static func _grade(x: float, z: float) -> float:
	return 1.0 + .022 * x - .018 * z + .24 * sin(.027 * x) * cos(.023 * z)


func _run() -> void:
	var city := Node3D.new()
	root.add_child(city)
	var avenue := _road("avenue", "avenue", 4, 20, 3.8, [Vector3(-100, 0, 0), Vector3(110, 0, 0)])
	avenue["planted_medians"] = PackedVector2Array([Vector2(29, 55)])
	var roads := [avenue,
		_road("cross", "street", 2, 10.4, 2.45, [Vector3(-12, 0, -80), Vector3(12, 0, 80)]),
		_road("side", "street", 2, 9.0, 2.8, [Vector3(67, 0, 0), Vector3(89, 0, -64)]),
		_road("bends", "street", 2, 9.0, 2.8, [Vector3(-90, 0, 90), Vector3(-24, 0, 90),
				Vector3(-24, 0, 144), Vector3(46, 0, 144)]),
		_road("path", "promenade", 0, 5.2, 0, [Vector3(-90, 0, -115), Vector3(-30, 0, -115),
				Vector3(-12, 0, -138), Vector3(28, 0, -138)]),
		_road("upper", "highway", 6, 31, 0, [Vector3(-70, 9, 220), Vector3(90, 9, 220)]),
		_road("lower", "highway", 4, 27, 0, [Vector3(10, 0, 158), Vector3(10, 0, 285)]),
		_road("slip", "ramp", 1, 7.2, 0, [Vector3(125, 0, 115), Vector3(177, 0, 115)]),
		_road("slip_host", "highway", 4, 27, 0, [Vector3(100, 0, 350), Vector3(330, 0, 350)]),
		_road("exit", "ramp", 1, 7.2, 0, [Vector3(130, 0, 340), Vector3(210, 0, 332),
				Vector3(235, 0, 308), Vector3(260, 0, 280)])]
	var built := Roads.build(city, roads, _grade)
	await physics_frame
	await physics_frame
	space = city.get_world_3d().direct_space_state
	for slot: String in ["avenue_straight_32", "street_straight_32", "avenue_street_t",
			"street_curve_left_90", "street_curve_right_90", "street_turnaround", "avenue_ramp_4"]:
		if not built.kit_sections.has(slot):
			errors.append("Unused workshop design " + slot)
	for z: float in [-9.92, -7.5, -2.85, 2.85, 7.5, 9.92, 10.37, 12.35]:
		for x in range(-76, -71):
			var high := Roads.Profile.WALK_LEVEL if z > 10 else Roads.Profile.EDGE_LEVEL + Roads.Profile.CROWN * (1.0 - absf(z) / 10)
			_check(Vector2(x, z), high, .025)
	_check(Vector2(-58, 0), Roads.Profile.EDGE_LEVEL + Roads.Profile.MEDIAN_RISE - .025, .018)
	for c: Dictionary in built.crossings:
		if c.center.distance_to(Vector2.ZERO) > .02 and c.center.distance_to(Vector2(67, 0)) > .02:
			continue
		for sign_i: int in [-1, 1]:
			var right := Vector2(-c.outward.y, c.outward.x) * sign_i
			_check(c.at + right * (float(c.half_width) + .10), Roads.Profile.EDGE_LEVEL + .012, .04)
			_check(c.at + right * (float(c.half_width) + float(c.sidewalk) - .18), Roads.Profile.WALK_LEVEL, .035)
	for p: Vector2 in [Vector2(1, 0), Vector2(-27, 92), Vector2(-24, 94), Vector2(-25, 140),
			Vector2(-20, 144), Vector2(-54, -115), Vector2(-25, -119), Vector2(150, 115)]:
		_check(p, Roads.Profile.EDGE_LEVEL + .035, .08)
	for x in range(-42, 66, 2):
		_check(Vector2(x, 220), Roads.Profile.EDGE_LEVEL + Roads.Profile.CROWN + 9, .035, 11)
	_check(Vector2(10, 220), Roads.Profile.EDGE_LEVEL + Roads.Profile.CROWN, .035, 2)
	if built.slip_road_joins != 1:
		errors.append("The slip-road mouth did not join the host edge")
	for x in range(134, 199, 2):
		for z: float in [336.39, 336.61]:
			_check(Vector2(x, z), Roads.Profile.EDGE_LEVEL, .025)
	for lane in 54:
		var x := -3.49 + lane * .5
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, _grade(x, 197) + 2.4, 197),
				Vector3(x, _grade(x, 244) + 2.4, 244), Roads.Profile.PHYSICS_LAYER)
		samples += 1
		if not space.intersect_ray(query).is_empty() and errors.size() < 15:
			errors.append("Bridge support obstructs a lower lane at x=%.2f" % x)
	if built.supports < 2:
		errors.append("Missing bridge bents")
	if "--capture" in OS.get_cmdline_user_args():
		await _capture(city)
	print("NORTHSPAN_CITY_CHECK ", JSON.stringify({"physical_samples": samples,
			"crossings": built.crossings.size(), "kit_sections": built.kit_sections, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _check(at: Vector2, height: float, tolerance: float, top := 2.0) -> void:
	var y := _grade(at.x, at.y)
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, y + top, at.y),
			Vector3(at.x, y - .1, at.y), Roads.Profile.PHYSICS_LAYER)
	var hit := space.intersect_ray(query)
	samples += 1
	if errors.size() < 15 and (hit.is_empty() or absf(hit.position.y - y - height) > tolerance):
		errors.append("%s expected %.3f, measured %s" % [at, height, str(hit.position.y - y) if not hit.is_empty() else "<gap>"])


func _capture(city: Node3D) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#96a297")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = .95
	city.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54, -28, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	city.add_child(sun)
	var camera := Camera3D.new()
	city.add_child(camera)
	camera.make_current()
	var renderer := RenderingServer.get_current_rendering_method()
	for view: Array in [["cross", Vector3(29, 25, 32), Vector3.ZERO], ["grade", Vector3(22, 16, 243), Vector3(0, 8, 220)]]:
		camera.position = view[1]
		camera.look_at(view[2])
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var error := root.get_texture().get_image().save_png("res://.godot/northspan-%s-%s.png" % [view[0], renderer])
		if error != OK: errors.append("Capture write error %s" % error)
	await _compare_materials(city, camera)


func _compare_materials(city: Node3D, camera: Camera3D) -> void:
	# Compare the actual workshop scene and its city placement under one light.
	var rack := Node3D.new()
	rack.position = Vector3(700, 0, 700)
	city.add_child(rack)
	var stock := preload("res://scripts/roads/kit_layout.gd").instantiate_piece("street_straight_32")
	stock.position.y = Roads.Profile.EDGE_LEVEL
	rack.add_child(stock)
	var run := _road("swatch", "street", 2, 7.40, 2.70, [Vector3(-32, 0, 20), Vector3(64, 0, 20)])
	Roads.build(rack, [run], func(_x: float, _z: float) -> float: return 0.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 40
	camera.position = rack.to_global(Vector3(16, 25, 10))
	camera.look_at(rack.to_global(Vector3(16, 0, 10)), Vector3.FORWARD)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var scale := Vector2(frame.get_size()) / root.get_visible_rect().size
	for z: float in [-2.0, 5.15]:
		var a := camera.unproject_position(rack.to_global(Vector3(15, .15, z))) * scale
		var b := camera.unproject_position(rack.to_global(Vector3(15, .15, z + 20))) * scale
		var reference := frame.get_pixelv(Vector2i(a))
		var fitted := frame.get_pixelv(Vector2i(b))
		var error := Vector3(reference.r - fitted.r, reference.g - fitted.g, reference.b - fitted.b).length()
		if error > .13:
			errors.append("Fitted finish differs from the original GLB at z=%.2f (%s vs %s)" % [z, reference, fitted])
