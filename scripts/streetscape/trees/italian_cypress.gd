extends RefCounted


static func build(builder: Variant, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7027 + 233 * variant
	var height: float = [15.1, 13.4, 17.6, 16.2][variant]
	var radius: float = [1.37, 1.46, 1.53, 1.24][variant]
	var skirt: float = [1.31, 1.04, 1.54, 1.17][variant]
	var lean := Vector3((variant - 1.5) * 0.12, 0, rng.randf_range(-0.15, 0.15))
	var axis := Vector3.UP + lean / height
	builder._round(Vector3.UP * 0.16, 0.32, 0.25, 0.177, "bark", 12)
	builder._pole(Vector3.UP * 0.31, axis * 2.1, 0.177, 0.15, "bark", 12)
	builder._pole(axis * 2.09, axis * (height - 1.0), 0.15, 0.016, "bark", 8)
	for root in 5:
		var turn := root * TAU / 5.0 + rng.randf_range(-0.21, 0.21)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var rise := out * 0.10 + Vector3.UP * rng.randf_range(0.39, 0.69)
		var toe := out * rng.randf_range(0.32, 0.47) + Vector3.UP * 0.026
		builder._pole(rise, toe, 0.086, 0.025, "bark", 5)

	# Long upright shoots spiral around the leader. Each one carries several
	# short sprays, with cooler, denser foliage behind the sunlit tips.
	var count := roundi((height - skirt - 1.6) / 0.18)
	for i in count:
		var y := lerpf(skirt, height - 1.6, i / float(count - 1)) + rng.randf_range(-0.07, 0.07)
		var t := (y - skirt) / (height - skirt)
		var angle := i * 2.399963 + rng.randf_range(-0.23, 0.23)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var length := minf(rng.randf_range(1.69, 2.51), (height - y) * 0.79)
		var reach := radius * rng.randf_range(0.88, 1.07)
		var foot := axis * y + out * reach * _profile(t) * 0.39
		var end := axis * (y + length) + out * reach * _profile(t + length / (height - skirt)) * 0.58
		builder._pole(axis * (y - 0.55), foot, lerpf(0.065, 0.025, t), 0.014, "bark", 5)
		_spray(builder, foot, end, out, reach * _profile(t) * 0.94, Color("91ad9e"))
		for j in 8:
			var u := (j + rng.randf_range(0.03, 0.97)) / 9.0
			var at := foot.lerp(end, u)
			var span := reach * _profile((at.y - skirt) / (height - skirt))
			var turn := angle + (1.0 if j % 2 == 0 else -1.0) * rng.randf_range(0.04, 1.37)
			var size := span * rng.randf_range(0.69, 0.92)
			var tint := Color("9bbda7").lerp(Color("e5efb9"), 0.25 * t + rng.randf_range(0.02, 0.71))
			at += (Vector3(cos(turn), 0.0, sin(turn)) * 0.24 + Vector3.UP * 0.32) * size
			builder._leaf_patch(at, turn - PI / 2.0, size * rng.randf_range(0.68, 0.91),
					size, tint, "pine_cards")

	# Crossed fans follow the central stem right up to a single narrow point.
	var levels := ceili(height - skirt)
	for level in levels:
		var y := lerpf(skirt - 0.21, height - 1.67, level / float(levels - 1))
		var width := radius * _profile((y - skirt) / (height - skirt)) * 1.28
		for fan in 4:
			var turn := level * 2.399963 + fan * PI / 4.0
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var tip := minf(y + 2.33, height - fan * 0.07)
			_spray(builder, axis * y, axis * tip, out, width, Color("adc8a5"))


static func _profile(t: float) -> float:
	var base := 0.56 + 0.44 * smoothstep(0.0, 0.16, t)
	var taper := pow(maxf(0.0, (t - 0.51) / 0.49), 1.57)
	return base * (1.0 - 0.12 * smoothstep(0.29, 0.68, t) - 0.88 * taper)


static func _spray(builder: Variant, foot: Vector3, tip: Vector3, out: Vector3,
		width: float, tint: Color) -> void:
	var side := out.cross(Vector3.UP) * width * 0.5
	var mid := foot.lerp(tip, 0.5) + out * width * 0.19
	var points := [tip - side * 0.47, tip + side * 0.47, foot - side, foot + side, mid]
	var uvs := [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE, Vector2(0.5, 0.5)]
	var surface: SurfaceTool = builder._surface("pine_cards")
	for i: int in [0, 1, 4, 1, 3, 4, 3, 2, 4, 2, 0, 4]:
		surface.set_normal((out + Vector3.UP + (points[i] - mid) * 0.29).normalized())
		surface.set_uv(uvs[i])
		surface.set_color(tint)
		surface.add_vertex(points[i])
