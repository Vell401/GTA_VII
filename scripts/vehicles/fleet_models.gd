extends RefCounted

## Procedural municipal and light-commercial vehicles.
const RUBBER := Color("#222630")
const TRIM := Color("#303a43")
const GLASS := Color("#43667a")
const GLASS_LIGHT := Color("#557e91")
const SILVER := Color("#b7c8ca")
const DAYLIGHT := Color("#edf8ee")
const AMBER := Color("#ffad43")
const BRAKE := Color("#ab313b00")


static func catalog() -> Array[Dictionary]:
	var specifications := [
		{
			"id": "harbor_van", "name": "Harbor Parcel Van", "kind": "van",
			"length": 5.38, "width": 1.99, "height": 2.43, "radius": 0.364,
			"axles": Vector2(-1.60, 1.50), "belt": 1.04,
			"cabin": Vector4(-1.82, 2.53, -0.98, 2.46),
			"paint": Color("#e8eee8"), "accent": Color("#198b86"),
		},
		{
			"id": "sunline_taxi", "name": "Sunline Taxi", "kind": "taxi",
			"length": 4.67, "width": 1.84, "height": 1.66, "radius": 0.328,
			"axles": Vector2(-1.38, 1.36), "belt": 0.91,
			"cabin": Vector4(-1.18, 1.46, -0.66, 0.83),
			"paint": Color("#f3b432"), "accent": Color("#33373a"),
		},
		{
			"id": "breakwater_pickup", "name": "Breakwater Pickup", "kind": "pickup",
			"length": 5.16, "width": 2.02, "height": 1.83, "radius": 0.392,
			"axles": Vector2(-1.53, 1.52), "belt": 1.15,
			"cabin": Vector4(-1.13, 0.70, -0.66, 0.61),
			"paint": Color("#aa5140"), "accent": Color("#543732"),
		},
		{
			"id": "headland_crossover", "name": "Headland Crossover", "kind": "crossover",
			"length": 4.59, "width": 1.96, "height": 1.83, "radius": 0.365,
			"axles": Vector2(-1.32, 1.32), "belt": 1.04,
			"cabin": Vector4(-1.26, 2.05, -0.77, 1.74),
			"paint": Color("#658f79"), "accent": Color("#d9d3b8"),
		},
	]
	var result: Array[Dictionary] = []
	for specification: Dictionary in specifications:
		var wheel_positions := PackedVector3Array()
		for axle: float in [specification.axles.x, specification.axles.y]:
			for side: float in [-1.0, 1.0]:
				wheel_positions.append(Vector3(side * (specification.width * 0.5 - 0.10), specification.radius, axle))
		result.append({
			"id": specification.id, "name": specification.name,
			"body": _body(specification), "wheel": _wheel(specification.radius, specification.kind),
			"wheel_positions": wheel_positions, "radius": specification.radius,
			"length": specification.length, "width": specification.width, "height": specification.height,
		})
	return result


static func _surface(marked := false) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.46
	if marked:
		var trim := ShaderMaterial.new()
		trim.shader = preload("res://scripts/vehicles/vehicle_trim.gdshader")
		trim.set_shader_parameter("livery", preload("res://scripts/vehicles/fleet_markings.png"))
		surface.set_material(trim)
	else:
		surface.set_material(material)
	return surface


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	surface.set_uv(Vector2(0.98, 0.95))
	var normal := (b - a).cross(c - a).normalized()
	surface.set_color(tint)
	surface.set_normal(normal)
	for point: Vector3 in [a, c, b]:
		surface.add_vertex(point)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, reverse := false) -> void:
	if reverse:
		_quad(surface, d, c, b, a, tint)
		return
	_triangle(surface, a, b, c, tint)
	_triangle(surface, a, c, d, tint)


static func _shell(surface: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array, tint: Color) -> void:
	_quad(surface, upper[3], upper[2], upper[1], upper[0], tint.lightened(0.10))
	_quad(surface, lower[0], lower[1], lower[2], lower[3], tint.darkened(0.18))
	for index in 4:
		var next := (index + 1) % 4
		_quad(surface, lower[next], lower[index], upper[index], upper[next], tint)


static func _rectangle(x: float, y: float, front: float, rear: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-x, y, front), Vector3(x, y, front), Vector3(x, y, rear), Vector3(-x, y, rear)])


static func _box(surface: SurfaceTool, center: Vector3, size: Vector3, tint: Color) -> void:
	var half := size * 0.5
	var lower := _rectangle(half.x, center.y - half.y, center.z - half.z, center.z + half.z)
	var upper := _rectangle(half.x, center.y + half.y, center.z - half.z, center.z + half.z)
	for index in 4:
		lower[index].x += center.x
		upper[index].x += center.x
	_shell(surface, lower, upper, tint)


# Pixel rectangles within the shared livery atlas. All other body faces sample
# its white gutter, so the markings stay in the same draw as the paint.
static func _decal(surface: SurfaceTool, center: Vector3, right: Vector3, up: Vector3, region: Rect2) -> void:
	var normal := right.cross(up).normalized()
	surface.set_normal(normal)
	surface.set_color(Color.WHITE)
	for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1),
			Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
		surface.set_uv((region.position + uv * region.size) / Vector2(512, 256))
		surface.add_vertex(center + right * (uv.x - 0.5) + up * (0.5 - uv.y))


static func _deck_height(z: float, end: float, belt: float, kind: String) -> float:
	var slope := 0.13 if kind == "taxi" else 0.075
	return belt - slope * smoothstep(end - 1.05, end, -z) - slope * 0.46 * smoothstep(end - 0.61, end, z)


static func _rounded_cabin(surface: SurfaceTool, base: PackedVector3Array, roof: PackedVector3Array, paint: Color) -> void:
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for i in 4:
		for neighbor: int in [posmod(i - 1, 4), (i + 1) % 4]:
			lower.append(base[i] + base[i].direction_to(base[neighbor]) * 0.13)
			upper.append(roof[i] + roof[i].direction_to(roof[neighbor]) * 0.13)
	for i in 8:
		var j := (i + 1) % 8
		_quad(surface, lower[j], lower[i], upper[i], upper[j], paint)
		if i >= 1 and i < 7:
			_triangle(surface, upper[0], upper[j], upper[i], paint)


static func _body(spec: Dictionary) -> ArrayMesh:
	var surface := _surface(true)
	var glass := _surface()
	var x: float = spec.width * 0.5 - 0.025
	var end: float = spec.length * 0.5 - 0.09
	var belt: float = spec.belt
	var radius: float = spec.radius
	var paint: Color = spec.paint
	var accent: Color = spec.accent
	var kind: String = spec.kind
	var floor := radius * 0.66
	var opening := radius + 0.075
	var contour := PackedVector2Array([Vector2(-end, floor)])
	for axle: float in [spec.axles.x, spec.axles.y]:
		var cutoff := asin((floor - radius) / opening)
		for index in 9:
			var angle := lerpf(PI - cutoff, cutoff, index / 8.0)
			contour.append(Vector2(axle + cos(angle) * opening, radius + sin(angle) * opening))
	contour.append(Vector2(end, floor))
	for index in range(contour.size() - 1):
		var a := contour[index]
		var b := contour[index + 1]
		var near_wheel := absf(a.x - b.x) < opening * 0.55
		var xa := _body_width(x, a.x, end)
		var xb := _body_width(x, b.x, end)
		var ya := _deck_height(a.x, end, belt, kind)
		var yb := _deck_height(b.x, end, belt, kind)
		_quad(surface, Vector3(-xa * 0.86, ya, a.x), Vector3(-xb * 0.86, yb, b.x), Vector3(xb * 0.86, yb, b.x), Vector3(xa * 0.86, ya, a.x), paint.lightened(0.12))
		if not near_wheel:
			_quad(surface, Vector3(-xa, a.y, a.x), Vector3(xa, a.y, a.x), Vector3(xb, b.y, b.x), Vector3(-xb, b.y, b.x), TRIM)
		for side: float in [-1.0, 1.0]:
			_quad(surface, Vector3(side * xa, a.y, a.x), Vector3(side * xa * 0.965, ya - 0.074, a.x), Vector3(side * xb * 0.965, yb - 0.074, b.x), Vector3(side * xb, b.y, b.x), paint, side < 0.0)
			_quad(surface, Vector3(side * xa * 0.965, ya - 0.074, a.x), Vector3(side * xa * 0.86, ya, a.x),
				Vector3(side * xb * 0.86, yb, b.x), Vector3(side * xb * 0.965, yb - 0.074, b.x), paint, side < 0.0)
			if near_wheel:
				_quad(surface, Vector3(side * (xa + 0.013), a.y, a.x), Vector3(side * (xa + 0.005), a.y + 0.068, a.x), Vector3(side * (xb + 0.005), b.y + 0.068, b.x), Vector3(side * (xb + 0.013), b.y, b.x), TRIM, side < 0.0)
	var end_x := _body_width(x, end, end)
	for side: float in [-1.0, 1.0]:
		var z := side * end
		var deck := _deck_height(z, end, belt, kind)
		_quad(surface, Vector3(-end_x, floor, z), Vector3(end_x, floor, z), Vector3(end_x * 0.965, deck - 0.074, z), Vector3(-end_x * 0.965, deck - 0.074, z), paint, side < 0.0)
		_quad(surface, Vector3(-end_x * 0.965, deck - 0.074, z), Vector3(end_x * 0.965, deck - 0.074, z),
			Vector3(end_x * 0.86, deck, z), Vector3(-end_x * 0.86, deck, z), paint, side < 0)
		_box(surface, Vector3(0, floor + 0.12, z), Vector3(end_x * 2.0, 0.19, 0.18), TRIM)
		_box(surface, Vector3(0, floor + 0.15, z + side * 0.095), Vector3(0.319, 0.166, 0.013), TRIM)
		var plate := ["van", "taxi", "pickup", "crossover"].find(kind)
		_decal(surface, Vector3(0, floor + 0.15, z + side * 0.104), Vector3.RIGHT * side * 0.307, Vector3.UP * 0.152,
			Rect2(plate * 128 + 1, 1, 126, 62))
		_box(surface, Vector3(0, deck - 0.18, z + side * 0.018), Vector3(end_x * 0.94, 0.16, 0.039), accent if side > 0 else TRIM)
		for corner: float in [-1.0, 1.0]:
			var lamp_x := corner * end_x * 0.74
			_box(surface, Vector3(lamp_x, deck - 0.15, z + side * 0.017), Vector3(end_x * 0.36, 0.14, 0.059), BRAKE if side > 0 else DAYLIGHT)
			_box(surface, Vector3(lamp_x + corner * end_x * 0.137, deck - 0.15, z + side * 0.048), Vector3(0.064, 0.088, 0.018), AMBER)
		if side < 0.0:
			for band: int in 3:
				_box(surface, Vector3(0, deck - 0.23 + band * 0.047, z - 0.041), Vector3(end_x * 0.88, 0.013, 0.014), SILVER.darkened(0.42))
	_cabin(surface, glass, spec, x)
	var glazing := ShaderMaterial.new()
	glazing.shader = preload("res://scripts/vehicles/cabin_glass.gdshader")
	glazing.set_shader_parameter("seat_height", spec.height - (0.46 if kind == "van" else 0.33))
	glazing.set_shader_parameter("seat_z", spec.cabin.z + 0.45)
	glazing.set_shader_parameter("half_track", spec.width * 0.22)
	glass.set_material(glazing)
	var body := surface.commit()
	glass.commit(body)
	return body


static func _body_width(width: float, z: float, end: float) -> float:
	return width * (1.0 - 0.09 * smoothstep(end - 0.43, end, absf(z)))


static func _pane(surface: SurfaceTool, panel: PackedVector3Array, interval: Rect2, tint: Color, reverse := false) -> void:
	var left := interval.position.x
	var right := interval.end.x
	var bottom := interval.position.y
	var top := interval.end.y
	var a := panel[0].lerp(panel[1], left)
	var b := panel[0].lerp(panel[1], right)
	var c := panel[3].lerp(panel[2], right)
	var d := panel[3].lerp(panel[2], left)
	_quad(surface, a.lerp(d, bottom), b.lerp(c, bottom), b.lerp(c, top), a.lerp(d, top), tint, reverse)


static func _cabin(surface: SurfaceTool, glass: SurfaceTool, spec: Dictionary, x: float) -> void:
	var profile: Vector4 = spec.cabin
	var kind: String = spec.kind
	var paint: Color = spec.paint
	var accent: Color = spec.accent
	var belt: float = spec.belt
	var roof: float = spec.height - (0.13 if kind == "taxi" else 0.07 if kind == "crossover" else 0.0)
	var roof_width := x * (0.84 if kind == "van" else 0.73)
	var base := _rectangle(x * 0.90, belt - 0.006, profile.x, profile.y)
	var upper := _rectangle(roof_width, roof - 0.055, profile.z, profile.w)
	_rounded_cabin(surface, base, upper, paint)
	_rounded_cabin(surface, upper, _rectangle(roof_width - 0.035, roof, profile.z + 0.04, profile.w - 0.04), accent if kind == "crossover" else paint)
	for side: float in [-1.0, 1.0]:
		var near_index := 0 if side < 0 else 1
		var far_index := 3 if side < 0 else 2
		var offset := Vector3(side * 0.012, 0, 0)
		var panel := PackedVector3Array([base[near_index] + offset, base[far_index] + offset, upper[far_index] + offset, upper[near_index] + offset])
		var raised_panel := panel.duplicate()
		for index in 4:
			raised_panel[index].x += side * 0.003
		var lateral := Vector3(0, 0, -side)
		var door_height := 0.78 if kind == "van" else 0.77
		var ranges: Array[Vector2] = []
		match kind:
			"van":
				ranges = [Vector2(0.09, 0.29)]
			"pickup":
				ranges = [Vector2(0.10, 0.49), Vector2(0.55, 0.88)]
			"crossover":
				ranges = [Vector2(0.08, 0.42), Vector2(0.47, 0.74), Vector2(0.78, 0.91)]
			_:
				ranges = [Vector2(0.09, 0.47), Vector2(0.52, 0.88)]
		for glass_range in ranges:
			_pane(surface, panel, Rect2(glass_range.x, 0.12, glass_range.y - glass_range.x, door_height), TRIM, side > 0.0)
			_pane(glass, raised_panel, Rect2(glass_range.x + 0.012, 0.16, glass_range.y - glass_range.x - 0.024, door_height - 0.075), GLASS_LIGHT if glass_range.x < 0.15 else GLASS, side > 0.0)
			_box(surface, Vector3(side * x * 0.945, belt - 0.078, lerpf(profile.x, profile.y, glass_range.y - 0.046)), Vector3(0.036, 0.027, 0.12), accent)
		_box(surface, Vector3(side * x * 0.95, belt + 0.12, profile.x + 0.36), Vector3(0.24, 0.054, 0.072), TRIM)
		_box(surface, Vector3(side * x * 1.065, belt + 0.16, profile.x + 0.35), Vector3(0.13, 0.103, 0.20), paint.darkened(0.12))
		_box(surface, Vector3(side * x * 1.074, belt + 0.16, profile.x + 0.455), Vector3(0.098, 0.067, 0.011), GLASS_LIGHT)
		var rocker_x := side * (x - 0.015)
		_box(surface, Vector3(rocker_x, spec.radius * 0.78, 0), Vector3(0.065, 0.098, spec.axles.y - spec.axles.x - 2.0 * (spec.radius + 0.1)), TRIM)
		if kind == "van":
			_pane(surface, panel, Rect2(0.36, 0.15, 0.53, 0.63), paint.darkened(0.08), side > 0.0)
			_pane(surface, raised_panel, Rect2(0.38, 0.24, 0.48, 0.11), accent, side > 0.0)
			var label_up := panel[3] - panel[0]
			_decal(surface, panel[0].lerp(panel[1], 0.615).lerp(panel[3].lerp(panel[2], 0.615), 0.52) + offset,
				lateral * 1.54, label_up.normalized() * 0.32, Rect2(1, 73, 254, 55))
		elif kind == "taxi":
			_decal(surface, Vector3(side * x * 0.998, belt - 0.34, -0.24), lateral * 0.76, Vector3.UP * 0.162,
				Rect2(257, 73, 254, 55))
			for tile: int in 12:
				_box(surface, Vector3(side * x * 0.961, belt - 0.155 - (tile % 2) * 0.062, -0.80 + tile * 0.113), Vector3(0.022, 0.062, 0.113), accent)
		elif kind == "crossover":
			_box(surface, Vector3(side * roof_width * 0.81, roof + 0.039, 0.50), Vector3(0.059, 0.062, 1.86), TRIM)
			for z: float in [-0.29, 1.23]:
				_box(surface, Vector3(side * roof_width * 0.81, roof + 0.020, z), Vector3(0.085, 0.040, 0.12), SILVER)
		else:
			_box(surface, Vector3(side * x * 0.80, belt + 0.068, 1.57), Vector3(0.168, 0.137, 1.63), paint)
			_box(surface, Vector3(side * x * 0.80, belt + 0.145, 1.57), Vector3(0.175, 0.027, 1.62), TRIM)
	var fore := Vector3(0, 0, -0.012)
	var aft := -fore
	_pane(glass, PackedVector3Array([base[0] + fore, base[1] + fore, upper[1] + fore, upper[0] + fore]), Rect2(0.06, 0.11, 0.88, 0.78), GLASS_LIGHT, true)
	var rear_panel := PackedVector3Array([base[3] + aft, base[2] + aft, upper[2] + aft, upper[3] + aft])
	if kind == "van":
		_pane(glass, rear_panel, Rect2(0.06, 0.47, 0.40, 0.41), GLASS)
		_pane(glass, rear_panel, Rect2(0.54, 0.47, 0.40, 0.41), GLASS)
		_pane(surface, rear_panel, Rect2(0.495, 0.00, 0.010, 1.00), TRIM)
	else:
		_pane(glass, rear_panel, Rect2(0.12, 0.29, 0.76, 0.58), GLASS)
	if kind == "taxi":
		_box(surface, Vector3(0, roof + 0.052, 0.07), Vector3(0.54, 0.142, 0.25), TRIM)
		_box(surface, Vector3(0, roof + 0.072, 0.07), Vector3(0.47, 0.113, 0.267), DAYLIGHT)
		for side: float in [-1.0, 1.0]:
			_decal(surface, Vector3(0, roof + 0.075, 0.07 + side * 0.136), Vector3.RIGHT * side * 0.285,
				Vector3.UP * 0.102, Rect2(1, 137, 136, 53))
	if kind == "pickup":
		_box(surface, Vector3(0, belt + 0.069, 2.39), Vector3(x * 1.62, 0.14, 0.16), paint)
		_box(surface, Vector3(0, belt + 0.012, 1.53), Vector3(x * 1.51, 0.03, 1.53), TRIM)
		_decal(surface, Vector3(0, belt + 0.071, 2.473), Vector3.RIGHT * 0.88, Vector3.UP * 0.106,
			Rect2(149, 139, 250, 29))
		for stripe: int in 6:
			_box(surface, Vector3((stripe - 2.5) * 0.24, belt + 0.032, 1.53), Vector3(0.026, 0.013, 1.44), TRIM.lightened(0.12))


static func _wheel(radius: float, kind: String) -> ArrayMesh:
	var surface := _surface()
	var half_width := 0.126 if kind == "pickup" else 0.112
	var rings := [
		Vector2(-half_width, radius * 0.56),
		Vector2(-half_width, radius * 0.80),
		Vector2(-half_width * 0.75, radius * 0.95),
		Vector2(-half_width * 0.54, radius),
		Vector2(half_width * 0.54, radius),
		Vector2(half_width * 0.75, radius * 0.95),
		Vector2(half_width, radius * 0.80),
		Vector2(half_width, radius * 0.56),
	]
	const SEGMENTS := 20
	for step in SEGMENTS:
		var start := TAU * step / SEGMENTS
		var finish := TAU * (step + 1) / SEGMENTS
		for ring in range(rings.size() - 1):
			var a: Vector2 = rings[ring]
			var b: Vector2 = rings[ring + 1]
			var shade := RUBBER.lightened(0.035) if ring == 0 or ring == 6 else RUBBER
			if ring == 3 and step % 2 == 0:
				shade = shade.lightened(0.019)
			_quad(surface, _radial(a, start), _radial(a, finish), _radial(b, finish), _radial(b, start), shade)
		for side: float in [-1.0, 1.0]:
			var lip := Vector2(side * (half_width + 0.004), radius * 0.56)
			var inset := Vector2(side * (half_width - 0.009), radius * 0.46)
			_quad(surface, _radial(lip, start), _radial(lip, finish), _radial(inset, finish), _radial(inset, start), SILVER, side < 0.0)
			if side > 0.0:
				_triangle(surface, _radial(inset, start), _radial(inset, finish), Vector3(inset.x, 0, 0), TRIM)
			else:
				_triangle(surface, _radial(inset, finish), _radial(inset, start), Vector3(inset.x, 0, 0), TRIM)
	for side: float in [-1.0, 1.0]:
		var face := side * (half_width + 0.008)
		for spoke: int in 5:
			var angle := TAU * spoke / 5.0
			var root := Vector2(face, radius * 0.13)
			var tip := Vector2(face, radius * 0.47)
			var tint := SILVER if kind != "pickup" else SILVER.darkened(0.29)
			_quad(surface, _radial(root, angle - 0.33), _radial(tip, angle - 0.10), _radial(tip, angle + 0.13), _radial(root, angle + 0.39), tint, side < 0.0)
		for segment: int in 10:
			var hub := Vector2(face + side * 0.008, radius * 0.19)
			var a := _radial(hub, TAU * segment / 10.0)
			var b := _radial(hub, TAU * (segment + 1) / 10.0)
			if side > 0.0:
				_triangle(surface, Vector3(hub.x, 0, 0), a, b, SILVER)
			else:
				_triangle(surface, Vector3(hub.x, 0, 0), b, a, SILVER)
	return surface.commit()


static func _radial(ring: Vector2, angle: float) -> Vector3:
	return Vector3(ring.x, cos(angle) * ring.y, sin(angle) * ring.y)

