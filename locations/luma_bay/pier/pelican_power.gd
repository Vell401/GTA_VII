@tool
extends StaticBody3D
## Deck anchor at the origin. Power faces +X, the hose hangs on +Z.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PORCELAIN := Color("#f0eee3")
const TEAL := Color("#175459")
const DEEP := Color("#113b43")
const RUBBER := Color("#253137")
const STEEL := Color("#c4d2d3")
const BRASS := Color("#e6b369")
const HOSE := Color("#df692e")
const SIGN_HEIGHT := .962

static var _cabinet: ArrayMesh
static var _numbers: Dictionary[int, ArrayMesh] = {}
var _marking: MeshInstance3D

@export_range(1, 6) var berth_number: int = 1:
	set(value):
		berth_number = clampi(value, 1, 6)
		if _marking:
			_marking.mesh = _number_mesh(berth_number)


func _init() -> void:
	# All instances share the four finishes, fittings and swept hose.
	if not _cabinet:
		var enamel := _finish("PelicanEnamel", .35, .09)
		var metal := _finish("PelicanMetal", .28, .71)
		var vinyl := _finish("PelicanVinyl", .62, .0)
		var lens := _finish("PelicanDiffuser", .42, .0)
		lens.emission_enabled = true
		lens.emission = Color("#ffde9e")
		lens.emission_energy_multiplier = .75
		var shell := Batch.new()
		var fittings := Batch.new()
		var seals := Batch.new()
		var light := Batch.new()
		_housing(shell, fittings, seals, light)
		_shore_power(shell, fittings, seals)
		_washdown(shell, fittings, seals)
		_cabinet = ArrayMesh.new()
		shell.commit(_cabinet, enamel)
		fittings.commit(_cabinet, metal)
		seals.commit(_cabinet, vinyl)
		light.commit(_cabinet, lens)
	var unit := MeshInstance3D.new()
	unit.name = "ShoreServices"
	unit.mesh = _cabinet
	add_child(unit)
	_marking = MeshInstance3D.new()
	_marking.name = "Berth"
	_marking.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marking.mesh = _number_mesh(berth_number)
	add_child(_marking)


static func _finish(label: String, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.metallic = metallic
	return material


static func _housing(shell: Batch, metal: Batch, seals: Batch, lens: Batch) -> void:
	# Flanged foot, kick strip, salt-proof casing and the hood over the lens.
	seals.panel(Y * .008, Y, .406, .516, .016, .058, RUBBER)
	metal.panel(Y * .026, Y, .414, .524, .024, .061, STEEL, .004)
	shell.panel(Y * .084, Y, .344, .452, .106, .058, TEAL, .011)
	metal.panel(Y * .121, Y, .347, .455, .009, .060, BRASS)
	for x in [-.174, .174]:
		for z in [-.216, .216]:
			var anchor := Vector3(x, .038, z)
			metal.pin(anchor + Y * .002, Y, .016, .004, STEEL)
			metal.pin(anchor + Y * .009, Y, .011, .012, STEEL, 6)
	shell.panel(Y * .601, Y, .310, .426, .951, .055, PORCELAIN, .010)
	seals.panel(Y * 1.073, Y, .316, .433, .013, .055, RUBBER)
	shell.panel(Y * 1.091, Y, .357, .467, .031, .064, DEEP, .006)
	lens.panel(Y * 1.141, Y, .333, .445, .075, .060, Color("#fff1cc"), .006)
	metal.panel(Y * 1.178, Y, .355, .470, .009, .066, BRASS)
	shell.panel(Y * 1.201, Y, .386, .490, .046, .078, TEAL, .017)
	shell.panel(Y * 1.224, Y, .317, .421, .012, .050, TEAL, .005)
	# Two reading directions, one plaque on the aisle, one facing along the pier.
	for normal: Vector3 in [X, -Z]:
		var center := _plaque_origin(normal)
		var width := .329 if normal == X else .239
		metal.panel(center + normal * .004, normal, width, .182, .010, .025, BRASS, .003)
		shell.panel(center + normal * .009, normal, width - .010, .172, .006, .021, DEEP)
		for side: int in [-1, 1]:
			var screw := center + normal * .013 + normal.cross(Y) * side * (width * .5 - .018)
			metal.pin(screw, normal, .005, .004, STEEL, 8)
	# Service door on the water side, flush latch, rain louvers.
	metal.panel(-X * .157 + Y * .578, -X, .311, .811, .008, .030, Color("#647775"))
	shell.panel(-X * .162 + Y * .578, -X, .302, .802, .008, .026, PORCELAIN)
	metal.pin(Vector3(-.171, .604, -.109), X, .019, .012, STEEL, 12)
	seals.panel(Vector3(-.178, .604, -.109), -X, .004, .019, .003, .002, RUBBER)
	for normal: Vector3 in [-X, -Z]:
		var offset := .166 if normal == -X else .213
		for i in 4:
			var vent := normal * offset + Y * (.261 + .032 * i)
			seals.panel(vent, normal, .164, .017, .005, .007, Color("#4b615f"))
			shell.panel(vent + .004 * normal + .007 * Y, normal, .173, .015, .012, .006, PORCELAIN, .003)


static func _plaque_origin(normal: Vector3) -> Vector3:
	return normal * (.155 if normal == X else .213) + SIGN_HEIGHT * Y


static func _shore_power(shell: Batch, metal: Batch, seals: Batch) -> void:
	# Weatherproof sockets with piano hinges and pull tabs, below a drip rail.
	seals.panel(X * .158 + Y * .708, X, .311, .234, .010, .028, RUBBER)
	shell.panel(X * .165 + Y * .708, X, .304, .226, .012, .026, TEAL, .004)
	shell.panel(X * .183 + Y * .822, Y, .066, .346, .016, .013, PORCELAIN, .004)
	for side: int in [-1, 1]:
		var socket := Vector3(.172, .682, side * .073)
		var cover := Color("#ed9f32") if side > 0 else Color("#267788")
		seals.pin(socket + X * .008, X, .064, .023, RUBBER, 20)
		metal.pin(socket + X * .020, X, .058, .009, STEEL, 20)
		shell.pin(socket + X * .032, X, .053, .020, cover, 20, .005)
		shell.pin(socket + X * .043, X, .041, .006, cover.darkened(.11), 16)
		shell.panel(socket + X * .037 - Y * .052, X, .055, .025, .023, .009, cover, .004)
		var hinge := socket + X * .026 + Y * .052
		shell.pin(hinge, Z, .010, .075, cover, 10)
		metal.pin(hinge, Z, .005, .083, STEEL, 8)
		for z in [-.030, .030]:
			shell.panel(hinge - X * .014 + Z * z, Z, .032, .022, .014, .009, DEEP)
		# Lightning pictogram, pale on teal, dark on amber.
		shell.graphic(socket + X * .047, -Z, .003, [
			-1,-7, 4,1, 1,1, 3,7, -1,7, -4,-1, 0,-1
		], DEEP if side > 0 else PORCELAIN)
		var breaker := socket + Y * .095
		seals.panel(breaker + .005 * X, X, .078, .032, .013, .007, RUBBER)
		shell.panel(breaker + .012 * X - .011 * Z, X, .039, .017, .009, .003, PORCELAIN)
		shell.pin(breaker + .012 * X + .023 * Z, X, .007, .005, Color("#60e0a1"))
		for y in [.611, .791]:
			metal.pin(Vector3(.172, y, side * .133), X, .005, .004, STEEL, 6)
	# Spare twist-lock connector under the side drip hood. Its three pins
	# stay inside the insulated collar, behind the rim of the opening.
	var plug := Vector3(0, .649, -.213)
	shell.panel(plug - Z * .005, -Z, .159, .167, .013, .023, TEAL, .004)
	shell.panel(plug + Y * .087 - Z * .024, Y, .171, .050, .014, .012, PORCELAIN, .004)
	metal.pin(plug - Z * .012, -Z, .063, .011, STEEL, 16)
	seals.pin(plug - Z * .019, -Z, .057, .010, RUBBER, 16)
	var rim := PackedVector3Array()
	for i in 21:
		rim.append(plug - Z * .025 + Vector3(cos(i * TAU / 20), sin(i * TAU / 20), 0) * .046)
	seals.tube(rim, .010, DEEP)
	for i in 3:
		var angle := TAU * i / 3
		var blade := plug + Vector3(sin(angle) * .022, cos(angle) * .022, -.027)
		metal.panel(blade, -Z, .006, .013, .010, .002, BRASS)
	# Lower meter cover with a captive lock and two stainless hinge leaves.
	metal.panel(Y * .36 + X * .156, X, .302, .367, .005, .026, Color("#91a4a1"))
	shell.panel(Y * .36 + X * .161, X, .294, .359, .010, .023, PORCELAIN, .004)
	for y in [.244, .477]:
		metal.pin(Vector3(.166, y, -.144), Y, .008, .068, STEEL)
	metal.pin(Vector3(.169, .361, .105), X, .016, .012, STEEL)
	seals.panel(Vector3(.176, .361, .105), X, .016, .004, .003, .002, DEEP)
	# Tide mark cast into the lower door.
	for i in 3:
		shell.graphic(Vector3(.167, .265 + .018 * i, 0), -Z, .005,
			[-16,0, -7,2, 6,-1, 16,1, 10,-2, 5,-3, -7,0], TEAL)


static func _washdown(shell: Batch, metal: Batch, vinyl: Batch) -> void:
	# Brass bib, wheel handle and compression coupling.
	var bib := Vector3(-.091, .842, .263)
	metal.pin(bib - Z * .044, Z, .044, .017, STEEL, 14)
	metal.pin(bib - Z * .010, Z, .021, .068, BRASS, 12)
	metal.pin(bib, Y, .024, .060, BRASS, 8)
	metal.pin(bib + Y * .043, Y, .010, .040, STEEL)
	shell.pin(bib + Y * .065, Y, .027, .016, Color("#bd4828"), 12)
	for i in 5:
		var arm := Vector3(cos(TAU * i / 5), 0, sin(TAU * i / 5))
		shell.pin(bib + Y * .065 + arm * .028, Y, .012, .014, Color("#bd4828"), 8)
	metal.pin(bib + Y * .074, Y, .007, .005, STEEL, 6)
	metal.pin(bib - Y * .040, Y, .020, .024, STEEL, 8)
	vinyl.pin(bib - Y * .063, Y, .016, .030, RUBBER, 10)
	# The saddle carries the upper bend of every loop, with a raised lip.
	var saddle := Vector3(-.009, .588, .304)
	shell.panel(saddle - Z * .081, Z, .150, .137, .022, .042, TEAL, .006)
	metal.pin(saddle, Z, .0675, .149, STEEL, 16)
	shell.panel(saddle + Z * .070, Z, .151, .163, .020, .053, TEAL, .006)
	metal.pin(saddle + Z * .080, Z, .016, .008, STEEL, 6)
	# One continuous run, slightly narrower over the support than at the toe.
	var path := PackedVector3Array([bib - Y * .074, Vector3(-.093, .745, .260),
		Vector3(-.100, .723, .255), Vector3(-.124, .685, .247), Vector3(-.155, .649, .243),
		Vector3(-.177, .607, .240), Vector3(-.194, .553, .239), Vector3(-.202, .492, .239)])
	const SEGMENTS := 132 # 5½ coils, 24 samples per turn
	for i in SEGMENTS + 1:
		var t := PI + TAU * i / 24.0
		var x := -.009 + .195 * cos(t) * (1.0 - .203 * sin(t))
		var y := .435 + .231 * sin(t) + .003 * (1.0 - sin(t)) * sin(.19 * t)
		path.append(Vector3(x, y, .239 + .123 * i / SEGMENTS))
	path.append_array(PackedVector3Array([Vector3(.188, .498, .362), Vector3(.184, .550, .361),
		Vector3(.175, .590, .360), Vector3(.160, .625, .358), Vector3(.136, .662, .356),
		Vector3(.114, .698, .355), Vector3(.104, .721, .354), Vector3(.100, .747, .354)]))
	vinyl.tube(path, .0105, HOSE)
	# Spray wand parked in a clip on the opposite end of the hose.
	var wand := path[-1]
	shell.panel(wand + Y * .104 - Z * .088, Z, .059, .038, .114, .012, TEAL, .005)
	metal.pin(wand + Y * .011, Y, .019, .029, BRASS, 8)
	vinyl.pin(wand + Y * .076, Y, .021, .111, RUBBER, 12)
	for i in 4:
		vinyl.pin(wand + Y * (.036 + i * .015), Y, .0225, .006, Color("#485858"))
	shell.pin(wand + Y * .108, Y, .028, .021, TEAL, 12)
	metal.pin(wand + Y * .148, Y, .015, .041, STEEL)
	metal.pin(wand + Y * .17, Y, .026, .024, BRASS, 12, .005)
	vinyl.pin(wand + Y * .184, Y, .021, .008, RUBBER, 12)
	metal.pin(wand + Y * .190, Y, .010, .007, STEEL)
	vinyl.pin(wand + Y * .194, Y, .005, .003, RUBBER)


# Condensed numerals drawn on a 9 × 14 grid. Split closed counters along a
# straight stroke so the faces tessellate without a font or transparent atlas.
const FIGURES := [
	[
		[-4.5,0, -4.5,3.8, -4,5.3, -2.5,6.6, -1.2,7, 1.2,7, 2.5,6.6, 4,5.3, 4.5,3.8,
			4.5,0, 1.9,0, 1.9,3.4, 1.6,4.2, .8,4.7, -.8,4.7, -1.6,4.2, -1.9,3.4, -1.9,0],
		[4.5,0, 4.5,-3.8, 4,-5.3, 2.5,-6.6, 1.2,-7, -1.2,-7, -2.5,-6.6, -4,-5.3, -4.5,-3.8,
			-4.5,0, -1.9,0, -1.9,-3.4, -1.6,-4.2, -.8,-4.7, .8,-4.7, 1.6,-4.2, 1.9,-3.4, 1.9,0]
	],
	[[-4,3.7, -.2,7, 1.8,7, 1.8,-4.7, 4.2,-4.7, 4.2,-7, -3.8,-7, -3.8,-4.7, -.9,-4.7, -.9,3.2, -2.6,1.8]],
	[[-4.5,3, -4,5, -2.5,6.5, -.8,7, 1.2,7, 3,6.3, 4.2,4.8, 4.5,3, 4.1,1.3, 2.6,-.6,
		-1.6,-4.7, 4.6,-4.7, 4.6,-7, -4.6,-7, -4.6,-4.7, 1.2,1.5, 1.9,3, 1.4,4.3, .6,4.7,
		-.7,4.7, -1.6,4.1, -1.9,3]],
	[[-4.3,3.6, -3.6,5.5, -2.2,6.6, -.9,7, 1.3,7, 3.2,6.2, 4.3,4.3, 4.3,2.1, 3,.3,
		4.5,-1.7, 4.5,-4, 3.8,-5.5, 2.3,-6.6, 1,-7, -1.4,-7, -3.4,-6, -4.5,-4.2,
		-4.5,-3, -1.9,-3, -1.6,-4.1, -.6,-4.7, .8,-4.7, 1.9,-3.8, 1.9,-2, 1,-1, -1.3,-1,
		-1.3,1.4, .9,1.4, 1.7,2.4, 1.7,3.8, .8,4.7, -.8,4.7, -1.7,3.6]],
	[
		[.3,7, 3.1,7, -2.3,-1.7, .8,-1.7, .8,1.6, 3.4,1.6, 3.4,-1.7, 4.9,-1.7,
			4.9,-4, 3.4,-4, 3.4,-7, .8,-7, .8,-4, -4.9,-4, -4.9,-1.6]
	],
	[[-3.9,7, 4,7, 4,4.7, -1.6,4.7, -1.7,1.7, -.3,2.4, 1.4,2.4, 3.3,1.5, 4.4,-.6,
		4.4,-3.9, 3.5,-5.7, 1.3,-7, -1.4,-7, -3.5,-5.9, -4.5,-3.5, -1.8,-3.5,
		-.8,-4.7, .9,-4.7, 1.8,-3.5, 1.8,-1.1, .9,0, -.8,0, -1.8,-.9, -4.2,-.9]],
	[
		[-4.5,-2, -4.5,3.7, -3.7,5.5, -2.3,6.6, -.8,7, 1,7, 3.1,6.2, 4.4,3.7, 1.6,3.7,
			.7,4.7, -.7,4.7, -1.9,3.6, -1.9,1.5, -.5,2.3, 1.5,2.3, 3.6,1.2, 4.5,-.5,
			4.5,-2, 1.9,-2, 1.9,-1.2, .7,0, -.9,0, -1.9,-1.2, -1.9,-2],
		[4.5,-2, 4.5,-3.8, 3.7,-5.4, 2.1,-6.6, 1,-7, -1.1,-7, -2.4,-6.6, -3.8,-5.4,
			-4.5,-3.8, -4.5,-2, -1.9,-2, -1.9,-3.6, -.8,-4.7, .8,-4.7, 1.9,-3.6, 1.9,-2]
	]
]


static func _number_mesh(n: int) -> ArrayMesh:
	if not _numbers.has(n):
		var figures := Batch.new()
		for normal: Vector3 in [X, -Z]:
			var center := _plaque_origin(normal) + .0135 * normal
			var right := Y.cross(normal)
			for digit: Array in FIGURES[0]:
				figures.graphic(center - right * .051, right, .009, digit, Color.WHITE)
			for digit: Array in FIGURES[n]:
				figures.graphic(center + right * .051, right, .009, digit, Color.WHITE)
		var mesh := ArrayMesh.new()
		figures.commit(mesh, _cabinet.surface_get_material(0))
		_numbers[n] = mesh
	return _numbers[n]


# Indexed clockwise strips. A single batch becomes one material surface,
# including the small hardware, without per-fitting nodes or draw calls.
class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func commit(mesh: ArrayMesh, material: Material) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)

	func vertex(p: Vector3, n: Vector3, color: Color) -> void:
		points.append(p)
		normals.append(n)
		colors.append(color)

	func join_rings(count: int) -> void:
		var base := points.size() - count * 2
		for i in count:
			var a := base + i
			var b := base + (i + 1) % count
			indices.append_array(PackedInt32Array([a, a + count, b + count, a, b + count, b]))

	func pin(center: Vector3, axis: Vector3, radius: float, length: float, color: Color,
			sides := 10, bevel := .0) -> void:
		prism(center, axis, Vector2.ZERO, radius, length, sides, color, bevel)

	func panel(center: Vector3, axis: Vector3, width: float, height: float, depth: float,
			radius: float, color: Color, bevel := .0) -> void:
		var steps := 4 if radius > .03 else (2 if radius > .008 else 1)
		var half := Vector2(width, height) * .5
		var r := minf(radius, half[half.min_axis_index()] * .98)
		prism(center, axis, half - Vector2.ONE * r, r, depth, steps, color, bevel)

	func prism(center: Vector3, axis: Vector3, offset: Vector2, radius: float, depth: float,
			steps: int, color: Color, bevel: float) -> void:
		var u := X if axis.x == 0 else -Z
		var v := axis.cross(u)
		var rays := PackedVector3Array()
		var origins := PackedVector3Array()
		if offset == Vector2.ZERO:
			for i in steps:
				var a := TAU * i / steps
				rays.append(u * cos(a) + v * sin(a))
				origins.append(center)
		else:
			for corner in 4:
				var dx := offset.x if corner in [0, 3] else -offset.x
				var dy := offset.y if corner < 2 else -offset.y
				for i in steps + 1:
					var a := PI * .5 * (corner + float(i) / steps)
					rays.append(u * cos(a) + v * sin(a))
					origins.append(center + u * dx + v * dy)
		var count := rays.size()
		var half := depth * .5
		# Each cap has its own normals. The four edge rings blend the chamfer.
		for sign_y in [-1, 1]:
			var start := points.size()
			var normal: Vector3 = sign_y * axis
			vertex(center + normal * half, normal, color)
			for i in count:
				vertex(origins[i] + rays[i] * (radius - bevel) + normal * half, normal, color)
				var a := start + 1 + i
				var b := start + 1 + (i + 1) % count
				indices.append(start)
				indices.append(a if sign_y < 0 else b)
				indices.append(b if sign_y < 0 else a)
		var levels := 4 if bevel > 0 else 2
		for j in levels:
			var out := -axis if j < levels / 2 else axis
			var end := bevel > 0 and (j == 0 or j == 3)
			for i in count:
				var n := (rays[i] + out * 2.0).normalized() if end else rays[i]
				var p := origins[i] + rays[i] * (radius - bevel if end else radius)
				vertex(p + out * (half if end else half - bevel), n, color)
			if j:
				join_rings(count)

	func tube(path: PackedVector3Array, radius: float, color: Color) -> void:
		var u := Z
		var closed := path[0].is_equal_approx(path[-1])
		for i in path.size():
			var prev := path[-2] if closed and i == 0 else path[maxi(0, i - 1)]
			var next := path[1] if closed and i == path.size() - 1 else path[mini(i + 1, path.size() - 1)]
			var axis := (next - prev).normalized()
			var v := axis.cross(u).normalized()
			u = v.cross(axis)
			for j in 8:
				var a := TAU * j / 8.0
				var n := u * cos(a) + v * sin(a)
				vertex(path[i] + radius * n, n, color)
			if i:
				join_rings(8)

	func graphic(center: Vector3, right: Vector3, scale: float, coords: Array, color: Color) -> void:
		var polygon := PackedVector2Array()
		var start := points.size()
		for i in range(0, coords.size(), 2):
			var p := Vector2(coords[i], coords[i + 1])
			polygon.append(p)
			vertex(center + (right * p.x + Y * p.y) * scale, right.cross(Y), color)
		var faces := Geometry2D.triangulate_polygon(polygon)
		faces.reverse()
		for i in faces:
			indices.append(start + i)
