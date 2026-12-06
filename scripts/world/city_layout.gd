extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const RoadBuilder := preload("res://scripts/roads/road_builder.gd")

const GRID_X := [-1100, -920, -740, -560, -380, -220, -60, 100, 260, 420, 580, 740, 900, 1060, 1220, 1380]
const GRID_Z := [-920, -760, -600, -440, -280, -120, 40, 200, 360, 520, 680, 820]
const NORTH_SOUTH_AVENUES := [-1100, -380, 100, 580, 1060, 1380]
const EAST_WEST_AVENUES := [-920, -600, -120, 360, 820]
const CIVIC_CORNERS := [Vector2(100, -760), Vector2(100, -600), Vector2(-60, -760)]
const ASTER_MEDIANS := [Vector2(-888, -790), Vector2(-728, -632), Vector2(-566, -474)]
const ARC_COURT_BEDS := [Vector2(49, -790.5), Vector2(49.5, -808.8), Vector2(73.5, -809.5)]
const DUNE_SURF_APPROACH := [Vector2(252.0, -1190.4), Vector2(255.0, -1197.7),
	Vector2(261.0, -1203.4), Vector2(263.7, -1208.2), Vector2(265.62, -1208.2)]
const NORTH_SOUTH_NAMES := [
	"Solano Drive", "Poppy Street", "Pelican Avenue", "Juniper Street", "Luma Boulevard",
	"Bay Laurel Street", "Market Street", "Aster Avenue", "Coral Street", "Bixby Street",
	"Marina Boulevard", "Linden Street", "Foundry Road", "Arroyo Avenue", "Beacon Street", "Harbor Drive",
]
const EAST_WEST_NAMES := [
	"Ocean Avenue", "Paloma Street", "Pacific Avenue", "Cypress Street", "Sequoia Street",
	"Sunset Boulevard", "Cedar Street", "Madrone Street", "Mission Avenue", "Vista Street",
	"Stillwater Street", "Foothill Avenue",
]
const ESPLANADE := [
	Vector2(-1800, -968), Vector2(-1665, -1038), Vector2(-1490, -1060), Vector2(-1310, -1029),
	Vector2(-1150, -979), Vector2(-935, -976), Vector2(-738, -1015), Vector2(-525, -1078),
	Vector2(-300, -1068), Vector2(-60, -1057), Vector2(180, -1061), Vector2(410, -1078),
	Vector2(580, -1081), Vector2(770, -1065), Vector2(945, -1013), Vector2(1120, -989),
	Vector2(1270, -958), Vector2(1380, -920),
]

const DISTRICTS := [
	{"name": "Палома · набережная", "en": "Paloma Waterfront", "at": Vector2(-60, -1048),
		"eye": Vector3(-85, 23, -1162), "look": Vector3(140, 27, -650), "color": Color("#ffd392")},
	{"name": "Центр · деловой район", "en": "Luma Center", "at": Vector2(115, -566),
		"eye": Vector3(126, 14, -606), "look": Vector3(93, 30, -787), "color": Color("#f8eee0")},
	{"name": "Мирадор · холмы", "en": "Mirador Heights", "at": Vector2(-1561, 567),
		"eye": Vector3(-1677, 147, 592), "look": Vector3(-185, 71, -504), "color": Color("#c1dfa6")},
	{"name": "Мыс Сидар · парк", "en": "Cedar Point", "at": Vector2(-1888, -1029),
		"eye": Vector3(-1848, 118, -986), "look": Vector3(-1999, 43, -1127), "color": Color("#badfb3")},
	{"name": "Ист-Бейсин · грузовой порт", "en": "East Basin", "at": Vector2(1470, -655),
		"eye": Vector3(1598, 41, -546), "look": Vector3(1595, 10, -901), "color": Color("#ffb784")},
	{"name": "Бейлайн · развязка", "en": "Bayline Interchange", "at": Vector2(1039, 790),
		"eye": Vector3(1730, 215, 1369), "look": Vector3(1360, 10, 958), "color": Color("#d0cbf7")},
	{"name": "Ломас-дель-Соль · виллы", "en": "Lomas del Sol", "at": Vector2(-1850, 404),
		"eye": Vector3(-1997, 157, 451), "look": Vector3(-1853, 102, 269), "color": Color("#e6bc87")},
]


static func generate() -> Dictionary:
	var roads := _roads()
	var lots: Array = []
	var props: Array = []
	var plazas: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 124107
	_grid_lots(lots, props, plazas, rng)
	_skyline_infill(lots, props, plazas)
	_waterfront(lots, props, plazas, roads, rng)
	_hillside_lots(lots)
	_port_lots(lots)
	_street_furniture(props, roads)
	_landscape(props, roads, lots, rng)
	_coastal_groves(props, roads, lots)
	props = props.filter(func(placement: Dictionary) -> bool:
		if placement.kind not in ["agave", "palm"]:
			return true
		var p: Vector3 = placement.position
		var at := Vector2(p.x, p.z)
		return not (Rect2(230.0, -1248.0, 159.0, 61.0).has_point(at)
				or Rect2(628.0, -1254.0, 117.0, 83.0).has_point(at)))
	_strand_grass(props, roads)
	_aster_garden_plants(props)
	_landmark_props(props)
	_parked_bicycles(props)
	return {"roads": roads, "lots": lots, "props": props, "plazas": plazas, "crossings": _crossings()}


static func _roads() -> Array:
	var roads: Array = []
	for iz in GRID_Z.size():
		var z: int = GRID_Z[iz]
		# Three eastern streets leave the highway reservation free.
		var limit := 1060 if z >= 520 else 1380
		var major := z in EAST_WEST_AVENUES
		_add_road(roads, "grid_e_%02d" % iz, "avenue" if major else "street", EAST_WEST_NAMES[iz],
				22.0 if major else 11.2, 4.2 if major else 2.45, 4 if major else 2,
				[Vector2(-1100, z), Vector2(limit, z)])
	for ix in GRID_X.size():
		var x: int = GRID_X[ix]
		var major := x in NORTH_SOUTH_AVENUES
		var end := 360 if x > 1060 else 820
		if x in [-1100, 100, 900]:
			end = 990
		if x == 1380:
			end = 430
		var start := -920
		if x == -60:
			start = -1057
		if x == 580:
			start = -1081
		_add_road(roads, "grid_n_%02d" % ix, "avenue" if major else "street", NORTH_SOUTH_NAMES[ix],
				20.0 if major else 10.4, 3.8 if major else 2.45, 4 if major else 2,
				[Vector2(x, start), Vector2(x, end)])
		if x == 100:
			var chainage := PackedVector2Array()
			for block: Vector2 in ASTER_MEDIANS:
				chainage.append(block - Vector2.ONE * start)
			roads.back()["planted_medians"] = chainage

	_add_road(roads, "west_headland", "avenue", "Cedar Point Road", 14.0, 2.55, 2,
			[Vector2(-1100, -760), Vector2(-1270, -758), Vector2(-1430, -694), Vector2(-1550, -625),
			Vector2(-1680, -500), Vector2(-1880, -442), Vector2(-2030, -510), Vector2(-2090, -660),
			Vector2(-2060, -820), Vector2(-1925, -950), Vector2(-1800, -968)])
	_add_road(roads, "mirador_drive", "street", "Mirador Drive", 10.6, 2.0, 2,
			[Vector2(-1100, 360), Vector2(-1240, 383), Vector2(-1390, 470), Vector2(-1510, 566),
			Vector2(-1610, 655), Vector2(-1720, 654), Vector2(-1790, 522), Vector2(-1778, 418),
			Vector2(-1690, 334), Vector2(-1565, 257), Vector2(-1460, 118), Vector2(-1430, -94),
			Vector2(-1510, -314), Vector2(-1680, -500)])
	_add_road(roads, "western_link", "street", "Arbutus Lane", 9.0, 1.8, 2,
			[Vector2(-1100, -120), Vector2(-1270, -114), Vector2(-1430, -94)])
	_add_road(roads, "hills_link", "street", "Bluebird Lane", 10.0, 1.8, 2,
			[Vector2(-1100, 680), Vector2(-1280, 668), Vector2(-1380, 585), Vector2(-1390, 470)])
	_add_road(roads, "vista_spur", "street", "Vista Junction", 13.0, 1.95, 2,
			[Vector2(-740, 820), Vector2(-740, 1039), Vector2(-752, 1117),
			Vector2(-767, 1196), Vector2(-805, 1294)])
	_add_road(roads, "ridge", "street", "South Ridge Drive", 10.0, 1.65, 2,
			[Vector2(-1600, 990), Vector2(-1635, 1080), Vector2(-1560, 1167), Vector2(-1410, 1220),
			Vector2(-1260, 1260), Vector2(-1035, 1305), Vector2(-805, 1294), Vector2(-585, 1241),
			Vector2(-348, 1190), Vector2(-120, 1137), Vector2(100, 1130), Vector2(100, 990)])
	_add_road(roads, "searidge", "street", "South Bluff Way", 10.0, 1.65, 2,
			[Vector2(1380, 1540), Vector2(1197, 1500), Vector2(1020, 1438), Vector2(830, 1431),
			Vector2(639, 1420), Vector2(470, 1388), Vector2(300, 1270), Vector2(100, 1130)])
	_add_road(roads, "dunes_exit", "street", "Breakwater Road", 10.0, 1.65, 2,
			[Vector2(2070, 990), Vector2(2130, 919), Vector2(2175, 791), Vector2(2150, 631),
			Vector2(2050, 510), Vector2(1870, 409), Vector2(1660, 365), Vector2(1380, 360)])
	_add_road(roads, "port_gate", "avenue", "Basin Avenue", 16.0, 2.2, 2,
			[Vector2(1380, 360), Vector2(1590, 252), Vector2(1680, 105), Vector2(1690, -118),
			Vector2(1640, -330), Vector2(1600, -510), Vector2(1540, -722)])
	_add_road(roads, "port_road", "service", "Terminal Road", 12.0, 0.0, 2,
			[Vector2(1380, -760), Vector2(1450, -760), Vector2(1555, -726), Vector2(1665, -668),
			Vector2(1706, -615), Vector2(1730, -510), Vector2(1702, -409), Vector2(1640, -330)])
	_add_road(roads, "dock_access", "service", "Quay Access", 10.1, 0.0, 2,
			[Vector2(1555, -726), Vector2(1567, -768), Vector2(1570, -805)])
	_add_road(roads, "waterfront", "promenade", "Paloma Esplanade", 12.0, 0.0, 0,
			ESPLANADE)
	_add_road(roads, "strand_walk", "promenade", "Egrets Walk", 5.2, 0.0, 0,
			[Vector2(180, -1061), Vector2(252, -1120), Vector2(388, -1140), Vector2(520, -1138),
			Vector2(671, -1120), Vector2(770, -1065)])
	_add_road(roads, "egret_dunes_west", "trail", "Egret Dunes Trail", 4.65, 0.0, 0,
			[Vector2(180, -1061), Vector2(188, -1088), Vector2(209, -1124), Vector2(229, -1152),
			Vector2(248, -1188), Vector2(273, -1203), Vector2(321, -1211), Vector2(352, -1203),
			Vector2(392, -1211), Vector2(418, -1212.7)])
	_add_road(roads, "egret_dunes_east", "trail", "Tide Lookout Trail", 4.65, 0.0, 0,
			[Vector2(510, -1210.17), Vector2(532, -1206), Vector2(574, -1199), Vector2(608, -1200),
			Vector2(644, -1188), Vector2(682, -1178), Vector2(711, -1167), Vector2(741, -1144),
			Vector2(764, -1102), Vector2(770, -1065)])
	_add_road(roads, "cedar_greenway", "trail", "Paloma Greenway", 4.0, 0.0, 0,
			[Vector2(-738, -1015), Vector2(-686, -1064), Vector2(-643, -1102), Vector2(-560, -1117),
			Vector2(-440, -1110), Vector2(-323, -1099), Vector2(-300, -1068)])
	_add_road(roads, "beach_access", "promenade", "Sandpiper Walk", 7.0, 0.0, 0,
			[Vector2(-920, -920), Vector2(-935, -976), Vector2(-967, -1007)])
	_add_road(roads, "headland_trail", "trail", "Cedar Bluff Trail", 4.4, 0.0, 0,
			[Vector2(-1925, -950), Vector2(-1895, -1011), Vector2(-1880, -1090), Vector2(-1950, -1150),
			Vector2(-1986, -1129), Vector2(-2030, -1090), Vector2(-2049, -1000), Vector2(-2079, -883),
			Vector2(-2100, -812), Vector2(-2060, -820)])
	_add_road(roads, "mirador_trail", "trail", "Quail Loop", 4.6, 0.0, 0,
			[Vector2(-1510, 566), Vector2(-1561, 567), Vector2(-1612, 516), Vector2(-1657, 457),
			Vector2(-1650, 405), Vector2(-1628, 363), Vector2(-1600, 322), Vector2(-1565, 257)])
	_add_road(roads, "ridge_trail", "trail", "Osprey Path", 4.6, 0.0, 0,
			[Vector2(639, 1420), Vector2(598, 1370), Vector2(520, 1344), Vector2(470, 1388)])
	roads.append_array(RoadBuilder.interchange_roads())
	return roads


static func _add_road(roads: Array, id: String, kind: String, title: String, width: float,
		sidewalk: float, lanes: int, alignment: Array) -> void:
	var points := PackedVector3Array()
	for point: Vector2 in alignment:
		points.append(Vector3(point.x, 0.0, point.y))
	roads.append({"id": id, "kind": kind, "name": title, "width": width,
		"sidewalk": sidewalk, "lanes": lanes, "points": points})


static func _grid_lots(lots: Array, props: Array, plazas: Array, rng: RandomNumberGenerator) -> void:
	_place_towers(lots)
	var house_index := 0
	var tower_lots := lots.duplicate()
	for row in range(GRID_Z.size() - 1):
		var north: float = GRID_Z[row]
		var south: float = GRID_Z[row + 1]
		var east_end := GRID_X.size() - 1 if north < 360.0 else 13
		for column in range(east_end):
			var west: float = GRID_X[column]
			var east: float = GRID_X[column + 1]
			var center := Vector2((west + east) * 0.5, (north + south) * 0.5)
			var plaza := (column == 6 and row == 1) or (column == 12 and row == 6)
			var campus := tower_lots.any(func(lot: Dictionary) -> bool:
				var p: Vector3 = lot.position
				return p.x > west and p.x < east and p.z > north and p.z < south)
			if plaza or campus:
				plazas.append({"center": center, "width": east - west - 44.0, "depth": south - north - 41.0,
						"kind": "garden" if plaza else "court"})
				_court_props(props, center, plaza)
				if campus and not plaza:
					_campus_fronts(lots, props, plazas, column, row, north)
				continue

			var dense := column in range(3, 12) and row < 6
			var corner_garden := row >= 3 and (column * 13 + row * 7) % 23 == 0
			if corner_garden:
				plazas.append({"center": center, "width": east - west - 39.0, "depth": south - north - 38.0,
						"kind": "garden"})
				_court_props(props, center, true)
				continue
			for edge in range(4):
				var horizontal := edge < 2
				var facing := [0.0, PI, PI * 0.5, -PI * 0.5][edge] as float
				var street := north if edge == 0 else south
				if not horizontal:
					street = west if edge == 2 else east
				var arterial := int(street) in (EAST_WEST_AVENUES if horizontal else NORTH_SOUTH_AVENUES)
				var street_edge := 15.6 if arterial else 8.6
				var columns := 3 if horizontal else 1
				if not dense:
					columns = 5 if horizontal else (2 if south - north < 155.0 else 3)
				for slot in range(columns):
					var variant := house_index % 30
					var size := _house_size(variant)
					var kind := "house"
					if dense:
						kind = "midrise"
						variant = (column * 7 + row * 3 + slot + edge) % 6
						size = Vector3(23.0 + variant * 2.0, 12.0 + variant * 3.2, 23.0 + float(variant % 3) * 3.0)
					var t := (slot + 0.5) / columns
					var inward := street_edge + size.z * 0.5 + (4.8 if dense else 6.4)
					var point := Vector2(lerpf(west + 20.0, east - 20.0, t), street)
					if horizontal:
						point.y += inward if edge == 0 else -inward
					else:
						point = Vector2(street + (inward if edge == 2 else -inward),
								lerpf(north + 49.0, south - 49.0, t))
					_lot(lots, "L_%02d_%02d_%d_%d" % [column, row, edge, slot], kind,
							variant, point, size, facing)
					if not dense:
						house_index += 1
			for n in range(4 if dense else 6):
				var point := center + Vector2(rng.randf_range(-32.0, 32.0), rng.randf_range(-24.0, 24.0))
				_prop(props, "tree" if n % 3 != 0 else "shrub", point,
						rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.12), n % 4)


static func _campus_fronts(lots: Array, props: Array, plazas: Array, column: int, row: int, north: float) -> void:
	var courts := {
		Vector2i(3, 1): [-467.0, [
			["Atlas Print Works", Vector2(-521, -734), Vector3(38, 27, 24), 0.0, 0],
			["Atlas Terrace", Vector2(-414, -734), Vector3(38, 35, 25), 0.0, 1],
			["Arbutus Annex", Vector2(-536, -669), Vector3(37, 19, 24), PI * 0.5, 0],
		]],
		Vector2i(4, 1): [-292.0, [
			["Cobalt Passage", Vector2(-334, -734), Vector3(41, 32, 24), 0.0, 1],
			["Thread House", Vector2(-258, -734), Vector3(35, 22, 24), 0.0, 0],
			["Paloma Atelier", Vector2(-350, -645), Vector3(35, 25, 27), PI * 0.5, 1],
		]],
		Vector2i(5, 2): [-141.0, [
			["Pacific Gallery", Vector2(-187, -571), Vector3(31, 33, 22), 0.0, 0],
			["Crown Terrace", Vector2(-93, -570), Vector3(32, 27, 23), 0.0, 1],
			["Laurel Cloister", Vector2(-193, -485), Vector3(38, 18, 22), PI * 0.5, 0],
		]],
		Vector2i(7, 2): [176.0, [
			["Trellis Forum", Vector2(135, -576), Vector3(32, 23, 16.4), 0.0, 1],
			["Luma Design Court", Vector2(214, -573), Vector3(43, 42, 22), 0.0, 0],
			["Coral Loggia", Vector2(235, -535), Vector3(33, 26, 21), -PI * 0.5, 1],
		]],
		Vector2i(8, 1): [337.0, [
			["Mercury Hall", Vector2(293, -734), Vector3(34, 30, 25), 0.0, 0],
			["Paloma Baths", Vector2(385, -734), Vector3(38, 21, 24), 0.0, 1],
			["Quay Residences", Vector2(393, -658), Vector3(39, 23, 24), -PI * 0.5, 2],
		]],
	}
	var block := Vector2i(column, row)
	if not courts.has(block):
		return
	var court: Array = courts[block]
	var additions := []
	for design: Array in court[1]:
		var at: Vector2 = design[1]
		var size: Vector3 = design[2]
		var angle: float = design[3]
		var family: int = design[4]
		var bounds := _campus_footprint(at, size.x + 1.8, size.z + 1.8, angle)
		if lots.any(func(lot: Dictionary) -> bool:
			var p: Vector3 = lot.position
			return bounds.intersects(_campus_footprint(Vector2(p.x, p.z), lot.width, lot.depth, lot.rotation))):
			continue
		_lot(lots, design[0], "midrise", additions.size() + family, at, size, angle)
		var lot: Dictionary = lots.back()
		lot["street_family"] = family
		lot["campus_front"] = true
		var street: float = north
		var distance := at.y - north
		if is_equal_approx(angle, PI * 0.5):
			street = GRID_X[column]
			distance = at.x - street
		elif is_equal_approx(angle, -PI * 0.5):
			street = GRID_X[column + 1]
			distance = street - at.x
		var avenues := EAST_WEST_AVENUES if is_zero_approx(angle) else NORTH_SOUTH_AVENUES
		var walk_edge := 15.1 if int(street) in avenues else 8.0
		lot["campus_apron"] = maxf(distance - walk_edge - size.z * 0.48, 0.26)
		additions.append(bounds.grow(2.0))
	if additions.is_empty():
		return
	var gate: float = court[0]
	var sidewalk_edge := 15.0 if int(north) in EAST_WEST_AVENUES else 7.7
	plazas.append({"center": Vector2(gate, north + (sidewalk_edge + 42.0) * 0.5), "width": 10.4,
		"depth": 42.0 - sidewalk_edge, "kind": "court"})
	for i in range(props.size() - 1, -1, -1):
		var prop: Dictionary = props[i]
		var p: Vector3 = prop.position
		if additions.any(func(bounds: Rect2) -> bool: return bounds.has_point(Vector2(p.x, p.z))):
			props.remove_at(i)


static func _campus_footprint(at: Vector2, width: float, depth: float, angle: float) -> Rect2:
	var span := Vector2(absf(cos(angle)) * width + absf(sin(angle)) * depth,
		absf(sin(angle)) * width + absf(cos(angle)) * depth)
	return Rect2(at - span * 0.5, span)


static func _house_size(variant: int) -> Vector3:
	return Vector3(13.5 + (variant % 5) * 1.6, 5.2 + ((variant * 3) % 7) * 0.63, 13.0 + (variant % 6) * 1.1)


static func _waterfront(lots: Array, props: Array, plazas: Array, roads: Array, rng: RandomNumberGenerator) -> void:
	# Hotels and small shops follow the boulevard, with open views at the pier and greenway.
	for i in range(38):
		var x := -1046.0 + i * 58.0
		if absf(x + 60.0) < 70.0 or absf(x - 580.0) < 38.0:
			continue
		var at := Vector2(x, -954.0 if i % 4 < 3 else -971.0)
		var variant := (i * 5 + 2) % 6
		var height := 9.0 + variant * 2.4
		if Terrain.coast_distance(at.x, at.y) < 16.0 or _blocked(at, roads, 17.0):
			continue
		_lot(lots, "Ocean Terrace %02d" % i, "midrise", variant, at,
				Vector3(27.0 + variant * 1.6, height, 24.0 + variant % 3 * 2.6), PI)

	plazas.append({"center": Vector2(-62, -1015), "width": 114.0, "depth": 69.0, "kind": "court"})
	plazas.append({"center": Vector2(340, -1109), "width": 130.0, "depth": 35.0, "kind": "garden"})
	plazas.append({"center": Vector2(-421, -1040), "width": 98.0, "depth": 47.0, "kind": "court"})
	for x_value in range(-1665, 1270, 24):
		var x := float(x_value)
		var z := _esplanade_z(x)
		for side in [-1, 1]:
			var p := Vector2(x + rng.randf_range(-4.0, 4.0), z + side * rng.randf_range(9.3, 14.0))
			if Terrain.coast_distance(p.x, p.y) < 8.0 or _blocked(p, roads, 1.6, "waterfront"):
				continue
			var kind := "palm" if posmod(x_value + int(side), 7) != 0 else "tree"
			_prop(props, kind, p, rng.randf() * TAU, rng.randf_range(0.94, 1.29), rng.randi_range(0, 3))
		if posmod(x_value, 9) == 0:
			_prop(props, "bench", Vector2(x, z + 7.6), 0.0, 1.12)
			_prop(props, "planter", Vector2(x + 6.0, z + 7.6), 0.0, 1.48)
	for i in 240:
		var x := rng.randf_range(-1510.0, 1030.0)
		var z := _esplanade_z(x) - rng.randf_range(24.0, 118.0)
		var p := Vector2(x, z)
		if Terrain.coast_distance(x, z) < 16.0 or absf(x + 60.0) < 25.0 or _blocked(p, roads, 2.7):
			continue
		_prop(props, "agave" if i % 4 == 0 else "shrub", p, rng.randf() * TAU, rng.randf_range(0.7, 1.5), i % 4)
	for p in [Vector2(-98, -1018), Vector2(-26, -1018), Vector2(-446, -1039), Vector2(366, -1111)]:
		_prop(props, "fountain" if p.x < -90.0 and p.x > -110.0 else "planter", p, 0.0, 2.0)
		_prop(props, "bench", p + Vector2(5, 3), -0.7, 1.23)


static func _esplanade_z(x: float) -> float:
	for i in range(1, ESPLANADE.size()):
		var a: Vector2 = ESPLANADE[i - 1]
		var b: Vector2 = ESPLANADE[i]
		if x <= b.x:
			return lerpf(a.y, b.y, clampf(inverse_lerp(a.x, b.x, x), 0.0, 1.0))
	return ESPLANADE[-1].y


static func _crossings() -> Array:
	var crossings: Array = []
	for z: int in GRID_Z:
		var east_end := 1060 if z >= 520 else 1380
		for x: int in NORTH_SOUTH_AVENUES:
			if x > east_end or (x == 1380 and z > 430):
				continue
			_add_crossings(crossings, Vector2(x, z), x < east_end, x > -1100,
					z > -920 or x == 580, z < 820 or x in [-1100, 100])
	_add_crossings(crossings, Vector2(-60, -760), true, true, true, true)
	return crossings


static func _add_crossings(crossings: Array, junction: Vector2, east: bool, west: bool, north: bool, south: bool) -> void:
	var north_half := 10.0 if int(junction.x) in NORTH_SOUTH_AVENUES else 5.2
	var east_half := 11.0 if int(junction.y) in EAST_WEST_AVENUES else 5.6
	for arm: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var has_arm := (arm == Vector2.UP and north) or (arm == Vector2.DOWN and south)
		has_arm = has_arm or (arm == Vector2.LEFT and west) or (arm == Vector2.RIGHT and east)
		if not has_arm:
			continue
		var horizontal := arm.x == 0.0
		var half := north_half if horizontal else east_half
		var side := east_half if horizontal else north_half
		crossings.append({"center": junction + arm * (side + 2.2), "width": half * 2.0,
				"junction": junction, "arm": arm, "horizontal": horizontal,
				"half_widths": Vector2(north_half, east_half),
				"walk_widths": Vector2(3.8 if north_half > 8.0 else 2.45, 4.2 if east_half > 8.0 else 2.45),
				"landing": junction in CIVIC_CORNERS})


static func _place_towers(lots: Array) -> void:
	var designs := [
		["Atlas Exchange", Vector2(-470, -677), Vector3(59, 179, 57), 0.09],
		["Cobalt Tower", Vector2(-316, -690), Vector3(45, 166, 41), 0.0],
		["Paloma House", Vector2(-263, -643), Vector3(43, 171, 44), 0.06],
		["Pacific Crown", Vector2(-141, -517), Vector3(64, 239, 54), 0.08],
		["Solara Steps", Vector2(-136, -361), Vector3(40, 166, 45), -0.07],
		["Arc Maritime", Vector2(-12, -822), Vector3(56, 193, 45), 0.04],
		["Founders' Spire", Vector2(25, -490), Vector3(62, 207, 51), 0.0],
		["Trellis Center", Vector2(153, -536), Vector3(54, 174, 47), 0.14],
		["Luma Observatory", Vector2(216, -485), Vector3(49, 174, 48), -0.04],
		["Mercury Quay", Vector2(332, -681), Vector3(58, 167, 55), 0.07],
		["Sierra Terraces", Vector2(350, -361), Vector3(63, 136, 55), -0.1],
		["Aster Lofts", Vector2(506, -496), Vector3(56, 148, 55), 0.0],
	]
	for variant in designs.size():
		var design: Array = designs[variant]
		_lot(lots, design[0], "tower", variant, design[1], design[2], design[3])


static func _skyline_infill(lots: Array, props: Array, plazas: Array) -> void:
	# Lower towers extend the skyline through the blocks behind the waterfront.
	var designs := [
		["Mariner Court", Vector2(-476, -833), Vector3(37, 79, 35), 0.02, 2],
		["Pacific Annex", Vector2(-294, -523), Vector3(38, 108, 36), -0.02, 4],
		["Skylark Offices", Vector2(18, -362), Vector3(33, 89, 39), 0.03, 9],
		["North Aster House", Vector2(177, -837), Vector3(36, 76, 33), 0.07, 1],
		["Coral Center", Vector2(340, -518), Vector3(41, 98, 36), 0.04, 10],
		["Juniper House", Vector2(502, -689), Vector3(40, 74, 35), -0.08, 3],
		["Linden Exchange", Vector2(658, -677), Vector3(37, 63, 35), -0.05, 8],
	]
	for design: Array in designs:
		var at: Vector2 = design[1]
		var size: Vector3 = design[2]
		var rotation: float = design[3]
		var bounds := _campus_footprint(at, size.x, size.z, rotation).grow(4.0)
		if lots.any(func(lot: Dictionary) -> bool:
			var lot_at := Vector2(lot.position.x, lot.position.z)
			return bounds.intersects(_campus_footprint(lot_at, lot.width, lot.depth, lot.rotation))):
			continue
		if plazas.any(func(plaza: Dictionary) -> bool:
			return bounds.intersects(_campus_footprint(plaza.center, plaza.width, plaza.depth, 0.0))):
			continue
		_lot(lots, design[0], "tower", design[4], at, size, rotation)
		for i in range(props.size() - 1, -1, -1):
			var pos: Vector3 = props[i].position
			if bounds.has_point(Vector2(pos.x, pos.z)):
				props.remove_at(i)


static func _hillside_lots(lots: Array) -> void:
	var stretches := [
		[Vector2(-1125, -768), Vector2(-1240, -765), 7],
		[Vector2(-1270, -758), Vector2(-1430, -694), 8],
		[Vector2(-1448, -685), Vector2(-1550, -625), 6],
		[Vector2(-1130, 365), Vector2(-1240, 383), 6],
		[Vector2(-1240, 383), Vector2(-1383, 466), 7],
		[Vector2(-1390, 470), Vector2(-1510, 566), 7],
		[Vector2(-1448, 34), Vector2(-1430, -94), 5],
		[Vector2(-1444, -132), Vector2(-1502, -296), 7],
		[Vector2(-1170, 685), Vector2(-1270, 669), 6],
	]
	for line in stretches.size():
		var section: Array = stretches[line]
		var a: Vector2 = section[0]
		var b: Vector2 = section[1]
		var normal := (b - a).normalized().orthogonal()
		if line % 3 == 2:
			normal = -normal
		var count := mini(int(section[2]), maxi(1, floori(a.distance_to(b) / 26.0)))
		for n in count:
			var variant := (line * 7 + n * 3) % 30
			var size := _house_size(variant)
			var setback := 33.0 if line == 0 else 26.0
			var point := a.lerp(b, (n + 0.5) / float(count)) + normal * setback
			var front := -normal
			var facing := atan2(-front.x, -front.y)
			_lot(lots, "Mirador_%02d_%02d" % [line, n], "house", variant, point, size, facing)


static func _port_lots(lots: Array) -> void:
	var sites := [Vector2(1432, -690), Vector2(1497, -650), Vector2(1618, -641),
		Vector2(1660, -540), Vector2(1529, -506), Vector2(1504, -400), Vector2(1740, -309),
		Vector2(1762, -170), Vector2(1534, -793), Vector2(1450, -836), Vector2(1756, -426)]
	for i in sites.size():
		var v := i % 4
		_lot(lots, "Basin Warehouse %02d" % (i + 1), "warehouse", v, sites[i],
				Vector3(49.0 + v * 3.5, 12.0 + v * 2.3, 30.0 + v * 1.75), -0.28)


static func _lot(lots: Array, id: String, kind: String, variant: int, center: Vector2,
		size: Vector3, facing: float) -> void:
	var low := Terrain.height_at(center.x, center.y)
	var high := low
	var basis := Basis(Vector3.UP, facing)
	for dx in [-0.5, 0.5]:
		for dz in [-0.5, 0.5]:
			var offset := basis * Vector3(dx * size.x, 0, dz * size.z)
			var altitude := Terrain.height_at(center.x + offset.x, center.y + offset.z)
			low = minf(low, altitude)
			high = maxf(high, altitude)
	var drop := high - low
	var top := high - 0.13 if drop < 0.7 else high + 0.04
	lots.append({"id": id, "kind": kind, "variant": variant,
		"position": Vector3(center.x, top, center.y), "width": size.x, "height": size.y,
		"depth": size.z, "rotation": facing, "foundation": drop})


static func _court_props(props: Array, center: Vector2, garden: bool) -> void:
	if garden:
		_prop(props, "fountain", center, 0, 1.45)
		for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_prop(props, "bench", center + side * 16.0, atan2(side.x, side.y))
			_prop(props, "lantern", center + side * 27.0, 0)
	for dx in [-1, 1]:
		for dz in [-1, 1]:
			var tile := Vector2(dx, dz)
			_prop(props, "tree", center + tile * 39.0, 0.0, 1.24, (dx - dz + 4) % 4)
			_prop(props, "planter", center + tile * 47.0, 0.0, 1.48)
			_prop(props, "shrub", center + tile * 42.0 + Vector2(2, 3), 0.0, 1.8)


static func _street_furniture(props: Array, roads: Array) -> void:
	for road: Dictionary in roads:
		if road.kind in ["highway", "ramp", "trail", "service"]:
			continue
		var samples: PackedVector3Array = road.points
		var spacing := 62.0 if road.kind in ["avenue", "promenade"] else 89.0
		var offset := road.width * 0.5 + (road.sidewalk * 0.55 if road.sidewalk > 0 else 1.4) as float
		for j in range(1, samples.size()):
			var a := Vector2(samples[j - 1].x, samples[j - 1].z)
			var b := Vector2(samples[j].x, samples[j].z)
			var along := (b - a).normalized()
			var cross := along.orthogonal()
			var length := a.distance_to(b)
			for n in range(1, floori(length / spacing) + 1):
				var nearest := a + along * (n * spacing - 15.0)
				var side := 1.0 if n % 2 == 0 else -1.0
				var p := nearest + cross * offset * side
				var aster: bool = road.id == "grid_n_07" and nearest.y > -855.0 and nearest.y < -770.0
				if aster:
					p += cross * side * 2.34
					p -= along * 10.2
				if _blocked(p, roads, 0.9, road.id):
					continue
				var front := atan2(cross.x * side, cross.y * side)
				var tree := "palm" if (p.y < -400 and n % 5 < 3) or road.kind == "promenade" else "tree"
				var lamp := "boulevard_lamp" if road.kind == "avenue" and String(road.id).begins_with("grid_") else "lantern"
				_prop(props, lamp, p, front)
				var grow := p + cross * side * 2.0 + along * 7.0
				if aster:
					grow += cross * side * 1.25
				elif road.id == "grid_e_02" and grow.distance_to(Vector2(-178.0, -584.69)) < 0.35:
					# Keep the approach to Pacific Gallery open and shade the west end of its block.
					grow = Vector2(-204.5, -585.1)
				if not _blocked(grow, roads, 0.9, road.id):
					_prop(props, tree, grow, 0.2 * n, 0.84 + 0.07 * (n % 4), n % 4)
				if n % 4 == 1 and road.kind in ["avenue", "promenade"]:
					_prop(props, "bin", p - along * 3.5, front)
					_prop(props, "bench" if road.kind == "promenade" else "hydrant", p + along * 3.0, front)

	for x in [-1100, -380, 100, 580, 1060]:
		for z in [-920, -600, -120, 360]:
			_prop(props, "traffic_light", Vector2(x - 11.6, z - 12.7), 0.0, 1.12)
			_prop(props, "traffic_light", Vector2(x + 11.6, z + 12.7), PI, 1.12)
			_prop(props, "street_sign", Vector2(x + 12.5, z - 14.6), 0.0, 0.93, 0,
					NORTH_SOUTH_NAMES[GRID_X.find(x)])
	for x in [-920, -560, -220, 260, 740, 900, 1220]:
		for z in [-760, -440, 40, 200]:
			_prop(props, "stop_sign", Vector2(x - 6.7, z - 9.0), 0.0)
			_prop(props, "stop_sign", Vector2(x + 6.7, z + 9.0), PI)
	for p in [Vector2(-397, -638), Vector2(117, -560), Vector2(561, -109), Vector2(1045, 402)]:
		_prop(props, "bus_stop", p, PI * 0.5, 1.06, 0, "LUMA TRANSIT")
	_prop(props, "street_sign", Vector2(114.9, -768.6), PI * 0.5, 1.03, 0, "PALOMA ST")
	_prop(props, "street_sign", Vector2(84.8, -752.2), 0.0, 1.03, 0, "ASTER AVE")
	_prop(props, "stop_sign", Vector2(116.1, -751.2), 1.57, 0.97)
	_prop(props, "stop_sign", Vector2(84.8, -768.4), -1.57, 0.97)
	for at: Vector2 in [Vector2(114.2, -830), Vector2(114.2, -784), Vector2(85.6, -777), Vector2(85.6, -733)]:
		_prop(props, "planter", at, 0.0, 1.12)
		_prop(props, "shrub", at, 0.52, 0.54, 2)
	_prop(props, "bench", Vector2(86, -788), PI * 0.5, 1.0)
	_prop(props, "bike_rack", Vector2(85, -710), PI * 0.5, 0.94)
	for z: float in [-867.0, -828.0, -777.0]:
		_prop(props, "boulevard_lamp", Vector2(110.75, z), PI * 0.5)


static func _blocked(point: Vector2, roads: Array, margin: float, ignore := "") -> bool:
	for road: Dictionary in roads:
		if road.id == ignore:
			continue
		var distance := float(road.width) * 0.5 + float(road.get("sidewalk", 0.0)) + margin
		var path: PackedVector3Array = road.points
		for i in range(1, path.size()):
			var a := Vector2(path[i - 1].x, path[i - 1].z)
			var b := Vector2(path[i].x, path[i].z)
			if not Rect2(a.min(b) - Vector2.ONE * distance,
					(a - b).abs() + Vector2.ONE * distance * 2.0).has_point(point):
				continue
			var closest := Geometry2D.get_closest_point_to_segment(point, a, b)
			if point.distance_squared_to(closest) < distance * distance:
				return true
	return false


static func _landscape(props: Array, roads: Array, lots: Array, rng: RandomNumberGenerator) -> void:
	var rural := [
		[Rect2(-2230, -1260, 1120, 1630), 310], [Rect2(-1930, 380, 825, 925), 260],
		[Rect2(-1630, 845, 2870, 705), 370], [Rect2(1470, -330, 820, 1820), 210],
		[Rect2(-1990, -1080, 254, 172), 87], [Rect2(-1880, -765, 260, 250), 82],
		[Rect2(-1965, 318, 278, 315), 135], [Rect2(-1580, 570, 230, 160), 83],
		[Rect2(-1310, 33, 180, 236), 53], [Rect2(-1080, 1120, 270, 199), 90],
		[Rect2(426, 1200, 310, 181), 105], [Rect2(1890, 525, 285, 284), 120],
	]
	var hills_lots := lots.filter(func(lot: Dictionary) -> bool:
		var p: Vector3 = lot.position
		return p.x < -1100.0 or p.x > 1380.0)
	for zone: Array in rural:
		var area: Rect2 = zone[0]
		for n in int(zone[1]):
			var p := area.position + Vector2(rng.randf(), rng.randf()) * area.size
			var coast := Terrain.coast_distance(p.x, p.y)
			if coast < 18.0 or (p.x > 1000 and p.x < 1740 and p.y > 660 and p.y < 1300):
				continue
			if _blocked(p, roads, 4.2):
				continue
			if hills_lots.any(func(lot: Dictionary) -> bool:
				var q: Vector3 = lot.position
				return p.distance_squared_to(Vector2(q.x, q.z)) < 350.0):
				continue
			var kind := "pine" if n % 7 < 3 else ("shrub" if n % 7 < 5 else "tree")
			if coast < 65.0:
				kind = "agave" if n % 2 == 0 else "palm"
			_prop(props, kind, p, rng.randf_range(0, TAU), rng.randf_range(0.57, 1.42), n % 4)
	for n in range(120):
		var p := Vector2(rng.randf_range(1060.0, 1690.0), rng.randf_range(729.0, 1210.0))
		if _blocked(p, roads, 7.0):
			continue
		var kind := "shrub" if n % 4 != 0 else "tree"
		_prop(props, kind, p, rng.randf() * TAU, rng.randf_range(0.74, 1.08), n % 4)


static func _coastal_groves(props: Array, roads: Array, lots: Array) -> void:
	# Leave the beach access lanes open between small clusters of windbreaks.
	var rng := RandomNumberGenerator.new()
	rng.seed = 687901
	var groves := [
		[Vector2(-1514, -1099), Vector2(26, 19), 13],
		[Vector2(-1350, -1070), Vector2(36, 16), 19],
		[Vector2(-1210, -1029), Vector2(24, 14), 13],
		[Vector2(-870, -1023), Vector2(31, 16), 15],
		[Vector2(-716, -1062), Vector2(39, 20), 18],
		[Vector2(-481, -1130), Vector2(46, 22), 22],
		[Vector2(-286, -1102), Vector2(36, 17), 18],
		[Vector2(-159, -1110), Vector2(23, 15), 12],
		[Vector2(23, -1107), Vector2(27, 16), 16],
		[Vector2(165, -1126), Vector2(32, 19), 17],
		[Vector2(283, -1152), Vector2(36, 27), 23],
		[Vector2(406, -1150), Vector2(31, 19), 18],
		[Vector2(532, -1165), Vector2(31, 19), 18],
		[Vector2(661, -1126), Vector2(36, 20), 21],
		[Vector2(796, -1103), Vector2(25, 16), 13],
		[Vector2(936, -1052), Vector2(26, 17), 13],
	]
	var existing := PackedVector2Array()
	for prop: Dictionary in props:
		var at: Vector3 = prop.position
		if at.z < -960.0 and prop.kind in ["palm", "tree", "pine", "bench", "fountain", "lantern"]:
			existing.append(Vector2(at.x, at.z))
	var coastal_lots := lots.filter(func(lot: Dictionary) -> bool: return lot.position.z < -928.0)
	for grove: Array in groves:
		for i in int(grove[2]):
			var radius := sqrt((i + 0.5) / float(grove[2]))
			var bearing := i * 2.399963 + rng.randf_range(-0.15, 0.15)
			var at: Vector2 = grove[0] + Vector2.from_angle(bearing) * grove[1] * radius
			if Rect2(423.0, -1208.0, 90.0, 66.0).has_point(at):
				continue
			if Rect2(-72.0, -1058.0, 153.0, 34.0).has_point(at) or Rect2(-58.0, -1109.0, 45.0, 46.0).has_point(at):
				continue
			var tree := i % 7 in [0, 3, 5]
			var gap := 5.3 if tree else 1.7
			if Terrain.coast_distance(at.x, at.y) < (35.0 if tree else 22.0) or _blocked(at, roads, gap):
				continue
			var near_tree := false
			for point: Vector2 in existing:
				if point.distance_squared_to(at) < gap * gap:
					near_tree = true
					break
			if near_tree or coastal_lots.any(func(lot: Dictionary) -> bool:
				return (absf(lot.position.x - at.x) < lot.width * 0.53 + gap
						and absf(lot.position.z - at.y) < lot.depth * 0.55 + gap)):
				continue
			var kind := ("pine" if i % 2 == 0 else "tree") if tree else ("agave" if i % 6 == 3 else "shrub")
			var size := rng.randf_range(0.98, 1.36) if tree else rng.randf_range(0.62, 1.21)
			_prop(props, kind, at, rng.randf_range(0.0, TAU), size, i % 4)
			if tree:
				existing.append(at)


static func _strand_grass(props: Array, roads: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 151352
	var beds := [
		[Vector2(242.0, -1203.0), Vector2(18, 8), 37],
		[Vector2(280.0, -1230.0), Vector2(19, 10), 53],
		[Vector2(314.0, -1225.5), Vector2(16, 11), 58],
		[Vector2(352.0, -1225.0), Vector2(23, 8), 51],
		[Vector2(580.0, -1213.0), Vector2(20, 10), 35],
		[Vector2(651.0, -1201.0), Vector2(21, 12), 40],
		[Vector2(702.0, -1209.0), Vector2(19, 15), 61],
		[Vector2(715.0, -1232.0), Vector2(17, 15), 63],
	]
	for bed: Array in beds:
		for i in int(bed[2]):
			var patch := i % 5
			var anchor := Vector2.from_angle(patch * 2.399963) * (0.25 + float(patch) * 0.12)
			var radius := sqrt(rng.randf()) * rng.randf_range(0.18, 0.36)
			var angle := rng.randf_range(0.0, TAU)
			var at: Vector2 = bed[0] + (anchor + Vector2.from_angle(angle) * radius) * bed[1]
			var setback := Terrain.coast_distance(at.x, at.y)
			if (setback < 14.0 or _blocked(at, roads, 0.94)
					or Rect2(260, -1223, 14, 25).has_point(at)
					or Rect2(678, -1202, 12, 26).has_point(at)):
				continue
			var kind := "shrub" if i % 11 in [1, 3] and setback > 36.0 else "dune_grass"
			var size := rng.randf_range(0.51, 0.78)
			if kind == "dune_grass" and patch in [1, 3]:
				size *= 1.43
			if kind == "shrub":
				size *= 0.81
			_prop(props, kind, at, angle, size, (i + patch) % 4)
	_surf_approach_grasses(props, roads)


static func _surf_approach_grasses(props: Array, roads: Array) -> void:
	var beds := [Vector2(247.8, -1197.2), Vector2(249.7, -1202.0), Vector2(254.3, -1205.5),
		Vector2(259.8, -1211.4), Vector2(258.7, -1193.3), Vector2(265.9, -1199.8)]
	for i in beds.size():
		var center: Vector2 = beds[i]
		for j in 17:
			var angle := j * 2.399963 + i * 0.77
			var offset := Vector2.from_angle(angle) * Vector2(0.69, 0.52) * sqrt(j)
			var at := center + offset
			if _blocked(at, roads, 1.05) or Rect2(255.2, -1210.5, 3.0, 3.2).has_point(at):
				continue
			var beside_path := false
			for k in range(1, DUNE_SURF_APPROACH.size()):
				var near := Geometry2D.get_closest_point_to_segment(at, DUNE_SURF_APPROACH[k - 1], DUNE_SURF_APPROACH[k])
				if at.distance_squared_to(near) < 8.7:
					beside_path = true
					break
			if beside_path:
				continue
			var kind := "shrub" if j in [0, 3, 5] else "dune_grass"
			_prop(props, kind, at, angle, 0.83 + (j % 4) * 0.14, (j + i) % 4)


static func _aster_garden_plants(props: Array) -> void:
	var centers := [
		Vector2(80.0, -735.0), Vector2(77.8, -721.4), Vector2(68.2, -706.7),
		Vector2(80.2, -785.9), Vector2(73.8, -797.8), Vector2(60.8, -810.8),
	]
	for i in centers.size():
		var at: Vector2 = centers[i]
		_prop(props, "tree", at, i * 0.71, 0.94 + i % 2 * 0.22, 3 if i % 3 == 1 else 0)
		props.back().position.y += 0.47
		for slot in range(8):
			var ring := Vector2.from_angle(slot * TAU / 8.0) * (1.32 if at.x > 76.0 else 1.57)
			_prop(props, "shrub" if slot % 3 != 0 else "agave", at + ring, slot * 0.92,
					0.71 + slot % 3 * 0.09, (i + slot) % 4)
			props.back().position.y += 0.46


static func plant_aster_avenue(props: Array) -> void:
	for i in ASTER_MEDIANS.size():
		var block: Vector2 = ASTER_MEDIANS[i]
		var spacing := 1.05
		for j in floori((block.y - block.x - 12.0) / spacing):
			var at := Vector2(100.0 + sin(j * 2.18) * 0.13, block.x + 6.0 + j * spacing)
			var kind := "agave" if j % 14 == 3 else "shrub"
			_prop(props, kind, at, j * 0.82, 0.59 + (j % 4) * 0.043, (i + j) % 4)
			props.back().position.y = Terrain.surface_at(at.x, at.y) + RoadBuilder.DECK + RoadBuilder.MEDIAN_HEIGHT
		for j in 4:
			var at := Vector2(100, lerpf(block.x + 12.0, block.y - 12.0, j / 3.0))
			_prop(props, "palm", at, j * 1.53 + i * 0.87, 0.92 + ((i + j) % 4) * 0.10, (i + j) % 4)
			props.back().position.y = Terrain.surface_at(at.x, at.y) + RoadBuilder.DECK + RoadBuilder.MEDIAN_HEIGHT
	# Banks along the park side frame the openings onto Arc Court and Aster Garden.
	var garden_edges := [Vector2(81.93, -853.0), Vector2(82.60, -829.0), Vector2(82.40, -810.6),
		Vector2(81.65, -718.9), Vector2(81.90, -697.0)]
	for i in garden_edges.size():
		var center: Vector2 = garden_edges[i]
		for j in 8:
			var at := center + Vector2(cos(j * 2.4) * 1.04, (j - 3.5) * 1.52)
			_prop(props, "shrub", at, j * 2.4, 0.94 + (j % 4) * 0.164, (j + i) % 4)
			props.back().position.y = Terrain.surface_at(at.x, at.y) + 0.02
		for j in 3:
			var at := center + Vector2(1.34 + j * 0.22, (j - 1) * 3.38)
			_prop(props, "dune_grass", at, 0.62 * j, 1.05, i % 4)
			props.back().position.y = Terrain.surface_at(at.x, at.y) + 0.02
	for i in ARC_COURT_BEDS.size():
		var center: Vector2 = ARC_COURT_BEDS[i]
		var soil_y := Terrain.surface_at(center.x, center.y) + 0.56
		_prop(props, "tree", center, i * 1.4, 1.02 + i * 0.13, (i + 1) % 4)
		props.back().position.y = soil_y
		for j in 9:
			var at := center + Vector2.from_angle(j * TAU / 9.0) * (1.72 + 0.09 * sin(j * 7.3))
			_prop(props, "shrub", at, j * 0.83, 0.64 + (j % 4) * 0.082, (i + j) % 4)
			props.back().position.y = soil_y


static func _landmark_props(props: Array) -> void:
	var signs := [
		["PALOMA PIER", Vector2(-49, -1050), 0.0],
		["CEDAR POINT", Vector2(-1888, -1029), -0.6],
		["MIRADOR TRAIL", Vector2(-1561, 567), 0.11],
		["EAST BASIN", Vector2(1482, -749), PI],
		["LUMA CENTER", Vector2(113.15, -629.8), 0.0],
	]
	for sign: Array in signs:
		_prop(props, "wayfinding", sign[1], sign[2], 1.26, 0, sign[0])
	for p in [Vector2(-200, -1049), Vector2(158, -1052), Vector2(-1380, -1040), Vector2(-978, -995)]:
		_prop(props, "bike_rack", p, 0.0, 1.1)
	for p in [Vector2(-568, -1150), Vector2(-680, -1110), Vector2(-1130, -1000)]:
		_prop(props, "lifeguard_tower", p, PI, 1.03)
		_prop(props, "palm", p + Vector2(7, 5), 1.72, 1.22, 2)
	for p in [Vector2(-1558, 565), Vector2(-1975, -1124), Vector2(535, 1350)]:
		_prop(props, "bench", p + Vector2(5, 1), -0.38, 1.1)
		_prop(props, "bin", p + Vector2(8, 1), 0)
	for p in [Vector2(-1114, 925), Vector2(85, 931), Vector2(886, 924), Vector2(1362, 524)]:
		_prop(props, "speed_sign", p, 0.0, 1.25, 0, "45")
	for p in [Vector2(1060, 955), Vector2(1630, 1023), Vector2(1358, 645)]:
		_prop(props, "direction_sign", p, 0.0, 1.5, 0, "BAYLINE")
	_prop(props, "direction_sign", Vector2(-724, 848), PI, 1.4, 0, "VISTA JCT")


static func _parked_bicycles(props: Array) -> void:
	var stops := [
		[Vector2(113.35, -792.1), 0.04, 0.293],
		[Vector2(-274.3, -767.65), PI * 0.5, 0.290],
		[Vector2(267.21, -571.1), 0.025, 0.290],
		[Vector2(-158.4, -614.75), PI * 0.5, 0.293],
		[Vector2(-212.73, -842.3), 0.045, 0.290],
		[Vector2(456.82, -1195.4), 0.0, 0.311],
	]
	for i in stops.size():
		var at: Vector2 = stops[i][0]
		var facing: float = stops[i][1]
		var delta := Vector2(sin(facing), cos(facing)) * 2.11
		for j in 2:
			var point := at + delta * j
			_prop(props, "bicycle", point, facing + j * 0.09, 0.94 + 0.04 * j, (i + j) % 4)
			props.back().position.y = Terrain.height_at(point.x, point.y) + float(stops[i][2])


static func _prop(props: Array, kind: String, at: Vector2, facing: float,
		scale_value := 1.0, variant := 0, label := "") -> void:
	props.append({"kind": kind, "position": Vector3(at.x, Terrain.height_at(at.x, at.y) + 0.08, at.y),
		"rotation": facing, "scale": scale_value, "variant": variant, "text": label})
