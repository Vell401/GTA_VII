extends RefCounted

## A single opaque horizon mesh for the canopy of one Plantings tile.
## Near geometry, physics and brush state remain owned by Plantings.
const Street := preload("res://scripts/streetscape/streetscape_builder.gd")
const ShaderFile := preload("res://scripts/streetscape/trees/horizon_canopy.gdshader")
const RANGE := 3600.0
const PANORAMA := 5100.0
const MONITOR := &"_canopy_altitude"
const LABEL := "HorizonCanopy"


## One observer per live planting layer. Only changes the renderer's far
## culling distance when crossing the altitude band. A brush edit may have
## removed any subset of tiles since the previous crossing.
class Altitude:
	extends RefCounted
	var layer: Node3D
	var far := RANGE

	func _init(host: Node3D) -> void:
		layer = host
		layer.tree_entered.connect(_enter)
		layer.tree_exiting.connect(_exit)
		if layer.is_inside_tree():
			_enter()

	func _enter() -> void:
		layer.get_tree().process_frame.connect(_check)
		_check()

	func _exit() -> void:
		layer.get_tree().process_frame.disconnect(_check)

	func _check() -> void:
		if not is_instance_valid(layer) or not layer.is_inside_tree():
			return
		var camera := layer.get_viewport().get_camera_3d()
		if not camera:
			return
		var altitude := camera.global_position.y
		var target := PANORAMA if altitude > 400.0 else RANGE if altitude < 320.0 else far
		if target == far:
			return
		far = target
		for tile in layer.get_children():
			var horizon := tile.get_node_or_null(^"HorizonCanopy") as GeometryInstance3D
			if is_instance_valid(horizon) and not horizon.is_queued_for_deletion():
				horizon.visibility_range_end = far


## One small indexed template per existing kind and variant. Each crown
## shape is derived from the real leaf envelope (without the trunk, roots or
## flowers). Only the few silhouettes in the current plan are ever measured.
class Crown:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var paint := PackedColorArray()
	var swatches: Array[PackedColorArray] = []
	var indices := PackedInt32Array()
	var bounds: AABB
	var _rng := RandomNumberGenerator.new()

	func _init(kind: String, variant: int, mesh: Mesh) -> void:
		_rng.seed = 9145 + 171 * variant
		bounds = mesh.get_aabb()
		var leaves := AABB()
		var started := false
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as ShaderMaterial
			if not material or (material.shader != Street.LEAF_SHADER and
					not (kind == "palm" and material.shader == Street.PETAL_SHADER)):
				continue
			var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for point in vertices:
				leaves = leaves.expand(point) if started else AABB(point, Vector3.ZERO)
				started = true
		if not leaves.has_volume():
			leaves = AABB(bounds.position + Vector3.UP * bounds.size.y * .28,
					bounds.size * Vector3(1, .72, 1))
		var foot := leaves.position.y
		var height := leaves.size.y
		var top := leaves.end.y
		var center := leaves.get_center()
		var spread := Vector3(leaves.size.x * .456, height, leaves.size.z * .456)
		match kind:
			"palm":
				_palm(variant, leaves)
			"italian_cypress":
				_stem(Vector3.ZERO, Vector3.UP * (foot + height * .21), .214, .13)
				_crown(center, spread, Color("173a30"), Color("456939"), 5,
						[.085, .26, .46, .66, .84], [.73, 1.03, .95, .84, .55], .16)
			"pine":
				_stem(Vector3.ZERO, center, .326, .142)
				_pine(center, spread)
			"eucalyptus":
				var fork := Vector3.UP * maxf(3.0, foot - 1.30)
				var axis := Vector3(cos(.41 + 1.79 * variant), 0, sin(.41 + 1.79 * variant))
				_stem(Vector3.ZERO, fork, .4, .26, Color("ac8a67"))
				for side: int in [-1, 1]:
					var anchor := center + axis * side * minf(spread.x, spread.z) * .32
					var h := height * (1.0 if side > 0 else .82)
					anchor.y = top - h * .5 if side > 0 else foot + h * .5
					_stem(fork, anchor, .21, .095, Color("b49772"))
					_crown(anchor, Vector3(spread.x * .72, h, spread.z * .72),
							Color("253d35"), Color("60764a"), 5, [.26, .68], [1.0, .85], .26)
			_:
				var flowers := kind == "tree" and variant in [1, 3]
				var bottom := Color("343444") if flowers else Color("293d23")
				var tips := Color("9757c0") if flowers else Color("738239")
				if kind == "magnolia":
					bottom = Color("223c2c")
					tips = Color("5e7638")
				elif kind == "sycamore":
					bottom = Color("304024")
					tips = Color("82883d")
				_stem(Vector3.ZERO, center * Vector3(.45, 1, .45),
						Street.trunk_radius(kind) * 1.27, .18)
				_broadleaf(center, spread, bottom, tips, flowers)
		# Reuse a few lit and shaded versions of each template. The same
		# patch of hillside gets the same cooler shade across tile borders.
		for i in 7:
			var multiplier := Color(.73, .79, .87).lerp(Color(1.11, 1.06, .98), i / 6.0)
			var palette := PackedColorArray()
			for color in paint:
				palette.append(color * multiplier)
			swatches.append(palette)


	func _vertex(p: Vector3, normal: Vector3, color: Color) -> int:
		var id := points.size()
		points.append(p)
		normals.append(normal.normalized())
		paint.append(color)
		return id

	func _band(first: int, sides: int) -> void:
		for i in sides:
			var a := first + i
			var b := first + (i + 1) % sides
			indices.append_array(PackedInt32Array([a, b, a + sides, b, b + sides, a + sides]))

	func _stem(a: Vector3, b: Vector3, base: float, taper: float, bark := Color("806049")) -> void:
		var offset := points.size()
		for end in 2:
			for i in 3:
				var turn := TAU * i / 3.0
				var side := Vector3(cos(turn), 0, sin(turn))
				_vertex((b if end else a) + side * (taper if end else base),
						side + Vector3.UP * .12, bark)
		_band(offset, 3)

	# Three overlapping whorls. Projecting sprays alternate with shadowed
	# notches, so the skyline breaks up even looking straight along a row.
	func _pine(center: Vector3, spread: Vector3) -> void:
		var phase := _rng.randf_range(0, TAU)
		var shade := Color("1b3532")
		var sun := Color("597046")
		var lean := Vector3(cos(phase), 0, sin(phase)) * .12
		for j in 3:
			var radius: float = [1.01, .81, .54][j]
			var skirt: float = [.135, .406, .666][j]
			var height: float = [.48, .746, .99][j]
			var axis := center + spread * lean * (skirt - .5)
			var bottom := _vertex(axis + Vector3.UP * spread.y * (skirt - .58),
					Vector3.DOWN, shade)
			var top := _vertex(center + spread * (lean + Vector3.UP) * (height - .5),
					Vector3.UP, shade.lerp(sun, .42 + j * .26))
			for i in 9:
				var turn := phase + TAU * i / 9.0 + j * 2.4 + _rng.randf_range(-.12, .12)
				var out := Vector3(cos(turn), 0, sin(turn))
				var tip := i % 2 == 0
				var reach := _rng.randf_range(.89, 1.09) if tip else _rng.randf_range(.50, .72)
				var y := skirt + _rng.randf_range(-.082, .076) + (.0 if tip else .105)
				var pos := axis + spread * (out * radius * reach + Vector3.UP * (y - .5))
				var up := _rng.randf_range(.27, 1.1) if tip else -.18
				var light := _rng.randf_range(.31, .70) if tip else .056
				_vertex(pos, out + Vector3.UP * up, shade.lerp(sun, light + j * .138))
				var a := top + 1 + i
				var b := top + 1 + (i + 1) % 9
				indices.append_array(PackedInt32Array([top, a, b, bottom, b, a]))

	# A high central bough and two lower forks retain a broken outline in
	# both profile and plan. Jacaranda petals expose a green lower branch.
	func _broadleaf(center: Vector3, spread: Vector3, shade: Color, light: Color, flowers: bool) -> void:
		var phase := _rng.randf_range(0, TAU)
		for i in 3:
			var turn := phase + i * TAU / 3.0 + _rng.randf_range(-.26, .26)
			var axis := Vector3(cos(turn), 0, sin(turn))
			var reach := .27 if i == 0 else .44
			var height: float = [.92, .74, .65][i]
			var width := .78 if i == 0 else .65
			var y: float = [.04, -.055, -.15][i]
			var at := center + spread * (axis * reach + Vector3.UP * y)
			var color := light if i == 0 else light.darkened(_rng.randf_range(.05, .18))
			if flowers and i == 2:
				color = Color("49583d")
			_crown(at, spread * Vector3(width, height, width), shade, color,
					5 if i == 0 else 4, [.23, .69], [1.02, .93], .24)

	func _crown(center: Vector3, spread: Vector3, shade: Color, light: Color, sides: int,
			levels: Array, widths: Array, jitter: float) -> void:
		var angle := _rng.randf_range(0, TAU)
		var lower := _vertex(center - Vector3.UP * spread.y * .48, Vector3.DOWN, shade)
		for j in levels.size():
			var ring := points.size()
			for i in sides:
				var turn := TAU * (i + .34 * (j % 2)) / sides + angle
				var out := Vector3(cos(turn), 0, sin(turn))
				var reach: float = widths[j] * _rng.randf_range(1 - jitter, 1 + jitter * .48)
				var y := float(levels[j]) + _rng.randf_range(-jitter, jitter) * .42
				var pos := center + spread * (out * reach + Vector3.UP * (y - .5))
				var normal := out + Vector3.UP * (1.57 * y - .49 + _rng.randf_range(-.39, .46))
				var tint := shade.lerp(light, clampf(y + _rng.randf_range(-.35, .29), .01, 1.0))
				_vertex(pos, normal, tint)
			if j:
				_band(ring - sides, sides)
		var upper := _vertex(center + Vector3.UP * spread.y * .49, Vector3.UP, light)
		for i in sides:
			var next := (i + 1) % sides
			indices.append_array(PackedInt32Array([lower, lower + 1 + next, lower + 1 + i,
					upper, upper - sides + i, upper - sides + next]))

	func _palm(variant: int, leaves: AABB) -> void:
		var h: float = [6.8, 8.9, 10.7, 7.5][variant]
		var r: float = [.34, .30, .24, .44][variant]
		var lean := Vector3((variant - 1.4) * .49, 0, .32)
		var root := lean + Vector3.UP * h
		var knee := lean * .25 + Vector3.UP * h * .5
		_stem(Vector3.ZERO, knee, r * 1.25, r * .93, Color("816143"))
		_stem(knee, root, r * .93, r * .98, Color("8d6a41"))
		var fan := variant == 2
		var width := minf(leaves.size.x, leaves.size.z) * .48
		var start := _vertex(root, Vector3.UP, Color("324420"))
		for i in 12:
			var tier := i / 11.0
			var angle := 2.399963 * i + _rng.randf_range(-.09, .09)
			var radial := Vector3(cos(angle), 0, sin(angle))
			var lateral := Vector3.UP.cross(radial)
			var tip_y := lerpf(leaves.position.y, leaves.end.y, tier)
			var span := width * sin(lerpf(.72, 2.67, tier))
			var bend := root + radial * span * (.58 if fan else .49)
			bend.y += .5 * (tip_y - h) + (.47 if fan else .83)
			var wing := lateral * width * (.37 if fan else .207)
			var normal := (Vector3.UP + radial * (.87 - tier)).normalized()
			var green := Color("2c4b2d").lerp(Color("87983d"), tier)
			if i < 2:
				green = Color("8d713b")
			var a := _vertex(bend + wing, normal + lateral * .41, green)
			var b := _vertex(bend - wing, normal - lateral * .41, green)
			var ridge := _vertex(bend + Vector3.UP * .36, normal, green.lightened(.11))
			var tip := _vertex(root + radial * span + Vector3.UP * (tip_y - h),
					normal + radial * .49, green)
			indices.append_array(PackedInt32Array([start, a, ridge, start, ridge, b,
					ridge, a, tip, ridge, tip, b]))


class Batch:
	var crown: Crown
	var transforms: Array[Transform3D] = []
	var near_box: AABB
	var crossover: float

	func append(pose: Transform3D) -> void:
		var box := pose * crown.bounds
		near_box = box if transforms.is_empty() else near_box.merge(box)
		transforms.append(pose)


static var _material: ShaderMaterial
static var _light_patches := FastNoiseLite.new()


static func watch(layer: Node3D) -> Altitude:
	if not layer.has_meta(MONITOR):
		layer.set_meta(MONITOR, Altitude.new(layer))
	return layer.get_meta(MONITOR)


static func add_to(tile: Node3D, rows: Array, templates: Dictionary, layer: Node3D = null) -> MeshInstance3D:
	var batches: Dictionary[String, Batch] = {}
	var index_count := 0
	for row: Dictionary in rows:
		var kind: String = row.kind
		if not Street.is_canopy(kind):
			continue
		var variant := posmod(int(row.get("variant", 0)), Street.PLANT_VARIANT_COUNT)
		var key := "%s_%d" % [kind, variant]
		var batch: Batch = batches.get(key)
		if batch == null:
			var model: Dictionary = templates[key]
			if not model.has("horizon"):
				model.horizon = Crown.new(kind, variant, model.mesh)
			batch = Batch.new()
			batch.crown = model.horizon
			batch.crossover = float(Street.GAME_PLANT_RANGES[kind]) - 32.0
			batches[key] = batch
		var scale := maxf(.01, row.get("scale", 1.0))
		var basis := Basis(Vector3.UP, row.get("rotation", 0.0)).scaled(Vector3.ONE * scale)
		batch.append(Transform3D(basis, row.position))
		index_count += batch.crown.indices.size()
	if index_count == 0:
		return null

	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var anchors := PackedVector2Array()
	var ranges := PackedColorArray()
	var indices := PackedInt32Array()
	indices.resize(index_count)
	var index := 0
	var root := PackedVector2Array()
	var band := PackedColorArray()
	for batch: Batch in batches.values():
		var crown := batch.crown
		var center := batch.near_box.get_center()
		root.resize(crown.points.size())
		band.resize(crown.points.size() * batch.transforms.size())
		band.fill(Color(center.x, center.y, center.z, batch.crossover))
		ranges.append_array(band)
		for pose in batch.transforms:
			var offset := points.size()
			points.append_array(pose * crown.points)
			normals.append_array(Transform3D(pose.basis.orthonormalized(), Vector3.ZERO) * crown.normals)
			var shade := _light_patches.get_noise_2d(pose.origin.x, pose.origin.z)
			tints.append_array(crown.swatches[clampi(roundi(3 + 7 * shade), 0, 6)])
			root.fill(Vector2(pose.origin.x, pose.origin.z))
			anchors.append_array(root)
			for local: int in crown.indices:
				indices[index] = offset + local
				index += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_TEX_UV] = anchors
	arrays[Mesh.ARRAY_CUSTOM0] = ranges.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = ShaderFile
		# A single 64² monochrome tile shared by the entire island. Mips
		# merge the dappled light to even grey at panorama distances.
		var grain := FastNoiseLite.new()
		grain.frequency = .34
		grain.fractal_octaves = 2
		var leaves := grain.get_seamless_image(64, 64)
		leaves.generate_mipmaps()
		_material.set_shader_parameter(&"dapple", ImageTexture.create_from_image(leaves))
	mesh.surface_set_material(0, _material)

	var horizon := MeshInstance3D.new()
	horizon.name = LABEL
	horizon.mesh = mesh
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	horizon.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	horizon.visibility_range_end = RANGE
	if layer:
		horizon.visibility_range_end = watch(layer).far
	# Avoid submitting even the tile when all its batches are still near.
	# Each variant's MultiMesh can have a different centre in the same tile.
	var tile_center := mesh.get_aabb().get_center()
	var first := INF
	for batch: Batch in batches.values():
		first = minf(first, batch.crossover - 85.0 - tile_center.distance_to(batch.near_box.get_center()))
	horizon.visibility_range_begin = maxf(0, first - 2.0)
	tile.add_child(horizon)
	return horizon
