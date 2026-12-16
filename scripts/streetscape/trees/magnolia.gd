extends RefCounted

const BOUGHS := 18
const GOLDEN_ANGLE := 2.399963


static func build(builder: Variant, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13183 + 373 * variant
	var top: float = [9.56, 10.91, 8.44, 10.24][variant]
	var reach: float = [3.84, 3.37, 3.62, 3.96][variant]
	var skirt: float = [2.41, 2.83, 2.32, 2.59][variant]
	var lean := Vector3((variant - 1.5) * 0.38, 0.0, rng.randf_range(-0.49, 0.44))
	builder._round(Vector3.UP * 0.17, 0.34, 0.39, 0.26, "bark", 14)
	builder._round(Vector3.UP * ((skirt + 0.34) * 0.5), skirt - 0.34, 0.26, 0.214, "bark", 14)
	for root in 6:
		var turn := root * TAU / 6.0 + rng.randf_range(-0.28, 0.28)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var rise := out * 0.16 + Vector3.UP * rng.randf_range(0.61, 0.94)
		var toe := out * rng.randf_range(0.54, 0.91) + Vector3.UP * 0.042
		builder._pole(rise, toe, 0.129, 0.042, "bark", 6)

	# A single leader holds a broad skirt. Higher limbs turn up and pull
	# closer in towards the crown, leaving an uneven, rounded shoulder.
	var stem: Array[Vector3] = [Vector3.UP * skirt]
	for step in range(1, 6):
		var t := step / 5.0
		var at := Vector3.UP * lerpf(skirt, top, t) + lean * t * t
		at += Vector3(rng.randf_range(-0.16, 0.16), 0.0, rng.randf_range(-0.17, 0.17))
		builder._pole(stem.back() - Vector3.UP * 0.047, at,
				lerpf(0.214, 0.024, t - 0.2), lerpf(0.214, 0.024, t), "bark", 11 - step)
		stem.append(at)
	for i in BOUGHS:
		var t := i / float(BOUGHS - 1)
		var joint := t * 4.12
		var k := floori(joint)
		var base := stem[k].lerp(stem[k + 1], joint - k)
		var angle := variant * 1.72 + i * GOLDEN_ANGLE + rng.randf_range(-0.18, 0.18)
		var out := Vector3(cos(angle), 0, sin(angle))
		var span := reach * (0.87 + 0.13 * sin(t * PI) - 0.42 * pow(t, 3.0))
		span *= rng.randf_range(0.91, 1.09)
		var rise := rng.randf_range(0.47, 1.06) + t * 0.32
		var elbow := base + out * span * 0.48 + Vector3.UP * rise * rng.randf_range(0.22, 0.81)
		var radius := lerpf(0.116, 0.049, t)
		builder._pole(base, elbow, radius, radius * 0.58, "bark", 7)
		for side: int in [-1, 1]:
			var bearing := angle + side * rng.randf_range(0.09, 0.34)
			var direction := Vector3(cos(bearing), 0.0, sin(bearing))
			var end := base + direction * span * rng.randf_range(0.86, 1.08)
			end.y += rise + rng.randf_range(-0.26, 0.25)
			builder._pole(elbow.lerp(base, 0.043), end, radius * 0.53, 0.018, "bark", 5)
			_sprays(builder, rng, elbow, end, bearing, t)
			_flower(builder, rng, end, direction)
	_sprays(builder, rng, stem[4], stem[5], variant * 1.72, 1.0)


static func _sprays(builder: Variant, rng: RandomNumberGenerator, start: Vector3,
		end: Vector3, bearing: float, level: float) -> void:
	for leaf in 14:
		var angle := bearing + leaf * GOLDEN_ANGLE + rng.randf_range(-0.33, 0.33)
		var anchor := start.lerp(end, rng.randf_range(-0.23, 1.02))
		var size := rng.randf_range(1.33, 2.07)
		# Keep the underside above head height along garden paths.
		var height := size * (-0.69 if leaf % 5 == 0 and anchor.y > 3.75 else 0.97)
		var center := anchor + Vector3(-sin(angle) * 0.54, 0.84, cos(angle) * 0.54) * height * 0.5
		var light := level * 0.38 + rng.randf_range(0.07, 0.61)
		var tint := Color("628e97").lerp(Color("c3e3ca"), light)
		builder._leaf_patch(center, angle, size, height, tint, "oak_cards")


static func _flower(builder: Variant, rng: RandomNumberGenerator, end: Vector3, out: Vector3) -> void:
	# Use the untextured foliage surface so the petals sway with the leaves.
	var surface: SurfaceTool = builder._surface("fan_tissue")
	var axis := (Vector3.UP + out * rng.randf_range(0.41, 1.24)).normalized()
	var side := axis.cross(out).normalized()
	var radius := rng.randf_range(0.125, 0.193)
	var spin := rng.randf_range(0, TAU)
	for petal in 9:
		var inner := petal >= 6
		var turn := spin + (petal * TAU / 3.0 + PI / 6.0 if inner else petal * TAU / 6.0)
		var radial := side.rotated(axis, turn)
		var wing := axis.cross(radial) * radius * (0.28 if inner else 0.41)
		var shoulder := end + (radial * (0.38 if inner else 0.56) + axis * 0.32) * radius
		var tip := end + (radial * (0.54 if inner else 1.0) + axis * (0.98 if inner else 0.47)) * radius
		var points := [end, shoulder - wing, shoulder + wing, tip - wing * 0.41, tip + wing * 0.41]
		var normal := (axis - radial * (0.94 if inner else 0.39)).normalized()
		for index: int in [0, 1, 2, 1, 3, 4, 1, 4, 2]:
			surface.set_normal(normal)
			surface.set_uv(Vector2.ZERO)
			surface.set_color(Color("dc9d43") if index == 0 else Color("fff3d4"))
			surface.add_vertex(points[index])
