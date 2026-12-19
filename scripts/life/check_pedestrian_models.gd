extends SceneTree

const Crowd := preload("res://scripts/life/pedestrians.gd")
const LOOK := preload("res://scripts/life/garment.gdshader")

var problems := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var ground := StaticBody3D.new()
	stage.add_child(ground)
	var slab := BoxShape3D.new()
	slab.size = Vector3(180, 1, 50)
	var support := CollisionShape3D.new()
	support.shape = slab
	support.position = Vector3(70, -.5, 0)
	ground.add_child(support)
	var crowd := Crowd.new()
	var player := CharacterBody3D.new()
	stage.add_child(player)
	stage.add_child(crowd)
	var routes: Array[Dictionary] = []
	for index in 3:
		var curve := Curve3D.new()
		curve.add_point(Vector3(index*70, 0, -18))
		curve.add_point(Vector3(index*70, 0, 18))
		routes.append({"curve": curve, "length": curve.get_baked_length(), "count": 6, "workwear": index == 2})
	var report := crowd.setup(routes, player)
	crowd.set_physics_process(false)
	await physics_frame
	await physics_frame
	crowd._time = 1.82
	crowd._draw_people(1.0 / 30.0)
	var walker: Crowd.Walker
	for candidate in crowd._nearby:
		if not candidate.idle and (walker == null or candidate.eye_distance_sq < walker.eye_distance_sq):
			walker = candidate
	if walker == null:
		push_error("No moving pedestrian on the walking path")
		quit(1)
		return
	var close: MultiMeshInstance3D = crowd.get_node("Look" + str(walker.look))
	var distant: MultiMeshInstance3D = crowd.get_node("FarLook" + str(walker.look))
	var hair: MultiMeshInstance3D = crowd.get_node("Hair" + str(walker.haircut))
	_expect(close.material_override.shader == LOOK and not close.material_override.get_shader_parameter("distant"),
		"The near batch must use the articulated garment material")
	_expect(bool(distant.material_override.get_shader_parameter("distant")), "Missing distant gait material")
	var count_near := close.multimesh.mesh.get_faces().size() / 3
	var count_far := distant.multimesh.mesh.get_faces().size() / 3
	_expect(count_near > 3 * count_far and count_far > 0, "Both body LOD meshes must be present")
	_expect(close.multimesh.visible_instance_count > 0 and hair.multimesh.visible_instance_count > 0,
		"The nearby walker needs both a body and a haircut in the model batches")
	var pose_row := crowd._nearby.find(walker)
	var first_pose := _joint_rotation(crowd, pose_row, 7)
	var start := walker.at
	crowd._time += 0.21
	crowd._draw_people(1.0 / 30.0)
	var second_pose := _joint_rotation(crowd, crowd._nearby.find(walker), 7)
	_expect(start.distance_to(walker.at) > 0.10 and first_pose.angle_to(second_pose) > 0.04,
		"Travel must advance both the route position and the actual thigh joint")
	var counts := []
	for xz: Vector2 in [Vector2(0,0), Vector2(70,0), Vector2(140,0)]:
		player.global_position = Vector3(xz.x, .3, xz.y)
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
	_check_batch_bounds(stage, player)
	for problem in problems:
		push_error(problem)
	print("PEDESTRIAN_MODEL_CHECK ", JSON.stringify({"passed": problems.is_empty(), "walkers": crowd._people.size(),
		"routes": report.routes, "body_triangles": [count_near, count_far],
		"thigh_rotation_degrees": rad_to_deg(first_pose.angle_to(second_pose)), "nearby_on_three_paths": counts}))
	quit(0 if problems.is_empty() else 1)


func _check_batch_bounds(stage: Node3D, player: CharacterBody3D) -> void:
	var group := Crowd.new()
	stage.add_child(group)
	group.setup_controlled(1, player)
	for feet: Vector3 in [Vector3.ZERO, Vector3(0, 170, -2450), Vector3(-3500, 0, -2800), Vector3(6400, 0, 4900)]:
		for distance: float in [7.0, 50.0]:
			var eye := feet + Vector3(0, 1.3, distance)
			group.begin_walkers(.016)
			group.draw_walker(0, feet, Vector3.BACK, .4, 1., distance * distance)
			group.finish_walkers(eye, .016)
			var visible := 0
			for batch: MultiMeshInstance3D in group.get_children():
				var mesh := batch.multimesh
				if not mesh.visible_instance_count:
					continue
				visible += 1
				# The headless driver cannot read back instance transforms.
				_expect(mesh.custom_aabb.encloses(AABB(feet - Vector3.ONE * 2.5, Vector3.ONE * 5.0))
						and mesh.custom_aabb.size.length() < 50.0, "Keep moving batches local at %s" % feet)
			_expect(visible >= 2, "Submit both clothing and hair after a camera cut")
	group.free()


func _joint_rotation(crowd: Crowd, row: int, joint: int) -> Quaternion:
	var q := crowd._batches._poses.get_pixel(joint * 2, row)
	_expect(absf(Vector4(q.r,q.g,q.b,q.a).length() - 1.0) < .001, "Skinning rotation must be normalized")
	return Quaternion(q.r,q.g,q.b,q.a)


func _check_passing(crowd: Crowd) -> void:
	# Advance a pair of opposed walkers and measure their drawn centres.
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
