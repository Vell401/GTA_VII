extends Node3D

## Roof gardens on the shopping streets of Luma Bay. The batches
## belong to the island view, outside the document, collision and export.
const Document := preload("res://tools/city_editor/document.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const Guests := preload("res://locations/luma_bay/cafe_guests.gd")
const STREETS := Rect2(31, -216, 278, 255)
# Shop rows around the plazas. Each borrows the planting and shade design
# of a Centro block. No building means no roof, awning or planting here.
const COURTS := {
	"Marea": [Rect2(-1500, 87, 169, 113), "West"],
	"Mercado": [Rect2(-1085, -55, 218, 122), "East"],
	"Palmas": [Rect2(-961, 227, 144, 122), "South"],
	"Brisa": [Rect2(-1879, 265, 185, 115), "East"],
	"Jacaranda": [Rect2(-1890, -213, 164, 119), "West"],
	"Arena": [Rect2(-2455, -129, 191, 148), "South"],
	"Solana": [Rect2(-2441, 633, 152, 146), "East"],
	"Faro": [Rect2(-2477, -545, 156, 147), "East"],
	"Junipero": [Rect2(-1709, 531, 125, 94), "West"],
	"Cabrillo": [Rect2(-1367, 1344, 164, 137), "South"],
	"Cine": [Rect2(-868, 565, 123, 129), "West"],
	"Marina": [Rect2(-529, 513, 173, 110), "South"],
	"Caleta": [Rect2(-219, 443, 199, 124), "East"],
	"Paseo": [Rect2(74, 443, 183, 130), "West"],
	"Arco": [Rect2(145, 673, 167, 122), "East"],
	"Floral": [Rect2(390, 568, 157, 120), "South"],
	"Basin": [Rect2(2155, 376, 193, 142), "East"],
	"Sol": [Rect2(2099, -184, 161, 128), "West"],
	"Olas": [Rect2(2247, 640, 145, 199), "South"],
	"Farol": [Rect2(1819, 1459, 164, 134), "East"],
	"Azulejo": [Rect2(-1283, -1226, 123, 166), "South"],
	"Almendra": [Rect2(1329, -1159, 142, 163), "East"],
	"Alto": [Rect2(931, -1248, 189, 145), "West"],
	"Mirto": [Rect2(70, -519, 154, 122), "West"],
	"Norte": [Rect2(-783, -543, 154, 124), "South"],
	"Libros": [Rect2(381, -524, 148, 166), "East"],
	"Buena": [Rect2(1363, -427, 142, 120), "West"],
	"Occidente": [Rect2(-440, -114, 164, 134), "East"],
	"Candela": [Rect2(622, 50, 175, 136), "West"],
}
# Finished roof levels in the local coordinates of tools/architecture/designs.
const ROOFS := {
	"strand_flatiron": 64.70, "azahar_dingbat": 9.21, "mariposa_walkup": 15.865,
	"bayshore_flats": 12.597, "nopal_corner": 15.434, "paper_nautilus": 9.61,
	"side_b_records": 10.35, "sienna_tailor": 7.907, "citrus_market": 8.00,
	"redwood_corner": 4.15, "sunset_laundrette": 3.915,
}
const IRON := Color("#374843")
const CEDAR := Color("#a86542")
const STONE := Color("#e0c399")
const TEAL := Color("#28736f")
const LINEN := Color("#f8dea0")
const BARK := Color("#644730")

# Only the existing supports on the pedestrian courts carry festoons. Moving
# or removing a post removes both attached spans, including on plan undo.
const MASTS := [
	Vector2(242.45, -16), Vector2(252.35, -16), Vector2(240, -24),
	Vector2(244.65, -36), Vector2(254.95, -36), Vector2(244.15, -52),
]
const STRINGS := [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 0), Vector2i(2, 3), Vector2i(3, 4), Vector2i(3, 5)]

var _visitors: Guests
var _posts := {}
var _revision := -1
var _document := 0
var _blocks := {}
var _gardens := {}
var _courts_by_cell := {}
var _timber := BoxMesh.new()
var _leaves := ShaderMaterial.new()


func _init() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.79
	_timber.material = paint
	_leaves.shader = preload("res://shaders/coastal_foliage.gdshader")
	_leaves.set_shader_parameter("canopy", preload("res://assets/landscape/live_oak_bough.png"))
	_leaves.set_shader_parameter("wind", 0.0)
	# Only inspect nearby shop rows during a placement or undo.
	for key: String in COURTS:
		var bounds: Rect2 = COURTS[key][0]
		var start := _cell(bounds.position)
		var end := _cell(bounds.end)
		for x in range(start.x, end.x + 1):
			for z in range(start.y, end.y + 1):
				_courts_by_cell.get_or_add(Vector2i(x, z), []).append(key)


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / 256.0).floor())


func _block(at: Vector2) -> String:
	if STREETS.has_point(at):
		if at.y < -90.0:
			return "Plaza"
		if at.y > 0.0:
			return "South"
		return "West" if at.x < 150.0 else "East"
	for key: String in _courts_by_cell.get(_cell(at), []):
		if COURTS[key][0].has_point(at):
			return key
	return ""


static func refresh(ground: Ground, plan: Document) -> void:
	var layer = ground.get_node_or_null("CentroTerraces")
	if not ground._field or ground._field.island.is_empty() or not plan.presentation.get("districts", []).any(
			func(d: Dictionary) -> bool: return d.name == "Сентро"):
		if layer:
			layer.free()
		return
	if not layer:
		layer = new()
		layer.name = "CentroTerraces"
		ground.add_child(layer)
	# The construction plane sits slightly below the document origin.
	layer.transform = ground.transform.affine_inverse()
	layer._sync(plan)
	if layer._visitors:
		# The island uses authored pedestrian paths with automatic traffic off.
		layer._visitors.visible = not plan.presentation.get("walkers", []).is_empty() \
				or plan.presentation.get("traffic", false)


func _sync(plan: Document) -> void:
	if _revision == plan.object_revision and _document == plan.get_instance_id():
		return
	_revision = plan.object_revision
	_document = plan.get_instance_id()
	var streets := {}
	var posts := {}
	var tables := []
	for i in plan.matching_indices(ROOFS.merged({"marina_streetlamp": true}).merged(Guests.TABLES)):
		var row := plan.objects[i]
		var at := Vector2(row.pose.origin.x, row.pose.origin.z)
		if Guests.TABLES.has(row.id):
			var table := Document._render_pose(row)
			var people := Guests.seats(table, not _block(at).is_empty())
			if people:
				var furniture := plan.node_for("object", i)
				if furniture:
					tables.append([furniture, table, people])
			continue
		if row.id == "marina_streetlamp":
			var slot := MASTS.find(at)
			if slot < 0:
				continue
			var post := Document._render_pose(row)
			if is_equal_approx(post.origin.y, .137) and post.basis.get_scale().is_equal_approx(Vector3.ONE) and post.basis.y.is_equal_approx(Vector3.UP):
				posts[slot] = post * Vector3(0, 3.405, .47)
			continue
		var key := _block(at)
		if key.is_empty():
			continue
		var pose := Document._render_pose(row)
		if not streets.has(key):
			streets[key] = []
		streets[key].append([row.id, pose.translated_local(Vector3.UP * ROOFS[row.id])])

	_lights(posts)
	if _visitors and _visitors.tables != tables:
		_visitors.free()
		_visitors = null
	if not tables.is_empty() and not _visitors:
		_visitors = Guests.new()
		_visitors.name = "CafeGuests"
		add_child(_visitors)
		_visitors.place(tables)

	# A move only affects the block containing that building. A new row in
	# the document must not reseed the plants on neighbouring roofs.
	for key: String in _blocks.keys():
		if streets.get(key) != _blocks[key].roofs:
			_blocks[key].node.free()
			_blocks.erase(key)
	for key: String in streets:
		if _blocks.has(key):
			continue
		var block := _batch(key, streets[key])
		block.name = key
		add_child(block)
		_blocks[key] = {"node": block, "roofs": streets[key]}


func _batch(key: String, roofs: Array) -> Node3D:
	var batch := Garden.new()
	var pattern: String = COURTS[key][1] if COURTS.has(key) else key
	for roof: Array in roofs:
		# Keep the local arrays across move, scale and undo operations.
		var style: String = pattern + roof[0]
		if not _gardens.has(style):
			var garden := Garden.new()
			garden.dress(roof[0], Transform3D.IDENTITY, pattern)
			_gardens[style] = garden
		batch.append(_gardens[style], roof[1])
	return batch.submit(_timber, _leaves)


## Separate just the moving roof. Its parent supplies the live transform
## while the document and its original block stay unchanged until release.
func preview_drag(row: Dictionary, building: Node3D) -> Node3D:
	if not ROOFS.has(row.id):
		return null
	var pose := Document._render_pose(row)
	var key := _block(Vector2(pose.origin.x, pose.origin.z))
	if not _blocks.has(key):
		return null
	var height := Vector3.UP * float(ROOFS[row.id])
	var other: Array = _blocks[key].roofs.duplicate()
	var slot := other.find([row.id, pose.translated_local(height)])
	if slot < 0:
		return null
	other.remove_at(slot)
	var original: Node3D = _blocks[key].node
	var remaining := _batch(key, other) if not other.is_empty() else null
	var moving := _batch(key, [[row.id, Transform3D(Basis.IDENTITY, height)]])
	original.hide()
	building.add_child(moving)
	moving.tree_exiting.connect(original.show, CONNECT_ONE_SHOT)
	original.tree_exiting.connect(moving.queue_free, CONNECT_ONE_SHOT)
	if remaining:
		add_child(remaining)
		moving.tree_exiting.connect(remaining.free, CONNECT_ONE_SHOT)
	return moving


func _lights(posts: Dictionary) -> void:
	if posts == _posts:
		return
	_posts = posts
	var old := get_node_or_null("CafeLights")
	if old:
		old.free()
	var wires: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	for ends: Vector2i in STRINGS:
		if not posts.has(ends.x) or not posts.has(ends.y):
			continue
		var start: Vector3 = posts[ends.x]
		var finish: Vector3 = posts[ends.y]
		var last := start
		var steps := ceili(start.distance_to(finish) / .77)
		for i in range(1, steps + 1):
			var t := float(i) / steps
			# The lowest globe clears the folded crown of a 2.98 m parasol.
			var at := start.lerp(finish, t) + Vector3.DOWN * (1.04 * t * (1.0 - t))
			var span := at - last
			var axis := Basis(Quaternion(Vector3.UP, span.normalized()))
			wires.append(Transform3D(axis.scaled_local(Vector3(.021, span.length() + .004, .021)), (at + last) * .5))
			if i != steps:
				wires.append(Transform3D(Basis.from_scale(Vector3(.059, .082, .059)), at + Vector3.DOWN * .03))
				bulbs.append(Transform3D(Basis.IDENTITY, at + Vector3.DOWN * .121))
			last = at
	if bulbs.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "CafeLights"
	add_child(holder)
	var cable := CylinderMesh.new()
	cable.top_radius = .5
	cable.bottom_radius = .5
	cable.height = 1.0
	cable.radial_segments = 6
	cable.rings = 0
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("#28373c")
	cable.material = rubber
	_add_batch(holder, cable, wires)
	var globe := SphereMesh.new()
	globe.height = .135
	globe.radius = .062
	globe.radial_segments = 8
	globe.rings = 4
	var opal := ShaderMaterial.new()
	opal.shader = preload("res://shaders/street_lamp_lens.gdshader")
	opal.set_shader_parameter("lens_tint", Color("#ffcf85"))
	opal.set_shader_parameter("day_emission", .95)
	globe.material = opal
	_add_batch(holder, globe, bulbs)


static func _add_batch(holder: Node3D, shape: Mesh, transforms: Array[Transform3D]) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = shape
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var display := MultiMeshInstance3D.new()
	display.multimesh = batch
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.visibility_range_end = 115.0
	display.visibility_range_end_margin = 8.0
	holder.add_child(display)


class Garden:
	var frames: Array[Transform3D] = []
	var colours := PackedColorArray()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var rng := RandomNumberGenerator.new()

	func append(garden: Garden, pose: Transform3D) -> void:
		for frame in garden.frames:
			frames.append(pose * frame)
		colours.append_array(garden.colours)
		points.append_array(pose * garden.points)
		normals.append_array(Transform3D(pose.basis.orthonormalized(), Vector3.ZERO) * garden.normals)
		tints.append_array(garden.tints)
		uvs.append_array(garden.uvs)

	func submit(timber: Mesh, leaves: Material) -> Node3D:
		var solids := MultiMesh.new()
		solids.transform_format = MultiMesh.TRANSFORM_3D
		solids.use_colors = true
		solids.mesh = timber
		solids.instance_count = frames.size()
		for i in frames.size():
			solids.set_instance_transform(i, frames[i])
			solids.set_instance_color(i, colours[i])
		var fittings := MultiMeshInstance3D.new()
		fittings.multimesh = solids
		var planting := MeshInstance3D.new()
		var cards := ArrayMesh.new()
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = points
		surface[Mesh.ARRAY_NORMAL] = normals
		surface[Mesh.ARRAY_COLOR] = tints
		surface[Mesh.ARRAY_TEX_UV] = uvs
		cards.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		cards.surface_set_material(0, leaves)
		planting.mesh = cards
		var result := Node3D.new()
		for part: GeometryInstance3D in [fittings, planting]:
			part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			part.visibility_range_end = 490.0
			part.visibility_range_end_margin = 30.0
			result.add_child(part)
		return result

	func box(pose: Transform3D, centre: Vector3, size: Vector3, colour: Color) -> void:
		frames.append(pose.translated_local(centre).scaled_local(size))
		colours.append(colour)

	# One bough, rooted at the foot of the texture. Tilt the normal upwards
	# and out of the cluster, including on the undersides of cascading vines.
	func spray(pose: Transform3D, foot: Vector3, tip: Vector3, across: Vector3, tint: Color) -> void:
		var head := foot + tip
		var normal := (Vector3.UP + tip.normalized() * 0.62).normalized()
		var left := (pose.basis * (normal - across * 0.42)).normalized()
		var right := (pose.basis * (normal + across * 0.42)).normalized()
		var a := pose * (head - across * 0.5)
		var b := pose * (head + across * 0.5)
		var c := pose * (foot - across * 0.5)
		var d := pose * (foot + across * 0.5)
		points.append_array([c, a, b, b, d, c])
		normals.append_array([left, left, right, right, right, left])
		tints.append_array([tint, tint, tint, tint, tint, tint])
		uvs.append_array([Vector2.DOWN, Vector2.ZERO, Vector2.RIGHT, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])

	func fan(pose: Transform3D, foot: Vector3, length: float, blooms: bool, falling := false) -> void:
		var start := rng.randf_range(0.0, TAU)
		for i in (4 if falling else 7):
			var angle := start + i * 2.39996
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var up := rng.randf_range(0.45, 1.15)
			var direction := out * (1.2 - up * 0.64) + Vector3.UP * up
			if falling:
				direction = Vector3(out.x * 0.55, -up, -0.25 + out.z * 0.38)
			var tint := Color("#99c397").lerp(Color("#fff5c3"), rng.randf())
			if blooms and i % 3 != 0:
				# The shared foliage shader uses zero vertex alpha for flowers.
				tint = Color("#c11c55").lerp(Color("#ff80b6"), rng.randf())
				tint.a = 0.0
			var across := out.cross(Vector3.UP)
			across.y = rng.randf_range(-0.25, 0.25)
			spray(pose, foot, direction * length, across * length, tint)

	# Local -Z points out over the coping. Every trailing stem first crosses
	# the parapet from a real bed on the inside, then descends on the outside.
	func bed(roof: Transform3D, x: float, z: float, width: float, drop := 0.0,
			blooms := false, angle := 0.0, height := 0.60) -> void:
		var pose := roof.translated_local(Vector3(x, 0, z)).rotated_local(Vector3.UP, angle)
		box(pose, Vector3(0, height * 0.5, 0.76), Vector3(width, height, 0.70), CEDAR)
		box(pose, Vector3(0, height, 0.76), Vector3(width + 0.08, 0.11, 0.78), STONE)
		box(pose, Vector3(0, height + 0.05, 0.76), Vector3(width - 0.10, 0.06, 0.61), BARK)
		var count := ceili(width / 0.59)
		for i in count:
			var u := width * ((i + 0.5) / count - 0.5)
			var root := Vector3(u, height + 0.07, 0.76)
			var size := rng.randf_range(0.68, 1.33)
			fan(pose, root, size, blooms and i % 4 != 0)
			if drop <= 0.0 or i % 5 == 3:
				continue
			var reach := rng.randf_range(0.37, 0.60)
			var lip := Vector3(u, root.y, -reach)
			box(pose, root.lerp(lip, 0.5), Vector3(0.039, 0.039, root.z + reach), BARK)
			fan(pose, root.lerp(lip, 0.54), 0.74, blooms)
			# The middle fan grows out from the bend and masks the exposed stem.
			fan(pose.translated_local(lip).rotated_local(Vector3.RIGHT, -PI / 2), Vector3.ZERO, 0.63, blooms)
			var trail := drop * rng.randf_range(0.41, 1.0)
			box(pose, lip + Vector3.DOWN * trail * 0.43, Vector3(0.031, trail * 0.86, 0.031), BARK)
			var steps := ceili(trail / 0.41)
			for j in steps:
				var t := float(j) / steps
				fan(pose, lip + Vector3.DOWN * t * trail, 0.77 - 0.42 * t, blooms, true)

	# A slatted cedar frame, two canvas bays, open balustrade and banquette.
	func terrace(roof: Transform3D, x: float, z: float, width: float, canvas: Color) -> void:
		var pose := roof.translated_local(Vector3(x, 0, z))
		var half := width * 0.5
		box(pose, Vector3(0, 0.065, 0), Vector3(width + 0.20, 0.13, 3.8), CEDAR)
		for side: int in [-1, 1]:
			for end: int in [-1, 1]:
				box(pose, Vector3(half * side, 1.41, end * 1.78), Vector3(0.14, 2.64, 0.14), IRON)
			box(pose, Vector3(0, 2.79, side * 1.78), Vector3(width + 0.62, 0.22, 0.16), CEDAR)
			box(pose, Vector3(half * side, 1.15, 0), Vector3(0.10, 0.12, 3.58), STONE)
			for i in 9:
				box(pose, Vector3(half * side, 0.62, i * 0.36 - 1.44), Vector3(0.049, 1.0, 0.049), IRON)
			box(pose, Vector3(half * side * 0.53, 2.85, 0), Vector3(half * 0.79, 0.045, 3.52), canvas)
		var count := ceili(width / 0.41)
		for i in count + 1:
			box(pose, Vector3(width * i / count - half, 2.98, 0), Vector3(0.12, 0.16, 4.22), STONE)
		box(pose, Vector3(0, 1.15, -1.78), Vector3(width, 0.11, 0.10), STONE)
		for i in count:
			box(pose, Vector3(width * (i + 0.5) / count - half, 0.62, -1.78), Vector3(0.05, 1.0, 0.05), IRON)
		box(pose, Vector3(0, 0.36, 1.32), Vector3(width - 1.1, 0.49, 0.71), TEAL)
		box(pose, Vector3(0, 0.75, 1.62), Vector3(width - 1.1, 0.61, 0.16), canvas)
		for side: int in [-1, 1]:
			var u := side * width * 0.22
			box(pose, Vector3(u, 0.48, 0.27), Vector3(0.16, 0.72, 0.16), IRON)
			box(pose, Vector3(u, 0.87, 0.27), Vector3(1.34, 0.09, 0.78), LINEN)

	func sapling(roof: Transform3D, x: float, z: float, height: float) -> void:
		box(roof, Vector3(x, 0.97 + height * 0.5, z), Vector3(0.112, height, 0.112), BARK)
		var crown := Vector3(x, 0.96 + height, z)
		for i in 4:
			var start := crown + Vector3.DOWN * (i * 0.23)
			fan(roof, start, rng.randf_range(1.05, 1.64), false)

	# Follow the four bays on each sloping wall of the bookshop. The rolled
	# cloth starts at the spring of the arches, below the fan lights.
	func shades(roof: Transform3D, west: bool, cloth: Color) -> void:
		var step := Vector3(-4.4 if west else 5.21, 0, 16.4) * .25
		var axis := step.normalized() * (-1.0 if west else 1.0)
		var origin := Vector3(-1.42 if west else 1.34, 3.84 - 9.61, -8.55)
		var front := Basis(axis, Vector3.UP, axis.cross(Vector3.UP))
		for bay in [0, 1, 3]:
			var frame := roof * Transform3D(front, origin + step * (float(bay) + .5))
			var width := step.length() - .48
			# Cassette fixed into the two masonry jambs.
			box(frame, Vector3(0, .04, -.11), Vector3(width + .30, .14, .21), IRON)
			for side: int in [-1, 1]:
				var hinge := frame.translated_local(Vector3(side * (width * .5 + .09), -.65, -.18))
				box(hinge, Vector3.ZERO, Vector3(.075, .23, .19), IRON)
				var arm := hinge.rotated_local(Vector3.RIGHT, .326)
				box(arm, Vector3(-side * .085, 0, -.46), Vector3(.058, .042, .97), IRON)
			var fabric := frame.rotated_local(Vector3.RIGHT, -.282)
			var strip := width / 11.0
			for i in 11:
				var tint := cloth if i % 2 == 0 else LINEN
				var x := (i - 5) * strip
				box(fabric, Vector3(x, 0, -.66), Vector3(strip, .047, 1.10), tint)
				box(frame, Vector3(x, -.425, -1.15), Vector3(strip, .20, .04), tint)
			box(frame, Vector3(0, -.497, -1.17), Vector3(width, .025, .02), LINEN)


	func dress(id: String, roof: Transform3D, block: String) -> void:
		rng.seed = hash(id + block)
		match id:
			"side_b_records":
				# Keep the middle oriel and the east fire escape unobstructed.
				if block == "East":
					terrace(roof, 0, -1.86, 6.22, LINEN)
				bed(roof, 3.06, -5.65, 2.36, 1.66, true)
				bed(roof, -3.39, -5.65, 1.58, 1.26)
				bed(roof, -4.60, 0.10, 3.92, 1.95, true, PI / 2)
				bed(roof, 2.30, 5.65, 3.55, 0, false, PI)
				# The iron brackets bear on two recessed panels under the bay.
				var bay := roof.translated_local(Vector3(-0.405, 4.57 - 10.35, -6.73))
				for side: int in [-1, 1]:
					box(bay, Vector3(0.884 * side, -0.035, 0.035), Vector3(0.095, 0.07, 0.37), IRON)
				box(bay, Vector3(0, 0.105, 0), Vector3(2.24, 0.21, 0.36), CEDAR)
				box(bay, Vector3(0, 0.216, 0), Vector3(2.3, 0.06, 0.40), STONE)
				for i in 9:
					fan(bay, Vector3(i * 0.24 - 0.96, 0.24, 0), 0.39, i < 4)
			"paper_nautilus":
				for west in [false, true]:
					shades(roof, west, Color("#196961") if block == "East" else Color("#ac4240"))
				# The wedge tapers towards the shell emblem. Follow both angled
				# parapets without shading the long ridge light down the middle.
				bed(roof, 3.72, -1.05, 9.54, 1.69, block == "West", -atan2(16.4, 5.21))
				bed(roof, -4.04, 1.20, 7.30, 2.02, block == "East", atan2(16.4, 4.4))
				# Sill under the upper sash, above the BOOKSELLERS fascia.
				var sill := roof.translated_local(Vector3(-0.04, 6.989 - 9.61, -8.67))
				box(sill, Vector3(0, 0.12, 0), Vector3(2.04, 0.24, 0.20), TEAL)
				for i in 7:
					fan(sill, Vector3(i * 0.27 - 0.81, 0.23, -0.02), 0.39, i % 2 == 0)
			"sienna_tailor":
				bed(roof, -1.65, -5.65, 3.24, 1.16, true)
				bed(roof, 3.95, 1.92, 5.78, 1.46, false, -PI / 2)
			"citrus_market":
				bed(roof, -2.88, -5.40, 7.17, 1.49)
				bed(roof, 7.65, 1.89, 4.24, 1.75, true, -PI / 2)
				for x: float in [-3.91, -0.53]:
					for i in 6:
						fan(roof, Vector3(x + i * 0.23 - 0.575, 5.13 - 8.00, -5.68), 0.36, i % 2 == 0)
			"redwood_corner":
				# Only the sides of the raised bakery monitor have room.
				bed(roof, -3.08, -4.55, 4.76)
				bed(roof, 6.07, 0.05, 3.27, 0.48, false, -PI / 2)
			"sunset_laundrette":
				bed(roof, -6.42, -1.14, 4.89, 0.72, true, PI / 2)
				bed(roof, -1.01, -4.58, 5.83)
			"nopal_corner":
				# Keep the curved crown, capped stacks and rooftop plant clear.
				bed(roof, -4.84, -7.05, 4.96, 0.91, false, 0, 0.77)
				bed(roof, 0.41, 7.20, 6.59, 0, false, PI, 0.77)
			"bayshore_flats":
				bed(roof, 0.32, -6.03, 7.15)
				bed(roof, 5.70, -1.51, 4.18, 1.21, false, -PI / 2)
			"azahar_dingbat":
				if block == "South":
					terrace(roof, -5.50, -2.46, 7.52, TEAL)
				bed(roof, -5.86, -6.45, 7.17, 1.12)
				bed(roof, 10.47, 2.90, 4.72, 0, false, -PI / 2)
				bed(roof, -1.75, 6.90, 7.36, 1.46, false, PI)
			"mariposa_walkup":
				bed(roof, 5.42, -4.96, 2.64, 1.55, true, 0, 1.08)
				bed(roof, 5.13, 6.00, 4.79, 0, false, PI, 0.89)
			"strand_flatiron":
				# The drawing studio sits on a second, smaller roof. Both
				# outlines are rotated six degrees inside the GLB.
				var lower := roof.rotated_local(Vector3.UP, deg_to_rad(-6))
				var upper := lower.translated_local(Vector3(-0.8, 4.84, 2.3))
				for side: int in [-1, 1]:
					var yaw := -side * atan2(1.0, 0.395)
					bed(lower, side * 5.97, -10.50, 8.88, 0, false, yaw, 0.93)
					bed(lower, side * 13.26, 7.98, 11.41, 0, false, yaw, 0.93)
					bed(upper, side * 4.36, -7.19, 6.24, 0, false, -side * atan2(0.685, 0.395 * 0.73))
					sapling(lower, side * 5.26, -10.22, 1.29)
					sapling(lower, side * 12.55, 8.26, 1.66)
					sapling(lower, side * 13.80, 11.45, 1.12)
