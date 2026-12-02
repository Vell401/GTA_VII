extends RefCounted

const Pieces := preload("res://scripts/world/landmarks.gd").Pieces
const Terrain := preload("res://scripts/world/terrain.gd")
const Streetscape := preload("res://scripts/streetscape/streetscape_builder.gd")
const Streamer := preload("res://scripts/world/city_streamer.gd")

enum Item { PRODUCE, BREAD, BOOKS, RECORDS, FLOWERS, POTTERY, TABLE, PARASOL, MARKET_BOARD, CAFE_BOARD, BOOK_BOARD }
const DISPLAY_DISTANCE := 198.0
const DISPLAY_CELL := 96.0
const DISPLAY := [Item.TABLE, Item.BOOKS, Item.POTTERY, Item.FLOWERS, Item.BREAD, Item.BOOKS,
	Item.TABLE, Item.RECORDS, Item.PRODUCE]
const CEDAR := Color("#a2724e")
const BIRCH := Color("#cfad7d")
const DARK_WOOD := Color("#694b37")
const INK := Color("#304746")
const SAGE := Color("#678477")
const CREAM := Color("#e8dac0")
const CLAY := Color("#a65d44")
const GOLD := Color("#cd9550")
const LEAF := Color("#476b4d")
const METAL := Color("#697978")
const JACKETS := [Color("#ac594b"), Color("#bf984d"), Color("#526e81"), Color("#488578"), CREAM, INK]

var batches: Dictionary = {}
var plants: Array[Dictionary] = []
var obstacles: Dictionary = {}


# Assemble a fixture once with the same primitives as the permanent city pieces.
# All colours and lettering are baked into one surface per model, shared by every shop.
class Fixture extends Pieces:
	var extra: Array = []
	var cloth: Array = []

	func oval(at: Vector3, size: Vector3, tint: Color, tilt := 0.0) -> void:
		var axes := Basis(Vector3.RIGHT, tilt).scaled_local(size)
		kit.get_or_add([tint, 3], []).append(Transform3D(axes, at))

	func words(value: String, at: Vector3, width: float, height: float, tint: Color) -> void:
		var lettering := TextMesh.new()
		lettering.font = ThemeDB.fallback_font
		lettering.text = value
		lettering.depth = 0.0
		var bounds := lettering.get_aabb()
		if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
			return
		var scale_value := minf(width / bounds.size.x, height / bounds.size.y)
		var axes := Basis.from_scale(Vector3.ONE * scale_value)
		extra.append([lettering, Transform3D(axes, at - axes * bounds.get_center()), tint])

	func bake() -> ArrayMesh:
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE
		var cylinder := CylinderMesh.new()
		cylinder.height = 1.0
		cylinder.top_radius = 0.5
		cylinder.bottom_radius = 0.5
		cylinder.radial_segments = 12
		cylinder.rings = 0
		var tapered: CylinderMesh = cylinder.duplicate()
		tapered.top_radius = 0.16
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 8
		sphere.rings = 3
		var sources := []
		for primitive: PrimitiveMesh in [cube, cylinder, tapered, sphere]:
			sources.append(primitive.surface_get_arrays(0))
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for key: Array in kit:
			for pose: Transform3D in kit[key]:
				_append(surface, sources[key[1]], pose, key[0])
		for label: Array in extra:
			_append(surface, label[0].surface_get_arrays(0), label[1], label[2])
		for panel: Array in cloth:
			var normal: Vector3 = (panel[2] - panel[0]).cross(panel[1] - panel[0]).normalized()
			surface.set_color(panel[3])
			surface.set_normal(normal)
			for index: int in [0, 1, 2]:
				surface.add_vertex(panel[index])
			surface.set_normal(-normal)
			for index: int in [0, 2, 1]:
				surface.add_vertex(panel[index])
		surface.index()
		var finish := StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		finish.roughness = 0.76
		surface.set_material(finish)
		return surface.commit()

	func _append(surface: SurfaceTool, arrays: Array, pose: Transform3D, tint: Color) -> void:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var normal_basis := pose.basis.inverse().transposed()
		surface.set_color(tint)
		for index in indices:
			surface.set_normal((normal_basis * normals[index]).normalized())
			surface.add_vertex(pose * vertices[index])


func place(kit: Pieces, item: Item, point: Vector2, heading: float, lift := 0.151) -> void:
	var at := Vector3(point.x, Terrain.surface_at(point.x, point.y) + lift, point.y)
	var pose := Transform3D(Basis(Vector3.UP, heading), at)
	var sector := Vector2i((point / DISPLAY_CELL).floor())
	batches.get_or_add([sector, item], []).append(pose)
	# One shared box covers the stock or pedestal. Chair legs, displays and china stay visual.
	if not obstacles.has(item):
		var size := Vector3(2.77, 0.80, 0.95)
		match item:
			Item.BOOKS, Item.RECORDS: size = Vector3(1.95, 1.10, 0.64)
			Item.FLOWERS, Item.POTTERY: size = Vector3(2.20, 0.74, 0.78)
			Item.TABLE, Item.PARASOL: size = Vector3(0.75, 0.72, 0.65)
			Item.MARKET_BOARD, Item.CAFE_BOARD, Item.BOOK_BOARD: size = Vector3(0.58, 0.94, 0.38)
		var shape := BoxShape3D.new()
		shape.size = size
		obstacles[item] = shape
	var shape: BoxShape3D = obstacles[item]
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = pose.translated_local(Vector3.UP * shape.size.y * 0.5)
	kit.colliders.add_child(collider)


func plant(kind: String, point: Vector2, lift: float, size: float, variant: int, rotation: float) -> void:
	plants.append({"kind": kind, "position": Vector3(point.x, Terrain.surface_at(point.x, point.y) + lift, point.y),
		"scale": size, "rotation": rotation, "variant": variant})


func finish(parent: Node3D, streamer: Streamer = null) -> void:
	var models := {}
	var scratch := Node3D.new()
	for key: Array in batches:
		var item: Item = key[1]
		if not models.has(item):
			var fixture := Fixture.new(scratch, "ShopFixture")
			match item:
				Item.PRODUCE, Item.BREAD: _grocer(fixture, item == Item.BREAD)
				Item.BOOKS, Item.RECORDS: _bookstall(fixture, item == Item.RECORDS)
				Item.POTTERY, Item.FLOWERS: _worktable(fixture, item == Item.FLOWERS)
				Item.TABLE, Item.PARASOL: _table(fixture, item == Item.PARASOL)
				_: _board(fixture, item)
			var model := fixture.bake()
			model.resource_name = "ShopFixture_" + Item.keys()[item]
			models[item] = model
			fixture.group.free()
		var poses: Array = batches[key]
		var sector: Vector2i = key[0]
		var name := "Shop_%d_%d_%s" % [sector.x, sector.y, Item.keys()[item]]
		if streamer:
			for pose: Transform3D in poses:
				streamer.register_instance(name, models[item], pose, DISPLAY_DISTANCE)
			continue
		var batch := MultiMesh.new()
		batch.mesh = models[item]
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
		var instance := MultiMeshInstance3D.new()
		instance.name = name
		instance.multimesh = batch
		instance.visibility_range_end = DISPLAY_DISTANCE
		instance.visibility_range_end_margin = 16.0
		parent.add_child(instance)
	scratch.free()
	_planting(parent, streamer)


func _planting(parent: Node3D, streamer: Streamer) -> void:
	if not streamer:
		Streetscape.build(parent, plants)
		return
	var trees: Array = []
	var models := {}
	for placement: Dictionary in plants:
		if placement.kind == "tree":
			trees.append(placement)
			continue
		var key := "ShopPlant_%s_%d" % [placement.kind, placement.variant]
		if not models.has(key):
			var mesh: Mesh = Streetscape.new()._model(placement.kind, placement.variant).mesh
			mesh.resource_name = key
			models[key] = mesh
		var at: Vector3 = placement.position
		var axes := Basis(Vector3.UP, placement.rotation).scaled(Vector3.ONE * float(placement.scale))
		var cell := Vector2i((Vector2(at.x, at.z) / DISPLAY_CELL).floor())
		streamer.register_instance("%s_%d_%d" % [key, cell.x, cell.y], models[key],
			Transform3D(axes, at), DISPLAY_DISTANCE)
	Streetscape.build(parent, trees)


static func _crate(p: Fixture, at: Vector3, width: float) -> void:
	p.box(at, Vector3(width, 0.055, 0.49), DARK_WOOD)
	for z: float in [-0.235, 0.235]:
		for y: float in [0.062, 0.142]:
			p.box(at + Vector3(0, y, z), Vector3(width, 0.062, 0.034), BIRCH)
	for side: int in [-1, 1]:
		p.box(at + Vector3(side * (width * 0.5 - 0.023), 0.091, 0),
			Vector3(0.046, 0.20, 0.49), CEDAR)


static func _grocer(p: Fixture, bread: bool) -> void:
	for x: float in [-1.34, 1.34]:
		for z: float in [-0.44, 0.42]:
			var height := 1.55 if z < 0.0 else 0.64
			p.box(Vector3(x, height * 0.5 - 0.025, z), Vector3(0.087, height + 0.05, 0.087), INK)
		p.beam(Vector3(x, 0.52, 0.43), Vector3(x, 1.02, -0.44), 0.074, INK)
	p.box(Vector3(0, 0.25, -0.44), Vector3(2.76, 0.11, 0.065), CEDAR)
	p.box(Vector3(0, 1.51, -0.44), Vector3(2.87, 0.26, 0.087), CLAY if bread else INK)
	p.words("MORNING BAKE" if bread else "VALLEY PRODUCE", Vector3(0, 1.51, -0.39), 2.27, 0.145, CREAM)
	for row in 2:
		var y := 0.55 + row * 0.36
		var z := 0.25 - row * 0.52
		p.box(Vector3(0, y - 0.053, z), Vector3(2.90, 0.095, 0.53), CEDAR)
		for col in 3:
			var at := Vector3((col - 1) * 0.95, y, z)
			_crate(p, at, 0.90)
			if bread:
				for i in (3 if row == 1 else 4):
					var loaf := at + Vector3((i - (1.0 if row == 1 else 1.5)) * (0.25 if row == 1 else 0.20),
						0.27 if row == 1 else 0.16, sin(i * 2.0 + col) * 0.027)
					var dims := Vector3(0.15, 0.62, 0.16) if row == 1 else Vector3(0.19, 0.18, 0.29)
					p.oval(loaf, dims, GOLD.lightened((i % 3) * 0.07), -0.31 if row == 1 else 0.04)
					for score in 2:
						var mark := Vector3(0, 0.02 + score * 0.11, 0.077 - score * 0.037) if row == 1 \
							else Vector3(0.01, 0.078, -0.051 + score * 0.105)
						p.oval(loaf + mark, Vector3(0.078, 0.016, 0.025), BIRCH, 0.15)
			else:
				var fruit: Color = [Color("#e99540"), Color("#799050"), Color("#be5942")][col]
				for i in 2:
					for j in 4:
						var piece := at + Vector3((j - 1.5) * 0.187 + sin(j + col) * 0.014,
							0.17 + (j % 2) * 0.027, (i - 0.5) * 0.18)
						p.oval(piece, Vector3(0.178, 0.16 + col % 2 * 0.045, 0.172),
							fruit.lightened(((i + j) % 3) * 0.065), sin(j + i))
			p.box(at + Vector3(0.24, 0.14, 0.264), Vector3(0.22, 0.10, 0.018), CREAM)


static func _bookstall(p: Fixture, records: bool) -> void:
	for x: float in [-0.93, 0.93]:
		p.beam(Vector3(x, -0.045, 0.38), Vector3(x, 1.60, -0.22), 0.072, CEDAR)
		p.beam(Vector3(x, -0.045, -0.39), Vector3(x, 1.57, -0.22), 0.072, CEDAR)
	p.box(Vector3(0, 1.56, -0.21), Vector3(2.02, 0.20, 0.083), INK if records else SAGE)
	p.words("NEW RELEASES" if records else "STAFF PICKS", Vector3(0, 1.56, -0.162), 1.59, 0.12, CREAM)
	for shelf in 3:
		var y := 0.31 + shelf * 0.39
		var z := 0.28 - shelf * 0.16
		p.box(Vector3(0, y, z), Vector3(1.97, 0.073, 0.31), BIRCH)
		p.box(Vector3(0, y + 0.065, z + 0.135), Vector3(1.97, 0.073, 0.049), CEDAR)
		for i in 5:
			var x := (i - 2) * 0.364
			var w := 0.327 if records else (0.205 + ((i + shelf) % 3) * 0.030)
			var h := 0.322 if records else (0.27 + ((i * 3 + shelf) % 5) * 0.020)
			var cover := Vector3(x, y + h * 0.5 + 0.039, z - 0.012)
			var tint: Color = JACKETS[(i + shelf * 3) % JACKETS.size()]
			p.box(cover, Vector3(w, h, 0.075), tint)
			p.box(cover + Vector3(-w * 0.43, 0, 0.042), Vector3(0.019, h, 0.012), DARK_WOOD)
			p.box(cover + Vector3(0.018, h * 0.18, 0.044), Vector3(w * 0.65, 0.018, 0.010), CREAM)
			if records:
				p.oval(cover + Vector3(0.018, -0.046, 0.044), Vector3(0.16, 0.16, 0.020), INK)
				p.oval(cover + Vector3(0.018, -0.046, 0.055), Vector3(0.053, 0.053, 0.012), GOLD)
			elif (i + shelf) % 2 == 0:
				p.box(cover + Vector3(0.022, -0.030, 0.045), Vector3(w * 0.45, h * 0.23, 0.011), GOLD)


static func _worktable(p: Fixture, flowers: bool) -> void:
	for x: float in [-1.01, 1.01]:
		for z: float in [-0.30, 0.30]:
			p.box(Vector3(x, 0.36, z), Vector3(0.083, 0.82, 0.083), SAGE)
	for y: float in [0.29, 0.77]:
		p.box(Vector3(0, y, 0), Vector3(2.29, 0.095, 0.82), CEDAR)
		for i in 5:
			var at := Vector3((i - 2) * 0.43, y + 0.07, sin(i + y) * 0.105)
			var h := 0.21 + (i % 3) * 0.066
			var tint: Color = [CLAY, SAGE, CREAM][i % 3]
			p.drum(at + Vector3.UP * 0.032, 0.18, 0.073, tint)
			p.oval(at + Vector3.UP * (h * 0.52), Vector3(0.30, h, 0.30), tint)
			p.drum(at + Vector3.UP * h, 0.20, 0.065, tint)
			p.drum(at + Vector3.UP * (h + 0.035), 0.15, 0.008, DARK_WOOD)
			if flowers and y > 0.5:
				for stem in 5:
					var top := at + Vector3(cos(stem * 2.4) * 0.15, h + 0.35 + (stem % 3) * 0.11,
						sin(stem * 2.4) * 0.12)
					p.beam(at + Vector3.UP * h, top, 0.018, LEAF)
					var bloom: Color = [CREAM, GOLD, CLAY][i % 3]
					for petal in 4:
						p.oval(top + Vector3(cos(petal * PI * 0.5) * 0.04, 0, sin(petal * PI * 0.5) * 0.04),
							Vector3(0.085, 0.042, 0.085), bloom)


static func _table(p: Fixture, umbrella: bool) -> void:
	p.drum(Vector3.UP * 0.057, 0.53, 0.105, INK)
	p.drum(Vector3.UP * 0.405, 0.12, 0.70, INK)
	p.drum(Vector3.UP * 0.75, 0.89, 0.084, BIRCH)
	for side: int in [-1, 1]:
		var x := side * 0.84
		for offset: float in [-0.165, 0.165]:
			p.beam(Vector3(x - side * 0.21, -0.047, offset), Vector3(x - side * 0.15, 0.45, offset), 0.038, INK)
			p.beam(Vector3(x + side * 0.19, -0.047, offset), Vector3(x + side * 0.24, 0.86, offset), 0.040, INK)
		p.box(Vector3(x, 0.44, 0), Vector3(0.43, 0.069, 0.42), CEDAR)
		for y: float in [0.69, 0.795]:
			p.box(Vector3(x + side * 0.225, y, 0), Vector3(0.042, 0.077, 0.45), CEDAR)
		var cup := Vector3(side * 0.245, 0.801, side * 0.07)
		p.drum(cup, 0.174, 0.019, CREAM)
		p.drum(cup + Vector3.UP * 0.061, 0.112, 0.11, CREAM)
		p.drum(cup + Vector3.UP * 0.117, 0.088, 0.006, DARK_WOOD)
	if not umbrella:
		return
	p.drum(Vector3.UP * 1.16, 0.064, 2.34, CEDAR)
	var apex := Vector3.UP * 2.60
	for i in 8:
		var a := Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0))
		var b := a.rotated(Vector3.UP, -TAU / 8.0)
		var eave := a * 1.35 + Vector3.UP * 2.23
		var next := b * 1.35 + Vector3.UP * 2.23
		var tint := CLAY if i % 2 == 0 else CREAM
		p.cloth.append([apex, eave, next, tint])
		p.cloth.append([eave, eave - Vector3.UP * 0.13, next, tint])
		p.cloth.append([eave - Vector3.UP * 0.13, next - Vector3.UP * 0.13, next, tint])
		p.beam(Vector3.UP * 1.96, eave - Vector3.UP * 0.018, 0.022, CEDAR)
	p.drum(apex, 0.11, 0.11, CEDAR, true)


static func _board(p: Fixture, kind: Item) -> void:
	for x: float in [-0.34, 0.34]:
		p.beam(Vector3(x, -0.045, 0.23), Vector3(x, 1.16, 0.008), 0.049, BIRCH)
		p.beam(Vector3(x, -0.045, -0.25), Vector3(x, 1.16, 0.008), 0.049, BIRCH)
	p.box(Vector3(0, 0.69, 0.15), Vector3(0.70, 0.86, 0.066), CEDAR)
	p.box(Vector3(0, 0.69, 0.188), Vector3(0.61, 0.76, 0.022), INK)
	var texts := ["TODAY", "COFFEE", "&  BAKES"]
	if kind == Item.MARKET_BOARD:
		texts = ["IN SEASON", "CITRUS", "LOCAL"]
	elif kind == Item.BOOK_BOARD:
		texts = ["BROWSE", "STAFF", "PICKS"]
	for line in 3:
		p.words(texts[line], Vector3(0, 0.94 - line * 0.165, 0.202), 0.49,
			0.091 if line != 1 else 0.115, CREAM if line != 1 else GOLD)
	p.box(Vector3(0, 0.82, 0.203), Vector3(0.39, 0.010, 0.006), GOLD)
