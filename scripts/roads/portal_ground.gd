extends RefCounted

## Subtract each convex portal footprint in XZ. Keeping convex fragments also
## handles intersecting excavations, without overlapping lids or a shader limit.
static func _slice(ring: PackedVector2Array, a: Vector2, edge: Vector2, sign_: float) -> Array:
	var inside := PackedVector2Array()
	var outside := PackedVector2Array()
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var h := sign_ * edge.cross(p - a)
		var k := sign_ * edge.cross(q - a)
		if h >= 0:
			inside.append(p)
		if h <= 0:
			outside.append(p)
		if h * k < 0:
			var cross_point := p.lerp(q, h / (h - k))
			inside.append(cross_point)
			outside.append(cross_point)
	return [inside, outside]


static func build(cuts: Array, floor_mesh: PlaneMesh, banks: Array = [], floor_y := 0.0) -> Mesh:
	if cuts.is_empty():
		return floor_mesh
	var half := floor_mesh.size * .5
	var tiles := [PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])]
	tiles = subtract(tiles, cuts)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(floor_mesh.material)
	for ring: PackedVector2Array in tiles:
		for i in range(1, ring.size() - 1):
			for p: Vector2 in [ring[0], ring[i], ring[i + 1]]:
				surface.set_normal(Vector3.UP)
				surface.add_vertex(Vector3(p.x, 0, p.y))
	var ground := surface.commit()
	if not banks.is_empty():
		var concrete := StandardMaterial3D.new()
		concrete.albedo_color = Color("#aea795")
		var wall := SurfaceTool.new()
		wall.begin(Mesh.PRIMITIVE_TRIANGLES)
		wall.set_material(concrete)
		for ends: Array in banks:
			var a: Vector3 = ends[0] - Vector3.UP * floor_y
			var b: Vector3 = ends[1] - Vector3.UP * floor_y
			var c := Vector3(b.x, 0, b.z)
			var d := Vector3(a.x, 0, a.z)
			for point: Vector3 in [a, b, c, a, c, d, c, b, a, d, c, a]:
				wall.add_vertex(point)
		wall.generate_normals()
		wall.commit(ground)
	return ground


static func subtract(tiles: Array, cuts: Array) -> Array:
	for cut: PackedVector2Array in cuts:
		if cut.size() < 3:
			continue
		var sign_ := -1.0 if Geometry2D.is_polygon_clockwise(cut) else 1.0
		var cut_bounds := bounds(cut)
		var next := []
		for tile: PackedVector2Array in tiles:
			if not bounds(tile).intersects(cut_bounds):
				next.append(tile)
				continue
			var residue := tile
			var outside := []
			for i in cut.size():
				var sides := _slice(residue, cut[i], cut[(i + 1) % cut.size()] - cut[i], sign_)
				residue = sides[0]
				if sides[1].size() >= 3:
					outside.append(sides[1])
				if residue.size() < 3:
					break
			if residue.size() < 3:
				next.append(tile)
			else:
				next.append_array(outside)
		tiles = next
	return tiles


static func bounds(ring: PackedVector2Array) -> Rect2:
	var rect := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		rect = rect.expand(p)
	return rect


## Clip just the intersecting terrain triangles, preserving their original
## interpolation of elevation, normals and ground materials. The city builds
## its visual mesh and its trimesh collider from the same returned arrays.
static func cut_terrain(arrays: Array, tile_origin: Vector2, cuts: Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var old_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var indices := PackedInt32Array()
	for i in range(0, old_indices.size(), 3):
		var tri := PackedVector2Array()
		for j in 3:
			var v := vertices[old_indices[i + j]]
			tri.append(Vector2(v.x, v.z) + tile_origin)
		var area := bounds(tri)
		var nearby := []
		for cut: Dictionary in cuts:
			if area.intersects(cut.bounds):
				nearby.append(cut.polygon)
		if nearby.is_empty():
			indices.append_array(PackedInt32Array([old_indices[i], old_indices[i + 1], old_indices[i + 2]]))
			continue
		var a := old_indices[i]
		var b := old_indices[i + 1]
		var c := old_indices[i + 2]
		var ab := tri[1] - tri[0]
		var ac := tri[2] - tri[0]
		var cross_ := ab.cross(ac)
		for ring: PackedVector2Array in subtract([tri], nearby):
			var base := vertices.size()
			for p in ring:
				var ap := p - tri[0]
				var y := ap.cross(ac) / cross_
				var z := ab.cross(ap) / cross_
				var x := 1.0 - y - z
				vertices.append(vertices[a] * x + vertices[b] * y + vertices[c] * z)
				normals.append((normals[a] * x + normals[b] * y + normals[c] * z).normalized())
				colors.append(colors[a] * x + colors[b] * y + colors[c] * z)
			for j in range(1, ring.size() - 1):
				if absf((ring[j] - ring[0]).cross(ring[j + 1] - ring[0])) > .0001:
					indices.append_array(PackedInt32Array([base, base + j, base + j + 1]))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices


## A plane which would intersect the air inside a tube needs an opening.
## Neighbouring trapezoids share their exact edges, including around curves.
static func corridor(route: Dictionary, pose: Transform3D, surface: Callable, water := false) -> Array:
	var cuts := []
	var points: PackedVector3Array = route.points
	var sides := PackedVector2Array()
	var levels := PackedFloat32Array()
	var width: float = route.half_width + .12
	for i in points.size():
		var dir_: Vector3 = pose.basis * (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)])
		sides.append(Vector2(-dir_.z, dir_.x).normalized() * width)
		var p := pose * points[i]
		levels.append(float(surface.call(p.x, p.z)) - p.y)
	for i in range(points.size() - 1):
		var high := maxf(levels[i], levels[i + 1])
		var low := minf(levels[i], levels[i + 1])
		if high <= .02 or (route.enclosed and low >= 6.08) or (not water and not route.enclosed):
			continue
		var a := pose * points[i]
		var b := pose * points[i + 1]
		var p := Vector2(a.x, a.z)
		var q := Vector2(b.x, b.z)
		cuts.append(PackedVector2Array([p - sides[i], q - sides[i + 1], q + sides[i + 1], p + sides[i]]))
	return cuts
