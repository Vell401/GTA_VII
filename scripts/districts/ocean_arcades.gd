extends RefCounted

const Plot := preload("res://scripts/districts/arcade_plot.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Geometry := preload("res://scripts/buildings/building_builder.gd").Geometry
const Streamer := preload("res://scripts/world/city_streamer.gd")

const EXCHANGE := Vector2(-139, -942)
const NURSERY := Vector2(-87.4, -967)
const TILE_WORKS := Vector2(-27.5, -943.3)
const BOAT_SHED := Vector2(283, -943)
const LIME := Color("#d9c8ac")
const STONE := Color("#baaa90")
const BRICK := Color("#b17c61cc")
const GREEN_TILE := Color("#457777df")
const ENAMEL := Color("#315c61")
const IRON := Color("#3547463b")
const COPPER := Color("#97735249")
const CEDAR := Color("#996d48")
const ECRU := Color("#fff1cc")
const INK := Color("#35474b")
const SAGE := Color("#818d72")
const LEAF := Color("#537352")
const CLAY := Color("#ba7555")
const OCHRE := Color("#d1a462")
const GLAZING := Color("#afcbc73e")

# Positions are in city metres. Long beds flank the station walk and court exits.
const PLANTERS := [
	[0, Vector2(-155.7, -938.5), Vector2(5.2, 2.45), "tree", 0],
	[0, Vector2(-145.7, -937.9), Vector2(3.9, 1.8), "", 1],
	[0, Vector2(-122.3, -951.9), Vector2(2.35, 4.8), "", 2],
	[0, Vector2(-132.4, -965.7), Vector2(6.6, 3.2), "tree", 2],
	[0, Vector2(-128.6, -976.4), Vector2(5.5, 2.6), "palm", 1],
	[1, Vector2(-76.5, -968.5), Vector2(3.6, 5.2), "tree", 2],
	[1, Vector2(-73.0, -976.2), Vector2(4.4, 2.8), "", 1],
	[2, Vector2(-48.3, -951.6), Vector2(3.6, 5.7), "tree", 1],
	[2, Vector2(-35.6, -938.3), Vector2(5.2, 2.2), "", 3],
	[2, Vector2(-10.2, -951.1), Vector2(3.8, 6.2), "tree", 0],
	[3, Vector2(268.1, -939.5), Vector2(4.1, 2.75), "tree", 3],
	[3, Vector2(299.0, -948.4), Vector2(3.8, 4.6), "palm", 2],
]


static func prepare(layout: Dictionary) -> void:
	for bed: Array in PLANTERS:
		var at: Vector2 = bed[1]
		var size: Vector2 = bed[2]
		var species: String = bed[3]
		var variant: int = bed[4]
		var soil := Terrain.surface_at(at.x, at.y) + 0.665
		if not species.is_empty():
			_plant(layout.props, species, at, soil, 0.92 + variant * 0.055, variant)
		var along := Vector2.RIGHT if size.x > size.y else Vector2.DOWN
		for i in 7:
			if i == 3 and not species.is_empty():
				continue
			var spot := at + along * (i - 3) * (maxf(size.x, size.y) - 1.35) / 6.0
			spot += along.orthogonal() * sin(i * 2.09 + variant) * 0.32
			_plant(layout.props, "agave" if i % 4 == 0 else "shrub", spot, soil,
				0.53 + 0.072 * ((i + variant) % 4), (i + variant) % 4)


static func _plant(placements: Array, kind: String, point: Vector2, height: float, size: float, variant: int) -> void:
	placements.append({"kind": kind, "position": Vector3(point.x, height, point.y), "variant": variant,
		"rotation": fposmod(point.x * 0.73 + point.y, TAU), "scale": size})


static func build(root: Node3D, streamer: Streamer) -> Dictionary:
	var plots: Array[Plot] = [
		Plot.new(root, "MareaFishExchange", EXCHANGE, 0, Rect2(-14.35, -13.1, 28.7, 13.55)),
		Plot.new(root, "PollenHouse", NURSERY, -PI * 0.5, Rect2(-9.0, -6.5, 18.0, 6.5)),
		Plot.new(root, "BrineTileWorks", TILE_WORKS, 0, Rect2(-13.5, -11.0, 27.0, 11.0)),
		Plot.new(root, "CoralBoatShed", BOAT_SHED, 0, Rect2(-11.0, -7.5, 22.0, 7.5)),
	]
	_exchange(plots[0])
	_nursery(plots[1])
	_tile_works(plots[2])
	_boat_shed(plots[3])
	for bed: Array in PLANTERS:
		_seat_wall(plots[bed[0]], bed[1], bed[2])
	var materials := Plot.finishes()
	var lamps: Array[Dictionary] = []
	for plot in plots:
		plot.finish(materials, streamer)
		lamps.append_array(plot.lamps)
	return {"lights": lamps, "routes": [
		PackedVector2Array([Vector2(-156.0, -943.9), Vector2(-147.5, -944.0), Vector2(-135, -944.0),
			Vector2(-126, -944.0), Vector2(-122.9, -943.1), Vector2(-118.8, -942.8)]),
		PackedVector2Array([Vector2(-75.4, -978.3), Vector2(-79.4, -974.0), Vector2(-79.4, -964.0),
			Vector2(-73.8, -960.7), Vector2(-68.7, -960.3)]),
		PackedVector2Array([Vector2(-49.6, -940.5), Vector2(-43.3, -940.5), Vector2(-37.1, -941.3),
			Vector2(-34.5, -944.4), Vector2(-23.3, -944.4)]),
		PackedVector2Array([Vector2(268.8, -943.3), Vector2(273, -944.5), Vector2(284, -944.5),
			Vector2(293.2, -944.5), Vector2(297.2, -942.7)]),
	]}


static func _seat_wall(plot: Plot, center: Vector2, dimensions: Vector2) -> void:
	var at := plot.group.transform.affine_inverse() * Vector3(center.x,
		Terrain.surface_at(center.x, center.y) + 0.665, center.y)
	var size := dimensions if absf(plot.group.basis.x.x) > 0.5 else Vector2(dimensions.y, dimensions.x)
	var g := plot.shell
	g.box(at - Vector3.UP * 0.23, Vector3(size.x, 0.48, size.y), STONE, true)
	g.box(at + Vector3.UP * 0.013, Vector3(size.x - 0.25, 0.04, size.y - 0.25), Color("#685544"))
	for side: int in [-1, 1]:
		g.box(at + Vector3(0, 0.018, side * (size.y * 0.5 - 0.057)),
			Vector3(size.x + 0.04, 0.14, 0.16), LIME)
		g.box(at + Vector3(side * (size.x * 0.5 - 0.057), 0.018, 0),
			Vector3(0.16, 0.14, size.y - 0.17), LIME)
	var horizontal := size.x >= size.y
	var seat := at + (Vector3.BACK * size.y if horizontal else Vector3.RIGHT * size.x) * 0.5
	for slat in 3:
		var offset := 0.028 + slat * 0.115
		var across := Vector3.BACK if horizontal else Vector3.RIGHT
		var plank := Vector3(size.x - 0.44, 0.074, 0.098) if horizontal else Vector3(0.098, 0.074, size.y - 0.44)
		plot.furniture.box(seat + across * offset + Vector3.UP * 0.099, plank, CEDAR)


static func _exchange(p: Plot) -> void:
	var g := p.shell
	# The southwest corner steps around the footprint of Ocean Terrace 15.
	p.pave(Rect2(-21, -14.2, 39.4, 21.0), Color("#a49b88"))
	p.pave(Rect2(-18.5, -17.5, 36.9, 3.3), Color("#a49b88"))
	p.pave(Rect2(-0.2, -37.4, 18.6, 19.9), Color("#aaa392"))
	p.pave(Rect2(18.4, -2.5, 3.10, 3.8), Color("#a49b88"))
	p.linked_paving.append_array([Rect2(-21, 6.8, 39.4, 4.2), Rect2(21.5, -4.3, 15.0, 8.6)])
	const PITCH := 4.60
	const HALF := 13.80
	for i in 7:
		var x := -HALF + i * PITCH
		g.box(Vector3(x, 2.01, 0), Vector3(0.70, 4.08, 0.76), LIME, true)
		g.box(Vector3(x, 0.35, 0), Vector3(0.83, 0.79, 0.90), GREEN_TILE)
		g.box(Vector3(x, 0.77, 0), Vector3(0.84, 0.095, 0.92), STONE)
		g.box(Vector3(x, 2.14, 0), Vector3(0.86, 0.15, 0.95), STONE)
		if i < 6:
			_arch(p, x + PITCH * 0.5)
	g.box(Vector3(0, 4.11, 0), Vector3(28.55, 0.28, 1.03), LIME)
	g.box(Vector3(0, 4.30, -1.96), Vector3(28.96, 0.19, 5.27), STONE, true)
	g.box(Vector3(0, 4.40, 0.62), Vector3(29.08, 0.075, 0.24), COPPER)
	for x: float in [-13.48, -9.20, -4.60, 0.0, 4.60, 9.20, 13.48]:
		g.box(Vector3(x, 4.03, -2.06), Vector3(0.19, 0.27, 4.33), CEDAR)
	_exchange_receiving(p)
	for side: int in [-1, 1]:
		var x := side * 13.93
		g.box(Vector3(x, 0.54, -8.56), Vector3(0.44, 1.15, 8.35), BRICK, true)
		g.box(Vector3(x, 3.58, -8.56), Vector3(0.44, 1.29, 8.35), LIME, true)
		for z: float in [-12.37, -8.54, -4.78]:
			g.box(Vector3(x, 2.0, z), Vector3(0.43, 2.11, 0.48), BRICK, true)
		for z: float in [-10.47, -6.69]:
			var pane_x := x + side * 0.03
			g.pane(Vector3(pane_x, 1.09, z - 1.64), Vector3(pane_x, 1.09, z + 1.64),
				Vector3(pane_x, 2.95, z + 1.64), Vector3(pane_x, 2.95, z - 1.64), GLAZING)
			g.box(Vector3(x, 2.02, z), Vector3(0.11, 1.89, 0.065), IRON)
			g.box(Vector3(x, 2.44, z), Vector3(0.11, 0.07, 3.44), IRON)
	p.roof(-14.37, 14.37, Vector2(-13.11, 4.30), Vector2(-8.57, 6.20), 0.17, Color("#a56349"))
	p.roof(-14.37, 14.37, Vector2(-8.57, 6.20), Vector2(-4.11, 4.34), 0.17, Color("#b17853"))
	for x: float in [-13.95, -9.2, -4.6, 0.0, 4.6, 9.2, 13.95]:
		g.box(Vector3(x, 2.20, -4.58), Vector3(0.24, 4.44, 0.25), IRON, true)
		g.rod(Vector3(x, 4.07, -12.67), Vector3(x, 5.99, -8.57), 0.08, CEDAR)
		g.rod(Vector3(x, 5.99, -8.57), Vector3(x, 4.12, -4.58), 0.08, CEDAR)
	for i in 41:
		var x := -14.15 + i * 0.706
		g.rod(Vector3(x, 4.34, -13.1), Vector3(x, 6.24, -8.57), 0.058, CLAY, 6)
		g.rod(Vector3(x, 6.24, -8.57), Vector3(x, 4.38, -4.11), 0.058, CLAY, 6)
	_exchange_clock(p)
	for bin in 4:
		var at := Vector3(-10.3 + bin * 6.0, 0, -6.75 - (bin % 2) * 1.0)
		_auction_counter(p, at, bin)
	p.soffit_lamp(Vector3(-7.0, 3.86, -2.98), 0.92, Vector3(0, -1, -0.27), 10.0)
	p.soffit_lamp(Vector3(7.7, 3.88, -4.19), 1.25, Vector3(-0.12, -1, -0.56), 11.5)
	var blade := Vector3(6.90, 3.25, 1.16)
	g.rod(blade + Vector3(0, 0.81, -0.84), blade + Vector3(0, 0.81, 0.68), 0.046, IRON)
	g.box(blade, Vector3(0.14, 1.20, 1.48), ENAMEL)
	for dz: float in [-0.50, 0.50]:
		g.rod(blade + Vector3(0, 0.58, dz), blade + Vector3(0, 0.81, dz), 0.025, COPPER)
	for side: int in [-1, 1]:
		p.letters("FISH", blade + Vector3(side * 0.081, 0.10, 0), side * PI * 0.5, 1.22, 0.42, ECRU)
		p.letters("H A L L", blade + Vector3(side * 0.081, -0.29, 0), side * PI * 0.5, 0.83, 0.19, ECRU)
	g.box(Vector3(-2.2, 3.57, -4.56), Vector3(9.4, 0.62, 0.22), ENAMEL)
	p.letters("MAREA  FISH  EXCHANGE", Vector3(-2.2, 3.57, -4.437), 0, 8.9, 0.38, ECRU)


static func _exchange_receiving(p: Plot) -> void:
	var g := p.shell
	const REAR := -12.67
	for i in 7:
		var x := (i - 3) * 4.60
		g.box(Vector3(x, 2.14, REAR), Vector3(0.73, 4.38, 0.48), BRICK, true)
	g.box(Vector3(0, 3.93, REAR), Vector3(28.33, 0.80, 0.48), BRICK, true)
	g.box(Vector3(0, 4.24, REAR - 0.26), Vector3(28.5, 0.13, 0.17), CEDAR)
	for bay in 6:
		var x := (bay - 2.5) * 4.60
		if bay == 4:
			# Handcarts can reach the landings desk directly from the station court.
			for side: int in [-1, 1]:
				g.box(Vector3(x + side * 1.83, 1.81, REAR), Vector3(0.16, 3.62, 0.56), ENAMEL, true)
				g.box(Vector3(x + side * 1.36, 1.45, REAR + 0.12), Vector3(0.64, 2.90, 0.14), CEDAR, true)
			g.box(Vector3(x, 3.22, REAR), Vector3(3.64, 0.59, 0.37), ENAMEL)
			continue
		var pane_z := REAR + 0.07
		g.box(Vector3(x, 0.53, REAR), Vector3(3.89, 1.11, 0.46), BRICK, true)
		g.box(Vector3(x, 1.07, REAR - 0.016), Vector3(3.96, 0.18, 0.67), LIME)
		for offset: float in [-1.76, -0.58, 0.58, 1.76]:
			g.box(Vector3(x + offset, 2.35, pane_z), Vector3(0.094, 2.4, 0.18), ENAMEL)
		g.box(Vector3(x, 2.95, pane_z), Vector3(3.73, 0.092, 0.19), ENAMEL)
		if bay == 1:
			var board := Vector3(x, 2.30, REAR + 0.21)
			g.box(board, Vector3(3.54, 2.36, 0.25), CEDAR, true)
			g.box(board + Vector3.BACK * 0.16, Vector3(3.33, 2.12, 0.093), ENAMEL)
			p.letters("TODAY'S LANDINGS", board + Vector3(0, 0.65, 0.216), 0, 2.93, 0.29, ECRU)
			p.letters("DOVER SOLE", board + Vector3(-0.49, 0.14, 0.216), 0, 1.81, 0.24, ECRU)
			p.letters("MACKEREL", board + Vector3(-0.53, -0.36, 0.216), 0, 1.75, 0.24, ECRU)
			p.letters("06:40", board + Vector3(1.02, 0.14, 0.216), 0, 0.81, 0.23, OCHRE)
			p.letters("07:10", board + Vector3(1.02, -0.36, 0.216), 0, 0.81, 0.23, OCHRE)
		else:
			g.pane(Vector3(x - 1.83, 1.17, pane_z), Vector3(x + 1.83, 1.17, pane_z),
				Vector3(x + 1.83, 3.54, pane_z), Vector3(x - 1.83, 3.54, pane_z), Color("#a8c4ba68"))
			g.solids.append([Vector3(x, 2.36, pane_z), Vector3(3.67, 2.40, 0.07)])
	p.roof(3.99, 12.35, Vector2(REAR - 0.25, 3.55), Vector2(REAR - 2.40, 3.17), 0.12, ENAMEL)
	for x: float in [4.23, 8.27, 12.04]:
		g.rod(Vector3(x, 2.57, REAR - 0.23), Vector3(x, 3.07, REAR - 2.1), 0.075, COPPER)
	var sign := Vector3(8.17, 3.04, REAR - 2.39)
	g.box(sign, Vector3(5.43, 0.45, 0.16), CEDAR)
	p.letters("FISH   RECEIVING", sign + Vector3.FORWARD * 0.091, PI, 4.74, 0.28, ECRU)
	p.soffit_lamp(Vector3(7.11, 3.17, REAR - 1.22), 0.74, Vector3(0, -1, -0.46), 8.0)
	for placement: Vector3 in [Vector3(-10.70, 0, -10.99), Vector3(-9.45, 0, -10.99),
			Vector3(11.25, 0, -14.05), Vector3(9.92, 0, -14.15)]:
		var count := 3 if placement.x < -10.0 or placement.x > 11.0 else 2
		for tier in count:
			_fish_crate(p, placement + Vector3(0.035 * (tier % 2), 0.43 * tier, 0), tier)


static func _fish_crate(p: Plot, at: Vector3, tier: int) -> void:
	var g := p.furniture
	g.box(at + Vector3.UP * 0.12, Vector3(1.14, 0.19, 0.73), Color("#73543c"))
	for side: int in [-1, 1]:
		for i in 3:
			var y := 0.13 + i * 0.114
			var tint := CEDAR.lightened(((i + tier) % 3) * 0.065)
			g.box(at + Vector3(0, y, side * 0.395), Vector3(1.20, 0.090, 0.075), tint)
			g.box(at + Vector3(side * 0.559, y, 0), Vector3(0.080, 0.090, 0.74), tint)
		for end: int in [-1, 1]:
			g.box(at + Vector3(end * 0.50, 0.21, side * 0.36), Vector3(0.079, 0.42, 0.067), STONE)
	g.solids.append([at + Vector3.UP * 0.21, Vector3(1.20, 0.42, 0.85)])


static func _arch(p: Plot, x: float) -> void:
	const N := 15
	var g := p.shell
	for i in N:
		var a := PI * i / N
		var b := PI * (i + 1) / N
		var lo := Vector3(x - 1.95 * cos(a), 2.16 + 1.40 * sin(a), 0.38)
		var hi := Vector3(x - 1.95 * cos(b), 2.16 + 1.40 * sin(b), 0.38)
		var top_a := Vector3(lo.x, 4.05, lo.z)
		var top_b := Vector3(hi.x, 4.05, hi.z)
		var back := Vector3.FORWARD * 0.76
		g.quad(hi, lo, top_a, top_b, LIME)
		g.quad(lo + back, hi + back, top_b + back, top_a + back, LIME)
		g.quad(lo, hi, hi + back, lo + back, STONE)
		p.roof_faces.append_array(PackedVector3Array([hi, lo, top_a, hi, top_a, top_b,
			lo + back, hi + back, top_b + back, lo + back, top_b + back, top_a + back,
			lo, hi, hi + back, lo, hi + back, lo + back]))
		var left := a + 0.004
		var right := b - 0.004
		var face_z := 0.452 if i == 7 else 0.426
		var color := Color("#d1b598").lightened((i % 3) * 0.027)
		var inner_a := Vector3(x - 1.95 * cos(left), 2.16 + 1.40 * sin(left), face_z)
		var inner_b := Vector3(x - 1.95 * cos(right), 2.16 + 1.40 * sin(right), face_z)
		var outer_a := Vector3(x - 2.16 * cos(left), 2.16 + 1.61 * sin(left), face_z)
		var outer_b := Vector3(x - 2.16 * cos(right), 2.16 + 1.61 * sin(right), face_z)
		g.quad(inner_b, inner_a, outer_a, outer_b, color)
		g.quad(outer_b, outer_a, Vector3(outer_a.x, outer_a.y, lo.z), Vector3(outer_b.x, outer_b.y, lo.z), STONE)


static func _exchange_clock(p: Plot) -> void:
	var g := p.shell
	var axis := Vector3(9.35, 0, -4.91)
	g.box(axis + Vector3.UP * 6.38, Vector3(4.5, 4.16, 4.3), LIME, true)
	g.box(axis + Vector3.UP * 5.01, Vector3(4.75, 0.18, 4.56), GREEN_TILE)
	g.box(axis + Vector3.UP * 8.46, Vector3(4.79, 0.21, 4.59), STONE)
	g.box(axis + Vector3.UP * 8.61, Vector3(4.94, 0.15, 4.77), COPPER)
	g.box(axis + Vector3.UP * 8.96, Vector3(3.44, 0.69, 3.28), ENAMEL)
	for offset: float in [-1.34, -0.89, -0.44, 0, 0.44, 0.89, 1.34]:
		g.box(axis + Vector3(offset, 8.96, 1.67), Vector3(0.10, 0.51, 0.10), LIME)
		g.box(axis + Vector3(-1.75, 8.96, offset), Vector3(0.10, 0.51, 0.11), LIME)
	p.roof(7.44, 11.26, Vector2(-6.77, 9.32), Vector2(-4.91, 10.05), 0.15, COPPER)
	p.roof(7.44, 11.26, Vector2(-4.91, 10.05), Vector2(-3.05, 9.32), 0.15, COPPER)
	for out: Vector3 in [Vector3.LEFT, Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD]:
		var right := Vector3.UP.cross(out)
		var hub := axis + Vector3.UP * 6.76 + out * (2.25 if out.x != 0.0 else 2.15)
		g.rod(hub, hub + out * 0.105, 1.11, ENAMEL, 32)
		g.rod(hub + out * 0.105, hub + out * 0.134, 0.94, ECRU, 32)
		var face := hub + out * 0.154
		for i in 12:
			var r := Vector3.UP * cos(i * TAU / 12.0) + right * sin(i * TAU / 12.0)
			g.rod(face + r * 0.77, face + r * 0.887, 0.029, INK, 5)
		g.rod(face, face + right * 0.31 + Vector3.UP * 0.35, 0.051, INK)
		g.rod(face, face - right * 0.60 + Vector3.UP * 0.31, 0.034, INK)
		g.rod(face, face + out * 0.070, 0.091, COPPER, 10)


static func _auction_counter(p: Plot, at: Vector3, index: int) -> void:
	var g := p.furniture
	g.box(at + Vector3.UP * 0.40, Vector3(3.72, 0.80, 1.37), Color("#668886"), true)
	for upright: float in [-1.76, 0, 1.76]:
		g.box(at + Vector3(upright, 0.43, 0.685), Vector3(0.083, 0.74, 0.065), ENAMEL)
	var front := at + Vector3(0, 0.88, 0.72)
	var back := at + Vector3(0, 1.55, -0.72)
	var rim := Vector3.RIGHT * 1.90
	g.quad(back - rim, back + rim, front + rim, front - rim, Color("#cad8d0"))
	p.roof_faces.append_array(PackedVector3Array([back - rim, back + rim, front + rim,
		back - rim, front + rim, front - rim]))
	g.box(front - Vector3.UP * 0.038, Vector3(3.84, 0.16, 0.10), ECRU)
	g.box(back - Vector3.UP * 0.42, Vector3(3.83, 0.89, 0.12), CEDAR)
	for side: int in [-1, 1]:
		var edge := Vector3.RIGHT * side * 1.89
		var base := at + Vector3(edge.x, 0.79, 0)
		g.quad(front + edge, back + edge, base + Vector3.FORWARD * 0.72, base + Vector3.BACK * 0.72, CEDAR)
		g.quad(back + edge, front + edge, base + Vector3.BACK * 0.72, base + Vector3.FORWARD * 0.72, CEDAR)
	for dx: float in [-1.89, -0.61, 0.61, 1.89]:
		g.rod(front + Vector3.RIGHT * dx, back + Vector3.RIGHT * dx, 0.042, ECRU)
	for j in 3:
		var slot := at + Vector3((j - 1) * 1.24, 0.0, 0)
		for k in 3:
			var z := (k - 1) * 0.42
			var top := lerpf(back.y, front.y, inverse_lerp(-0.72, 0.72, z)) - at.y
			var tilt := Basis(Vector3.RIGHT, 0.436) * Basis(Vector3.UP, (k - 1) * 0.18 + 0.31)
			_fish(g, slot + Vector3((k - 1) * 0.095, top + 0.028, z), 0.98 - k * 0.044, index + j, tilt)
		var tag := slot + Vector3(0.23, 1.73, -0.64)
		g.rod(tag - Vector3.UP * 0.23, tag, 0.018, INK)
		g.box(tag, Vector3(0.52, 0.23, 0.041), INK)
		g.box(tag + Vector3(-0.071, 0.038, 0.025), Vector3(0.22, 0.029, 0.009), ECRU)
		g.box(tag + Vector3(0.083, -0.042, 0.025), Vector3(0.12, 0.027, 0.009), OCHRE)
	if index % 2 == 0:
		var scale_at := at + Vector3(-2.01, 0.0, 0.19)
		g.rod(scale_at + Vector3.UP * 0.09, scale_at + Vector3.UP * 2.81, 0.059, ENAMEL)
		g.rod(scale_at + Vector3.UP * 2.77, scale_at + Vector3(0.54, 2.77, 0), 0.059, ENAMEL)
		var dial := scale_at + Vector3(0.45, 2.39, 0)
		g.rod(dial - Vector3.BACK * 0.081, dial + Vector3.BACK * 0.083, 0.336, ENAMEL, 20)
		g.rod(dial + Vector3.BACK * 0.084, dial + Vector3.BACK * 0.099, 0.281, ECRU, 20)
		g.rod(dial + Vector3.BACK * 0.108, dial + Vector3(-0.16, 0.12, 0.11), 0.019, INK)
		for dx: float in [-0.25, 0.25]:
			g.rod(dial - Vector3.UP * 0.24, dial + Vector3(dx, -0.64, 0), 0.012, INK, 5)
		g.box(dial - Vector3.UP * 0.65, Vector3(0.62, 0.045, 0.40), Color("#b0bbb1"))


static func _fish(g: Geometry, center: Vector3, length: float, index: int, tilt: Basis) -> void:
	var fin := Color("#547b83") if index % 2 == 0 else Color("#798274")
	var rings := [Vector2(-0.36, 0.031), Vector2(-0.17, 0.157), Vector2(0.18, 0.173), Vector2(0.46, 0.023)]
	var pose := Transform3D(tilt.scaled_local(Vector3.ONE * length), center)
	for i in 3:
		for j in 6:
			var a := TAU * j / 6.0
			var b := TAU * (j + 1) / 6.0
			var first: Vector2 = rings[i]
			var next: Vector2 = rings[i + 1]
			var v := Vector3(first.x, first.y * sin(a) * 0.67 + 0.094, first.y * cos(a))
			var w := Vector3(first.x, first.y * sin(b) * 0.67 + 0.094, first.y * cos(b))
			var y := Vector3(next.x, next.y * sin(b) * 0.67 + 0.094, next.y * cos(b))
			var z := Vector3(next.x, next.y * sin(a) * 0.67 + 0.094, next.y * cos(a))
			g.quad(pose * v, pose * w, pose * y, pose * z, [Color("#cfd6c7"), fin, fin, Color("#b5c3bb"), Color("#c9d0c2"), Color("#c2c7b9")][j])
	var joint := pose * Vector3(-0.31, 0.107, 0)
	var fork := pose * Vector3(-0.51, 0.113, 0)
	for side: float in [-1, 1]:
		var tip := pose * Vector3(-0.66, 0.129, side * 0.196)
		g.face(joint, fork, tip, fin)
		g.face(joint, tip, fork, fin)
	var eye := pose * Vector3(0.293, 0.172, 0.058)
	g.rod(eye, eye + tilt.y * 0.014, 0.025, INK, 7)


static func _nursery(p: Plot) -> void:
	var g := p.shell
	# Fronts the existing flower stalls. A second opening gives the Market Street court a through-route.
	# The mature palm on Market Street keeps its rooting area at the original grade.
	p.pave(Rect2(-11.9, -17.95, 23.8, 20.25), Color("#978f7a"))
	p.pave(Rect2(-11.9, -19.75, 2.0, 1.80), Color("#978f7a"))
	p.pave(Rect2(-8.10, -19.75, 20.0, 1.80), Color("#978f7a"))
	p.linked_paving.append(Rect2(-9.90, -19.75, 1.80, 1.80))
	_palm_grate(p, Vector2(-9.0, -18.85))
	p.linked_paving.append_array([Rect2(-21.0, 2.3, 40.0, 12.6), Rect2(-12.0, -22.2, 24.0, 2.45)])
	var studs := [-9.0, -6.0, -3.0, -1.2, 1.2, 3.0, 6.0, 9.0]
	for i in studs.size():
		var x: float = studs[i]
		for z: float in [0, -6.4]:
			g.box(Vector3(x, 1.86, z), Vector3(0.13, 3.78, 0.16), ENAMEL, true)
			g.box(Vector3(x, 0.33, z), Vector3(0.28, 0.71, 0.29), BRICK)
		g.rod(Vector3(x, 3.68, 0), Vector3(x, 4.96, -3.2), 0.068, ENAMEL)
		g.rod(Vector3(x, 4.96, -3.2), Vector3(x, 3.68, -6.4), 0.068, ENAMEL)
		if i >= studs.size() - 1:
			continue
		var next: float = studs[i + 1]
		for z: float in [0, -6.4]:
			if i == 3:
				g.box(Vector3(0, 3.50, z), Vector3(next - x, 0.37, 0.17), ENAMEL)
				continue
			var middle := (x + next) * 0.5
			g.box(Vector3(middle, 0.30, z), Vector3(next - x, 0.68, 0.28), BRICK, true)
			g.box(Vector3(middle, 0.69, z), Vector3(next - x, 0.12, 0.36), STONE)
			g.pane(Vector3(x, 0.75, z), Vector3(next, 0.75, z), Vector3(next, 3.65, z),
				Vector3(x, 3.65, z), GLAZING)
			g.solids.append([Vector3(middle, 2.1, z), Vector3(next - x, 2.82, 0.09)])
			g.box(Vector3(middle, 2.72, z), Vector3(next - x, 0.077, 0.13), ENAMEL)
			g.box(Vector3(middle, 2.19, z), Vector3(0.068, 2.91, 0.12), ENAMEL)
		for side: int in [-1, 1]:
			var eave := -3.2 + side * 3.35
			var ridge := -3.2 + side * 0.43
			var a := Vector3(x, 3.68, eave)
			var b := Vector3(next, 3.68, eave)
			var c := Vector3(next, 4.80, ridge)
			var d := Vector3(x, 4.80, ridge)
			g.pane(a, b, c, d, Color("#9ebcb54b"))
			g.rod(a.lerp(b, 0.5), d.lerp(c, 0.5), 0.041, ENAMEL)
			g.rod(a.lerp(d, 0.55), b.lerp(c, 0.55), 0.034, ENAMEL)
			p.roof_faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
			# Narrow pale summer screens are rolled out on alternate roof bays.
			if (side < 0 and i in [0, 1, 5, 6]) or (side > 0 and i == 2):
				var start := a.lerp(d, 0.26) + Vector3.UP * 0.073
				var stop := d + Vector3.UP * 0.073
				p.roof(x + 0.12, next - 0.12, Vector2(start.z, start.y), Vector2(stop.z, stop.y),
					0.035, Color("#cfbe93"))
	# A raised ridge vent casts a separate silhouette above the glazed slopes.
	for side: int in [-1, 1]:
		g.rod(Vector3(-9.18, 3.68, -3.2 + side * 3.35), Vector3(9.18, 3.68, -3.2 + side * 3.35), 0.11, ENAMEL)
		p.roof(-9.17, 9.17, Vector2(-3.2 + side * 0.65, 5.08), Vector2(-3.2, 5.31), 0.075, ENAMEL)
	for x: float in [-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0]:
		g.box(Vector3(x, 4.96, -3.2), Vector3(0.093, 0.65, 0.11), ENAMEL)
	for side: int in [-1, 1]:
		var x := side * 9.0
		g.box(Vector3(x, 0.31, -3.2), Vector3(0.26, 0.68, 6.40), BRICK, true)
		g.box(Vector3(x, 0.69, -3.2), Vector3(0.36, 0.12, 6.40), STONE)
		for z: float in [-4.8, -3.2, -1.6]:
			g.box(Vector3(x, 2.22, z), Vector3(0.14, 3.05, 0.12), ENAMEL)
		g.pane(Vector3(x, 0.75, 0), Vector3(x, 0.75, -6.4), Vector3(x, 3.64, -6.4),
			Vector3(x, 3.64, 0), GLAZING)
		g.solids.append([Vector3(x, 2.18, -3.20), Vector3(0.09, 2.86, 6.40)])
		g.rod(Vector3(x, 3.66, 0), Vector3(x, 3.66, -6.4), 0.064, ENAMEL)
		g.rod(Vector3(x, 3.62, -6.54), Vector3(x, 0.19, -6.54), 0.057, COPPER)
	for x: float in [-5.1, 5.1]:
		var table := Vector3(x, 0, -3.30)
		p.furniture.box(table + Vector3.UP * 0.93, Vector3(5.47, 0.15, 1.29), CEDAR, true)
		for leg: float in [-2.27, 2.27]:
			p.furniture.box(table + Vector3(leg, 0.42, 0), Vector3(0.14, 0.88, 1.01), ENAMEL)
		for i in 9:
			for j in 2:
				var pot := table + Vector3((i - 4) * 0.55, 1.01, (j - 0.5) * 0.59)
				_vessel(p.furniture, pot, 0.16, 0.24, CLAY if j == 0 else SAGE)
				for k in 6:
					var dir := Vector3(cos(k * 2.39 + i), 0, sin(k * 2.39 + i))
					var root := pot + Vector3.UP * 0.22
					var tip := root + dir * (0.16 + 0.029 * (i % 3)) + Vector3.UP * (0.31 - 0.036 * (k % 3))
					var mid := root.lerp(tip, 0.46) + Vector3.UP * 0.08
					var across := Vector3.UP.cross(dir) * 0.062
					_leaf(p.furniture, root, mid, tip, across, LEAF.lightened((i + j + k) % 4 * 0.068))
	for plant: Array in [[Vector3(-7.23, 0, -5.08), 1.22], [Vector3(-3.31, 0, -1.32), 0.90],
			[Vector3(4.09, 0, -4.99), 1.12], [Vector3(7.23, 0, -1.49), 1.04]]:
		_bird_of_paradise(p.furniture, plant[0], plant[1])
	for x: float in [-6.0, 5.9]:
		var basket := Vector3(x, 2.19, -3.64)
		_vessel(p.furniture, basket, 0.34, 0.31, CEDAR, true)
		for i in 3:
			var radial := Vector3(cos(i * TAU / 3), 0, sin(i * TAU / 3))
			p.furniture.rod(basket + radial * 0.28 + Vector3.UP * 0.25, basket + Vector3.UP * 1.12, 0.016, INK)
		p.furniture.rod(basket + Vector3.UP * 1.12, basket + Vector3.UP * 2.53, 0.016, INK)
		for i in 11:
			var radial := Vector3(cos(i * 2.40), 0, sin(i * 2.40))
			var start := basket + Vector3.UP * 0.28
			var elbow := start + radial * 0.25 + Vector3.UP * 0.14
			var tip := start + radial * (0.53 + 0.05 * (i % 3)) + Vector3.DOWN * (0.16 + 0.064 * (i % 4))
			_leaf(p.furniture, start, elbow, tip, Vector3.UP.cross(radial) * 0.088, SAGE)
	p.soffit_lamp(Vector3(-3.8, 3.63, -3.2), 0.85, Vector3(0.25, -1, 0.27), 8.0)
	g.box(Vector3(0, 3.53, 0.11), Vector3(4.62, 0.54, 0.19), ENAMEL)
	p.letters("POLLEN  HOUSE", Vector3(0, 3.53, 0.216), 0, 3.87, 0.33, ECRU)
	g.box(Vector3(0, 3.52, -6.53), Vector3(3.92, 0.46, 0.15), ENAMEL)
	p.letters("PLANT  NURSERY", Vector3(0, 3.52, -6.615), PI, 3.4, 0.29, ECRU)


static func _leaf(g: Geometry, root: Vector3, middle: Vector3, tip: Vector3, width: Vector3, color: Color) -> void:
	var left := middle - width
	var right := middle + width
	for face: Array in [[root, left, middle], [root, middle, right], [left, tip, middle], [middle, tip, right]]:
		g.face(face[0], face[1], face[2], color)
		g.face(face[0], face[2], face[1], color.darkened(0.13))


static func _palm_grate(p: Plot, point: Vector2) -> void:
	var at := p.local_ground(point, 0.274)
	p.shell.box(at - Vector3.UP * 0.177, Vector3(1.80, 0.055, 1.80), Color("#65513c"))
	for side: int in [-1, 1]:
		p.shell.box(at + Vector3(side * 0.856, 0, 0), Vector3(0.087, 0.054, 1.80), IRON)
		p.shell.box(at + Vector3(0, 0, side * 0.856), Vector3(1.64, 0.054, 0.087), IRON)
		p.shell.solids.append([at + Vector3(side * 0.618, 0, 0), Vector3(0.56, 0.05, 1.80)])
		p.shell.solids.append([at + Vector3(0, 0, side * 0.618), Vector3(0.67, 0.05, 0.56)])
	for i in range(-5, 6):
		var x := i * 0.147
		var throat := sqrt(maxf(0.0, 0.29 * 0.29 - x * x))
		for side: int in [-1, 1]:
			p.furniture.box(at + Vector3(x, -0.003, side * (0.82 + throat) * 0.5),
				Vector3(0.053, 0.029, 0.82 - throat), INK)


static func _bird_of_paradise(g: Geometry, at: Vector3, size: float) -> void:
	_vessel(g, at, 0.415 * size, 0.62, CLAY)
	g.solids.append([at + Vector3.UP * 0.40, Vector3(0.66 * size, 0.80, 0.66 * size)])
	var crown := at + Vector3.UP * 0.59
	for i in 8:
		var dir := Vector3(cos(i * 2.39 + at.x), 0, sin(i * 2.39 + at.x))
		var across := Vector3.UP.cross(dir)
		var heel := crown + dir * 0.073
		var joint := crown + (dir * (0.27 + 0.028 * i) + Vector3.UP * (0.62 + 0.10 * (i % 4))) * size
		var tip := joint + (dir * (0.63 + 0.09 * (i % 4)) + Vector3.UP * (0.57 + 0.11 * (i % 3))) * size
		g.rod(heel, joint, 0.033 * size, Color("#87935f"), 6)
		var tone := [Color("#50845b"), Color("#749258"), Color("#446e59")][i % 3] as Color
		for j in 5:
			var a := j / 5.0
			var b := (j + 1) / 5.0
			var mid_a := joint.lerp(tip, a) + Vector3.UP * sin(a * PI) * 0.24 * size
			var mid_b := joint.lerp(tip, b) + Vector3.UP * sin(b * PI) * 0.24 * size
			for side: int in [-1, 1]:
				var lip := across * side * 0.205 + Vector3.DOWN * 0.085
				var edge_a := mid_a + lip * sin(a * PI) * size
				var edge_b := mid_b + lip * sin(b * PI) * size
				g.quad(mid_a, mid_b, edge_b, edge_a, tone)
				g.quad(edge_a, edge_b, mid_b, mid_a, tone.darkened(0.10))
			g.rod(mid_a, mid_b, 0.012, Color("#94a56a"), 5)
	for i in 2:
		var tip := crown + Vector3((i - 0.5) * 0.37, 1.44 * size - i * 0.19, 0.14)
		g.rod(crown, tip, 0.025, SAGE, 6)
		g.rod(tip - Vector3.RIGHT * 0.09, tip + Vector3(0.20, 0.06, 0.03), 0.047, Color("#96805a"), 6)
		for j in 3:
			g.rod(tip + Vector3(j * 0.032, 0.04, 0), tip + Vector3(0.08 + j * 0.063, 0.17, 0.012),
				0.031, Color("#db9753"), 5)


static func _vessel(g: Geometry, at: Vector3, radius: float, height: float, clay: Color,
		bowl := false) -> void:
	var profile := [Vector2(0.52, 0), Vector2(0.86, 0.35), Vector2(0.96, 0.83), Vector2(1.0, 0.91),
		Vector2(0.98, 1.0), Vector2(0.82, 1.0), Vector2(0.53, 0.44)]
	if bowl:
		profile = [Vector2(0.40, 0), Vector2(0.55, 0.24), Vector2(0.89, 0.72), Vector2(1.0, 0.91),
			Vector2(0.99, 1.0), Vector2(0.89, 1.0), Vector2(0.41, 0.30)]
	for j in 12:
		var a := TAU * j / 12.0
		var b := TAU * (j + 1) / 12.0
		var first := Vector3(cos(a), 0, sin(a)) * radius
		var next := Vector3(cos(b), 0, sin(b)) * radius
		for i in profile.size() - 1:
			var lo: Vector2 = profile[i]
			var hi: Vector2 = profile[i + 1]
			var base := at + Vector3.UP * lo.y * height
			var top := at + Vector3.UP * hi.y * height
			g.quad(base + next * lo.x, top + next * hi.x, top + first * hi.x, base + first * lo.x,
				clay.darkened(0.20) if i == 5 else clay)
		g.face(at + first * profile[-1].x + Vector3.UP * profile[-1].y * height,
			at + next * profile[-1].x + Vector3.UP * profile[-1].y * height,
			at + Vector3.UP * profile[-1].y * height, clay.darkened(0.31))


static func _tile_works(p: Plot) -> void:
	var g := p.shell
	p.pave(Rect2(-24.85, -15.0, 44.8, 23.1), Color("#ad9685"))
	p.linked_paving.append_array([Rect2(-27.3, -15.0, 2.45, 23.1), Rect2(-24.85, 8.1, 44.8, 4.2)])
	g.box(Vector3(0, 2.34, -10.80), Vector3(27.30, 4.85, 0.43), BRICK, true)
	g.box(Vector3(-13.38, 0.53, -6.35), Vector3(0.44, 1.16, 9.1), BRICK, true)
	g.box(Vector3(-13.38, 1.13, -6.35), Vector3(0.61, 0.13, 9.13), LIME)
	g.box(Vector3(-13.38, 4.38, -6.35), Vector3(0.44, 0.64, 9.1), BRICK, true)
	for z: float in [-10.70, -7.76, -4.85, -1.99]:
		g.box(Vector3(-13.38, 2.72, z), Vector3(0.39, 3.28, 0.22), ENAMEL, true)
	g.box(Vector3(-13.38, 3.31, -6.35), Vector3(0.17, 0.095, 8.86), ENAMEL)
	g.pane(Vector3(-13.36, 1.19, -10.64), Vector3(-13.36, 1.19, -2.01),
		Vector3(-13.36, 4.06, -2.01), Vector3(-13.36, 4.06, -10.64), Color("#a4b9b279"))
	g.solids.append([Vector3(-13.36, 2.63, -6.32), Vector3(0.07, 2.87, 8.68)])
	g.box(Vector3(13.38, 2.35, -7.1), Vector3(0.44, 4.82, 7.6), BRICK, true)
	for bay in 3:
		var a := -13.5 + bay * 9.0
		var b := a + 9.0
		var tall := 6.54 if bay != 1 else 7.14
		var z0 := -11.21
		var z1 := 0.45
		var low := 4.77
		p.roof_panel(Vector3(a, low, z0), Vector3(b, tall, z0), Vector3(b, tall, z1),
			Vector3(a, low, z1), 0.20, Color("#758278"))
		for j in 11:
			var z := z0 + j * 1.14
			g.rod(Vector3(a, low + 0.026, z), Vector3(b, tall + 0.026, z), 0.037, IRON, 5)
		# The tall east-facing lights bring daylight through the sawtooth roofs.
		g.pane(Vector3(b, low, z0), Vector3(b, low, z1), Vector3(b, tall - 0.20, z1),
			Vector3(b, tall - 0.20, z0), Color("#9cbfc35e"))
		for j in 6:
			var z := lerpf(z0, z1, j / 5.0)
			g.box(Vector3(b, (low + tall) * 0.5, z), Vector3(0.12, tall - low, 0.11), IRON)
		g.box(Vector3(b, low, -5.43), Vector3(0.18, 0.14, 11.67), IRON)
		var upper_a := Vector3(a, low - 0.17, z1)
		var upper_b := Vector3(b, tall - 0.17, z1)
		g.face(upper_b, upper_a, Vector3(b, low - 0.17, z1), Color("#9c8060"))
		g.face(upper_a, upper_b, Vector3(b, low - 0.17, z1), Color("#9c8060"))
		g.box(Vector3((a + b) * 0.5, 4.32, z1 - 0.13), Vector3(9.12, 0.69, 0.39), BRICK)
		for j in 5:
			var x := a + j * 2.0 + 0.5
			g.box(Vector3(x, 3.60, 0.26), Vector3(0.13, 0.90, 0.17), IRON)
		g.pane(Vector3(a, 3.16, 0.26), Vector3(b, 3.16, 0.26), Vector3(b, 4.0, 0.26),
			Vector3(a, 4.0, 0.26), GLAZING)
		g.box(Vector3((a + b) * 0.5, 3.17, 0.26), Vector3(8.97, 0.13, 0.23), IRON)
		for side: int in [-1, 1]:
			g.box(Vector3((a + b) * 0.5 + side * 3.81, 1.57, 0), Vector3(1.28, 3.22, 0.54), BRICK, true)
		g.box(Vector3((a + b) * 0.5, 3.06, 0.09), Vector3(6.43, 0.15, 0.53), Color("#846e57"))
		var waist := Vector3((a + b) * 0.5, 0, -7.05)
		_tile_bench(p, waist, bay)
		# Sets of fired glaze samples stand in frames on the rear wall.
		var rack := Vector3((a + b) * 0.5, 2.22, -10.49)
		g.box(rack, Vector3(6.84, 2.40, 0.16), Color("#716b5d"))
		for col in 8:
			for row in 3:
				var tile := rack + Vector3((col - 3.5) * 0.787, (row - 1) * 0.72, 0.093)
				var colors := [SAGE, ENAMEL, OCHRE, CLAY, LIME, Color("#818f97")]
				var tint: Color = colors[(col * 3 + row * 2 + bay * 7 + floori(col / 3.0)) % colors.size()]
				p.furniture.box(tile, Vector3(0.74, 0.68, 0.062), tint)
	var stack := Vector3(-9.72, 0, -8.71)
	var kiln := Vector3(-9.72, 0, -9.60)
	g.box(kiln + Vector3.UP * 1.42, Vector3(2.62, 2.93, 1.88), BRICK, true)
	g.box(kiln + Vector3.UP * 2.97, Vector3(2.81, 0.21, 2.03), IRON)
	g.box(kiln + Vector3(0.0, 3.23, 0.19), Vector3(1.69, 0.46, 1.58), BRICK)
	for y: float in [0.41, 2.44]:
		g.box(kiln + Vector3.UP * y, Vector3(2.65, 0.104, 1.92), IRON)
	var mouth := kiln + Vector3(0, 1.43, 0.96)
	g.rod(mouth, mouth + Vector3.BACK * 0.16, 0.81, IRON, 20)
	g.rod(mouth + Vector3.BACK * 0.15, mouth + Vector3.BACK * 0.22, 0.66, CEDAR, 20)
	p.furniture.rod(mouth + Vector3(-0.49, -0.02, 0.25), mouth + Vector3(0.62, 0.12, 0.25), 0.049, INK)
	g.box(stack + Vector3.UP * 5.91, Vector3(1.18, 5.23, 1.18), BRICK, true)
	g.box(stack + Vector3.UP * 8.48, Vector3(1.33, 0.25, 1.33), STONE)
	g.rod(stack + Vector3.UP * 8.62, stack + Vector3.UP * 9.28, 0.37, IRON, 12)
	g.rod(stack + Vector3.UP * 9.25, stack + Vector3.UP * 9.43, 0.53, COPPER, 12)
	var sign := Vector3(-4.37, 4.37, 0.57)
	g.box(sign, Vector3(10.98, 0.73, 0.19), ENAMEL)
	p.letters("BRINE  TILE  WORKS", sign + Vector3.BACK * 0.107, 0, 9.19, 0.46, ECRU)
	p.soffit_lamp(Vector3(-4.2, 4.38, -3.64), 1.34, Vector3(-0.15, -1, -0.36), 11.0)
	p.soffit_lamp(Vector3(8.1, 4.29, -3.47), 1.11, Vector3(0.14, -1, -0.41), 10.0)


static func _tile_bench(p: Plot, at: Vector3, bay: int) -> void:
	var g := p.furniture
	g.box(at + Vector3.UP * 0.97, Vector3(5.45, 0.20, 1.54), CEDAR, true)
	g.box(at + Vector3.UP * 0.29, Vector3(5.05, 0.15, 1.21), CEDAR)
	for x: float in [-2.31, 2.31]:
		for z: float in [-0.55, 0.55]:
			g.box(at + Vector3(x, 0.52, z), Vector3(0.16, 1.05, 0.16), INK)
	for i in 5:
		var pos := at + Vector3(-2.01 + i * 0.94, 1.07, 0.15 if i % 2 else -0.19)
		var colors := [ENAMEL, CLAY, OCHRE, SAGE, ECRU]
		var tint: Color = colors[(bay + i) % colors.size()]
		_vessel(g, pos, 0.21 + 0.053 * (i % 3), 0.31 + 0.12 * ((i + bay) % 3), tint, i % 2 == 0)
	for i in 4:
		g.box(at + Vector3(-1.68 + i * 0.75, 0.48, 0.12), Vector3(0.58, 0.13 + (i % 3) * 0.062, 0.58),
			CLAY if i % 2 else STONE)


static func _boat_shed(p: Plot) -> void:
	var g := p.shell
	p.pave(Rect2(-18.2, -11.8, 37.5, 19.6), Color("#aaa390"))
	p.linked_paving.append(Rect2(-18.2, 7.8, 37.5, 4.2))
	g.box(Vector3(0, 0.48, -7.5), Vector3(22.2, 1.04, 0.42), STONE, true)
	for z: float in [-7.5, -0.10]:
		for x: float in [-10.5, 10.5]:
			g.box(Vector3(x, 1.97, z), Vector3(0.24, 4.02, 0.27), CEDAR, true)
			g.box(Vector3(x, 0.19, z), Vector3(0.39, 0.50, 0.40), IRON)
		for x: float in [-5.26, 0, 5.26]:
			if z > -1:
				continue
			g.box(Vector3(x, 2.05, z), Vector3(0.24, 4.20, 0.27), CEDAR, true)
	for x: float in [-10.5, -5.26, 0, 5.26, 10.5]:
		var heel := Vector3(x, 3.54, -7.5)
		var fork := Vector3(x, 5.66, -3.69)
		g.rod(heel, fork, 0.12, CEDAR, 8)
		g.rod(fork, Vector3(x, 4.07, 0.52), 0.12, CEDAR, 8)
		g.rod(heel, Vector3(x, 4.07, 0.48), 0.064, IRON)
		g.rod(Vector3(x, 3.78, -3.65), fork, 0.039, IRON)
		g.rod(Vector3(x, 4.08, 0.30), Vector3(x, 4.74, -2.16), 0.055, CEDAR)
	p.roof(-11.12, 11.12, Vector2(-7.93, 4.18), Vector2(-3.55, 5.85), 0.14, Color("#687e75"))
	p.roof(-11.12, 11.12, Vector2(-2.87, 5.16), Vector2(0.64, 4.14), 0.14, Color("#87765e"))
	g.pane(Vector3(-11.1, 5.76, -3.55), Vector3(11.1, 5.76, -3.55), Vector3(11.1, 5.09, -2.87),
		Vector3(-11.1, 5.09, -2.87), Color("#bfd2c84b"))
	for i in 15:
		var x := -10.98 + i * 1.56
		g.rod(Vector3(x, 4.21, -7.93), Vector3(x, 5.88, -3.55), 0.045, IRON, 6)
		g.rod(Vector3(x, 5.19, -2.87), Vector3(x, 4.17, 0.64), 0.045, IRON, 6)
	for row in 5:
		var z := -7.46
		var height := 1.30 + row * 0.42
		for side: int in [-1, 1]:
			var middle := Vector3(5.42 * side, height, z)
			g.box(middle, Vector3(8.67, 0.16, 0.15), CEDAR if row % 2 else LIME)
			for x: float in [-3.35, 3.35]:
				g.rod(middle + Vector3(x, -0.28, -0.13), middle + Vector3(x, -0.039, 0.16), 0.047, IRON)
	var boat := Vector3(-1.87, 0, -4.65)
	_lifeboat(p, boat)
	for x: float in [-3.05, 2.74]:
		var foot := boat + Vector3.RIGHT * x
		p.furniture.box(foot + Vector3.UP * 0.13, Vector3(0.48, 0.26, 3.42), CEDAR)
		for side: int in [-1, 1]:
			p.furniture.rod(foot + Vector3(0, 0.23, side * 1.43), foot + Vector3(0, 1.15, side * 0.74), 0.093, CEDAR)
	var table := Vector3(7.46, 0, -5.46)
	p.furniture.box(table + Vector3.UP * 0.92, Vector3(3.96, 0.18, 1.37), CEDAR, true)
	for x: float in [-1.60, 1.60]:
		p.furniture.box(table + Vector3(x, 0.45, 0), Vector3(0.18, 0.90, 1.08), ENAMEL)
	for j in 3:
		p.furniture.box(table + Vector3(0, 1.06 + j * 0.06, j * 0.16 - 0.22),
			Vector3(3.84 - j * 0.26, 0.056, 0.26), LIME if j % 2 else CEDAR)
	p.soffit_lamp(Vector3(-1.6, 4.27, -4.20), 1.46, Vector3(-0.15, -1, -0.19), 11.5)
	var plaque := Vector3(3.45, 3.58, 0.79)
	for x: float in [-3.02, 3.02]:
		g.rod(plaque + Vector3(x, 0.22, 0), plaque + Vector3(x, 0.50, -0.25), 0.041, IRON)
	g.box(plaque, Vector3(7.31, 0.59, 0.15), ENAMEL)
	p.letters("CORAL  BOAT  SHED", plaque + Vector3.BACK * 0.086, 0, 6.52, 0.37, ECRU)


static func _hull_section(u: float, band: float, side: int) -> Vector3:
	var half_width := 1.31 * pow(maxf(0.008, 1.0 - u * u), 0.73)
	var keel := 0.70 + 0.88 * pow(absf(u), 2.15)
	var sheer := 1.80 + 0.47 * u * u
	return Vector3(u * 4.77, lerpf(keel, sheer, pow(band, 1.50)), side * band * half_width)


static func _lifeboat(p: Plot, at: Vector3) -> void:
	var g := p.shell
	for i in 16:
		var u := i / 8.0 - 1.0
		var v := (i + 1) / 8.0 - 1.0
		for side: int in [-1, 1]:
			for row in 5:
				var low := row / 5.0
				var high := (row + 1) / 5.0
				var a := at + _hull_section(u, low, side)
				var b := at + _hull_section(v, low, side)
				var c := at + _hull_section(v, high, side)
				var d := at + _hull_section(u, high, side)
				var tint := [Color("#854c39"), Color("#9c6147"), CEDAR, Color("#bf986a"), ENAMEL][row] as Color
				g.quad(a, b, c, d, tint if side < 0 else CEDAR)
				g.quad(d, c, b, a, tint if side > 0 else CEDAR)
				if row == 4:
					g.rod(d, c, 0.058, LIME, 7)
				if i % 2 == 0:
					var inset := Vector3(0, 0.033, -side * 0.046)
					p.furniture.rod(a + inset, d + inset, 0.039, Color("#d2ab78"), 5)
	for u: float in [-0.59, -0.04, 0.52]:
		var gunwale := _hull_section(u, 0.87, 1)
		g.box(at + Vector3(gunwale.x, gunwale.y + 0.005, 0), Vector3(0.34, 0.091, gunwale.z * 2), CEDAR)
	for i in 5:
		var u := (i - 2) / 2.5
		var rail := _hull_section(u, 0.91, 1)
		g.solids.append([at + Vector3(rail.x, 1.22, 0), Vector3(1.84, 0.91, rail.z * 1.78)])
