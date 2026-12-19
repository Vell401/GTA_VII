extends RefCounted

const Pieces := preload("res://scripts/world/model_pieces.gd")
const Fabric := preload("res://locations/harbor_fleet/hull_surface.gd")
const CREAM := Color("#e8e1c9")
const HULL := Color("#354958")
const DECK := Color("#6a746e")
const RUST := Color("#a4523d")
const GLASS := Color("#284b5d")
const MINT := Color("#64a99a")
const CARGO := [Color("#984c3c"), Color("#738f89"), Color("#c1ab84"), Color("#557480")]


# Each station gives the half beam and the sheer at that point along the keel.
static func _hull(p: Pieces, length: float, beam: float, freeboard: float, x: float, paint: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations := [Vector2(-0.5, 0.012), Vector2(-0.45, 0.45), Vector2(-0.36, 0.86),
			Vector2(-0.23, 1.0), Vector2(0.29, 1.0), Vector2(0.44, 0.85), Vector2(0.5, 0.65)]
	for i in stations.size() - 1:
		var a: Vector2 = stations[i]
		var b: Vector2 = stations[i + 1]
		for side: float in [-1.0, 1.0]:
			var rail_a := Vector3(x + side * beam * a.y, freeboard * (1.0 + 0.28 * pow(1.0 - a.y, 2.0)), a.x * length)
			var rail_b := Vector3(x + side * beam * b.y, freeboard * (1.0 + 0.28 * pow(1.0 - b.y, 2.0)), b.x * length)
			var boot_a := Vector3(x + side * beam * a.y * 0.89, freeboard * 0.16, rail_a.z + 0.009 * length)
			var boot_b := Vector3(x + side * beam * b.y * 0.89, freeboard * 0.16, rail_b.z + 0.009 * length)
			var bilge_a := boot_a + Vector3.DOWN * 2.5
			var bilge_b := boot_b + Vector3.DOWN * 2.5
			var keel_a := Vector3(x, bilge_a.y - .12 * beam * a.y, bilge_a.z)
			var keel_b := Vector3(x, bilge_b.y - .12 * beam * b.y, bilge_b.z)
			Fabric.quad(surface, rail_a, rail_b, boot_b, boot_a, paint)
			Fabric.quad(surface, boot_a, boot_b, bilge_b, bilge_a, RUST)
			Fabric.quad(surface, bilge_a, bilge_b, keel_b, keel_a, RUST.darkened(.21))
			Fabric.quad(surface, rail_a, rail_b, Vector3(x, rail_b.y, rail_b.z), Vector3(x, rail_a.y, rail_a.z), DECK)
			if i == 0:
				Fabric.end_plate(surface, rail_a, boot_a, bilge_a, keel_a, paint, RUST)
			if i == stations.size() - 2:
				Fabric.end_plate(surface, rail_b, boot_b, bilge_b, keel_b, paint, RUST)
	Fabric.mesh(p, surface, 0.38)


static func feeder(parent: Node3D, title: String, hull_name: String, load_pattern: int) -> Node3D:
	var p := Pieces.new(parent, title)
	_hull(p, 126.0, 9.8, 5.7, 0.0, HULL)
	# ISO containers sit on six transverse bays, leaving a clear forecastle.
	for bay in 6:
		for lane in 6:
			var tiers := 1 + ((bay * 13 + lane * 7 + load_pattern) % 4)
			for tier in tiers:
				var tint: Color = CARGO[(bay * 7 + lane + tier * 3 + load_pattern) % CARGO.size()]
				var pos := Vector3((lane - 2.5) * 2.49, 7.16 + tier * 2.66, -33.0 + bay * 12.45)
				p.box(pos, Vector3(2.42, 2.58, 12.17), tint)
				if lane == 0 or lane == 5:
					var side := -1.0 if lane == 0 else 1.0
					for rib in 9:
						p.box(pos + Vector3(side * 1.225, 0, (rib - 4.0) * 1.26),
								Vector3(0.06, 2.34, 0.15), tint.darkened(0.12))
	# Working deck and bow fittings sit ahead of the first stack.
	for side: float in [-1, 1]:
		var foredeck := [Vector3(8.35 * side, 6.72, -43.0), Vector3(4.35 * side, 7.1, -56.0),
				Vector3(side * 0.24, 8.05, -62.1)]
		for i in 2:
			for post in 6:
				var at: Vector3 = foredeck[i].lerp(foredeck[i + 1], post / 6.0)
				p.beam(at - Vector3.UP * 1.1, at, 0.09, CREAM)
			p.beam(foredeck[i], foredeck[i + 1], 0.14, CREAM)
		p.drum(Vector3(side * 3.55, 6.6, -49.0), 1.22, 1.1, DECK)
		p.sign(hull_name, Vector3(side * 9.79, 3.84, -25.4), 52, PI * side * 0.5, 0.035)
	for deck in 4:
		var y := 7.2 + deck * 2.75
		p.box(Vector3(0, y, 42), Vector3(14.1, 2.7, 14.8), CREAM)
		p.box(Vector3(0, y + 1.31, 42), Vector3(15.7, 0.21, 15.6), DECK)
		for side: float in [-1.0, 1.0]:
			for win in 5:
				p.box(Vector3(side * 7.08, y + 0.2, 36 + win * 2.8), Vector3(0.12, 0.85, 1.0), GLASS)
	p.box(Vector3(0, 18.3, 39.5), Vector3(18.9, 3.1, 8.6), CREAM)
	p.box(Vector3(0, 18.65, 39.2), Vector3(19.0, 1.17, 8.8), GLASS)
	p.box(Vector3(0, 20.0, 39.5), Vector3(19.35, 0.41, 9.1), CREAM)
	p.box(Vector3(0, 16.9, 47.8), Vector3(5, 9.6, 4.3), RUST)
	p.box(Vector3(0, 21.7, 47.8), Vector3(5, 1.2, 4.3), HULL)
	p.beam(Vector3(0, 20.1, 38), Vector3(0, 27.1, 39), 0.32, CREAM)
	p.beam(Vector3(-2.8, 25.0, 38.7), Vector3(2.8, 25.0, 38.7), 0.23, CREAM)
	# Two folded cargo derricks laid out over the port side.
	for z: float in [-28, 12]:
		p.drum(Vector3(-8.1, 11.6, z), 1.55, 11.9, CREAM)
		p.beam(Vector3(-8.1, 16.8, z), Vector3(-8.1, 19.8, z + 19.2), 0.76, CREAM)
		p.beam(Vector3(-8.1, 22.1, z), Vector3(-8.1, 19.8, z + 19.2), 0.17, HULL)
		p.beam(Vector3(-8.1, 16.8, z), Vector3(-8.1, 22.1, z), 0.56, CREAM)
	Fabric.finish(p, [GLASS])
	return p.group


static func ferry(parent: Node3D) -> Node3D:
	var p := Pieces.new(parent, "CalaFernPassengerFerry")
	for side: float in [-1.0, 1.0]:
		_hull(p, 35, 1.52, 2.8, side * 3.48, MINT)
	p.box(Vector3(0, 2.82, 0.6), Vector3(9.55, 0.62, 26.4), CREAM)
	for level in 2:
		var z := 0.8 - level * 2.4
		var length := 22.8 - level * 8.4
		var width := 8.55 - level * 1.3
		var y := 4.3 + level * 2.65
		p.box(Vector3(0, y, z), Vector3(width, 2.3, length), CREAM)
		p.box(Vector3(0, y + 0.14, z), Vector3(width + 0.04, 1.32, length + 0.05), GLASS)
		for i in 9:
			for side: float in [-1.0, 1.0]:
				p.beam(Vector3(side * (width * 0.5 + 0.025), y - 0.52, z + (i / 8.0 - 0.5) * length),
						Vector3(side * (width * 0.5 + 0.025), y + 0.82, z + (i / 8.0 - 0.5) * length + 0.25), 0.12, CREAM)
		p.box(Vector3(0, y + 1.28, z + 0.9), Vector3(width + 0.76, 0.38, length + 2.7), MINT)
	for x: float in [-2.4, 2.4]:
		p.beam(Vector3(x, 5.8, 8.3), Vector3(x, 8.5, 9.8), 0.9, HULL)
	p.drum(Vector3(0, 8.85, -3.2), 1.3, 0.5, CREAM)
	Fabric.finish(p, [GLASS])
	return p.group
