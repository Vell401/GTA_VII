extends Node3D

const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const Fabric := preload("res://scripts/districts/public_fabric.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Fleet := preload("res://scripts/life/bay_fleet.gd")
const Foam := preload("res://shaders/launch_wake.gdshader")
const WHITE := Color("#ede3cd")
const TEAL := Color("#286a70")
const INK := Color("#2a4552")
const ORANGE := Color("#ca664b")
const LENGTH := 20.0
const ROUTE_ORIGIN := Vector2(158.0, -1601.0)
const ROUTE_RADIUS := Vector2(775.0, 94.0)
const SPEED := 7.3

var _water: ShaderMaterial
var _fleet: Array[Node3D] = []
var _contacts := PackedVector4Array()
var _contact_timer := 0.0
var _ferry_distance := 140.0
var _ferry: Node3D
var _bearing := 1.33
var _hull: Node3D


func _ready() -> void:
	name = "BayHarborLaunch"
	var pieces := Pieces.new(self, "LumaHarborLaunch")
	_hull = pieces.group
	_build_hull(pieces)
	_build_cabins(pieces)
	pieces.finish()
	_add_wake(_hull, LENGTH, Vector2(23.0, 73.0))
	_ferry = Fleet.ferry(self)
	_add_wake(_ferry, 35.0, Vector2(41.0, 114.0))
	var anchored := Fleet.feeder(self, "MadrigalRoadstead", "MADRIGAL", 3)
	anchored.position = Vector3(-713, Terrain.SEA_LEVEL, -1491)
	anchored.rotation.y = 1.14
	var port := Fleet.feeder(self, "JuniperSound", "JUNIPER SOUND", 8)
	port.position = Vector3(1510, Terrain.SEA_LEVEL, -1245)
	port.rotation.y = -1.19
	_fleet = [_hull, _ferry, anchored, port]
	_contacts.resize(_fleet.size())
	var water := get_parent().get_node_or_null("LumaBayWater") as MeshInstance3D
	if water:
		_water = water.material_override as ShaderMaterial
	_follow_route(0.0)


static func _add_wake(vessel: Node3D, length: float, size: Vector2) -> void:
	var wake := MeshInstance3D.new()
	wake.name = "DisplacementWake"
	var surface := PlaneMesh.new()
	surface.size = size
	var material := ShaderMaterial.new()
	material.shader = Foam
	material.set_shader_parameter("wave_field", preload("res://assets/surfaces/bay_wave_field.png"))
	surface.material = material
	wake.mesh = surface
	wake.position = Vector3(0, 0.023, length * 0.47 + surface.size.y * 0.5)
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vessel.add_child(wake)


func _physics_process(delta: float) -> void:
	_follow_route(delta)


func _follow_route(delta: float) -> void:
	var along := Vector2(-sin(_bearing), cos(_bearing)) * ROUTE_RADIUS
	_bearing = fposmod(_bearing + SPEED * delta / along.length(), TAU)
	var xz := ROUTE_ORIGIN + Vector2.from_angle(_bearing) * ROUTE_RADIUS
	_hull.position = Vector3(xz.x, Terrain.SEA_LEVEL, xz.y)
	_hull.rotation.y = atan2(-along.x, -along.y)
	# Straight coastal legs and 54 m turning circles east of Paloma Pier.
	const LEG := 666.0
	const RADIUS := 54.0
	const HALF := LEG + PI * RADIUS
	_ferry_distance = fposmod(_ferry_distance + 8.7 * delta, HALF * 2.0)
	var leg_distance := fmod(_ferry_distance, HALF)
	var local := Vector2(minf(leg_distance, LEG) - LEG * 0.5, -RADIUS)
	var heading := Vector2.RIGHT
	if leg_distance >= LEG:
		var turn := (leg_distance - LEG) / RADIUS
		local = Vector2(LEG * 0.5 + sin(turn) * RADIUS, -cos(turn) * RADIUS)
		heading = Vector2.from_angle(turn)
	if _ferry_distance >= HALF:
		local = -local
		heading = -heading
	_ferry.position = Vector3(480 + local.x, Terrain.SEA_LEVEL, -1425 + local.y)
	_ferry.rotation.y = atan2(-heading.x, -heading.y)
	_contact_timer -= delta
	if _water and _contact_timer <= 0.0:
		_contact_timer = 0.10
		for i in _fleet.size():
			var boat := _fleet[i]
			var axis := boat.transform.basis.z
			_contacts[i] = Vector4(boat.position.x, boat.position.z, axis.x, axis.z)
		_water.set_shader_parameter("vessels", _contacts)


static func _build_hull(p: Pieces) -> void:
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var widths := [0.07, 0.94, 1.9, 2.62, 2.92, 3.02, 3.0, 2.83, 2.62]
	for i in widths.size() - 1:
		var bow := i / float(widths.size() - 1)
		var back := (i + 1.0) / (widths.size() - 1)
		for side: float in [-1.0, 1.0]:
			var z0 := LENGTH * (bow - 0.5)
			var z1 := LENGTH * (back - 0.5)
			var a := Vector3(widths[i] * side, 1.92 + 0.31 * (1.0 - bow), z0)
			var b := Vector3(widths[i + 1] * side, 1.92 + 0.31 * (1.0 - back), z1)
			var chine_a := Vector3(a.x * 0.86, 0.59, z0 + 0.14)
			var chine_b := Vector3(b.x * 0.86, 0.59, z1 + 0.14)
			Fabric.quad(hull, a, b, chine_b, chine_a, WHITE)
			Fabric.quad(hull, chine_a, chine_b, Vector3(b.x * 0.47, -0.78, z1 + 0.40),
					Vector3(a.x * 0.47, -0.78, z0 + 0.40), TEAL)
			Fabric.quad(hull, a, b, Vector3(0, b.y, z1), Vector3(0, a.y, z0), WHITE.darkened(0.14))
			var band_a := a.lerp(chine_a, 0.65) + Vector3.RIGHT * side * 0.019
			var band_b := b.lerp(chine_b, 0.65) + Vector3.RIGHT * side * 0.019
			Fabric.quad(hull, band_a + Vector3.UP * 0.08, band_b + Vector3.UP * 0.08,
					band_b - Vector3.UP * 0.12, band_a - Vector3.UP * 0.12, ORANGE)
			if i > 0:
				var cap := a + Vector3.UP * 0.78
				p.beam(a + Vector3.UP * 0.06, cap, 0.068, INK)
				p.beam(cap, b + Vector3.UP * 0.78, 0.075, INK)
	Fabric.quad(hull, Vector3(-2.62, 1.92, 10.0), Vector3(2.62, 1.92, 10.0),
			Vector3(1.23, -0.78, 10.40), Vector3(-1.23, -0.78, 10.40), WHITE)
	Fabric.mesh(p, hull, 0.48)


static func _build_cabins(p: Pieces) -> void:
	for level in [Vector3(0, 2.75, -0.76), Vector3(0, 4.12, -3.08)]:
		var upper: bool = level.y > 4.0
		var dimensions := Vector3(4.41, 1.36, 11.46) if not upper else Vector3(3.77, 1.28, 4.58)
		p.box(level, dimensions, WHITE)
		p.box(level + Vector3.UP * 0.73, dimensions * Vector3(1.035, 0.16, 1.05), TEAL)
		for side: float in [-1.0, 1.0]:
			var count := 8 if not upper else 3
			for i in count:
				var run := dimensions.z * ((i + 0.5) / count - 0.5)
				p.box(level + Vector3(side * (dimensions.x * 0.5 + 0.015), 0.14, run),
						Vector3(0.04, 0.67, dimensions.z / count * 0.82), INK.lightened(float(i % 3) * 0.05))
			p.box(level + Vector3(0, 0.12, side * (dimensions.z * 0.5 + 0.016)),
					Vector3(dimensions.x * 0.80, 0.69, 0.041), INK)
	var root := Vector3(0, 5.0, -2.91)
	p.beam(root, root + Vector3(0, 1.45, 0.28), 0.13, TEAL)
	p.beam(root + Vector3(-0.74, 1.10, 0.22), root + Vector3(0.74, 1.10, 0.22), 0.09, WHITE)
	p.drum(root + Vector3(0, 1.22, 0.23), 0.44, 0.15, WHITE)
	p.box(Vector3(0, 2.26, 7.1), Vector3(3.88, 0.36, 2.84), TEAL)
	p.sign("LUMA HARBOR", Vector3(-2.27, 2.52, 4.2), 46, -PI * 0.5, 0.008)
	p.sign("LUMA HARBOR", Vector3(2.27, 2.52, 4.2), 46, PI * 0.5, 0.008)
