extends RefCounted

const Tile := preload("res://scripts/roads/road_kit_surface.gd")
const Profile := preload("res://scripts/roads/northspan_profile.gd")
const CELL := 192.0
const ATLAS_WIDTH := 1024

var cells := {}
var finishes := {}
var templates := {}
var atlas := PackedFloat32Array()
var pieces := {}
var triangles := 0
var collision_faces := 0
var draws := 0

class Cell:
	var origin: Vector3
	var by_tile := {}
	var faces := PackedVector3Array()
	var bounds := AABB()

	func _init(key: Vector2i) -> void:
		origin = Vector3(key.x * CELL, 0, key.y * CELL)


func template(id: String, form: String, quarter: int, lanes: Vector2i, walks: Vector2i,
		fine: bool, gaps := 0) -> Tile:
	var key := [id, form, quarter, lanes, walks, fine, gaps]
	if not templates.has(key):
		var tile := Tile.new()
		tile.gaps = gaps
		tile.compile(id, form, quarter, lanes, walks, fine, finishes)
		templates[key] = tile
	return templates[key]


func place(tile: Tile, at: Vector2, survey: Callable) -> void:
	var key := Vector2i((at / CELL).floor())
	if not cells.has(key):
		cells[key] = Cell.new(key)
	var cell: Cell = cells[key]
	var base := atlas.size() / 4
	var count := tile.xs.size() * tile.zs.size()
	var coords := PackedVector3Array()
	var ground := PackedFloat32Array()
	coords.resize(count)
	ground.resize(count)
	atlas.resize(atlas.size() + 4 * count)
	var i := 0
	var bounds := AABB()
	for z: float in tile.zs:
		for x: float in tile.xs:
			var sample: Vector4 = survey.call(x, z)
			var p := Vector3(sample.x, sample.y, sample.z) - cell.origin
			coords[i] = p
			ground[i] = sample.w
			var j := (base + i) * 4
			atlas[j] = p.x
			atlas[j + 1] = p.y
			atlas[j + 2] = p.z
			atlas[j + 3] = sample.w
			if i == 0:
				bounds = AABB(p, Vector3.ZERO)
			bounds = bounds.expand(p).expand(Vector3(p.x, sample.w, p.z))
			i += 1
	if not cell.by_tile.has(tile):
		cell.by_tile[tile] = PackedInt32Array()
	cell.by_tile[tile].append(base)
	cell.bounds = bounds.grow(2.5) if not cell.bounds.has_volume() else cell.bounds.merge(bounds.grow(2.5))
	var deformed := PackedVector3Array()
	deformed.resize(tile.solid_vertices.size())
	for j in deformed.size():
		var p := tile.solid_vertices[j]
		var control := tile.solid_controls[j]
		var side := signi(control)
		var a := absi(control) - 1
		var b := a + side
		var c := a + side * tile.xs.size()
		var result := coords[a] + (coords[b] - coords[a]) * p.x + (coords[c] - coords[a]) * p.z
		if p.y < -8.0:
			result.y = ground[a] + (ground[b] - ground[a]) * p.x + (ground[c] - ground[a]) * p.z - .18
		else:
			result.y += p.y
		deformed[j] = result
	var first := cell.faces.size()
	cell.faces.resize(first + tile.solid_indices.size())
	for j in tile.solid_indices.size():
		cell.faces[first + j] = deformed[tile.solid_indices[j]]
	pieces[tile.id] = int(pieces.get(tile.id, 0)) + 1
	triangles += tile.triangles
	collision_faces += tile.solid_indices.size() / 3


func build(root: Node3D) -> void:
	if atlas.is_empty():
		return
	var rows := ceili(atlas.size() / (ATLAS_WIDTH * 4.0))
	atlas.resize(rows * ATLAS_WIDTH * 4)
	var tex := ImageTexture.create_from_image(Image.create_from_data(ATLAS_WIDTH, rows, false,
			Image.FORMAT_RGBAF, atlas.to_byte_array()))
	for mat: ShaderMaterial in finishes.values():
		mat.set_shader_parameter("survey", tex)
	for key: Vector2i in cells:
		var cell: Cell = cells[key]
		var group := StaticBody3D.new()
		group.name = "Cell_%d_%d" % [key.x, key.y]
		group.position = cell.origin
		group.collision_layer = 1 | Profile.PHYSICS_LAYER
		group.set_meta("northspan_road", true)
		root.add_child(group)
		for tile: Tile in cell.by_tile:
			var addresses: PackedInt32Array = cell.by_tile[tile]
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.use_custom_data = true
			multi.use_colors = true
			multi.mesh = tile.mesh
			multi.instance_count = addresses.size()
			for i in addresses.size():
				multi.set_instance_transform(i, Transform3D.IDENTITY)
				multi.set_instance_color(i, Color.WHITE)
				multi.set_instance_custom_data(i, Color(addresses[i] % ATLAS_WIDTH,
						addresses[i] / ATLAS_WIDTH, tile.xs.size(), 0))
			multi.custom_aabb = cell.bounds
			var model := MultiMeshInstance3D.new()
			model.name = tile.id
			model.multimesh = multi
			group.add_child(model, true)
			draws += tile.mesh.get_surface_count()
		if not cell.faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(cell.faces)
			var collider := CollisionShape3D.new()
			collider.shape = shape
			group.add_child(collider)
		cell.faces.clear()
	atlas.clear()
