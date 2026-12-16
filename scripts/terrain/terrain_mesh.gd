extends RefCounted

const Terrain := preload("res://scripts/terrain/terrain.gd")
const Cut := preload("res://scripts/roads/portal_ground.gd")
const SIDE := Terrain.TILE
const STRIDE := SIDE + 3


static func tile(field: Terrain, key: Vector2i, cuts: Array, material: Material) -> MeshInstance3D:
	var origin := Vector2(key * SIDE)
	# One halo sample in each direction keeps normals continuous across seams.
	var grid := PackedFloat32Array()
	grid.resize(STRIDE * STRIDE)
	var flat := true
	for z in STRIDE:
		for x in STRIDE:
			var y := field.sample(origin + Vector2(x - 1, z - 1))
			grid[z * STRIDE + x] = y
			if y != 0 and x > 0 and x <= SIDE + 1 and z > 0 and z <= SIDE + 1:
				flat = false
	if flat:
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for z in SIDE + 1:
		for x in SIDE + 1:
			var i := (z + 1) * STRIDE + x + 1
			vertices.append(Vector3(x, grid[i], z))
			normals.append(Vector3(grid[i - 1] - grid[i + 1], 2.0, grid[i - STRIDE] - grid[i + STRIDE]).normalized())
			if x < SIDE and z < SIDE:
				var a := z * (SIDE + 1) + x
				indices.append(a)
				indices.append(a + 1)
				indices.append(a + SIDE + 2)
				indices.append(a)
				indices.append(a + SIDE + 2)
				indices.append(a + SIDE + 1)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if not cuts.is_empty():
		var colors := PackedColorArray()
		colors.resize(vertices.size())
		arrays[Mesh.ARRAY_COLOR] = colors
		Cut.cut_terrain(arrays, origin, cuts)
		arrays[Mesh.ARRAY_COLOR] = null
		if arrays[Mesh.ARRAY_INDEX].is_empty():
			return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.name = "Tile_%d_%d" % [key.x, key.y]
	instance.position = Vector3(origin.x, 0, origin.y)
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	body.set_meta(&"editor_ground", true)
	var collider := CollisionShape3D.new()
	collider.name = "Surface"
	collider.shape = mesh.create_trimesh_shape()
	body.add_child(collider)
	instance.add_child(body)
	return instance


static func local_cuts(active: Dictionary, openings: Array) -> Dictionary:
	var result := {}
	if openings.is_empty() or active.is_empty():
		return result
	for ring: PackedVector2Array in openings:
		var bounds := Cut.bounds(ring)
		for key: Vector2i in active:
			if bounds.intersects(Rect2(Vector2(key * SIDE), Vector2.ONE * SIDE)):
				if not result.has(key):
					result[key] = []
				result[key].append({"polygon": ring, "bounds": bounds})
	return result


## Extract large rectangular runs first. The untouched remainder of the 26 km
## construction plane stays a single mesh with a small number of cut-outs.
static func footprints(visible_tiles: Dictionary) -> Array:
	var cuts := []
	var left := visible_tiles.duplicate()
	var keys := left.keys()
	keys.sort()
	for key: Vector2i in keys:
		if not left.has(key): continue
		var width := 1
		while left.has(key + Vector2i(width, 0)):
			width += 1
		var depth := 0
		while true:
			var count := 0
			while count < width and left.has(key + Vector2i(count, depth)):
				count += 1
			if count < width: break
			for x in width:
				left.erase(key + Vector2i(x, depth))
			depth += 1
		var a := Vector2(key * SIDE)
		var b := a + Vector2(width, depth) * SIDE
		cuts.append(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]))
	return cuts
