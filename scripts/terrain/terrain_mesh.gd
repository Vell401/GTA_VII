extends RefCounted

const Terrain := preload("res://scripts/terrain/terrain.gd")
const Cut := preload("res://scripts/roads/portal_ground.gd")
const SIDE := Terrain.TILE
const STRIDE := SIDE + 3
const GROUP_SIDE := 4
const GRID_SIDE := GROUP_SIDE * SIDE + 3
const GROUP_THRESHOLD := 256
const WORKERS := 6
const BATCH_SIZE := WORKERS * 8
const VERTICES_PER_TILE := (SIDE + 1) * (SIDE + 1)
# At the widest in-game FOV (76°) and 800 px tall, 2 m projects
# to one pixel just beyond 1 km. Higher resolutions retain more detail.
const LOD_ERROR := 2.0
const MAX_SAG := .9
static var _patterns := _grid_patterns()
static var _distant := _distant_patterns()

# Keep a tile key per occupied footprint even when several share one body.
var tiles := {}
var _span := 1


class Block:
	var origin: Vector2i
	var keys: Array[Vector2i] = []
	var filled: Array[Vector2i] = []
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var distant := PackedInt32Array()
	var faces := PackedVector3Array()

	func _init(key: Vector2i) -> void:
		origin = key


func _origin(key: Vector2i) -> Vector2i:
	return Vector2i((Vector2(key) / _span).floor()) * _span


## Copy each block once into the play world. The mesh and collision shape
## are immutable. Bodies, transforms and the editor's grid are world-local.
func copy_from(source: RefCounted, parent: Node3D, material: Material) -> void:
	_span = source._span
	var copies := {}
	for key: Vector2i in source.tiles:
		var block: MeshInstance3D = source.tiles[key]
		if not copies.has(block):
			var copy := block.duplicate(0) as MeshInstance3D
			copy.material_override = material
			parent.add_child(copy)
			copies[block] = copy
		tiles[key] = copies[block]


static func _workers() -> int:
	# A worker running a nested export must never wait on its own pool.
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return 1
	var limit := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	return clampi(OS.get_processor_count() if limit < 0 else limit, 1, WORKERS)


func rebuild(parent: Node3D, field: Terrain, dirty: Dictionary, clips: Dictionary, material: Material) -> bool:
	if dirty.is_empty():
		return false
	var span := GROUP_SIDE if field.active.size() >= GROUP_THRESHOLD else 1
	var changed := {}
	if span != _span:
		_span = span
		dirty = field.active.duplicate()
		dirty.merge(tiles)
	for key: Vector2i in dirty:
		var origin := _origin(key)
		if not changed.has(origin):
			changed[origin] = Block.new(origin)
	for key: Vector2i in field.active:
		var block: Block = changed.get(_origin(key))
		if block:
			block.keys.append(key)

	var removed := {}
	var old := {}
	for key: Vector2i in tiles.keys():
		if changed.has(_origin(key)):
			old[tiles[key]] = true
			removed[key] = true
			tiles.erase(key)
	for node: MeshInstance3D in old:
		node.free()

	var blocks := changed.values()
	changed.clear()
	# Blur strokes use a shared recursive history cache.
	var workers := _workers() if blocks.size() >= 16 and field._smooth_areas.is_empty() else 1
	if workers == 1:
		for block: Block in blocks:
			_fill(block, field, field.roads, clips)
		return _install(blocks, parent, material, removed) or not removed.is_empty()

	# Workers fill one batch while the main thread builds the previous
	# batch's meshes and physics bodies. Preserve the document's tile order.
	var batches: Array[Array] = []
	for first in range(0, blocks.size(), BATCH_SIZE):
		batches.append(blocks.slice(first, first + BATCH_SIZE))
	blocks.clear()
	var ready := []
	var added := false
	for batch in batches:
		var work := func(i: int) -> void:
			var grade := Terrain.RoadGrade.new(SIDE, field.active)
			grade.feather = field.roads.feather
			_fill(batch[i], field, grade, clips)
		var group := WorkerThreadPool.add_group_task(work, batch.size(), mini(batch.size(), workers))
		if _install(ready, parent, material, removed):
			added = true
		ready.clear()
		WorkerThreadPool.wait_for_group_task_completion(group)
		ready = batch
	return _install(ready, parent, material, removed) or added or not removed.is_empty()


func _install(blocks: Array, parent: Node3D, material: Material, removed: Dictionary) -> bool:
	var added := false
	for block: Block in blocks:
		if block.filled.is_empty():
			continue
		var node := _build(block, material)
		parent.add_child(node)
		for key in block.filled:
			tiles[key] = node
			if not removed.erase(key):
				added = true
	return added


static func _fill(block: Block, field: Terrain, grade: Terrain.RoadGrade, clips: Dictionary) -> void:
	if block.keys.is_empty():
		return
	var indices := PackedInt32Array()
	var distant := PackedInt32Array()
	var clipped := false
	# Adjacent tiles share the edge and both halo rows. Keep full precision
	# for the flat test before converting heights to the float32 lattice.
	var shared := PackedFloat64Array()
	shared.resize(GRID_SIDE * GRID_SIDE)
	shared.fill(NAN)
	for key in block.keys:
		clipped = clipped or clips.has(key)
		var offset := (key - block.origin) * SIDE
		var arrays := _tile(field, grade, key, clips.get(key, []), shared, offset.y * GRID_SIDE + offset.x)
		if arrays.is_empty():
			continue
		block.filled.append(key)
		var pose := Transform3D(Basis.IDENTITY, Vector3(offset.x, 0, offset.y))
		var start := block.vertices.size()
		block.vertices.append_array(pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		block.normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		var slot := block.filled.size() - 1
		if not clips.has(key) and start == slot * VERTICES_PER_TILE:
			indices.append_array(_patterns[slot])
			if not clipped:
				var full := _keep_detail(field, key, arrays[Mesh.ARRAY_VERTEX])
				distant.append_array(_patterns[slot] if full else _distant[slot])
		else:
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				indices.append(start + index)
	block.indices = indices
	# Any portal or shoreline cut can change the layout of subsequent tiles.
	if not clipped and distant.size() < indices.size():
		block.distant = distant
	# Feeding the physics shape directly avoids keeping an additional mesh
	# triangle acceleration structure for the full terrain.
	var faces := PackedVector3Array()
	var vertices := block.vertices
	faces.resize(indices.size())
	for i in indices.size():
		faces[i] = vertices[indices[i]]
	block.faces = faces


static func _grid_patterns() -> Array[PackedInt32Array]:
	var result: Array[PackedInt32Array] = []
	for slot in GROUP_SIDE * GROUP_SIDE:
		var indices := PackedInt32Array()
		for z in SIDE:
			for x in SIDE:
				var a := slot * VERTICES_PER_TILE + z * (SIDE + 1) + x
				indices.append_array(PackedInt32Array([a, a + 1, a + SIDE + 2, a, a + SIDE + 2, a + SIDE + 1]))
		result.append(indices)
	return result


## Fan each 2 m square from an interior corner. Subdivide only edges on
## the tile boundary so adjacent blocks can pick different levels freely.
static func _distant_patterns() -> Array[PackedInt32Array]:
	const ROW := SIDE + 1
	var pattern := PackedInt32Array()
	for z in range(0, SIDE, 2):
		for x in range(0, SIDE, 2):
			var a := z * ROW + x
			var corners := [a, a + 2, a + 2 * ROW + 2, a + 2 * ROW]
			var pole := 1 if x == 0 else 0
			if z == 0:
				pole = 3 - pole
			for side in [1, 2]:
				var b: int = corners[(pole + side) % 4]
				var c: int = corners[(pole + side + 1) % 4]
				var mid := (b + c) / 2
				if mid % ROW in [0, SIDE] or mid / ROW in [0, SIDE]:
					pattern.append_array(PackedInt32Array([corners[pole], b, mid, corners[pole], mid, c]))
				else:
					pattern.append_array(PackedInt32Array([corners[pole], b, c]))
	var result: Array[PackedInt32Array] = []
	for slot in GROUP_SIDE * GROUP_SIDE:
		var indices := PackedInt32Array()
		for index in pattern:
			indices.append(slot * VERTICES_PER_TILE + index)
		result.append(indices)
	return result


static func _keep_detail(field: Terrain, key: Vector2i, vertices: PackedVector3Array) -> bool:
	# Protect the entire graded width, including asymmetric shoulders.
	# The road index also covers the feather, which can extend up to 128 m.
	var center := (Vector2(key) + Vector2.ONE * .5) * SIDE
	for segment: Array in field.roads.by_tile.get(key, []):
		var widths: Vector2 = segment[3].max(segment[4])
		var closest := Geometry2D.get_closest_point_to_segment(center, segment[0], segment[1])
		if center.distance_to(closest) <= SIDE * .708 + Terrain.RoadGrade.MARGIN + maxf(widths.x, widths.y):
			return true
	# Every omitted sample is the midpoint of a retained edge. The first
	# row and column of fans flip the diagonal except at their shared corner.
	for z in range(1, SIDE):
		for x in range(1, SIDE, 1 if z % 2 else 2):
			var i := z * (SIDE + 1) + x
			var offset := 1
			if z % 2:
				offset = SIDE + 1
				if x % 2:
					offset += -1 if (x == 1) != (z == 1) else 1
			if absf(vertices[i - offset].y + vertices[i + offset].y - 2 * vertices[i].y) > 2 * MAX_SAG:
				return true
	return false


static func _tile(field: Terrain, grade: Terrain.RoadGrade, key: Vector2i, cuts: Array,
		shared: PackedFloat64Array, start: int) -> Array:
	var origin := Vector2(key * SIDE)
	# One halo sample in each direction keeps normals continuous across seams.
	var grid := PackedFloat32Array()
	grid.resize(STRIDE * STRIDE)
	var flat := true
	for z in STRIDE:
		var row := start + z * GRID_SIDE
		for x in STRIDE:
			var y := shared[row + x]
			if is_nan(y):
				y = field.sample(origin + Vector2(x - 1, z - 1), -1, grade)
				shared[row + x] = y
			grid[z * STRIDE + x] = y
			if y != 0 and x > 0 and x <= SIDE + 1 and z > 0 and z <= SIDE + 1:
				flat = false
	if flat:
		return []
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for z in SIDE + 1:
		for x in SIDE + 1:
			var i := (z + 1) * STRIDE + x + 1
			vertices.append(Vector3(x, grid[i], z))
			normals.append(Vector3(grid[i - 1] - grid[i + 1], 2.0, grid[i - STRIDE] - grid[i + STRIDE]).normalized())
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _patterns[0]
	if not cuts.is_empty():
		var colors := PackedColorArray()
		colors.resize(vertices.size())
		arrays[Mesh.ARRAY_COLOR] = colors
		Cut.cut_terrain(arrays, origin, cuts)
		arrays[Mesh.ARRAY_COLOR] = null
		if arrays[Mesh.ARRAY_INDEX].is_empty():
			return []
	return arrays


static func _build(block: Block, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = block.vertices
	arrays[Mesh.ARRAY_NORMAL] = block.normals
	arrays[Mesh.ARRAY_INDEX] = block.indices
	var mesh := ArrayMesh.new()
	var lods := {}
	if not block.distant.is_empty():
		lods[LOD_ERROR] = block.distant
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var key := block.origin
	var origin := Vector2(key * SIDE)
	instance.name = "Tile_%d_%d" % [key.x, key.y]
	instance.position = Vector3(origin.x, 0, origin.y)
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	body.set_meta(&"editor_ground", true)
	var collider := CollisionShape3D.new()
	collider.name = "Surface"
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(block.faces)
	collider.shape = shape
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
