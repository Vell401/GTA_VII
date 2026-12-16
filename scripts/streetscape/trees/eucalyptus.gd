extends RefCounted

const SIDES := 16
const FLARE := 0.46
const CHEST := 2.85


static func build(builder: Variant, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5393 + 317 * variant
	var top: float = [18.12, 20.86, 19.58, 22.05][variant]
	var split: float = [4.26, 6.85, 5.11, 6.12][variant]
	var span: float = [3.51, 3.13, 4.05, 3.67][variant]
	var angle := 0.41 + 1.79 * variant
	var axis := Vector3(cos(angle), 0.0, sin(angle))
	var side := axis.cross(Vector3.UP)
	var lean := side * rng.randf_range(0.68, 1.90) + axis * rng.randf_range(-0.90, 0.63)
	var fork := Vector3.UP * split - side * 0.28 + axis * rng.randf_range(-0.39, 0.33)
	_trunk(builder, rng, fork)
	# Unequal leaders turn back towards the light above the first fork.
	for i in 2:
		var outward := axis if i == 0 else -axis
		var rise := top - split - i * rng.randf_range(1.59, 3.67)
		var stem := [fork - Vector3.UP * 0.18]
		var radii := [0.202, 0.17, 0.13, 0.091, 0.062, 0.026]
		for step in range(1, 6):
			var t := step / 5.0
			var reach := sin(t * 3.17) * 0.77 + t * (0.72 + i * 0.78)
			var point := fork + outward * reach + lean * t * t + Vector3.UP * rise * t
			point += side * rng.randf_range(-0.43, 0.43) + outward * rng.randf_range(-0.31, 0.31)
			var direction: Vector3 = (point - stem.back()).normalized()
			builder._pole(stem.back() - direction * 0.044, point + direction * 0.044,
					radii[step - 1], radii[step], "light_bark", 11 - step)
			stem.append(point)
		for level in 6:
			var t := level / 5.0
			var joint := lerpf(0.34, 3.96, t)
			var k := floori(joint)
			var base: Vector3 = stem[k].lerp(stem[k + 1], joint - k)
			var bearing := angle + i * PI + (level % 2 - 0.5) * 1.93 + rng.randf_range(-0.57, 0.57)
			var end := fork + lean * t * t + Vector3(cos(bearing), 0.0, sin(bearing)) * span * (
					0.82 + sin(t * PI) * 0.22 + rng.randf_range(-0.11, 0.11))
			end.y = base.y + rise * rng.randf_range(0.135, 0.197)
			_bough(builder, rng, base, end, bearing, lerpf(0.115, 0.048, t))
		_sprays(builder, rng, stem[4], stem[5], angle + i * PI)


static func _trunk(builder: Variant, rng: RandomNumberGenerator, fork: Vector3) -> void:
	builder._round(Vector3.UP * (FLARE * 0.5), FLARE, 0.47, 0.326, "light_bark", SIDES)
	builder._round(Vector3.UP * ((FLARE + CHEST) * 0.5), CHEST - FLARE, 0.326, 0.278, "light_bark", SIDES)
	builder._pole(Vector3.UP * (CHEST - 0.08), fork, 0.278, 0.241, "light_bark", SIDES)
	for root in 6:
		var turn := root * TAU / 6.0 + rng.randf_range(-0.27, 0.27)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var start := out * 0.20 + Vector3.UP * rng.randf_range(0.61, 1.02)
		var end := out * rng.randf_range(0.59, 0.88) + Vector3.UP * 0.032
		builder._pole(start, end, 0.114, 0.034, "light_bark", 6)
	# Old bark lifts away in narrow ribbons, exposing the smooth trunk.
	var bark: SurfaceTool = builder._surface("bark")
	for face in SIDES:
		if rng.randf() < 0.28:
			continue
		var angle := (face + 0.5) * TAU / SIDES
		var normal := Vector3(cos(angle), 0.0, sin(angle))
		var across := normal.cross(Vector3.UP)
		var height := rng.randf_range(0.37, 1.63)
		var y := rng.randf_range(FLARE, CHEST - height)
		var width := rng.randf_range(0.012, 0.038)
		var strip: Array[Vector3] = []
		for row in 5:
			var t := row / 4.0
			var h := y + t * height
			var radius := lerpf(0.326, 0.278, (h - FLARE) / (CHEST - FLARE)) * cos(PI / SIDES)
			var center := Vector3.UP * h + normal * (radius + 0.004 + 0.041 * pow(1.0 - t, 6.0))
			center += across * rng.randf_range(-0.014, 0.014)
			var half := width * (0.17 + sin(t * PI) * 0.86)
			strip.append(center - across * half)
			strip.append(center + across * half)
			if row > 0:
				for index: int in [0, 1, 2, 1, 3, 2]:
					bark.set_normal(normal)
					bark.add_vertex(strip[2 * (row - 1) + index])


static func _bough(builder: Variant, rng: RandomNumberGenerator, base: Vector3,
		end: Vector3, bearing: float, radius: float) -> void:
	var side := Vector3(-sin(bearing), 0.0, cos(bearing))
	var crook := base.lerp(end, 0.40) + side * rng.randf_range(-0.58, 0.58)
	crook.y += rng.randf_range(-0.83, 0.21)
	var knee := crook.lerp(end, 0.57) + side * rng.randf_range(-0.29, 0.29)
	knee.y += rng.randf_range(0.05, 0.47)
	builder._pole(base, crook.lerp(knee, 0.05), radius, radius * 0.76, "light_bark", 7)
	builder._pole(crook.lerp(base, 0.05), knee.lerp(end, 0.06), radius * 0.76, radius * 0.44, "light_bark", 6)
	builder._pole(knee.lerp(crook, 0.04), end, radius * 0.46, 0.016, "light_bark", 5)
	for branch: int in [-1, 1]:
		var start := crook.lerp(knee, rng.randf_range(0.12, 0.88))
		var tip := start.lerp(end, rng.randf_range(0.44, 0.95)) + side * branch * rng.randf_range(0.72, 1.53)
		tip.y += rng.randf_range(-0.31, 0.79)
		builder._pole(start, tip, radius * 0.41, 0.014, "light_bark", 5)
		_sprays(builder, rng, start, tip, bearing + branch * 0.64)
	_sprays(builder, rng, knee, end, bearing)


static func _sprays(builder: Variant, rng: RandomNumberGenerator, start: Vector3,
		tip: Vector3, bearing: float) -> void:
	for leaf in 14:
		var angle := bearing + leaf * 2.399963 + rng.randf_range(-0.27, 0.27)
		var anchor := start.lerp(tip, rng.randf_range(0.21, 1.0))
		var hanging := leaf % 3 == 0
		var height := rng.randf_range(0.93, 2.21) * (-1.0 if hanging else 1.0)
		var width := rng.randf_range(0.60, 1.02) if hanging else rng.randf_range(0.94, 1.58)
		var light := clampf((anchor.y - 7.0) * 0.037 + rng.randf_range(0.11, 0.62), 0.0, 1.0)
		var tint := Color("829ebd").lerp(Color("c1ddfc"), light)
		var rise := _spray(builder, anchor, angle, width, height, tint)
		# The outer tips arch over and carry narrower leaves back down.
		if leaf % 3 == 2:
			var turn := angle + PI + 0.84 * sin(angle * 2.3)
			_spray(builder, anchor + rise * 0.73, turn, width * 0.62, -height * 0.92, tint)


static func _spray(builder: Variant, anchor: Vector3, angle: float, width: float,
		height: float, tint: Color) -> Vector3:
	# Signed height keeps the foot of a drooping spray attached to the twig.
	var rise := Vector3(-sin(angle) * 0.54, 0.84, cos(angle) * 0.54).normalized() * height
	builder._leaf_patch(anchor + rise * 0.5, angle, width, height, tint, "oak_cards")
	return rise
