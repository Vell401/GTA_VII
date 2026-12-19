extends SceneTree

## Check the playable scene via the player's inputs. Pass -- --capture for in-game views.
const DistrictScene := preload("res://scenes/architecture_district.tscn")
const District := preload("res://tools/architecture/district.gd")
var failures: PackedStringArray = []
var bridge_samples := 0


func _initialize() -> void:
	_run.call_deferred()


func _require(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func _key(code: Key, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func _run() -> void:
	var district := DistrictScene.instantiate() as District
	root.add_child(district)
	await physics_frame
	await physics_frame
	var models := district.collection
	_require(models.get_child_count() == District.Architecture.MODELS.size(), "Collection size differs from the catalog")
	var footprints := {}
	for entry: Dictionary in District.Architecture.MODELS:
		var id: String = entry.id
		var node := models.get_node_or_null(NodePath(id)) as Node3D
		_require(node != null, "Missing building " + id)
		if not node:
			continue
		_require(not node.find_children("*", "CollisionShape3D", true, false).is_empty(), "Missing structure " + id)
		var mesh := node as MeshInstance3D
		if not mesh:
			mesh = node.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
		var box := mesh.global_transform * mesh.get_aabb()
		var footprint := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
		if entry.category == "Промзона":
			_require(footprint.end.x <= -256.4 and (footprint.end.y <= 103.6 or footprint.position.y >= 128.4),
					"Industrial site blocks the harbor street or crossing: " + id)
		if id in ["alondra_airworks", "rivet_truck_works", "redwood_joinery"]:
			var lamps := node.find_children("*", "SpotLight3D", true, false)
			_require(not lamps.is_empty(), "Missing workshop lighting on " + id)
			for lamp: SpotLight3D in lamps:
				_require(lamp.light_energy > 0 and lamp.distance_fade_enabled, "Invalid workshop light in " + id)
		for placed: String in footprints:
			if not (District.FRONTAGES.has(placed) and District.FRONTAGES.has(id)):
				_require(not footprint.intersects(footprints[placed]), "Buildings overlap: %s and %s" % [id, placed])
		footprints[id] = footprint
	var space := district.get_world_3d().direct_space_state
	_require(district.get_node_or_null("ExhibitionGround") is StaticBody3D, "The exhibition needs a solid base")
	_require(district.get_node("Skyline").get_child_count() == District.SKYLINE.size(), "Missing models on the skyline")
	_check_bridge(district, space)
	var player := district.explorer
	_require(player.flying and player.camera.current, "The scene must start with the flight camera")
	var initial := player.global_position
	Input.parse_input_event(_key(KEY_E))
	Input.flush_buffered_events()
	for i in 12:
		await physics_frame
	Input.parse_input_event(_key(KEY_E, false))
	Input.flush_buffered_events()
	_require(player.global_position.y > initial.y + .5, "Flight control did not lift the player")
	var capture := "--capture" in OS.get_cmdline_user_args()
	var folder := "res://.godot/architecture-tour/" + RenderingServer.get_current_rendering_method()
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var previous := Vector3.INF
	_require(player.viewpoint_count == 5, "The industrial street needs its own viewpoint")
	for index in player.viewpoint_count:
		root.push_input(_key(KEY_1 + index))
		_require(not player.global_position.is_equal_approx(previous) and player.flying, "Viewpoint %d" % (index + 1))
		previous = player.global_position
		if capture:
			for i in 20:
				await RenderingServer.frame_post_draw
			var photo := root.get_texture().get_image()
			_require(photo.get_size() == root.size, "The rendered district does not fill the window")
			if "--tour-resolution=2560x1440" in OS.get_cmdline_user_args():
				_require(photo.get_size() == Vector2i(2560, 1440), "Expected a native 2560 x 1440 frame")
			_require(photo.save_jpg(folder + "/view-%d.jpg" % (index + 1), .92) == OK, "Could not save viewpoint")
	root.push_input(_key(KEY_F))
	_require(not player.flying, "Could not land in the district")
	root.push_input(_key(KEY_F))
	_require(player.flying, "Could not resume flight")
	var previous_evening := district.lighting.evening
	root.push_input(_key(KEY_L))
	_require(district.lighting.evening != previous_evening, "Day and evening did not switch")
	await _cross_on_foot(district)
	print("ARCHITECTURE_DISTRICT_CHECK ", JSON.stringify({"models": footprints.size(), "views": player.viewpoint_count,
			"bridge_surface_probes": bridge_samples, "window": str(root.size), "errors": failures}))
	district.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	quit(0 if failures.is_empty() else 1)


func _check_bridge(district: District, space: PhysicsDirectSpaceState3D) -> void:
	var bridge := district.collection.get_node("northspan_crossing") as Node3D
	for slot in 2:
		var pose := bridge.global_transform * District.RoadKit.local_port("northspan_crossing", slot)
		var axis := pose.basis.x
		var right := Vector3(-axis.z, 0, axis.x)
		for offset: float in [-9.35, -3.54, 0, 3.54, 9.35]:
			var heights := PackedFloat32Array()
			for station: float in [-.20, .20]:
				var sample := pose.origin + axis * station + right * offset
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sample + Vector3.UP * .70, sample - Vector3.UP * .30))
				bridge_samples += 1
				_require(not hit.is_empty(), "Missing bridge surface at port %d, offset %.2f" % [slot + 1, offset])
				if not hit.is_empty():
					heights.append(hit.position.y)
			if heights.size() == 2:
				_require(absf(heights[0] - heights[1]) < .045, "A step at Northspan port %d, offset %.2f" % [slot + 1, offset])
	for road in district.bridge_approaches():
		var line: PackedVector3Array = road.points
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var direction := Vector2(a.x, a.z).direction_to(Vector2(b.x, b.z))
			var across := Vector3(-direction.y, 0, direction.x)
			var count := ceili(a.distance_to(b) / 1.2)
			for j in count:
				for lateral: float in [-3.2, 0, 3.2]:
					var spot := a.lerp(b, (j + .5) / count) + across * lateral
					var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * .90, spot - Vector3.UP * .48,
							District.Roads.Profile.PHYSICS_LAYER)
					var hit := space.intersect_ray(ray)
					bridge_samples += 1
					if hit.is_empty():
						_require(false, "Gap on %s at %s" % [road.id, spot])
						return
					var floor_point: Vector3 = hit.position
					var clearance := PhysicsRayQueryParameters3D.create(floor_point + Vector3.UP * .45, floor_point + Vector3.UP * 3.35)
					if not space.intersect_ray(clearance).is_empty():
						_require(false, "Obstructed approach %s at %s" % [road.id, spot])
						return


func _cross_on_foot(district: District) -> void:
	var crossing := District.Roads.Profile.crossing_at(district.network.crossings, Vector2(72, 0), Vector2.RIGHT)
	_require(not crossing.is_empty(), "Missing ramp to the Aster Link frontage")
	if crossing.is_empty():
		return
	var at: Vector2 = crossing.at
	var distance := float(crossing.half_width) + 1.2
	var start := Vector3(at.x, 2.1, at.y - distance)
	var end := Vector3(at.x, 2.1, at.y + distance)
	var player := district.explorer
	player.reveal(start, end)
	root.push_input(_key(KEY_F))
	Input.parse_input_event(_key(KEY_W))
	Input.flush_buffered_events()
	for i in ceili(2.0 * distance / District.Explorer.WALK_SPEED * Engine.physics_ticks_per_second) + 5:
		await physics_frame
	Input.parse_input_event(_key(KEY_W, false))
	Input.flush_buffered_events()
	_require(not player.flying and player.is_on_floor() and player.position.z >= end.z - .40,
			"Could not walk from the street onto the opposite sidewalk at the fitted kerb ramp")
