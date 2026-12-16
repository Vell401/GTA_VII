extends RefCounted

const SCATTER := preload("res://tools/surfaces/lawn_studies/scatter.gd")

const FORMS := [
	{"name": "SilverFescue", "seed": 301, "blades": 42, "density": 14.0,
		"height": Vector2(.139, .211), "reach": Vector2(.070, .158), "spread": .096,
		"width": Vector2(.006, .013), "lean": .39, "dry": .29, "stalks": 0, "stain": .82,
		"thatch": .325, "base": Color("#485b4d"), "body": Color("#6e856e"), "green_tip": Color("#899773")},
	{"name": "LeaningGrass", "seed": 808, "blades": 34, "density": 8.5,
		"height": Vector2(.109, .171), "reach": Vector2(.114, .205), "spread": .100,
		"width": Vector2(.006, .012), "lean": .84, "dry": .53, "stalks": 0, "stain": .73,
		"thatch": .359, "base": Color("#516045"), "body": Color("#79895b"), "green_tip": Color("#899767")},
	{"name": "LowFescue", "seed": 512, "blades": 23, "density": 12.0,
		"height": Vector2(.053, .108), "reach": Vector2(.058, .123), "spread": .068,
		"width": Vector2(.004, .009), "lean": .29, "dry": .28, "stalks": 0, "stain": .59,
		"thatch": .253, "base": Color("#50604a"), "body": Color("#667d5a"), "green_tip": Color("#7c9065")},
	{"name": "NoddingNeedlegrass", "seed": 959, "blades": 29, "density": 3.5,
		"height": Vector2(.110, .186), "reach": Vector2(.064, .147), "spread": .074,
		"width": Vector2(.005, .010), "lean": .59, "dry": .34, "stalks": 3, "stain": .74,
		"thatch": .288, "base": Color("#54604a"), "body": Color("#748564"), "green_tip": Color("#87956f")},
]

static var _blade_meshes: Array[Mesh] = []
static var _blade_radii: Array[float] = []
static var _ground_shader: Shader


static func apply(patch: MeshInstance3D, row: Dictionary) -> void:
	if _blade_meshes.is_empty():
		_prepare_resources()
	var climate := FastNoiseLite.new()
	climate.seed = 78163
	climate.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	climate.fractal_type = FastNoiseLite.FRACTAL_NONE
	climate.frequency = 1.0
	var ring: PackedVector3Array = row.ring
	var bounds := Rect2(Vector2(ring[0].x, ring[0].z), Vector2.ZERO)
	for vertex in ring:
		bounds = bounds.expand(Vector2(vertex.x, vertex.z))
	var size := Vector2i(
		clampi(ceili(bounds.size.x * 28.0), 8, 1024),
		clampi(ceili(bounds.size.y * 28.0), 8, 1024))
	var pixels := PackedByteArray()
	pixels.resize(size.x * size.y * 2)

	for i in FORMS.size():
		var form: Dictionary = FORMS[i]
		var plants := SCATTER.scatter(patch, row, _blade_meshes[i], form.density, _blade_radii[i],
				form.seed, _plant_probability.bind(climate, i))
		plants.name = form.name
		for plant in plants.multimesh.instance_count:
			_paint_thatch(pixels, size, bounds, plants.multimesh.get_instance_transform(plant), form)

	var paint := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RG8, pixels)
	paint.generate_mipmaps()
	var ground := ShaderMaterial.new()
	ground.shader = _ground_shader
	ground.set_shader_parameter("soil_map", preload("res://assets/surfaces/sand_albedo.jpg"))
	ground.set_shader_parameter("soil_normal", preload("res://assets/surfaces/sand_normal.jpg"))
	ground.set_shader_parameter("litter_map", preload("res://assets/surfaces/courtyard_turf_blades.png"))
	ground.set_shader_parameter("thatch_map", ImageTexture.create_from_image(paint))
	ground.set_shader_parameter("thatch_rect", Vector4(bounds.position.x, bounds.position.y,
			1.0 / bounds.size.x, 1.0 / bounds.size.y))
	patch.set_surface_override_material(0, ground)


static func _prepare_resources() -> void:
	_ground_shader = preload("res://tools/surfaces/lawn_studies/coastal_meadow/ground.gdshader")
	var shader := preload("res://tools/surfaces/lawn_studies/coastal_meadow/grass.gdshader")
	var material := ShaderMaterial.new()
	material.shader = shader
	for form: Dictionary in FORMS:
		var mesh := _make_clump(form, material)
		_blade_meshes.append(mesh)
		var radius := 0.0
		for p: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			radius = maxf(radius, Vector2(p.x, p.z).length())
		_blade_radii.append(radius + .017)


static func _plant_probability(world: Vector2, climate: FastNoiseLite, form: int) -> float:
	var broad := climate.get_noise_2dv(world * .26 + Vector2(32.4, -26.8))
	var bed := climate.get_noise_2dv(world * .80 + Vector2(-85.2, 72.7))
	var pinch := climate.get_noise_2dv(world * 1.63 + Vector2(107.3, -114.8))
	var growth := .48 + .45 * bed + .37 * broad + .09 * pinch
	match form:
		0: return .012 + .95 * smoothstep(.31, .75, growth)
		1: return .034 + .79 * smoothstep(.23, .62, growth + .12 * pinch - .09 * broad)
		2: return .043 + .77 * smoothstep(.14, .57, growth - .07 * pinch)
		_: return .028 + .60 * smoothstep(.28, .77, growth + .19 * broad)


static func _paint_thatch(pixels: PackedByteArray, size: Vector2i, bounds: Rect2,
		placement: Transform3D, form: Dictionary) -> void:
	var along := Vector2(placement.basis.x.x, placement.basis.x.z)
	var radius: float = form.thatch * along.length()
	var lean: float = form.lean
	along = along.normalized()
	var across := along.orthogonal()
	var center := Vector2(placement.origin.x, placement.origin.z) + along * radius * lean * .20
	var metre := Vector2(size) / bounds.size
	var pixel_center := (center - bounds.position) * metre
	var half_span := Vector2.ONE * radius * metre
	var begin := Vector2i((pixel_center - half_span).floor()).clamp(Vector2i.ZERO, size)
	var end := Vector2i((pixel_center + half_span).ceil()).clamp(Vector2i.ZERO, size)
	for y in range(begin.y, end.y):
		for x in range(begin.x, end.x):
			var delta := (Vector2(x + .5, y + .5) - pixel_center) / metre
			var along_distance := delta.dot(along)
			var across_distance := delta.dot(across) * (1.12 + .45 * lean)
			var distance := Vector2(along_distance, across_distance).length() / radius
			var matt: float = (1.0 - smoothstep(.08, 1.0, distance)) * form.stain
			var contact: float = 1.0 - smoothstep(.04, .31, distance)
			var index := (y * size.x + x) * 2
			pixels[index] += roundi((255 - pixels[index]) * matt)
			pixels[index + 1] = maxi(pixels[index + 1], roundi(255 * contact))


static func _make_clump(form: Dictionary, material: ShaderMaterial) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = form.seed
	var geometry := GrowthMesh.new()
	for blade in form.blades:
		var height: float = rng.randf_range(form.height.x, form.height.y)
		var reach: float = rng.randf_range(form.reach.x, form.reach.y)
		var origin := _leaf_origin(rng, form.spread)
		var bearing := rng.randf_range(-PI, PI)
		if rng.randf() < form.lean:
			bearing = rng.randfn(-.28, .74)
			origin.x += form.spread * .12
		var along := Vector3(cos(bearing), 0.0, sin(bearing))
		var across := along.cross(Vector3.UP)
		var end_drop := height * rng.randf_range(.10, .51)
		var ending := along * reach + across * rng.randf_range(-.039, .039)
		var first := origin + along * reach * .19 + Vector3.UP * (height * rng.randf_range(.61, .92))
		var second := origin + along * reach * .58 + Vector3.UP * (height * rng.randf_range(1.19, 1.47))
		var tip := origin + ending + Vector3.UP * (height - end_drop)
		var width: float = rng.randf_range(form.width.x, form.width.y)
		var tone := rng.randf_range(.81, 1.17)
		var dry: bool = rng.randf() < form.dry
		var tip_color: Color = form.green_tip
		if dry:
			tip_color = Color("#a1875e").lerp(Color("#bba879"), rng.randf())
		var body: Color = form.body
		var roots: Color = form.base
		geometry.ribbon(_spline(origin, first, second, tip, 5), across,
				PackedFloat32Array([.29, .79, .99, .87, .51, .025]), width,
				roots * tone, body * tone, tip_color * tone, rng.randf_range(-1.03, .96), .26)
	for sheath in 4:
		var origin := _leaf_origin(rng, form.spread * .87)
		var bearing := rng.randf_range(-PI, PI)
		var along := Vector3(cos(bearing), 0, sin(bearing))
		var run := rng.randf_range(.069, .119)
		var top := rng.randf_range(.025, .049)
		geometry.ribbon(_spline(origin, origin + Vector3.UP * top,
				origin + along * run * .52 + Vector3.UP * top, origin + along * run, 4),
				along.cross(Vector3.UP), PackedFloat32Array([.48, .94, .83, .51, .025]),
				rng.randf_range(.005, .010), Color("#655c3d"), Color("#9b895e"), Color("#b4a47b"), .44, .16)
	for seed_head in form.stalks:
		_make_seed_stalk(geometry, _leaf_origin(rng, form.spread * .53), rng)
	return geometry.commit(material)


static func _leaf_origin(rng: RandomNumberGenerator, spread: float) -> Vector3:
	var offset := rng.randfn(.0, spread * .42)
	var cross := rng.randfn(.0, spread * .34)
	return Vector3(clampf(offset, -spread, spread), -.003, clampf(cross, -spread * .8, spread * .8))


static func _make_seed_stalk(geometry: GrowthMesh, root: Vector3, rng: RandomNumberGenerator) -> void:
	var bearing := rng.randfn(-.18, .86)
	var along := Vector3(cos(bearing), 0.0, sin(bearing))
	var across := along.cross(Vector3.UP)
	var height := rng.randf_range(.307, .333)
	var reach := rng.randf_range(.121, .183)
	var shoulder := root + Vector3.UP * (height * .79) + along * .029
	var arch := root + Vector3.UP * (height * 1.16) + along * (reach * .54)
	var end := root + Vector3.UP * (height * .88) + along * reach
	var spine := _spline(root, shoulder, arch, end, 10)
	var neck := PackedFloat32Array([1.0, .94, .9, .85, .81, .77, .70, .60, .51, .40, .25])
	var root_color := Color("#6a724e")
	var reed_color := Color("#8f8e62")
	var husk_color := Color("#b29a6e")
	geometry.ribbon(spine, across, neck, .0048, root_color, reed_color, husk_color, .08, .55)
	geometry.ribbon(spine, along, neck, .0034, root_color, reed_color, husk_color, .0, .49)

	# Alternate short branchlets hang from the upper rachis with air between the seeds.
	for i in range(6, 11):
		var base := spine[i]
		var side := across * (1.0 if i % 2 == 0 else -1.0)
		var branch := base + side * rng.randf_range(.007, .017) + along * .013
		branch.y -= rng.randf_range(.010, .020)
		var bristle := branch + (branch - base).normalized() * rng.randf_range(.017, .024)
		geometry.ribbon(PackedVector3Array([base, base.lerp(branch, .65), branch, bristle]),
				along, PackedFloat32Array([.88, .68, .47, .08]), .0027,
				reed_color, husk_color, Color("#bba277"), .0, .10)
		var seed_tip := branch.lerp(bristle, .71)
		geometry.ribbon(PackedVector3Array([branch, branch.lerp(seed_tip, .38), seed_tip]),
				side, PackedFloat32Array([.15, 1.0, .10]), rng.randf_range(.0049, .0076),
				Color("#977c58"), Color("#c0a376").lerp(Color("#b39d73"), rng.randf()),
				Color("#b59a6b"), .1, .65)


static func _spline(start: Vector3, first: Vector3, second: Vector3, tip: Vector3,
		steps: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	for point in range(steps + 1):
		result.append(start.bezier_interpolate(first, second, tip, float(point) / steps))
	return result


class GrowthMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var red_green := PackedVector2Array()
	var blue_flex := PackedVector2Array()
	var faces := PackedInt32Array()

	func ribbon(spine: PackedVector3Array, initial_width_axis: Vector3, profile: PackedFloat32Array,
			width: float, base: Color, body: Color, tip: Color, twist: float, fold: float) -> void:
		var first := points.size()
		var last := spine.size() - 1
		for i in spine.size():
			var t := float(i) / last
			var tangent := (spine[mini(last, i + 1)] - spine[maxi(0, i - 1)]).normalized()
			var across := (initial_width_axis - tangent * initial_width_axis.dot(tangent)).normalized()
			if across.length_squared() < .001:
				across = tangent.cross(Vector3.UP).normalized()
			across = across.rotated(tangent, t * twist)
			var normal := across.cross(tangent).normalized()
			var half: float = width * profile[i] * .5
			var midpoint := spine[i]
			points.append(midpoint - across * half)
			points.append(midpoint + normal * half * fold)
			points.append(midpoint + across * half)
			normals.append((normal - across * fold).normalized())
			normals.append(normal)
			normals.append((normal + across * fold).normalized())
			var tint := base.lerp(body, smoothstep(.01, .49, t)).lerp(tip, smoothstep(.66, 1.0, t))
			var flex := clampf((midpoint.y - .008) / .32, 0.0, 1.0)
			for brightness: float in [.958, 1.0, .977]:
				red_green.append(Vector2(tint.r, tint.g) * brightness)
				blue_flex.append(Vector2(tint.b * brightness, flex))
			if i < last:
				var a := first + 3 * i
				faces.append_array(PackedInt32Array([a, a + 1, a + 3, a + 1, a + 4, a + 3,
						a + 1, a + 2, a + 4, a + 2, a + 5, a + 4]))

	func commit(material: ShaderMaterial) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		var channels := []
		channels.resize(Mesh.ARRAY_MAX)
		channels[Mesh.ARRAY_VERTEX] = points
		channels[Mesh.ARRAY_NORMAL] = normals
		channels[Mesh.ARRAY_TEX_UV] = red_green
		channels[Mesh.ARRAY_TEX_UV2] = blue_flex
		channels[Mesh.ARRAY_INDEX] = faces
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, channels)
		mesh.surface_set_material(0, material)
		return mesh
