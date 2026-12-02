extends SceneTree

const City := preload("res://scenes/luma_bay.tscn")
const Terrain := preload("res://scripts/world/terrain.gd")
const Crowd := preload("res://scripts/life/pedestrians.gd")
const LOOK := preload("res://scripts/life/garment.gdshader")

var problems := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var city := City.instantiate()
	root.add_child(city)
	var crowd: Crowd = city._pedestrians
	var player: CharacterBody3D = city._explorer
	player.set_physics_process(false)
	crowd.set_physics_process(false)
	await physics_frame
	await physics_frame
	var probe := Vector3(-140.5, Terrain.surface_at(-140.5, -934.0), -934.0)
	player.global_position = probe
	crowd._time = 1.82
	crowd._draw_people(1.0 / 30.0)
	var walker: Crowd.Walker
	for candidate in crowd._nearby:
		if not candidate.idle and (walker == null or candidate.eye_distance_sq < walker.eye_distance_sq):
			walker = candidate
	if walker == null:
		push_error("No moving pedestrian on the Ocean Line approach")
		quit(1)
		return
	var close: MultiMeshInstance3D = crowd.get_node("Look" + str(walker.look))
	var distant: MultiMeshInstance3D = crowd.get_node("FarLook" + str(walker.look))
	var hair: MultiMeshInstance3D = crowd.get_node("Hair" + str(walker.haircut))
	_expect(close.material_override.shader == LOOK and not close.material_override.get_shader_parameter("distant"),
		"The near city batch must use the articulated garment material")
	_expect(bool(distant.material_override.get_shader_parameter("distant")), "Missing distant gait material")
	var count_near := close.multimesh.mesh.get_faces().size() / 3
	var count_far := distant.multimesh.mesh.get_faces().size() / 3
	_expect(count_near > 3 * count_far and count_far > 0, "Both body LOD meshes must be present")
	_expect(close.multimesh.visible_instance_count > 0 and hair.multimesh.visible_instance_count > 0,
		"The nearby walker needs both a body and a haircut in the real city batches")
	var pose_row := crowd._nearby.find(walker)
	var first_pose := _joint_rotation(crowd, pose_row, 7)
	var start := walker.at
	crowd._time += 0.21
	crowd._draw_people(1.0 / 30.0)
	var second_pose := _joint_rotation(crowd, crowd._nearby.find(walker), 7)
	_expect(start.distance_to(walker.at) > 0.10 and first_pose.angle_to(second_pose) > 0.04,
		"Travel must advance both the route position and the actual thigh joint")
	var counts := []
	for xz: Vector2 in [Vector2(89, -737.5), Vector2(-116.53, -968.63), Vector2(1624, -885)]:
		player.global_position = Vector3(xz.x, Terrain.surface_at(xz.x,xz.y)+.3, xz.y)
		crowd._draw_people(1.0 / 30.0)
		var body_count := 0
		var hair_count := 0
		for i in 4:
			body_count += (crowd.get_node("Look"+str(i)) as MultiMeshInstance3D).multimesh.visible_instance_count
		for i in 5:
			hair_count += (crowd.get_node("Hair"+str(i)) as MultiMeshInstance3D).multimesh.visible_instance_count
		_expect(body_count > 0 and body_count == hair_count and body_count == crowd.near_count(),
			"Hair and clothing must follow the same pedestrian LOD")
		counts.append(body_count)
		if counts.size() == 1:
			_check_passing(crowd)
	_expect((crowd.get_node("Hair4") as MultiMeshInstance3D).multimesh.visible_instance_count > 0,
		"The active harbor crew must have hard hats")
	player.global_position = start + Vector3.UP * 43.0
	crowd._draw_people(1.0 / 30.0)
	_expect(not walker.detailed and distant.multimesh.visible_instance_count > 0, "The same walker must fall back in flight")
	player.global_position = Vector3(5200, 600, 5000)
	crowd._draw_people(1.0 / 30.0)
	for node in crowd.get_children():
		if node is MultiMeshInstance3D:
			_expect(node.multimesh.visible_instance_count == 0, "Offsite crowd geometry must be culled")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-people=") and problems.is_empty():
			await _capture(city,crowd,arg.trim_prefix("--capture-people="))
	for problem in problems:
		push_error(problem)
	print("PEDESTRIAN_MODEL_CHECK ", JSON.stringify({"passed": problems.is_empty(), "walkers": crowd._people.size(),
		"routes": city._stats.pedestrians.routes, "body_triangles": [count_near, count_far],
		"thigh_rotation_degrees": rad_to_deg(first_pose.angle_to(second_pose)), "nearby_at_three_stops": counts}))
	quit(0 if problems.is_empty() else 1)


func _joint_rotation(crowd: Crowd, row: int, joint: int) -> Quaternion:
	var q := crowd._batches._poses.get_pixel(joint * 2, row)
	_expect(absf(Vector4(q.r,q.g,q.b,q.a).length() - 1.0) < .001, "Skinning rotation must be normalized")
	return Quaternion(q.r,q.g,q.b,q.a)


func _check_passing(crowd: Crowd) -> void:
	# A same-direction overtake coincides with an opposing walker on Aster.
	# Measure the drawn centres after the neighbourhood has advanced into the encounter.
	for i in 24:
		crowd._time = 24.18 - (23-i)/30.0
		crowd._draw_people(1.0/30.0)
	for i in crowd._nearby.size():
		var a := crowd._nearby[i]
		if a.eye_distance_sq > 36.0 or a.idle:
			continue
		var p := a.at + a.heading.cross(Vector3.UP) * a.detour
		for j in range(i+1, crowd._nearby.size()):
			var b := crowd._nearby[j]
			if b.eye_distance_sq > 36.0 or b.idle:
				continue
			var q := b.at + b.heading.cross(Vector3.UP) * b.detour
			_expect(p.distance_to(q) > .43, "Nearby walkers must have space to pass one another")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		problems.append(message)


func _capture(city: Node3D, crowd: Crowd, output: String) -> void:
	if DisplayServer.get_name() == "headless":
		problems.append("Rendering display required for pedestrian frames")
		return
	var prepared := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if prepared != OK:
		problems.append("Cannot create pedestrian capture folder " + output)
		return
	var explorer: CharacterBody3D = city._explorer
	city._hud.toggle_hud()
	var views := [
		["ocean-line", Vector3(-140.5, 8.8708, -934.0), Vector3(-137.221, 8.3043, -933.319), 1.82],
		["aster-crossing", Vector3(89.0, 7.5873, -737.5), Vector3(88.634, 7.0707, -740.837), 24.18],
	]
	for i in 3:
		views.append(["ocean-stride-%02d" % (i+1), Vector3(-138.326, 8.8597, -931.004),
			Vector3(-137.196, 8.1443, -933.547), 1.82+0.17*i])
	for view: Array in views:
		explorer.reveal(view[1],view[2])
		city._streamer.warm_at(explorer.camera.global_position)
		for person in crowd._people:
			person.detour = 0.0
		crowd._time = float(view[3]) - 0.8
		crowd.set_physics_process(true)
		for i in 48:
			await physics_frame
		crowd.set_physics_process(false)
		crowd._time = view[3]
		crowd._draw_people(0.0)
		for i in 6:
			await RenderingServer.frame_post_draw
		var phase := "evening" if city._lighting.evening else "day"
		var file := "%s-%s-%s.png" % [view[0], RenderingServer.get_current_rendering_method(), phase]
		var error := root.get_texture().get_image().save_png(output.path_join(file))
		_expect(error == OK, "Cannot save " + file)
		print("PEDESTRIAN_FRAME ",output.path_join(file)," camera=",view[1]," simulation_s=",view[3])
