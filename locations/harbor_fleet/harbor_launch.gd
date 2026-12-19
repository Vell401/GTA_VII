extends RefCounted

const Pieces := preload("res://scripts/world/model_pieces.gd")
const Fabric := preload("res://locations/harbor_fleet/hull_surface.gd")
const WHITE := Color("#ede3cd")
const TEAL := Color("#286a70")
const INK := Color("#2a4552")
const ORANGE := Color("#ca664b")
const LENGTH := 20.0


static func build(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "LumaHarborLaunch")
	_build_hull(pieces)
	_build_cabins(pieces)
	Fabric.finish(pieces, [INK, INK.lightened(.05), INK.lightened(.10)])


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
			var bilge_a := Vector3(a.x * .47, -.78, z0 + .40)
			var bilge_b := Vector3(b.x * .47, -.78, z1 + .40)
			var keel_a := Vector3(0, -.78 - .13 * absf(a.x), bilge_a.z)
			var keel_b := Vector3(0, -.78 - .13 * absf(b.x), bilge_b.z)
			Fabric.quad(hull, a, b, chine_b, chine_a, WHITE)
			Fabric.quad(hull, chine_a, chine_b, bilge_b, bilge_a, TEAL)
			Fabric.quad(hull, bilge_a, bilge_b, keel_b, keel_a, TEAL.darkened(.18))
			if i == 0:
				Fabric.end_plate(hull, a, chine_a, bilge_a, keel_a, WHITE, TEAL)
			if i == widths.size() - 2:
				Fabric.end_plate(hull, b, chine_b, bilge_b, keel_b, WHITE, TEAL)
			Fabric.quad(hull, a, b, Vector3(0, b.y, z1), Vector3(0, a.y, z0), WHITE.darkened(0.14))
			var band_a := a.lerp(chine_a, 0.65) + Vector3.RIGHT * side * 0.019
			var band_b := b.lerp(chine_b, 0.65) + Vector3.RIGHT * side * 0.019
			Fabric.quad(hull, band_a + Vector3.UP * 0.08, band_b + Vector3.UP * 0.08,
					band_b - Vector3.UP * 0.12, band_a - Vector3.UP * 0.12, ORANGE)
			if i > 0:
				var cap := a + Vector3.UP * 0.78
				p.beam(a + Vector3.UP * 0.06, cap, 0.068, INK)
				p.beam(cap, b + Vector3.UP * 0.78, 0.075, INK)
	Fabric.mesh(p, hull, 0.38)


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
