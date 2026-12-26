extends RefCounted

const DEFAULT_CANDIDATE_LIMIT := 14400
const GRID_CELL_LIMIT := 24000
const GRID_EDGE_TEST_LIMIT := 240000
const DENSE_AREA_LIMIT := 1400.0
const DENSE_GRID_LIMIT := 216000
const DENSE_EXTENT_LIMIT := 72.0
const TILE_METRES := 6.0
const TILE_CANDIDATES := 2400.0
# A 3D MultiMesh transform uses three rows of four floats, then RGBA custom data.
const INSTANCE_STRIDE := 16


## Small lawns keep their metre grid. Large or elongated lawns sample only the triangles.
static func scatter(patch: MeshInstance3D, row: Dictionary, mesh: Mesh, density: float,
		radius: float, salt: int, mask: Callable = Callable(),
		candidate_limit: int = DEFAULT_CANDIDATE_LIMIT) -> MultiMeshInstance3D:
	var pose: Transform3D = row.get("pose", patch.transform)
	var field := LawnField.new(row, pose, radius, mesh, salt, mask)
	var buffer := field.sample(density, maxi(0, candidate_limit))
	return _batch(patch, mesh, buffer, field.count)


## Each species on each plot owns its seed sequence and buffers. Create
## meshes and nodes on the main thread, even when loading a whole district.
class Cover:
	var patch: MeshInstance3D
	var label: String
	var mesh: Mesh
	var field: LawnField
	var density: float
	var limit: int
	var detail_range: float
	var buffers: Array[PackedFloat32Array]

	func _init(target: MeshInstance3D, name: String, row: Dictionary, model: Mesh, rate: float,
			radius: float, salt: int, mask: Callable, candidate_limit: int, distance: float, trim_radius := 0.0) -> void:
		patch = target
		label = name
		mesh = model
		field = LawnField.new(row, row.get("pose", patch.transform), radius, mesh, salt, mask, trim_radius)
		density = rate
		limit = maxi(0, candidate_limit)
		detail_range = distance


## Sampling only touches the field's own data. Keep all scene and rendering
## operations in attach(), on the main thread.
static func sample(cover: Cover) -> void:
	cover.buffers = _sample_cover(cover.field, cover.density, cover.limit)


static func grow(covers: Array[Cover]) -> void:
	var work := func(i: int) -> void:
		sample(covers[i])
	if covers.size() >= 8:
		var group := WorkerThreadPool.add_group_task(work, covers.size(), 6)
		WorkerThreadPool.wait_for_group_task_completion(group)
	else:
		for i in covers.size():
			work.call(i)
	attach(covers)


static func attach(covers: Array[Cover]) -> void:
	for cover in covers:
		for i in cover.buffers.size():
			var buffer := cover.buffers[i]
			var batch := _batch(cover.patch, cover.mesh, buffer, buffer.size() / INSTANCE_STRIDE)
			batch.name = cover.label if i == 0 else "%s_%02d" % [cover.label, i]
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Stop submitting the batch after its nearest edge passes the shader fade.
			var bounds := cover.field._pose * batch.multimesh.get_aabb()
			batch.visibility_range_end = cover.detail_range + .5 * bounds.size.length()


## Keep full density on a city-block lawn, with independently culled batches.
## Small approved plots keep a single original batch. Huge plots remain capped.
static func _sample_cover(field: LawnField, density: float, limit: int) -> Array[PackedFloat32Array]:
	var buffers: Array[PackedFloat32Array] = []
	var gap := 1.0 / sqrt(maxf(density, .01))
	var grid := field.grid_for(gap)
	if field.use_tiles(density, grid, limit):
		var span := maxi(1, roundi(maxf(TILE_METRES, sqrt(TILE_CANDIDATES / density)) / gap))
		var left := floori(grid.position.x / float(span)) * span
		var top := floori(grid.position.y / float(span)) * span
		for x in range(left, grid.end.x, span):
			for z in range(top, grid.end.y, span):
				var tile := Rect2i(x, z, span, span).intersection(grid)
				var buffer := field.sample_tile(tile, gap)
				if field.count == 0:
					continue
				buffers.append(buffer)
		if buffers.is_empty():
			buffers.append(PackedFloat32Array())
	else:
		buffers.append(field.sample(density, limit))
	return buffers


static func _batch(patch: MeshInstance3D, mesh: Mesh, buffer: PackedFloat32Array,
		count: int) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	if count > 0:
		multimesh.buffer = buffer
	var instances := MultiMeshInstance3D.new()
	instances.name = "PlantClusters"
	instances.multimesh = multimesh
	instances.set_meta(&"lawn_vegetation", true)
	patch.add_child(instances, true)
	return instances


class Face:
	var a: Vector3
	var ab: Vector3
	var ac: Vector3
	var projected_a: Vector2
	var projected_ab: Vector2
	var projected_ac: Vector2
	var projected_bounds: Rect2
	var determinant: float
	var normal: Vector3
	var projected_area: float
	var area_end: float

	func _init(start: Vector3, b: Vector3, c: Vector3, area_start: float) -> void:
		a = start
		ab = b - a
		ac = c - a
		projected_a = Vector2(a.x, a.z)
		projected_ab = Vector2(ab.x, ab.z)
		projected_ac = Vector2(ac.x, ac.z)
		projected_bounds = Rect2(projected_a, Vector2.ZERO).expand(Vector2(b.x, b.z)).expand(Vector2(c.x, c.z))
		projected_bounds = projected_bounds.grow(.0002)
		determinant = projected_ab.cross(projected_ac)
		normal = ac.cross(ab).normalized()
		if normal.y < 0.0:
			normal = -normal
		projected_area = absf(determinant) * .5
		area_end = area_start + projected_area

	func height_at(at: Vector2) -> float:
		var delta := at - projected_a
		var v := delta.cross(projected_ac) / determinant
		var w := projected_ab.cross(delta) / determinant
		if v < -.00001 or w < -.00001 or v + w > 1.00001:
			return INF
		return a.y + v * ab.y + w * ac.y


class LawnField:
	var count := 0
	var _footprint := PackedVector2Array()
	var _edges: Array[Rect2] = []
	var _faces: Array[Face] = []
	var _box := Rect2()
	var _area := 0.0
	var _pose: Transform3D
	var _radius: float
	var _trim_radius: float
	var _height: float
	var _mask: Callable
	var _wear: RefCounted
	var _salt: int
	var _seed_offset: Vector2i
	var _rng := RandomNumberGenerator.new()
	var _buffer := PackedFloat32Array()

	func _init(row: Dictionary, pose: Transform3D, radius: float, mesh: Mesh,
			salt: int, mask: Callable, trim_radius: float = 0.0) -> void:
		_pose = pose
		_radius = radius
		_trim_radius = trim_radius
		var bounds := mesh.get_aabb()
		_height = maxf(absf(bounds.position.y), absf(bounds.end.y))
		_mask = mask
		_wear = row.get("wear")
		_salt = salt
		_seed_offset = Vector2i(roundi(pose.origin.x * 17), roundi(pose.origin.z * 17))
		var ring: PackedVector3Array = row.ring
		var indices: PackedInt32Array = row.indices
		if ring.size() < 3 or indices.size() < 3:
			return
		_box = Rect2(Vector2(ring[0].x, ring[0].z), Vector2.ZERO)
		for p in ring:
			var flat := Vector2(p.x, p.z)
			_footprint.append(flat)
			_box = _box.expand(flat)
		var pad := (maxf(radius, trim_radius) + _height) * 1.18 + .00003
		for i in _footprint.size():
			var edge := Rect2(_footprint[i - 1], Vector2.ZERO).expand(_footprint[i])
			_edges.append(edge.grow(pad))
		for i in range(0, indices.size(), 3):
			var face := Face.new(ring[indices[i]], ring[indices[i + 1]], ring[indices[i + 2]], _area)
			if face.projected_area > .0000005:
				_faces.append(face)
				_area = face.area_end

	func grid_for(gap: float) -> Rect2i:
		var start := Vector2i(floori(_box.position.x / gap), floori(_box.position.y / gap))
		var finish := Vector2i(ceili(_box.end.x / gap), ceili(_box.end.y / gap))
		return Rect2i(start, finish - start)

	func use_tiles(density: float, grid: Rect2i, legacy_limit: int) -> bool:
		var requested := _area * density
		return (legacy_limit > 0 and requested > legacy_limit and _area <= DENSE_AREA_LIMIT
				and maxf(_box.size.x, _box.size.y) <= DENSE_EXTENT_LIMIT
				and grid.size.x * grid.size.y <= DENSE_GRID_LIMIT)

	func sample_tile(tile: Rect2i, gap: float) -> PackedFloat32Array:
		var area := Rect2(Vector2(tile.position) * gap, Vector2(tile.size) * gap)
		var faces: Array[Face] = []
		for face in _faces:
			if area.intersects(face.projected_bounds):
				faces.append(face)
		count = 0
		_buffer = PackedFloat32Array()
		if not faces.is_empty():
			_buffer.resize(tile.get_area() * INSTANCE_STRIDE)
			_sample_grid(tile, gap, faces, false)
			_buffer.resize(count * INSTANCE_STRIDE)
		return _buffer

	func sample(density: float, limit: int) -> PackedFloat32Array:
		count = 0
		var requested := _area * density
		if requested <= 0.0 or limit == 0:
			return PackedFloat32Array()
		var gap := 1.0 / sqrt(maxf(density, .01))
		var grid := grid_for(gap)
		var grid_cells := grid.size.x * grid.size.y
		if (requested <= limit and grid_cells <= GRID_CELL_LIMIT
				and grid_cells * _footprint.size() <= GRID_EDGE_TEST_LIMIT):
			_buffer.resize(grid_cells * INSTANCE_STRIDE)
			_sample_grid(grid, gap, _faces, true)
			if count <= limit:
				_buffer.resize(count * INSTANCE_STRIDE)
				return _buffer
		# The grid might exceed the cap on a boundary where rounding includes extra cells.
		var candidates := ceili(minf(requested, float(limit)))
		count = 0
		_buffer.resize(candidates * INSTANCE_STRIDE)
		_sample_triangles(candidates)
		_buffer.resize(count * INSTANCE_STRIDE)
		return _buffer

	func _sample_grid(grid: Rect2i, gap: float, faces: Array[Face], match_original: bool) -> void:
		for ix in range(grid.position.x, grid.end.x):
			for iz in range(grid.position.y, grid.end.y):
				var seed_key := Vector3i(ix + _seed_offset.x, iz + _seed_offset.y, _salt)
				_rng.seed = hash(seed_key)
				var at := (Vector2(ix, iz) + Vector2(_rng.randf_range(.04, .96), _rng.randf_range(.04, .96))) * gap
				var factor := _rng.randf_range(.82, 1.18)
				if match_original and not Geometry2D.is_point_in_polygon(at, _footprint):
					continue
				for face in faces:
					if not match_original and not face.projected_bounds.has_point(at):
						continue
					var height := face.height_at(at)
					if is_finite(height):
						_emit(at, height, face.normal, factor, seed_key)
						break

	func _sample_triangles(candidates: int) -> void:
		# One point per equal area interval. A low-discrepancy sequence spreads the
		# points across the interior even where most of the patch lies in one triangle.
		var step_area := _area / float(candidates)
		var index := 0
		var face := _faces[0]
		for i in candidates:
			var seed_key := Vector3i(i + _seed_offset.x, _seed_offset.y, _salt ^ 0x6da409)
			_rng.seed = hash(seed_key)
			var area_sample := (float(i) + _rng.randf()) * step_area
			while area_sample >= face.area_end and index < _faces.size() - 1:
				index += 1
				face = _faces[index]
			var jitter := .40 / sqrt(maxf(1.0, face.projected_area / step_area))
			var u := fposmod((i + .5) * .754877666 + (_rng.randf() - .5) * jitter, 1.0)
			var v := fposmod((i + .5) * .569840296 + (_rng.randf() - .5) * jitter, 1.0)
			var across := sqrt(u)
			var point := face.a + face.ab * (across * (1.0 - v)) + face.ac * (across * v)
			_emit(Vector2(point.x, point.z), point.y, face.normal, _rng.randf_range(.82, 1.18), seed_key)

	func _emit(at: Vector2, height: float, normal: Vector3, factor: float, seed_key: Vector3i) -> void:
		# Tilting foliage with the ground can give its vertical extent a horizontal projection.
		var slope := sqrt(maxf(0.0, 1.0 - normal.y * normal.y))
		var lean := _height * slope
		var required := (_radius + lean) * factor
		var query_radius := (maxf(_radius, _trim_radius) + lean) * factor + .00001
		var edge_squared := _edge_distance_squared(at, query_radius * query_radius)
		if edge_squared < required * required:
			return
		var worn := 0.0
		if _wear != null:
			var exposure := float(_wear.call(&"sample_local", at))
			if exposure >= .8:
				return
			worn = smoothstep(.08, .8, exposure)
			var weed_sample := hash(Vector3i(seed_key.x, seed_key.y, seed_key.z ^ 0x14e4a5)) & 0x00ffffff
			if float(weed_sample) / 16777216.0 < worn:
				return
		var origin := Vector3(at.x, height + .0007, at.y)
		if _mask.is_valid():
			var world := _pose * origin
			if _rng.randf() >= clampf(float(_mask.call(Vector2(world.x, world.z))), 0.0, 1.0):
				return
		var aligned := Basis(Quaternion(Vector3.UP, normal))
		var turn := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		var basis := aligned * turn.scaled(Vector3(factor, factor * lerpf(1.0, .34, worn), factor))
		if _trim_radius > 0.0:
			var crown := (_trim_radius + lean) * basis.x.length()
			if edge_squared < crown * crown:
				basis = basis.scaled(Vector3.ONE * (sqrt(edge_squared) / crown))
		_write(basis, origin, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))

	func _edge_distance_squared(at: Vector2, limit: float) -> float:
		var nearest := limit
		for i in _edges.size():
			if _edges[i].has_point(at):
				var near := Geometry2D.get_closest_point_to_segment(at, _footprint[i - 1], _footprint[i])
				nearest = minf(nearest, near.distance_squared_to(at))
		return nearest

	func _write(basis: Basis, origin: Vector3, custom: Color) -> void:
		var offset := count * INSTANCE_STRIDE
		_buffer[offset] = basis.x.x
		_buffer[offset + 1] = basis.y.x
		_buffer[offset + 2] = basis.z.x
		_buffer[offset + 3] = origin.x
		_buffer[offset + 4] = basis.x.y
		_buffer[offset + 5] = basis.y.y
		_buffer[offset + 6] = basis.z.y
		_buffer[offset + 7] = origin.y
		_buffer[offset + 8] = basis.x.z
		_buffer[offset + 9] = basis.y.z
		_buffer[offset + 10] = basis.z.z
		_buffer[offset + 11] = origin.z
		_buffer[offset + 12] = custom.r
		_buffer[offset + 13] = custom.g
		_buffer[offset + 14] = custom.b
		_buffer[offset + 15] = custom.a
		count += 1
