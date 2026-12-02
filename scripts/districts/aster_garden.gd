extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const TERRACOTTA := Color("#a5563a")
const OYSTER := Color("#ddd0b6")
const SLATE := Color("#58716d")
const BRONZE := Color("#734534")
const TIMBER := Color("#a66b3a")
const INK := Color("#224849")


static func place_lanterns(props: Array) -> void:
	for z: float in [-846.0, -806.0, -725.0]:
		props.append({"kind": "lantern", "position": _floor(Vector2(86.7, z), 0.18),
			"rotation": -PI * 0.5})
	for at: Vector2 in [Vector2(70.4, -729.4), Vector2(71.1, -803.0)]:
		props.append({"kind": "lantern", "position": _floor(at, 0.16), "rotation": PI * 0.5, "scale": 0.77})


static func build(parent: Node3D) -> Array:
	var garden := Pieces.new(parent, "AsterGarden")
	var paving := SurfaceTool.new()
	paving.begin(Mesh.PRIMITIVE_TRIANGLES)
	paving.set_material(Surfaces.plazas())
	var promenade := PackedVector2Array([
		Vector2(86.7, -744.2), Vector2(76.8, -744.2), Vector2(73.6, -739.6),
		Vector2(73.6, -708.0), Vector2(66.0, -698.0), Vector2(51.5, -692.0),
		Vector2(35.0, -692.0),
	])
	var forecourt := PackedVector2Array([
		Vector2(86.7, -777.0), Vector2(75.0, -777.0), Vector2(67.0, -788.0),
		Vector2(67.0, -811.0), Vector2(56.0, -820.0), Vector2(35.0, -820.0),
	])
	_walk(paving, promenade, 4.26)
	_walk(paving, forecourt, 3.64)
	_terrace(paving, Vector2(68.0, -719.5), 14.2, 10.7)
	_terrace(paving, Vector2(62.0, -798.0), 21.8, 11.6)
	var surface := MeshInstance3D.new()
	surface.name = "StonePromenades"
	surface.mesh = paving.commit()
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	garden.group.add_child(surface)
	_gateway(garden, Vector2(73.6, -737.2))
	_pergola(garden, Vector2(66.5, -719.5))
	_stage(garden, Vector2(63.0, -797.9))
	_wayfinding(garden, Vector2(80.0, -747.0), "ASTER GARDEN", -0.83)
	_wayfinding(garden, Vector2(79.4, -780.6), "ARC COURT", 2.45)
	for at: Vector2 in [Vector2(80.0, -735.0), Vector2(77.8, -721.4), Vector2(68.2, -706.7),
			Vector2(80.2, -785.9), Vector2(73.8, -797.8), Vector2(60.8, -810.8)]:
		_bed(garden, at, 1.8 if at.x > 76.0 else 2.3)
	for at: Vector2 in Layout.ARC_COURT_BEDS:
		_bed(garden, at, 2.68)
		_bench(garden, at + Vector2(0, -3.49), 0.0)
	garden.finish()
	return [promenade, forecourt]


static func _floor(at: Vector2, height: float) -> Vector3:
	return Vector3(at.x, Terrain.surface_at(at.x, at.y) + height, at.y)


static func _walk(surface: SurfaceTool, path: PackedVector2Array, width: float) -> void:
	var previous := Vector2.ZERO
	for i in range(path.size() - 1):
		var a := path[i]
		var b := path[i + 1]
		var direction := (b - a).normalized()
		var side := Vector2(-direction.y, direction.x)
		var start := (previous + side).normalized() if i > 0 else side
		var end := side
		if i < path.size() - 2:
			var next := (path[i + 2] - b).normalized()
			end = (side + Vector2(-next.y, next.x)).normalized()
		start *= 1.0 / maxf(start.dot(side), 0.8)
		end *= 1.0 / maxf(end.dot(side), 0.8)
		previous = side
		var steps := ceili(a.distance_to(b) / 2.0)
		for segment in steps:
			var t0 := segment / float(steps)
			var t1 := (segment + 1.0) / steps
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var v0 := start.lerp(end, t0)
			var v1 := start.lerp(end, t1)
			var base := Color("#bdb0a0") if segment % 4 == 2 else OYSTER
			for strip in 3:
				var left := [-0.5, -0.415, 0.415][strip] * width as float
				var right := [-0.415, 0.415, 0.5][strip] * width as float
				var tint := base if strip == 1 else SLATE.lightened(0.25)
				_ground_quad(surface, p0 + v0 * left, p1 + v1 * left, p1 + v1 * right,
						p0 + v0 * right, tint, 0.181)


static func _terrace(surface: SurfaceTool, center: Vector2, width: float, depth: float) -> void:
	var delta := Vector2(width, depth) / 2.0
	for i in 12:
		for j in 8:
			var a := center - delta + Vector2(i * width / 12.0, j * depth / 8.0)
			var b := a + Vector2(width / 12.0, depth / 8.0)
			var trim := i == 0 or i == 11 or j == 0 or j == 7
			var tint := SLATE.lightened(0.24) if trim else OYSTER.lerp(Color("#b49e89"), posmod(i * 3 + j * 7, 11) * 0.026)
			_ground_quad(surface, a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), tint, 0.20)


static func _ground_quad(surface: SurfaceTool, a: Vector2, b: Vector2, c: Vector2,
		d: Vector2, tint: Color, lift: float) -> void:
	var positions := [a, b, d, b, c, d]
	if (b - a).cross(d - a) < 0.0:
		positions.reverse()
	for at: Vector2 in positions:
		surface.set_normal(Vector3.UP)
		surface.set_color(tint)
		surface.add_vertex(_floor(at, lift))


static func _gateway(p: Pieces, at: Vector2) -> void:
	var level := _floor(at, 0.17)
	for z: float in [-0.75, 0.75]:
		var start := level + Vector3(-2.87, 0.34, z)
		var previous := start
		for step in range(1, 21):
			var a := step * PI / 20.0
			var next := level + Vector3(-cos(a) * 2.87, 0.34 + pow(sin(a), 0.52) * 4.07, z)
			p.beam(previous, next, 0.16, TERRACOTTA)
			if step % 3 == 0 and z < 0.0:
				p.beam(next, next + Vector3(0, 0, 1.5), 0.082, BRONZE)
			previous = next
		for x: float in [-2.87, 2.87]:
			var foot := level + Vector3(x, 0.17, z)
			p.box(foot, Vector3(0.52, 0.49, 0.56), SLATE, true)
	p.box(level + Vector3(0, 3.83, -0.80), Vector3(3.12, 0.56, 0.16), INK)
	p.sign("ASTER GARDEN", level + Vector3(0, 3.83, -0.90), 46, PI, 0.0065)
	for x in range(-4, 5):
		var at_light := level + Vector3(x * 0.47, 3.66, 0.0)
		p.drum(at_light, 0.115, 0.28, INK)
		p.drum(at_light - Vector3.UP * 0.15, 0.13, 0.09, Color("#fce9a8"))


static func _pergola(p: Pieces, at: Vector2) -> void:
	var level := _floor(at, 0.20)
	for x: float in [-4.3, 4.3]:
		for z: float in [-4.15, 4.15]:
			var foot := _floor(at + Vector2(x, z), 0.20)
			var cap := level + Vector3(x, 3.65, z)
			p.beam(foot, cap, 0.26, INK)
			p.box(foot + Vector3.UP * 0.34, Vector3(0.55, 0.68, 0.55), OYSTER, true)
			p.beam(cap + Vector3.DOWN * 0.47, cap - Vector3(0, 0, signf(z) * 0.85), 0.12, INK)
		p.beam(level + Vector3(x, 3.48, -4.85), level + Vector3(x, 3.48, 4.85), 0.23, TERRACOTTA)
	for n in range(-12, 13):
		var z := n * 0.37
		p.beam(level + Vector3(-4.75, 3.72, z), level + Vector3(4.75, 3.72, z), 0.13, TIMBER)
		if n % 6 == 0:
			for x: float in [-2.4, 2.4]:
				p.drum(level + Vector3(x, 3.35, z), 0.24, 0.46, INK)
				p.drum(level + Vector3(x, 3.11, z), 0.29, 0.07, Color("#fce8bb"))
	for z: float in [-2.7, 2.7]:
		_bench(p, at + Vector2(-2.4, z), 0.0 if z < 0.0 else PI)


static func _bench(p: Pieces, at: Vector2, direction: float) -> void:
	var ground := _floor(at, 0.22)
	var tangent := Vector3.RIGHT.rotated(Vector3.UP, direction)
	var normal := tangent.cross(Vector3.UP)
	for leg: float in [-1.25, 1.25]:
		p.box(ground + tangent * leg + Vector3.UP * 0.22, Vector3(0.13, 0.44, 0.52), INK, false, normal)
	for index in 5:
		p.box(ground + Vector3.UP * 0.46 + normal * (index - 2.0) * 0.087,
				Vector3(3.05, 0.08, 0.073), TIMBER, false, normal)
		p.box(ground + Vector3.UP * (0.65 + index * 0.066) + normal * 0.25,
				Vector3(3.05, 0.057, 0.068), TIMBER, false, normal)
	p.box(ground + Vector3.UP * 0.46, Vector3(2.94, 0.08, 0.43), TIMBER, true, normal)


static func _bed(p: Pieces, at: Vector2, radius: float) -> void:
	const SIDES := 14
	var top := _floor(at, 0.54)
	p.drum(top - Vector3.UP * 0.29, radius * 2.0, 0.57, SLATE)
	p.drum(top - Vector3.UP * 0.02, radius * 2.0 + 0.085, 0.10, OYSTER)
	p.drum(top + Vector3.UP * 0.028, radius * 1.89, 0.018, Color("#65513c"))
	for i in SIDES:
		var angle := i * TAU / SIDES
		var from := top + Vector3(cos(angle), 0.018, sin(angle)) * (radius * 1.006)
		p.box(from - Vector3.UP * 0.235, Vector3(0.048, 0.37, 0.039), SLATE.darkened(0.24))
	var collider_radius := radius * 0.68
	p.box(top - Vector3.UP * 0.20, Vector3(collider_radius * 2.0, 0.49, collider_radius * 2.0), SLATE, true)


static func _stage(p: Pieces, at: Vector2) -> void:
	var center := _floor(at, 0.20)
	p.drum(center + Vector3.UP * 0.16, 5.4, 0.32, OYSTER)
	p.drum(center + Vector3.UP * 0.32, 4.93, 0.095, SLATE)
	for strand in 3:
		var previous := center
		for step in 19:
			var t := step / 18.0
			var angle := t * 1.52 * PI + strand * TAU / 3.0
			var radius := 1.63 - 0.55 * t
			var next := center + Vector3(cos(angle) * radius, 0.40 + 4.62 * t, sin(angle) * radius)
			if step > 0:
				p.beam(previous, next, 0.138, [TERRACOTTA, BRONZE, Color("#db8e50")][strand])
			if step in [4, 9, 14]:
				var back := angle + TAU / 3.0
				p.beam(next, center + Vector3(cos(back) * radius, 0.40 + 4.62 * t, sin(back) * radius), 0.052, BRONZE)
			previous = next
	_bench(p, at + Vector2(-4.8, 0), PI * 0.5)
	_bench(p, at + Vector2(0, 3.7), PI)


static func _wayfinding(p: Pieces, at: Vector2, title: String, yaw: float) -> void:
	var base := _floor(at, 0.19)
	var face := Vector3.BACK.rotated(Vector3.UP, yaw)
	p.box(base + Vector3.UP * 0.21, Vector3(2.62, 0.42, 0.67), OYSTER, true, -face)
	p.box(base + Vector3.UP * 0.68, Vector3(2.49, 0.62, 0.28), INK, true, -face)
	for direction: float in [-1.0, 1.0]:
		p.box(base + Vector3.UP * 0.68 + face * (0.152 * direction), Vector3(2.28, 0.49, 0.027), SLATE, false, -face)
		p.sign(title, base + Vector3.UP * 0.70 + face * (0.172 * direction), 39,
				yaw if direction > 0 else yaw + PI, 0.0058)
