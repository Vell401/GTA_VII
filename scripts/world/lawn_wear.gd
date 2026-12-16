extends RefCounted

const TILE_METRES := 2.0
const SAMPLES_PER_TILE := 32
const TILE_PIXELS := SAMPLES_PER_TILE + 2
const MAX_TILES := 8192
const MAX_RADIUS_FACTOR := 1.20
const HEIGHT_FEATHER := .26
const HEIGHT_LIMIT := .44


## Host UVs and stroke controls are both in their respective local coordinates.
## Width and elevation tolerance are in world metres.
static func bake(host: Dictionary, trails: Array[Dictionary]) -> Mask:
	if trails.is_empty():
		return null
	var pose: Transform3D = host.pose
	var scale := pose.basis.x.length()
	var inverse := pose.affine_inverse()
	var ring: PackedVector3Array = host.ring
	var indices: PackedInt32Array = host.indices
	var box: AABB = host.bounds
	var bounds := Rect2(_xz(box.position), _xz(box.size))
	var faces: Array[Face] = []
	for i in range(0, indices.size(), 3):
		faces.append(Face.new(ring[indices[i]], ring[indices[i + 1]], ring[indices[i + 2]]))
	var strokes := _strokes_in(trails, inverse, bounds, faces, scale)
	if strokes.is_empty():
		return null
	var tile_size := TILE_METRES / scale
	var candidates: Dictionary[Vector2i, Array] = {}
	while not _bin_strokes(candidates, strokes, bounds, tile_size):
		# Keep texture memory bounded even for a paint layer spanning kilometres.
		tile_size *= 1.5
		candidates.clear()

	var mask := Mask.new(tile_size, ring)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.0
	noise.seed = 15299
	var to_world := Transform2D(_xz(pose.basis.x), _xz(pose.basis.z), _xz(pose.origin))
	for key in candidates:
		var pixels := _raster_tile(key, tile_size, candidates[key], faces, scale, to_world, noise)
		if not pixels.is_empty():
			mask.tiles[key] = pixels
	return null if mask.tiles.is_empty() else mask


static func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _strokes_in(trails: Array[Dictionary], to_host: Transform3D, bounds: Rect2,
		faces: Array[Face], scale: float) -> Array[Stroke]:
	var strokes: Array[Stroke] = []
	var height_limit := HEIGHT_LIMIT / scale
	for trail in trails:
		if trail.id != "worn_path":
			continue
		var radius := float(trail.width) * .5 / scale
		if not is_finite(radius) or radius <= 0.0:
			continue
		var controls: PackedVector3Array = trail.controls
		var relative: Transform3D = to_host * trail.pose
		for i in range(1, controls.size()):
			var start := relative * controls[i - 1]
			var stop := relative * controls[i]
			var from := _xz(start)
			var to := _xz(stop)
			if from.distance_squared_to(to) < .00000001:
				continue
			var brushing := Rect2(from, Vector2.ZERO).expand(to).grow(radius * MAX_RADIUS_FACTOR)
			if not bounds.intersects(brushing, true):
				continue
			for face in faces:
				if not face.bounds.intersects(brushing, true):
					continue
				var start_error := start.y - face.height_at(from)
				var end_error := stop.y - face.height_at(to)
				if minf(start_error, end_error) < height_limit and maxf(start_error, end_error) > -height_limit:
					strokes.append(Stroke.new(start, stop, radius))
					break
	return strokes


## A horizontal sweep along each capsule visits only neighbouring tiles,
## including for a long diagonal with a large enclosing rectangle.
static func _bin_strokes(bins: Dictionary[Vector2i, Array], strokes: Array[Stroke],
		bounds: Rect2, tile_size: float) -> bool:
	var lower := Vector2i((bounds.position / tile_size).floor())
	var upper := Vector2i((bounds.end / tile_size).floor())
	for stroke in strokes:
		var pad := stroke.radius * MAX_RADIUS_FACTOR + 1.3 * tile_size / SAMPLES_PER_TILE
		var from := maxi(lower.y, floori((stroke.start.y - pad) / tile_size))
		var to := mini(upper.y, floori((stroke.end.y + pad) / tile_size))
		for y in range(from, to + 1):
			var x0 := stroke.start.x
			var x1 := stroke.end.x
			if stroke.direction.y > .000001:
				var enter := clampf((y * tile_size - pad - stroke.start.y) / stroke.direction.y, 0.0, 1.0)
				var exit := clampf(((y + 1) * tile_size + pad - stroke.start.y) / stroke.direction.y, 0.0, 1.0)
				x0 += stroke.direction.x * enter
				x1 = stroke.start.x + stroke.direction.x * exit
			var begin := maxi(lower.x, floori((minf(x0, x1) - pad) / tile_size))
			var end := mini(upper.x, floori((maxf(x0, x1) + pad) / tile_size))
			for x in range(begin, end + 1):
				var key := Vector2i(x, y)
				if not bins.has(key):
					if bins.size() >= MAX_TILES:
						return false
					bins[key] = []
				bins[key].append(stroke)
	return true


static func _raster_tile(key: Vector2i, tile_size: float, strokes: Array, faces: Array[Face],
		scale: float, to_world: Transform2D, noise: FastNoiseLite) -> PackedByteArray:
	var step := tile_size / SAMPLES_PER_TILE
	var sample_origin := Vector2(key) * tile_size - Vector2.ONE * (step * .5)
	# Extend edge heights to the bilinear filter's taps, including along
	# a join between two independently painted lawns.
	var border := step * .72
	var sample_bounds := Rect2(sample_origin, Vector2.ONE * (tile_size + step)).grow(border)
	var widest := 0.0
	for stroke: Stroke in strokes:
		widest = maxf(widest, stroke.radius)
	var trace_bounds := sample_bounds.grow(widest * MAX_RADIUS_FACTOR)
	var nearby: Array[Face] = []
	var under_tile := false
	for face in faces:
		if trace_bounds.intersects(face.bounds, true):
			nearby.append(face)
			under_tile = under_tile or sample_bounds.intersects(face.bounds, true)
	if not under_tile:
		return PackedByteArray()
	var pixels := PackedByteArray()
	pixels.resize(TILE_PIXELS * TILE_PIXELS)
	var has_wear := false
	for y in TILE_PIXELS:
		for x in TILE_PIXELS:
			var at := sample_origin + Vector2(x, y) * step
			var wear := _wear_at(at, strokes, nearby, scale, border, to_world, noise)
			var value := roundi(wear * 255.0)
			if value > 0:
				pixels[y * TILE_PIXELS + x] = value
				has_wear = true
	return pixels if has_wear else PackedByteArray()


static func _wear_at(at: Vector2, strokes: Array, faces: Array[Face], scale: float,
		border: float, to_world: Transform2D, noise: FastNoiseLite) -> float:
	var floor: Face
	var edge := 0.0
	var pockets := 0.0
	var usable_noise := false
	var strongest := 0.0
	for stroke: Stroke in strokes:
		var progress := stroke.progress_at(at)
		var center := stroke.start + stroke.direction * progress
		var distance_sq := at.distance_squared_to(center)
		if floor == null:
			var reach := stroke.radius * MAX_RADIUS_FACTOR + border
			if distance_sq >= reach * reach:
				continue
			for face in faces:
				if face.contains(at):
					floor = face
					break
			if floor == null:
				var closest := at
				var closest_sq := border * border
				for face in faces:
					if not face.bounds.grow(border).has_point(at):
						continue
					var on_face := face.nearest_edge(at)
					var gap_sq := at.distance_squared_to(on_face)
					if gap_sq < closest_sq:
						closest_sq = gap_sq
						closest = on_face
						floor = face
				if floor == null:
					return 0.0
				at = closest
				progress = stroke.progress_at(at)
				center = stroke.start + stroke.direction * progress
				distance_sq = at.distance_squared_to(center)
		if distance_sq >= stroke.limit_sq:
			continue
		# Check the terrain under the trace, which can be a different
		# triangle from the shoulder of a path crossing a grade break.
		var under_trace := floor
		if not floor.contains(center):
			for face in faces:
				if face.contains(center):
					under_trace = face
					break
		var height_error := absf(lerpf(stroke.start_height, stroke.end_height, progress)
				- under_trace.height_at(center)) * scale
		if height_error >= HEIGHT_LIMIT:
			continue
		if not usable_noise:
			var world := to_world * at
			var drift := noise.get_noise_2dv(world * 1.47 + Vector2(3.71, -9.93))
			var breaks := noise.get_noise_2dv(world * 6.23 + Vector2(-4.37, 1.81))
			edge = .12 * drift + .075 * breaks
			pockets = smoothstep(-.03, .44, .45 * drift + .55 * breaks)
			usable_noise = true
		var reach := sqrt(distance_sq) / stroke.radius - edge
		var strength := 1.0 - smoothstep(.32, 1.0, reach)
		var shoulder := smoothstep(.26, .64, reach)
		strength *= (1.0 - .74 * shoulder * pockets) * (1.0 - smoothstep(HEIGHT_FEATHER, HEIGHT_LIMIT, height_error))
		strongest = maxf(strongest, strength)
		if strongest >= 1.0:
			break
	return strongest


class Stroke:
	var start: Vector2
	var end: Vector2
	var direction: Vector2
	var start_height: float
	var end_height: float
	var inverse_length_sq: float
	var radius: float
	var limit_sq: float

	func _init(a: Vector3, b: Vector3, half_width: float) -> void:
		if a.z > b.z:
			var swap := a
			a = b
			b = swap
		start = Vector2(a.x, a.z)
		end = Vector2(b.x, b.z)
		direction = end - start
		start_height = a.y
		end_height = b.y
		inverse_length_sq = 1.0 / direction.length_squared()
		radius = half_width
		limit_sq = pow(radius * MAX_RADIUS_FACTOR, 2.0)

	func progress_at(at: Vector2) -> float:
		return clampf((at - start).dot(direction) * inverse_length_sq, 0.0, 1.0)


class Face:
	var bounds: Rect2
	var origin: Vector2
	var second: Vector2
	var third: Vector2
	var height: float
	var gradient: Vector2
	var u: Vector2
	var v: Vector2

	func _init(a: Vector3, b: Vector3, c: Vector3) -> void:
		origin = Vector2(a.x, a.z)
		second = Vector2(b.x, b.z)
		third = Vector2(c.x, c.z)
		height = a.y
		var ab := second - origin
		var ac := third - origin
		var det := ab.cross(ac)
		u = Vector2(ac.y, -ac.x) / det
		v = Vector2(-ab.y, ab.x) / det
		gradient = u * (b.y - a.y) + v * (c.y - a.y)
		bounds = Rect2(origin, Vector2.ZERO).expand(second).expand(third)

	func contains(at: Vector2) -> bool:
		var offset := at - origin
		var weight_u := u.dot(offset)
		var weight_v := v.dot(offset)
		return weight_u >= -.0000001 and weight_v >= -.0000001 and weight_u + weight_v <= 1.0000001

	func height_at(at: Vector2) -> float:
		return height + gradient.dot(at - origin)

	func nearest_edge(at: Vector2) -> Vector2:
		var a := Geometry2D.get_closest_point_to_segment(at, origin, second)
		var b := Geometry2D.get_closest_point_to_segment(at, second, third)
		var c := Geometry2D.get_closest_point_to_segment(at, third, origin)
		if at.distance_squared_to(b) < at.distance_squared_to(a):
			a = b
		return c if at.distance_squared_to(c) < at.distance_squared_to(a) else a


class Mask:
	extends RefCounted

	const GRAIN := preload("res://assets/surfaces/sand_albedo.jpg")

	var tiles: Dictionary[Vector2i, PackedByteArray] = {}
	var tile_size: float
	var footprint := PackedVector2Array()
	var _index: ImageTexture
	var _atlas: ImageTexture
	var _lookup := Vector2i.ZERO
	var _tile_bounds := Vector4.ZERO
	var _max_probes := 0

	func _init(size: float, ring: PackedVector3Array) -> void:
		tile_size = size
		for vertex in ring:
			footprint.append(Vector2(vertex.x, vertex.z))

	func sample_local(at: Vector2) -> float:
		var tile_at := at / tile_size
		var key := Vector2i(tile_at.floor())
		if not tiles.has(key):
			return 0.0
		var texel := (tile_at - Vector2(key)) * SAMPLES_PER_TILE + Vector2(.5, .5)
		var base := Vector2i(texel.floor())
		var blend := texel - Vector2(base)
		var pixels: PackedByteArray = tiles[key]
		var index := base.y * TILE_PIXELS + base.x
		var a := lerpf(pixels[index], pixels[index + 1], blend.x)
		var b := lerpf(pixels[index + TILE_PIXELS], pixels[index + TILE_PIXELS + 1], blend.x)
		var wear := lerpf(a, b, blend.y) / 255.0
		return wear if wear > 0.0 and Geometry2D.is_point_in_polygon(at, footprint) else 0.0

	func bind_ground(material: ShaderMaterial) -> void:
		if _atlas == null:
			_build_textures()
		material.set_shader_parameter("worn_lawn_tile_metres", tile_size)
		material.set_shader_parameter("worn_lawn_tile_bounds", _tile_bounds)
		material.set_shader_parameter("worn_lawn_lookup", _lookup)
		material.set_shader_parameter("worn_lawn_max_probes", _max_probes)
		material.set_shader_parameter("worn_lawn_index", _index)
		material.set_shader_parameter("worn_lawn_atlas", _atlas)
		material.set_shader_parameter("worn_lawn_grain", GRAIN)

	## Each active tile has a one-texel apron for bilinear sampling at its edges.
	## The index is an open-addressed texture keyed by signed local tile coords.
	func _build_textures() -> void:
		var atlas_columns := ceili(sqrt(float(tiles.size())))
		var atlas_rows := ceili(float(tiles.size()) / atlas_columns)
		var atlas := Image.create_empty(atlas_columns * TILE_PIXELS, atlas_rows * TILE_PIXELS, false, Image.FORMAT_R8)
		var slots := nearest_po2(tiles.size() * 2)
		var width := mini(256, slots)
		_lookup = Vector2i(width, slots - 1)
		var table := PackedFloat32Array()
		table.resize(slots * 4)
		var keys := tiles.keys()
		var first: Vector2i = keys[0]
		var last := first
		for i in keys.size():
			var key: Vector2i = keys[i]
			first = first.min(key)
			last = last.max(key)
			@warning_ignore("integer_division")
			var destination := Vector2i(i % atlas_columns, i / atlas_columns)
			var image := Image.create_from_data(TILE_PIXELS, TILE_PIXELS, false, Image.FORMAT_R8, tiles[key])
			atlas.blit_rect(image, Rect2i(0, 0, TILE_PIXELS, TILE_PIXELS), destination * TILE_PIXELS)
			var slot := ((key.x * 73856093) ^ (key.y * 19349663)) & _lookup.y
			var probes := 1
			while table[slot * 4 + 2] != 0.0:
				slot = (slot + 1) & _lookup.y
				probes += 1
			_max_probes = maxi(_max_probes, probes)
			var offset := slot * 4
			table[offset] = key.x
			table[offset + 1] = key.y
			table[offset + 2] = destination.x + 1
			table[offset + 3] = destination.y
		@warning_ignore("integer_division")
		var index_image := Image.create_from_data(width, slots / width, false, Image.FORMAT_RGBAF, table.to_byte_array())
		_tile_bounds = Vector4(first.x, first.y, last.x, last.y)
		_index = ImageTexture.create_from_image(index_image)
		_atlas = ImageTexture.create_from_image(atlas)
