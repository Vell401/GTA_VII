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
		for node: MultiMeshInstance3D in crowd.get_children():
			var title := String(node.name).trim_prefix("Mid")
			if title.begins_with("Look"):
				body_count += node.multimesh.visible_instance_count
				if String(node.name).begins_with("Mid") and int(title.trim_prefix("Look")) in Crowd.Cast.RESIDENTS:
					hair_count += node.multimesh.visible_instance_count
			if title.begins_with("Hair"):
				hair_count += node.multimesh.visible_instance_count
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
	_check_detail_budget(stage)
	_check_distribution(stage)
	_check_stride()
	var crossing := _crossing_triangles(stage)
	_check_wardrobe(stage)
	await _check_glance(stage)
	await _check_catchup(stage, player)
	await _check_foot_support(stage)
	for problem in problems:
		push_error(problem)
	print("PEDESTRIAN_MODEL_CHECK ", JSON.stringify({"passed": problems.is_empty(), "walkers": crowd._people.size(),
		"routes": report.routes, "body_triangles": [count_near, count_far], "crossing_triangles": crossing,
		"thigh_rotation_degrees": rad_to_deg(first_pose.angle_to(second_pose)), "nearby_on_three_paths": counts}))
	quit(0 if problems.is_empty() else 1)


## Two rigs can use the same appearance. A new haircut or satchel must
## reach the current rig without leaving an instance on the previous one.
func _check_wardrobe(stage: Node3D) -> void:
	var person := Crowd.Walker.new()
	var other := Crowd.Walker.new()
	other.look = 1
	other.haircut = 1
	var owners: Array[Node3D] = []
	var rigs: Array[Crowd.Cast] = []
	for i in 2:
		var owner := Node3D.new()
		stage.add_child(owner)
		var rig := Crowd.Cast.new()
		rig.setup(owner, [person, other])
		owners.append(owner)
		rigs.append(rig)
	for i in 4:
		var target := i % 2
		person.look = target
		person.haircut = 1 - target
		person.bag = 1 + target
		person.workwear = i == 2
		for rig in rigs:
			rig.begin()
		rigs[target].draw(person, Transform3D.IDENTITY, .8, 1.0, false, i != 3)
		for index in rigs.size():
			rigs[index].finish()
			for batch: MultiMeshInstance3D in owners[index].get_children():
				var shown := batch.name == "FarLook%d" % person.look or batch.name == "FarHair%d" % person.haircut
				if i < 2 and batch.name == "FarCarry%d" % person.bag:
					shown = true
				_expect(batch.multimesh.visible_instance_count == int(index == target and shown),
						"Current wardrobe in rig %d, batch %s" % [index, batch.name])
	for owner in owners:
		owner.free()


func _check_detail_budget(stage: Node3D) -> void:
	var group := Crowd.new()
	stage.add_child(group)
	group.setup_controlled(8, null)
	for pass_id in 3:
		group.begin_walkers(.016)
		var count := 8 if pass_id == 0 else 1
		for i in count:
			# Closest walkers arrive last. Keep the last one's high LOD at
			# seven metres, then check it releases outside the exit margin.
			var d := (5.0 - i * .5) if pass_id == 0 else (7.0 if pass_id == 1 else 8.5)
			group.draw_walker(i if pass_id == 0 else 7, Vector3(0, 0, d), Vector3.FORWARD, .3, 1., d*d)
		group.finish_walkers(Vector3.ZERO, .016)
		for person in group._nearby:
			_expect(person.close_up == (person.index >= 4 and pass_id < 2), "Closest four with LOD hysteresis")
			if pass_id == 0:
				var sample := group._batches._poses.get_pixel(Crowd.Cast.FACE, person.index)
				var gaze := Vector2(sample.r, sample.g)
				_expect(gaze.is_equal_approx(person.eyes) and (gaze != Vector2.ZERO) == person.close_up,
						"Only portrait rows receive eye motion")
		var active := {}
		for batch: MultiMeshInstance3D in group.get_children():
			var title := String(batch.name).rstrip("0123456789")
			active[title] = active.get(title, 0) + batch.multimesh.visible_instance_count
			if title == "MidLook" and int(String(batch.name).trim_prefix(title)) in Crowd.Cast.RESIDENTS:
				active["MidHair"] = active.get("MidHair",0) + batch.multimesh.visible_instance_count
		var close_count: int = [4, 1, 0][pass_id]
		_expect(active.get("Look", 0) == close_count and active.get("Hair", 0) == close_count
				and active.get("MidLook", 0) == count-close_count and active.get("MidHair", 0) == count-close_count,
				"No duplicate body or hair across detail tiers")
	group.free()
	var catalog := Crowd.Cast.CAST.instantiate()
	for i in Crowd.Cast.Look.size():
		var hair: int = Crowd.Cast.DEFAULT_CUTS[i]
		var tiers := [""]
		if i < Crowd.Cast.Look.BAY or i > Crowd.Cast.Look.GARAGE:
			tiers.append_array(["Mid", "Far"])
		var budget := 28000 if i >= Crowd.Cast.Look.LEA and i <= Crowd.Cast.Look.GARAGE else 21000
		for prefix: String in tiers:
			var triangles := 0
			var combined := not prefix.is_empty() and i in Crowd.Cast.RESIDENTS
			var keys := ["Look%d" % i]
			if not combined:
				keys.append("Hair%d" % hair)
			for key: String in keys:
				var mesh := (catalog.get_node(prefix + key) as MeshInstance3D).mesh
				_expect(mesh.get_surface_count() == 1, "One surface for " + prefix + key)
				if combined:
					_check_combined_cut(mesh,prefix + key)
				if key.begins_with("Look") and prefix.is_empty() and i != Crowd.Cast.Look.MARKET:
					_check_eyelids(mesh, key)
				if key.begins_with("Hair") and prefix.is_empty():
					var format := (mesh as ArrayMesh).surface_get_format(0)
					_expect((format & Mesh.ARRAY_FORMAT_TANGENT) != 0,
							"Close hair needs a strand direction: " + key)
				triangles += mesh.get_faces().size() / 3
			_expect(triangles > 0 and triangles <= budget, "Triangle budget %sLook%d (%d)" % [prefix,i,triangles])
			var cap := 9500 if prefix == "" else 2500
			if i in Crowd.Cast.RESIDENTS:
				cap = 5500 if prefix == "" else 1600
			budget = mini(triangles - 1, cap)
	catalog.free()


func _check_combined_cut(mesh: Mesh, key: String) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var rig: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var crown := 0
	for i in points.size():
		if points[i].y > 1.71 and floori(rig[i].x*16.) == 2:
			crown += 1
	_expect(crown >= 3, "Missing hair or hat geometry in "+key)


## A larger, repeatable population exercises rare roles without making
## every block of the city load every haircut. Actor keys survive edits.
func _check_distribution(stage: Node3D) -> void:
	var crowd := Crowd.new()
	stage.add_child(crowd)
	var keys := PackedInt64Array()
	for i in 512:
		keys.append(39447+i)
	crowd.setup_controlled(keys.size(),null,517,keys)
	var designs := {}
	var shapes := {}
	var people := {}
	for person in crowd._people:
		designs[person.look] = true
		shapes[person.head_shape] = true
		var fingerprint := [person.look,person.haircut,person.head_shape,person.skin_detail,person.skin,
				person.hair,person.iris,person.top,person.lower,person.scale,person.width,person.bag]
		people[keys[person.index]] = fingerprint
	_expect(designs.size() == 3+Crowd.STREET_CUTS.size(),"All ordinary and specialist street cuts occur")
	_expect(shapes.size() == 6,"All six head shapes appear in the city")
	for id in Crowd.STREET_CUTS:
		_expect(designs.has(id),"Missing street cut %d"%id)
	var sample := PackedInt64Array()
	for i in 40:
		sample.append(keys[511-i*8])
	var other := Crowd.new()
	stage.add_child(other)
	other.setup_controlled(sample.size(),null,517,sample)
	for person in other._people:
		var fingerprint := [person.look,person.haircut,person.head_shape,person.skin_detail,person.skin,
				person.hair,person.iris,person.top,person.lower,person.scale,person.width,person.bag]
		_expect(people[sample[person.index]] == fingerprint,"Reordered actor changed appearance")
	crowd.free()
	other.free()


## Check the imported UV2, including any quantization applied by Godot.
## Both margins of each eye must follow the head throughout a blink.
func _check_eyelids(mesh: Mesh, key: String) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var material: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var rig: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var rows := [0, 0]
	var aperture := [0, 0, 0]
	for i in points.size():
		var slot := floori(material[i].x * 32.)
		if slot in [1, 21, 29] and points[i].y > 1.484 and points[i].y < 1.543 and points[i].z < -.08:
			var band := 0 if slot == 1 else (1 if slot == 21 else 2)
			var fraction := fposmod(rig[i].y * 16.,1.)
			if fraction < .04:
				aperture[band] |= 1
			elif fraction > .96:
				aperture[band] |= 2
			else:
				aperture[band] |= 4
		if slot != 3 or points[i].y < 1.5:
			continue
		var packed := rig[i] * 16.
		var row := (fposmod(packed.x, 1.) - .02) / .96
		if floori(packed.x) != 2 or floori(packed.y) != 2 or row < -.01 or row > 1.01:
			_expect(false, "Eye vertex outside head binding or lid range in " + key)
			return
		var side := int(points[i].x > 0.)
		if row < .01:
			rows[side] |= 1
		elif row > .99:
			rows[side] |= 2
		elif absf(row - .5) < .01:
			rows[side] |= 4
	_expect(rows == [7, 7], "Both eyes need a lower edge, a centre and an upper edge in " + key)
	_expect(aperture == [7,7,7], "Lip rolls and the mouth interior must follow both edges in " + key)


## Match the concept sheet's sample. Cycle all twelve original combinations
## twice nearby and three times in the distance. Count submitted meshes,
## excluding props, contact shadows and any additional lighting passes.
func _crossing_triangles(stage: Node3D) -> int:
	var group := Crowd.new()
	stage.add_child(group)
	group.set_physics_process(false)
	for i in 60:
		var person := Crowd.Walker.new()
		person.index = i
		person.look = i % 3
		person.haircut = i % 4
		person.scale = 1.
		person.width = 1.
		group._people.append(person)
	group._batches.setup(group, group._people)
	group.begin_walkers(.016)
	for i in 60:
		var d := 2. + i if i < 24 else 36. + i - 24.
		group.draw_walker(i, Vector3(0, 0, d), Vector3.FORWARD, .5, 1., d*d)
	group.finish_walkers(Vector3.ZERO, .016)
	var result := 0
	for node: MultiMeshInstance3D in group.get_children():
		if "Look" in node.name or "Hair" in node.name:
			result += node.multimesh.visible_instance_count * (node.multimesh.mesh.get_faces().size() / 3)
	var cast := Crowd.Cast.CAST.instantiate()
	for id in ["Look8", "Hair9", "Look6", "Hair7"]:
		var item := cast.get_node(id) as MeshInstance3D
		result += item.mesh.get_faces().size() / 3
	_expect(result > 0 and result <= 240675, "Crossing with 60 walkers, main character and Lea")
	cast.free()
	group.free()
	return result


func _check_stride() -> void:
	const EPS := .0001
	for phase: float in [0., Crowd.STANCE]:
		var before := Crowd._footfall(fposmod(phase-EPS,1.))
		var here := Crowd._footfall(phase)
		var after := Crowd._footfall(phase+EPS)
		_expect(((here-before)-(after-here)).length()/EPS < .02 and
				absf((after.x-before.x)/(2.*EPS)-Crowd.STRIDE) < .01,
				"Match stance velocity at heel strike and toe-off")


func _check_catchup(stage: Node3D, player: CharacterBody3D) -> void:
	var small := Crowd.new()
	var large := Crowd.new()
	for crowd: Crowd in [small, large]:
		stage.add_child(crowd)
		crowd.setup_controlled(128 if crowd == large else 3, player)
	await physics_frame
	for i in 4:
		for crowd: Crowd in [small, large]:
			crowd.begin_walkers(1.0 / 30.0)
			for j in 3:
				var at := Vector3(i, 0, [4, 25, 82][j])
				crowd.draw_walker(j, at, Vector3.FORWARD, .21 * i, 1.4, at.length_squared())
			crowd.finish_walkers(Vector3.ZERO, 1.0 / 30.0)
		_expect(_joint_rotation(small, 0, 6) == _joint_rotation(large, 0, 6),
				"Close hand remains available during every physics tick")
	if not large.is_physics_interpolated_and_enabled():
		_expect(large._pending and large._pending.far.size() == 1 and large._pending.rows.size() == 1,
				"Keep only the final distant draw and ordinary mid-distance pose")
	large._time += 1.0 / 60.0  # Editor clock can advance before the next submission.
	await process_frame
	var far := large._batches.distant.body[large._people[2].look]
	_expect(not large._pending and far.used == 1 and far.anchors.position == Vector3(3, 0, 82)
			and _joint_rotation(small, 1, 7) == _joint_rotation(large, 1, 7)
			and _joint_rotation(small, 1, 1) == _joint_rotation(large, 1, 1),
			"Draw the latest positions and exact poses at the submitted time")
	await physics_frame
	for i in 2:
		large.begin_walkers(.016)
		large.draw_walker(2, Vector3(i, 0, 85), Vector3.FORWARD, .3, 1.0, 7300.)
		large.finish_walkers(Vector3.ZERO, .016)
	stage.remove_child(large)
	_expect(not large._pending and not process_frame.is_connected(large._publish)
			and far.anchors.position == Vector3(1, 0, 85), "No queued upload while detached")
	stage.add_child(large)
	large.begin_walkers(.016)
	large.draw_walker(2, Vector3(5, 0, 85), Vector3.FORWARD, .3, 1.0, 7300.)
	large.finish_walkers(Vector3.ZERO, .016)
	await process_frame
	_expect(far.anchors.position == Vector3(5, 0, 85), "Reattaching cannot replay the previous frame")
	small.free()
	large.free()


func _check_glance(stage: Node3D) -> void:
	var player := CharacterBody3D.new()
	var group := Crowd.new()
	stage.add_child(player)
	stage.add_child(group)
	group.position = Vector3(30, 0, 0)
	group.rotation.y = .8
	group.setup_controlled(2, player)
	player.global_position = group.to_global(Vector3(1.25, 0, 0))
	for person in group._people:
		person.phase = 0.
	var wall := StaticBody3D.new()
	var obstacle := CollisionShape3D.new()
	obstacle.shape = BoxShape3D.new()
	wall.add_child(obstacle)
	stage.add_child(wall)
	wall.position = group.to_global(Vector3(.63,1.58,1.05))
	await physics_frame
	for dt: float in [0., .55, .10, .22, .55]:
		group.begin_walkers(dt)
		for i in 2:
			group.draw_walker(i, Vector3(0,0,2.1+.2*i), Vector3.FORWARD, 0., 1.2, 9.)
		# The camera and player are on opposite sides of the walker.
		group.finish_walkers(Vector3(-2,1.65,0), dt)
		var turn := (_joint_rotation(group,0,2)*Vector3.FORWARD).x
		if dt == 0.:
			_expect(group._glancing == null, "No glances through a wall")
			wall.free()
			await physics_frame
		elif dt == .10:
			_expect(group._people[0].eyes.x > .15 and absf(turn)<.08, "Eyes lead toward player")
			player.global_position = group.to_global(Vector3(-1.25,0,0))
		elif dt == .22:
			var other := (_joint_rotation(group,1,2)*Vector3.FORWARD).x
			_expect(turn > .21 and absf(other)<.08, "One head turns without tracking the camera")
		elif group._time > 1.:
			_expect(absf(turn)<.08, "Look ahead again")
	group.free()
	player.free()


func _check_foot_support(stage: Node3D) -> void:
	var explorer := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1, .2, 1)
	explorer.add_child(shape)
	explorer.position = Vector3(12, .18, 0)
	stage.add_child(explorer)
	var crowd := Crowd.new()
	stage.add_child(crowd)
	crowd.setup_controlled(1, explorer)
	await physics_frame
	var space := stage.get_world_3d().direct_space_state
	var sole := Vector3(12, 0, 0)
	for player in [explorer, null, explorer]:
		crowd.explorer = player
		crowd.begin_walkers(.016)
		crowd.draw_walker(0, sole, Vector3.FORWARD, .3, 1.0, 2.0)
		crowd.finish_walkers(sole, .016)
		var fresh := PhysicsRayQueryParameters3D.create(sole + Vector3.UP * .44, sole + Vector3.DOWN * .52)
		if player:
			fresh.exclude = [explorer.get_rid()]
		var original := space.intersect_ray(fresh)
		var support := crowd._support(space, sole)
		_expect(not original.is_empty() and not support.is_empty() and support.position == original.position
				and support.normal == original.normal and (support.collider == explorer) == (player == null),
				"Foot support follows the current explorer exclusion after a change of player")
	for distance: float in [12., 14.5, 17.]:
		crowd.begin_walkers(.016)
		crowd.draw_walker(0, sole, Vector3.FORWARD, .3, 1.0, distance*distance)
		crowd.finish_walkers(sole + Vector3.BACK*distance, .016)
		var contacts := crowd._batches._contact.mesh.visible_instance_count
		_expect(contacts == (2 if distance < Crowd.SOLE_EXIT else 0), "Fade and release sole cards")
	crowd.free()
	explorer.free()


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
