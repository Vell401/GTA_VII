extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Buildings := preload("res://scripts/buildings/building_builder.gd")
const Intersections := preload("res://scripts/roads/intersection_details.gd")
const OYSTER := Color("#d6cfba")
const TIMBER := Color("#a38967")
const TEAL := Color("#25666a")
const RED := Color("#bd5739")
const DEEP_BLUE := Color("#30494f")
const PIER_X := -60.0
const PIER_START := -1053.0
const PIER_END := -1433.0
const PIER_FIRST_PILE_Z := -1419
const PIER_PILE_SPACING := 14
const PIER_PILE_OFFSET := 6.25
const PIER_BAYS := [Vector2(1, -1129), Vector2(-1, -1225), Vector2(1, -1321), Vector2(-1, -1393)]
const PIER_BAY_WIDTH := 10.8
const PIER_BAY_DEPTH := 4.4


class Pieces:
	var group: Node3D
	var kit: Dictionary = {}
	var colliders := StaticBody3D.new()

	func _init(parent: Node3D, title: String) -> void:
		group = Node3D.new()
		group.name = title
		parent.add_child(group)
		group.add_child(colliders)

	func box(center: Vector3, size: Vector3, color: Color, solid := false, direction := Vector3.ZERO) -> void:
		var axes := Basis.IDENTITY
		if not direction.is_zero_approx():
			var heading := direction.normalized()
			var up := Vector3.FORWARD if absf(heading.dot(Vector3.UP)) > 0.97 else Vector3.UP
			axes = Basis.looking_at(heading, up)
		var pose := Transform3D(axes.scaled_local(size), center)
		var key := [color, 0]
		if not kit.has(key):
			kit[key] = []
		kit[key].append(pose)
		if solid:
			var shape := BoxShape3D.new()
			shape.size = size
			var collision := CollisionShape3D.new()
			collision.shape = shape
			collision.transform = Transform3D(axes, center)
			colliders.add_child(collision)

	func beam(a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
		var along := b - a
		box((a + b) * 0.5, Vector3(thickness, thickness, along.length()), color, false, along)

	func drum(center: Vector3, width: float, height: float, color: Color, cap := false) -> void:
		var key := [color, 2 if cap else 1]
		if not kit.has(key):
			kit[key] = []
		kit[key].append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(width, height, width)), center))

	func sign(word: String, center: Vector3, points: int, rotation_y: float, pixel: float) -> void:
		var label := Label3D.new()
		label.text = word
		label.font_size = points
		label.pixel_size = pixel
		label.modulate = Color("#fff1d2")
		label.outline_size = 3
		label.outline_modulate = DEEP_BLUE
		label.position = center
		label.rotation.y = rotation_y
		group.add_child(label)

	func finish() -> void:
		for key: Array in kit:
			var mesh: PrimitiveMesh
			if key[1] == 0:
				var unit_box := BoxMesh.new()
				unit_box.size = Vector3.ONE
				mesh = unit_box
			else:
				var unit_drum := CylinderMesh.new()
				unit_drum.top_radius = 0.16 if key[1] == 2 else 0.5
				unit_drum.bottom_radius = 0.5
				unit_drum.height = 1.0
				unit_drum.radial_segments = 16
				unit_drum.rings = 0
				mesh = unit_drum
			var material := StandardMaterial3D.new()
			material.albedo_color = key[0]
			material.roughness = 0.83
			Surfaces.painted_prop(material)
			mesh.material = material
			var poses: Array = kit[key]
			var batch := MultiMesh.new()
			batch.mesh = mesh
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.instance_count = poses.size()
			for i in poses.size():
				batch.set_instance_transform(i, poses[i])
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = batch
			group.add_child(instance)


static func build(parent: Node3D, layout: Dictionary) -> void:
	var scene := Node3D.new()
	scene.name = "Landmarks"
	parent.add_child(scene)
	_plazas(scene, layout.plazas)
	Intersections.build(scene, layout.crossings)
	_foundations(scene, layout.lots)
	_pier(scene)
	_beach(scene)
	_docks(scene)
	_lighthouse(scene)
	_overlook(scene)
	_interchange_signs(scene)


static func _plazas(parent: Node3D, plazas: Array) -> void:
	var material := Surfaces.plazas()
	for plaza: Dictionary in plazas:
		var center: Vector2 = plaza.center
		var garden: bool = plaza.kind == "garden"
		var tiles := SurfaceTool.new()
		tiles.begin(Mesh.PRIMITIVE_TRIANGLES)
		tiles.set_material(material)
		var width: float = plaza.width
		var depth: float = plaza.depth
		const COUNT := 18
		for iz in COUNT:
			for ix in COUNT:
				var tint := 0.9 + (posmod(ix * 41 - iz * 37, 17) / 17.0) * 0.16
				var on_path := ix in [0, 8, 9, 17] or iz in [0, 8, 9, 17]
				var color := Color("#c7bca7") if (ix + iz) % 4 == 0 else Color("#b7ad9c")
				if not garden and on_path:
					color = Color("#cfba9f")
				if garden and not on_path:
					color = Color("#8eaa6c")
				var a := center + Vector2(ix / float(COUNT) - 0.5, iz / float(COUNT) - 0.5) * Vector2(width, depth)
				var b := a + Vector2(width, depth) / COUNT
				for v in [a, Vector2(b.x, a.y), Vector2(a.x, b.y), Vector2(b.x, a.y), b, Vector2(a.x, b.y)]:
					tiles.set_color(Color(color.r * tint, color.g * tint, color.b * tint))
					tiles.set_normal(Vector3.UP)
					tiles.add_vertex(Vector3(v.x, Terrain.height_at(v.x, v.y) + 0.15, v.y))
		var node := MeshInstance3D.new()
		node.mesh = tiles.commit()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


static func _foundations(parent: Node3D, lots: Array) -> void:
	var pieces := Pieces.new(parent, "HillsideFoundations")
	for lot: Dictionary in lots:
		var ordinary := Buildings.is_ordinary_midrise(lot)
		if lot.foundation < (0.22 if ordinary else 0.70):
			continue
		var p: Vector3 = lot.position
		var depth := float(lot.foundation) + 0.34
		var front := Basis(Vector3.UP, lot.rotation) * Vector3.FORWARD
		var footprint := Buildings.MIDRISE_FOOTPRINT - Vector2.ONE * 0.001 if ordinary else Vector2.ONE * 0.98
		var color := Color("#82786c") if ordinary else Color("#aaa392")
		pieces.box(p - Vector3.UP * (depth * 0.5 - 0.015),
				Vector3(lot.width * footprint.x, depth, lot.depth * footprint.y), color, true, front)
	pieces.finish()


static func pier_height() -> float:
	return Terrain.height_at(PIER_X, PIER_START) + 0.22


static func place_pier_lanterns(props: Array) -> void:
	var top := pier_height()
	for z in range(int(PIER_END) + 4, int(PIER_START) - 2, 24):
		for side: float in [-1, 1]:
			props.append({"kind": "pier_lantern", "position": Vector3(PIER_X + side * 7.7, top, z),
				"rotation": side * PI * 0.5, "scale": 0.61})
	for bay: Vector2 in PIER_BAYS:
		var rail := PIER_X + bay.x * (7.7 + PIER_BAY_DEPTH)
		props.append({"kind": "pier_lantern", "position": Vector3(rail, top, bay.y),
			"rotation": bay.x * PI * 0.5, "scale": 0.56})


static func _pier(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "PalomaPier")
	const X := PIER_X
	const START := PIER_START
	const END := PIER_END
	var top := pier_height()
	pieces.box(Vector3(X, top - 0.32, (START + END) * 0.5), Vector3(15.8, 0.64, START - END), TIMBER, true)
	pieces.box(Vector3(X, top - 0.34, END - 14.0), Vector3(52, 0.70, 38), TIMBER, true)
	var finish := Surfaces.timber(true)
	var landing := END + 5.0
	# Compatibility limits lights per mesh. Sections keep the closest fixtures
	# affecting the boardwalk, with continuous world-space plank coordinates.
	const DECK_SECTIONS := 16
	var section_length := (START - landing) / DECK_SECTIONS
	for i in DECK_SECTIONS:
		var z := START - (i + 0.5) * section_length
		_pier_surface(pieces.group, Vector3(X, top + 0.007, z), Vector2(15.8, section_length), finish)
	_pier_surface(pieces.group, Vector3(X, top + 0.017, END - 14.0), Vector2(52.0, 38.0), finish)
	for z in range(PIER_FIRST_PILE_Z, int(START) - 5, PIER_PILE_SPACING):
		for dx in [-PIER_PILE_OFFSET, PIER_PILE_OFFSET]:
			pieces.drum(Vector3(X + dx, (top - 14.0) * 0.5, z), 1.05, top + 14.0, DEEP_BLUE)
		pieces.box(Vector3(X, top - 0.73, z), Vector3(18, 0.85, 1.0), DEEP_BLUE)
	for side: float in [-1, 1]:
		var rail_x := X + side * 7.7
		var from := START - 2.0
		for bay: Vector2 in PIER_BAYS:
			if bay.x != side:
				continue
			var lip := PIER_BAY_WIDTH * 0.5
			_pier_rail(pieces, Vector2(rail_x, from), Vector2(rail_x, bay.y + lip), top)
			_pier_bay(pieces, bay.y, rail_x, side, top, finish)
			from = bay.y - lip
		_pier_rail(pieces, Vector2(rail_x, from), Vector2(rail_x, END + 4.0), top)
		for z in [END + 3.0, END - 30.0]:
			pieces.drum(Vector3(X + side * 21.0, (top - 16.0) * 0.5, z), 1.45, top + 16.0, DEEP_BLUE)
	var shelter_z := END - 11.0
	for x in [-12.0, 12.0]:
		for z in [-6.5, 6.5]:
			pieces.box(Vector3(X + x, top + 2.35, shelter_z + z), Vector3(0.38, 4.7, 0.38), TEAL, true)
	for index in range(-6, 7):
		var y := 4.63 + 1.26 * cos(index / 6.0 * PI * 0.55)
		pieces.box(Vector3(X + index * 2.0, top + y, shelter_z),
				Vector3(1.95, 0.24, 15.5), OYSTER if index % 2 == 0 else TEAL)
	pieces.box(Vector3(X, top + 3.8, START - 3.0), Vector3(12.3, 1.07, 0.45), TEAL)
	for dx in [-5.64, 5.64]:
		pieces.box(Vector3(X + dx, top + 1.9, START - 3.0), Vector3(0.35, 3.8, 0.35), OYSTER, true)
	pieces.sign("PALOMA PIER", Vector3(X, top + 3.8, START - 2.76), 45, 0.0, 0.025)
	pieces.sign("PALOMA PIER", Vector3(X, top + 3.8, START - 3.24), 45, PI, 0.025)
	pieces.finish()


static func _pier_rail(pieces: Pieces, a: Vector2, b: Vector2, floor_y: float) -> void:
	var center := (a + b) * 0.5
	var direction := Vector3(b.x - a.x, 0, b.y - a.y)
	var length := direction.length()
	pieces.box(Vector3(center.x, floor_y + 1.03, center.y), Vector3(0.19, 0.20, length + 0.11), TEAL, true, direction)
	pieces.box(Vector3(center.x, floor_y + 0.54, center.y), Vector3(0.092, 0.082, length + 0.074), OYSTER, false, direction)
	var posts := ceili(length / 5.6)
	for i in posts:
		var at := a.lerp(b, (i + 0.5) / posts)
		pieces.box(Vector3(at.x, floor_y + 0.54, at.y), Vector3(0.19, 1.10, 0.19), OYSTER)


static func _pier_bay(pieces: Pieces, z: float, inner: float, side: float, top: float,
		finish: ShaderMaterial) -> void:
	var outer := inner + side * PIER_BAY_DEPTH
	var center := (inner + outer) * 0.5
	var lip := PIER_BAY_WIDTH * 0.5
	var deck_size := Vector2(PIER_BAY_DEPTH - 0.20, PIER_BAY_WIDTH)
	var deck_x := center + side * 0.10
	pieces.box(Vector3(deck_x, top - 0.25, z), Vector3(deck_size.x, 0.50, deck_size.y), TIMBER, true)
	_pier_surface(pieces.group, Vector3(deck_x, top + 0.007, z), deck_size, finish)
	_pier_rail(pieces, Vector2(outer, z - lip), Vector2(outer, z + lip), top)
	var pile_index := roundi((z - PIER_FIRST_PILE_Z) / PIER_PILE_SPACING)
	var pile_z := PIER_FIRST_PILE_Z + pile_index * PIER_PILE_SPACING
	var pile_x := PIER_X + side * PIER_PILE_OFFSET
	var anchor := Vector3(pile_x + side * 0.38, top - 3.0, pile_z)
	pieces.box(anchor, Vector3(0.47, 0.46, 0.82), DEEP_BLUE)
	for edge: float in [-1, 1]:
		var end := z + edge * lip
		_pier_rail(pieces, Vector2(inner, end), Vector2(outer, end), top)
		pieces.box(Vector3(outer, top + 0.535, end), Vector3(0.21, 1.12, 0.21), OYSTER)
		var bracket := z + edge * 3.95
		pieces.beam(anchor, Vector3(outer, top - 0.31, bracket), 0.36, DEEP_BLUE)
		pieces.beam(Vector3(inner - side * 1.04, top - 0.40, bracket),
			Vector3(outer, top - 0.40, bracket), 0.42, DEEP_BLUE)
	var bench := Vector3(outer - side * 0.94, top, z + 2.90)
	for end: float in [-0.87, 0.87]:
		pieces.box(bench + Vector3(0, 0.19, end), Vector3(0.41, 0.38, 0.15), DEEP_BLUE)
	for slat in 4:
		pieces.box(bench + Vector3((slat - 1.5) * 0.115, 0.43, 0), Vector3(0.103, 0.095, 2.17), TIMBER)
	var post := Vector3(outer - side * 0.81, top, z - 2.48)
	pieces.drum(post + Vector3.UP * 0.54, 0.21, 1.08, DEEP_BLUE)
	pieces.drum(post + Vector3.UP * 0.026, 0.36, 0.052, DEEP_BLUE)
	pieces.box(post + Vector3(side * 0.12, 1.15, 0), Vector3(0.47, 0.24, 0.35), TEAL)
	pieces.box(post + Vector3(side * 0.12, 1.29, 0), Vector3(0.49, 0.055, 0.36), OYSTER)
	for lens: float in [-0.095, 0.095]:
		pieces.box(post + Vector3(-side * 0.14, 1.17, lens), Vector3(0.09, 0.11, 0.13), DEEP_BLUE)


static func _pier_surface(parent: Node3D, at: Vector3, size: Vector2, material: ShaderMaterial) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = material
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.position = at
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)


static func _beach(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "PalomaBeachPark")
	for center in [Vector2(264, -1100), Vector2(563, -1109), Vector2(-495, -1114)]:
		var y := Terrain.height_at(center.x, center.y) + 0.15
		pieces.box(Vector3(center.x, y - 0.20, center.y), Vector3(23.0, 0.40, 13.0), OYSTER, true)
		for dx in [-9.7, 9.7]:
			for dz in [-4.6, 4.6]:
				pieces.drum(Vector3(center.x + dx, y + 2.4, center.y + dz), 0.24, 4.8, TEAL)
			pieces.box(Vector3(center.x + dx, y + 4.65, center.y), Vector3(0.30, 0.34, 10.1), TEAL)
		for i in range(-8, 9):
			pieces.box(Vector3(center.x + i * 1.19, y + 4.8, center.y),
					Vector3(0.70, 0.24, 10.4), TEAL if i % 5 != 0 else OYSTER)
		for dx in [-5.6, 5.6]:
			pieces.box(Vector3(center.x + dx, y + 0.50, center.y - 3.2), Vector3(5.5, 0.25, 0.75), TIMBER)
	var x := -428.0
	var z := -1038.0
	var y := Terrain.height_at(x, z)
	pieces.box(Vector3(x, y + 2.3, z), Vector3(28, 4.75, 12.4), Color("#e8bf83"), true)
	pieces.box(Vector3(x, y + 4.89, z), Vector3(30.3, 0.55, 14.4), TEAL)
	pieces.box(Vector3(x, y + 2.05, z + 6.22), Vector3(19.2, 2.1, 0.22), DEEP_BLUE)
	pieces.box(Vector3(x, y + 2.17, z - 6.22), Vector3(19.2, 2.0, 0.22), DEEP_BLUE)
	for dx in [-8.7, -4.3, 0, 4.3, 8.7]:
		pieces.box(Vector3(x + dx, y + 2.0, z + 6.42), Vector3(0.16, 2.27, 0.16), OYSTER)
		pieces.box(Vector3(x + dx, y + 2.0, z - 6.42), Vector3(0.16, 2.27, 0.16), OYSTER)
	pieces.sign("PALOMA BEACH CLUB", Vector3(x, y + 3.70, z + 6.3), 44, 0, 0.016)
	pieces.sign("PALOMA BEACH CLUB", Vector3(x, y + 3.70, z - 6.3), 44, PI, 0.016)
	pieces.finish()


static func _docks(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "EastBasinTerminal")
	const X := 1610.0
	const Z := -861.0
	var floor_y := maxf(4.25, Terrain.height_at(X, Z + 18.0) + 0.85)
	pieces.box(Vector3(X, floor_y - 1.15, Z), Vector3(202.0, 2.3, 70.0), Color("#b1ac9c"), true)
	pieces.box(Vector3(X + 41.0, floor_y - 1.19, Z - 87.0), Vector3(45.0, 2.38, 113.0),
			Color("#acaa9d"), true)
	for x_value in [1570.0, 1679.0]:
		var x: float = x_value
		var up := Vector3(x, floor_y, Z + 34.0)
		var down := Vector3(x, Terrain.height_at(x, -805) + 0.13, -805)
		pieces.box((up + down) * 0.5 - Vector3.UP * 0.20, Vector3(11, 0.39, up.distance_to(down) + 0.8),
				Color("#9b9d92"), true, down - up)
	for z in range(-990, -890, 18):
		for x in [X + 24.0, X + 58.0]:
			pieces.drum(Vector3(x, (floor_y - 11.0) * 0.5, z), 2.65, floor_y + 11.0, DEEP_BLUE)
	for x in range(-94, 101, 12):
		pieces.box(Vector3(X + x, floor_y + 0.036, Z - 31), Vector3(5.5, 0.065, 0.77), Color("#e8bd54"))
		if x % 24 == -22 or x % 24 == 2:
			pieces.drum(Vector3(X + x, floor_y + 0.45, Z - 32.8), 0.6, 0.9, TEAL)
	for row in range(3):
		for column in range(8):
			var tone: Color = [TEAL, RED, Color("#dcaa4f"), Color("#5d7a93"), Color("#e1ded1")][(row * 3 + column) % 5]
			var at := Vector3(X - 74.0 + column * 17.0, floor_y + 1.35, Z + 10.0 + row * 5.1)
			_container(pieces, at, tone)
			if (column + row) % 3 == 0:
				_container(pieces, at + Vector3.UP * 2.68, RED if row == 1 else TEAL)
	_crane(pieces, Vector3(X - 65.0, floor_y, Z - 20.0), RED, -22.0)
	_crane(pieces, Vector3(X + 41.0, floor_y, Z - 80.0), TEAL, -27.0)
	pieces.box(Vector3(X - 67, floor_y + 0.9, Z + 34), Vector3(20, 1.8, 0.36), DEEP_BLUE)
	pieces.sign("EAST BASIN  /  TERMINAL 01", Vector3(X - 67, floor_y + 0.94, Z + 34.21), 42, 0.0, 0.017)
	pieces.finish()


static func _container(pieces: Pieces, at: Vector3, tone: Color) -> void:
	pieces.box(at, Vector3(13.0, 2.66, 2.64), tone, true)
	var rim := tone.darkened(0.24)
	for side in [-1, 1]:
		for offset in range(-6, 7):
			pieces.box(at + Vector3(offset * 0.97, 0, side * 1.34), Vector3(0.105, 2.35, 0.105), rim)
		pieces.box(at + Vector3(0, 1.23, side * 1.35), Vector3(13.1, 0.12, 0.12), rim)
		pieces.box(at + Vector3(0, -1.23, side * 1.35), Vector3(13.1, 0.12, 0.12), rim)


static func _crane(pieces: Pieces, at: Vector3, color: Color, reach: float) -> void:
	for side in [-1, 1]:
		var x: float = side * 8.0
		for z in [-6.0, 6.0]:
			var lower := at + Vector3(x, 0, z)
			var upper := at + Vector3(side * 4.7, 33.0, z * 0.62)
			pieces.beam(lower, upper, 1.18, color)
			pieces.box(lower + Vector3.UP * 0.63, Vector3(3.1, 1.25, 2.1), DEEP_BLUE)
			pieces.beam(upper, at + Vector3(-side * 4.7, 33.0, z * 0.62), 0.9, color)
		var boom_tip := at + Vector3(x * 0.34, 41.0, reach)
		var boom_tail := at + Vector3(x * 0.34, 34.0, 12.0)
		pieces.beam(boom_tail, boom_tip, 1.2, color)
		pieces.beam(boom_tail + Vector3.UP * 2.6, boom_tip + Vector3.UP * 2.6, 0.64, color)
		for n in range(8):
			var lower := boom_tail.lerp(boom_tip, n / 8.0)
			var upper := boom_tail.lerp(boom_tip, (n + 1.0) / 8.0) + Vector3.UP * 2.6
			pieces.beam(lower, upper, 0.42, color)
	pieces.box(at + Vector3(1.75, 32.6, -6.0), Vector3(3.8, 2.25, 2.9), DEEP_BLUE)
	var hook := at + Vector3(0, 41, reach + 6.5)
	pieces.box(hook - Vector3.UP * 10.0, Vector3(0.09, 20.0, 0.09), DEEP_BLUE)
	pieces.box(hook - Vector3.UP * 20.0, Vector3(3.4, 0.66, 1.25), Color("#e2af47"))


static func _lighthouse(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "CedarPointLight")
	var x := -1999.0
	var z := -1112.0
	var y := Terrain.height_at(x, z)
	pieces.drum(Vector3(x, y - 0.3, z), 13.0, 2.25, Color("#a4a89e"))
	pieces.drum(Vector3(x, y + 6.6, z), 7.15, 13.2, OYSTER)
	pieces.drum(Vector3(x, y + 13.8, z), 8.9, 1.28, RED)
	pieces.drum(Vector3(x, y + 16.03, z), 5.7, 3.24, Color("#60828a"))
	for i in 12:
		var angle := i * TAU / 12.0
		var p := Vector3(cos(angle), 0, sin(angle))
		pieces.box(Vector3(x, y + 16.03, z) + p * 2.78, Vector3(0.16, 3.36, 0.16), OYSTER)
	pieces.drum(Vector3(x, y + 18.45, z), 6.8, 1.65, TEAL, true)
	pieces.drum(Vector3(x, y + 20.11, z), 0.25, 2.2, DEEP_BLUE)
	pieces.box(Vector3(x, y + 5.5, z), Vector3(4.5, 11.0, 4.5), OYSTER, true)
	pieces.finish()


static func _overlook(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "MiradorOverlook")
	var center := Vector3(-1562, 0, 558)
	center.y = Terrain.height_at(center.x, center.z) + 0.35
	pieces.box(center - Vector3.UP * 0.65, Vector3(24, 1.3, 10), Color("#b2a08a"), true)
	pieces.box(center + Vector3(0, 0.57, -4.7), Vector3(24, 1.13, 0.34), Color("#d5c9ae"), true)
	pieces.box(center + Vector3(0, 0.56, -4.7), Vector3(23.9, 0.20, 0.52), TEAL)
	for dx in [-9.0, -3.0, 3.0, 9.0]:
		pieces.drum(center + Vector3(dx, 0.64, -4.45), 0.54, 1.27, OYSTER)
	pieces.finish()


static func _interchange_signs(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "BaylineGantrySigns")
	for x_value in [1103.0, 1666.0]:
		var x: float = x_value
		var y := Terrain.height_at(x, 990.0)
		for z in [971.7, 1008.3]:
			var base := Terrain.height_at(x, z) - 0.1
			var height := y + 8.25 - base
			pieces.box(Vector3(x, base + height * 0.5, z), Vector3(0.57, height, 0.57),
					Color("#80908f"), true)
		pieces.box(Vector3(x, y + 8.4, 990), Vector3(0.56, 0.53, 37.2), Color("#859493"))
		for sign_side in [-1, 1]:
			var z: float = 990.0 + sign_side * 7.8
			var facing: float = PI * 0.5 * sign_side
			var name := "EAST BASIN  →" if sign_side < 0 else "←  LUMA CENTER"
			pieces.box(Vector3(x, y + 8.36, z), Vector3(0.23, 1.84, 11.6), Color("#22584d"))
			pieces.sign(name, Vector3(x + sign_side * 0.131, y + 8.35, z), 48, facing, 0.019)
	pieces.finish()
