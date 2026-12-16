extends RefCounted

const Scatter := preload("res://tools/surfaces/lawn_studies/scatter.gd")
const DETAIL_RANGE := 22.0
const LEAF_STATIONS := [
	Vector2(0.0, 0.0), Vector2(.23, .57), Vector2(.48, .89),
	Vector2(.72, 1.0), Vector2(.88, .80), Vector2(1.0, .31)
]
enum PlantPart { LEAFLET, STEM, GRASS, FLORET }

static var _ground: ShaderMaterial
static var _leaves: ArrayMesh
static var _grass: ArrayMesh
static var _flowers: ArrayMesh


static func apply(patch: MeshInstance3D, row: Dictionary) -> void:
	patch.set_surface_override_material(0, ground_material())
	if _leaves == null:
		_build_meshes()

	var leaves := Scatter.scatter_cover(patch, row, _leaves, 61.0, .088, 9070,
			_clover_probability, 7600, DETAIL_RANGE)
	_finish_batches(leaves, "CloverTrifoliate")
	var grass := Scatter.scatter_cover(patch, row, _grass, 73.0, .085, 7929,
			_grass_probability, 9200, DETAIL_RANGE)
	_finish_batches(grass, "GrassBetweenClover")
	var flowers := Scatter.scatter_cover(patch, row, _flowers, 5.2, .031, 1939,
			_flower_probability, 720, DETAIL_RANGE)
	_finish_batches(flowers, "CreamCloverBlooms")


static func _finish_batches(batches: Array[MultiMeshInstance3D], base_name: String) -> void:
	for i in batches.size():
		batches[i].name = base_name if i == 0 else "%s_%02d" % [base_name, i]
		batches[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func ground_material() -> ShaderMaterial:
	if _ground == null:
		_ground = _material(preload("res://tools/surfaces/lawn_studies/clover_court/ground.gdshader"))
		_ground.set_shader_parameter("grass_colour", preload("res://assets/surfaces/grass_albedo.jpg"))
		_ground.set_shader_parameter("grass_normal", preload("res://assets/surfaces/grass_normal.jpg"))
		_ground.set_shader_parameter("blades", preload("res://assets/surfaces/courtyard_turf_blades.png"))
		_ground.set_shader_parameter("fine_soil", preload("res://assets/surfaces/sand_albedo.jpg"))
		_ground.set_shader_parameter("clover", preload("res://tools/surfaces/lawn_studies/clover_court/understory.png"))
	return _ground


static func _build_meshes() -> void:
	var leaves := MeshDraft.new()
	_trifoliate(leaves, Vector3(-.031, .047, -.013), .51, .94, .46)
	_trifoliate(leaves, Vector3(.031, .031, -.021), 1.81, .76, .63)
	_trifoliate(leaves, Vector3(.011, .055, .031), 3.32, 1.05, .38)
	var grass := _grass_tuft()
	var flowers := _flower()
	var foliage := _material(preload("res://tools/surfaces/lawn_studies/clover_court/foliage.gdshader"))
	_leaves = leaves.finish(foliage)
	_grass = grass.finish(foliage)
	_flowers = flowers.finish(foliage)


static func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func _cell(at: Vector2) -> float:
	var x := posmod(int(at.x), 97)
	var z := posmod(int(at.y), 97)
	var cell_index := posmod(x * 73 + z * 67 + 34, 509)
	return float(posmod(cell_index * cell_index + 17 * cell_index + 139, 509)) / 509.0


static func _noise(at: Vector2) -> float:
	var i := at.floor()
	var f := at - i
	var blend := f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	return lerpf(lerpf(_cell(i), _cell(i + Vector2.RIGHT), blend.x),
			lerpf(_cell(i + Vector2.DOWN), _cell(i + Vector2.ONE), blend.x), blend.y)


static func _growth(at: Vector2) -> float:
	# Both the ground material and the geometrical cover follow these same pockets.
	var spread := _noise(at * .44 + Vector2(49.7, 18.3))
	var pockets := _noise(at * 1.16 + Vector2(-7.3, 5.1))
	return .74 * spread + .26 * pockets


static func _clover_probability(at: Vector2) -> float:
	return .09 + .84 * smoothstep(.20, .66, _growth(at))


static func _grass_probability(at: Vector2) -> float:
	var growth := _growth(at)
	var fine := _noise(at * 2.23 + Vector2(6.11, 3.4))
	return (.97 - .47 * smoothstep(.36, .76, growth)) * smoothstep(.12, .30, growth) * (.63 + .36 * fine)


static func _flower_probability(at: Vector2) -> float:
	var growth := smoothstep(.33, .71, _growth(at))
	var flowering := _noise(at * 1.53 + Vector2(10.3, -9.8))
	return .025 + .77 * growth * smoothstep(.27, .73, flowering)


static func _trifoliate(draft: MeshDraft, hub: Vector3, turn: float, scale: float, hue: float) -> void:
	var base := Vector3(hub.x * .64, .001, hub.z * .64)
	var elbow := base.lerp(hub, .58) + Vector3(.004, -.001, -.003)
	_stem_segment(draft, base, elbow, .0010, .00072, .38, .56)
	_stem_segment(draft, elbow, hub, .00072, .00049, .56, .78)
	for i in 3:
		var angle := turn + TAU / 3.0 * i + .10 * sin(turn * 5.4 + i * 2.12)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var length := [.040, .031, .036][i] as float
		var width := [.0165, .0127, .0155][i] as float
		var pitch := [.004, -.014, .009][i] as float
		var foot := hub + direction * .0024
		_leaflet(draft, foot, direction, length * scale, width * scale, pitch, hue + .07 * (i - 1))


static func _leaflet(draft: MeshDraft, foot: Vector3, along: Vector3, length: float,
		halfwidth: float, pitch: float, hue: float) -> void:
	var across := Vector3(-along.z, 0.0, along.x)
	var previous := Vector3i(-1, -1, -1)
	for station: Vector2 in LEAF_STATIONS:
		var t := station.x
		var current: Vector3i
		if is_zero_approx(t):
			var start := draft.vertex(foot, Vector3.UP, Vector2(.5, 0.0), PlantPart.LEAFLET, .48, hue)
			current = Vector3i(start, start, start)
		else:
			for j in 3:
				var flank := j - 1
				var side := float(flank)
				var tip := t - (.079 if t == 1.0 and flank == 0 else .034 * side * sin(t * PI))
				var reach := halfwidth * station.y * side * (1.0 + .16 * side * cos(hue * 10.0))
				var bulge := .0050 * sin(tip * PI)
				var fold := .0037 * absf(side) * sin(t * PI * .88)
				var y := tip * pitch + bulge - fold
				var point := foot + along * (length * tip) + across * reach + Vector3.UP * y
				var line_slope := (pitch + .0050 * PI * cos(tip * PI)) / length
				var normal := (Vector3.UP - along * line_slope + across * (side * .30)).normalized()
				var light := .67 + .24 * sin(t * 2.14) - .08 * absf(side)
				current[j] = draft.vertex(point, normal, Vector2(j * .5, t), PlantPart.LEAFLET, light, hue)
		if previous.x >= 0:
			for j in 2:
				draft.triangle(previous[j], current[j], current[j + 1])
				draft.triangle(previous[j], current[j + 1], previous[j + 1])
		previous = current


static func _grass_tuft() -> MeshDraft:
	var draft := MeshDraft.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 48506
	for blade in 8:
		var bearing := blade * 2.399963 + rng.randf_range(-.21, .22)
		var along := Vector3(cos(bearing), 0.0, sin(bearing))
		var across := Vector3(-along.z, 0.0, along.x)
		var root := along * rng.randf_range(.005, .020) + Vector3.UP * .0014
		var height := rng.randf_range(.026, .054)
		var lean := rng.randf_range(.021, .055)
		var half_width := rng.randf_range(.0013, .0031)
		var hue := rng.randf_range(.21, .76)
		var straw := blade == 4
		var normal := (Vector3.UP * .77 - along * .53).normalized()
		var previous := Vector2i(-1, -1)
		for station in 3:
			var t := [.0, .40, .79][station] as float
			var point := root + Vector3.UP * (height * sin(t * 1.63)) + along * (lean * t * t)
			var side := across * half_width * (1.0 - t * .61)
			var light := .34 + .62 * t
			var next := Vector2i(
					draft.vertex(point - side, normal.lerp(-across, .23), Vector2(0.0, t),
							PlantPart.GRASS, light, hue, straw),
					draft.vertex(point + side, normal.lerp(across, .23), Vector2(1.0, t),
							PlantPart.GRASS, light, hue, straw))
			if previous.x >= 0:
				draft.triangle(previous.x, next.x, next.y)
				draft.triangle(previous.x, next.y, previous.y)
			previous = next
		var tip := draft.vertex(root + Vector3.UP * height + along * lean,
				normal, Vector2(.5, 1.0), PlantPart.GRASS, .97, hue, straw)
		draft.triangle(previous.x, tip, previous.y)
	return draft


static func _stem_segment(draft: MeshDraft, start: Vector3, end: Vector3, radius_at_base: float,
		radius_at_tip: float, base_shade: float, tip_shade: float) -> void:
	var axis := (end - start).normalized()
	var across := axis.cross(Vector3.RIGHT).normalized()
	var side := axis.cross(across)
	var lower := Vector3i()
	var upper := Vector3i()
	for i in 3:
		var angle := TAU * i / 3.0
		var normal := across * cos(angle) + side * sin(angle)
		lower[i] = draft.vertex(start + normal * radius_at_base, normal, Vector2.ZERO,
				PlantPart.STEM, base_shade, .5)
		upper[i] = draft.vertex(end + normal * radius_at_tip, normal, Vector2.UP,
				PlantPart.STEM, tip_shade, .5)
	for i in 3:
		var next := (i + 1) % 3
		draft.triangle(lower[i], upper[i], upper[next])
		draft.triangle(lower[i], upper[next], lower[next])


static func _flower() -> MeshDraft:
	var draft := MeshDraft.new()
	var cap := Vector3(.008, .062, -.004)
	var elbow := Vector3(.003, .035, .001)
	_stem_segment(draft, Vector3.ZERO, elbow, .00112, .00091, .35, .63)
	_stem_segment(draft, elbow, cap, .00091, .00068, .63, .80)
	var rng := RandomNumberGenerator.new()
	rng.seed = 38639
	for i in 22:
		var y := -.52 + 1.49 * ((i + .5) / 22.0)
		var angle := i * 2.399963 + rng.randf_range(-.18, .18)
		var radius := sqrt(1.0 - y * y)
		var n := Vector3(cos(angle) * radius, y, sin(angle) * radius)
		var origin := cap + n * Vector3(.0064, .0050, .0064)
		var length := rng.randf_range(.0030, .0045)
		_floret(draft, origin, n, length, rng.randf_range(.0014, .00225), y, rng.randf())
	return draft


static func _floret(draft: MeshDraft, origin: Vector3, axis: Vector3, length: float, width: float,
		latitude: float, hue: float) -> void:
	var across := axis.cross(Vector3.UP).normalized()
	var side := axis.cross(across)
	var lower := Vector3i()
	var upper := Vector3i()
	var opening := .52 + .42 * smoothstep(-.55, .28, latitude)
	for i in 3:
		var angle := i * TAU / 3.0
		var normal := across * cos(angle) + side * sin(angle)
		lower[i] = draft.vertex(origin + normal * width * .61, normal, Vector2.ZERO,
				PlantPart.FLORET, opening * .49, hue)
		var lip := axis * (length * (.70 if i == 0 else .90))
		upper[i] = draft.vertex(origin + lip + normal * width, (normal + axis * .47).normalized(),
				Vector2.UP, PlantPart.FLORET, opening, hue)
	var petal := draft.vertex(origin + axis * length, axis, Vector2.ONE,
			PlantPart.FLORET, opening + .04, hue)
	for i in 3:
		var next := (i + 1) % 3
		draft.triangle(lower[i], upper[i], upper[next])
		draft.triangle(lower[i], upper[next], lower[next])
		draft.triangle(upper[i], petal, upper[next])


class MeshDraft:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var appearance := PackedVector2Array()
	var indices := PackedInt32Array()

	func vertex(position: Vector3, normal: Vector3, coordinates: Vector2,
			part: int, shade: float, hue: float, dry: bool = false) -> int:
		var id := positions.size()
		positions.append(position)
		normals.append(normal.normalized())
		uv.append(coordinates)
		# UV2 keeps the vertex attributes independent of the MultiMesh instance colour.
		appearance.append(Vector2(part + .8 * shade, hue + (2.0 if dry else 0.0)))
		return id

	func triangle(a: int, b: int, c: int) -> void:
		if a == b or a == c or b == c:
			return
		var geometric_normal := (positions[b] - positions[a]).cross(positions[c] - positions[a])
		var surface_normal := normals[a] + normals[b] + normals[c]
		indices.append_array(PackedInt32Array([a, b, c] if geometric_normal.dot(surface_normal) < 0.0 else [a, c, b]))

	func finish(material: Material) -> ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = positions
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_TEX_UV2] = appearance
		data[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		mesh.surface_set_material(0, material)
		return mesh
