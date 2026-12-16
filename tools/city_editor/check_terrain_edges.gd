extends SceneTree

const Edges := preload("res://scripts/terrain/terrain_edges.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const Terrain := preload("res://scripts/terrain/terrain.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Light := preload("res://scripts/world/coastal_lighting.gd")
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	if "--capture" in OS.get_cmdline_user_args():
		_capture.call_deferred()
	else:
		_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _grade(x: float, z: float) -> float:
	return 1.5 + x * .13 + z * .047


func _cast(a: Vector3, b: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(a, b, 1)
	return root.world_3d.direct_space_state.intersect_ray(ray).get("position", Vector3.INF)


func _down(x: float, z: float) -> float:
	return _cast(Vector3(x, 90, z), Vector3(x, -10, z)).y


func _settle() -> void:
	await physics_frame
	await physics_frame


func _run() -> void:
	var layout := Layout.new()
	_continuations(layout)
	var rows: Array = []
	for id: String in ["concrete", "stone", "brick", "rock", "embankment"]:
		var x := rows.size() * 22.0
		var row := {"op": id, "points": [[x, 0], [x + 12, 0]], "height": 3.0, "width": 6.0}
		if id not in Terrain.EDGES:
			row.op = "wall"
			row.material = id
		rows.append(row)
		await _profile(row, id, x)
	await _corners(layout)
	await _export(layout, rows)
	print("TERRAIN_EDGES_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _profile(row: Dictionary, id: String, x: float) -> void:
	var edge := Edges.build(row, _grade) as MeshInstance3D
	root.add_child(edge)
	await _settle()
	var wall: bool = row.op == "wall"
	var crest := 2.0 if wall else 7.5
	var mid := x + 5.2
	var name := "Terrain · " + id
	_check(edge.mesh.surface_get_material(0).resource_name == name, "Surface for " + id)
	_check(edge.get_aabb().size.is_finite() and edge.get_aabb().size.z >= crest, "Bounds of " + id)
	var y := _down(mid, crest - .2)
	_check(absf(y - (_grade(mid, crest - .2) + 3.02)) < .004, "Sloping shoulder of " + id)
	_check(is_inf(_down(mid, -.25)), "Low side stays clear for " + id)
	if wall:
		var hit := _cast(Vector3(mid, _grade(mid, 0) + 1, -1), Vector3(mid, _grade(mid, 0) + 1, 1))
		_check(hit.z >= -.005 and hit.z <= .06, "Smooth face collision for " + id)
	else:
		var lift := _down(mid, 3.0) - _grade(mid, 3.0)
		_check(absf(lift - 1.52) < .02 if id == "embankment" else lift > 1.53 and lift < 3.2,
				"Mid-slope profile of " + id)
	for last in [false, true]:
		var d := .28 if wall else 5.7
		var end_x := x + 12 if last else x
		var center := Vector3(end_x, _grade(end_x, d) + 1.3, d)
		var out := Vector3.RIGHT if last else Vector3.LEFT
		if wall:
			_check(_cast(center + out, center - out).distance_to(center) < .005, "Closed end %s of %s" % [last, id])
		else:
			var px := end_x + out.x * .75
			var fall := _down(px, 6.5) - _grade(px, 6.5)
			_check(absf(fall - 1.46) < .005 and is_inf(_down(end_x + out.x * 1.55, 6.5)), "End taper of " + id)
	edge.free()


func _continuations(layout: Layout) -> void:
	var a := {"op": "wall", "points": [[0, 0], [8, 0]], "height": 3.0}
	var b := {"op": "wall", "points": [[8, 0], [17, 0]], "height": 3.0}
	var field := Terrain.new(layout, [a, b])
	_check(is_equal_approx(field.height_at(8, 3), 3.0) and field.height_at(8, 3, 1) == 0,
			"Joined walls share one shoulder and datum")
	b.points = [[0, 3], [8, 3]]
	field = Terrain.new(layout, [a, b])
	_check(is_equal_approx(field.height_at(4, 5), 6.0), "Parallel terraces stack")
	field = Terrain.new(layout, [
		{"op": "rock", "points": [[4.5, 1], [7, 1], [9, 0]], "height": 4.1, "width": 3.7},
		{"op": "embankment", "points": [[10.75, -.4], [14.5, -1.2]], "height": 2.4, "width": 4.5},
	])
	_check(field.height_at(12, 6) <= 4.11, "Adjacent sloping shoulders blend at converging ends")


func _corners(layout: Layout) -> void:
	for direction: int in [-1, 1]:
		var row := {"op": "wall", "points": [[0, 0], [12, 0], [12, 12 * direction]], "height": 4.0, "width": 5.0}
		var ground := Ground.new()
		root.add_child(ground)
		ground.refresh(layout, [], [row])
		await _settle()
		_check(is_equal_approx(ground.height_at(12 - direction * 3, 3), 4.0), "Continuous terrace on turn %d" % direction)
		_check(absf(_down(12 - direction * .8, .8) - (4.02 + Ground.LEVEL)) < .003, "Cap on turn %d" % direction)
		_check(ground.height_at(-2, 3) == 0.0, "End runout on turn %d" % direction)
		ground.free()
	for kind: String in Terrain.EDGES:
		for h: float in [.25, 40.0]:
			var row := {"op": kind, "height": h, "width": 1.0, "points": [[0, 0], [4, 0], [4, 1], [1, 1], [0, 0]]}
			var edge := Edges.build(row, _grade) as MeshInstance3D
			_check(edge.get_aabb().size.is_finite() and edge.get_aabb().size.y >= h,
					"Closed short corners at %s m for %s" % [h, kind])
			edge.free()


func _export(layout: Layout, rows: Array) -> void:
	var district := Node3D.new()
	Ground.export_terrain(district, layout, [], rows)
	var scene := PackedScene.new()
	_check(scene.pack(district) == OK, "Pack all profiles")
	district.free()
	var loaded := scene.instantiate()
	root.add_child(loaded)
	await _settle()
	for i in rows.size():
		var edge := loaded.get_node("Terrain/TerrainEdge_%03d" % (i + 1)) as MeshInstance3D
		_check(edge.get_script() == null and edge.has_node("GroundCollision/Surface"), "Static edge %d" % i)
		var d := 1.2 if rows[i].op == "wall" else 6.5
		_check(absf(_down(i * 22 + 4.75, d) - (3.02 + Ground.LEVEL)) < .004, "Baked surface %d" % i)
	loaded.free()


func _capture() -> void:
	var ground := Ground.new()
	root.add_child(ground)
	ground.material.set_shader_parameter("show_grid", false)
	ground.refresh(Layout.new(), [], [
		{"op": "wall", "points": [[-16, 0], [-13, 1], [-11, 1]], "height": 2.8, "width": 4},
		{"op": "wall", "material": "stone", "points": [[-9, 1], [-5, 1]], "height": 2.8},
		{"op": "wall", "material": "brick", "points": [[-3, 1], [1, 1]], "height": 2.8},
		{"op": "rock", "points": [[4, 1], [7, .1], [10, 1]], "height": 4.1, "width": 5.2},
		{"op": "embankment", "points": [[14, 1], [19, 1]], "height": 2.8, "width": 5.5},
	])
	var camera := Camera3D.new()
	camera.fov = 49
	root.add_child(camera)
	camera.look_at_from_position(Vector3(5, 12, -25), Vector3(1.7, 1.3, 2.5))
	camera.current = true
	root.add_child(Light.new())
	for i in 12:
		await RenderingServer.frame_post_draw
	var file := "res://.godot/terrain-edges-%s.png" % RenderingServer.get_current_rendering_method()
	var result := root.get_texture().get_image().save_png(file)
	print("TERRAIN_EDGES_CAPTURE ", file, " ", error_string(result))
	quit(0 if result == OK else 1)
