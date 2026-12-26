extends SceneTree

const Ground := preload("res://tools/city_editor/ground.gd")
const Terrain := preload("res://scripts/terrain/terrain.gd")
const TerrainMesh := preload("res://scripts/terrain/terrain_mesh.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
var checks := 0
var errors: Array[String] = []


class CountedTerrain extends Terrain:
	var samples := 0

	func sample(point: Vector2, before := -1, grade: RoadGrade = roads) -> float:
		samples += 1
		return super.sample(point, before, grade)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _hit(x: float, z: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 100, z), Vector3(x, -100, z), 1)
	return root.world_3d.direct_space_state.intersect_ray(ray)


func _settle() -> void:
	await physics_frame
	await physics_frame


func _run() -> void:
	var layout := Layout.new()
	var ground := Ground.new()
	root.add_child(ground)
	var lift := {"op": "raise", "points": [[4, 6], [70, 6]], "radius": 4, "strength": 3}
	var lower := {"op": "lower", "points": [[24, 6]], "radius": 3, "strength": 5}
	var blur := {"op": "smooth", "points": [[24, 6]], "radius": 6, "strength": 1}
	var pad := {"op": "flatten", "center": [10, 4], "size": [4, 9], "yaw": PI / 2, "height": 2.7}
	var fit := {"op": "roads", "enabled": true, "feather": 5}
	for row: Dictionary in [lift, lower, blur, pad, fit]:
		_check(Terrain.validate(row), "Valid %s operation" % row.op)
	for row: Dictionary in [{}, {"op": "paint"}, {"op": "smooth", "points": [], "radius": 2, "strength": 1},
			{"op": "wall", "points": [[0, 0], [0, 0]], "height": 3, "material": "stone"},
			{"op": "rock", "points": [[0, 0], [0, INF]], "height": 4}, {"op": "roads", "enabled": 1},
			{"op": "flatten", "center": [0, 0], "size": [2, 0], "height": 2}]:
		_check(not Terrain.validate(row), "Reject malformed terrain %s" % row)
	ground.refresh(layout, [], [lift])
	_check(ground.height_at(32, 6) == 3 and ground.height_at(32, 12) == 0, "Swept brush joins sparse samples")
	var first: Node3D = ground._tiles[Vector2i.ZERO]
	var extended := lift.duplicate(true)
	extended.points.append([94, 21])
	ground.refresh(layout, [], [extended])
	_check(is_instance_valid(first) and first == ground._tiles[Vector2i.ZERO], "Stroke extension keeps distant mesh and shape")
	var distant := {"op": "raise", "points": [[400, 22]], "radius": 4, "strength": 2}
	ground.refresh(layout, [], [distant, extended])
	ground.refresh(layout, [], [extended])
	_check(is_instance_valid(first) and first == ground._tiles[Vector2i.ZERO], "Removing a distant row does not invalidate this tile")
	ground.refresh(layout, [], [lift, lower])
	await _settle()
	for x: float in [23.9, 24.0, 24.4, 55.8]:
		var hit := _hit(x, 6.7)
		_check(not hit.is_empty() and hit.collider.has_meta("editor_ground") and
				absf(hit.position.y - ground.height_at(x, 6.7) - Ground.LEVEL) < .003, "Matching visible and physical surface at x=%s" % x)
	_check(ground.height_at(24, 6) == -2, "Excavation goes below the old infinite plane")
	ground.refresh(layout, [], [lift, lower, blur, pad])
	_check(ground.height_at(24, 6) > -2 and ground.height_at(24, 6) < 3, "Smoothing blends neighbouring samples across tiles")
	_check(is_equal_approx(ground.height_at(14, 4), 2.7), "Rotated building pad")
	for kind: String in Terrain.EDGES:
		var edge := {"op": kind, "points": [[1, 0], [20, 0]], "height": 4, "width": 4}
		var field := Terrain.new(layout, [edge])
		_check(Terrain.validate(edge) and field.height_at(8, -2) == 0 and field.height_at(8, 6) == 4
				and field.height_at(8, 20) == 0, "One-sided terrace and runout for %s" % kind)
	await _road_cases(layout, ground, fit)
	await _blocks(layout, ground)
	_shared_samples()
	_batches()
	_distant_terrain()
	await _bake(layout, ground, [lift, lower, blur, pad])
	ground.free()
	print("CITY_TERRAIN_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _road_cases(layout: Layout, ground: Ground, fit: Dictionary) -> void:
	var hill := {"op": "raise", "points": [[-5, 0], [36, 0]], "strength": 12, "radius": 24}
	layout.add_piece("street_bus_bay", Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)))
	ground.refresh(layout, [], [hill, fit])
	_check(ground.height_at(24, 12) == 2 and ground.height_at(24, -12) > 3, "Right-hand bus bay and narrow opposite verge")
	layout.pieces[0].pose.origin.z = 50
	layout.rebuild_ports()
	ground.refresh(layout, [], [hill, fit])
	_check(ground.height_at(23, 0) == 12 and ground.height_at(23, 50) == 2, "Moving the road moves its grading")
	layout.pieces.clear()
	layout.rebuild_ports()
	ground.refresh(layout, [], [hill])
	_check(ground.height_at(23, 50) == 0, "Removing the road leaves no stale grade")
	layout.add_piece("drawn", Transform3D.IDENTITY, {"profile": "mountain", "a": [12, 0], "b": [24, 0], "end": [36, 3, 0]})
	ground.refresh(layout, [], [hill])
	_check(absf(ground.height_at(18, 5) - 1.5) < .03, "Fit interpolates the rising road profile to the outer shoulder")
	ground.refresh(layout, [], [hill, {"op": "roads", "enabled": false}])
	_check(ground.height_at(18, 0) == 12, "Grading switch restores original sculpt")
	layout.pieces.clear()
	layout.add_piece("viaduct_yard", Transform3D.IDENTITY)
	var field := Terrain.new(layout, [hill])
	_check(field.height_at(20, 4) == 0 and field.height_at(20, -3) < 1, "Do not fill up to an elevated deck")
	layout.pieces.clear()
	layout.add_piece("canal_bridge", Transform3D.IDENTITY)
	ground.refresh(layout, [], [hill])
	await _settle()
	_check(_hit(15, 0).is_empty() and absf(ground.height_at(15, 9.4)) < .01, "Clip the canal bed and keep the lower promenade open")
	layout.pieces.clear()
	layout.add_piece("street_tunnel_portal", Transform3D.IDENTITY)
	ground.refresh(layout, [], [hill])
	await _settle()
	_check(_hit(24, 1).is_empty() and not _hit(24, 10).is_empty(), "Portal opening cuts the reshaped terrain")
	layout.pieces.clear()
	layout.rebuild_ports()
	var bay: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(0, -1.05, 152))]
	ground.refresh(layout, bay, [hill])
	await _settle()
	_check(_hit(3, 5).is_empty() and not _hit(3, -5).is_empty(), "Sculpted terrain respects the harbour polygon")
	ground.refresh(layout)
	await _settle()
	_check(ground._tiles.is_empty() and _hit(3, 5).collider == ground._body, "Empty plans restore the original flat ground")


func _blocks(layout: Layout, ground: Ground) -> void:
	# Cross zero and both sides of the grouping threshold. Include a cut in
	# a multi-tile block so the following tiles need nonstandard index bases.
	var plateau := {"op": "flatten", "center": [0, 0], "size": [400, 400], "height": 3, "feather": 8}
	layout.add_piece("street_tunnel_portal", Transform3D.IDENTITY)
	ground.refresh(layout, [], [plateau])
	await _settle()
	var tiles := ground._tiles
	_check(tiles[Vector2i(-1, -1)] == tiles[Vector2i(-2, -1)] and
			tiles[Vector2i(-1, -1)] != tiles[Vector2i(0, -1)], "Group negative tile coordinates by floor")
	_check(_hit(24, 0).is_empty(), "Keep the tunnel opening in grouped terrain")
	for x in [-96.1, -95.9, -.1, .1, 23.8, 24.2, 95.9, 96.1]:
		_check(absf(_hit(x, 35).get("position", Vector3.INF).y - Ground.LEVEL - 3.0) < .003,
				"Grouped terrain collision at %s" % x)
	var far: Node3D = tiles[Vector2i(-1, -1)]
	var lift := {"op": "raise", "points": [[96, 55]], "radius": 4, "strength": 2}
	ground.refresh(layout, [], [plateau, lift])
	await _settle()
	_check(is_instance_valid(far) and tiles[Vector2i(-1, -1)] == far and
			absf(_hit(96, 55).position.y - Ground.LEVEL - 5.0) < .003, "Refresh only affected blocks")
	layout.pieces.clear()
	layout.rebuild_ports()
	ground.refresh(layout, [], [lift])
	await _settle()
	_check(not is_instance_valid(far) and absf(_hit(-28, 35).position.y - Ground.LEVEL) < .003 and
			absf(_hit(96, 55).position.y - Ground.LEVEL - 2.0) < .003, "Release grouped bodies on shrinking the plan")
	ground.refresh(layout)


func _shared_samples() -> void:
	var field := CountedTerrain.new(null, [
		{"op": "flatten", "center": [-48, -48], "size": [120, 120], "height": 2},
		{"op": "raise", "points": [[-92, -90], [-1, -6]], "radius": 17, "strength": 6}])
	var block := TerrainMesh.Block.new(Vector2i(-4, -4))
	for z in [3, 0, 2, 1]:
		for x in [2, 3, 1, 0]:
			block.keys.append(block.origin + Vector2i(x, z))
	TerrainMesh._fill(block, field, field.roads, {})
	_check(field.samples == TerrainMesh.GRID_SIDE * TerrainMesh.GRID_SIDE, "Sample a shared halo once per block")
	var faces := PackedVector3Array()
	var normals := PackedVector3Array()
	for key in block.keys:
		var single := TerrainMesh.Block.new(block.origin)
		single.keys.append(key)
		TerrainMesh._fill(single, field, field.roads, {})
		faces.append_array(single.faces)
		normals.append_array(single.normals)
	_check(block.faces == faces and block.normals == normals, "Independent tiles agree on every face and normal")


func _batches() -> void:
	const POOL := "threading/worker_pool/max_threads"
	var rows := []
	for i in TerrainMesh.BATCH_SIZE + 3:
		rows.append({"op": "raise", "points": [[i * 48 + 12, 12]], "radius": 2, "strength": 1})
	var field := Terrain.new(null, rows)
	var keys := field.active.duplicate()
	var serial := TerrainMesh.new()
	var a := Node3D.new()
	var limit: Variant = ProjectSettings.get_setting(POOL, -1)
	ProjectSettings.set_setting(POOL, 1)
	_check(TerrainMesh._workers() == 1 and serial.rebuild(a, field, keys, {}, null), "Limited pool builds directly")
	ProjectSettings.set_setting(POOL, limit)
	var tiled := TerrainMesh.new()
	var b := Node3D.new()
	_check(tiled.rebuild(b, field, keys, {}, null) and serial.tiles.keys() == tiled.tiles.keys(),
			"Install the final partial batch in order")
	for key in keys:
		var x := serial.tiles[key].get_node("GroundCollision/Surface").shape as ConcavePolygonShape3D
		var y := tiled.tiles[key].get_node("GroundCollision/Surface").shape as ConcavePolygonShape3D
		_check(x.get_faces() == y.get_faces(), "Identical serial and batched collision at %s" % key)
	var first: Vector2i = keys.keys()[0]
	var last: Vector2i = keys.keys()[-1]
	var preserved: Node3D = tiled.tiles[last]
	field.active.erase(first)
	_check(tiled.rebuild(b, field, {first: true}, {}, null) and not tiled.tiles.has(first)
			and tiled.tiles[last] == preserved, "An empty block retires only its previous body")
	field.active[first] = true
	_check(tiled.rebuild(b, field, keys, {}, null) and tiled.tiles.size() == keys.size(),
			"An addition in the first batch changes the footprint")
	a.free()
	b.free()
	var flat := Terrain.new()
	flat.active.merge(keys)
	var nested := PackedInt32Array([0, 1])
	var task := WorkerThreadPool.add_task(func() -> void:
		nested[0] = TerrainMesh._workers()
		nested[1] = int(TerrainMesh.new().rebuild(null, flat, keys, {}, null)))
	WorkerThreadPool.wait_for_task_completion(task)
	_check(nested == PackedInt32Array([1, 0]), "A nested flat rebuild finishes without starting another worker group")


func _distant_terrain() -> void:
	const SIDE := Terrain.TILE
	const ROW := SIDE + 1
	var indices := TerrainMesh._distant[0]
	var border := {}
	var valid := true
	var area := 0.0
	for i in range(0, indices.size(), 3):
		var tri := PackedVector2Array()
		for j in 3:
			var a := indices[i + j]
			var b := indices[i + (j + 1) % 3]
			tri.append(Vector2(a % ROW, a / ROW))
			if not border.erase(Vector2i(b, a)):
				valid = valid and not border.has(Vector2i(a, b))
				border[Vector2i(a, b)] = true
		var cross := (tri[1] - tri[0]).cross(tri[2] - tri[0])
		valid = valid and cross > 0
		area += cross * .5
	_check(valid and area == SIDE * SIDE and indices.size() < TerrainMesh._patterns[0].size() / 3,
			"Distant triangles cover the tile once with consistent winding")
	for edge: Vector2i in border:
		var a := Vector2i(edge.x % ROW, edge.x / ROW)
		var b := Vector2i(edge.y % ROW, edge.y / ROW)
		valid = valid and a.distance_squared_to(b) == 1 and (
				(a.x == b.x and a.x in [0, SIDE]) or (a.y == b.y and a.y in [0, SIDE]))
	_check(valid and border.size() == 4 * SIDE, "All metre edges remain on the perimeter, none inside")

	# Four adjacent tiles. Only the first overlaps a road, the third has
	# a sharp crest at the midpoint of a diagonal in the reduced grid.
	var layout := Layout.new()
	layout.add_piece("avenue_straight_32", Transform3D(Basis.IDENTITY, Vector3(-29, 4, 12)))
	var field := Terrain.new(layout, [
		{"op": "flatten", "center": [48, 12], "size": [96, 24], "height": 4, "feather": 0},
		{"op": "raise", "points": [[59, 11]], "radius": 1, "strength": 4},
		{"op": "roads", "enabled": true, "feather": 48}])
	var block := TerrainMesh.Block.new(Vector2i.ZERO)
	for x in 4:
		block.keys.append(Vector2i(x, 0))
	TerrainMesh._fill(block, field, field.roads, {})
	var expected := PackedInt32Array()
	for i in 4:
		expected.append_array(TerrainMesh._patterns[i] if i in [0, 2] else TerrainMesh._distant[i])
	_check(block.distant == expected, "Keep road grades and steep crests in a mixed terrain block")
	var node := TerrainMesh._build(block, StandardMaterial3D.new())
	var lods: Array = node.mesh.get("_surfaces")[0].get("lods", [])
	_check(lods.size() == 2 and lods[0] == TerrainMesh.LOD_ERROR and lods[1].size() == 2 * expected.size(),
			"One native LOD index buffer uses the original vertices")
	var shape := node.get_node("GroundCollision/Surface").shape as ConcavePolygonShape3D
	_check(node.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] == block.indices and shape.get_faces() == block.faces,
			"Full detail indices and original collision faces survive LOD creation")
	node.free()
	var opening := PackedVector2Array([Vector2(29, 2), Vector2(32, 2), Vector2(32, 6), Vector2(29, 6)])
	var cut := TerrainMesh.Block.new(Vector2i.ZERO)
	cut.keys = block.keys
	TerrainMesh._fill(cut, field, field.roads, TerrainMesh.local_cuts(field.active, [opening]))
	_check(cut.distant.is_empty() and cut.indices != block.indices, "Keep clipped terrain intact at all ranges")


func _bake(layout: Layout, ground: Ground, rows: Array) -> void:
	var district := Node3D.new()
	Ground.export_terrain(district, layout, [], rows)
	var packed := PackedScene.new()
	_check(packed.pack(district) == OK, "Pack static terrain")
	district.free()
	var exported := packed.instantiate()
	root.add_child(exported)
	ground._body.collision_layer = 0
	await _settle()
	var hit := _hit(14, 4)
	_check(exported.has_node("Terrain") and exported.get_node("Terrain").get_script() == null
			and not hit.is_empty() and absf(hit.position.y - (2.7 + Ground.LEVEL)) < .01, "Static geometry survives scene packing with collision")
	exported.free()
