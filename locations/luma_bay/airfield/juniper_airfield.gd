@tool
extends MeshInstance3D

## Juniper 09/27. The local XZ plane is measured from the surveyed centre
## of the field. The mesh is available before entering the scene tree.
const DECK := .03
const STRIP := 40.0
const TAXI := -56.0
const STEEL := Color("#858b88")
const ZINC := Color("#525b60")
const IVORY := Color("#ebe8d8")
const SAFETY := Color("#efad37")
const SCARLET := Color("#da4930")
const LIGHT_BLUE := Color("#4b9eff")
const LIGHT_WARM := Color("#fff1c8")
const LIGHT_GREEN := Color("#39eda1")
const LIGHT_RED := Color("#ff3420")
const LIGHT_AMBER := Color("#ffad31")
const GLYPHS := {
	"0": "abcdef", "9": "abcdfg", "2": "abdeg", "7": "abc", "-": "g"
}

static var _common: ArrayMesh
var _course := Batch.new()
var _hardware := Batch.new()
var _lenses := Batch.new()
var _glints := Batch.new()


func _init() -> void:
	if not _common:
		_field()
		_guidance()
		var result := ArrayMesh.new()
		result.resource_name = "Juniper 09-27"
		var finish := ShaderMaterial.new()
		finish.resource_name = "Juniper Northspan wearing course and short grass"
		finish.shader = preload("res://locations/luma_bay/airfield/juniper_airfield.gdshader")
		finish.set_shader_parameter("aggregate", preload("res://assets/surfaces/asphalt_albedo.jpg"))
		finish.set_shader_parameter("relief", preload("res://assets/surfaces/asphalt_normal.jpg"))
		finish.set_shader_parameter("grass", preload("res://assets/surfaces/grass_albedo.jpg"))
		var fixtures := StandardMaterial3D.new()
		fixtures.resource_name = "Juniper enamel and galvanized fittings"
		fixtures.vertex_color_use_as_albedo = true
		fixtures.vertex_color_is_srgb = true
		fixtures.roughness = .52
		fixtures.metallic = .21
		var lights := ShaderMaterial.new()
		lights.resource_name = "Juniper runway lenses"
		lights.shader = finish.shader
		lights.set_shader_parameter("beacons", true)
		var glints := ShaderMaterial.new()
		glints.resource_name = "Juniper distant approach lights"
		glints.shader = preload("res://locations/luma_bay/airfield/juniper_airfield_lights.gdshader")
		_course.submit(result, finish)
		_hardware.submit(result, fixtures)
		_lenses.submit(result, lights)
		_glints.submit(result, glints)
		_common = result
	mesh = _common
	_course = null
	_hardware = null
	_lenses = null
	_glints = null


func _field() -> void:
	# A single level wearing course, with no overlapping paint geometry.
	# Short spans limit interpolation error at the narrowest taxi markings.
	for i in 41:
		var x := -656.0 + 32.0 * i
		_course.quad(Vector3(x, DECK, -106), Vector3(x + 32, DECK, -106),
			Vector3(x + 32, DECK, 106), Vector3(x, DECK, 106), IVORY)
	var border := PackedVector3Array([Vector3(-656, DECK, -106), Vector3(656, DECK, -106),
		Vector3(656, DECK, 106), Vector3(-656, DECK, 106)])
	for i in 4:
		var a := border[i]
		var b := border[(i + 1) % 4]
		_hardware.quad(a, a + Vector3.DOWN * .09, b + Vector3.DOWN * .09, b, ZINC)


func _guidance() -> void:
	for end: float in [-1.0, 1.0]:
		# Offset striped socks and precision approach lights from the strip.
		_sock(Vector3(end * 274, 0, 89))
		for i in 4:
			_approach(Vector3(end * 360, 0, STRIP + end * (37.0 + 6.0 * i)), end, i)
		for side: float in [-1.0, 1.0]:
			for i in 4:
				_lamp(end * 612, STRIP + side * (6 + i * 3), LIGHT_GREEN, LIGHT_RED, end)
		for i in 3:
			for z in [-3, 0, 3]:
				_lamp(end * (625.0 + 12 * i), STRIP + z, LIGHT_WARM)
		# Blue taxiway edge lamps. Leave both mouths of each turnout open.
		for i in range(-23, 24):
			var x := float(i * 24)
			if end > 0.0 and absi(i) == 8:
				continue
			if end < 0.0 and (i % 2 == 0 or absi(i) == 23):
				continue
			if end < 0.0:
				# Flush inset lenses on the apron side. An aircraft can
				# leave any open hangar directly across this line.
				var lens := Vector3(x, DECK, TAXI - 10.1)
				_hardware.tube(lens, lens + Vector3.UP * .012, .18, .16, ZINC, 10)
				_lenses.tube(lens + Vector3.UP * .012, lens + Vector3.UP * .022, .11, .10, LIGHT_BLUE, 10)
				_glints.halo(lens + Vector3.UP * .022, LIGHT_BLUE, 0., 0.)
			else:
				_lamp(x, TAXI + end * 10.1, LIGHT_BLUE)
	for x in [-576, -192, 192, 576]:
		for side: float in [-1.0, 1.0]:
			for z in [-35, -21, -6, 9]:
				_lamp(x + side * 9.1, z, LIGHT_BLUE)
		_hold_board(float(x - 15))
	for side: float in [-1.0, 1.0]:
		for i in range(-20, 21):
			var x := float(i * 30)
			var turn := absf(absf(x) - 192.0) < 21.0 or absf(absf(x) - 576.0) < 22.0
			if side < 0.0 and turn:
				continue
			var outgoing := LIGHT_AMBER if absf(x) > 370.0 else LIGHT_WARM
			_lamp(x, STRIP + side * 16.4, LIGHT_WARM, outgoing, signf(x))


func _lamp(x: float, z: float, glow: Color, reverse := Color.TRANSPARENT, end := 1.0) -> void:
	var p := Vector3(x, 0, z)
	var mode := 1.0 if reverse == LIGHT_RED else 2.0 if reverse == LIGHT_AMBER else 0.0
	_glints.halo(p + Vector3.UP * .355, glow, end, mode)
	_hardware.tube(p + Vector3.UP * DECK, p + Vector3.UP * .075, .19, .145, ZINC, 8)
	_hardware.tube(p + Vector3.UP * .075, p + Vector3.UP * .225, .047, .041, SAFETY, 6)
	_hardware.tube(p + Vector3.UP * .225, p + Vector3.UP * .292, .091, .105, ZINC, 8)
	if reverse.a == 0.0:
		_lenses.tube(p + Vector3.UP * .292, p + Vector3.UP * .424, .10, .061, glow, 8)
	else:
		var v := p + Vector3.UP * .355
		_lenses.block(v + Vector3.RIGHT * end * .05, Vector3(.10, .126, .182), glow)
		_lenses.block(v - Vector3.RIGHT * end * .05, Vector3(.10, .126, .182), reverse)
		_hardware.block(v + Vector3.UP * .072, Vector3(.21, .018, .19), ZINC)


func _approach(p: Vector3, end: float, rank: int) -> void:
	_hardware.block(p + Vector3.UP * .08, Vector3(1.33, .10, 1.1), STEEL)
	for side: float in [-1.0, 1.0]:
		_hardware.block(p + Vector3(0, .35, side * .31), Vector3(.081, .44, .081), ZINC)
	_hardware.block(p + Vector3.UP * .704, Vector3(.91, .27, .88), SCARLET)
	_hardware.block(p + Vector3.UP * .856, Vector3(.99, .034, .91), IVORY)
	_hardware.block(p + Vector3(end * .465, .704, 0), Vector3(.029, .21, .81), ZINC)
	# Alpha carries the transition angle, from 2.5 to 3.5 degrees across
	# the four heads. Solid lenses use the high end of the range instead.
	var lens := LIGHT_WARM
	lens.a = .35 - rank / 30.0
	_glints.halo(p + Vector3(end * .493, .704, 0), lens, end, 3.0)
	for k in range(-1, 2):
		_lenses.block(p + Vector3(end * .493, .704, k * .25), Vector3(.028, .14, .19), lens)


func _sock(p: Vector3) -> void:
	_hardware.tube(p + Vector3.UP * DECK, p + Vector3.UP * .21, .36, .34, STEEL, 12)
	for i in 6:
		_hardware.tube(p + Vector3.UP * (.21 + .77 * i), p + Vector3.UP * (.98 + .77 * i),
			.071, .071, SCARLET if i % 2 == 0 else IVORY, 10)
	_hardware.tube(p + Vector3.UP * 4.83, p + Vector3.UP * 5.06, .12, .12, ZINC, 10)
	_lenses.tube(p + Vector3.UP * 5.06, p + Vector3.UP * 5.2, .093, .057, LIGHT_RED, 10)
	var pivot := p + Vector3.UP * 4.68
	var rim := pivot + Vector3(.62, -.035, -.12)
	for side: float in [-1.0, 1.0]:
		_hardware.tube(pivot, rim + Vector3.UP * side * .347, .012, .012, STEEL, 5)
	_hardware.tube(rim - Vector3.RIGHT * .025, rim, .364, .364, ZINC, 12, false)
	# An open tapered sleeve. Each band sags a little more downwind.
	for i in 5:
		var a := rim + Vector3(.54 * i, -.028 * i * i, -.11 * i)
		var b := rim + Vector3(.54 * (i + 1), -.028 * (i + 1) * (i + 1), -.11 * (i + 1))
		_hardware.tube(a, b, .355 - .041 * i, .314 - .041 * i, SCARLET if i % 2 == 0 else IVORY, 12, false)


func _hold_board(x: float) -> void:
	var p := Vector3(x, 0, -14)
	for s: float in [-1.0, 1.0]:
		_hardware.block(p + Vector3(.98 * s, .16, 0), Vector3(.09, .26, .12), ZINC)
		_hardware.block(p + Vector3(.98 * s, .063, 0), Vector3(.48, .066, .51), STEEL)
	_hardware.block(p + Vector3.UP * .73, Vector3(2.84, .88, .22), ZINC)
	for s: float in [-1.0, 1.0]:
		var face := p + Vector3(0, .73, s * .119)
		_hardware.block(face, Vector3(2.72, .76, .018), Color("#b52d25"))
		var label := "09-27" if s < 0.0 else "27-09"
		for i in label.length():
			var centre := face + Vector3(s * .488 * (i - 2), 0, s * .017)
			var bars: String = GLYPHS[label[i]]
			for bar in bars:
				var rank := "abcdefg".find(bar)
				var offsets := [Vector2(0, 2), Vector2(1, 1), Vector2(1, -1), Vector2(0, -2),
					Vector2(-1, -1), Vector2(-1, 1), Vector2.ZERO]
				var offset: Vector2 = offsets[rank]
				var size := Vector3(.29, .066, .016) if offset.x == 0 else Vector3(.062, .19, .016)
				_lenses.block(centre + Vector3(s * offset.x * .116, offset.y * .136, 0), size, IVORY)


class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var corners := PackedVector2Array()
	var directions := PackedVector2Array()


	func submit(target: ArrayMesh, material: Material) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_INDEX] = indices
		if not corners.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = corners
			arrays[Mesh.ARRAY_TEX_UV2] = directions
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		target.surface_set_material(target.get_surface_count() - 1, material)


	func halo(p: Vector3, tint: Color, side: float, kind: float) -> void:
		quad(p + Vector3(-.025, 0, -.025), p + Vector3(.025, 0, -.025),
			p + Vector3(.025, 0, .025), p + Vector3(-.025, 0, .025), tint)
		for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(v)
			directions.append(Vector2(side, kind))


	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		var first := points.size()
		points.append_array(PackedVector3Array([a, b, c, d]))
		for v in 4:
			normals.append(n)
			colours.append(tint)
		indices.append_array(PackedInt32Array([first, first + 1, first + 2, first + 2, first + 3, first]))


	func block(p: Vector3, size: Vector3, tint: Color) -> void:
		var x := Vector3.RIGHT * size.x * .5
		var y := Vector3.UP * size.y * .5
		var z := Vector3.BACK * size.z * .5
		for i in 3:
			quad(p - x + y - z, p + x + y - z, p + x + y + z, p - x + y + z, tint)
			quad(p + x - y - z, p - x - y - z, p - x - y + z, p + x - y + z, tint)
			var prev := x
			x = y
			y = z
			z = prev


	func tube(a: Vector3, b: Vector3, r0: float, r1: float, tint: Color, count: int, cap := true) -> void:
		var axis := a.direction_to(b)
		var x := axis.cross(Vector3.UP if absf(axis.y) < .98 else Vector3.RIGHT).normalized()
		var y := x.cross(axis)
		var first := points.size()
		for i in count:
			var angle := TAU * i / count
			var ray := x * cos(angle) + y * sin(angle)
			var n := (ray + axis * (r0 - r1) / a.distance_to(b)).normalized()
			points.append(a + ray * r0)
			points.append(b + ray * r1)
			normals.append(n)
			normals.append(n)
			colours.append(tint)
			colours.append(tint)
			var j := first + 2 * i
			var k := first + 2 * ((i + 1) % count)
			indices.append_array(PackedInt32Array([j, k, k + 1, k + 1, j + 1, j]))
		if cap:
			var top := points.size()
			for i in count:
				points.append(points[first + 2 * i + 1])
				normals.append(axis)
				colours.append(tint)
			for i in range(2, count):
				indices.append_array(PackedInt32Array([top, top + i - 1, top + i]))
