extends RefCounted

const BOUNDS := Rect2(-2200, -80, 360, 700)
const SUBDIVISIONS := 5
const Surfaces := preload("res://scripts/world/surface_materials.gd")


# The 10 m terrain grid cuts a sawtooth along steep cliffs meeting the sea.
# Refine just the shoreline strip, blending back to the original triangles.
static func refine(heights: PackedFloat32Array, grid_columns: int, origin: Vector2, step: float,
		distance_at: Callable, height_at: Callable) -> Dictionary:
	var patches := {}
	var first := Vector2i((BOUNDS.position - origin) / step)
	var end := Vector2i((BOUNDS.end - origin) / step)
	var erosion := FastNoiseLite.new()
	erosion.seed = 132829
	erosion.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	erosion.frequency = 0.058
	erosion.fractal_octaves = 3
	for row in range(first.y, end.y):
		for column in range(first.x, end.x):
			var start := origin + Vector2(column, row) * step
			var coast: float = distance_at.call(start.x + step * 0.5, start.y + step * 0.5)
			if coast < -26.0 or coast > 46.0:
				continue
			var tile := PackedFloat32Array()
			var index := row * grid_columns + column
			for j in SUBDIVISIONS + 1:
				for i in SUBDIVISIONS + 1:
					var uv := Vector2(i, j) / SUBDIVISIONS
					var p := start + uv * step
					var d: float = distance_at.call(p.x, p.y)
					var inland := smoothstep(-16.0, -6.0, d) * (1.0 - smoothstep(25.0, 35.0, d))
					var ends := smoothstep(BOUNDS.position.y, BOUNDS.position.y + 16.0, p.y)
					ends *= 1.0 - smoothstep(BOUNDS.end.y - 16.0, BOUNDS.end.y, p.y)
					var current := interpolate(heights, index, grid_columns, uv.x, uv.y)
					var fluting := 2.4 * erosion.get_noise_2d(p.y, p.x * 0.29)
					fluting += 0.75 * erosion.get_noise_2d(p.y * 0.25 + 173.0, p.x * 0.21)
					var incised := smoothstep(0.5, 6.0, d) * (1.0 - smoothstep(20.0, 29.0, d))
					var face: float = height_at.call(p.x + fluting * 1.65 * incised, p.y)
					tile.append(lerpf(current, face, inland * ends))
			patches[Vector2i(column, row)] = tile
	return patches


static func interpolate(heights: PackedFloat32Array, index: int, stride: int, x: float, z: float) -> float:
	var b := heights[index + 1]
	var c := heights[index + stride]
	if x + z <= 1.0:
		return heights[index] * (1.0 - x - z) + b * x + c * z
	return heights[index + stride + 1] * (x + z - 1.0) + b * (1.0 - z) + c * (1.0 - x)


static func mesh_cell(arrays: Array, samples: PackedFloat32Array, local: Vector2, origin: Vector2,
		step: float, height_at: Callable, color_at: Callable) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var base := vertices.size()
	var stride := SUBDIVISIONS + 1
	for z in stride:
		for x in stride:
			var p := local + Vector2(x, z) * (step / SUBDIVISIONS)
			var h := samples[z * stride + x]
			var world := p + origin
			vertices.append(Vector3(p.x, h, p.y))
			var dx: float = height_at.call(world.x - 0.65, world.y) - height_at.call(world.x + 0.65, world.y)
			var dz: float = height_at.call(world.x, world.y - 0.65) - height_at.call(world.x, world.y + 0.65)
			normals.append(Vector3(dx, 1.3, dz).normalized())
			colors.append(color_at.call(world.x, world.y, h))
			if x < SUBDIVISIONS and z < SUBDIVISIONS:
				var a := base + z * stride + x
				indices.append_array(PackedInt32Array([a, a + 1, a + stride, a + 1, a + stride + 1, a + stride]))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices


static func plant_rim(layout: Dictionary, height_at: Callable, coast_at: Callable, occupied: Callable) -> void:
	# Cliff faces carry bare rock. The rim carries clusters of wind-pruned trees.
	layout.props = layout.props.filter(func(prop: Dictionary) -> bool:
		var p: Vector3 = prop.position
		if not BOUNDS.has_point(Vector2(p.x, p.z)) or prop.kind not in ["pine", "tree", "palm", "shrub", "agave"]:
			return true
		return float(coast_at.call(p.x, p.z)) > 29.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 593028
	for stand in 26:
		var z := -38.0 + stand * 25.0 + rng.randf_range(-6, 6)
		var shoreline := _shore_x(z, coast_at)
		var lead := rng.randf_range(35, 54)
		for i in rng.randi_range(7, 13):
			var p := Vector2(shoreline + lead + rng.randf_range(-8, 8), z + rng.randf_range(-10, 10))
			if float(coast_at.call(p.x, p.y)) < 29.0 or occupied.call(p, 3.0):
				continue
			var kind := "shrub"
			var scale_value := rng.randf_range(0.82, 1.35)
			if i < 2:
				kind = "pine" if stand % 3 != 1 else "tree"
				scale_value = rng.randf_range(0.75, 1.05)
			elif i % 4 == 2:
				kind = "agave"
			elif i % 3 == 0:
				kind = "dune_grass"
			layout.props.append({"kind": kind, "position": Vector3(p.x, height_at.call(p.x, p.y) - 0.02, p.y),
					"rotation": rng.randf_range(0, TAU), "scale": scale_value, "variant": rng.randi_range(0, 3)})


static func _shore_x(z: float, coast_at: Callable) -> float:
	var x := BOUNDS.position.x
	# On this west-facing coast, the signed distance grows eastwards.
	return x - float(coast_at.call(x, z))


static func build_rocks(parent: Node3D, ground_at: Callable, coast_at: Callable) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 918373
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = Surfaces.BLUFF_ROCK
	Surfaces.triplanar_normal(mat, Surfaces.BLUFF_NORMAL, 0.19, 0.54)
	mat.roughness = 0.94
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var rocks := 0
	for pocket in [26.0, 96.0, 178.0, 244.0, 281.0, 359.0, 425.0, 508.0]:
		for i in rng.randi_range(5, 9):
			var z: float = pocket + rng.randf_range(-18, 18)
			var x := _shore_x(z, coast_at) - rng.randf_range(0.5, 19.0)
			var base := Vector3(x, float(ground_at.call(x, z)) - 1.0, z)
			var tall := i <= 1
			var radius := rng.randf_range(5.3, 10.2) if tall else rng.randf_range(1.7, 5.2)
			var height := maxf(-base.y + rng.randf_range(0.35, 1.1), radius * rng.randf_range(0.7, 1.28))
			_rock(st, rng, base, radius, height)
			rocks += 1
	st.index()
	var shore := MeshInstance3D.new()
	shore.name = "LomasShoreRocks"
	shore.mesh = st.commit()
	parent.add_child(shore)
	shore.create_trimesh_collision()
	return rocks


static func _rock(st: SurfaceTool, rng: RandomNumberGenerator, base: Vector3, radius: float, height: float) -> void:
	var sides := rng.randi_range(7, 10)
	var contour := PackedVector2Array()
	var yaw := rng.randf_range(0, TAU)
	for i in sides:
		var angle := yaw + (i + rng.randf_range(-0.15, 0.15)) * TAU / sides
		contour.append(Vector2(cos(angle) * 0.75, sin(angle)) * radius * rng.randf_range(0.82, 1.15))
	var previous := PackedVector3Array()
	var mid := Color("#e0cdb7").lerp(Color("#ffeddb"), rng.randf())
	var strata := [mid.darkened(0.27), mid.darkened(0.1), mid.lightened(0.09)]
	var widths := [1.0, 1.09, 0.86, 0.58]
	var levels := [0.0, 0.34, 0.68, 0.95]
	var lean := Vector2(rng.randf_range(-0.22, 0.12), rng.randf_range(-0.25, 0.25)) * radius
	for row in widths.size():
		var ring := PackedVector3Array()
		for i in sides:
			var xz: Vector2 = contour[i] * widths[row] + lean * levels[row]
			var h: float = height * (levels[row] + 0.046 * sin(i * 3.4 + yaw))
			ring.append(base + Vector3(xz.x, h, xz.y))
		if row > 0:
			for i in sides:
				var j := (i + 1) % sides
				var tone: Color = strata[row - 1].darkened(0.045 * (i % 3))
				_rock_face(st, previous[i], previous[j], ring[j], tone)
				_rock_face(st, previous[i], ring[j], ring[i], tone)
		previous = ring
	var peak := base + Vector3(lean.x, height, lean.y)
	for i in sides:
		_rock_face(st, previous[i], previous[(i + 1) % sides], peak, mid.lightened(0.12))


static func _rock_face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for p: Vector3 in [a, b, c]:
		st.set_normal(normal)
		st.set_color(color)
		st.add_vertex(p)
