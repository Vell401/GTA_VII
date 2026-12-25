@tool
extends MeshInstance3D

## The terminal and boatyard share one three-surface mesh. Build it before
## entering the tree so the editor can read bounds and export either branch.
const SEED := 7195
const PAINT := Color("#214c4b")
const TURQUOISE := Color("#307f7b")
const CREAM := Color("#f0dfb9")
const KEEL := Color("#263638")
const RUBBER := Color("#25292d")
const OAK := Color("#805641")
const BRASS := Color("#d8a85f")
const STEEL := Color("#c1c6be")
const ROW := 3.81

static var _common: ArrayMesh
var _timber: Batch
var _paint: Batch
var _metal: Batch


func _init() -> void:
	if not _common:
		_timber = Batch.new()
		_paint = Batch.new()
		_metal = Batch.new()
		_planking()
		_structure()
		_railings()
		var wood := ShaderMaterial.new()
		wood.resource_name = "MAT_Pelican_Teak"
		wood.shader = preload("res://locations/luma_bay/pier/pelican_pier.gdshader")
		wood.set_shader_parameter("fibres", preload("res://assets/surfaces/dock_wood_albedo.jpg"))
		wood.set_shader_parameter("relief", preload("res://assets/surfaces/dock_wood_normal.jpg"))
		var deck := ArrayMesh.new()
		deck.resource_name = "Pelican Pier"
		_timber.submit(deck, wood)
		_paint.submit(deck, _finish("MAT_Pelican_Enamel", .57, 0.0))
		_metal.submit(deck, _finish("MAT_Pelican_Fittings", .37, .82))
		_common = deck
		_timber = null
		_paint = null
		_metal = null
	mesh = _common


static func _finish(label: String, rough: float, metal: float) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.resource_name = label
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = rough
	finish.metallic = metal
	return finish


func _planking() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var honey := Color("#b48560")
	var silver := Color("#ccb399")
	for s: float in [-1.0, 1.0]:
		for i in 245:
			var z := -23.76 + .192 * i
			var tint := honey.lerp(silver, rng.randf_range(.04, .98))
			tint = tint.lerp(Color("#dbb284"), rng.randf_range(.0, .39))
			_board(s * 1.675, z, z + .192, 3.05, tint, rng.randf())
		for j in 10:
			var z := -23.76 + 4.704 * j
			_board(s * 3.347, z, z + 4.704, .226, Color("#bd936c"), rng.randf())
			_board(s * 3.561, z, z + 4.704, .202, Color("#d2b695"), rng.randf())
			_board(s * 3.831, z, z + 4.704, .338, Color("#9e7251"), rng.randf())
		# Recessed straight brass seams on either side of the king plank
		# and a wider guide against the longitudinal border.
		for x: float in [.131, 3.217]:
			_metal.beam(Vector3(s * x, -.015, -23.76), Vector3(s * x, -.015, 23.28),
				.018 if x < 1.0 else .024, .03, BRASS)
	for j in 10:
		var z := -23.76 + 4.704 * j
		_board(0, z, z + 4.704, .236, Color("#a3734c"), rng.randf())
	_board(0, -24, -23.76, 8, Color("#b2825a"), rng.randf())
	for i in 4:
		var z := 23.28 + i * .18
		_board(0, z, z + .18, 8 - .36 * i, Color("#b8936b").lerp(silver, rng.randf()), rng.randf(), .18)


# The two bevels meet at a common low edge. Even at grazing angles there
# is no gap through which a pixel can pick up the dark underside.
func _board(x: float, z0: float, z1: float, width: float, tint: Color, phase: float, mitre := 0.0) -> void:
	var left := x - width * .5
	var right := x + width * .5
	var extent := Vector2(width, z1 - z0)
	var origin := Vector2(left, z0)
	var shoulder := PackedVector3Array([
		Vector3(left, -.004, z0), Vector3(right, -.004, z0),
		Vector3(right - mitre, -.004, z1), Vector3(left + mitre, -.004, z1)])
	var inset := .0065
	var top := PackedVector3Array([
		Vector3(left + inset, 0, z0 + inset), Vector3(right - inset, 0, z0 + inset),
		Vector3(right - mitre - inset, 0, z1 - inset), Vector3(left + mitre + inset, 0, z1 - inset)])
	tint.a = phase
	var start := _timber.vertices.size()
	_timber.quad(top[0], top[1], top[2], top[3], tint)
	for i in 4:
		var j := (i + 1) % 4
		var a := shoulder[i]
		var b := shoulder[j]
		_timber.quad(top[i], a, b, top[j], tint)
		if i == 1 or i == 3 or (i == 0 and z0 <= -24) or (i == 2 and is_equal_approx(z1, 24.0)):
			_paint.quad(a, a + Vector3.DOWN * .062, b + Vector3.DOWN * .062, b, Color("#735338"))
	for i in range(start, _timber.vertices.size()):
		var p := _timber.vertices[i]
		_timber.uv.append(Vector2(p.x, p.z) - origin)
		_timber.size_m.append(extent)


func _structure() -> void:
	# The lower cap, rub strip, painted face and upper nosing form
	# concentric, mitred rings, including the two 45 degree returns.
	var outline := PackedVector3Array([Vector3(-4, 0, -24), Vector3(4, 0, -24),
		Vector3(4, 0, 23.28), Vector3(3.28, 0, 24), Vector3(-3.28, 0, 24), Vector3(-4, 0, 23.28)])
	var previous := PackedVector3Array()
	for step: Array in [
		[.066, .0, KEEL], [.112, .0, OAK], [.128, .02, Color("#a77a57")],
		[.168, .02, CREAM], [.302, .02, PAINT], [.317, .0, KEEL], [.431, .0, RUBBER],
		[.455, .034, RUBBER], [.51, .034, PAINT], [.546, .075, KEEL]]:
		var y: float = -step[0]
		var inset: float = step[1]
		var ring := PackedVector3Array()
		for p in outline:
			var m := 1.0 if p.z < 0.0 or absf(p.x) > 3.5 else .414214
			var n := 1.0 if p.z < 0.0 or p.z > 23.5 else .414214
			ring.append(Vector3(p.x - signf(p.x) * m * inset, y, p.z - signf(p.z) * n * inset))
		if previous.is_empty():
			_paint.cap(ring, KEEL)
		else:
			for i in 6:
				var j := (i + 1) % 6
				_paint.quad(previous[i], ring[i], ring[j], previous[j], step[2])
		previous = ring
	previous.reverse()
	_paint.cap(previous, Color("#473f37"))
	for x: float in [-3.35, -1.72, 0, 1.72, 3.35]:
		_paint.beam(Vector3(x, -.60, -23.85), Vector3(x, -.60, 23.23), .20, .21, OAK)
	for z in range(-20, 23, 6):
		_paint.beam(Vector3(-3.83, -.806, z), Vector3(3.83, -.806, z), .32, .23, KEEL)
		for s: float in [-1.0, 1.0]:
			_pile(Vector3(s * ROW, 0, z), s)
	for s: float in [-1.0, 1.0]:
		for z in [-5, 1, 7, 13, 20]:
			_cleat(Vector3(s * ROW, 0, z))
		for z in range(-23, 24, 2):
			for shift: float in [-.06, .06]:
				var seat := Vector3(s * 3.977, -.23, z + shift)
				_metal.tube(seat, seat + Vector3.RIGHT * s * .016, .023, STEEL, 6)


func _pile(p: Vector3, side: float) -> void:
	_paint.column(p, -4.25, -1.08, .183, Color("#354341"))
	_paint.column(p, -1.08, -.49, .177, Color("#695340"))
	_paint.column(p, -1.13, -1.045, .19, KEEL)
	_metal.column(p, -.724, -.649, .184, Color("#84877d"))
	if p.z < -11.0:
		return
	_paint.column(p, -.01, .048, .184, KEEL)
	_paint.column(p, .048, .32, .146, Color("#374346"))
	_paint.column(p, .078, .121, .155, PAINT)
	_metal.column(p, .298, .327, .153, BRASS)
	_paint.column(p, .327, .367, .157, CREAM)
	_paint.column(p, .367, .403, .178, PAINT)
	_paint.tube(p + Vector3.UP * .403, p + Vector3.UP * .468, .173, TURQUOISE, 12, .044)
	_metal.column(p, .464, .474, .044, BRASS)
	# Hinged tie ring hanging on a pin facing the pedestrian.
	var pin := p + Vector3(-.158 * side, .241, 0)
	_metal.tube(pin + Vector3.RIGHT * side * .024, pin - Vector3.RIGHT * side * .023, .027, BRASS, 8)
	var center := pin - Vector3.UP * .047
	var last := pin
	for i in range(1, 13):
		var angle := TAU * i / 12
		var at := center + Vector3(0, cos(angle), sin(angle)) * .047
		_metal.tube(last, at, .009, STEEL, 5, -1.0, false)
		last = at


func _cleat(p: Vector3) -> void:
	_paint.beam(p + Vector3(0, .012, -.173), p + Vector3(0, .012, .173), .146, .024, KEEL)
	_metal.beam(p + Vector3(0, .029, -.163), p + Vector3(0, .029, .163), .13, .014, STEEL)
	var saddle := p + Vector3.UP * .117
	for s: float in [-1.0, 1.0]:
		for x: float in [-.045, .045]:
			_metal.column(p + Vector3(x, 0, s * .137), .036, .045, .013, BRASS, 6)
		_metal.tube(p + Vector3(0, .034, s * .065), saddle + Vector3.BACK * s * .091, .037, STEEL, 8, .027)
		var stem := saddle + Vector3.BACK * s * .104
		_metal.tube(stem, saddle + Vector3(0, .033, s * .245), .032, STEEL, 10, .020)
	_metal.tube(saddle + Vector3.FORWARD * .114, saddle + Vector3.BACK * .114, .032, STEEL, 10)


func _railings() -> void:
	for s: float in [-1.0, 1.0]:
		var last := Vector3(s * ROW, 0, -23.85)
		_stanchion(last, true)
		for i in range(1, 8):
			var post := Vector3(s * ROW, 0, -23.85 + 12.7 * i / 7.0)
			_stanchion(post, i == 7)
			_span(last, post)
			last = post
		var tip := Vector3(s * ROW, 0, 23.17)
		_stanchion(tip, true)
		_span(tip, Vector3(s * 3.17, 0, 23.81))
	for i in 5:
		var base := Vector3(-3.17 + i * 1.585, 0, 23.81)
		_stanchion(base, false)
		if i != 4:
			_span(base, base + Vector3.RIGHT * 1.585)


func _stanchion(p: Vector3, end: bool) -> void:
	var r := .062 if end else .041
	_paint.column(p, 0, .03, .115, KEEL)
	_paint.tube(p + Vector3.UP * .03, p + Vector3.UP * .15, r + .042, PAINT, 12, r + .006)
	_metal.column(p, .15, .175, r + .008, BRASS)
	_paint.column(p, .175, .953, r, PAINT)
	_metal.column(p, .937, .965, r + .009, BRASS)
	_paint.tube(p + Vector3.UP * .965, p + Vector3.UP * 1.017, r, PAINT, 10, .086)
	_metal.column(p, 1.012, 1.03, .083, BRASS)
	for i in 4:
		var angle := PI * .5 * i + PI * .25
		var pad := p + Vector3(cos(angle), 0, sin(angle)) * .095
		_metal.column(pad, .03, .045, .012, STEEL, 6)
	if end:
		_metal.column(p, 1.024, 1.105, .086, BRASS)
		_paint.tube(p + Vector3.UP * 1.105, p + Vector3.UP * 1.14, .086, TURQUOISE, 12, .036)
	else:
		_paint.column(p, 1.025, 1.101, .074, OAK)


func _span(a: Vector3, b: Vector3) -> void:
	var axis := (b - a).normalized()
	var crown := Vector3.UP * 1.061
	_paint.beam(a + crown + axis * .035, b + crown - axis * .035, .12, .079, Color("#ac7140"), .015)
	for height: float in [.255, .458, .662, .865]:
		var start := a + Vector3.UP * height
		var finish := b + Vector3.UP * height
		var last := start
		for i in range(1, 7):
			var f := float(i) / 6
			var at := start.lerp(finish, f) + Vector3.DOWN * (.082 * a.distance_to(b) * f * (1.0 - f))
			_metal.tube(last, at, .0095, STEEL, 6, -1.0, false)
			last = at
		for point: Vector3 in [start, finish]:
			var sign_axis := axis if point == start else -axis
			var socket := point + sign_axis * .116 + Vector3.DOWN * .008
			_metal.tube(point, socket, .018, BRASS, 6, .015)


# A single indexed array per finish. Faceted faces on the cut beams,
# interpolated normals on all round sections, no per-fitting scene nodes.
class Batch:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	var size_m := PackedVector2Array()


	func submit(mesh: ArrayMesh, finish: Material) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_INDEX] = indices
		if not uv.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_TEX_UV2] = size_m
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, finish)


	func vertex(p: Vector3, n: Vector3, tint: Color) -> void:
		vertices.append(p)
		normals.append(n)
		tints.append(tint)


	func face(a: int, b: int, c: int, d: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)
		indices.append(c)
		indices.append(d)
		indices.append(a)


	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		var i := vertices.size()
		vertex(a, n, tint)
		vertex(b, n, tint)
		vertex(c, n, tint)
		vertex(d, n, tint)
		face(i, i + 1, i + 2, i + 3)


	func cap(points: PackedVector3Array, tint: Color) -> void:
		var n := (points[2] - points[0]).cross(points[1] - points[0]).normalized()
		var base := vertices.size()
		for p in points:
			vertex(p, n, tint)
		for i in range(2, points.size()):
			indices.append(base)
			indices.append(base + i - 1)
			indices.append(base + i)


	func beam(a: Vector3, b: Vector3, width: float, height: float, tint: Color, bevel := 0.0) -> void:
		var side := (b - a).normalized().cross(Vector3.UP)
		var w := side * (width * .5)
		var h := Vector3.UP * (height * .5)
		var shoulders := PackedVector3Array([-w - h, w - h])
		if bevel > 0.0:
			shoulders.append(w + h - Vector3.UP * bevel)
			shoulders.append(w + h - side * bevel)
			shoulders.append(-w + h + side * bevel)
			shoulders.append(-w + h - Vector3.UP * bevel)
		else:
			shoulders.append(w + h)
			shoulders.append(-w + h)
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for i in shoulders.size():
			var u := shoulders[i]
			var v := shoulders[(i + 1) % shoulders.size()]
			left.append(a + u)
			right.append(b + u)
			quad(a + u, a + v, b + v, b + u, tint)
		left.reverse()
		cap(left, tint)
		cap(right, tint)


	func column(p: Vector3, low: float, high: float, r: float, tint: Color, sides := 12) -> void:
		tube(p + Vector3.UP * low, p + Vector3.UP * high, r, tint, sides)


	func tube(a: Vector3, b: Vector3, r: float, tint: Color, sides: int, tip := -1.0, capped := true) -> void:
		if tip < 0:
			tip = r
		var axis := (b - a).normalized()
		var u := (Vector3.RIGHT if absf(axis.y) > .99 else Vector3.UP).cross(axis).normalized()
		var v := u.cross(axis)
		var taper := axis * (r - tip) / a.distance_to(b)
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		var base := vertices.size()
		for i in sides:
			var angle := TAU * i / sides
			var radial := u * cos(angle) + v * sin(angle)
			var n := (radial + taper).normalized()
			var start := a + radial * r
			var end := b + radial * tip
			vertex(start, n, tint)
			vertex(end, n, tint)
			if capped:
				low.append(start)
				high.append(end)
			var j := base + i * 2
			var k := base + ((i + 1) % sides) * 2
			face(j, k, k + 1, j + 1)
		if capped:
			low.reverse()
			cap(low, tint)
			cap(high, tint)
