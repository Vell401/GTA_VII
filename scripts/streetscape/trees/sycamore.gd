extends RefCounted

const SIDES := 16
const CHEST_RADIUS := 0.57
const FORK_RADIUS := 0.51


static func build(builder: Variant, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8279 + 199 * variant
	var fork: float = [2.78, 3.17, 2.62, 3.02][variant]
	var reach: float = [6.14, 5.82, 6.42, 6.08][variant]
	var top: float = [13.95, 15.36, 13.53, 14.82][variant]
	var lean := Vector3((variant - 1.5) * 0.59, 0.0, 0.47)
	_trunk(builder, rng, fork)
	# Three leaders share a low fork. Their high points and lateral limbs
	# alternate so the outline stays broken when seen down a boulevard.
	for i in 3:
		var angle := variant * 1.74 + i * TAU / 3.0 + rng.randf_range(-0.15, 0.15)
		var heading := Vector3(cos(angle), 0.0, sin(angle))
		var side := heading.cross(Vector3.UP)
		var origin := Vector3.UP * (fork - 0.29)
		var shoulder := heading * 0.86 + Vector3.UP * (fork + 1.23 + i * 0.35)
		var middle := heading * 1.44 + side * rng.randf_range(-0.45, 0.45)
		middle += Vector3.UP * (fork + 3.44 + i * 0.62)
		var upper := heading * 2.05 + side * rng.randf_range(-0.68, 0.68) + lean * 0.62
		upper += Vector3.UP * (top * 0.71 - i * 0.55)
		var tip := heading * 1.22 + lean + Vector3.UP * (top - i * rng.randf_range(0.44, 1.05))
		builder._pole(origin, shoulder.lerp(middle, 0.05), 0.35, 0.27, "bark", 10)
		builder._pole(shoulder.lerp(origin, 0.07), middle.lerp(upper, 0.04), 0.27, 0.18, "bark", 9)
		builder._pole(middle.lerp(shoulder, 0.05), upper.lerp(tip, 0.02), 0.18, 0.12, "bark", 7)
		_bough(builder, rng, upper, tip, angle, 0.12)
		var starts := [origin.lerp(shoulder, 0.72), shoulder.lerp(middle, 0.32),
				shoulder.lerp(middle, 0.84), middle.lerp(upper, 0.58), upper]
		for level in starts.size():
			var azimuth := angle + (0.50 if level % 2 == 0 else -0.51) + rng.randf_range(-0.19, 0.19)
			var span := reach * rng.randf_range(0.87, 1.05) * (0.74 if level == 4 else 1.0)
			var end := Vector3(cos(azimuth), 0.0, sin(azimuth)) * span
			end += lean * level * 0.21 + Vector3.UP * (lerpf(fork + 1.85, top - 1.71, level / 4.0)
					+ rng.randf_range(-0.49, 0.42) + (i - 1) * 0.35)
			_bough(builder, rng, starts[level], end, azimuth, 0.151 - 0.019 * level)


static func _trunk(builder: Variant, rng: RandomNumberGenerator, fork: float) -> void:
	builder._round(Vector3.UP * 0.25, 0.50, 0.76, CHEST_RADIUS, "bark", SIDES)
	builder._round(Vector3.UP * (0.50 + fork) * 0.5, fork - 0.50, CHEST_RADIUS, FORK_RADIUS, "bark", SIDES)
	for root in 7:
		var angle := root * TAU / 7.0 + rng.randf_range(-0.17, 0.17)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var rise := out * 0.36 + Vector3.UP * rng.randf_range(0.74, 1.36)
		var knee := out * rng.randf_range(0.68, 0.84) + Vector3.UP * 0.15
		var end := out * rng.randf_range(1.10, 1.56) + Vector3.UP * 0.027
		end += out.cross(Vector3.UP) * rng.randf_range(-0.29, 0.29)
		builder._pole(rise, knee, 0.19, 0.16, "bark", 7)
		builder._pole(knee.lerp(rise, 0.08), end, 0.157, 0.027, "bark", 6)
	# Small islands of exposed pale bark follow the sloping trunk facets.
	var bark: SurfaceTool = builder._surface("light_bark")
	var band_height := (fork - 0.58) / 3.0
	for face in SIDES:
		var angle := (face + 0.5) * TAU / SIDES
		var normal := Vector3(cos(angle), 0.0, sin(angle))
		var across := normal.cross(Vector3.UP)
		for band in 3:
			if rng.randf() < 0.26:
				continue
			var height := rng.randf_range(0.09, 0.37)
			var width := rng.randf_range(0.031, 0.088)
			var y := 0.54 + band_height * band + rng.randf() * (band_height - height)
			var offset := rng.randf_range(width - 0.096, 0.096 - width)
			var outline := [Vector2(rng.randf_range(-0.52, 0.22), 0), Vector2(0.75, 0.18),
					Vector2(1, rng.randf_range(0.42, 0.82)), Vector2(rng.randf_range(-0.3, 0.49), 1),
					Vector2(-1, rng.randf_range(0.55, 0.89)), Vector2(-0.76, 0.25)]
			for index: int in [0, 1, 2, 0, 2, 4, 2, 3, 4, 0, 4, 5]:
				var point: Vector2 = outline[index]
				var h := y + point.y * height
				var radius := lerpf(CHEST_RADIUS, FORK_RADIUS, (h - 0.5) / (fork - 0.5))
				bark.set_normal(normal)
				bark.add_vertex(normal * (radius * cos(PI / SIDES) + 0.003)
						+ across * (offset + point.x * width) + Vector3.UP * h)


static func _bough(builder: Variant, rng: RandomNumberGenerator, base: Vector3,
		tip: Vector3, angle: float, radius: float) -> void:
	var side := Vector3(-sin(angle), 0.0, cos(angle))
	var elbow := base.lerp(tip, 0.51) + side * rng.randf_range(-0.61, 0.61)
	elbow += Vector3.UP * rng.randf_range(-0.39, 0.36)
	builder._pole(base, elbow.lerp(tip, 0.04), radius, radius * 0.63, "bark", 7)
	builder._pole(elbow.lerp(base, 0.04), tip, radius * 0.64, 0.024, "bark", 5)
	for fork in [-1, 0, 1]:
		var end := tip
		if fork != 0:
			end = elbow.lerp(tip, rng.randf_range(0.24, 0.83))
			end += side * fork * rng.randf_range(0.99, 1.76) + Vector3.UP * rng.randf_range(-0.4, 0.86)
			builder._pole(elbow, end, radius * 0.45, 0.019, "bark", 5)
		# Group each spray around its own twig. Lower, interior sprays stay cool.
		for leaf in 11:
			var turn := angle + leaf * 2.399963 + rng.randf_range(-0.24, 0.24)
			var at := elbow.lerp(end, rng.randf_range(0.24, 1.09))
			at += Vector3(cos(turn), rng.randf_range(0.60, 1.99), sin(turn)) * 0.54
			var size := rng.randf_range(1.67, 2.64)
			var light := clampf((at.y - 4.0) * 0.046 + rng.randf_range(0.08, 0.57), 0.0, 1.0)
			var tint := Color("a6c494").lerp(Color("fff7c9"), light)
			builder._leaf_patch(at, turn - PI / 2.0, size, size * 0.94, tint, "oak_cards")
