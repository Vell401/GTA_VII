extends RefCounted

const Geometry := preload("res://scripts/buildings/building_builder.gd").Geometry
const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")

const PRECAST := Color("#b4b1a3")
const ARRIS := Color("#c8c4b5")
const WEB := Color("#56716e")
const FLANGE := Color("#3d5656")
const ZINC := Color("#94a19a")
const BEARING := Color("#444c4a")


class Frame:
	var concrete := Geometry.new()
	var steel := Geometry.new()
	var lenses: Geometry
	var lamps: Array[Dictionary] = []

	func lens(at: Vector3, size: Vector3) -> void:
		if lenses == null:
			lenses = Geometry.new()
		lenses.box(at, size, Color.WHITE)

	func light(at: Vector3, beam: Vector3, reach: float) -> void:
		lamps.append({"at": at, "beam": beam, "scale": reach / 20.0, "boulevard": false})


var concrete_finish := StandardMaterial3D.new()
var steel_finish := StandardMaterial3D.new()
var lens_finish := ShaderMaterial.new()


func _init() -> void:
	concrete_finish.vertex_color_use_as_albedo = true
	concrete_finish.vertex_color_is_srgb = true
	concrete_finish.roughness = 0.88
	Surfaces.triplanar_normal(concrete_finish, Surfaces.QUAY_CONCRETE_NORMAL, 0.56, 0.23)
	steel_finish.vertex_color_use_as_albedo = true
	steel_finish.vertex_color_is_srgb = true
	steel_finish.metallic = 0.24
	steel_finish.roughness = 0.56
	lens_finish.shader = preload("res://shaders/street_lamp_lens.gdshader")
	lens_finish.set_shader_parameter("lens_tint", Color("#e8ddbf"))
	lens_finish.set_shader_parameter("day_emission", 0.075)


func finish(frame: Frame, parent: Node3D, title: String) -> void:
	var mesh := frame.concrete.finish(concrete_finish)
	frame.steel.surface.set_material(steel_finish)
	frame.steel.surface.index()
	frame.steel.surface.commit(mesh)
	if frame.lenses != null:
		frame.lenses.surface.set_material(lens_finish)
		frame.lenses.surface.index()
		frame.lenses.surface.commit(mesh)
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = mesh
	parent.add_child(instance)


# The upper faces follow the running rails. The soffit deepens over the bearings.
static func guide_span(frame: Frame, start_x: float, end_x: float, y: float, z: float, track: float) -> void:
	var length := end_x - start_x
	var haunch := minf(6.6, length * 0.25)
	var xs := PackedFloat32Array([start_x + 0.05, start_x + haunch, end_x - haunch, end_x - 0.05])
	var depths := PackedFloat32Array([0.94, 0.58, 0.58, 0.94])
	for side: int in [-1, 1]:
		for i in 3:
			var a := Vector3(xs[i], y - 0.99 - depths[i] * 0.5, z + side * track)
			var b := Vector3(xs[i + 1], y - 0.99 - depths[i + 1] * 0.5, a.z)
			_girder(frame.concrete, a, b, Vector2(0.82, depths[i]), Vector2(0.82, depths[i + 1]), PRECAST)
			a.y -= depths[i] * 0.5
			b.y -= depths[i + 1] * 0.5
			_girder(frame.concrete, a, b, Vector2(1.05, 0.15), Vector2(1.05, 0.15), ARRIS)

	var middle := Vector3((start_x + end_x) * 0.5, y, z)
	frame.steel.box(middle + Vector3.UP * 0.44, Vector3(length - 0.10, 0.20, 1.21), WEB)
	frame.steel.box(middle - Vector3.UP * 0.83, Vector3(length - 0.08, 0.29, 0.66), FLANGE)
	var panels := maxi(2, roundi(length / 6.3))
	for side: int in [-1, 1]:
		var rail := middle + Vector3(0, 1.50, side * 0.55)
		frame.steel.box(rail, Vector3(length - 0.09, 0.085, 0.080), ZINC)
	for i in panels:
		var at := Vector3(lerpf(start_x, end_x, (i + 0.5) / panels), y, z)
		frame.steel.box(at - Vector3.UP * 0.98, Vector3(0.29, 0.26, 5.18), WEB)
		frame.steel.box(at - Vector3.UP * 0.24, Vector3(0.22, 1.43, 0.49), WEB)
		for side: int in [-1, 1]:
			frame.steel.box(at + Vector3(0, 1.00, side * 0.55), Vector3(0.09, 1.0, 0.075), ZINC)


static func guide_bent(frame: Frame, at: Vector3, track: float, ground: float, cabinet: bool) -> void:
	frame.concrete.box(at - Vector3.UP * 3.32, Vector3(1.75, 0.76, 1.46), PRECAST)
	for side: int in [-1, 1]:
		var a := at + Vector3(0, -3.32, side * 0.34)
		var b := at + Vector3(0, -2.38, side * (track + 0.40))
		_girder(frame.concrete, a, b, Vector2(1.73, 1.22), Vector2(1.44, 0.52), PRECAST)
		var seat := at + Vector3(0, -2.26, side * track)
		frame.concrete.box(seat, Vector3(1.65, 0.19, 1.16), ARRIS)
		frame.steel.box(seat + Vector3.UP * 0.17, Vector3(1.32, 0.16, 0.82), BEARING)
		frame.steel.box(seat + Vector3.UP * 0.28, Vector3(1.48, 0.085, 0.99), ZINC)
	if cabinet:
		var door := Vector3(at.x, ground + 1.68, at.z - 0.73)
		frame.steel.box(door, Vector3(0.85, 1.22, 0.33), FLANGE)
		frame.steel.box(door - Vector3.BACK * 0.185, Vector3(0.73, 1.06, 0.065), ZINC)
		frame.steel.box(door + Vector3(0.23, -0.07, -0.235), Vector3(0.065, 0.17, 0.045), BEARING)
		for i in 3:
			frame.steel.box(door + Vector3(0, 0.34 - i * 0.085, -0.225), Vector3(0.43, 0.032, 0.030), WEB)


static func platform(frame: Frame, pieces: Pieces, origin: Vector3, side: int, bents: Array) -> void:
	var out := Vector3.BACK * side
	var edge := origin + out * 9.40
	var top := edge - Vector3.UP * 0.60
	var sill := edge - Vector3.UP * 2.17
	frame.steel.box(top, Vector3(65.8, 0.24, 0.43), FLANGE)
	frame.steel.box(sill, Vector3(65.8, 0.23, 0.56), FLANGE)
	# The inner girder and floor beams support the edge next to the train.
	frame.concrete.box(origin + out * 4.95 - Vector3.UP * 0.96, Vector3(65.66, 0.90, 0.61), PRECAST)
	frame.concrete.box(origin + out * 4.95 - Vector3.UP * 1.39, Vector3(65.78, 0.17, 0.79), ARRIS)
	for i in 12:
		var knot := top + Vector3.RIGHT * (-32.89 + i * 5.98)
		frame.steel.box(knot - out * 2.25 - Vector3.UP * 0.20, Vector3(0.24, 0.45, 4.80), WEB)
		frame.steel.box(knot - out * 2.25 - Vector3.UP * 0.43, Vector3(0.36, 0.095, 4.83), FLANGE)
		if i == 11:
			break
		var valley := knot + Vector3(2.99, sill.y - top.y, 0)
		_strut(frame.steel, knot, valley, 0.23, 0.23, WEB)
		_strut(frame.steel, valley, knot + Vector3.RIGHT * 5.98, 0.23, 0.23, WEB)
		var plate := valley + Vector3.UP * 0.12 + out * 0.12
		_gusset(frame.steel, plate, side)
	# The soffit panels stop at the edge beams. Narrow rebates separate the pours.
	for bay in 11:
		var center := origin + Vector3.RIGHT * (-29.9 + bay * 5.98)
		frame.concrete.box(center + out * 7.18 - Vector3.UP * 0.545, Vector3(5.77, 0.11, 3.70), ARRIS)
		if bay % 3 == 1:
			var tray := center + out * 6.15 - Vector3.UP * 0.80
			frame.steel.box(tray, Vector3(4.36, 0.20, 0.58), ZINC)
			for end: float in [-1.76, 1.76]:
				frame.steel.box(tray + Vector3(end, 0.02, 0), Vector3(0.12, 0.32, 0.65), FLANGE)
			var diffuser := tray - Vector3.UP * 0.12
			frame.lens(diffuser, Vector3(2.84, 0.07, 0.36))
			if bay == 1:
				frame.light(diffuser - Vector3.UP * 0.09, Vector3.DOWN + out * 0.48, 16.0)
	for x_value: float in bents:
		var axis := origin + Vector3.RIGHT * x_value
		_platform_bent(frame, pieces, axis, side)
	for endpoint: float in [-32.83, 32.83]:
		var closing := origin + Vector3.RIGHT * endpoint - Vector3.UP * 0.87
		frame.steel.box(closing + out * 7.17, Vector3(0.22, 0.58, 4.79), WEB)
		_strut(frame.steel, closing + out * 5.03, closing + out * 9.40 - Vector3.UP * 1.27, 0.21, 0.20, FLANGE)


static func _platform_bent(frame: Frame, pieces: Pieces, axis: Vector3, side: int) -> void:
	var out := Vector3.BACK * side
	# The shaft sits on the curb side of the footway, beyond the two traffic lanes.
	var column := axis + out * 11.84
	var grade := Terrain.surface_at(column.x, column.z) + 0.26
	var shoulder := column.y - 3.56
	pieces.box(Vector3(column.x, (shoulder + grade) * 0.5, column.z),
			Vector3(1.12, shoulder - grade, 0.90), PRECAST, true)
	var foot := Vector3(column.x, grade + 0.20, column.z)
	pieces.box(foot, Vector3(1.38, 0.47, 1.13), PRECAST, true)
	frame.concrete.box(foot + Vector3.UP * 0.27, Vector3(1.22, 0.12, 1.02), ARRIS)
	var neck := column - Vector3.UP * 3.77
	var elbow := axis + out * 9.22 - Vector3.UP * 2.72
	var nose := axis + out * 4.60 - Vector3.UP * 1.84
	_girder(frame.concrete, neck, elbow, Vector2(1.30, 1.35), Vector2(1.50, 0.65), PRECAST)
	_girder(frame.concrete, elbow, nose, Vector2(1.50, 0.65), Vector2(1.07, 0.49), PRECAST)
	for seat_z: float in [4.95, 9.4]:
		var seat := axis + out * seat_z - Vector3.UP * (2.38 if seat_z > 8.0 else 1.57)
		frame.steel.box(seat, Vector3(1.15, 0.14, 0.72), BEARING)
		frame.steel.box(seat + Vector3.UP * 0.085, Vector3(1.29, 0.075, 0.83), ZINC)
	var pipe_z := column.z + side * 0.52
	var outlet := Vector3(column.x + 0.31, grade + 0.62, pipe_z)
	var head := Vector3(outlet.x, shoulder + 0.22, pipe_z)
	frame.steel.rod(outlet, head, 0.097, ZINC, 7)
	var runoff := axis + Vector3(0.31, -2.29, side * 9.57)
	frame.steel.rod(head, runoff, 0.097, ZINC, 7)
	for fraction: float in [0.20, 0.77]:
		frame.steel.box(outlet.lerp(head, fraction), Vector3(0.26, 0.085, 0.23), FLANGE)


static func open_guard(frame: Frame, pieces: Pieces, a: Vector3, b: Vector3, out: Vector3) -> void:
	var run := b - a
	var mid := (a + b) * 0.5
	var length := run.length()
	pieces.box(mid + Vector3.UP * 0.17, Vector3(0.21, 0.34, length), PRECAST, true, run)
	pieces.box(mid + Vector3.UP * 1.13, Vector3(0.12, 0.13, length), FLANGE, true, run)
	_strut(frame.steel, a + Vector3.UP * 0.70, b + Vector3.UP * 0.70, 0.064, 0.074, ZINC)
	var bays := ceili(length / 2.55)
	for i in range(bays + 1):
		var at := a.lerp(b, (0.055 + (length - 0.11) * i / bays) / length)
		frame.steel.box(at + Vector3.UP * 0.73, Vector3(0.095, 0.80, 0.095), WEB)
		frame.steel.box(at + Vector3.UP * 0.35, Vector3(0.18, 0.08, 0.17), ZINC)
		if i % 4 == 1 and i < bays:
			var panel := at + run.normalized() * (length / bays * 0.5) + out * 0.03
			_strut(frame.steel, panel - run.normalized() * 0.82 + Vector3.UP * 0.66,
					panel + run.normalized() * 0.82 + Vector3.UP * 0.66, 0.055, 0.45, WEB)


static func stair(frame: Frame, start: Vector3, top: Vector3, side: float) -> void:
	var along := top - start
	var out := Vector3.BACK * side
	for edge: float in [-1.76, 1.76]:
		var toe := Vector3(0, -0.33, edge)
		_girder(frame.steel, start + toe, top + toe, Vector2(0.17, 0.50), Vector2(0.17, 0.50), WEB)
		_girder(frame.steel, start + toe - Vector3.UP * 0.23, top + toe - Vector3.UP * 0.23,
				Vector2(0.32, 0.10), Vector2(0.32, 0.10), FLANGE)
		for splice: float in [0.32, 0.66]:
			var plate := start.lerp(top, splice) + toe + Vector3.BACK * signf(edge) * 0.102
			_girder(frame.steel, plate - along * 0.012, plate + along * 0.012,
					Vector2(0.08, 0.37), Vector2(0.08, 0.37), ZINC)
	for anchor: float in [0.035, 0.36, 0.68, 0.985]:
		var foot := start.lerp(top, anchor) + out * 1.76
		frame.steel.box(foot + Vector3.UP * 1.47, Vector3(0.105, 3.04, 0.12), FLANGE)
		frame.steel.box(foot + Vector3.UP * 1.05, Vector3(0.16, 0.24, 0.17), ZINC)
		var arm := foot + Vector3.UP * 2.95
		frame.steel.box(arm - out * 0.38, Vector3(0.11, 0.12, 0.85), WEB)
		var hood := arm - out * 0.81
		frame.steel.box(hood, Vector3(0.69, 0.16, 0.35), FLANGE)
		var lens := hood - Vector3.UP * 0.10
		frame.lens(lens, Vector3(0.59, 0.09, 0.27))
		frame.light(lens - Vector3.UP * 0.11, Vector3(0.30, -1.0, -side * 0.34), 11.6)
	for dx: float in [-1.68, 1.68]:
		var beam := top + Vector3.RIGHT * dx - Vector3.UP * 0.62
		var a := beam - out * 7.84
		var b := beam + out * (1.72 if dx > 0 else -1.80)
		_girder(frame.steel, a - Vector3.UP * 0.53, b, Vector2(0.30, 1.65), Vector2(0.28, 0.52), WEB)
		_strut(frame.steel, a - Vector3.UP * 1.33, b - Vector3.UP * 0.24, 0.49, 0.12, FLANGE)


static func _gusset(steel: Geometry, at: Vector3, side: int) -> void:
	var a := at + Vector3(-0.49, 0.23, side * 0.035)
	var b := at + Vector3(0.49, 0.23, side * 0.035)
	var c := at + Vector3(0.19, -0.18, side * 0.035)
	var d := at + Vector3(-0.19, -0.18, side * 0.035)
	if side == 1:
		steel.quad(a, b, c, d, ZINC)
	else:
		steel.quad(d, c, b, a, ZINC)
	for dx: float in [-0.20, 0.20]:
		steel.box(at + Vector3(dx, 0.11, side * 0.045), Vector3(0.084, 0.084, 0.06), BEARING)


# Vertical end faces keep a level seat when the depth or slope changes.
static func _girder(g: Geometry, a: Vector3, b: Vector3, size_a: Vector2, size_b: Vector2, tint: Color) -> void:
	var across := Vector3.UP.cross(b - a).normalized()
	var ar := across * size_a.x * 0.5
	var br := across * size_b.x * 0.5
	var au := Vector3.UP * size_a.y * 0.5
	var bu := Vector3.UP * size_b.y * 0.5
	var n0 := a - ar - au
	var n1 := a + ar - au
	var n2 := a + ar + au
	var n3 := a - ar + au
	var f0 := b - br - bu
	var f1 := b + br - bu
	var f2 := b + br + bu
	var f3 := b - br + bu
	g.quad(n0, n1, n2, n3, tint)
	g.quad(f1, f0, f3, f2, tint)
	g.quad(f0, n0, n3, f3, tint)
	g.quad(n1, f1, f2, n2, tint)
	g.quad(n3, n2, f2, f3, tint)
	g.quad(f0, f1, n1, n0, tint)


static func _strut(g: Geometry, a: Vector3, b: Vector3, width: float, height: float, tint: Color) -> void:
	var section := Vector2(width, height)
	_girder(g, a, b, section, section, tint)
