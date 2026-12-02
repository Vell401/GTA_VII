extends RefCounted

# Body shells share the same construction but each profile has its own stance,
# hood, shoulder, cabin silhouette, and color. Negative Z is forward.
static func catalog() -> Array[Dictionary]:
	return [
		_car("mistral", "Mistral", 4.04, 1.77, 1.51, 0.326, 1.27, Color("#829999"), [
			Vector2(-0.49, 0.73), Vector2(-0.38, 0.97), Vector2(-0.16, 1.01),
			Vector2(0.31, 0.92), Vector2(0.47, 0.83)
		], [Vector2(-1.22, 0.85), Vector2(-0.68, 0.98), Vector2(0.86, 0.99), Vector2(1.47, 0.88)]),
		_car("sundial", "Sundial", 4.78, 1.92, 1.45, 0.351, 1.42, Color("#b2a292"), [
			Vector2(-0.48, 0.68), Vector2(-0.37, 0.94), Vector2(-0.04, 1.0),
			Vector2(0.37, 0.97), Vector2(0.48, 0.85)
		], [Vector2(-1.36, 0.83), Vector2(-0.62, 0.93), Vector2(0.49, 0.90), Vector2(1.56, 0.78)]),
		_car("tamarack", "Tamarack", 4.31, 1.96, 1.27, 0.368, 1.36, Color("#536174"), [
			Vector2(-0.44, 0.71), Vector2(-0.34, 0.93), Vector2(0.19, 1.0),
			Vector2(0.36, 0.91), Vector2(0.48, 0.76)
		], [Vector2(-0.95, 0.72), Vector2(-0.25, 0.86), Vector2(0.37, 0.85), Vector2(1.26, 0.77)])
	]


static func _car(id: String, display_name: String, length: float, width: float, height: float,
		radius: float, wheel_z: float, paint: Color, profile: Array, cabin: Array) -> Dictionary:
	var parked_paint := paint
	paint = Color.WHITE
	var shell := SurfaceTool.new()
	var accents := SurfaceTool.new()
	var windows := SurfaceTool.new()
	for tool: SurfaceTool in [shell, accents, windows]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_width := width * 0.5
	var half_length := length * 0.5
	var arch_radius := radius + 0.082
	var ends := [-half_length, -half_length + 0.12, half_length - 0.14, half_length]
	var stations: Array[float] = [ends[0], ends[1], ends[2], ends[3]]
	for point: Vector2 in profile:
		stations.append(point.x * length)
	for center: float in [-wheel_z, wheel_z]:
		for step in range(13):
			stations.append(center - arch_radius * cos(PI * step / 12.0))
	stations.sort()
	var last: PackedVector3Array
	var previous_z := -INF
	for z in stations:
		if z - previous_z < 0.0001:
			continue
		var lower := 0.23
		var offset := absf(absf(z) - wheel_z)
		if offset <= arch_radius:
			lower = radius + sqrt(maxf(0.0, arch_radius * arch_radius - offset * offset))
		var top := _profile_height(profile, z / length)
		var taper := 1.0 - 0.13 * smoothstep(half_length - 0.31, half_length, absf(z))
		var w := half_width * taper
		var belt := maxf(top - 0.10, lower + 0.025)
		var row := PackedVector3Array([
			Vector3(-w * 0.94, lower, z), Vector3(-w, lower + 0.035, z),
			Vector3(-w, belt, z), Vector3(-w * 0.89, top, z),
			Vector3(0, top + 0.026, z), Vector3(w * 0.89, top, z),
			Vector3(w, belt, z), Vector3(w, lower + 0.035, z),
			Vector3(w * 0.94, lower, z)
		])
		if last.size() > 0:
			for i in range(8):
				var color := paint
				if i == 0 or i == 7:
					color = paint.darkened(0.24)
				var outward := Vector3.UP if i in [3, 4] else Vector3(signf(float(i) - 3.5), 0.4, 0)
				_quad(shell, last[i], row[i], row[i + 1], last[i + 1], outward, color, true)
			_quad(shell, last[0], last[8], row[8], row[0], Vector3.DOWN, paint.darkened(0.68))
		if z == ends[0] or z == ends[3]:
			var center := Vector3(0, (top + lower) * 0.5, z)
			for i in range(row.size()):
				_tri(shell, center, row[i], row[(i + 1) % row.size()], Vector3(0, 0, signf(z)), paint)
		last = row
		previous_z = z

	var canopy: Array[PackedVector3Array] = []
	for i in range(cabin.size()):
		var point: Vector2 = cabin[i]
		var y := _profile_height(profile, point.x / length) + 0.018 if i in [0, 3] else height - (0.036 if i == 1 else 0.018)
		var w := half_width * point.y
		var sill := _profile_height(profile, point.x / length) + 0.012
		canopy.append(PackedVector3Array([
			Vector3(-half_width * point.y, sill, point.x), Vector3(-w * (0.76 if i in [1, 2] else 1.0), y, point.x),
			Vector3(0, y + (0.018 if i in [1, 2] else 0.012), point.x),
			Vector3(w * (0.76 if i in [1, 2] else 1.0), y, point.x), Vector3(half_width * point.y, sill, point.x)
		]))
	var glass := Color("#264450")
	for i in range(3):
		var a := canopy[i]
		var b := canopy[i + 1]
		for j in range(4):
			var facing := [Vector3.LEFT, Vector3.UP, Vector3.UP, Vector3.RIGHT][j] as Vector3
			if j in [1, 2] and i == 1:
				_quad(shell, a[j], b[j], b[j + 1], a[j + 1], facing, paint.lightened(0.09), true)
			else:
				var tint := glass.lightened(0.10) if j in [1, 2] else glass
				_glazed_panel(shell, windows, a[j], b[j], b[j + 1], a[j + 1], facing, paint.darkened(0.34), tint, j in [0, 3] and i == 1)

	var rubber := Color("#222631")
	var trim := Color("#a5adb3")
	var nose := _profile_height(profile, -0.5)
	var tail := _profile_height(profile, 0.5)
	_box(accents, Vector3(0, nose - 0.18, -half_length - 0.002), Vector3(width * (0.47 if id == "mistral" else 0.57), 0.126, 0.020), rubber)
	for stripe in range(3):
		_box(accents, Vector3(0, nose - 0.217 + stripe * 0.034, -half_length - 0.015), Vector3(width * (0.42 if id == "mistral" else 0.53), 0.006, 0.011), trim.darkened(0.36))
	_box(accents, Vector3(0, tail - 0.21, half_length + 0.005), Vector3(0.31, 0.108, 0.025), rubber)
	_box(accents, Vector3(0, tail - 0.21, half_length + 0.022), Vector3(0.24, 0.069, 0.018), Color("#e5d7b8"))
	for side: float in [-1, 1]:
		var lamp_x := side * half_width * 0.60
		var lamp_width := width * (0.18 if id == "mistral" else 0.23)
		var lamp_height := 0.087 if id == "mistral" else 0.055
		_box(accents, Vector3(lamp_x, nose - 0.075, -half_length - 0.004), Vector3(lamp_width + 0.025, lamp_height + 0.024, 0.03), rubber)
		_box(accents, Vector3(lamp_x, nose - 0.071, -half_length - 0.024), Vector3(lamp_width, lamp_height, 0.02), Color("#e0f9fc"))
		_box(accents, Vector3(side * (absf(lamp_x) + lamp_width * 0.32), nose - 0.084, -half_length - 0.036), Vector3(0.044, lamp_height * 0.62, 0.009), Color("#ffb86b"))
		_box(accents, Vector3(lamp_x, tail - 0.088, half_length + 0.007), Vector3(lamp_width + 0.02, 0.094, 0.036), Color("#761c36"))
		_box(accents, Vector3(lamp_x, tail - 0.068, half_length + 0.03), Vector3(lamp_width, 0.034, 0.014), Color("#a9303b00"))
		if id == "tamarack":
			_box(accents, Vector3(side * half_width * 0.59, nose - 0.327, -half_length - 0.005),
				Vector3(0.31, 0.073, 0.021), rubber)
			_box(accents, Vector3(side * half_width * 0.61, tail - 0.32, half_length + 0.008),
				Vector3(0.16, 0.048, 0.041), trim.darkened(0.43))
		elif id == "mistral":
			_box(accents, Vector3(lamp_x, tail - 0.153, half_length + 0.024),
				Vector3(lamp_width * 0.44, 0.106, 0.016), Color("#aa354500"))
		var mirror_z: float = cabin[1].x + 0.05
		var mirror_y := _profile_height(profile, mirror_z / length) + 0.12
		_box(accents, Vector3(side * half_width * 0.95, mirror_y - 0.035, mirror_z), Vector3(0.11, 0.035, 0.057), rubber)
		_box(shell, Vector3(side * half_width * 1.05, mirror_y, mirror_z), Vector3(0.177, 0.086, 0.13), paint)
		_box(accents, Vector3(side * half_width * 1.05, mirror_y, mirror_z + 0.069), Vector3(0.131, 0.052, 0.012), trim)
		var handles := [-0.28] if id == "tamarack" else [-0.29, 0.52]
		for z: float in handles:
			var door_y := _profile_height(profile, z / length) - 0.134
			_box(accents, Vector3(side * half_width, door_y, z), Vector3(0.016, 0.026, 0.12), rubber)
			_box(accents, Vector3(side * (half_width + 0.009), door_y + 0.006, z), Vector3(0.013, 0.014, 0.091), trim)
		var door_edges := [-0.62, 0.63] if id == "tamarack" else [-0.61, 0.20, 0.68]
		for z: float in door_edges:
			var seam_top := _profile_height(profile, z / length) - 0.12
			var seam_y := (seam_top + 0.32) * 0.5
			_box(accents, Vector3(side * (half_width + 0.001), seam_y, z),
				Vector3(0.004, seam_top - 0.32, 0.008), rubber)
		var sill_length := 2.0 * (wheel_z - arch_radius) - 0.07
		_box(accents, Vector3(side * half_width * 0.985, 0.28, 0), Vector3(0.04, 0.044, sill_length), rubber)
		if id == "sundial":
			_box(accents, Vector3(side * half_width, 0.65, 0), Vector3(0.011, 0.012, sill_length), trim)

	var body := ArrayMesh.new()
	_commit(shell, body, 0.34, 0.40)
	_commit(accents, body, 0.48, 0.28)
	_commit(windows, body, 0.24, 0.44)
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://scripts/vehicles/enamel.gdshader")
	enamel.set_shader_parameter("parked_paint", parked_paint)
	body.surface_set_material(0, enamel)
	var trim_material := ShaderMaterial.new()
	trim_material.shader = preload("res://scripts/vehicles/vehicle_trim.gdshader")
	trim_material.set_shader_parameter("metal_fraction", 0.28)
	body.surface_set_material(1, trim_material)
	var glazing := ShaderMaterial.new()
	glazing.shader = preload("res://scripts/vehicles/cabin_glass.gdshader")
	glazing.set_shader_parameter("seat_height", height - 0.23)
	glazing.set_shader_parameter("seat_z", lerpf(cabin[1].x, cabin[2].x, 0.52))
	glazing.set_shader_parameter("half_track", width * 0.22)
	body.surface_set_material(2, glazing)
	var tire_width := width * (0.132 if id == "tamarack" else 0.115)
	var track := half_width - tire_width * 0.43
	var wheel_positions := PackedVector3Array([
		Vector3(-track, radius, -wheel_z), Vector3(track, radius, -wheel_z),
		Vector3(-track, radius, wheel_z), Vector3(track, radius, wheel_z)
	])
	return {
		"id": id, "name": display_name, "body": body, "wheel": _wheel(radius, tire_width, id),
		"wheel_positions": wheel_positions, "radius": radius, "length": length, "width": width, "height": height
	}


static func _profile_height(profile: Array, z: float) -> float:
	for i in range(1, profile.size()):
		var a: Vector2 = profile[i - 1]
		var b: Vector2 = profile[i]
		if z <= b.x:
			return lerpf(a.y, b.y, smoothstep(a.x, b.x, z))
	return profile[-1].y


static func _glazed_panel(shell: SurfaceTool, windows: SurfaceTool, a: Vector3, b: Vector3,
		c: Vector3, d: Vector3, facing: Vector3, paint: Color, glass: Color, pillar: bool) -> void:
	if a.distance_squared_to(d) < 0.00001 and b.distance_squared_to(c) < 0.00001:
		return
	var corners := [a, b, c, d]
	var center := (a + b + c + d) * 0.25
	var inset := PackedVector3Array()
	for corner: Vector3 in corners:
		inset.append(corner.lerp(center, 0.11))
	for i in range(4):
		var next := (i + 1) % 4
		_quad(shell, corners[i], corners[next], inset[next], inset[i], facing, paint)
	if pillar:
		var low := inset[0].lerp(inset[1], 0.56)
		var high := inset[3].lerp(inset[2], 0.56)
		var low_end := inset[0].lerp(inset[1], 0.61)
		var high_end := inset[3].lerp(inset[2], 0.61)
		_quad(windows, inset[0], low, high, inset[3], facing, glass)
		_quad(shell, low, low_end, high_end, high, facing, paint.darkened(0.32))
		_quad(windows, low_end, inset[1], inset[2], high_end, facing, glass.darkened(0.10))
	else:
		if facing == Vector3.UP:
			var left := inset[0].lerp(inset[1], 0.18)
			var right := inset[3].lerp(inset[2], 0.18)
			_quad(windows, inset[0], left, right, inset[3], facing, glass.darkened(0.28))
			_quad(windows, left, inset[1], inset[2], right, facing, glass)
		else:
			_quad(windows, inset[0], inset[1], inset[2], inset[3], facing, glass)


static func _wheel(radius: float, width: float, id: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tire := Color("#23262c")
	var spoke := Color("#a6aebc") if id != "tamarack" else Color("#76808e")
	var rim := radius * (0.66 if id == "mistral" else 0.73)
	var h := width * 0.5
	_lathe(tool, -h, -h * 0.78, radius * 0.83, radius * 0.98, tire, true)
	_lathe(tool, -h * 0.78, -h * 0.63, radius * 0.98, radius, tire, true)
	_lathe(tool, -h * 0.63, h * 0.63, radius, radius, tire, true)
	_lathe(tool, h * 0.63, h * 0.78, radius, radius * 0.98, tire, true)
	_lathe(tool, h * 0.78, h, radius * 0.98, radius * 0.83, tire, true)
	for side: float in [-1, 1]:
		_lathe(tool, side * h, side * h, rim, radius * 0.83, tire, false, side)
		_lathe(tool, side * h, side * (h + 0.008), rim, rim * 0.91, spoke.lightened(0.28), false, side)
		_lathe(tool, side * (h - 0.028), side * (h - 0.028), 0.0, rim, tire.darkened(0.35), false, side)
		_lathe(tool, side * (h + 0.01), side * (h + 0.01), 0.0, rim * 0.245, spoke, false, side)
		var count := 6 if id == "mistral" else 5
		for i in range(count):
			var angle := TAU * i / count
			var x := side * (h + 0.004)
			_quad(tool, _ring_point(x, rim * 0.21, angle - 0.18), _ring_point(x, rim * 0.96, angle + 0.04),
				_ring_point(x, rim * 0.96, angle + 0.19), _ring_point(x, rim * 0.21, angle + 0.31),
				Vector3(side, 0, 0), spoke)
	_commit(tool, mesh, 0.57, 0.33)
	return mesh


static func _lathe(tool: SurfaceTool, x1: float, x2: float, r1: float, r2: float, color: Color,
		smooth: bool, side: float = 0.0) -> void:
	for step in range(20):
		var a := TAU * step / 20.0
		var b := TAU * (step + 1) / 20.0
		var facing := Vector3(side, 0, 0) if side != 0.0 else _ring_point(0, 1, (a + b) / 2.0)
		_quad(tool, _ring_point(x1, r1, a), _ring_point(x2, r2, a), _ring_point(x2, r2, b),
			_ring_point(x1, r1, b), facing, color, smooth)


static func _ring_point(x: float, radius: float, angle: float) -> Vector3:
	return Vector3(x, cos(angle) * radius, sin(angle) * radius)


static func _box(tool: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	for normal: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var tangent := Vector3.RIGHT if absf(normal.x) < 0.5 else Vector3.UP
		var bitangent := normal.cross(tangent)
		var a := center + normal * half
		var u := tangent * half
		var v := bitangent * half
		_quad(tool, a - u - v, a + u - v, a + u + v, a - u + v, normal, color)


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3,
		color: Color, smooth: bool = false) -> void:
	_tri(tool, a, b, c, facing, color, smooth)
	_tri(tool, a, c, d, facing, color, smooth)


static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3,
		color: Color, smooth: bool = false) -> void:
	var area := (b - a).cross(c - a)
	if area.length_squared() < 0.00000000001:
		return
	tool.set_smooth_group(0 if smooth else -1)
	tool.set_color(color)
	tool.add_vertex(a)
	if area.dot(facing) > 0.0:
		tool.add_vertex(c)
		tool.add_vertex(b)
	else:
		tool.add_vertex(b)
		tool.add_vertex(c)


static func _commit(tool: SurfaceTool, mesh: ArrayMesh, roughness: float, metallic: float) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.metallic = metallic
	tool.set_material(material)
	tool.generate_normals()
	tool.index()
	tool.commit(mesh)
