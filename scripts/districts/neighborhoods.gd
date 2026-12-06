extends RefCounted

const BuildingBuilder := preload("res://scripts/buildings/building_builder.gd")
const Retail := preload("res://scripts/buildings/retail_interior.gd")
const ShopfrontLighting := preload("res://scripts/world/shopfront_lighting.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const Fabric := preload("res://scripts/districts/public_fabric.gd")
const Furniture := preload("res://scripts/districts/shopfront_furniture.gd")
const StreetFurniture := preload("res://scripts/streetscape/street_furniture.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Streamer := preload("res://scripts/world/city_streamer.gd")
const Walks := preload("res://scripts/life/street_routes.gd")

const STONE := Color("#beb29d")
const BRICK := Color("#b37e65")
const IVORY := Color("#e8d9b4")
const WOOD := Color("#825d42")
const STEEL := Color("#374d51")
const TEAL := Color("#458b87")
const BLUE := Color("#6689a3")
const OCHRE := Color("#d69a55")
const RED := Color("#a64d46")
const GLASS := Color("#537987")
const GREEN := Color("#718c59")
const GRAVEL := Color("#9e9885")
const SHOP_APRON_WIDTH := 0.92
const SHOP_APRON_TUCK := 0.23
const SHOPS := Retail.NAMES
const COURTS := [
	[Vector2(38, -677), "PALOMA MARKET", 0],
	[Vector2(145, -680), "ASTER FOOD COURT", 0],
	[Vector2(185, -356), "CORAL COFFEE ROW", 0],
	[Vector2(479, -363), "MARINA REC CLUB", 1],
	[Vector2(652, -200), "LINDEN PICKLEBALL", 1],
	[Vector2(817, 117), "FOUNDRY PLAYGROUND", 3],
	[Vector2(980, 277), "ARROYO GARDEN", 2],
	[Vector2(-303, -199), "BAY LAUREL REC", 1],
	[Vector2(-306, 119), "MADRONE GARDEN", 2],
	[Vector2(349, 440), "MISSION GARDEN", 2],
	[Vector2(340, 280), "CORAL ORCHARD", 2],
	[Vector2(660, 440), "LINDEN REC CLUB", 1],
	[Vector2(820, 600), "FOUNDRY PICKLEBALL", 1],
	[Vector2(1195, 720), "ARROYO COMMUNITY GARDEN", 2],
]

class Ground:
	var sectors: Dictionary = {}
	var paving_faces: Dictionary = {}
	var furniture := Furniture.new()
	var approaches := 0
	var storefronts := 0
	var shop_lights: Array[Dictionary] = []

	func altitude(point: Vector2) -> float:
		return Terrain.surface_at(point.x, point.y)

	func patch(center: Vector2, dimensions: Vector2, tint: Color, lift := 0.13, east_rise := 0.0,
			shop_approach := false, toward_curb := Vector2.ZERO, solid := false) -> void:
		# Compatibility selects lights per object. A shop must share its paving
		# with the fixtures over that threshold, even on a long commercial street.
		var span := 36.0 if shop_approach else 320.0
		var key := Vector3i(floori(center.x / span), floori(center.y / span), int(shop_approach))
		if not sectors.has(key):
			var buffer := SurfaceTool.new()
			buffer.begin(Mesh.PRIMITIVE_TRIANGLES)
			sectors[key] = buffer
		var surface: SurfaceTool = sectors[key]
		var resolution := Vector2i((dimensions / 3.0).ceil())
		var step := dimensions / Vector2(resolution)
		var corner := center - dimensions * 0.5
		var slope := east_rise / dimensions.x
		var gated := not toward_curb.is_zero_approx()
		var collidable := solid or gated
		var faces := PackedVector3Array()
		var run := dimensions.x if absf(toward_curb.x) > .5 else dimensions.y
		if collidable:
			faces = paving_faces.get(key, PackedVector3Array())
		for z in resolution.y:
			for x in resolution.x:
				var a := corner + Vector2(x, z) * step
				var b := a + Vector2(step.x, 0)
				var c := a + Vector2(0, step.y)
				var d := a + step
				for point: Vector2 in [a, b, c, b, d, c]:
					surface.set_normal(Vector3.UP)
					surface.set_color(tint)
					var height := altitude(point) + lift + (point.x - corner.x) * slope
					if gated:
						var fraction := (point - center).dot(toward_curb) / run + .5
						height += fraction * (StreetFurniture.WALK_LEVEL + .004 - lift)
					if collidable:
						faces.append(Vector3(point.x, height, point.y))
					surface.add_vertex(Vector3(point.x, height, point.y))
		if collidable:
			paving_faces[key] = faces

	func finish(parent: Node3D) -> void:
		var material := Surfaces.public_paving(0.60)
		for faces: PackedVector3Array in paving_faces.values():
			var body := StaticBody3D.new()
			body.name = "PedestrianPaving"
			var pavement := ConcavePolygonShape3D.new()
			pavement.set_faces(faces)
			var collider := CollisionShape3D.new()
			collider.shape = pavement
			body.add_child(collider)
			parent.add_child(body, true)
		for surface: SurfaceTool in sectors.values():
			var node := MeshInstance3D.new()
			node.mesh = surface.commit()
			node.material_override = material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)


static func build(parent: Node3D, layout: Dictionary, streamer: Streamer = null,
		fitted_lights: Array = []) -> Dictionary:
	var root := Node3D.new()
	root.name = "Neighborhoods"
	parent.add_child(root)
	var ground := Ground.new()
	var pieces: Dictionary = {}
	var blocks: Dictionary[Vector2i, bool] = {}
	var shop_rows: Dictionary = {}
	var drives := 0
	var gardens := 0
	var destinations := PackedStringArray()
	var occupied: Array[Rect2] = []
	for fixture: Dictionary in fitted_lights:
		var at: Vector3 = fixture.mount
		var kit := _kit(pieces, root, Vector2(at.x, at.z))
		ShopfrontLighting.under_canopy(ground.shop_lights, kit, fixture)
	for lot: Dictionary in layout.lots:
		var id: String = lot.id
		if not id.begins_with("L_"):
			continue
		var indices := id.split("_")
		var column := int(indices[1])
		var row := int(indices[2])
		var edge := int(indices[3])
		var slot := int(indices[4])
		var key := Vector2i(column, row)
		blocks[key] = true
		if _frontage(ground, pieces, root, lot, column, row, edge, slot, layout.props):
			drives += 1
			if edge < 2 and BuildingBuilder.is_ordinary_midrise(lot):
				shop_rows.get_or_add(Vector3i(column, row, edge), {})[slot] = lot
	for place: Array in COURTS:
		if _destination(ground, pieces, root, layout, place, occupied):
			destinations.append(place[1])
	for key: Vector2i in blocks:
		var center := Vector2(
			(Layout.GRID_X[key.x] + Layout.GRID_X[key.x + 1]) * 0.5,
			(Layout.GRID_Z[key.y] + Layout.GRID_Z[key.y + 1]) * 0.5)
		if _yard(ground, pieces, root, layout, center, occupied):
			gardens += 1
	_corner_activity(ground, pieces, root)
	for block: Vector3i in shop_rows:
		var lots: Dictionary = shop_rows[block]
		for slot: int in lots:
			if lots.has(slot - 1):
				_shop_garden(ground, pieces, root, layout, occupied, lots[slot - 1], lots[slot], block)
	ground.finish(root)
	ground.furniture.finish(root, streamer)
	for kit: Pieces in pieces.values():
		Fabric.finish(kit)
		kit.finish()
	return {"frontages": drives, "shared_yards": gardens, "neighborhood_destinations": destinations.size(),
		"sidewalk_connections": ground.approaches, "storefronts": ground.storefronts, "destination_names": destinations,
		"shop_lights": ground.shop_lights}


static func _kit(pieces: Dictionary, root: Node3D, point: Vector2) -> Pieces:
	var key := Vector2i((point / 320.0).floor())
	if not pieces.has(key):
		pieces[key] = Pieces.new(root, "Detail_%d_%d" % [key.x, key.y])
	return pieces[key]


static func _base(ground: Ground, point: Vector2, lift: float) -> Vector3:
	return Vector3(point.x, ground.altitude(point) + lift, point.y)


static func _corner_activity(ground: Ground, pieces: Dictionary, root: Node3D) -> void:
	for stop: Array in Walks.CORNER_STOPS:
		var point: Vector2 = stop[0]
		var front: Vector2 = stop[1]
		var cross := front.orthogonal()
		var amount := 4.4 if int(stop[2]) != 2 else 5.3
		var along := Vector2(absf(front.x), absf(front.y))
		var across := Vector2(absf(cross.x), absf(cross.y))
		ground.patch(point - front * 0.30, along * amount + across * 4.95,
			[STONE, IVORY, Color("#c8b89d")][stop[2]], 0.181)
		var kit := _kit(pieces, root, point)
		var direction := Vector3(front.x, 0, front.y)
		var side := Vector3(cross.x, 0, cross.y)
		var at := _base(ground, point + front * 0.70, 0.19)
		var accent: Color = [OCHRE, TEAL, RED][stop[2]]
		match int(stop[2]):
			0:
				_seat(ground, kit, point + front * 1.24, true)
				var stand := at + side * 1.72
				kit.drum(stand + Vector3.UP * 0.65, 0.15, 1.30, STEEL)
				kit.box(stand + Vector3.UP * 1.27, Vector3(0.35, 0.19, 0.13), accent)
				kit.sign("AIR", stand + Vector3(0, 1.27, 0.077), 22, 0, 0.0040)
				var a := stand + Vector3(0.48, 0.32, 0.24)
				kit.beam(stand + Vector3.UP * 0.87, a + Vector3.UP * 0.32, 0.037, STEEL)
				_bicycle(kit, stand + Vector3(0.86, 0, 0.12), TEAL)
			1:
				kit.drum(at + Vector3.UP * 0.73, 1.02, 0.12, WOOD.lightened(0.22))
				kit.drum(at + Vector3.UP * 0.32, 0.14, 0.69, STEEL)
				for x: float in [-0.31, 0.21]:
					kit.drum(at + side * x + Vector3.UP * 0.84, 0.13, 0.132, IVORY)
					kit.drum(at + side * x + Vector3.UP * 0.905, 0.14, 0.021, STEEL)
				_seat(ground, kit, point + front * 1.12 + cross * 1.81, false)
			2:
				_seat(ground, kit, point + front * 1.13, true)
				var board := at + side * 1.48
				kit.box(board + Vector3.UP * 0.85, Vector3(0.95, 1.7, 0.09), accent, false, direction)
				kit.box(board + Vector3(0, 1.17, 0) - direction * 0.059, Vector3(0.80, 0.68, 0.039),
					IVORY, false, direction)
				kit.sign("CORAL", board + Vector3.UP * 1.33 - direction * 0.083,
					27, 0, 0.004)
				for width: float in [0.20, 0.37, 0.28]:
					kit.box(board + Vector3.UP * (0.91 + width) - direction * 0.085,
						Vector3(width, 0.014, 0.013), STEEL, false, direction)
		var planter := at - side * 1.70
		kit.drum(planter + Vector3.UP * 0.27, 0.63, 0.54, accent)
		kit.drum(planter + Vector3.UP * 0.50, 0.65, 0.08, WOOD)
		for i in 5:
			var leaf := Vector3(cos(i * 2.4) * 0.21, 0.77 + (i % 3) * 0.055, sin(i * 2.4) * 0.21)
			kit.drum(planter + leaf, 0.24, 0.46, GREEN.lightened((i % 3) * 0.11), true)


static func _bicycle(kit: Pieces, at: Vector3, paint: Color) -> void:
	var y := 0.34
	for x: float in [-0.53, 0.52]:
		for i in 16:
			var a := float(i) * TAU / 16.0
			var b := float(i + 1) * TAU / 16.0
			kit.beam(at + Vector3(x + cos(a) * 0.32, y + sin(a) * 0.32, 0),
				at + Vector3(x + cos(b) * 0.32, y + sin(b) * 0.32, 0), 0.035, STEEL)
		for i in 6:
			var a := float(i) * TAU / 6.0
			kit.beam(at + Vector3(x, y, 0), at + Vector3(x + cos(a) * 0.30, y + sin(a) * 0.30, 0),
				0.011, Color("#aaa79c"))
	var rear := at + Vector3(-0.53, y, 0)
	var pedal := at + Vector3(-0.02, y + 0.041, 0)
	var saddle := at + Vector3(-0.23, 0.77, 0)
	var bar := at + Vector3(0.36, 0.80, 0)
	for line: Array in [[rear, pedal], [rear, saddle], [pedal, saddle], [pedal, bar],
			[saddle, bar], [bar, at + Vector3(0.52, y, 0)]]:
		kit.beam(line[0], line[1], 0.040, paint)
	kit.box(saddle + Vector3.UP * 0.037, Vector3(0.15, 0.046, 0.10), STEEL)
	kit.beam(bar + Vector3(-0.04, 0.065, -0.10), bar + Vector3(-0.04, 0.065, 0.11), 0.027, STEEL)


static func _frontage(ground: Ground, pieces: Dictionary, root: Node3D, lot: Dictionary,
		column: int, row: int, edge: int, slot: int, street_props: Array) -> bool:
	var position: Vector3 = lot.position
	var center := Vector2(position.x, position.z)
	var front: Vector2 = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][edge]
	var cross := front.orthogonal()
	var horizontal := edge < 2
	var street: float = Layout.GRID_Z[row + edge] if horizontal else Layout.GRID_X[column + edge - 2]
	var avenue := int(street) in (Layout.EAST_WEST_AVENUES if horizontal else Layout.NORTH_SOUTH_AVENUES)
	var sidewalk := (15.2 if horizontal else 13.8) if avenue else (8.05 if horizontal else 7.65)
	if horizontal and street == -920.0:
		return false
	var house: bool = lot.kind == "house"
	var custom_frontage := not house and not BuildingBuilder.is_ordinary_midrise(lot)
	var face_depth := float(lot.depth) * (0.5 if house or custom_frontage else BuildingBuilder.MIDRISE_FOOTPRINT.y * 0.5)
	var wall := center + front * face_depth
	var reach := absf((wall.y if horizontal else wall.x) - street) - sidewalk + 0.12
	if reach < 1.0 or reach > 13.0:
		return false
	var variant := (column * 13 + row * 7 + slot * 3 + edge) % 6
	var width := float(lot.width) * SHOP_APRON_WIDTH
	if house:
		width = 3.15
	elif custom_frontage:
		width = minf(float(lot.width) * 0.65, 16.0)
	var gate := wall + front * (reach - .95)
	var garden_gate := house and variant % 2 == 1 and variant % 3 == 1
	var detailed_gate := garden_gate and StreetFurniture.front_fence(street_props, lot, gate, cross)
	var extension := 0.0 if house or custom_frontage else SHOP_APRON_TUCK
	if detailed_gate:
		# Join the recessed porch to the level of the adjoining sidewalk with one continuous surface.
		extension = minf(4.8, float(lot.depth) * .23)
	var walkway := wall + front * (reach - extension) * 0.5
	var walk_length := reach + extension
	ground.patch(walkway, Vector2(width, walk_length) if horizontal else Vector2(walk_length, width),
		STONE if house or not custom_frontage else BRICK, 0.13, 0.0, not house, front if detailed_gate else Vector2.ZERO)
	if house and variant % 2 == 0:
		var driveway := walkway + cross * 5.0
		ground.patch(driveway, Vector2(3.35, reach) if horizontal else Vector2(reach, 3.35), GRAVEL)
		var kit := _kit(pieces, root, wall)
		var post := _base(ground, wall + front * (reach - 0.7) - cross * 2.4, 0.55)
		kit.box(post, Vector3(0.10, 1.25, 0.10), WOOD)
		kit.box(post + Vector3.UP * 0.57, Vector3(0.34, 0.26, 0.28), [STEEL, TEAL, RED][variant >> 1])
	elif garden_gate and not detailed_gate:
		var kit := _kit(pieces, root, wall)
		for side in [-1.0, 1.0]:
			var p: Vector2 = gate + cross * (4.1 * side)
			_fence(ground, kit, p - cross * 2.2, p + cross * 2.2, IVORY)
	elif not house and not custom_frontage:
		var kit := _kit(pieces, root, wall)
		_storefront(ground, kit, lot, wall, front, reach, Retail.frontage_style(column, row, edge, slot),
			false, not avenue and row >= 2)
		ground.storefronts += 1
	elif not house and variant % 2 == 0:
		var kit := _kit(pieces, root, wall)
		var patio := wall + front * minf(reach * 0.54, 4.0)
		for side in [-1.0, 1.0]:
			_seat(ground, kit, patio + cross * (4.8 * side), horizontal)
	if not house and not custom_frontage and horizontal and slot in [0, 2]:
		var north_south: float = Layout.GRID_X[column + (1 if slot == 2 else 0)]
		var corner_front := Vector2.LEFT if slot == 0 else Vector2.RIGHT
		if int(north_south) in Layout.NORTH_SOUTH_AVENUES:
			var corner_wall := center + corner_front * float(lot.width) * BuildingBuilder.MIDRISE_FOOTPRINT.x * 0.5
			var corner_reach := absf(corner_wall.x - north_south) - 13.8 + 0.12
			if corner_reach >= 4.0 and corner_reach <= 34.0:
				var kit := _kit(pieces, root, corner_wall)
				_storefront(ground, kit, lot, corner_wall, corner_front, corner_reach,
					Retail.frontage_style(column, row, edge, slot), true)
				ground.storefronts += 1
	return true


static func _storefront(ground: Ground, kit: Pieces, lot: Dictionary,
		wall: Vector2, front: Vector2, reach: float, style: int, corner := false, compact := false) -> void:
	var direction := Vector3(front.x, 0, front.y)
	var cross := front.orthogonal()
	var side := Vector3(cross.x, 0, cross.y)
	var position: Vector3 = lot.position
	var anchor := Vector3(wall.x, position.y, wall.y)
	var span := float(lot.depth) if corner else float(lot.width)
	var width := minf(21.3, span * 0.83)
	var patio := wall + front * reach * 0.5
	var horizontal := absf(front.y) > 0.5
	var tint: Color = [TEAL, RED, BLUE, STEEL, OCHRE][style % 5]
	var shop := style % SHOPS.size()
	ground.patch(patio, Vector2(width, reach) if horizontal else Vector2(reach, width),
		[STONE, BRICK, IVORY][style % 3], 0.153, 0.0, true)

	var face_width := width * 0.87
	if compact:
		# The central door occupies the next bay to the right when the bay count is even.
		var masonry := float(lot.width) * BuildingBuilder.MIDRISE_FOOTPRINT.x - 0.46
		var bays := clampi(roundi(masonry / 4.75), 1, 12)
		if bays % 2 == 0:
			anchor -= side * (0.5 * masonry / bays)
		face_width = minf(8.7, width * 0.51)
	var board_width := minf(face_width * 0.77, 12.6)
	kit.box(anchor + direction * 0.087 + Vector3.UP * 3.65, Vector3(board_width + 0.14, 0.59, 0.16), STEEL, false, direction)
	kit.box(anchor + direction * 0.17 + Vector3.UP * 3.65, Vector3(board_width, 0.46, 0.036), tint, false, direction)
	var sign := anchor + direction * 0.196 + Vector3.UP * 3.65
	var rotation := atan2(front.x, front.y)
	_shop_sign(kit, SHOPS[shop], sign, 48, rotation, 0.0092 if compact else 0.0105)

	var shade_reach := minf(reach - 0.55, 3.5)
	var shade_width := width * 0.92
	var palette: Array[Color] = [tint, IVORY, tint]
	if style % 3 == 0:
		palette = [tint, tint.lightened(0.08)]
	if compact:
		Fabric.awning(kit, anchor + Vector3.UP * 3.24, direction, face_width, minf(1.72, shade_reach),
			0.33, [tint, tint, IVORY], 9, 0.10)
	elif style % 3 != 1:
		for bay: int in [-1, 1]:
			var canopy := anchor + Vector3.UP * 3.17 + side * (bay * shade_width * 0.26)
			Fabric.awning(kit, canopy, direction, shade_width * 0.45,
				shade_reach * 0.68, 0.28, palette, 9, 0.063)
	else:
		kit.box(anchor + direction * 0.52 + Vector3.UP * 3.16, Vector3(shade_width, 0.16, 1.04), STEEL, false, direction)
		kit.box(anchor + direction * 1.05 + Vector3.UP * 3.16, Vector3(shade_width, 0.16, 0.08), tint, false, direction)
	var blade := anchor + side * (face_width * 0.44) + Vector3.UP * 3.76 + direction * 0.55
	kit.beam(blade, blade - direction * 0.65, 0.07, STEEL)
	kit.box(blade - Vector3.UP * 0.25, Vector3(1.18, 0.51, 0.10), tint, false, side)
	_shop_sign(kit, SHOPS[shop].get_slice(" ", 0),
		blade - Vector3.UP * 0.25 + side * 0.06, 36, atan2(side.x, side.z), 0.006)

	ShopfrontLighting.record(ground.shop_lights, kit, Vector3(wall.x, position.y, wall.y), anchor, direction, width, reach, shop)
	if reach < 3.6:
		return
	var display: Furniture.Item = Furniture.DISPLAY[shop]
	var rack := wall - cross * width * 0.34 + front * minf(reach * 0.27, 1.67)
	ground.furniture.place(kit, display, rack, rotation - 0.09)
	var other := wall + cross * width * 0.34 + front * minf(reach * 0.51, 3.35)
	match shop:
		0, 4, 6:
			var shade := reach >= 5.7 and not corner
			ground.furniture.place(kit, Furniture.Item.PARASOL if shade else Furniture.Item.TABLE,
				other, rotation + 0.19)
		_:
			_planter_seat(ground, kit, other, front, 2.68, style)
	if corner:
		return
	var board := Furniture.Item.CAFE_BOARD
	if shop == 8:
		board = Furniture.Item.MARKET_BOARD
	elif shop in [1, 5, 7]:
		board = Furniture.Item.BOOK_BOARD
	elif shop in [2, 3]:
		return
	var easel := wall - cross * (width * 0.34 + 1.82) + front * minf(reach - 1.86, 3.32)
	ground.furniture.place(kit, board, easel, rotation + 0.67)


static func _shop_sign(kit: Pieces, word: String, at: Vector3, points: int, rotation: float, pixel: float) -> void:
	kit.sign(word, at, points, rotation, pixel)
	var label: Label3D = kit.group.get_child(-1)
	label.visibility_range_end = 145.0
	label.visibility_range_end_margin = 12.0


static func _planter_seat(ground: Ground, kit: Pieces, at: Vector2, front: Vector2, width: float, style: int) -> void:
	var along := front.orthogonal()
	var outward := Vector3(front.x, 0, front.y)
	var side := Vector3(along.x, 0, along.y)
	var base := _base(ground, at, 0.15)
	var cladding := [STONE, BRICK, Color("#9b9d8a")][style % 3] as Color
	kit.box(base + Vector3.UP * 0.21, Vector3(width, 0.49, 1.02), cladding, true, outward)
	kit.box(base + Vector3.UP * 0.458, Vector3(width - 0.14, 0.045, 0.84), Color("#5e5141"), false, outward)
	for offset: float in [-0.52, 0.52]:
		kit.box(base + side * (width * offset * 0.95) + Vector3.UP * 0.485,
			Vector3(0.12, 0.073, 1.04), cladding, false, outward)
	for offset: float in [-0.48, 0.48]:
		kit.box(base + outward * offset + Vector3.UP * 0.485,
			Vector3(width, 0.073, 0.10), cladding, false, outward)
	for slat in 3:
		kit.box(base + outward * (0.56 + slat * 0.118) + Vector3.UP * 0.43,
			Vector3(width * 0.78, 0.076, 0.105), WOOD, false, outward)
	for direction: int in [-1, 1]:
		kit.box(base + side * width * direction * 0.29 + outward * 0.66 + Vector3.UP * 0.26,
			Vector3(0.09, 0.38, 0.33), STEEL, false, outward)
		ground.furniture.plant("agave" if direction < 0 else "shrub", at + along * width * direction * 0.24,
			0.62, 0.62 if direction < 0 else 0.77, style % 4, float(style))


static func _shop_garden(ground: Ground, pieces: Dictionary, root: Node3D, layout: Dictionary,
		occupied: Array[Rect2], left: Dictionary, right: Dictionary, block: Vector3i) -> void:
	var start := float(left.position.x) + float(left.width) * BuildingBuilder.MIDRISE_FOOTPRINT.x * 0.5
	var end := float(right.position.x) - float(right.width) * BuildingBuilder.MIDRISE_FOOTPRINT.x * 0.5
	var gap := end - start
	if gap < 8.20:
		return
	var front := Vector2.UP if block.z == 0 else Vector2.DOWN
	var street: float = Layout.GRID_Z[block.y + block.z]
	var curb := 15.2 if int(street) in Layout.EAST_WEST_AVENUES else 8.05
	var mouth := Vector2((start + end) * 0.5, street - front.y * (curb - 0.12))
	var width := minf(gap - 0.28, 12.4)
	var deep := 12.85
	var inner := mouth - front * 8.69
	var reserved_size := Vector2(minf(width - 4.6, 6.6), 4.6)
	var reserved := Rect2(inner - reserved_size * 0.5, reserved_size)
	if _overlaps(reserved, occupied) or not _clear(layout, reserved):
		return
	var style := block.x * 7 + block.y * 11 + block.z + int(right.id.get_slice("_", 4))
	var hand := 1.0 if style % 2 == 0 else -1.0
	var bed := inner + Vector2.RIGHT * (width * 0.245 * hand)
	var kit := _kit(pieces, root, inner)
	ground.patch(mouth - front * deep * 0.5, Vector2(width, deep), STONE if style % 3 else GRAVEL, 0.15)
	# Join the two real apron ends up to their respective facades. The garden narrows behind them.
	for side: int in [1, -1]:
		var lot := left if side > 0 else right
		var apron_edge := float(lot.position.x) + side * float(lot.width) * SHOP_APRON_WIDTH * 0.5
		var garden_edge := mouth.x - side * width * 0.5
		var join_width := (garden_edge - apron_edge) * side
		var back := float(lot.position.z) + front.y * (float(lot.depth) * BuildingBuilder.MIDRISE_FOOTPRINT.y * 0.5 - SHOP_APRON_TUCK)
		var join_center := Vector2((apron_edge + garden_edge) * 0.5, (mouth.y + back) * 0.5)
		if join_width > 0.01:
			ground.patch(join_center, Vector2(join_width, absf(back - mouth.y)), STONE,
				0.13 if side > 0 else 0.15, 0.02 * side)
	_planter_seat(ground, kit, bed, Vector2.LEFT * hand, 3.75, style)
	var tree := inner - front * 0.94 - Vector2.RIGHT * (width * 0.22 * hand)
	var base := _base(ground, tree, 0.15)
	kit.box(base + Vector3.UP * 0.08, Vector3(2.40, 0.28, 2.40), STONE, true)
	kit.box(base + Vector3.UP * 0.226, Vector3(2.13, 0.029, 2.13), Color("#5e5141"))
	ground.furniture.plant("tree", tree, 0.39, 0.73 + 0.06 * (style % 3), 1 if style % 3 else 0, style * 0.73)
	for offset: Vector2 in [Vector2(-0.67, -0.63), Vector2(0.63, 0.57)]:
		ground.furniture.plant("shrub", tree + offset, 0.39, 0.46, style % 4, style * 0.51)
	occupied.append(Rect2(mouth - Vector2(width * 0.5, deep if front.y > 0 else 0.0), Vector2(width, deep)))


static func _fence(ground: Ground, kit: Pieces, a: Vector2, b: Vector2, tint: Color) -> void:
	for lift in [0.39, 0.72]:
		kit.beam(_base(ground, a, lift), _base(ground, b, lift), 0.09, tint)
	for point in [a, (a + b) * 0.5, b]:
		kit.box(_base(ground, point, 0.46), Vector3(0.12, 0.98, 0.12), tint)


static func _seat(ground: Ground, kit: Pieces, point: Vector2, horizontal := true) -> void:
	var orientation := Vector3.ZERO if horizontal else Vector3.LEFT
	var base := _base(ground, point, 0.12)
	kit.box(base + Vector3.UP * 0.43, Vector3(2.15, 0.12, 0.47), WOOD, false, orientation)
	var across := Vector3.RIGHT if horizontal else Vector3.BACK
	for side in [-1.0, 1.0]:
		kit.box(base + across * (0.78 * side) + Vector3.UP * 0.16, Vector3(0.17, 0.48, 0.36),
			STEEL, false, orientation)


static func _clear(layout: Dictionary, area: Rect2, props := true) -> bool:
	var center := area.get_center()
	if Terrain.coast_distance(center.x, center.y) < 70.0:
		return false
	if Layout._blocked(center, layout.roads, maxf(area.size.x, area.size.y) * 0.5 + 2.0):
		return false
	for lot: Dictionary in layout.lots:
		var position: Vector3 = lot.position
		var extent := Vector2(lot.width, lot.depth) * 0.5
		var sine := absf(sin(lot.rotation))
		var cosine := absf(cos(lot.rotation))
		var half := Vector2(cosine * extent.x + sine * extent.y, cosine * extent.y + sine * extent.x)
		if area.intersects(Rect2(Vector2(position.x, position.z) - half, half * 2.0).grow(2.5)):
			return false
	if props:
		for prop: Dictionary in layout.props:
			var p: Vector3 = prop.position
			if area.grow(3.0).has_point(Vector2(p.x, p.z)):
				return false
	return true


static func _overlaps(area: Rect2, occupied: Array[Rect2]) -> bool:
	for other: Rect2 in occupied:
		if other.grow(5.0).intersects(area):
			return true
	return false


static func _yard(ground: Ground, pieces: Dictionary, root: Node3D, layout: Dictionary,
		center: Vector2, occupied: Array[Rect2]) -> bool:
	var design := posmod(floori(center.x / 94.0) + floori(center.y / 123.0) * 5, 3)
	var size := Vector2(29, 15)
	for offset in [Vector2(0, -31), Vector2(0, 31), Vector2(-14, 26), Vector2(14, -26)]:
		var point: Vector2 = center + offset
		var area := Rect2(point - size * 0.5, size)
		if _overlaps(area, occupied) or not _clear(layout, area):
			continue
		ground.patch(point, size, OCHRE.lightened(0.20) if design == 1 else GRAVEL)
		var kit := _kit(pieces, root, point)
		match design:
			0:
				for x in [-9.0, 0.0, 9.0]:
					_bed(ground, kit, point + Vector2(x, 0))
				for x in [-9.0, 9.0]:
					_seat(ground, kit, point + Vector2(x, 3.5))
			1:
				_court(ground, kit, point)
			2:
				_garden(ground, kit, point)
		occupied.append(area)
		return true
	return false


static func _bed(ground: Ground, kit: Pieces, point: Vector2) -> void:
	var base := _base(ground, point, 0.31)
	kit.box(base, Vector3(5.2, 0.55, 1.85), WOOD)
	kit.box(base + Vector3.UP * 0.29, Vector3(4.96, 0.07, 1.60), Color("#645943"))
	for step in range(-2, 3):
		kit.drum(base + Vector3(0.89 * step, 0.48, 0.0), 0.67, 0.39, GREEN, true)


static func _destination(ground: Ground, pieces: Dictionary, root: Node3D, layout: Dictionary,
		place: Array, occupied: Array[Rect2]) -> bool:
	var kind: int = place[2]
	var size: Vector2 = [Vector2(30, 19), Vector2(23, 16), Vector2(24, 14), Vector2(24, 14)][kind]
	var anchor: Vector2 = place[0]
	for offset: Vector2 in [Vector2.ZERO, Vector2(0, -22), Vector2(0, 22),
			Vector2(-21, 0), Vector2(21, 0), Vector2(-18, -22), Vector2(18, 22)]:
		var at := anchor + offset
		var area := Rect2(at - size * 0.5, size)
		if _overlaps(area, occupied) or not _clear(layout, area):
			continue
		occupied.append(area)
		var kit := _kit(pieces, root, at)
		var picnic := kind == 2 and StreetFurniture.Library.MODELS.has("linden_picnic_table")
		ground.patch(at, size, [BRICK, TEAL, GRAVEL, OCHRE][kind], .22, 0, false, Vector2.ZERO, picnic)
		match kind:
			0: _market(ground, kit, at)
			1: _court(ground, kit, at)
			2:
				_garden(ground, kit, at)
				if picnic:
					layout.props.append({"kind": "linden_picnic_table", "position": _base(ground, at, .22)})
			3: _playground(ground, kit, at)
		var sign := at + Vector2(0, size.y * 0.5 - 1.2)
		var base := _base(ground, sign, 0.2)
		kit.box(base + Vector3.UP * 1.43, Vector3(5.4, 0.59, 0.14), STEEL)
		for x in [-2.4, 2.4]:
			kit.box(base + Vector3(x, 0.7, 0), Vector3(0.13, 1.5, 0.13), STEEL)
		kit.sign(place[1], base + Vector3(0, 1.43, 0.09), 44, 0, 0.0105)
		_approach(ground, layout, area, occupied, picnic)
		return true
	return false


static func _approach(ground: Ground, layout: Dictionary, area: Rect2,
		occupied: Array[Rect2], picnic := false) -> void:
	var center := area.get_center()
	var choices: Array[Vector2] = []
	for street in Layout.GRID_X:
		if absf(center.x - street) < 87.0:
			var curb := 13.8 if street in Layout.NORTH_SOUTH_AVENUES else 7.65
			if street <= 1060 or center.y <= 360.0:
				choices.append(Vector2(street + signf(center.x - street) * curb, center.y))
	for street in Layout.GRID_Z:
		if street != -920 and absf(center.y - street) < 87.0 and (street < 520 or center.x < 1060):
			var curb := 15.2 if street in Layout.EAST_WEST_AVENUES else 8.05
			choices.append(Vector2(center.x, street + signf(center.y - street) * curb))
	choices.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return center.distance_squared_to(a) < center.distance_squared_to(b))
	for end: Vector2 in choices:
		var dir := (end - center).normalized()
		var start := center + dir * (area.size.dot(dir.abs()) * 0.5)
		var length := start.distance_to(end)
		if length < 7.0 or (end - start).dot(dir) <= 0.0:
			continue
		var cross := dir.orthogonal().abs() * 2.45
		var accessible := true
		for i in range(1, ceili(length / 3.0)):
			var point := start + dir * minf(i * 3.0, length - 3.65)
			var sample := Rect2(point - Vector2.ONE * 1.2, Vector2.ONE * 2.4)
			if not _clear(layout, sample):
				accessible = false
				break
		if not accessible:
			continue
		var width := (end - start).abs() + cross
		var path_area := Rect2((start + end - width) * 0.5, width)
		if _overlaps(path_area.grow(-1.0), occupied.slice(0, -1)):
			continue
		if picnic:
			ground.patch(path_area.get_center(), width, STONE, .22, 0, false, dir)
		else:
			ground.patch(path_area.get_center(), width, STONE, .173)
		occupied.append(path_area)
		ground.approaches += 1
		return


static func _market(ground: Ground, kit: Pieces, at: Vector2) -> void:
	for i in 3:
		var base := _base(ground, at + Vector2(i * 9.0 - 9.0, -4.7), 0.2)
		var tint: Color = [TEAL, RED, BLUE][i]
		kit.box(base + Vector3.UP * 1.48, Vector3(5.8, 3.52, 4.3), IVORY, true)
		kit.box(base + Vector3.UP * 3.33, Vector3(6.15, 0.27, 4.55), tint)
		kit.box(base + Vector3(0, 1.95, 2.17), Vector3(5.0, 1.26, 0.08), GLASS)
		kit.box(base + Vector3(0, 1.17, 2.31), Vector3(5.25, 0.16, 0.41), WOOD)
		for stripe in 11:
			kit.box(base + Vector3((stripe - 5) * 0.52, 2.73, 2.92),
				Vector3(0.52, 0.13, 1.67), tint if stripe % 2 == 0 else IVORY)
		kit.sign(["PRODUCE", "BAKERY", "ESPRESSO"][i], base + Vector3(0, 2.99, 2.19), 44, 0, 0.009)
		var table := _base(ground, at + Vector2(i * 9.0 - 9.0, 2.2), 0.22)
		kit.drum(table + Vector3.UP * 0.9, 1.52, 0.12, WOOD)
		kit.drum(table + Vector3.UP * 0.43, 0.15, 0.88, STEEL)
		kit.drum(table + Vector3.UP * 2.2, 0.11, 1.9, STEEL)
		kit.drum(table + Vector3.UP * 2.96, 3.5, 0.43, tint, true)
		_seat(ground, kit, at + Vector2(i * 9.0 - 9.0, 4.05))
		var counter := base + Vector3(0, 1.28, 2.4)
		for item in range(-2, 3):
			var crate := counter + Vector3(item * 0.63, 0.11, 0)
			kit.box(crate, Vector3(0.47, 0.29, 0.31), WOOD)
			kit.drum(crate + Vector3.UP * 0.17, 0.23, 0.16, [GREEN, OCHRE, RED][posmod(item + i, 3)])
	for z in [-0.8, 6.0]:
		var a := _base(ground, at + Vector2(-13.1, z), 0.2)
		var b := _base(ground, at + Vector2(13.1, z), 0.2)
		for point in [a, b]:
			kit.box(point + Vector3.UP * 2.08, Vector3(0.11, 4.16, 0.11), STEEL)
			kit.drum(point + Vector3.UP * 0.28, 1.12, 0.62, BRICK)
			kit.drum(point + Vector3.UP * 0.79, 1.14, 0.43, GREEN, true)
		var previous := a + Vector3.UP * 4.14
		for i in range(1, 13):
			var t := i / 12.0
			var bulb := a.lerp(b, t) + Vector3.UP * (4.14 - sin(t * PI) * 0.64)
			kit.beam(previous, bulb, 0.035, STEEL)
			kit.drum(bulb + Vector3.DOWN * 0.09, 0.115, 0.17, IVORY)
			previous = bulb


static func _court(ground: Ground, kit: Pieces, at: Vector2) -> void:
	ground.patch(at, Vector2(13.45, 6.1), BLUE, 0.25)
	for z in [-3.05, 0.0, 3.05]:
		ground.patch(at + Vector2(0, z), Vector2(13.5, 0.12), IVORY, 0.28)
	for x in [-6.72, -2.13, 2.13, 6.72]:
		ground.patch(at + Vector2(x, 0), Vector2(0.12, 6.12), IVORY, 0.28)
	var a := at + Vector2(0, -3.58)
	var b := at + Vector2(0, 3.58)
	for point in [a, b]:
		kit.box(_base(ground, point, 0.78), Vector3(0.14, 1.16, 0.14), STEEL)
	for lift in [0.35, 0.61, 0.87, 1.13]:
		kit.beam(_base(ground, a, lift), _base(ground, b, lift), 0.055, STEEL)
	for step in range(-8, 9):
		var point := at + Vector2(0, step * 0.4)
		kit.box(_base(ground, point, 0.74), Vector3(0.04, 0.78, 0.04), STEEL)
	_fence(ground, kit, at + Vector2(-10.5, -6.2), at + Vector2(10.5, -6.2), STEEL)
	for direction in [-1.0, 1.0]:
		_seat(ground, kit, at + Vector2(direction * 7.1, 5.6))


static func _garden(ground: Ground, kit: Pieces, at: Vector2) -> void:
	for x in [-8.0, 0.0, 8.0]:
		_bed(ground, kit, at + Vector2(x, -3.6))
		if x != 0.0:
			_bed(ground, kit, at + Vector2(x, 0))
			_seat(ground, kit, at + Vector2(x, 3.8))
	var base := _base(ground, at, 0.17)
	for x in [-2.2, 2.2]:
		for z in [-1.9, 1.9]:
			kit.box(base + Vector3(x, 1.36, z), Vector3(0.17, 2.9, 0.17), WOOD)
		kit.box(base + Vector3(x, 2.8, 0), Vector3(0.2, 0.23, 4.4), WOOD)
	for n in range(-4, 5):
		kit.box(base + Vector3(0, 2.96, n * 0.49), Vector3(5.2, 0.14, 0.17), WOOD)


static func _playground(ground: Ground, kit: Pieces, at: Vector2) -> void:
	var frame := _base(ground, at + Vector2(-4.3, -1.6), 0.22)
	for side in [-1.0, 1.0]:
		var origin := frame + Vector3(side * 3.1, 0, 0)
		for foot in [-1.0, 1.0]:
			kit.beam(origin + Vector3(0, -0.15, foot * 1.5),
				origin + Vector3.UP * 3.1, 0.14, TEAL)
	kit.beam(frame + Vector3(-3.1, 3.1, 0), frame + Vector3(3.1, 3.1, 0), 0.16, TEAL)
	for x in [-1.35, 1.35]:
		for side in [-1.0, 1.0]:
			kit.box(frame + Vector3(x + side * 0.33, 1.88, 0), Vector3(0.035, 2.39, 0.035), STEEL)
		kit.box(frame + Vector3(x, 0.68, 0), Vector3(0.73, 0.15, 0.3), WOOD)
	var sandbox := _base(ground, at + Vector2(5.5, -0.8), 0.15)
	kit.box(sandbox, Vector3(7.5, 0.37, 5), IVORY)
	for side in [-1.0, 1.0]:
		kit.box(sandbox + Vector3(0, 0.26, side * 2.43), Vector3(7.5, 0.24, 0.26), WOOD)
		kit.box(sandbox + Vector3(side * 3.62, 0.26, 0), Vector3(0.26, 0.24, 4.65), WOOD)
	_seat(ground, kit, at + Vector2(6.6, 4.05))
