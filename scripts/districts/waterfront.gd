extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const Fabric := preload("res://scripts/districts/public_fabric.gd")
const MarinaDetail := preload("res://scripts/districts/marina_detail.gd")
const Groves := preload("res://scripts/districts/esplanade_groves.gd")
const Arcades := preload("res://scripts/districts/ocean_arcades.gd")
const Streamer := preload("res://scripts/world/city_streamer.gd")
const Boardwalk := preload("res://shaders/public_boardwalk.gdshader")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const StreetLibrary := preload("res://scripts/streetscape/street_library.gd")
const TIDE_COURT := Vector2(821, -1018)
const COURT_PALMS := [-12.0, 13.0]

const STONE := Color("#d8c8a9")
const WOOD := Color("#947454")
const INK := Color("#293f46")
const TEAL := Color("#277e7c")
const CORAL := Color("#d66948")
const GOLD := Color("#efbd62")
const GLASS := Color("#447580")
const SAND := Color("#edcd96")


static func prepare(layout: Dictionary) -> void:
	Groves.plant(layout)
	Arcades.prepare(layout)
	var court := Vector3(TIDE_COURT.x, _level(TIDE_COURT, 44.0, 19.0), TIDE_COURT.y)
	if StreetLibrary.MODELS.has("tide_court_bench"):
		for side: float in [-1, 1]:
			layout.props.append({"kind": "tide_court_bench", "position": court + Vector3(side * 8.2, 0, 3.8),
					"rotation": side * .26})
	if StreetLibrary.MODELS.has("paloma_tree_grate"):
		for x: float in COURT_PALMS:
			var root := court + Vector3(x, 0, 6.7)
			layout.props.append({"kind": "paloma_tree_grate", "position": root + Vector3.UP * .005})
			layout.props.append({"kind": "palm", "position": root, "variant": 2, "scale": .85, "rotation": x * .26})
	for at: Vector2 in [Vector2(-106.55, -989.1), Vector2(-114.92, -976.2), Vector2(-106.55, -953.4)]:
		var heading := -PI * 0.5 if at.x < -110.0 else PI * 0.5
		layout.props.append({"kind": "lantern", "position": Vector3(at.x, Terrain.surface_at(at.x, at.y) + 0.23, at.y),
			"rotation": heading, "scale": 0.78})


static func build(parent: Node3D, _layout: Dictionary, streamer: Streamer = null) -> Dictionary:
	var root := Node3D.new()
	root.name = "WaterfrontDistricts"
	parent.add_child(root)
	var arcades := Arcades.build(root, streamer)
	var beach := Pieces.new(root, "SandpiperAndEgretBeach")
	for point in [Vector2(-1580, -1088), Vector2(-1250, -1040), Vector2(-861, -1015)]:
		_viewpoint(beach, point)
	_court(beach, Vector2(-994, -990))
	_court(beach, Vector2(-816, -1026))
	_kiosk(beach, Vector2(-766, -1047), "SANDPIPER SURF", CORAL)
	for x in [308.0, 628.0]:
		var station := _foreshore(x, 37.0)
		_guard(beach, station)
		var strand_z := -1127.0 if x < 500.0 else -1125.0
		_path(beach, Vector2(x - 4, strand_z), station + Vector2(-4, 3), 3.0, WOOD)
	_guard(beach, Vector2(-625, -1093))
	_path(beach, Vector2(-630, -1103), Vector2(-630, -1089), 3.0, WOOD)
	for x in range(330, 609, 47):
		var point := _foreshore(x, 49.0)
		_umbrella(beach, _ground(point), TEAL if x % 2 == 0 else CORAL)
		_path(beach, point + Vector2(0, 15), point + Vector2(0, 3), 1.65, WOOD)
	var leisure_routes := _egret_gardens(beach)
	leisure_routes.append_array(arcades.routes)
	leisure_routes.append_array(_esplanade_gardens(beach))
	leisure_routes.append(_egret_boardwalk(beach))
	leisure_routes.append_array(_egret_park(beach))
	_finish_meshes(beach)
	beach.finish()

	var civic := Pieces.new(root, "PalomaMarketAndPublicSteps")
	for i in 8:
		var x := -104.0 + i * 12.5 + (20.0 if i >= 4 else 0.0)
		_kiosk(civic, Vector2(x, -1037), ["FLOWERS", "CITRUS", "SEA SALT", "CREPES",
				"PALOMA PRESS", "BAKERY", "JUICE", "FISH TACOS"][i], [GOLD, TEAL, CORAL][i % 3])
	for x in [-82.0, -38.0]:
		var base := _ground(Vector2(x, -1052))
		civic.drum(base + Vector3.UP * 1.65, 0.19, 3.3, INK)
		civic.drum(base + Vector3.UP * 3.44, 0.45, 0.28, GOLD)
	_terrace(civic, TIDE_COURT)
	_viewpoint(civic, Vector2(924, -1049))
	_viewpoint(civic, Vector2(1078, -1025))
	_viewpoint(civic, Vector2(1200, -986))
	leisure_routes.append_array(_market_court(civic))
	_market_hall(civic, Vector2(72, -1018))
	_market_square(civic)
	_market_link(civic)
	leisure_routes.append(_station_lane(civic))
	leisure_routes.append_array(_paloma_pier_walk(civic))
	_finish_meshes(civic)
	civic.finish()

	var harbor := Pieces.new(root, "JuniperMarinaAndWorkingQuay")
	var moored_hulls := _marina(harbor)
	_quay(harbor)
	_finish_meshes(harbor)
	harbor.finish()
	var instance_count := 0
	for district: Pieces in [beach, civic, harbor]:
		for batch: Array in district.kit.values():
			instance_count += batch.size()
	return {"districts": 3, "courts": 2, "kiosks": 14, "guard_stations": 3, "moored_hulls": moored_hulls,
			"boats": 14, "viewpoints": 6, "pieces": instance_count, "arcade_lights": arcades.lights,
			"public_courts": 6, "shade_structures": 14, "leisure_routes": leisure_routes}


static func _finish_meshes(p: Pieces) -> void:
	Fabric.finish(p)
	if p.group.has_meta("saltgrass"):
		Fabric.mesh(p, p.group.get_meta("saltgrass"))
		p.group.remove_meta("saltgrass")


static func _foreshore(x: float, setback: float) -> Vector2:
	var water := -1400.0
	var land := -1050.0
	for step in 13:
		var middle := (water + land) * 0.5
		if Terrain.coast_distance(x, middle) < setback:
			water = middle
		else:
			land = middle
	return Vector2(x, land)


static func _ground(point: Vector2) -> Vector3:
	return Vector3(point.x, Terrain.surface_at(point.x, point.y), point.y)


static func _level(point: Vector2, width: float, depth: float) -> float:
	var top := _ground(point).y
	for x in [-width * 0.5, width * 0.5]:
		for z in [-depth * 0.5, depth * 0.5]:
			top = maxf(top, _ground(point + Vector2(x, z)).y)
	return top + 0.16


static func _path(p: Pieces, start: Vector2, end: Vector2, width: float, color: Color,
		lift := 0.27) -> void:
	var segments := ceili(start.distance_to(end) / 3.0)
	for i in segments:
		var a := _ground(start.lerp(end, float(i) / segments)) + Vector3.UP * lift
		var b := _ground(start.lerp(end, float(i + 1) / segments)) + Vector3.UP * lift
		p.box((a + b) * 0.5 - Vector3.UP * 0.10, Vector3(width, 0.20, a.distance_to(b) + 0.10),
				color, true, b - a)


static func _viewpoint(p: Pieces, point: Vector2) -> void:
	var center := _ground(point)
	for x in [-3.8, 3.8]:
		var seat := _ground(point + Vector2(x, 0))
		p.box(seat + Vector3.UP * 0.5, Vector3(3.2, 0.23, 0.85), WOOD, true)
		p.box(seat + Vector3(0, 0.82, 0.39), Vector3(3.2, 0.36, 0.13), WOOD)
		for foot in [-1.24, 1.24]:
			p.box(seat + Vector3(foot, 0.22, 0), Vector3(0.13, 0.46, 0.72), INK)
	p.box(center + Vector3(0, 1.02, -1.3), Vector3(1.7, 0.87, 0.17), TEAL, true)
	p.box(center + Vector3(0, 0.35, -1.3), Vector3(0.16, 0.70, 0.16), WOOD)
	p.sign("BAY LOOKOUT", center + Vector3(0, 1.02, -1.20), 32, 0, 0.006)


static func _court(p: Pieces, point: Vector2) -> void:
	var y := _level(point, 19.0, 11.0)
	var base := Vector3(point.x, y, point.y)
	p.box(base - Vector3.UP * 0.7, Vector3(19, 1.4, 11), SAND, true)
	for x in [-8.0, 8.0]:
		p.box(base + Vector3(x, 0.018, 0), Vector3(0.09, 0.04, 8.1), STONE)
	for z in [-4.0, 4.0]:
		p.box(base + Vector3(0, 0.018, z), Vector3(16, 0.04, 0.09), STONE)
	for z in [-4.7, 4.7]:
		p.drum(base + Vector3(0, 1.31, z), 0.11, 2.62, CORAL)
	for index in range(29):
		p.box(base + Vector3(0, 2.0, -4.55 + index * 0.325), Vector3(0.027, 0.86, 0.027), INK)
	for index in range(5):
		p.box(base + Vector3(0, 1.58 + index * 0.205, 0), Vector3(0.035, 0.033, 9.15), INK)
	p.box(base + Vector3(0, 2.43, 0), Vector3(0.055, 0.09, 9.2), STONE)
	_path(p, point + Vector2(0, 8), point + Vector2(0, 5), 2.2, WOOD)


static func _kiosk(p: Pieces, point: Vector2, name: String, color: Color) -> void:
	var base := _ground(point)
	p.box(base + Vector3(0, 1.21, 0), Vector3(5.5, 2.77, 3.8), color, true)
	p.box(base + Vector3(0, 2.67, -0.02), Vector3(6.0, 0.21, 4.05), INK)
	p.box(base + Vector3(0, 1.48, 1.92), Vector3(4.48, 1.24, 0.08), INK)
	p.box(base + Vector3(0, 0.86, 2.14), Vector3(4.62, 0.15, 0.60), WOOD)
	Fabric.awning(p, base + Vector3(0, 2.29, 1.93), Vector3.BACK, 5.65, 1.89, 0.32,
		[color, STONE, color], 11)
	for slot in range(-2, 3):
		p.box(base + Vector3(slot * 0.90, 1.42, 1.98), Vector3(0.065, 1.15, 0.075), WOOD)
		p.box(base + Vector3(slot * 0.81 + 0.28, 1.02, 2.23),
			Vector3(0.56, 0.17, 0.27), [STONE, GOLD, TEAL][posmod(slot, 3)])
	p.box(base + Vector3(1.97, 0.49, 1.94), Vector3(1.05, 0.73, 0.09), INK)
	p.sign("TODAY", base + Vector3(1.97, 0.68, 2.00), 28, 0, 0.0040)
	p.sign("FRESH  /  LOCAL", base + Vector3(1.97, 0.47, 2.00), 24, 0, 0.0032)
	p.sign(name, base + Vector3(0, 2.48, 2.04), 42, 0, 0.011)


static func _guard(p: Pieces, point: Vector2) -> void:
	var base := _ground(point)
	p.box(base + Vector3(0, 1.42, 0), Vector3(4.9, 0.33, 4.4), WOOD, true)
	p.box(base + Vector3(0, 2.50, -0.48), Vector3(4.2, 2.16, 2.88), CORAL, true)
	p.box(base + Vector3(0, 3.66, 0), Vector3(5.1, 0.20, 4.3), STONE)
	p.box(base + Vector3(0, 2.91, -1.94), Vector3(3.7, 0.71, 0.07), GLASS)
	p.box(base + Vector3(2.12, 2.91, -0.53), Vector3(0.06, 0.71, 2.6), GLASS)
	for x in [-2.0, 2.0]:
		for z in [-1.7, 1.7]:
			p.beam(base + Vector3(x * 1.22, -0.16, z), base + Vector3(x, 1.4, z), 0.22, WOOD)
	for i in 8:
		p.box(base + Vector3(0, 0.10 + i * 0.171, 4.4 - i * 0.33),
				Vector3(1.32, 0.16 + i * 0.34, 0.37), WOOD, true)
	p.sign("BEACH PATROL", base + Vector3(0, 2.78, 0.99), 40, 0, 0.010)
	p.box(base + Vector3(2.3, 5.2, 0), Vector3(0.07, 3.1, 0.07), INK)
	p.box(base + Vector3(2.91, 6.36, 0), Vector3(1.18, 0.52, 0.05), GOLD)


static func _umbrella(p: Pieces, base: Vector3, color: Color) -> void:
	p.drum(base + Vector3.UP * 1.28, 0.085, 2.56, WOOD)
	p.drum(base + Vector3.UP * 2.6, 3.15, 0.70, color, true)
	for x in [-0.59, 0.59]:
		p.box(base + Vector3(x, 0.31, -0.37), Vector3(0.58, 0.14, 1.75), STONE)
		p.box(base + Vector3(x, 0.47, 0.23), Vector3(0.58, 0.26, 0.50), color)


static func _terrace(p: Pieces, point: Vector2) -> void:
	var y := _level(point, 44.0, 19.0)
	var base := Vector3(point.x, y, point.y)
	p.box(base - Vector3.UP * 0.72, Vector3(44, 1.44, 19), STONE, true)
	if StreetLibrary.MODELS.has("paloma_tree_grate"):
		for x: float in COURT_PALMS:
			p.drum(base + Vector3(x, .006, 6.7), .38, .011, Color("#55493a"))
	for i in 6:
		p.box(base + Vector3(0, 0.13 * i - 0.15, -3.4 - i * 1.05),
				Vector3(39, 0.31 + 0.26 * i, 1.08), STONE, true)
		p.box(base + Vector3(0, 0.26 * i + 0.026, -3.2 - i * 1.05), Vector3(39, 0.055, 0.21), WOOD)
	for x in [-15.0, 0.0, 15.0]:
		for z in [-7.8, -1.0]:
			p.box(base + Vector3(x, 2.1, z), Vector3(0.23, 4.2, 0.23), TEAL, true)
	for z: float in [-7.8, -1.0]:
		p.box(base + Vector3(0, 4.045, z), Vector3(33.05, .26, .23), TEAL)
	for i in range(19):
		p.box(base + Vector3(-16.2 + i * 1.8, 4.26, -4.4), Vector3(0.48, 0.31, 8.1), WOOD)
	p.box(base + Vector3(-18, 1.32, 6.4), Vector3(4.2, 1.37, 0.21), TEAL, true)
	p.sign("TIDE COURT", base + Vector3(-18, 1.33, 6.53), 46, 0, 0.012)
	_path(p, point + Vector2(15, -17), point + Vector2(15, -8), 3.0, STONE)


static func _marina(p: Pieces) -> PackedVector4Array:
	const X := 1190.0
	const Z := -1110.0
	const Y := 1.12
	var contacts := PackedVector4Array()
	var landing := Vector2(X, -1000)
	var a := _ground(landing) + Vector3.UP * 0.18
	var b := Vector3(X, Y, Z + 7)
	var previous := a
	for i in range(1, 29):
		var next := a.lerp(b, i / 28.0)
		var below := Terrain.height_at(next.x, next.z)
		next.y = maxf(next.y, below + 0.17)
		p.box((previous + next) * 0.5 - Vector3.UP * 0.15,
				Vector3(5.1, 0.30, previous.distance_to(next) + 0.12), WOOD, true, next - previous)
		if i % 2 == 0:
			for side in [-1, 1]:
				var foot := Vector3(next.x + side * 2.2, below, next.z)
				if next.y - below > 0.5:
					p.drum(Vector3(foot.x, (foot.y + next.y - 0.16) * 0.5, foot.z),
							0.27, next.y - foot.y - 0.16, INK)
		previous = next
	p.box(Vector3(X, Y - 0.18, Z), Vector3(112, 0.36, 14), WOOD, true)
	p.box(Vector3(X, Y - 0.16, Z + 6.4), Vector3(112, 0.32, 0.42), INK)
	for side in [-1, 1]:
		p.box(Vector3(X + side * 29.5, Y + 1.01, Z + 6.56), Vector3(53, 0.14, 0.14), TEAL, true)
		for index in range(9):
			p.box(Vector3(X + side * (3.4 + index * 6.4), Y + 0.52, Z + 6.56),
					Vector3(0.13, 1.07, 0.13), INK)
	_path(p, landing, Vector2(X, -979), 4.7, STONE)
	for i in range(6):
		var x := X - 48.0 + i * 19.0
		p.box(Vector3(x, Y - 0.18, Z - 26), Vector3(2.75, 0.36, 40), WOOD, true)
		for z in [Z - 44, Z - 26, Z - 10, Z + 5]:
			p.drum(Vector3(x, Y - 0.56, z), 0.36, 3.0, INK)
			p.drum(Vector3(x, Y + 0.91, z), 0.41, 0.18, STONE)
		for side in [-1, 1]:
			var at := Vector3(x + side * 4.1, Terrain.SEA_LEVEL - 0.29, Z - 34 + (i % 2) * 6)
			_boat(p, at, i + side)
			MarinaDetail.boat(p, at, i + side, x, Y)
			var length := 7.6 + posmod(i + side, 4) * 0.8
			contacts.append(Vector4(at.x, at.z + 0.38, 1.18, length * 0.48))
	MarinaDetail.deck(p, Vector3(X, Y, Z))
	var gate := _ground(landing + Vector2(4, 8))
	p.box(gate + Vector3.UP * 1.34, Vector3(4.2, 1.0, 0.20), TEAL, true)
	p.sign("JUNIPER MARINA", gate + Vector3(0, 1.34, 0.13), 44, 0, 0.010)
	_kiosk(p, Vector2(X + 10, -997), "JUNIPER DOCK OFFICE", TEAL)
	_court_paving(p, Vector2(X + 3, -992), 19, 16, STONE)
	_bed(p, Vector2(X + 8, -986), 7.0, CORAL)
	_bed(p, Vector2(X - 5, -991), 5.0, GOLD)
	for i in range(7):
		var x := X - 49.0 + i * 16.4
		p.box(Vector3(x, Y + 0.40, Z + 4.2), Vector3(3.2, 0.23, 0.57), STONE, true)
		p.box(Vector3(x, Y + 0.25, Z + 4.2), Vector3(2.64, 0.50, 0.28), INK)
		p.drum(Vector3(x + 2.15, Y + 1.62, Z + 5.65), 0.12, 3.24, INK)
		p.box(Vector3(x + 2.15, Y + 3.24, Z + 5.35), Vector3(0.19, 0.17, 0.65), TEAL)
	return contacts


static func _boat(p: Pieces, at: Vector3, index: int) -> void:
	var length := 7.6 + posmod(index, 4) * 0.8
	var hull := [TEAL, STONE, CORAL][posmod(index, 3)] as Color
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var widths := [0.07, 0.64, 1.16, 1.38, 1.40, 1.28, 1.09]
	for i in 6:
		var a := length * (float(i) / 6.0 - 0.5)
		var b := a + length / 6.0
		for side: float in [-1.0, 1.0]:
			var high_a := at + Vector3(widths[i] * side, 1.01, a)
			var high_b := at + Vector3(widths[i + 1] * side, 0.98, b)
			var band_a := at + Vector3(widths[i] * side * 0.96, 0.76, a + 0.08)
			var band_b := at + Vector3(widths[i + 1] * side * 0.96, 0.75, b + 0.08)
			var keel_a := at + Vector3(widths[i] * side * 0.56, -0.15, a + 0.28)
			var keel_b := at + Vector3(widths[i + 1] * side * 0.56, -0.15, b + 0.28)
			Fabric.quad(shell, high_a, high_b, band_b, band_a, STONE)
			Fabric.quad(shell, band_a, band_b, keel_b, keel_a, hull.darkened(absf(side) * 0.15))
			Fabric.quad(shell, high_a, high_b, at + Vector3(0, 0.98, b),
				at + Vector3(0, 1.01, a), WOOD.lightened(0.24))
	Fabric.quad(shell, at + Vector3(-0.07, 1.01, -length * 0.5),
		at + Vector3(0.07, 1.01, -length * 0.5), at + Vector3(0.065, 0.76, -length * 0.5 + 0.08),
		at + Vector3(-0.065, 0.76, -length * 0.5 + 0.08), STONE)
	Fabric.quad(shell, at + Vector3(-0.065, 0.76, -length * 0.5 + 0.08),
		at + Vector3(0.065, 0.76, -length * 0.5 + 0.08), at + Vector3(0.039, -0.15, -length * 0.5 + 0.28),
		at + Vector3(-0.039, -0.15, -length * 0.5 + 0.28), hull)
	Fabric.quad(shell, at + Vector3(-1.09, 0.98, length * 0.5),
		at + Vector3(1.09, 0.98, length * 0.5),
		at + Vector3(0.61, -0.15, length * 0.5 + 0.28),
		at + Vector3(-0.61, -0.15, length * 0.5 + 0.28), hull)
	Fabric.mesh(p, shell, 0.42)
	p.box(at + Vector3(0, 1.27, -0.3), Vector3(1.90, 0.62, 2.79), STONE)
	p.box(at + Vector3(0, 1.46, -1.71), Vector3(1.69, 0.24, 0.05), GLASS)
	if posmod(index, 3) == 1:
		p.drum(at + Vector3(0, 3.24, 0.05), 0.095, 5.11, INK)
		p.beam(at + Vector3(0, 1.88, 0.05), at + Vector3(0, 1.88, 2.54), 0.12, WOOD)
		var sail := SurfaceTool.new()
		sail.begin(Mesh.PRIMITIVE_TRIANGLES)
		Fabric.triangle(sail, at + Vector3(0, 5.68, 0.2), at + Vector3(0, 1.99, 0.21),
			at + Vector3(0.18, 2.02, 2.47), Color("#f3eee0"))
		Fabric.mesh(p, sail)


static func quay_floor() -> float:
	return maxf(4.25, Terrain.height_at(1610.0, -843.0) + 0.85)


static func _quay(p: Pieces) -> void:
	var floor_y := quay_floor()
	var walk := [Vector2(1384, -921), Vector2(1430, -899), Vector2(1480, -856),
			Vector2(1510, -817), Vector2(1540, -804), Vector2(1570, -804)]
	for i in range(1, walk.size()):
		_path(p, walk[i - 1], walk[i], 4.0, STONE)
	_boat(p, Vector3(1546, Terrain.SEA_LEVEL, -938), 8)
	for i in 5:
		var x := 1525.0 + i * 17.0
		p.box(Vector3(x, floor_y + 0.037, -855), Vector3(10, 0.071, 0.14), GOLD)
		p.box(Vector3(x, floor_y + 0.037, -863), Vector3(0.14, 0.071, 16), GOLD)
	for x in [1515.0, 1689.0, 1696.0]:
		p.box(Vector3(x, floor_y + 4.4, -885), Vector3(0.27, 8.8, 0.27), INK, true)
		p.box(Vector3(x, floor_y + 8.79, -885), Vector3(2.1, 0.27, 0.57), GOLD)
	for x in [1517.0, 1520.0, 1523.0, 1692.0, 1695.0]:
		p.drum(Vector3(x, floor_y + 0.62, -889), 0.41, 1.24, GOLD)
	for i in range(5):
		var z := -870.0 + i * 1.3
		p.box(Vector3(1702, floor_y + 0.43, z), Vector3(6.0, 0.86, 1.15), WOOD)
		for n in range(4):
			p.box(Vector3(1702 - 2.45 + n * 1.62, floor_y + 0.9, z), Vector3(0.12, 0.14, 1.14), INK)
	_quay_walk(p, floor_y)
	_service_yard(p, floor_y)
	_pilot_berth(p, floor_y)
	_channel_buoy(p, Vector2(1457, -1370), TEAL, false)
	_channel_buoy(p, Vector2(1389, -1203), CORAL, true)


static func _pilot_berth(p: Pieces, floor_y: float) -> void:
	# The service pier branches from the seaward face of the cargo apron.
	var root := Vector3(1516, floor_y, -896)
	var landing := Vector3(1516, 4.1, -1016)
	var slope_end := Vector3(1516, 4.1, -948)
	var span := slope_end - root
	p.box((root + slope_end) * 0.5 - Vector3.UP * 0.32,
		Vector3(4.6, 0.64, span.length() + 0.12), WOOD, true, span)
	p.box((slope_end + landing) * 0.5 - Vector3.UP * 0.32, Vector3(4.6, 0.64, 68), WOOD, true)
	p.box(landing - Vector3.UP * 0.55, Vector3(35, 1.10, 9.5), STONE, true)
	for side: float in [-2.16, 2.16]:
		var rail := Vector3(side, 1.05, 0)
		p.beam(root + rail, slope_end + rail, 0.14, STONE)
		p.beam(slope_end + rail, landing + rail + Vector3.BACK * 4.7, 0.14, STONE)
		for i in 20:
			var z := -896.0 - i * 6.0
			var y := lerpf(floor_y, 4.1, clampf((-896.0 - z) / 52.0, 0, 1))
			p.box(Vector3(root.x + side, y + 0.53, z), Vector3(0.16, 1.06, 0.16), TEAL)
	for z: float in [-908, -928, -947, -968, -992, -1016]:
		var y := lerpf(floor_y, 4.1, clampf((-896.0 - z) / 52.0, 0, 1))
		for x: float in [1514.3, 1517.7]:
			var bed := minf(y - 1.0, Terrain.surface_at(x, z) - 0.5)
			p.drum(Vector3(x, (bed + y) * 0.5, z), 0.88, y - bed, INK)
	for x: float in [-15, -7, 7, 15]:
		for z: float in [-3.6, 3.6]:
			var bed := Terrain.surface_at(landing.x + x, landing.z + z) - 0.5
			var height := maxf(1.0, landing.y - bed)
			p.drum(landing + Vector3(x, -height * 0.5, z), 1.35, height, INK)
		p.box(landing + Vector3(x, -1.6, -4.85), Vector3(1.05, 2.7, 0.75), INK)
		p.drum(landing + Vector3(x, 0.36, -3.9), 0.85, 0.72, GOLD)
	var hut := landing + Vector3(5, 0, 0)
	p.box(hut + Vector3.UP * 1.8, Vector3(7.5, 3.6, 4.4), TEAL, true)
	p.box(hut + Vector3(0, 2.15, -2.22), Vector3(5.9, 1.20, 0.12), GLASS)
	p.box(hut + Vector3.UP * 3.74, Vector3(8.7, 0.32, 5.6), STONE)
	var foot := landing + Vector3(-9, 0, 0)
	var head := foot + Vector3(0, 11.8, 0)
	var tip := foot + Vector3(-5.3, 9.1, -6.2)
	p.drum(foot + Vector3.UP * 1.14, 2.8, 2.28, INK)
	p.drum(foot + Vector3.UP * 6.6, 1.1, 10.4, GOLD)
	p.beam(foot + Vector3.UP * 3.2, tip, 0.72, GOLD)
	p.beam(head, tip, 0.19, INK)
	p.beam(tip, tip - Vector3.UP * 3.7, 0.12, INK)
	p.drum(tip - Vector3.UP * 3.84, 0.56, 0.50, GOLD)


static func _channel_buoy(p: Pieces, point: Vector2, paint: Color, nun: bool) -> void:
	var at := Vector3(point.x, Terrain.SEA_LEVEL, point.y)
	p.drum(at + Vector3.UP * 0.24, 3.6, 1.05, INK)
	p.drum(at + Vector3.UP * 1.08, 3.5, 0.82, paint)
	p.drum(at + Vector3.UP * 1.76, 2.75, 0.62, paint, true)
	for corner: Vector2 in [Vector2(-0.74, -0.5), Vector2(0.74, -0.5), Vector2(0, 0.75)]:
		p.beam(at + Vector3(corner.x, 1.50, corner.y),
			at + Vector3(corner.x * 0.50, 4.65, corner.y * 0.50), 0.22, paint)
	p.drum(at + Vector3.UP * 4.81, 1.32, 0.36, INK)
	p.drum(at + Vector3.UP * 5.46, 1.10, 1.00, paint, nun)
	p.drum(at + Vector3.UP * 6.12, 0.38, 0.34, STONE)






static func _court_paving(p: Pieces, point: Vector2, width: float, depth: float, middle: Color,
		lift := 0.22, stone_scale := 1.0, cut := PackedVector2Array(), solid := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(Surfaces.public_paving(stone_scale))
	var columns := ceili(width / 3.0)
	var rows := ceili(depth / 3.0)
	var cell := Vector2(width / columns, depth / rows)
	var corner := point - Vector2(width, depth) * 0.5
	for row in rows:
		for col in columns:
			var a := corner + Vector2(col, row) * cell
			var b := a + cell
			var color := middle.lightened(float((row * 37 + col * 13) % 9) * 0.012)
			if col in [0, columns - 1] or row in [0, rows - 1]:
				color = Color("#ae7660")
			elif row % 5 == 1 and col % 4 in [1, 2]:
				color = Color("#83a99b")
			var tile := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
			var polygons := [tile] if cut.is_empty() else Geometry2D.clip_polygons(tile, cut)
			for polygon: PackedVector2Array in polygons:
				var triangles := PackedInt32Array([0, 1, 3, 1, 2, 3])
				if not cut.is_empty():
					triangles = Geometry2D.triangulate_polygon(polygon)
				for triangle in range(0, triangles.size(), 3):
					var first := polygon[triangles[triangle]]
					var second := polygon[triangles[triangle + 1]]
					var third := polygon[triangles[triangle + 2]]
					var order := [first, second, third]
					if (second - first).cross(third - first) < 0.0:
						order = [first, third, second]
					for vertex: Vector2 in order:
						surface.set_color(color)
						surface.set_normal(Vector3.UP)
						surface.add_vertex(_ground(vertex) + Vector3.UP * lift)
	var paving := MeshInstance3D.new()
	paving.mesh = surface.commit()
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.group.add_child(paving)
	if solid:
		paving.create_trimesh_collision()


static func _shade(p: Pieces, center: Vector2, color: Color) -> void:
	var at := _ground(center)
	var fabric_roof := center.x < 0 or int(center.x) % 7 == 0
	for x in [-5.0, 5.0]:
		for z in [-3.15, 3.15]:
			var foot := _ground(center + Vector2(x, z))
			var height := at.y + 3.72 - foot.y
			p.box(foot + Vector3.UP * height * 0.5, Vector3(0.20, height, 0.20), INK, true)
		p.box(at + Vector3(x, 3.71, 0), Vector3(0.26, 0.24, 7.5), INK)
	for z in [-3.2, 0, 3.2]:
		p.box(at + Vector3(0, 3.67, z), Vector3(11.6, 0.17, 0.18), WOOD)
	if fabric_roof:
		for side: float in [-1, 1]:
			Fabric.awning(p, at + Vector3.UP * 4.64, Vector3.BACK * side,
				11.5, 3.74, 0.80, [color, color, STONE, color], 14)
		p.beam(at + Vector3(-5.4, 4.63, 0), at + Vector3(5.4, 4.63, 0),
			0.16, WOOD)
		for x in [-5.0, 5.0]:
			p.beam(at + Vector3(x, 3.70, 0), at + Vector3(x, 4.59, 0), 0.13, INK)
	else:
		for i in 12:
			var x := -5.5 + i
			p.box(at + Vector3(x, 3.83 + 0.28 * sin(i * PI / 11.0), 0),
					Vector3(0.84, 0.14, 7.5), color if i % 4 != 0 else STONE)
	for side in [-1, 1]:
		var table := _ground(center + Vector2(side * 2.45, 0))
		p.box(table + Vector3.UP * 0.75, Vector3(2.5, 0.15, 0.84), WOOD, true)
		for x in [-0.8, 0.8]:
			p.box(table + Vector3(x, 0.35, 0), Vector3(0.16, 0.7, 0.73), INK)
		for z in [-0.83, 0.83]:
			p.box(table + Vector3(0, 0.48, z), Vector3(2.44, 0.15, 0.39), STONE)


static func _bed(p: Pieces, center: Vector2, width: float, bloom: Color) -> void:
	var at := _ground(center)
	p.box(at + Vector3.UP * 0.16, Vector3(width, 0.58, 2.16), WOOD, true)
	p.box(at + Vector3.UP * 0.47, Vector3(width - 0.16, 0.09, 2), Color("#63523b"))
	for z in [-1.035, 1.035]:
		p.box(at + Vector3(0, 0.48, z), Vector3(width, 0.12, 0.12), WOOD.lightened(0.2))
	for i in floori(width / 1.15):
		var x := -width * 0.5 + 0.65 + i * 1.15
		var origin := at + Vector3(x, 0.49, sin(i * 5.31) * 0.31)
		_saltgrass(p, origin, i * 1.08)
		for flower in 3:
			var angle := i * 2.81 + flower * TAU / 3.0
			var petal := origin + Vector3(cos(angle) * 0.26, 0.49 + 0.13 * sin(angle * 2.4),
				sin(angle) * 0.25)
			p.beam(origin, petal, 0.029, Color("#5a713f"))
			p.drum(petal + Vector3.UP * 0.015, 0.13, 0.067, bloom)
			p.drum(petal + Vector3.UP * 0.055, 0.052, 0.035, GOLD)


static func _saltgrass(p: Pieces, origin: Vector3, phase: float) -> void:
	var foliage: SurfaceTool
	if p.group.has_meta("saltgrass"):
		foliage = p.group.get_meta("saltgrass")
	else:
		foliage = SurfaceTool.new()
		foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
		p.group.set_meta("saltgrass", foliage)
	var colors := [Color("#445f37"), Color("#62794b"), Color("#80915c"), Color("#9ea16a")]
	for blade in 9:
		var angle := phase + blade * 2.399963
		var radial := Vector3(cos(angle), 0, sin(angle))
		var edge := radial.cross(Vector3.UP) * (0.044 + 0.012 * sin(angle * 1.7))
		var root := origin + radial * 0.07
		var knee := root + radial * 0.22 + Vector3.UP * (0.16 + 0.11 * sin(angle * 3.2))
		var tip := root + radial * (0.39 + 0.1 * cos(angle * 0.9)) + Vector3.UP * (0.30 + 0.17 * cos(angle * 1.3))
		Fabric.quad(foliage, root - edge, root + edge, knee + edge * 0.7,
			knee - edge * 0.7, colors[blade % 3])
		Fabric.triangle(foliage, knee - edge * 0.7, knee + edge * 0.7, tip, colors[(blade + 1) % 4])


static func _market_court(p: Pieces) -> Array:
	var center := Vector2(-4, -1015)
	_court_paving(p, Vector2(-92, center.y), 46, 34, STONE)
	_court_paving(p, Vector2(18, center.y), 103, 44, STONE)
	for x in [-106.0, -89.0, -12.0, 7.0, 28.0, 49.0]:
		_shade(p, Vector2(x, -1016), CORAL if int(x) % 2 == 0 else GOLD)
	for x in [-111.0, -89.0, -16.0, 3.0, 31.0, 55.0]:
		_bed(p, Vector2(x, -1000), 9.0, GOLD)
		_bed(p, Vector2(x + 3, -1027), 8.0, CORAL)
	for x in [-109.0, 53.0]:
		_path(p, Vector2(x, -1007), Vector2(x, -987), 3.2, STONE)
		_path(p, Vector2(x, -1007), Vector2(x, -1052), 3.2, STONE)
	return [PackedVector2Array([Vector2(-109, -1052), Vector2(-109, -1007),
			Vector2(-76, -1007)]), PackedVector2Array([Vector2(53, -1052),
			Vector2(53, -1007), Vector2(-12, -1007)])]


static func _esplanade_gardens(p: Pieces) -> Array:
	var walks := [PackedVector2Array(Groves.MUSIC_WALK), PackedVector2Array(Groves.READING_WALK)]
	for route: PackedVector2Array in walks:
		_pier_ribbon(p, route, 4.2, 0.18, 0.18)
	var music := Vector2(125, -1118)
	_court_paving(p, music, 36, 18, Color("#c0ae8e"), 0.19, 0.52, PackedVector2Array(), true)
	_bandstand(p, music)
	for spot: Vector2 in [Vector2(95.0, -1107.5), Vector2(102.0, -1114.2)]:
		_bed(p, spot, 4.8, CORAL)
	var reading := Vector2(-240, -1104.5)
	_court_paving(p, reading, 27, 15, Color("#c3b598"), 0.18, 0.60, PackedVector2Array(), true)
	_shade(p, reading, TEAL)
	_bed(p, reading + Vector2(8.7, -3.9), 5.4, CORAL)
	_bed(p, reading + Vector2(-8.9, -3.9), 5.4, GOLD)
	var shelf := _ground(reading + Vector2(-8.5, 1.6))
	p.box(shelf + Vector3.UP * 0.70, Vector3(0.24, 1.40, 0.24), WOOD, true)
	p.box(shelf + Vector3.UP * 1.51, Vector3(1.38, 0.83, 0.51), TEAL, true)
	p.box(shelf + Vector3(0, 1.51, 0.275), Vector3(1.20, 0.59, 0.04), INK)
	for i in 12:
		p.box(shelf + Vector3(-0.51 + i * 0.091, 1.46, 0.308), Vector3(0.065, 0.38 + 0.08 * sin(i), 0.045),
			[STONE, CORAL, GOLD, TEAL][i % 4])
	p.box(shelf + Vector3.UP * 1.99, Vector3(1.59, 0.19, 0.74), INK)
	p.sign("BEACH BOOK EXCHANGE", shelf + Vector3(0, 1.86, 0.268), 29, 0, 0.0031)
	for spot: Vector2 in [Vector2(-261.5, -1094.5), Vector2(-253.7, -1100.1)]:
		_bed(p, spot, 3.9, GOLD)
	return walks


static func _bandstand(p: Pieces, point: Vector2) -> void:
	# Open octagonal roof. The central promenade goes straight through the colonnade.
	var center := _ground(point)
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var peak := center + Vector3.UP * 9.6
	for i in 8:
		var a := Vector2.from_angle((i + 0.5) * TAU / 8.0)
		var b := Vector2.from_angle((i + 1.5) * TAU / 8.0)
		var corner := Vector3(a.x * 11.6, 5.1, a.y * 8.6)
		var next := Vector3(b.x * 11.6, 5.1, b.y * 8.6)
		var upper := center + corner * Vector3(0.39, 0, 0.39) + Vector3.UP * 7.00
		var upper_next := center + next * Vector3(0.39, 0, 0.39) + Vector3.UP * 7.00
		Fabric.quad(roof, center + corner, center + next, upper_next, upper, TEAL.lightened(0.04 * (i % 3)))
		p.beam(center + corner, center + next, 0.24, STONE)
		p.beam(center + corner + Vector3.UP * 0.07, upper, 0.12, Color("#8ab3a4"))
		Fabric.quad(roof, upper, upper_next, upper_next + Vector3.UP * 0.92, upper + Vector3.UP * 0.92, INK)
		for slat in 6:
			var at := upper.lerp(upper_next, slat / 6.0)
			p.beam(at, at + Vector3.UP * 0.94, 0.14, WOOD)
		Fabric.triangle(roof, upper + Vector3.UP * 0.98, upper_next + Vector3.UP * 0.98, peak, TEAL)
		var foot := _ground(point + Vector2(corner.x, corner.z) * 0.86)
		var cap := center + Vector3(corner.x * 0.86, 5.16, corner.z * 0.86)
		p.box((foot + cap) * 0.5, Vector3(0.40, cap.y - foot.y, 0.40), STONE, true)
		p.beam(cap - Vector3.UP, cap.lerp(center + next, 0.19), 0.14, WOOD)
		p.beam(cap, upper, 0.24, WOOD)
	Fabric.mesh(p, roof)
	p.drum(peak + Vector3.UP * 0.53, 0.16, 1.18, GOLD)
	_bandstand_instruments(p, point + Vector2(0, -4.8))
	for x: float in [-13.0, 13.0]:
		var at := _ground(point + Vector2(x, -4.1))
		p.box(at + Vector3.UP * 0.50, Vector3(4.4, 0.19, 0.68), WOOD, true)
		for leg: float in [-1.6, 1.6]:
			p.box(at + Vector3(leg, 0.26, 0), Vector3(0.22, 0.53, 0.62), STONE)
	var notice := _ground(point + Vector2(-11.5, 4.6))
	p.box(notice + Vector3.UP * 0.80, Vector3(0.18, 1.60, 0.20), WOOD, true)
	p.box(notice + Vector3.UP * 1.53, Vector3(2.36, 0.88, 0.17), TEAL)
	p.sign("EGRET BANDSTAND", notice + Vector3(0, 1.68, 0.10), 36, 0, 0.0061)
	p.sign("SUNDAY  /  SUNSET MUSIC", notice + Vector3(0, 1.36, 0.10), 28, 0, 0.0040)


static func _bandstand_instruments(p: Pieces, point: Vector2) -> void:
	# Weatherproof public marimba faces the audience from the back of the shelter.
	var at := _ground(point) + Vector3.UP * 0.20
	for x: float in [-2.7, 2.7]:
		for z: float in [-0.46, 0.46]:
			p.box(at + Vector3(x, 0.53, z), Vector3(0.12, 1.06, 0.12), INK, true)
		p.box(at + Vector3(x, 0.11, 0), Vector3(0.31, 0.22, 1.32), TEAL)
	for z: float in [-0.36, 0.36]:
		p.box(at + Vector3(0, 0.88, z), Vector3(5.65, 0.19, 0.09), INK)
	for i in 19:
		var t := i / 18.0
		var x := lerpf(-2.56, 2.56, t)
		var length := lerpf(1.44, 0.71, t)
		p.box(at + Vector3(x, 1.03, (1.44 - length) * 0.30), Vector3(0.246, 0.093, length),
			WOOD.lightened(0.13 + 0.07 * (i % 3)))
		var depth := lerpf(0.73, 0.22, t)
		p.drum(at + Vector3(x, 0.91 - depth * 0.5, -0.02), 0.176, depth, GOLD)
	var rack := at + Vector3(3.63, 0, 0.22)
	p.box(rack + Vector3.UP * 0.54, Vector3(0.11, 1.08, 0.11), INK)
	p.box(rack + Vector3.UP * 1.08, Vector3(0.91, 0.14, 0.32), TEAL)
	for i in 3:
		var head := rack + Vector3(-0.25 + 0.25 * i, 1.30, -0.02)
		p.beam(head, head + Vector3(-0.07, -0.46, 0.07), 0.032, WOOD)
		p.drum(head, 0.12, 0.11, CORAL)
	for x: float in [-4.3, 4.7]:
		var foot := at + Vector3(x, 0, -0.72)
		p.box(foot + Vector3.UP * 0.71, Vector3(0.12, 1.42, 0.12), INK)
		for angle: float in [0.0, 2.1, 4.2]:
			p.beam(foot + Vector3.UP * 0.43, foot + Vector3(cos(angle) * 0.44, 0, sin(angle) * 0.44),
				0.059, INK)
		p.box(foot + Vector3.UP * 1.46, Vector3(0.83, 0.42, 0.07), INK)
		p.box(foot + Vector3(0, 1.46, 0.05), Vector3(0.64, 0.32, 0.03), STONE)


static func _egret_gardens(p: Pieces) -> Array:
	var route_lines: Array = []
	for x in [393.0, 532.0]:
		var center := _foreshore(x, 78.0)
		var walk := Vector2(x, -1138)
		_court_paving(p, center, 59, 27, SAND)
		for side in [-1, 1]:
			var offset: float = side * 19.0
			_shade(p, center + Vector2(offset, 7), TEAL if x < 500 else CORAL)
			_bed(p, center + Vector2(offset, 13), 14, GOLD)
			_bed(p, center + Vector2(offset, -13), 14, CORAL)
		for row in 2:
			for column in 6:
				var point := center + Vector2(-22.5 + column * 9.0, -8.0 + row * 6.5)
				_umbrella(p, _ground(point), [CORAL, GOLD, TEAL][(row + column) % 3])
		var junction := center + Vector2(0, 17)
		_path(p, walk, junction, 4.0, WOOD)
		_path(p, junction, center + Vector2(0, -17), 3.0, WOOD)
		route_lines.append(PackedVector2Array([walk, junction, center + Vector2(0, -10)]))
		var sign := _ground(junction + Vector2(4, -2))
		p.box(sign + Vector3.UP * 1.25, Vector3(4.7, 1.04, 0.16), TEAL, true)
		p.sign("EGRET BEACH GARDENS", sign + Vector3(0, 1.25, 0.10), 42, 0, 0.011)
	return route_lines


static func _market_hall(p: Pieces, point: Vector2) -> void:
	var at := _ground(point)
	_court_paving(p, point, 11, 25, STONE, 0.24)
	var cream := Color("#f1e1be")
	p.box(at + Vector3(0, 0.45, -1.6), Vector3(7.5, 0.90, 6.0), cream, true)
	for z in [-4.6, 1.4]:
		for x in [-3.65, 3.65]:
			p.box(at + Vector3(x, 2.45, z), Vector3(0.39, 4.9, 0.39), INK, true)
			p.box(at + Vector3(x, 0.58, z), Vector3(0.69, 1.16, 0.69), cream, true)
			p.beam(at + Vector3(x, 3.1, z), at + Vector3(x * 0.64, 4.60, z), 0.15, WOOD)
		p.box(at + Vector3(0, 4.56, z), Vector3(7.72, 0.27, 0.24), WOOD)
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1, 1]:
		for strip in 11:
			var x0: float = side * strip * 0.38
			var x1: float = side * (strip + 1) * 0.38
			var a := at + Vector3(x0, 6.29 - absf(x0) * 0.47, -5.05)
			var b := at + Vector3(x1, 6.29 - absf(x1) * 0.47, -5.05)
			Fabric.quad(roof, a, b, b + Vector3.BACK * 7.0, a + Vector3.BACK * 7.0,
				[TEAL, Color("#3d9893"), Color("#3b8584")][strip % 3])
			p.beam(a + Vector3.UP * 0.035, a + Vector3(0, 0.035, 7.0), 0.075, INK)
	Fabric.mesh(p, roof)
	p.box(at + Vector3(0, 4.7, 1.92), Vector3(5.35, 0.84, 0.24), CORAL)
	p.sign("PALOMA PIER MARKET", at + Vector3(0, 4.75, 2.06), 52, 0, 0.009)
	p.sign("EST. 1968", at + Vector3(0, 4.41, 2.06), 29, 0, 0.0040)
	Fabric.awning(p, at + Vector3(0, 3.21, 1.55), Vector3.BACK, 6.5, 2.1, 0.34,
		[CORAL, cream], 13)
	for slot: int in [-1, 1]:
		var counter := at + Vector3(slot * 2.05, 0.90, 0.25)
		_vendor_counter(p, counter, Vector3.BACK, 2.7, slot + 1)
		p.box(counter + Vector3(0, 1.57, -1.08), Vector3(2.4, 0.10, 0.42), WOOD)
		for i in range(6):
			var jar := counter + Vector3(-1.0 + i * 0.39, 1.77, -0.98)
			p.drum(jar, 0.25, 0.29, [GOLD, CORAL, TEAL][i % 3])
			p.drum(jar + Vector3.UP * 0.15, 0.26, 0.065, STONE)
	for side in [-1, 1]:
		_bed(p, point + Vector2(side * 4.05, 4.4), 2.25, GOLD)


static func _market_square(p: Pieces) -> void:
	_court_paving(p, Vector2(83, -1012), 34, 24, STONE, 0.23)
	_court_paving(p, Vector2(78, -996), 31, 12, STONE, 0.24)
	_open_stall(p, Vector2(83, -1019), Vector3.BACK, "CITRUS & OLIVES", TEAL, 0)
	_open_stall(p, Vector2(91, -1018), Vector3.BACK, "PALOMA BREAD", CORAL, 1)
	_open_stall(p, Vector2(95, -1010), Vector3.LEFT, "CUT FLOWERS", GOLD, 2)
	_open_stall(p, Vector2(95, -1002), Vector3.LEFT, "WAVE COFFEE", TEAL, 3)
	_open_stall(p, Vector2(71, -1001), Vector3.RIGHT, "ORCHARD STAND", CORAL, 2)
	for place: Vector2 in [Vector2(79, -1000), Vector2(85, -1002), Vector2(88, -1007)]:
		_cafe_table(p, place, TEAL if place.x < 84 else CORAL)
	for place: Vector2 in [Vector2(73, -992), Vector2(83, -993), Vector2(91, -993)]:
		_bed(p, place, 5.2, CORAL)
	for z: float in [-1008.5, -996.0]:
		var a := _ground(Vector2(70, z)) + Vector3.UP * 4.0
		var b := _ground(Vector2(96, z)) + Vector3.UP * 4.0
		for end in [a, b]:
			p.drum(end - Vector3.UP * 2.0, 0.12, 4.0, INK)
		_festoon(p, a, b)


static func _open_stall(p: Pieces, point: Vector2, front: Vector3,
		title: String, tint: Color, goods: int) -> void:
	var at := _ground(point) + Vector3.UP * 0.19
	var side := front.cross(Vector3.UP)
	p.box(at + Vector3.DOWN * 0.10, Vector3(5.3, 0.21, 3.6), WOOD.lightened(0.18), true, front)
	for x: float in [-2.46, 2.46]:
		for z: float in [-1.57, 1.34]:
			p.box(at + side * x + front * z + Vector3.UP * 1.62, Vector3(0.15, 3.28, 0.15), INK, true)
	p.box(at - front * 1.45 + Vector3.UP * 0.61, Vector3(4.80, 1.22, 0.20),
		tint.darkened(0.15), true, front)
	for x: float in [-2.04, 2.04]:
		p.box(at - front * 1.45 + side * x + Vector3.UP * 2.15, Vector3(0.68, 1.88, 0.14),
			tint.darkened(0.15), false, front)
	p.box(at - front * 1.45 + Vector3.UP * 3.01, Vector3(4.8, 0.22, 0.14), tint, false, front)
	for shelf: float in [1.32, 1.89]:
		p.box(at - front * 1.26 + Vector3.UP * shelf, Vector3(4.5, 0.08, 0.42), WOOD, false, front)
		for item in 6:
			p.drum(at - front * 1.13 + side * (item * 0.66 - 1.65) + Vector3.UP * (shelf + 0.14),
				0.27, 0.25, [STONE, tint.lightened(0.36), GOLD][item % 3])
	Fabric.awning(p, at - front * 1.60 + Vector3.UP * 3.31, front, 5.26, 3.47, 0.67,
		[tint, STONE, tint], 12)
	var sign := at + front * 1.96 + Vector3.UP * 2.66
	p.box(sign, Vector3(3.0, 0.41, 0.084), INK, false, front)
	p.sign(title, sign + front * 0.06, 39, atan2(front.x, front.z), 0.007)
	_vendor_counter(p, at + front * 1.15, front, 4.25, goods)
	var menu := at + front * 1.97 + side * 2.17 + Vector3.UP * 0.78
	p.box(menu, Vector3(0.63, 1.10, 0.10), INK, false, front)
	p.sign("TODAY", menu + front * 0.063 + Vector3.UP * 0.30,
		26, atan2(front.x, front.z), 0.0040)
	for line in 4:
		p.box(menu + front * 0.060 + Vector3.UP * (0.12 - 0.12 * line), Vector3(0.36, 0.024, 0.01),
			STONE, false, front)


static func _vendor_counter(p: Pieces, at: Vector3, front: Vector3, width: float, goods: int) -> void:
	var side := front.cross(Vector3.UP)
	p.box(at + Vector3.UP * 0.48, Vector3(width, 0.96, 0.65), WOOD, true, front)
	p.box(at + Vector3.UP * 0.98, Vector3(width + 0.16, 0.11, 0.84), STONE, false, front)
	for slat in floori(width / 0.16):
		p.box(at + front * 0.337 + side * (-width * 0.5 + 0.08 + slat * 0.16) + Vector3.UP * 0.49,
			Vector3(0.115, 0.87, 0.034), WOOD.lightened(0.18 if slat % 3 != 0 else 0.09), false, front)
	var shades: Array[Color] = [GOLD, Color("#de9139"), Color("#8ab34d"), Color("#cb5751")]
	for bin in floori(width / 0.59):
		var tray := at + Vector3.UP * 1.11 + side * (-width * 0.5 + 0.33 + bin * 0.58)
		p.box(tray, Vector3(0.51, 0.16, 0.62), WOOD.darkened(0.15), false, front)
		for row in 2:
			for item in 3:
				var sample := tray + side * ((item - 1) * 0.14) + front * (0.14 if row == 0 else -0.13)
				var tint := shades[(goods * 2 + floori(bin / 2.0) + row) % shades.size()]
				p.drum(sample + Vector3.UP * (0.12 + row * 0.035), 0.133,
					0.13 if goods != 1 else 0.22, tint, goods == 1)


static func _cafe_table(p: Pieces, point: Vector2, tint: Color) -> void:
	var at := _ground(point) + Vector3.UP * 0.2
	p.drum(at + Vector3.UP * 0.78, 1.28, 0.105, WOOD.lightened(0.30))
	p.drum(at + Vector3.UP * 0.38, 0.15, 0.76, INK)
	for x: float in [-0.88, 0.88]:
		p.drum(at + Vector3(x, 0.39, 0), 0.49, 0.10, tint)
		p.drum(at + Vector3(x, 0.17, 0), 0.13, 0.36, INK)
	for offset: Vector2 in [Vector2(-0.2, 0.22), Vector2(0.26, -0.18)]:
		p.drum(at + Vector3(offset.x, 0.89, offset.y), 0.13, 0.14, STONE)


static func _market_link(p: Pieces) -> void:
	# Leave the center of the approach open from Ocean Avenue to the promenade.
	_court_paving(p, Vector2(59, -974), 18, 30, STONE, 0.25)
	_court_paving(p, Vector2(53, -995), 15, 17, STONE, 0.27)
	for z in [-967.0, -977.0, -989.0]:
		_bed(p, Vector2(64.7, z), 4.8, CORAL)
		_bed(p, Vector2(54, z - 2.4), 3.5, GOLD)
	for z in [-1029.0, -1008.0, -986.0, -965.0]:
		var left := _ground(Vector2(51, z))
		var right := _ground(Vector2(62, z))
		for endpoint in [left, right]:
			p.drum(endpoint + Vector3.UP * 2.05, 0.14, 4.1, INK)
			p.drum(endpoint + Vector3.UP * 0.22, 0.30, 0.44, WOOD)
		_festoon(p, left + Vector3.UP * 4.1, right + Vector3.UP * 4.1)


static func _station_lane(p: Pieces) -> PackedVector2Array:
	# Approach the north entrance of Paloma Pier station from its west side.
	_station_paving(p, Vector2(-110, -969), Vector2(12.2, 52), Color("#aaa496"), 0.21, 0.57)
	_station_paving(p, Vector2(-110, -942), Vector2(15.0, 8.6), Color("#a49f91"), 0.22, 0.57)
	_station_paving(p, Vector2(-104.0, -937.8), Vector2(18.5, 3.2), Color("#b1a691"), 0.18, 0.52)
	_station_paving(p, Vector2(-96, -968), Vector2(12.6, 40.0), Color("#a79d8d"), 0.23, 0.48)
	for z: float in [-976.0, -960.7]:
		_station_paving(p, Vector2(-103.3, z), Vector2(7.3, 5.2), Color("#a29b88"), 0.24, 0.48)
	for z: float in [-983.0, -968.0, -954.0]:
		_bed(p, Vector2(-103.6, z), 2.45, GOLD)
	for z in [-987.0, -973.5, -959.0]:
		var i := roundi((z + 987.0) / 14.0)
		_open_stall(p, Vector2(-96, z), Vector3.LEFT, ["PIER SNACKS", "FLOWER STALL", "COLD BREW"][i],
			[TEAL, CORAL, GOLD][i], i)
		_cafe_table(p, Vector2(-100.3, z + 4.3), [TEAL, CORAL, GOLD][i])
	for z in [-980.0, -965.0, -950.0]:
		_bed(p, Vector2(-119.8 if z == -965.0 else -115.5, z), 4.8, CORAL)
		var left := _ground(Vector2(-117, z))
		var right := _ground(Vector2(-102, z))
		for at in [left, right]:
			p.drum(at + Vector3.UP * 2.1, 0.16, 4.2, INK)
		_festoon(p, left + Vector3.UP * 4.2, right + Vector3.UP * 4.2)
	var sign := _ground(Vector2(-105, -946))
	p.box(sign + Vector3.UP * 1.24, Vector3(3.35, 2.48, 0.20), TEAL, true)
	p.box(sign + Vector3(0, 0.32, 0), Vector3(3.54, 0.64, 0.34), STONE)
	p.sign("PALOMA PIER", sign + Vector3(0, 1.82, 0.113), 44, 0, 0.0085)
	p.sign("MARKET  ·  BOARDWALK", sign + Vector3(0, 1.20, 0.113), 31, 0, 0.0058)
	p.sign("OCEAN LINE", sign + Vector3(0, 1.82, -0.113), 44, PI, 0.0085)
	p.sign("PLATFORM STAIRS", sign + Vector3(0, 1.20, -0.113), 31, PI, 0.0058)
	_station_waiting(p)
	return PackedVector2Array([Vector2(-110, -941), Vector2(-110, -992), Vector2(-109, -1007)])


static func _station_paving(p: Pieces, point: Vector2, size: Vector2, tint: Color,
		lift: float, stone_scale: float) -> void:
	_court_paving(p, point, size.x, size.y, tint, lift, stone_scale, PackedVector2Array(), true)


static func _station_waiting(p: Pieces) -> void:
	var brick := Color("#a87d66")
	var bronze := Color("#86634e")
	for x: float in [-114.55, -106.45]:
		_court_paving(p, Vector2(x, -969.8), 0.61, 43.5, brick, 0.237, 0.35)
	for z: float in [-980.6, -972.9, -963.5, -955.6, -948.4]:
		for x: float in [-113.92, -107.08]:
			_court_paving(p, Vector2(x, z), 0.71, 0.21, Color("#799d92"), 0.244, 0.43)
	var wait := Vector2(-115.8, -967.5)
	_station_paving(p, wait, Vector2(5.45, 7.7), Color("#8f9284"), 0.252, 0.39)
	var at := _ground(wait) + Vector3.UP * 0.23
	for z: float in [-3.02, 3.02]:
		var post := at + Vector3(-2.28, 0, z)
		p.box(post + Vector3.UP * 1.41, Vector3(0.13, 2.82, 0.13), INK, true)
		p.box(post + Vector3.UP * 0.09, Vector3(0.25, 0.19, 0.25), STONE)
		p.beam(post + Vector3.UP * 2.08, post + Vector3(2.40, 2.68, 0), 0.064, TEAL)
	for z: float in [-2.98, 0, 2.98]:
		p.box(at + Vector3(-0.49, 2.74, z), Vector3(4.62, 0.13, 0.13), INK)
	for slat in 18:
		var z := -3.1 + slat * 0.37
		p.box(at + Vector3(-0.49, 2.85, z), Vector3(4.69, 0.09, 0.26),
			bronze if slat % 4 != 0 else WOOD)
	var panel := at + Vector3(1.82, 2.65, 0)
	p.box(panel, Vector3(3.92, 0.31, 0.13), TEAL, false, Vector3.RIGHT)
	p.sign("PALOMA PIER   ·   WAITING POINT", panel + Vector3.RIGHT * 0.080, 38, PI * 0.5, 0.0071)
	var bench := at + Vector3(-0.74, 0, -0.68)
	p.box(bench + Vector3.UP * 0.45, Vector3(3.40, 0.17, 0.56), WOOD, true, Vector3.RIGHT)
	for i in 4:
		p.box(bench + Vector3(-0.27, 0.58 + i * 0.091, 0), Vector3(3.4, 0.065, 0.085), WOOD,
			false, Vector3.RIGHT)
	for z: float in [-1.34, 1.34]:
		p.box(bench + Vector3(0, 0.23, z), Vector3(0.49, 0.46, 0.12), INK)
		p.box(bench + Vector3(0.02, 0.66, z), Vector3(0.54, 0.071, 0.081), INK)
	_bed(p, wait + Vector2(-1.14, 2.82), 2.1, GOLD)
	var bike_pad := Vector2(-117.55, -959.25)
	_station_paving(p, bike_pad, Vector2(5.62, 6.0), Color("#85978d"), 0.254, 0.40)
	var bike_at := _ground(bike_pad) + Vector3.UP * 0.25
	for z: float in [-1.65, -0.47, 0.74, 1.91]:
		var bar := bike_at + Vector3(-0.13, 0, z)
		p.beam(bar + Vector3(-0.51, 0.05, 0), bar + Vector3(-0.51, 0.67, 0), 0.064, INK)
		p.beam(bar + Vector3(-0.51, 0.67, 0), bar + Vector3(0.51, 0.67, 0), 0.064, INK)
		p.beam(bar + Vector3(0.51, 0.67, 0), bar + Vector3(0.51, 0.05, 0), 0.064, INK)
	_station_bike(p, bike_at + Vector3(0.34, 0.0, -1.32), TEAL)
	_station_bike(p, bike_at + Vector3(0.22, 0.0, 0.51), CORAL)
	var tag := bike_at + Vector3(-1.84, 0, 2.09)
	p.box(tag + Vector3.UP * 0.72, Vector3(0.095, 1.44, 0.095), INK)
	p.box(tag + Vector3.UP * 1.42, Vector3(0.98, 0.36, 0.11), TEAL)
	p.sign("CYCLES", tag + Vector3(0, 1.42, 0.069), 34, 0, 0.0058)
	var ticket := _ground(Vector2(-103.9, -949.1)) + Vector3.UP * 0.21
	_station_paving(p, Vector2(-103.68, -949.45), Vector2(3.7, 3.5), Color("#8b9b8e"), 0.25, 0.40)
	p.box(ticket + Vector3.UP * 0.71, Vector3(0.19, 1.42, 0.26), INK, true)
	p.box(ticket + Vector3.UP * 1.15, Vector3(0.36, 0.37, 0.37), TEAL)
	p.box(ticket + Vector3(-0.19, 1.192, 0), Vector3(0.036, 0.153, 0.233), GLASS)
	p.box(ticket + Vector3(-0.211, 1.19, 0.078), Vector3(0.014, 0.046, 0.054), GOLD)
	p.box(ticket + Vector3(0, 1.59, 0.00), Vector3(0.78, 0.26, 0.10), TEAL)
	p.sign("TICKETS", ticket + Vector3(0, 1.59, 0.069), 27, 0, 0.0050)
	_station_map(p)


static func _station_map(p: Pieces) -> void:
	var point := Vector2(-115.6, -952.5)
	_station_paving(p, point - Vector2.LEFT * 0.66, Vector2(3.8, 3.5), Color("#8b9791"), 0.25, 0.46)
	var at := _ground(point) + Vector3.UP * 0.24
	p.box(at + Vector3.UP * 1.18, Vector3(0.13, 2.36, 2.25), INK, true)
	p.box(at + Vector3(0.075, 1.37, 0), Vector3(0.04, 1.72, 1.95), STONE)
	p.box(at + Vector3(0.103, 1.99, 0), Vector3(0.04, 0.32, 1.95), TEAL)
	p.sign("OCEAN LINE", at + Vector3(0.134, 1.99, 0), 39, PI * 0.5, 0.0061)
	var line_z := -0.69
	for index in 5:
		var mark := at + Vector3(0.13, 1.51, line_z + index * 0.344)
		p.box(mark, Vector3(0.032, 0.12, 0.11), CORAL if index == 1 else TEAL)
		if index < 4:
			p.box(mark + Vector3(0, 0, 0.172), Vector3(0.025, 0.028, 0.25), TEAL)
		p.box(mark + Vector3(0, -0.162, 0), Vector3(0.025, 0.021, 0.14), INK)
	p.sign("PIER  /  CITY  /  BEACH", at + Vector3(0.131, 0.99, 0), 31, PI * 0.5, 0.0040)
	var bin := _ground(point + Vector2(0.58, -1.31))
	p.drum(bin + Vector3.UP * 0.4, 0.43, 0.8, TEAL)
	p.drum(bin + Vector3.UP * 0.82, 0.45, 0.08, INK)


static func _station_bike(p: Pieces, at: Vector3, paint: Color) -> void:
	for x: float in [-0.48, 0.48]:
		var hub := at + Vector3(x, 0.32, 0.0)
		for i in 14:
			var a := i * TAU / 14.0
			var b := (i + 1.0) * TAU / 14.0
			var first := hub + Vector3(cos(a) * 0.29, sin(a) * 0.29, 0)
			var next := hub + Vector3(cos(b) * 0.29, sin(b) * 0.29, 0)
			p.beam(first, next, 0.029, INK)
			if i % 2 == 0:
				p.beam(hub, first, 0.008, STONE)
	var crank := at + Vector3(-0.024, 0.355, 0)
	var saddle := at + Vector3(-0.17, 0.73, 0)
	var stem := at + Vector3(0.34, 0.73, 0)
	for line: Array in [[Vector3(-0.48, 0.32, 0), Vector3(-0.024, 0.355, 0)],
			[Vector3(-0.48, 0.32, 0), Vector3(-0.17, 0.73, 0)],
			[Vector3(0.48, 0.32, 0), Vector3(0.34, 0.73, 0)]]:
		p.beam(at + line[0], at + line[1], 0.036, paint)
	p.beam(crank, saddle, 0.033, paint)
	p.beam(crank, stem, 0.033, paint)
	p.beam(saddle, stem, 0.029, paint)
	p.box(saddle + Vector3.UP * 0.034, Vector3(0.13, 0.04, 0.10), INK)
	p.beam(stem + Vector3(0, 0.06, -0.12), stem + Vector3(0, 0.06, 0.12), 0.022, INK)


static func _paloma_pier_walk(p: Pieces) -> Array:
	# Follow the open landward side of the esplanade to the pier landing.
	var link := PackedVector2Array([Vector2(78, -1021), Vector2(77.8, -1028), Vector2(74.5, -1031),
		Vector2(63, -1035), Vector2(50, -1042),
		Vector2(31, -1046.0), Vector2(9, -1046), Vector2(-16, -1045),
		Vector2(-39, -1046), Vector2(-55.3, -1046), Vector2(-57.8, -1046.7),
		Vector2(-59.2, -1048.1), Vector2(-60, -1050.5), Vector2(-60, -1053.0)])
	var pier_outline := _pier_ribbon(p, link, 4.7, 0.22, 0.22, true)
	_pier_threshold(p, pier_outline)
	for i in range(1, link.size() - 2):
		var a := link[i - 1]
		var b := link[i]
		var outward := (b - a).normalized().orthogonal()
		if outward.y > 0.0:
			outward = -outward
		var count := ceili(a.distance_to(b) / 4.25)
		for slat in range(1, count):
			var at := a.lerp(b, slat / float(count)) + outward * 2.22
			var foot := _ground(at) + Vector3.UP * 0.29
			p.box(foot + Vector3.UP * 0.46, Vector3(0.13, 0.95, 0.13), TEAL, true)
			p.box(foot + Vector3.UP * 0.92, Vector3(0.20, 0.10, 0.20), STONE)
			if slat < count - 1:
				var next := _ground(a.lerp(b, (slat + 1.0) / count) + outward * 2.22) + Vector3.UP * 0.29
				p.beam(foot + Vector3.UP * 0.79, next + Vector3.UP * 0.79, 0.105, TEAL)
				p.beam(foot + Vector3.UP * 0.43, next + Vector3.UP * 0.43, 0.061, STONE)
	var sign := _ground(Vector2(-53.8, -1043.2))
	p.box(sign + Vector3.UP * 1.28, Vector3(3.35, 2.57, 0.23), TEAL, true)
	p.box(sign + Vector3.UP * 0.13, Vector3(3.55, 0.30, 0.52), Color("#b2a488"), true)
	for face: float in [-1, 1]:
		var rotation := 0.0 if face > 0.0 else PI
		p.sign("PALOMA PIER", sign + Vector3(0, 1.78, face * 0.13), 48, rotation, 0.009)
		p.sign("WHEEL   /   BAY WALK", sign + Vector3(0, 1.27, face * 0.13), 30, rotation, 0.0065)
	for x: float in [-63.6, -56.4]:
		var at := _ground(Vector2(x, -1052.5))
		p.box(at + Vector3.UP * 0.67, Vector3(0.24, 1.34, 0.24), TEAL, true)
		p.box(at + Vector3.UP * 1.38, Vector3(0.33, 0.13, 0.33), GOLD)
	_court_paving(p, Vector2(33.0, -1038.7), 27.0, 11.4, STONE, 0.20, 0.60)
	_open_stall(p, Vector2(37.8, -1037.9), Vector3.FORWARD, "PALOMA ICE", CORAL, 3)
	_cafe_table(p, Vector2(30.2, -1038.5), TEAL)
	_cafe_table(p, Vector2(27.1, -1040.7), GOLD)
	_bed(p, Vector2(27.3, -1034.1), 5.6, CORAL)
	_bed(p, Vector2(45.2, -1038.5), 4.5, GOLD)
	# Branch off the promenade for the family cove. The pier itself remains through-access.
	var cove := PackedVector2Array([Vector2(-30, -1064.7), Vector2(-34, -1071),
		Vector2(-46, -1078), Vector2(-46, -1088), Vector2(-45, -1099.7)])
	_pier_ribbon(p, cove, 3.65, 0.20, 0.19)
	_tide_pool_garden(p, Vector2(-31.8, -1088.0))
	return [link, cove]


static func _pier_ribbon(p: Pieces, route: PackedVector2Array, width: float,
		start_height: float, end_height: float, pier_landing := false) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(1, route.size()):
		var count := ceili(route[i - 1].distance_to(route[i]) / 0.58)
		for j in count:
			points.append(route[i - 1].lerp(route[i], j / float(count)))
	points.append(route[-1])

	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fascia := SurfaceTool.new()
	fascia.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	var previous_left := Vector3.ZERO
	var previous_right := Vector3.ZERO
	var previous_width := width
	var meters := 0.0
	var pier_top := Terrain.height_at(-60.0, -1053.0) + 0.22
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var taper := 0.0
		if pier_landing and points[i].x <= -57.0:
			taper = smoothstep(0.0, 1.0, inverse_lerp(-1049.1, -1053.0, points[i].y))
		var span := lerpf(width, 15.8, taper)
		var cross := Vector2(-tangent.y, tangent.x) * (span * 0.5)
		var lift := lerpf(start_height, 0.29, smoothstep(0.0, 7.0, i))
		lift = lerpf(lift, end_height, 1.0 - smoothstep(0.0, 7.0, points.size() - 1 - i))
		var left := _ground(points[i] - cross) + Vector3.UP * lift
		var right := _ground(points[i] + cross) + Vector3.UP * lift
		left.y = lerpf(left.y, pier_top, taper)
		right.y = lerpf(right.y, pier_top, taper)
		if pier_landing:
			left_edge.append(Vector2(left.x, left.z))
			right_edge.append(Vector2(right.x, right.z))
		if i > 0:
			var segment := points[i - 1].distance_to(points[i])
			_deck_panel(deck, previous_left, previous_right, left, right,
				previous_width, span, meters, meters + segment)
			meters += segment
			for edge: Array in [[previous_left, left], [previous_right, right]]:
				Fabric.quad(fascia, edge[0], edge[1], edge[1] + Vector3.DOWN * 0.26,
					edge[0] + Vector3.DOWN * 0.26, WOOD.darkened(0.18))
			faces.append_array(PackedVector3Array([previous_left, previous_right, right,
				previous_left, right, left]))
		previous_left = left
		previous_right = right
		previous_width = span
	Fabric.mesh(p, fascia)
	_joined_deck(p, deck, faces)
	right_edge.reverse()
	left_edge.append_array(right_edge)
	return left_edge


static func _deck_panel(surface: SurfaceTool, left: Vector3, right: Vector3,
		far_left: Vector3, far_right: Vector3, width: float, far_width: float, start: float, finish: float) -> void:
	var vertices := [left, right, far_right, left, far_right, far_left]
	var uv := [Vector2(-width * 0.5, start), Vector2(width * 0.5, start), Vector2(far_width * 0.5, finish),
		Vector2(-width * 0.5, start), Vector2(far_width * 0.5, finish), Vector2(-far_width * 0.5, finish)]
	var order := [0, 1, 2, 3, 4, 5]
	if (far_right - left).cross(right - left).y < 0:
		order = [0, 2, 1, 3, 5, 4]
	for index: int in order:
		surface.set_normal(Vector3.UP)
		surface.set_uv(uv[index])
		surface.add_vertex(vertices[index])


static func _joined_deck(p: Pieces, deck: SurfaceTool, faces: PackedVector3Array) -> void:
	var texture := ShaderMaterial.new()
	texture.shader = Boardwalk
	texture.set_shader_parameter("grain_map", Surfaces.DOCK_WOOD)
	texture.set_shader_parameter("grain_normal", Surfaces.DOCK_WOOD_NORMAL)
	deck.set_material(texture)
	deck.generate_tangents()
	var node := MeshInstance3D.new()
	node.mesh = deck.commit()
	p.group.add_child(node)
	var deck_collision := ConcavePolygonShape3D.new()
	deck_collision.backface_collision = true
	deck_collision.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = deck_collision
	p.colliders.add_child(collider)


static func _pier_threshold(p: Pieces, pier_outline: PackedVector2Array) -> void:
	const X := -60.0
	var old_top := Terrain.height_at(X, -1053.0) + 0.222
	_court_paving(p, Vector2(X, -1050.7), 19.4, 9.9, Color("#c6b59b"), 0.167, 0.54, pier_outline)
	for x: float in [-6.0, -3.2, 3.2, 6.0]:
		p.box(Vector3(X + x, old_top - 0.37, -1052.8), Vector3(1.05, 0.55, 1.45), WOOD, true)
	var back := Vector3(-49, Terrain.height_at(-49, -1050) + 0.08 + 2.94 * 1.26, -1050.03)
	p.box(back, Vector3(1.76, 0.67, 0.043), TEAL)
	p.sign("PALOMA PIER", back + Vector3(0, 0.095, 0.032), 35, 0, 0.0065)
	p.sign("MARKET  /  CITY", back + Vector3(0, -0.13, 0.032), 25, 0, 0.0048)


static func _tide_pool_garden(p: Pieces, point: Vector2) -> void:
	var at := _ground(point)
	_court_paving(p, point + Vector2(-1, 0), 24.0, 23.0, Color("#c0ae85"), 0.18, 0.55)
	var basins := SurfaceTool.new()
	basins.begin(Mesh.PRIMITIVE_TRIANGLES)
	for detail: Vector3 in [Vector3(-3.9, 0.0, -4.5), Vector3(4.6, 0.0, 2.7), Vector3(-2.2, 0.0, 5.5)]:
		var base := _ground(point + Vector2(detail.x, detail.z))
		_pool_basin(basins, base, detail.x * 0.9, 1.0 if detail.z < 0.0 else 0.81)
		for n in 7:
			var angle := n * TAU / 7.0 + detail.x * 0.33
			var rock := base + Vector3(cos(angle) * 1.52, 0.40, sin(angle) * 1.51)
			p.drum(rock, 0.54 + (n % 3) * 0.21, 0.15 + (n % 2) * 0.13,
				[Color("#937c63"), Color("#dbc8a7"), Color("#9b9f84")][n % 3], n % 2 == 0)
		for n in 4:
			var angle := n * TAU / 4.0
			var spot := base + Vector3(cos(angle) * 2.04, 0.51, sin(angle) * 2.03)
			p.drum(spot, 0.49, 0.27, Color("#b9a789"))
		for n in 5:
			var angle := n * TAU / 5.0
			var seastar := base + Vector3(0.42, 0.399, -0.31)
			p.beam(seastar, seastar + Vector3(cos(angle) * 0.22, 0, sin(angle) * 0.22),
				0.070, CORAL)
	Fabric.mesh(p, basins, 0.68)
	for z: float in [-8.7, 8.7]:
		_bed(p, point + Vector2(4, z), 7.6, GOLD)
		for i in 8:
			var grass := point + Vector2(i * 1.4 - 5.9, z * 1.22 + sin(i) * 0.93)
			_saltgrass(p, _ground(grass), i * 2.61)
	var seat := at + Vector3(0, 0.21, -9.1)
	p.box(seat + Vector3.UP * 0.35, Vector3(5.5, 0.28, 0.78), WOOD, true)
	for x: float in [-2.26, 2.26]:
		p.box(seat + Vector3(x, 0.08, 0), Vector3(0.19, 0.41, 0.63), INK)
	var sign := _ground(point + Vector2(-9.2, -2.0))
	p.box(sign + Vector3(0, 0.84, 0), Vector3(2.65, 1.01, 0.19), TEAL, true)
	p.sign("TIDE POOL GARDEN", sign + Vector3(0, 1.06, 0.112), 35, 0, 0.0071)
	p.sign("SPOT THE SEA STARS", sign + Vector3(0, 0.73, 0.112), 27, 0, 0.0058)
	var awning := SurfaceTool.new()
	awning.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector2(-6.3, -7.3), Vector2(6.1, -7.6), Vector2(0.5, 0.0)]
	var tips: Array[Vector3] = []
	for i in corners.size():
		var foot := _ground(point + Vector2(corners[i]))
		var height := [3.7, 3.4, 3.2][i] as float
		p.box(foot + Vector3.UP * (height / 2.0), Vector3(0.16, height, 0.16), TEAL, true)
		p.drum(foot + Vector3.UP * (height + 0.012), 0.25, 0.10, GOLD)
		tips.append(foot + Vector3.UP * height)
	var sag := (tips[0] + tips[1] + tips[2]) / 3.0 - Vector3.UP * 0.35
	for i in tips.size():
		var side := (tips[i] + tips[(i + 1) % tips.size()]) * 0.5 - Vector3.UP * 0.21
		Fabric.triangle(awning, tips[i], side, sag, Color("#deac5e"))
		Fabric.triangle(awning, side, tips[(i + 1) % tips.size()], sag, Color("#efd192"))
	Fabric.mesh(p, awning)
	for i in 7:
		var spot := point + Vector2(7.7 - 2.1 * sin(i * 0.65), -6.0 + i * 1.3)
		var step := _ground(spot)
		var rise := 0.21 + sin(i * PI / 6.0) * 0.24
		p.box(step + Vector3.UP * (rise * 0.5), Vector3(0.86, rise, 0.86),
			[STONE, CORAL, TEAL][i % 3], true, Vector3(sin(i * 0.31), 0, 1))


static func _pool_basin(mesh: SurfaceTool, at: Vector3, phase: float, aspect: float) -> void:
	var edges := PackedVector3Array()
	var inner := PackedVector3Array()
	for i in 16:
		var angle := i * TAU / 16.0
		var span := 2.03 + 0.22 * sin(angle * 3.0 + phase) + 0.19 * cos(angle * 5.0 + phase)
		var vector := Vector3(cos(angle) * span, 0.0, sin(angle) * span * aspect)
		edges.append(at + vector + Vector3.UP * (0.405 + 0.025 * sin(angle * 4.0 + phase)))
		inner.append(at + vector * (0.82 + 0.03 * sin(angle * 3.0)) + Vector3.UP * 0.361)
	for i in edges.size():
		var j := (i + 1) % edges.size()
		var a := edges[i]
		var b := edges[j]
		Fabric.quad(mesh, a, b, b - Vector3.UP * 0.29, a - Vector3.UP * 0.29, Color("#a79374"))
		Fabric.quad(mesh, a, b, inner[j], inner[i],
			Color("#cbbb9d").lerp(Color("#9a9077"), (i % 4) * 0.19))
		var calm := Color("#4b9d96").lerp(Color("#72ada3"), (i % 5) * 0.1)
		Fabric.triangle(mesh, inner[i], inner[j], at + Vector3(0.15, 0.361, -0.10), calm)
		if i % 3 == 0:
			var shore := inner[i].lerp(at + Vector3.UP * 0.38, 0.21)
			Fabric.triangle(mesh, shore + Vector3(0.23, 0.008, 0), shore + Vector3(0.05, 0.008, -0.09),
				shore + Vector3(-0.15, 0.008, 0.18), Color("#e0c393"))


static func _festoon(p: Pieces, a: Vector3, b: Vector3) -> void:
	var last := a
	for index in range(1, 13):
		var t := index / 12.0
		var spot := a.lerp(b, t) - Vector3.UP * (sin(t * PI) * 0.63)
		p.beam(last, spot, 0.024, INK)
		p.drum(spot - Vector3.UP * 0.07, 0.105, 0.13, GOLD)
		last = spot


static func _egret_boardwalk(p: Pieces) -> PackedVector2Array:
	var line: Array[Vector2] = []
	for x in range(418, 511, 4):
		line.append(_foreshore(x, 79.0 + sin((x - 418) / 92.0 * PI) * 8.0))
	for i in range(1, line.size()):
		_path(p, line[i - 1], line[i], 4.65, WOOD.lightened(0.17))
		if i % 4 != 2:
			continue
		var point := line[i] + Vector2(0, -4.1)
		var base := _ground(point)
		_bed(p, point, 4.1, [CORAL, GOLD][floori(i / 4.0) % 2])
		p.box(base + Vector3(0, 0.49, 1.12), Vector3(3.88, 0.18, 0.56), STONE, true)
		var lantern := _ground(line[i] + Vector2(0, 2.9))
		p.drum(lantern + Vector3.UP * 0.42, 0.19, 0.84, INK)
		p.drum(lantern + Vector3.UP * 0.88, 0.20, 0.14, GOLD)
	for x in [447.0, 475.0]:
		var point := _foreshore(x, 70.0)
		var base := _ground(point)
		_umbrella(p, base, GOLD if x < 450 else CORAL)
		for side in [-1, 1]:
			p.box(base + Vector3(side * 1.45, 0.23, -0.75), Vector3(0.39, 0.46, 0.44), TEAL)
	return PackedVector2Array(line)


static func _egret_park(p: Pieces) -> Array:
	var boardwalk := _foreshore(455, 79.0 + sin((455.0 - 418.0) / 92.0 * PI) * 8.0)
	_path(p, Vector2(455, -1140), boardwalk, 4.65, WOOD.lightened(0.19), 0.315)
	_deck_joints(p, Vector2(455, -1140), boardwalk, 4.65, 0.318)
	_court_paving(p, Vector2(471, -1188), 34, 28, Color("#cfba94"), 0.18)
	_court_paving(p, Vector2(438.2, -1189), 24, 21, Color("#c7b694"), 0.21)
	_court_paving(p, Vector2(479, -1170), 42, 18, Color("#bca983"), 0.19)
	_egret_pavilion(p, Vector2(471.5, -1188.5))
	_egret_sport(p, Vector2(492, -1169.5))
	_shade(p, Vector2(438, -1187), TEAL)
	for spot: Vector2 in [Vector2(461.3, -1200), Vector2(470.2, -1200), Vector2(479.4, -1199.8),
			Vector2(439, -1196.6), Vector2(444.3, -1193.2)]:
		_cafe_table(p, spot, [TEAL, CORAL, GOLD][posmod(int(spot.x), 3)])
	for x: float in [432, 441, 468, 480, 503]:
		var point := Vector2(x, -1152 - sin(x * 0.73) * 2.2)
		for i in 7:
			var cone := point + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.53
			_saltgrass(p, _ground(cone), cone.x * 2.7)
	for pair: Vector2 in [Vector2(430, -1196.8), Vector2(434, -1179), Vector2(443.6, -1178),
			Vector2(461.0, -1177.5), Vector2(470, -1177.5), Vector2(499, -1195.5)]:
		_bed(p, pair, 5.2, GOLD if int(pair.x) % 2 == 0 else CORAL)
	for z: float in [-1197, -1178, -1159]:
		for x: float in [452.1, 458.0]:
			var foot := _ground(Vector2(x, z))
			p.drum(foot + Vector3.UP * 0.45, 0.21, 0.90, INK)
			p.drum(foot + Vector3.UP * 0.86, 0.23, 0.14, GOLD)
	var sign := _ground(Vector2(449.4, -1151.3))
	p.box(sign + Vector3.UP * 0.92, Vector3(3.2, 1.84, 0.22), TEAL, true)
	p.sign("EGRET BEACH PARK", sign + Vector3(0, 1.28, 0.122), 41, 0, 0.008)
	p.sign("PADDLE COURT  ·  BEACH CAFE", sign + Vector3(0, 0.77, 0.122), 27, 0, 0.0057)
	var water := _foreshore(455, 28.0)
	_path(p, boardwalk, water, 2.65, WOOD.lightened(0.13), 0.300)
	_deck_joints(p, boardwalk, water, 2.65, 0.303)
	return [
		PackedVector2Array([Vector2(455, -1141), Vector2(455, -1173), boardwalk, water]),
		PackedVector2Array([Vector2(455, -1199), Vector2(458.5, -1197.5), Vector2(475.0, -1197.2),
			Vector2(484.0, -1197), Vector2(492.0, -1181.3), Vector2(482.0, -1180.9), Vector2(456.6, -1175)]),
	]


static func _deck_joints(p: Pieces, from: Vector2, to: Vector2, width: float, lift: float) -> void:
	var length := from.distance_to(to)
	var heading := (to - from).normalized()
	for i in range(1, floori(length / 1.1)):
		var center := _ground(from + heading * (i * 1.1))
		var tint := WOOD.darkened(0.14) if i % 4 == 0 else WOOD.lightened(0.075)
		p.box(center + Vector3.UP * lift, Vector3(width - 0.08, 0.012, 0.026), tint,
			false, Vector3(heading.x, 0, heading.y))


static func _egret_pavilion(p: Pieces, point: Vector2) -> void:
	var at := Vector3(point.x, _level(point, 19.0, 10.0), point.y)
	var cedar := Color("#a8784e")
	var cream := Color("#efe3ca")
	p.box(at - Vector3.UP * 0.36, Vector3(19, 0.72, 10), cream, true)
	for i in 3:
		p.box(at + Vector3(0, -0.07 - i * 0.13, -5.15 - i * 0.32),
			Vector3(14.1, 0.15, 0.36), cream.darkened(i * 0.05), true)
	var low := _ground(point + Vector2(-14, 0)) + Vector3.UP * 0.13
	var high := at + Vector3(-9.45, 0, 0)
	p.box((low + high) * 0.5 - Vector3.UP * 0.12,
		Vector3(2.45, 0.24, low.distance_to(high) + 0.14), cream, true, high - low)
	for x: float in [-8.9, -3.2, 3.2, 8.9]:
		for z: float in [-4.6, 4.6]:
			p.box(at + Vector3(x, 2.07, z), Vector3(0.29, 4.14, 0.29), cedar, true)
			p.beam(at + Vector3(x, 3.22, z), at + Vector3(x, 4.08, z * 0.76), 0.12, INK)
	for z: float in [-4.62, 4.62]:
		p.box(at + Vector3(0, 4.04, z), Vector3(19.2, 0.24, 0.25), INK)
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		var x := i * 0.62 - 9.92
		for side: float in [-1, 1]:
			var a := at + Vector3(x, 5.66, 0)
			var b := a + Vector3.RIGHT * 0.62
			var lower := Vector3(0, -1.60, side * 5.67)
			Fabric.quad(roof, a, b, b + lower, a + lower, [TEAL, Color("#388b8c"), Color("#478f8b")][i % 3])
			p.beam(a + Vector3.UP * 0.036, a + lower + Vector3.UP * 0.036, 0.043, INK)
	Fabric.mesh(p, roof)
	var sign := at + Vector3(0, 4.30, -5.04)
	p.box(sign, Vector3(8.7, 0.86, 0.13), Color("#215956"))
	p.sign("EGRET  BEACH CAFE", sign + Vector3.FORWARD * 0.088, 58, PI, 0.0105)
	for x: float in [-5.9, 5.9]:
		Fabric.awning(p, at + Vector3(x, 3.67, -4.58), Vector3.FORWARD,
			5.1, 1.26, 0.26, [CORAL, cream], 12)
		var counter := at + Vector3(x, 0, -2.8)
		_vendor_counter(p, counter, Vector3.FORWARD, 4.6, 3 if x > 0 else 1)
		for shelf: float in [1.32, 1.94]:
			p.box(at + Vector3(x, shelf, 2.32), Vector3(4.0, 0.10, 0.51), cedar)
			for i in 8:
				p.drum(at + Vector3(x + i * 0.46 - 1.62, shelf + 0.22, 2.24), 0.27, 0.36,
					[cream, CORAL, TEAL, GOLD][i % 4])
		var menu := at + Vector3(x, 2.78, 2.27)
		p.box(menu, Vector3(4.5, 0.81, 0.16), INK)
		p.sign("COFFEE   ·   CITRUS   ·   PASTRIES", menu + Vector3.FORWARD * 0.09, 37, PI, 0.0068)
		p.box(at + Vector3(x, 1.59, 2.63), Vector3(4.6, 3.12, 0.19), cream, true)
		for i in 12:
			p.box(at + Vector3(x + i * 0.39 - 2.13, 1.59, 2.77), Vector3(0.13, 3.10, 0.10), cedar)


static func _egret_sport(p: Pieces, point: Vector2) -> void:
	var y := _level(point, 23.0, 12.0)
	var at := Vector3(point.x, y, point.y)
	p.box(at - Vector3.UP * 0.32, Vector3(23, 0.64, 12.4), Color("#587c70"), true)
	p.box(at + Vector3.UP * 0.009, Vector3(16, 0.021, 7.6), Color("#368681"))
	for x: float in [-9.1, -3.2, 0, 3.2, 9.1]:
		p.box(at + Vector3(x, 0.024, 0), Vector3(0.07, 0.025, 8.4), STONE)
	for z: float in [-4.23, 4.23]:
		p.box(at + Vector3(0, 0.024, z), Vector3(18.23, 0.025, 0.075), STONE)
	for z: float in [-4.66, 4.66]:
		p.drum(at + Vector3(0, 0.52, z), 0.16, 1.04, INK)
	for i in 32:
		p.box(at + Vector3(0, 0.54, -4.54 + i * 0.29), Vector3(0.025, 0.74, 0.031), INK)
	for y_line: float in [0.19, 0.34, 0.49, 0.64, 0.79]:
		p.box(at + Vector3(0, y_line, 0), Vector3(0.027, 0.027, 9.3), INK)
	p.box(at + Vector3(0, 0.92, 0), Vector3(0.03, 0.067, 9.3), STONE)
	for x: float in [-6.5, 6.5]:
		var seat := _ground(point + Vector2(x, -7.0))
		p.box(seat + Vector3.UP * 0.44, Vector3(4.2, 0.19, 0.62), WOOD, true)
		for side in [-1, 1]:
			p.box(seat + Vector3(side * 1.52, 0.21, 0), Vector3(0.16, 0.42, 0.50), INK)


static func _quay_walk(p: Pieces, floor_y: float) -> void:
	var deck := Vector3(1551, floor_y, -881.3)
	var amber := Color("#d99f55")
	# A marked footway along the yard edge stays outside the freight bays.
	var walkway := Surfaces.surface(Color("#737f7b"), Surfaces.QUAY_CONCRETE, Surfaces.QUAY_CONCRETE_NORMAL, 0.61, 0.48, 0.77)
	_quay_surface(p, deck + Vector3.UP * 0.045, Vector2(72, 3.2), walkway, true)
	_quay_surface(p, Vector3(1516.5, floor_y + 0.044, -855.65), Vector2(3.2, 51.3), walkway, true)
	_quay_surface(p, Vector3(1543.25, floor_y + 0.045, -830), Vector2(56.7, 3.2), walkway, true)
	for x in [1514.9, 1518.1]:
		p.box(Vector3(x, floor_y + 0.055, -855.65), Vector3(0.10, 0.024, 48.1), STONE)
	for z in [-831.6, -828.4]:
		p.box(Vector3(1544.9, floor_y + 0.055, z), Vector3(53.5, 0.024, 0.10), STONE)
	for z in [-842.0, -855.0, -867.0]:
		var rail := Vector3(1520.6, floor_y, z)
		for offset in [-1.4, 1.4]:
			p.box(rail + Vector3(0, 0.54, offset), Vector3(0.14, 1.08, 0.14), INK, true)
		for lift in [0.41, 0.97]:
			p.box(rail + Vector3.UP * lift, Vector3(0.09, 0.11, 3.12), amber)
	for z in [-1.6, 1.6]:
		p.box(deck + Vector3(0, 0.055, z), Vector3(72.0, 0.024, 0.10), STONE)
	for i in range(14):
		var x := -34.0 + i * 5.2
		p.box(deck + Vector3(x, 0.06, 0), Vector3(2.5, 0.025, 0.105), STONE)
		p.drum(deck + Vector3(x, 0.39, -2.05), 0.23, 0.78, INK)
		p.drum(deck + Vector3(x, 0.64, -2.05), 0.24, 0.18, amber)
	for x in [-20.0, 1.0, 19.0]:
		var base := deck + Vector3(x, 0, -4.0)
		p.box(base + Vector3.UP * 0.42, Vector3(3.8, 0.84, 0.93), TEAL, true)
		p.box(base + Vector3.UP * 0.84, Vector3(4.0, 0.13, 1.07), WOOD)
		for stripe in range(7):
			p.box(base + Vector3((stripe - 3) * 0.48, 0.39, 0.47), Vector3(0.19, 0.28, 0.03), amber)
	var sign := deck + Vector3(-28, 0, -3.2)
	for x in [-2.9, 2.9]:
		p.box(sign + Vector3(x, 1.26, 0), Vector3(0.16, 2.52, 0.16), INK, true)
	p.box(sign + Vector3.UP * 2.06, Vector3(6.6, 1.24, 0.18), INK)
	p.box(sign + Vector3(0, 1.47, 0.096), Vector3(6.56, 0.09, 0.04), amber)
	p.sign("EAST BASIN QUAY", sign + Vector3(0, 2.18, 0.12), 51, 0, 0.0105)
	p.sign("PUBLIC WALK   ·   BERTHS 1—3", sign + Vector3(0, 1.80, 0.12), 32, 0, 0.0065)
	for z: float in [-885.7, -882.7]:
		p.box(Vector3(1617, floor_y + 0.055, z), Vector3(62, 0.025, 0.10), STONE)
	_quay_surface(p, Vector3(1617, floor_y + 0.045, -884.2), Vector2(62, 3.0), walkway, true)
	_quay_surface(p, Vector3(1587.5, floor_y + 0.044, -882.47), Vector2(3.0, 5.38), walkway, true)
	_quay_apron(p, floor_y)
	for index in 11:
		var x := 1589.0 + index * 5.5
		p.box(Vector3(x, floor_y + 0.052, -884.2), Vector3(2.40, 0.022, 0.10), STONE)
		p.drum(Vector3(x, floor_y + 0.42, -882.22), 0.22, 0.84, INK)
		p.drum(Vector3(x, floor_y + 0.68, -882.22), 0.23, 0.15, GOLD)
		if index % 2 == 0:
			p.box(Vector3(x, floor_y + 0.051, -884.2), Vector3(0.055, 0.014, 2.77), Color("#4c5550"))
	_quay_dispatch(p, floor_y)
	_quay_work_row(p, floor_y, walkway)


static func _quay_apron(p: Pieces, floor_y: float) -> void:
	var concrete := Surfaces.surface(Color("#a59e8b"), Surfaces.QUAY_CONCRETE,
		Surfaces.QUAY_CONCRETE_NORMAL, 0.64, 0.42, 0.66)
	concrete.set_shader_parameter("concrete_walk", true)
	_quay_surface(p, Vector3(1619.0, floor_y + 0.026, -880.26), Vector2(60.4, 4.86), concrete)
	var drain := Color("#55534c")
	var steel := Color("#817e6e")
	for i in 12:
		var x := 1590.8 + i * 5.15
		p.box(Vector3(x, floor_y + 0.031, -881.28), Vector3(4.78, 0.013, 0.07), drain)
		p.box(Vector3(x + 2.0, floor_y + 0.033, -881.79), Vector3(0.03, 0.017, 1.7), drain)
		if i % 3 == 2:
			p.box(Vector3(x, floor_y + 0.033, -881.28), Vector3(0.80, 0.015, 0.45), drain)
			for rung in range(-4, 5):
				p.box(Vector3(x + rung * 0.077, floor_y + 0.046, -881.28), Vector3(0.036, 0.013, 0.35), steel)
	for corner: float in [1598.0, 1615.0, 1634.5]:
		p.box(Vector3(corner, floor_y + 0.049, -879.68), Vector3(2.32, 0.018, 0.080), GOLD)
		for i in 5:
			p.box(Vector3(corner - 0.9 + i * 0.42, floor_y + 0.051, -880.02),
				Vector3(0.09, 0.018, 0.68), GOLD, false, Vector3(0.63, 0, 1.0))


static func _quay_surface(p: Pieces, at: Vector3, size: Vector2, material: Material, solid := false) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	mesh.material = material
	var pavement := MeshInstance3D.new()
	pavement.mesh = mesh
	pavement.position = at
	pavement.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.group.add_child(pavement)
	if solid:
		pavement.create_trimesh_collision()


static func _quay_work_row(p: Pieces, floor_y: float, walkway: Material) -> void:
	var extension := Vector3(1664.75, floor_y, -884.55)
	_quay_surface(p, extension + Vector3.UP * 0.046, Vector2(34.5, 3.1), walkway, true)
	for z: float in [-1.56, 1.56]:
		p.box(extension + Vector3(0, 0.055, z), Vector3(34.5, 0.021, 0.083), STONE)
	for index in 6:
		p.box(extension + Vector3(-15.9 + index * 6.05, 0.057, 0), Vector3(2.42, 0.017, 0.10), STONE)
		for side: float in [-1, 1]:
			if side < 0.0 or index in [0, 3, 5]:
				p.drum(extension + Vector3(-15.9 + index * 6.05, 0.38, side * 1.92), 0.20, 0.76, INK)
				p.drum(extension + Vector3(-15.9 + index * 6.05, 0.64, side * 1.92), 0.211, 0.13, GOLD)
	var toward := extension + Vector3(16.55, 0, -2.72)
	p.box(toward + Vector3.UP * 1.19, Vector3(0.13, 2.4, 0.13), INK, true)
	p.box(toward + Vector3.UP * 1.88, Vector3(0.10, 0.61, 2.19), TEAL)
	p.sign("SERVICE SHED", toward + Vector3(-0.066, 1.99, 0), 35, -PI * 0.5, 0.0065)
	p.sign("BERTH  03", toward + Vector3(-0.066, 1.73, 0), 27, -PI * 0.5, 0.0058)
	var surface := Surfaces.surface(Color("#a19781"), Surfaces.ASPHALT, Surfaces.ASPHALT_NORMAL, 0.71, 0.33, 0.61)
	for index in 3:
		var stop := Vector3([1618.4, 1632.4, 1646.1][index], floor_y, -878.8)
		_quay_surface(p, stop + Vector3.UP * 0.047, Vector2(7.5, 4.65), surface, true)
		p.box(stop + Vector3(0, 0.058, -2.20), Vector3(7.4, 0.022, 0.075), GOLD)
		for side: float in [-1, 1]:
			p.box(stop + Vector3(side * 3.72, 0.061, 0), Vector3(0.095, 0.022, 4.45), GOLD)
		for stripe in 6:
			p.box(stop + Vector3(-1.7 + stripe * 0.63, 0.061, -1.99),
				Vector3(0.28, 0.022, 0.32), GOLD, false, Vector3(0.5, 0, 1))
		match index:
			0:
				_rigging_rack(p, stop + Vector3(-0.85, 0, 0.22))
				_cargo_crate(p, stop + Vector3(2.09, 0, 0.91), true)
			1:
				_rope_cart(p, stop + Vector3(-0.78, 0, 0.12))
				_cargo_crate(p, stop + Vector3(1.82, 0, 0.64), false)
			_:
				_rigging_rack(p, stop + Vector3(-0.47, 0, 0.67))
				for n in 3:
					p.drum(stop + Vector3(1.38 + n * 0.55, 0.43, 0.35), 0.48, 0.86, TEAL)
		var tag := stop + Vector3(-2.87, 0, -1.22)
		var facing := Vector3(-0.74, 0, -0.67).normalized()
		p.box(tag + Vector3.UP * 0.76, Vector3(0.11, 1.52, 0.11), INK)
		p.box(tag + Vector3.UP * 1.68, Vector3(1.77, 0.35, 0.08), INK, false, facing)
		p.sign(["SLINGS", "MOORING", "TOOLS"][index], tag + Vector3.UP * 1.69 + facing * 0.056,
			34, atan2(facing.x, facing.z), 0.0062)


static func _rigging_rack(p: Pieces, at: Vector3) -> void:
	p.box(at + Vector3.UP * 0.92, Vector3(3.2, 0.12, 0.86), WOOD, true)
	for x: float in [-1.44, 1.44]:
		for z: float in [-0.36, 0.36]:
			p.box(at + Vector3(x, 0.92, z), Vector3(0.10, 1.84, 0.10), INK)
	p.box(at + Vector3(0, 1.72, 0.32), Vector3(3.2, 0.10, 0.10), INK)
	for i in 5:
		var hook := at + Vector3(-1.10 + i * 0.56, 1.56, 0.22)
		p.beam(hook + Vector3.UP * 0.13, hook + Vector3.FORWARD * 0.15, 0.035, INK)
		for segment in 9:
			var a := segment * TAU / 9.0
			var b := (segment + 1.0) * TAU / 9.0
			p.beam(hook + Vector3(cos(a) * 0.12, sin(a) * 0.168 - 0.20, -0.14),
				hook + Vector3(cos(b) * 0.12, sin(b) * 0.168 - 0.20, -0.14), 0.040,
				[TEAL, GOLD, CORAL][i % 3])
		p.box(at + Vector3(-1.08 + i * 0.53, 1.03, -0.19), Vector3(0.37, 0.10, 0.41),
			TEAL if i % 2 == 0 else INK)


static func _rope_cart(p: Pieces, at: Vector3) -> void:
	p.box(at + Vector3.UP * 0.28, Vector3(2.32, 0.16, 1.37), TEAL, true)
	for x: float in [-0.86, 0.91]:
		for z: float in [-0.62, 0.62]:
			_wheel(p, at + Vector3(x, 0.165, z), 0.32, 0.13, signf(z))
	for z: float in [-0.55, 0.55]:
		p.beam(at + Vector3(-1.06, 0.29, z), at + Vector3(-1.29, 1.08, z), 0.043, INK)
	p.beam(at + Vector3(-1.30, 1.08, -0.55), at + Vector3(-1.30, 1.08, 0.55), 0.047, INK)
	for x: float in [-0.53, 0.48]:
		p.drum(at + Vector3(x, 0.62, 0.02), 0.65, 0.54, WOOD)
		for wrap in 7:
			p.drum(at + Vector3(x, 0.47 + wrap * 0.056, 0.02), 0.67, 0.029, Color("#c7b782"))
		p.drum(at + Vector3(x, 0.90, 0.02), 0.70, 0.085, INK)


static func _quay_dispatch(p: Pieces, floor_y: float) -> void:
	var office := Vector3(1601.8, floor_y, -889.8)
	var zinc := Color("#9aaba1")
	var charcoal := Color("#324c51")
	var orange := Color("#c4834b")
	var pad := Surfaces.surface(Color("#a5aa9d"), Surfaces.QUAY_CONCRETE, Surfaces.QUAY_CONCRETE_NORMAL, 0.62, 0.43, 0.68)
	_quay_surface(p, office + Vector3(0, 0.05, 0.20), Vector2(11.5, 6.7), pad)
	p.box(office + Vector3.UP * 1.16, Vector3(5.85, 2.34, 3.75), zinc, true)
	for z: float in [-1.89, 1.89]:
		for x: float in [-2.82, 2.82]:
			p.box(office + Vector3(x, 1.18, z), Vector3(0.17, 2.36, 0.17), charcoal)
	p.box(office + Vector3.UP * 2.43, Vector3(6.48, 0.29, 4.12), charcoal)
	p.box(office + Vector3(-0.2, 1.61, 1.893), Vector3(4.23, 0.88, 0.046), INK)
	for x: float in [-1.79, -0.75, 0.29, 1.33]:
		p.box(office + Vector3(x, 1.61, 1.931), Vector3(0.93, 0.73, 0.047), GLASS)
		p.box(office + Vector3(x, 1.97, 1.960), Vector3(0.93, 0.025, 0.03), STONE)
	p.box(office + Vector3(-0.2, 1.123, 2.03), Vector3(4.39, 0.12, 0.42), WOOD)
	p.box(office + Vector3(-2.952, 1.58, 0), Vector3(0.04, 0.89, 2.64), INK)
	for z: float in [-0.86, 0, 0.86]:
		p.box(office + Vector3(-2.98, 1.58, z), Vector3(0.054, 0.73, 0.76), GLASS)
	p.box(office + Vector3(0, 2.46, 2.084), Vector3(4.76, 0.29, 0.05), TEAL)
	p.sign("QUAY DISPATCH   /   GATE 03", office + Vector3(0, 2.474, 2.12), 42, 0, 0.0072)
	p.box(office + Vector3(-3.248, 2.44, 0), Vector3(0.061, 0.25, 3.19), TEAL)
	p.sign("QUAY DISPATCH", office + Vector3(-3.293, 2.44, 0), 40, -PI * 0.5, 0.0068)
	for x: float in [-4.6, 4.6]:
		p.drum(office + Vector3(x, 0.45, 2.40), 0.21, 0.9, charcoal)
		p.drum(office + Vector3(x, 0.75, 2.40), 0.225, 0.15, GOLD)
	p.box(office + Vector3(-3.50, 0.49, 1.54), Vector3(0.53, 0.97, 0.35), orange, true)
	p.box(office + Vector3(-3.50, 0.84, 1.73), Vector3(0.32, 0.16, 0.049), INK)

	var crew := Vector3(1631.2, floor_y, -890.7)
	_quay_surface(p, crew + Vector3.UP * 0.048, Vector2(15.8, 7.3), pad)
	for x: float in [-6.4, 6.4]:
		for z: float in [-2.25, 2.25]:
			p.box(crew + Vector3(x, 1.50, z), Vector3(0.22, 3.0, 0.22), charcoal, true)
			p.beam(crew + Vector3(x, 2.21, z), crew + Vector3(x, 2.96, z * 0.55), 0.10, TEAL)
	for i in 32:
		p.box(crew + Vector3(i * 0.42 - 6.51, 3.02, 0), Vector3(0.42, 0.13 + (i % 2) * 0.04, 5.5),
			TEAL.lightened((i % 4) * 0.041))
	p.box(crew + Vector3(0, 2.78, 2.51), Vector3(5.7, 0.43, 0.16), charcoal)
	p.sign("CREW CHANGE   ·   BERTHS 2–3", crew + Vector3(0, 2.77, 2.602), 40, 0, 0.0093)
	p.box(crew + Vector3(0, 2.15, -2.04), Vector3(10.2, 1.36, 0.12), GLASS)
	for x: float in [-3.35, 3.35]:
		var bench := crew + Vector3(x, 0, -0.99)
		p.box(bench + Vector3.UP * 0.46, Vector3(3.45, 0.18, 0.60), WOOD, true)
		for n in 4:
			p.box(bench + Vector3(0, 0.58 + n * 0.095, -0.29), Vector3(3.45, 0.07, 0.085), WOOD)
		for leg: float in [-1.38, 1.38]:
			p.box(bench + Vector3(leg, 0.31, 0.0), Vector3(0.13, 0.63, 0.51), charcoal)
	var rack := crew + Vector3(5.10, 0.0, -1.02)
	for i in 3:
		p.box(rack + Vector3(i * 0.49, 0.73, 0), Vector3(0.47, 1.46, 0.51), charcoal, true)
		p.box(rack + Vector3(i * 0.49, 0.75, 0.26), Vector3(0.40, 1.36, 0.036), zinc)
		p.box(rack + Vector3(i * 0.49 + 0.10, 0.87, 0.293), Vector3(0.04, 0.135, 0.035), INK)
	var gate := Vector3(1597.6, floor_y, -879.9)
	for offset: float in [-2.57, 2.57]:
		p.box(gate + Vector3(offset, 1.45, 0), Vector3(0.15, 2.9, 0.15), charcoal, true)
	p.box(gate + Vector3.UP * 2.90, Vector3(5.5, 0.36, 0.15), charcoal)
	p.sign("WORK VEHICLES", gate + Vector3(0, 2.90, -0.089), 38, PI, 0.008)
	for i in 9:
		p.box(gate + Vector3(-2.14 + i * 0.53, 0.051, 0.0), Vector3(0.28, 0.021, 0.56),
			orange, false, Vector3(0.35, 0, 1))


static func _service_yard(p: Pieces, floor_y: float) -> void:
	var yard := Vector3(1620, floor_y, -871)
	var amber := Color("#d49c49")
	var asphalt := Surfaces.surface(Color("#777970"), Surfaces.ASPHALT, Surfaces.ASPHALT_NORMAL, 0.65, 0.41, 0.62)
	_quay_surface(p, yard + Vector3.UP * 0.04, Vector2(48, 18), asphalt)
	for z: float in [-8.7, 8.7]:
		p.box(yard + Vector3(0, 0.047, z), Vector3(47, 0.025, 0.13), amber)
	for x: float in [-23.0, -4.1, 13.0, 23.0]:
		p.box(yard + Vector3(x, 0.048, 0), Vector3(0.13, 0.023, 17.45), amber)
	for i in 16:
		p.box(yard + Vector3(24.6, 0.049, -7.5 + i), Vector3(1.7, 0.023, 0.24), amber,
			false, Vector3(0.6, 0, 1))
	_trailer(p, yard + Vector3(-12.6, 0, 1.8))
	_forklift(p, yard + Vector3(7.2, 0, 1.8))
	_yard_tractor(p, yard + Vector3(17.5, 0, -3.1))
	for row in 4:
		for x: float in [14.2, 16.4, 18.6, 20.8]:
			p.box(yard + Vector3(x, 0.052, 6.4 + row * 0.48),
				Vector3(1.43, 0.023, 0.21), STONE)
	for row in 2:
		for i in 3:
			_cargo_crate(p, yard + Vector3(-2.2 + i * 1.59, row * 0.76, 5.1), i == 2)

	var shed := Vector3(1660, floor_y, -879)
	p.box(shed + Vector3(0, 1.57, 4.0), Vector3(20, 3.14, 0.16), Color("#83988b"), true)
	for x: float in [-9.7, -3.2, 3.2, 9.7]:
		for z: float in [-3.6, 3.8]:
			p.box(shed + Vector3(x, 1.79, z), Vector3(0.24, 3.58, 0.24), INK, true)
		p.beam(shed + Vector3(x, 2.81, -3.6), shed + Vector3(x, 3.77, -2.65), 0.155, INK)
	for i in 40:
		p.box(shed + Vector3(-9.75 + i * 0.50, 3.81, 0.0),
			Vector3(0.50, 0.15 if i % 2 == 0 else 0.22, 8.65), TEAL.lightened((i % 3) * 0.055))
	p.box(shed + Vector3(0, 3.39, -4.06), Vector3(10, 0.62, 0.13), INK)
	p.sign("EAST BASIN  /  MARINE SERVICE", shed + Vector3(0, 3.41, -4.17), 46, PI, 0.0105)
	for x: float in [-7.65, 2.2, 6.7]:
		_cargo_crate(p, shed + Vector3(x, 0, 1.65), false)
		_cargo_crate(p, shed + Vector3(x + 1.52, 0, 1.65), true)
		p.box(shed + Vector3(x + 0.80, 1.03, 1.65), Vector3(2.84, 0.11, 0.94), WOOD)
		for item in 4:
			var can := shed + Vector3(x - 0.03 + item * 0.51, 1.31, 1.66)
			p.drum(can, 0.34, 0.49, [CORAL, TEAL, STONE, INK][item])
			p.drum(can + Vector3.UP * 0.25, 0.35, 0.043, INK)

	var berth := Vector3(1622, Terrain.SEA_LEVEL, -904)
	_boat(p, berth, 8)
	for x: float in [1617, 1621, 1625, 1629]:
		var cleat := Vector3(x, floor_y, -894.6)
		p.drum(cleat + Vector3.UP * 0.33, 0.35, 0.66, INK)
		p.box(cleat + Vector3.UP * 0.63, Vector3(0.91, 0.19, 0.28), INK)
		p.box(Vector3(x, floor_y - 1.0, -896.19), Vector3(0.63, 1.85, 0.42), INK)
	for x: float in [-1, 1]:
		var tied := berth + Vector3(x * 1.12, 0.93, 1.97)
		p.beam(tied, Vector3(1621 + x * 3.2, floor_y + 0.48, -894.65), 0.055, STONE)
	var float_y := Terrain.SEA_LEVEL + 0.66
	p.box(Vector3(1625, float_y - 0.16, -900), Vector3(16, 0.33, 3.4), WOOD, true)
	for i in 31:
		p.box(Vector3(1617.5 + i * 0.5, float_y + 0.025, -900), Vector3(0.48, 0.045, 3.3),
			WOOD.lightened(0.10 + (i % 3) * 0.055))


static func _cargo_crate(p: Pieces, at: Vector3, netted: bool) -> void:
	p.box(at + Vector3.UP * 0.39, Vector3(1.33, 0.78, 0.91), WOOD, true)
	for x: float in [-0.62, 0.62]:
		p.box(at + Vector3(x, 0.40, 0), Vector3(0.10, 0.82, 0.98), WOOD.lightened(0.27))
	for y: float in [0.20, 0.56]:
		p.box(at + Vector3(0, y, 0.47), Vector3(1.34, 0.045, 0.05), WOOD.darkened(0.24))
	if netted:
		for x: float in [-0.43, 0.42]:
			p.box(at + Vector3(x, 0.42, 0.478), Vector3(0.075, 0.80, 0.02), GOLD)
			p.box(at + Vector3(x, 0.793, 0), Vector3(0.075, 0.026, 0.96), GOLD)


static func _trailer(p: Pieces, at: Vector3) -> void:
	p.box(at + Vector3.UP * 0.91, Vector3(12.4, 0.34, 2.68), INK, true)
	p.box(at + Vector3.UP * 1.10, Vector3(12.5, 0.13, 2.73), Color("#747878"))
	for x: float in [-4.25, -2.98, 3.67]:
		for z: float in [-1.29, 1.29]:
			_wheel(p, at + Vector3(x, 0.51, z), 0.96, 0.34, signf(z))
	for x: float in [-4.0, -2.4, -0.8, 0.8]:
		_cargo_crate(p, at + Vector3(x, 1.16, 0), true)
	for z: float in [-1.35, 1.35]:
		for i in 12:
			var stripe := at + Vector3(-5.4 + i * 0.96, 0.95, z)
			p.box(stripe, Vector3(0.48, 0.12, 0.025), CORAL if i % 2 == 0 else STONE)
	p.box(at + Vector3(4.54, 1.37, 0), Vector3(2.3, 0.63, 2.45), CORAL)
	p.sign("EAST BASIN 04", at + Vector3(4.54, 1.43, -1.242), 32, PI, 0.0065)


static func _forklift(p: Pieces, at: Vector3) -> void:
	var yellow := Color("#dbad46")
	p.box(at + Vector3.UP * 0.62, Vector3(2.44, 0.81, 1.31), yellow, true)
	p.box(at + Vector3(-0.74, 1.15, 0), Vector3(0.90, 0.47, 1.28), yellow)
	p.box(at + Vector3(-0.33, 1.31, 0), Vector3(0.53, 0.19, 0.62), INK)
	for x: float in [-0.68, 0.66]:
		for z: float in [-0.65, 0.65]:
			p.box(at + Vector3(x, 1.66, z), Vector3(0.11, 1.55, 0.11), INK)
			_wheel(p, at + Vector3(x, 0.35, z), 0.68, 0.23, signf(z))
	p.box(at + Vector3(0, 2.45, 0), Vector3(1.58, 0.16, 1.51), yellow)
	p.drum(at + Vector3(-0.54, 2.59, 0.36), 0.18, 0.16, CORAL)
	for z: float in [-0.42, 0.42]:
		p.box(at + Vector3(1.20, 1.28, z), Vector3(0.24, 2.5, 0.13), INK)
		p.box(at + Vector3(1.91, 0.16, z), Vector3(1.43, 0.12, 0.12), INK)
	p.box(at + Vector3(1.24, 0.63, 0), Vector3(0.27, 0.46, 1.04), INK)


static func _yard_tractor(p: Pieces, at: Vector3) -> void:
	var paint := Color("#d99b48")
	var rubber := Color("#333b3d")
	p.box(at + Vector3.UP * 0.68, Vector3(5.85, 0.40, 2.26), INK, true)
	p.box(at + Vector3(-1.48, 1.17, 0), Vector3(2.49, 0.71, 2.38), paint)
	p.box(at + Vector3(-1.73, 1.93, 0), Vector3(1.97, 1.45, 2.42), paint)
	p.box(at + Vector3(-1.71, 2.67, 0), Vector3(2.13, 0.17, 2.55), STONE)
	p.box(at + Vector3(-2.731, 2.10, 0), Vector3(0.055, 0.67, 1.87), GLASS)
	p.box(at + Vector3(-2.771, 2.10, 0), Vector3(0.048, 0.67, 0.07), INK)
	p.box(at + Vector3(-2.91, 0.84, 0), Vector3(0.29, 0.29, 2.49), rubber)
	for z: float in [-0.83, 0.83]:
		p.box(at + Vector3(-2.75, 1.22, z), Vector3(0.083, 0.23, 0.35), STONE)
	for side: float in [-1, 1]:
		var flank := Vector3(0, 0, side)
		p.box(at + Vector3(-1.78, 2.09, side * 1.222), Vector3(1.34, 0.68, 0.04), GLASS)
		p.box(at + Vector3(-1.44, 1.49, side * 1.241), Vector3(0.88, 0.27, 0.048), INK)
		p.sign("BASIN  07", at + Vector3(-1.44, 1.49, side * 1.272), 27, 0.0 if side > 0 else PI, 0.0040)
		p.beam(at + Vector3(-2.36, 2.23, side * 1.18), at + Vector3(-2.53, 2.18, side * 1.48), 0.048, INK)
		p.box(at + Vector3(-2.53, 2.18, side * 1.51), Vector3(0.08, 0.26, 0.14), INK)
		for axle: float in [-1.76, 1.66, 2.35]:
			_wheel(p, at + Vector3(axle, 0.48, side * 1.08), 0.95 if axle < 2 else 0.83, 0.32, side)
		p.box(at + flank * 1.15 + Vector3(1.45, 0.87, 0), Vector3(2.23, 0.13, 0.28), paint)
	p.box(at + Vector3(1.52, 1.01, 0), Vector3(2.66, 0.23, 2.27), INK)
	_cargo_crate(p, at + Vector3(1.10, 1.13, 0), true)
	_cargo_crate(p, at + Vector3(2.40, 1.13, 0), false)
	p.drum(at + Vector3(-1.37, 2.86, 0.57), 0.17, 0.18, CORAL)


static func _wheel(p: Pieces, at: Vector3, diameter: float, tread: float, outward: float) -> void:
	var tire := CylinderMesh.new()
	tire.top_radius = diameter * 0.5
	tire.bottom_radius = tire.top_radius
	tire.height = tread
	tire.radial_segments = 16
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#353534")
	material.roughness = 0.93
	tire.material = material
	var node := MeshInstance3D.new()
	node.mesh = tire
	node.position = at
	node.rotation.x = PI * 0.5
	p.group.add_child(node)
	p.box(at + Vector3(0, 0, outward * tread * 0.5), Vector3(diameter * 0.35, diameter * 0.35, 0.06),
		Color("#7c8180"))

