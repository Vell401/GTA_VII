extends SceneTree
# Run with Godot --headless --path . --script res://scripts/districts/check_lomas_penthouse.gd.
const City := preload("res://scenes/luma_bay.tscn")
const District := preload("res://scripts/districts/luxury_district.gd")
const SIZE := 0.4

func _initialize() -> void:
	_walk.call_deferred()

func _walk() -> void:
	var city := City.instantiate() as Node3D
	root.add_child(city)
	await physics_frame
	await physics_frame
	var space := city.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.80
	capsule.radius = 0.36
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	var route: Array[Vector3] = [Vector3(-12,0,20.72), Vector3(0,0.12,17.1),
		Vector3(0,0.12,14.2), Vector3(-13.1,0.12,14.2), Vector3(-13.1,0.12,7.6)]
	for level in 2:
		var y := 0.12+level*3.6
		route.append_array([Vector3(-13.1,y+1.80,0), Vector3(-13.1,y+1.80,-1.03),
			Vector3(-10.65,y+1.80,-1.03), Vector3(-10.65,y+1.80,0),
			Vector3(-10.65,y+3.60,7.6), Vector3(-10.65,y+3.60,8.78)])
		if level == 0:
			route.append_array([Vector3(-13.1,y+3.60,8.78),Vector3(-13.1,y+3.60,7.6)])
	route.append_array([Vector3(-6.0,7.32,8.78), Vector3(-2.8,7.32,6.35),
		Vector3(-2.8,7.32,2.1), Vector3(2.2,7.32,0.0), Vector3(5.2,7.32,-3.1)])
	var probes := 0
	var max_step := 0.0
	var previous_floor := INF
	var issues := PackedStringArray()
	for i in range(1,route.size()):
		var a := District.penthouse_position(route[i-1])
		var b := District.penthouse_position(route[i])
		var count := ceili(a.distance_to(b)/SIZE)
		for j in count:
			var sample := a.lerp(b,float(j+1)/count)
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(sample+Vector3.UP*0.52,sample-Vector3.UP*0.65))
			if ground.is_empty():
				issues.append("Missing floor at " + str(sample))
				continue
			var floor_point: Vector3 = ground.position
			if is_finite(previous_floor):
				max_step = maxf(absf(floor_point.y-previous_floor),max_step)
			previous_floor = floor_point.y
			query.transform.origin = floor_point+Vector3.UP*1.04
			if not space.intersect_shape(query,1).is_empty():
				issues.append("Blocked capsule at " + str(sample))
			probes += 1
	print("LOMAS_PENTHOUSE_CHECK ", JSON.stringify({"probes":probes, "max_step_m":max_step,"errors":issues}))
	quit(1 if not issues.is_empty() or max_step>0.26 else 0)
