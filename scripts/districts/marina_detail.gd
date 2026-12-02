extends RefCounted

const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const Fabric := preload("res://scripts/districts/public_fabric.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const CREAM := Color("#ede2c6")
const TEAL := Color("#226163")
const INK := Color("#263b43")
const COPPER := Color("#b75a3d")
const ROPE := Color("#cabe93")
const WOOD := Color("#9b6445")
const CHALK := Color("#ddc9a6")


static func deck(p: Pieces, anchor: Vector3) -> void:
	var weathered := Surfaces.timber()
	var narrow := Surfaces.timber(true)
	_deck_piece(p.group, anchor + Vector3.UP * 0.018, Vector2(111.95, 13.95), weathered)
	for slot in 6:
		var foot := anchor + Vector3(-48.0 + slot * 19.0, 0.022, -26.0)
		_deck_piece(p.group, foot, Vector2(2.71, 39.92), narrow)
		var cleat := foot + Vector3(-0.88, 0.24, 16.65)
		_cleat(p, cleat, Vector3.FORWARD)
		_cleat(p, foot + Vector3(0.92, 0.23, -15.95), Vector3.FORWARD)
		_meter(p, foot + Vector3(1.23, -0.02, 17.45), slot + 1)
		for x: float in [-1.34, 1.34]:
			p.box(foot + Vector3(x, -0.07, 0), Vector3(0.08, 0.18, 39.65), INK)
		for n in 7:
			var float_at := foot + Vector3(0, -0.28, -16.9 + n * 5.57)
			p.box(float_at, Vector3(2.5, 0.42, 4.12), INK)
			for x: float in [-1.38, 1.38]:
				p.box(float_at + Vector3(x, 0.43, 0), Vector3(0.11, 0.10, 1.9), WOOD)
	var pavilion := anchor + Vector3(-19.1, 0.015, 3.5)
	_shelter(p, pavilion)
	for x: float in [-41.0, 12.2, 33.3, 46.0]:
		var at := anchor + Vector3(x, 0.02, 3.25)
		_bench(p, at)
		_lifebuoy(p, at + Vector3(-2.44, 0, 1.12))
	for x: float in [-43.6, -33.2, -7.2, 23.4, 44.1, 52.1]:
		var at := anchor + Vector3(x, 0.02, -5.84)
		p.box(at + Vector3.UP * 0.54, Vector3(0.17, 1.08, 0.19), TEAL, true)
		p.box(at + Vector3.UP * 1.06, Vector3(0.24, 0.085, 0.23), CREAM)
		_lifebuoy(p, at)
	for x: float in [-49.5, -30.5, 8.65, 26.65, 45.65]:
		var at := anchor + Vector3(x, 0.08, -6.5)
		var y := 0.98
		p.box(at + Vector3.UP * y, Vector3(4.8, 0.14, 0.13), TEAL, true)
		for side: float in [-2.4, 2.4]:
			p.box(at + Vector3(side, y * 0.5, 0), Vector3(0.15, y, 0.14), TEAL, true)
	_coil(p, anchor + Vector3(-6.7, 0.024, -4.65))
	_coil(p, anchor + Vector3(14.2, 0.024, 5.36))


static func boat(p: Pieces, at: Vector3, index: int, finger_x: float, deck_height: float) -> void:
	var length := 7.6 + posmod(index, 4) * 0.8
	var sailboat := posmod(index, 3) == 1
	var stern := length * 0.41
	var bow := -length * 0.46
	for side: float in [-1.0, 1.0]:
		var line := 1.22 * side
		var rail_tips := [
			at + Vector3(0.25 * side, 1.58, bow + 0.17),
			at + Vector3(0.97 * side, 1.45, bow + 1.43),
			at + Vector3(1.26 * side, 1.42, bow + 2.25),
			at + Vector3(line, 1.40, length * 0.18),
			at + Vector3(line * 0.91, 1.40, stern),
		]
		for n in rail_tips.size():
			var cap: Vector3 = rail_tips[n]
			p.beam(cap - Vector3.UP * 0.40, cap, 0.038, CREAM)
			if n > 0:
				p.beam(rail_tips[n - 1], cap, 0.038, CREAM)
		var light_tint := Color("#c54d3d") if side < 0 else Color("#459675")
		p.box(at + Vector3(0.99 * side, 1.42, -1.0), Vector3(0.075, 0.11, 0.21), light_tint)
		var window := at + Vector3(0.956 * side, 1.38, -0.24)
		for j in range(3):
			p.box(window + Vector3(0, 0, j * 0.70 - 0.59), Vector3(0.027, 0.25, 0.54), Color("#3d626b"))
		p.beam(at + Vector3(0.23 * side, 1.61, bow + 0.39), at + Vector3(line, 1.46, 0.33), 0.017, ROPE)
	var cleat_bow := at + Vector3(0.0, 1.13, bow + 0.40)
	var side_to_dock := signf(finger_x - at.x)
	var cleat_stern := at + Vector3(side_to_dock * 0.79, 1.12, stern)
	_cleat(p, cleat_bow, Vector3.BACK)
	_cleat(p, cleat_stern, Vector3.BACK)
	_line(p, cleat_bow, Vector3(finger_x - side_to_dock * 0.94, deck_height + 0.16, cleat_bow.z - 1.82), 0.30)
	_line(p, cleat_stern, Vector3(finger_x - side_to_dock * 0.94, deck_height + 0.15, cleat_stern.z + 1.17), 0.17)
	for z: float in [-0.92, 1.8]:
		var fender := at + Vector3(1.34 * side_to_dock, 0.80, z)
		p.drum(fender, 0.21, 0.54, Color("#536777"))
		p.beam(fender + Vector3.UP * 0.26, fender - Vector3(0.12 * side_to_dock, -0.61, 0), 0.022, ROPE)
	var roof := at + Vector3(0, 1.62, -0.3)
	if sailboat:
		var cap := at + Vector3(0, 5.72, 0.05)
		for end: Vector3 in [at + Vector3(-1.15, 1.22, 0.51), at + Vector3(1.15, 1.22, 0.51),
				at + Vector3(0, 1.37, bow + 0.22), at + Vector3(0, 1.43, stern)]:
			p.beam(cap, end, 0.021, ROPE)
		p.drum(cap - Vector3.UP * 0.02, 0.11, 0.15, CREAM)
		p.beam(at + Vector3(-0.67, 3.59, 0.11), at + Vector3(0.67, 3.59, 0.11), 0.04, CREAM)
		var pennant := SurfaceTool.new()
		pennant.begin(Mesh.PRIMITIVE_TRIANGLES)
		Fabric.triangle(pennant, cap + Vector3.UP * 0.035, cap - Vector3.UP * 0.20,
				cap + Vector3(0.87, -0.15, 0.05), COPPER)
		Fabric.mesh(p, pennant)
	else:
		p.box(roof + Vector3(0, 0.12, 0.34), Vector3(1.86, 0.20, 1.83), CREAM)
		p.box(roof + Vector3(0, -0.24, -1.47), Vector3(1.61, 0.28, 0.065), Color("#2f5364"))
		p.beam(roof + Vector3(0.72, 0.20, 0.67), roof + Vector3(0.67, 1.23, 0.49), 0.039, TEAL)
		p.box(at + Vector3(0, 1.12, stern - 0.22), Vector3(1.8, 0.21, 0.56), CREAM)
		p.box(at + Vector3(0.0, 0.85, stern + 0.81), Vector3(0.44, 0.74, 0.48), INK)


static func _deck_piece(parent: Node3D, at: Vector3, size: Vector2, material: ShaderMaterial) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = material
	var part := MeshInstance3D.new()
	part.mesh = plane
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


static func _shelter(p: Pieces, at: Vector3) -> void:
	const WIDTH := 10.1
	const DEPTH := 4.75
	for x: float in [-4.6, 0.0, 4.6]:
		for z: float in [-2.04, 2.04]:
			var post := at + Vector3(x, 0, z)
			p.box(post + Vector3.UP * 1.33, Vector3(0.17, 2.67, 0.17), TEAL, true)
			p.box(post + Vector3.UP * 0.13, Vector3(0.22, 0.27, 0.22), INK)
			p.beam(post + Vector3.UP * 2.17, post + Vector3(0, 2.65, -signf(z) * 0.75), 0.086, WOOD)
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var a := at + Vector3(-WIDTH * 0.5, 3.24, 0.0)
		var b := a + Vector3.RIGHT * WIDTH
		var c := b + Vector3(0, -0.58, DEPTH * 0.55 * side)
		var d := a + Vector3(0, -0.58, DEPTH * 0.55 * side)
		Fabric.quad(roof, a, b, c, d, TEAL)
		p.beam(c - Vector3.UP * 0.04, d - Vector3.UP * 0.04, 0.12, CHALK)
		for n in 20:
			var shift := Vector3.RIGHT * ((n + 0.5) * WIDTH / 20.0)
			p.beam(a + shift + Vector3.UP * 0.034, d + shift + Vector3.UP * 0.034, 0.036, Color("#30716f"))
	Fabric.mesh(p, roof)
	p.box(at + Vector3(0, 2.57, -2.29), Vector3(6.7, 0.43, 0.13), CREAM)
	_label(p, at + Vector3(0, 2.57, -2.37), "JUNIPER SAILING CLUB", PI, 0.0098, INK)
	for x: float in [-2.91, 2.91]:
		_bench(p, at + Vector3(x, 0, 0.81))
		var lamp := at + Vector3(x, 2.65, 0.09)
		p.drum(lamp, 0.18, 0.51, INK)
		p.drum(lamp - Vector3.UP * 0.26, 0.25, 0.12, Color("#fbe6ab"))
	var chart := at + Vector3(1.58, 0, -1.22)
	p.box(chart + Vector3.UP * 0.58, Vector3(0.78, 1.16, 0.57), WOOD, true)
	p.box(chart + Vector3.UP * 1.18, Vector3(0.88, 0.08, 0.66), TEAL)
	_label(p, chart + Vector3(0, 0.94, -0.296), "TIDES", PI, 0.0058, CREAM)


static func _label(p: Pieces, at: Vector3, title: String, yaw: float, pixel: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 56
	label.pixel_size = pixel
	label.modulate = tint
	label.outline_size = 0
	label.position = at
	label.rotation.y = yaw
	p.group.add_child(label)


static func _bench(p: Pieces, at: Vector3) -> void:
	for side: float in [-1.15, 1.15]:
		p.box(at + Vector3(side, 0.25, 0), Vector3(0.12, 0.50, 0.57), INK)
		p.box(at + Vector3(side, 0.63, 0.24), Vector3(0.11, 0.74, 0.13), TEAL)
	for j in 5:
		p.box(at + Vector3(0, 0.48, (j - 2) * 0.108), Vector3(2.78, 0.072, 0.094), WOOD)
		p.box(at + Vector3(0, 0.61 + j * 0.082, 0.25), Vector3(2.78, 0.056, 0.064), WOOD.lightened(j * 0.033))
	p.box(at + Vector3(0, 0.44, 0), Vector3(2.7, 0.09, 0.49), WOOD, true)


static func _cleat(p: Pieces, at: Vector3, direction: Vector3) -> void:
	p.box(at, Vector3(0.16, 0.067, 0.29), INK, false, direction)
	p.box(at + Vector3.UP * 0.10, Vector3(0.083, 0.11, 0.085), INK, false, direction)
	p.box(at + Vector3.UP * 0.162, Vector3(0.077, 0.086, 0.36), INK, false, direction)


static func _line(p: Pieces, a: Vector3, b: Vector3, sag: float) -> void:
	var previous := a
	for i in range(1, 8):
		var t := i / 7.0
		var next := a.lerp(b, t) - Vector3.UP * sin(t * PI) * sag
		p.beam(previous, next, 0.035, ROPE)
		previous = next


static func _coil(p: Pieces, at: Vector3) -> void:
	var previous := at + Vector3(0.09, 0.03, 0)
	for i in range(1, 50):
		var theta := i * TAU / 13.0
		var radius := 0.09 + i * 0.0046
		var next := at + Vector3(cos(theta) * radius, 0.031, sin(theta) * radius)
		p.beam(previous, next, 0.044, ROPE)
		previous = next


static func _lifebuoy(p: Pieces, at: Vector3) -> void:
	var point := at + Vector3(0, 0.88, -0.128)
	p.box(at + Vector3.UP * 0.66, Vector3(0.14, 1.29, 0.15), TEAL, true)
	var previous := point + Vector3(0.33, 0, 0)
	for i in range(1, 21):
		var angle := i * TAU / 20.0
		var next := point + Vector3(cos(angle), sin(angle), 0) * 0.33
		p.beam(previous, next, 0.102, CREAM if i % 5 <= 1 else COPPER)
		previous = next


static func _meter(p: Pieces, at: Vector3, number: int) -> void:
	p.box(at + Vector3.UP * 0.49, Vector3(0.24, 0.98, 0.27), TEAL, true)
	p.box(at + Vector3.UP * 1.0, Vector3(0.27, 0.12, 0.29), CREAM)
	_label(p, at + Vector3(0, 0.82, 0.14), "%02d" % number, 0.0, 0.0039, CREAM)
