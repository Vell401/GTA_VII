extends RefCounted

const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Fabric := preload("res://scripts/districts/public_fabric.gd")

const STONE := Color("#bca78b")
const SANDSTONE := Color("#d9c6a9")
const OCHRE := Color("#c2753d")
const TEAL := Color("#2b6160")
const BRONZE := Color("#694c3d")
const WOOD := Color("#aa8060")
const WHITE := Color("#eee3c5")


static func build(parent: Node3D) -> Array:
	var strand := Pieces.new(parent, "EgretDunes")
	var west := PackedVector2Array([Vector2(268.0, -1200.0), Vector2(267.0, -1207.0), Vector2(267.0, -1214.0)])
	var east := PackedVector2Array([Vector2(680.4, -1178.4), Vector2(680.4, -1188.0), Vector2(683.0, -1196.0)])
	var surf_approach := PackedVector2Array([Vector2(252.0, -1190.4), Vector2(255.0, -1197.7),
			Vector2(261.0, -1203.4), Vector2(263.7, -1208.2), Vector2(265.62, -1208.2)])
	_surf_station(strand, west[2])
	_lookout(strand, east[2])
	_rock_beds(strand)
	_tide_gauge(strand, Vector2(704.0, -1245.0))
	_wax_station(strand, Vector2(256.7, -1208.9))
	_connection(strand, west, 2.8)
	_connection(strand, east, 3.2)
	_connection(strand, surf_approach, 3.48)
	strand.finish()
	return [west, east, surf_approach]


static func _floor(at: Vector2, height: float = 0.18) -> Vector3:
	return Vector3(at.x, Terrain.surface_at(at.x, at.y) + height, at.y)


static func _connection(p: Pieces, path: PackedVector2Array, width: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(Surfaces.plazas())
	var previous := Vector2.ZERO
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var outward := (b - a).normalized().orthogonal()
		var leading := previous + outward if i > 1 else outward
		var trailing := outward
		if i + 1 < path.size():
			trailing += (path[i + 1] - b).normalized().orthogonal()
		leading = leading.normalized()
		trailing = trailing.normalized()
		leading *= width * 0.5 / maxf(0.68, leading.dot(outward))
		trailing *= width * 0.5 / maxf(0.68, trailing.dot(outward))
		previous = outward
		var count := ceili(a.distance_to(b) / 0.85)
		for piece in count:
			var start := piece / float(count)
			var end := (piece + 1.0) / count
			var start_side := leading.lerp(trailing, start)
			var end_side := leading.lerp(trailing, end)
			var aa := _floor(a.lerp(b, start) - start_side, 0.177)
			var ab := _floor(a.lerp(b, start) + start_side, 0.177)
			var ba := _floor(a.lerp(b, end) - end_side, 0.177)
			var bb := _floor(a.lerp(b, end) + end_side, 0.177)
			var tint := STONE.lightened((piece % 3) * 0.056)
			Fabric.quad(surface, aa, ab, bb, ba, tint)
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.group.add_child(node)
	node.create_trimesh_collision()


static func _surf_station(p: Pieces, at: Vector2) -> void:
	var deck := _floor(at + Vector2(0, -3.2), 0.23)
	_timber(p, deck, Vector2(10.8, 8.6))
	var top := deck + Vector3.UP * 2.98
	for x: float in [-5.0, 5.0]:
		for z: float in [-3.6, 3.6]:
			var post := deck + Vector3(x, 0, z)
			p.box(post + Vector3.UP * 1.34, Vector3(0.18, 2.68, 0.18), TEAL, true)
			p.box(post + Vector3.UP * 0.12, Vector3(0.27, 0.24, 0.27), BRONZE)
			p.beam(post + Vector3.UP * 2.2, post + Vector3(0, 2.72, -signf(z) * 0.81), 0.098, WOOD)
		p.beam(top + Vector3(x, -0.22, -4.01), top + Vector3(x, -0.22, 4.01), 0.22, TEAL)
	var canopy := SurfaceTool.new()
	canopy.begin(Mesh.PRIMITIVE_TRIANGLES)
	for slot in 9:
		var x := 10.96 * (slot / 9.0 - 0.5)
		var next := x + 10.96 / 9.0
		for band in 12:
			var z0 := (band / 12.0 - 0.5) * 8.4
			var z1 := ((band + 1.0) / 12.0 - 0.5) * 8.4
			var arc0 := cos(z0 * 0.32) * 0.56
			var arc1 := cos(z1 * 0.32) * 0.56
			Fabric.quad(canopy, top + Vector3(x, arc0, z0), top + Vector3(next, arc0, z0),
					top + Vector3(next, arc1, z1), top + Vector3(x, arc1, z1), OCHRE if slot % 2 == 0 else WHITE)
	Fabric.mesh(p, canopy)
	var header := deck + Vector3(0, 2.56, 4.14)
	p.box(header, Vector3(5.05, 0.48, 0.16), TEAL)
	p.sign("EGRET SURF STOP", header + Vector3.BACK * 0.099, 47, 0.0, 0.0077)
	for x: float in [-3.65, 3.65]:
		_bench(p, deck + Vector3(x, 0, 1.34), Vector3.FORWARD)
	var boards := SurfaceTool.new()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var at_board := deck + Vector3(-2.20 + i * 1.36, 0.63 + i * 0.04, -3.6)
		var tint := [TEAL.lightened(0.13), Color("#e0b162"), OCHRE, WHITE][i] as Color
		var previous := at_board + Vector3(0.31, 0, 0)
		for side in range(1, 23):
			var angle := side * TAU / 22.0
			var next := at_board + Vector3(cos(angle) * 0.31, sin(angle) * 1.22, sin(angle) * 0.31)
			Fabric.triangle(boards, at_board, previous, next, tint)
			previous = next
		p.box(at_board - Vector3.UP * 0.64, Vector3(0.66, 0.14, 0.49), TEAL)
	p.beam(deck + Vector3(-3.0, 0.97, -3.81), deck + Vector3(3.13, 0.97, -3.81), 0.105, BRONZE)
	Fabric.mesh(p, boards, 0.5)


static func _wax_station(p: Pieces, at: Vector2) -> void:
	var deck := _floor(at, 0.21)
	_timber(p, deck, Vector2(6.7, 4.66))
	var rails := deck + Vector3(0, 0.95, -0.75)
	for x: float in [-2.64, -0.02, 2.64]:
		p.box(rails + Vector3(x, -0.47, 0), Vector3(0.13, 0.95, 0.19), TEAL, true)
		p.box(rails + Vector3(x, -0.7, 0), Vector3(0.21, 0.19, 0.25), BRONZE)
	for lift: float in [-0.39, 0.04]:
		p.box(rails + Vector3(0, lift, 0), Vector3(5.43, 0.082, 0.083), TEAL)
	var boards := SurfaceTool.new()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var rail := rails + Vector3(-1.90 + i * 0.76, 0.0, sin(i * 1.8) * 0.11)
		var lean := Vector3.RIGHT.rotated(Vector3.UP, -0.28 + i * 0.18)
		var rise := Vector3(0.09 + i * 0.035, 0.98, 0.22).normalized()
		var length := 1.86 + i * 0.17
		var width := 0.42 + i * 0.027
		var trim := [OCHRE, Color("#6f9594"), SANDSTONE, TEAL][i] as Color
		var previous := rail + lean * width * 0.5
		for edge in range(1, 21):
			var angle := edge * TAU / 20.0
			var wrap := sin(angle)
			var outer := rail + lean * (cos(angle) * width * (0.50 + wrap * 0.07)) + rise * (wrap * length * 0.5)
			var body := trim.lightened(0.27) if edge % 10 == 4 else trim
			Fabric.triangle(boards, rail + Vector3.FORWARD * 0.046, previous, outer, body)
			previous = outer
		p.box(rail - Vector3.UP * 0.78, Vector3(0.49, 0.1, 0.26), BRONZE)
	Fabric.mesh(p, boards, 0.56)
	var table := deck + Vector3(1.48, 0.79, 0.80)
	p.box(table, Vector3(2.62, 0.10, 0.81), SANDSTONE, true)
	for x: float in [-1.12, 1.12]:
		p.box(table + Vector3(x, -0.40, 0), Vector3(0.17, 0.79, 0.64), TEAL)
		p.box(table + Vector3(x * 0.62, 0.063, 0.078), Vector3(0.18, 0.043, 0.14), WHITE)
	p.box(table + Vector3(0.05, 0.069, -0.14), Vector3(0.41, 0.054, 0.28), OCHRE)
	var pointer := deck + Vector3(-2.51, 0.94, 1.98)
	p.box(pointer - Vector3.UP * 0.49, Vector3(0.14, 0.92, 0.20), BRONZE, true)
	p.box(pointer, Vector3(1.37, 0.40, 0.14), TEAL)
	p.sign("SURF STOP", pointer + Vector3.BACK * 0.085, 32, 0.0, 0.0061)


static func _lookout(p: Pieces, at: Vector2) -> void:
	var center := _floor(at, 0.28)
	p.drum(center - Vector3.UP * 0.16, 11.46, 0.32, STONE)
	p.drum(center + Vector3.UP * 0.01, 11.08, 0.075, SANDSTONE)
	var collision := CylinderShape3D.new()
	collision.height = 0.39
	collision.radius = 5.42
	var collider := CollisionShape3D.new()
	collider.shape = collision
	collider.position = center - Vector3.UP * 0.14
	p.colliders.add_child(collider)
	var pad := SurfaceTool.new()
	pad.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 28:
		var alpha := i * TAU / 28.0
		var beta := (i + 1) * TAU / 28.0
		var a := center + Vector3(cos(alpha) * 5.38, 0.058, sin(alpha) * 5.38)
		var b := center + Vector3(cos(beta) * 5.38, 0.058, sin(beta) * 5.38)
		Fabric.triangle(pad, center + Vector3.UP * 0.058, a, b, SANDSTONE)
		if i >= 14:
			p.box(a + Vector3.UP * 0.535, Vector3(0.135, 1.07, 0.13), TEAL, true)
			p.beam(a + Vector3.UP * 1.03, b + Vector3.UP * 1.03, 0.115, WOOD)
			p.beam(a + Vector3.UP * 0.54, b + Vector3.UP * 0.54, 0.046, TEAL)
	Fabric.mesh(p, pad)
	_compass(p, center + Vector3.UP * 0.061)
	for x: float in [-2.8, 2.8]:
		_bench(p, center + Vector3(x, 0.065, 0.90), Vector3.FORWARD)
		var scope := center + Vector3(x * 1.14, 0.62, -3.01)
		p.drum(scope, 0.22, 1.12, TEAL)
		p.box(scope + Vector3(0, 0.64, 0), Vector3(0.36, 0.28, 0.65), BRONZE, false, Vector3.FORWARD)
		p.drum(scope + Vector3(0, 0.08, 0.1), 0.38, 0.19, SANDSTONE)
	p.box(center + Vector3(0, 0.81, -2.91), Vector3(2.24, 0.43, 0.28), TEAL)
	p.sign("TIDE LOOKOUT", center + Vector3(0, 0.83, -2.75), 39, 0, 0.0061)


static func _compass(p: Pieces, center: Vector3) -> void:
	var inlay := SurfaceTool.new()
	inlay.begin(Mesh.PRIMITIVE_TRIANGLES)
	for direction in range(8):
		var angle := direction * TAU / 8.0
		var front := Vector3(sin(angle), 0, -cos(angle))
		var side := front.cross(Vector3.UP)
		var tip := center + front * (1.31 if direction % 2 == 0 else 0.81)
		var base := center + front * 0.28
		Fabric.triangle(inlay, center, base + side * 0.145, tip, TEAL)
		Fabric.triangle(inlay, center, tip, base - side * 0.145, BRONZE)
	for step in range(32):
		var a := Vector2.from_angle(step * TAU / 32.0)
		var b := Vector2.from_angle((step + 1.0) * TAU / 32.0)
		var outer := 1.58
		var inner := 1.52
		Fabric.quad(inlay, center + Vector3(a.x, 0, a.y) * outer, center + Vector3(b.x, 0, b.y) * outer,
				center + Vector3(b.x, 0, b.y) * inner, center + Vector3(a.x, 0, a.y) * inner, BRONZE)
	Fabric.mesh(p, inlay)


static func _rock_beds(p: Pieces) -> void:
	var slabs := SurfaceTool.new()
	slabs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3187804
	var beds := [
		[Vector2(251.0, -1216.0), Vector2(1.35, 2.72), 0.82],
		[Vector2(282.0, -1226.0), Vector2(2.94, 1.82), 1.18],
		[Vector2(317.0, -1229.0), Vector2(2.20, 1.24), 1.42],
		[Vector2(366.0, -1228.0), Vector2(2.48, 1.71), 0.89],
		[Vector2(694.0, -1206.5), Vector2(2.68, 1.64), 1.58],
		[Vector2(702.0, -1215.0), Vector2(3.91, 2.31), 2.13],
		[Vector2(713.0, -1219.0), Vector2(3.13, 1.88), 1.65],
		[Vector2(697.0, -1234.0), Vector2(2.53, 1.81), 1.28],
		[Vector2(717.0, -1240.0), Vector2(1.94, 1.38), 0.97],
	]
	for bed: Array in beds:
		var at: Vector2 = bed[0]
		_slab(slabs, at, bed[1], bed[2], rng)
		for i in 5:
			var angle := TAU * (i + rng.randf_range(-0.15, 0.15)) / 5.0
			var offset := Vector2.from_angle(angle) * rng.randf_range(3.0, 5.8)
			var size := Vector2(rng.randf_range(0.42, 1.45), rng.randf_range(0.52, 1.49))
			_slab(slabs, at + offset, size, rng.randf_range(0.22, 0.65), rng)
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.vertex_color_is_srgb = true
	stone.roughness = 0.91
	Surfaces.triplanar_normal(stone, Surfaces.QUAY_CONCRETE_NORMAL, 0.72, 0.40)
	slabs.set_material(stone)
	var mesh := MeshInstance3D.new()
	mesh.name = "DuneSandstone"
	mesh.mesh = slabs.commit()
	p.group.add_child(mesh)
	mesh.create_trimesh_collision()


static func _slab(mesh: SurfaceTool, at: Vector2, width: Vector2, height: float, rng: RandomNumberGenerator) -> void:
	var top := _floor(at + Vector2(0.17, -0.22), height * 0.78)
	var axis := rng.randf_range(-0.37, 0.58)
	var footing := PackedVector3Array()
	var ledge := PackedVector3Array()
	var edge := PackedVector3Array()
	const SIDES := 8
	for i in SIDES:
		var angle := i * TAU / SIDES + rng.randf_range(-0.14, 0.14)
		var ray := Vector2.from_angle(angle)
		var offset := (width * ray * rng.randf_range(0.81, 1.15)).rotated(axis)
		footing.append(_floor(at + offset, -0.20))
		ledge.append(_floor(at + offset * 0.89, height * (0.36 + ray.x * 0.15)))
		edge.append(_floor(at + offset * 0.57 - Vector2(0, 0.14), height * (0.74 + ray.y * 0.20)))
	for i in SIDES:
		var j := (i + 1) % SIDES
		var tan := STONE.lerp(Color("#91826d"), rng.randf_range(0.05, 0.92))
		Fabric.quad(mesh, footing[i], footing[j], ledge[j], ledge[i], tan.darkened(0.19))
		Fabric.quad(mesh, ledge[i], ledge[j], edge[j], edge[i], tan)
		Fabric.triangle(mesh, edge[i], edge[j], top, tan.lightened(0.19))


static func _tide_gauge(p: Pieces, at: Vector2) -> void:
	var foot := _floor(at, 0.0)
	p.box(foot + Vector3.UP * 0.12, Vector3(4.22, 0.48, 3.37), STONE, true)
	p.box(foot + Vector3.UP * 0.49, Vector3(3.88, 0.29, 3.08), SANDSTONE, true)
	var station := foot + Vector3.UP * 0.65
	for side: float in [-1.0, 1.0]:
		for step: float in [-1.0, 1.0]:
			var leg := station + Vector3(side * 1.44, 0, step * 1.10)
			var crown := station + Vector3(side * 0.92, 3.48, step * 0.69)
			p.beam(leg, crown, 0.23, TEAL)
			p.box(leg + Vector3.UP * 0.11, Vector3(0.32, 0.22, 0.32), BRONZE)
			p.beam(leg + Vector3.UP * 0.35, crown - Vector3.RIGHT * side * 1.75, 0.092, TEAL)
	var tower := station + Vector3.UP * 4.23
	p.box(tower - Vector3.UP * 0.79, Vector3(2.66, 0.29, 2.32), SANDSTONE)
	p.box(tower - Vector3.UP * 0.38, Vector3(2.42, 0.59, 2.14), OCHRE)
	p.box(tower + Vector3.UP * 0.24, Vector3(2.43, 0.74, 2.15), TEAL)
	p.box(tower + Vector3.UP * 0.69, Vector3(2.72, 0.24, 2.46), SANDSTONE)
	p.box(tower + Vector3.UP * 0.89, Vector3(2.31, 0.22, 1.99), OCHRE)
	for side: float in [-1.0, 1.0]:
		for slot in [-1, 0, 1]:
			var window := tower + Vector3(slot * 0.72, 0.24, side * 1.08)
			p.box(window, Vector3(0.65, 0.58, 0.05), Color("#5d8791"))
		p.sign("TIDE GAUGE", tower + Vector3(0, -0.4, side * 1.10), 39, 0.0 if side > 0 else PI, 0.0058)
	p.drum(tower + Vector3.UP * 1.91, 0.12, 1.83, TEAL)
	p.drum(tower + Vector3.UP * 2.81, 0.35, 0.19, OCHRE)
	p.drum(tower + Vector3.UP * 3.0, 0.27, 0.22, Color("#f3d87c"))
	var measure := station + Vector3(1.59, 1.44, 0.41)
	p.box(measure, Vector3(0.21, 3.06, 0.24), SANDSTONE)
	for notch in 13:
		p.box(measure + Vector3(0, notch * 0.211 - 1.24, 0.128), Vector3(0.19, 0.026, 0.024), BRONZE)


static func _bench(p: Pieces, at: Vector3, direction: Vector3) -> void:
	p.box(at + Vector3.UP * 0.46, Vector3(2.91, 0.11, 0.47), WOOD, true, direction)
	for x: float in [-1.17, 1.17]:
		p.box(at + Vector3(x, 0.22, 0), Vector3(0.107, 0.44, 0.40), TEAL)
		p.box(at + Vector3(x, 0.62, 0.24), Vector3(0.10, 0.64, 0.083), TEAL)
	for i in 3:
		p.box(at + Vector3(0, 0.64 + i * 0.10, 0.26), Vector3(2.96, 0.077, 0.066), WOOD.lightened(i * 0.047))


static func _timber(p: Pieces, at: Vector3, size: Vector2) -> void:
	p.box(at - Vector3.UP * 0.11, Vector3(size.x, 0.22, size.y), WOOD, true)
	var mesh := PlaneMesh.new()
	mesh.size = size - Vector2.ONE * 0.03
	mesh.material = Surfaces.timber()
	var boardwalk := MeshInstance3D.new()
	boardwalk.mesh = mesh
	boardwalk.position = at + Vector3.UP * 0.014
	boardwalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.group.add_child(boardwalk)
