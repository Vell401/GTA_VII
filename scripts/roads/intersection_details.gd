extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const STONE := Color("#baab98")
const OYSTER := Color("#f0e6cf")
const AMBER := Color("#d9a64a")
const ASPHALT := Color("#414345")
const WALK_LEVEL := 0.309


static func build(parent: Node3D, crossings: Array) -> void:
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	paint.set_material(Surfaces.road_marking(Color.WHITE, true))
	var fixtures := SurfaceTool.new()
	fixtures.begin(Mesh.PRIMITIVE_TRIANGLES)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.92
	fixtures.set_material(finish)
	var corners := SurfaceTool.new()
	corners.begin(Mesh.PRIMITIVE_TRIANGLES)
	corners.set_material(Surfaces.plazas())
	var junctions := {}
	for crossing: Dictionary in crossings:
		var center: Vector2 = crossing.center
		var lateral := Vector2.RIGHT if crossing.horizontal else Vector2.DOWN
		var longitudinal := Vector2.DOWN if crossing.horizontal else Vector2.RIGHT
		var width: float = crossing.width
		var stripes := maxi(4, roundi((width - 0.6) / 1.24))
		var pitch := (width - 0.5) / stripes
		for i in stripes:
			var stripe := center + lateral * (-width * 0.5 + 0.25 + (i + 0.5) * pitch)
			var shade := OYSTER.lerp(Color("#b3aa99"), float((i * 13 + stripes) % 9) * 0.012)
			_rect(paint, stripe, lateral * pitch * 0.61 + longitudinal * 2.45, 0.200, shade)
		if not crossing.landing:
			continue
		junctions[crossing.junction] = crossing
		var arm: Vector2 = crossing.arm
		var inbound := Vector2(arm.y, -arm.x)
		_rect(paint, center + arm * 2.32 + inbound * (width * 0.255),
				lateral * (width * 0.47) + longitudinal * 0.34, 0.196, OYSTER)
		for s: float in [-1.0, 1.0]:
			var outward := lateral * s
			var curb := center + outward * (width * 0.5)
			var panel := curb + outward * 0.46
			var slope := outward * 0.067
			var height := _ramp_level(Vector2(0.46, 2.2)) + 0.012
			_rect(fixtures, panel, lateral * 0.32 + longitudinal * 1.84, height, AMBER, slope)
			for row in range(-1, 2):
				for column in range(-5, 6):
					var dot := panel + longitudinal * column * 0.154 + outward * row * 0.095
					_rect(fixtures, dot, Vector2.ONE * 0.056, height + 0.005 + row * 0.095 * 0.067, Color("#f1c15e"), slope)
			var drain := curb - outward * 0.34 + arm * 2.0
			_rect(fixtures, drain, lateral * 0.47 + longitudinal * 0.77, 0.196, ASPHALT)
			for rung in range(-3, 4):
				var bar := drain + longitudinal * rung * 0.092
				_rect(fixtures, bar, lateral * 0.31 + longitudinal * 0.028, 0.202, Color("#75756e"))
	for crossing: Dictionary in junctions.values():
		_corners(corners, crossing.junction, crossing.half_widths, crossing.walk_widths)
	_finish(parent, paint, "ZebraCrossings", false)
	_finish(parent, fixtures, "CrossingFixtures", false)
	_finish(parent, corners, "SidewalkCorners", true)


static func _corners(surface: SurfaceTool, junction: Vector2, half: Vector2, walk: Vector2) -> void:
	var xs := PackedFloat32Array([0.0, 0.12, 0.88, 1.18, 1.73, 2.2, walk.x, 3.25, 3.48, 4.1, 6.3, 8.2])
	var zs := PackedFloat32Array([0.0, 0.12, 0.88, 1.18, 1.73, 2.2, walk.y, 3.25, 3.48, 4.1, 6.3, 8.2])
	xs.sort()
	zs.sort()
	for ix in [-1, 1]:
		for iz in [-1, 1]:
			var sign_value := Vector2(ix, iz)
			var origin := junction + half * sign_value
			for x in xs.size() - 1:
				for z in zs.size() - 1:
					if xs[x] >= walk.x - 0.001 and zs[z] >= walk.y - 0.001:
						continue
					var local_a := Vector2(xs[x], zs[z])
					var local_b := Vector2(xs[x + 1], zs[z + 1])
					var a := local_a * sign_value + origin
					var b := local_b * sign_value + origin
					var tint := STONE.lightened(0.08) if (x + z * 3) % 8 == 3 else STONE
					var positions := [a, Vector2(b.x, a.y), Vector2(a.x, b.y), Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
					if ix != iz:
						positions.reverse()
					for p: Vector2 in positions:
						var level := _ramp_level(((p - origin) * sign_value).abs())
						surface.set_color(tint)
						surface.set_normal(Vector3.UP)
						surface.add_vertex(Vector3(p.x, Terrain.surface_at(p.x, p.y) + level, p.y))


static func _ramp_level(local: Vector2) -> float:
	var x_ramp := (1.0 - smoothstep(0.93, 1.10, absf(local.y - 2.2))) * maxf(0.0, 0.134 - local.x * 0.067)
	var z_ramp := (1.0 - smoothstep(0.93, 1.10, absf(local.x - 2.2))) * maxf(0.0, 0.134 - local.y * 0.067)
	return WALK_LEVEL - maxf(x_ramp, z_ramp)


static func _rect(surface: SurfaceTool, center: Vector2, size: Vector2, level: float, color: Color,
		slope := Vector2.ZERO) -> void:
	var a := center - size * 0.5
	var b := center + size * 0.5
	for at: Vector2 in [a, Vector2(b.x, a.y), Vector2(a.x, b.y), Vector2(b.x, a.y), b, Vector2(a.x, b.y)]:
		surface.set_color(color)
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(at.x, Terrain.surface_at(at.x, at.y) + level + (at - center).dot(slope), at.y))


static func _finish(parent: Node3D, surface: SurfaceTool, title: String, solid: bool) -> void:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = surface.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	if solid:
		node.create_trimesh_collision()
