extends Node3D

const Paving := preload("res://scripts/world/paving_styles.gd")
const TERRAZZO := Color("#c4ab90")
const Pieces := preload("res://scripts/world/model_pieces.gd")
const CREAM := Color("#e2d4b8")
const STONE := Color("#a4957f")
const CLAY := Color("#ad654e")
const BLUE := Color("#315961")
const BRASS := Color("#bf945b")
const LEAF := Color("#67794c")
const SAGE := Color("#8b9b66")
const MIRADOR_JADE := Color("#216871")


func _ready() -> void:
	var p := Pieces.new(self, "MiradorSkyStation")
	var entry := Vector3.ZERO
	var center := Vector3(-12, .94, 0)
	var jade := MIRADOR_JADE
	var dark := Color("#223b42")
	var marble := Color("#dfcdb1")
	var terrazzo := Paving.material_for("concrete").duplicate() as ShaderMaterial
	terrazzo.set_shader_parameter("tint", TERRAZZO)
	terrazzo.set_shader_parameter("slab_metres", Vector2(1.24, 1.24))
	terrazzo.set_shader_parameter("half_joint", Vector2(0.005, 0.005))
	terrazzo.set_shader_parameter("roughness", 0.69)
	var glazing := StandardMaterial3D.new()
	glazing.albedo_color = Color("#2f5361")
	glazing.roughness = 0.16
	glazing.metallic = 0.35
	# The terrace foundations sit below grade. The forecourt carries the stairs and pergola at grade.
	p.box(Vector3(-3.6, -.09, .6), Vector3(40.0, .18, 32.4),
			Color.WHITE, true, Vector3.ZERO, Paving.material_for("concrete"))
	_mirador_forecourt(p, entry, center, terrazzo, marble)
	# Narrow forward gallery and taller fluted rotunda rising over the wings.
	p.box(center + Vector3(-1.6, 2.22, 0), Vector3(12.8, 4.44, 13.7), marble, true)
	p.box(center + Vector3(1.0, 1.77, 0), Vector3(14.1, 3.54, 17.3), CREAM, true)
	p.box(center + Vector3(1.2, 3.63, 0), Vector3(14.6, 0.26, 17.7), jade)
	p.box(center + Vector3(0, 4.52, 0), Vector3(12.2, 0.26, 14.2), marble)
	p.box(center + Vector3(6.6, 2.05, 0), Vector3(4.0, 4.95, 4.9), marble, true)
	p.box(center + Vector3(8.68, 1.50, 0), Vector3(0.13, 3.0, 2.4), dark, false, Vector3.ZERO, glazing)
	p.box(center + Vector3(8.76, 1.43, 0), Vector3(0.07, 2.62, 1.93), jade.darkened(0.32))
	for dz in [-1.22, 0.0, 1.22]:
		p.box(center + Vector3(8.82, 1.49, dz), Vector3(0.12, 2.90, 0.068), BRASS)
	p.box(center + Vector3(8.87, 1.37, 0.27), Vector3(0.14, 0.22, 0.065), BRASS)
	p.box(center + Vector3(9.14, 3.13, 0), Vector3(1.53, 0.22, 5.2), jade)
	p.box(center + Vector3(9.89, 3.14, 0), Vector3(0.07, 0.13, 5.28), BRASS)
	p.sign("MIRADOR", center + Vector3(8.69, 3.98, 0), 56, PI * 0.5, 0.013)
	p.sign("OBSERVATORY", center + Vector3(8.69, 3.49, 0), 41, PI * 0.5, 0.008)
	for sign_side: float in [-1.0, 1.0]:
		for index in 4:
			var dz := sign_side * (3.15 + index * 1.36)
			p.box(center + Vector3(8.06, 1.76, dz), Vector3(0.13, 2.38, 0.86), dark, false, Vector3.ZERO, glazing)
			p.box(center + Vector3(8.17, 1.54, dz), Vector3(0.13, 0.075, 0.85), jade)
			p.box(center + Vector3(8.20, 1.78, dz + 0.62), Vector3(0.39, 3.37, 0.22), marble)
		for index in 5:
			var x := -4.8 + index * 2.35
			p.box(center + Vector3(x, 1.75, sign_side * 8.67), Vector3(1.20, 1.84, 0.12), dark, false, Vector3.ZERO, glazing)
			p.box(center + Vector3(x, 1.70, sign_side * 8.73), Vector3(0.07, 1.8, 0.12), BRASS)
			p.box(center + Vector3(x, 0.80, sign_side * 8.77), Vector3(1.40, 0.15, 0.26), jade)
	var dome_base := center + Vector3(-2.2, 5.52, 0)
	p.drum(dome_base - Vector3.UP * 0.52, 10.78, 1.12, jade)
	p.drum(dome_base - Vector3.UP * 0.88, 11.14, 0.22, BRASS)
	p.drum(dome_base, 11.14, 0.20, dark)
	_mirador_dome(p, dome_base, jade, dark, glazing)
	p.finish()


static func _mirador_forecourt(p: Pieces, entry: Vector3, center: Vector3,
		terrazzo: Material, marble: Color) -> void:
	var depth := maxf(2.0, center.y - entry.y + 1.65)
	p.box(center + Vector3(1.0, -depth * 0.5, 0), Vector3(22.0, depth, 21.3), STONE, true)
	p.box(center + Vector3(1.0, -0.035, 0), Vector3(22.0, 0.07, 21.3), TERRAZZO, false, Vector3.ZERO, terrazzo)
	_mirador_steps(p, entry, center.y, terrazzo)
	_mirador_gardens(p, entry, center, marble)
	# The visible ashlar courses break up the downhill retaining wall.
	for course in 6:
		for j in 17:
			var x := center.x - 9.7 + j * 1.245 + 0.18 * (course % 2)
			var y := center.y - (course + 0.55) * 0.44
			var stone_tint := STONE.lightened(0.055 * ((j * 3 + course) % 4))
			p.box(Vector3(x, y, center.z + 10.66), Vector3(1.195, 0.408, 0.10), stone_tint)
	for side: float in [-1.0, 1.0]:
		p.box(center + Vector3(10.47, 0.24, side * 6.43), Vector3(2.25, 0.48, 7.72), STONE, true)
		p.box(center + Vector3(10.47, 0.49, side * 6.43), Vector3(2.31, 0.10, 7.86), marble)
		for j in 9:
			var z := side * (3.08 + j * 0.80)
			var color := SAGE if j % 3 == 0 else LEAF
			p.drum(center + Vector3(10.5, 0.79, z), 0.70 + (j % 4) * 0.12, 0.61, color, true)
		var wall_width := 10.1 if side < 0.0 else 20.3
		var wall_x := -4.5 if side < 0.0 else 0.6
		p.box(center + Vector3(wall_x, 0.34, side * 10.48), Vector3(wall_width, 0.68, 0.41), STONE, true)
		p.box(center + Vector3(wall_x, 0.71, side * 10.48), Vector3(wall_width + 0.10, 0.11, 0.60), marble)
	var shade := entry + Vector3(9.4, 0, -0.75)
	shade.y = 0.0
	for side: float in [-1.0, 1.0]:
		for dx: float in [-2.5, 2.5]:
			var foot := shade + Vector3(dx, 0, side * 2.55)
			foot.y = 0.0
			var column_h := shade.y + 3.3 - foot.y
			p.box(foot + Vector3.UP * (column_h * 0.5), Vector3(0.28, column_h, 0.28), MIRADOR_JADE, true)
			p.box(foot + Vector3.UP * 0.22, Vector3(0.56, 0.44, 0.56), STONE)
	for z in range(-5, 6):
		p.box(shade + Vector3(0, 3.42, z * 0.50), Vector3(6.25, 0.13, 0.19), BRASS)
	for x in [-2.52, 2.52]:
		p.box(shade + Vector3(x, 3.27, 0), Vector3(0.24, 0.24, 5.67), MIRADOR_JADE)
	p.sign("SKY STATION", shade + Vector3(2.68, 3.29, 0), 48, PI * 0.5, 0.01)
	# At the north end, a compact compass walk and unpowered public telescope.
	var vista := center + Vector3(4.9, 0.026, -12.50)
	var vista_depth := maxf(1.0, vista.y + 0.7)
	p.box(vista - Vector3.UP * (vista_depth * 0.5), Vector3(9.0, vista_depth, 4.2), STONE, true)
	p.drum(vista + Vector3.UP * 0.01, 3.4, 0.03, BLUE)
	p.drum(vista + Vector3.UP * 0.03, 3.23, 0.03, TERRAZZO)
	for i in 12:
		var a := i * TAU / 12.0
		var ray := Vector3(cos(a), 0, sin(a))
		p.beam(vista + Vector3.UP * 0.07 + ray * 0.24, vista + Vector3.UP * 0.07 + ray * 1.42, 0.05, BRASS if i % 3 == 0 else BLUE)
	p.drum(vista + Vector3(2.7, 0.53, -0.84), 0.29, 1.06, BLUE)
	p.box(vista + Vector3(2.74, 1.32, -0.85), Vector3(0.25, 0.25, 0.68), BRASS, false, Vector3(0.76, 0.22, -0.41))
	p.box(vista + Vector3(0, 0.66, -2.03), Vector3(9.0, 1.32, 0.25), STONE, true)
	p.box(vista + Vector3(0, 1.34, -2.03), Vector3(9.0, 0.11, 0.48), marble)


static func _mirador_gardens(p: Pieces, entry: Vector3, center: Vector3, marble: Color) -> void:
	var plots := [
		[Vector2(1.6, 8.5), 10.1, 3.2], [Vector2(3.9, 12.1), 12.8, 2.9],
		[Vector2(12.4, 5.2), 5.5, 2.2], [Vector2(-9.0, 13.1), 10.3, 2.5],
	]
	for plot_index in plots.size():
		var plot: Array = plots[plot_index]
		var offset: Vector2 = plot[0]
		var length: float = plot[1]
		var width: float = plot[2]
		var site := Vector2(entry.x, entry.z) + offset
		var upper := .42
		var depth := .88
		p.box(Vector3(site.x, upper - depth * 0.5, site.y), Vector3(length, depth, width), STONE, true)
		p.box(Vector3(site.x, upper, site.y), Vector3(length + 0.14, 0.10, width + 0.13), marble)
		p.box(Vector3(site.x, upper + 0.04, site.y), Vector3(length - 0.31, 0.08, width - 0.27), Color("#585247"))
		var plants := maxi(3, floori(length / 1.24))
		for j in plants:
			var x := site.x + length * ((j + 0.5) / plants - 0.5)
			var z := site.y + 0.39 * sin(j * 3.7)
			_mirador_plant(p, Vector3(x, upper + 0.04, z), (j + plot_index) % 4)

	for x in [-8.0, -2.0, 3.7]:
		var station := center + Vector3(x, 0.033, 9.77)
		_mirador_bench(p, station)
	for offset: Vector2 in [Vector2(10.0, 1.3), Vector2(11.9, -3.4)]:
		var position := Vector2(entry.x, entry.z) + offset
		var ground := Vector3(position.x, .03, position.y)
		_mirador_bench(p, ground)
		p.box(ground + Vector3(1.34, 0.25, 0.3), Vector3(0.35, 0.50, 0.36), MIRADOR_JADE)
	var info_site := Vector2(entry.x + 7.3, entry.z + 3.65)
	var info := Vector3(info_site.x, 0.0, info_site.y)
	for dx in [-0.74, 0.74]:
		p.box(info + Vector3(dx, 0.86, 0), Vector3(0.11, 1.78, 0.14), MIRADOR_JADE, true)
	p.box(info + Vector3(0, 1.41, 0), Vector3(1.75, 0.78, 0.12), BLUE)
	p.sign("MIRADOR TRAIL", info + Vector3(0, 1.53, 0.07), 40, 0, 0.0040)
	p.sign("OBSERVATORY  |  TERRACE", info + Vector3(0, 1.28, 0.07), 30, 0, 0.0030)
	p.box(info + Vector3(0, 1.13, 0.069), Vector3(1.46, 0.02, 0.035), BRASS)


static func _mirador_plant(p: Pieces, base: Vector3, style: int) -> void:
	var leaves := LEAF if style % 2 == 0 else SAGE
	var bloom := Color("#d2b778") if style == 1 else Color("#aea9b9")
	for i in 7:
		var angle := TAU * i / 7.0 + style * 0.8
		var spray := Vector3(cos(angle) * 0.37, 0.32 + (i % 3) * 0.14, sin(angle) * 0.31)
		p.beam(base, base + spray, 0.09, leaves)
		p.drum(base + spray * 0.72, 0.19, 0.35, leaves, true)
		if style in [1, 3] and i % 2 == 0:
			p.drum(base + spray, 0.136, 0.11, bloom)


static func _mirador_bench(p: Pieces, base: Vector3) -> void:
	for x in [-0.92, 0.92]:
		p.box(base + Vector3(x, 0.23, 0), Vector3(0.16, 0.46, 0.44), STONE, true)
		p.box(base + Vector3(x, 0.64, -0.22), Vector3(0.08, 0.71, 0.09), MIRADOR_JADE)
	for z in [-0.12, 0.02, 0.16]:
		p.box(base + Vector3(0, 0.48, z), Vector3(2.15, 0.063, 0.096), BRASS.darkened(0.18))
	for y in [0.70, 0.83, 0.96]:
		p.box(base + Vector3(0, y, -0.24), Vector3(2.15, 0.08, 0.061), BRASS.darkened(0.18))


static func _mirador_steps(p: Pieces, entry: Vector3, top: float, terrazzo: Material) -> void:
	const RUN := 6.2
	const WIDTH := 3.94
	var lower := .10
	var rise := top - lower
	var steps := maxi(5, ceili(rise / 0.17))
	var tread := RUN / steps
	for index in steps:
		var x := entry.x + (index + 0.5) * tread
		var y := top - rise * (index + 0.5) / steps
		var depth := maxf(0.25, y + 0.44)
		p.box(Vector3(x, y - depth * 0.5, entry.z), Vector3(tread + 0.01, depth, WIDTH),
				TERRAZZO, false, Vector3.ZERO, terrazzo)
		p.box(Vector3(x + tread * 0.5 - 0.02, y - 0.034, entry.z),
			Vector3(0.059, 0.07, WIDTH + 0.08), CREAM)
	# Walkable collision follows the nosings so ground movement can climb the stair.
	var shape := BoxShape3D.new()
	shape.size = Vector3(sqrt(RUN * RUN + rise * rise), 0.21, WIDTH)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.rotation.z = -atan2(rise, RUN)
	collider.position = Vector3(entry.x + RUN * 0.5, (top + lower) * 0.5 - 0.08, entry.z)
	p.colliders.add_child(collider)
	for side: float in [-1.0, 1.0]:
		var z := entry.z + side * WIDTH * 0.47
		p.beam(Vector3(entry.x, top + 0.88, z), Vector3(entry.x + RUN, lower + 0.88, z), 0.09, BRASS)
		for j in 4:
			var t := j / 3.0
			p.box(Vector3(entry.x + RUN * t, lerpf(top, lower, t) + 0.42, z), Vector3(0.088, 0.90, 0.088), MIRADOR_JADE)


static func _mirador_dome(p: Pieces, base: Vector3, jade: Color, dark: Color, glazing: Material) -> void:
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.vertex_color_is_srgb = true
	enamel.metallic = 0.37
	enamel.roughness = 0.37
	shell.set_material(enamel)
	const DOME_HEIGHT := 0.77
	const SECTIONS := 48
	const ROWS := 10
	for sector in SECTIONS:
		for row in ROWS:
			var y0 := row * PI * 0.5 / ROWS
			var y1 := (row + 1) * PI * 0.5 / ROWS
			var a0 := (sector - 0.5) * TAU / SECTIONS
			var a1 := (sector + 0.5) * TAU / SECTIONS
			var cutout := (sector < 2 or sector > SECTIONS - 2) and row < 8
			var tint := dark if cutout else Color("#86aaac").lightened(0.038 * ((sector / 4) % 4))
			var radius := 4.99 if cutout else 5.39
			for angles: Vector2 in [Vector2(a0, y0), Vector2(a1, y0), Vector2(a1, y1),
					Vector2(a0, y0), Vector2(a1, y1), Vector2(a0, y1)]:
				var normal := _dome_axis(angles.x, angles.y)
				shell.set_normal(Vector3(normal.x, normal.y / DOME_HEIGHT, normal.z).normalized())
				shell.set_color(tint)
				shell.add_vertex(Vector3(normal.x * radius, normal.y * radius * DOME_HEIGHT, normal.z * radius))
	var mesh := MeshInstance3D.new()
	mesh.mesh = shell.commit()
	mesh.position = base
	p.group.add_child(mesh)
	for edge: float in [-2.5, 1.5]:
		var angle := edge * TAU / SECTIONS
		for row in range(8):
			var a := _dome_axis(angle, row * PI * 0.5 / ROWS)
			var b := _dome_axis(angle, (row + 1) * PI * 0.5 / ROWS)
			p.beam(base + a * Vector3(5.41, 4.18, 5.41), base + b * Vector3(5.41, 4.18, 5.41), 0.14, BRASS)
	for row in [1, 7]:
		p.box(base + Vector3(5.19 - row * 0.15, 0.65 + row * 0.30, 0),
			Vector3(0.17, 0.12, 2.08 - row * 0.14), jade)
	p.box(base + Vector3(4.91, 1.59, 0), Vector3(0.70, 0.63, 2.35), BRASS, false, Vector3(0.91, 0.43, 0))
	p.box(base + Vector3(5.98, 2.09, 0), Vector3(0.60, 0.57, 0.07),
			dark, false, Vector3(0.91, 0.43, 0), glazing)


static func _dome_axis(azimuth: float, elevation: float) -> Vector3:
	return Vector3(cos(azimuth) * cos(elevation), sin(elevation), sin(azimuth) * cos(elevation))
