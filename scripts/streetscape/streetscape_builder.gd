extends RefCounted

const COLORS := {
	"steel": "21434a",
	"bark": "826651", "light_bark": "aa886a",
	"pine": "356354", "sage": "739b77", "mint": "72abb2",
	"yellow": "ffc340", "rose": "e6557e",
	"dune_grass": "84904f", "dune_straw": "b3a36a", "dune_shade": "737b4d",
	"galvanized": "7f8988", "lamp_lens": "e1dbbb", "banner_cloth": "4e8d85",
}
const CITY_TREES := ["sycamore", "eucalyptus", "italian_cypress", "magnolia"]
const TREE_MODELS := {
	"sycamore": preload("res://scripts/streetscape/trees/sycamore.gd"),
	"eucalyptus": preload("res://scripts/streetscape/trees/eucalyptus.gd"),
	"italian_cypress": preload("res://scripts/streetscape/trees/italian_cypress.gd"),
	"magnolia": preload("res://scripts/streetscape/trees/magnolia.gd"),
}
const PLANTS := ["palm", "tree", "pine", "shrub", "agave", "dune_grass"] + CITY_TREES
const PLANT_VARIANT_COUNT := 4
const LARGE_PLAN := 128
# Fixed planting palettes in the transit districts use this original subset.
const CANOPY := ["palm", "tree", "pine"]
const GAME_PLANT_RANGES := {
	"palm": 640.0, "pine": 560.0, "tree": 520.0,
	"sycamore": 560.0, "eucalyptus": 640.0, "italian_cypress": 560.0, "magnolia": 520.0,
	"shrub": 185.0, "agave": 160.0, "dune_grass": 145.0,
}
const LEAF_SHADER := preload("res://shaders/coastal_foliage.gdshader")
const PETAL_SHADER := preload("res://shaders/coastal_petal.gdshader")
const BARK_SHADER := preload("res://shaders/coastal_bark.gdshader")
const LAMP_SHADER := preload("res://shaders/street_lamp_lens.gdshader")
const BOULEVARD_LENS := Vector3(0, 6.938, -2.0)
const ATLAS := {
	"palm_cards": preload("res://assets/landscape/date_frond.png"),
	"oak_cards": preload("res://assets/landscape/live_oak_bough.png"),
	"lace_cards": preload("res://assets/landscape/jacaranda_canopy.png"),
	"pine_cards": preload("res://assets/landscape/shore_pine_spray.png"),
}
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Furniture := preload("res://scripts/streetscape/street_furniture.gd")
const PlantLod := preload("res://scripts/streetscape/plant_lod.gd")

var surfaces: Dictionary = {}
static var _large_plants: Dictionary[String, WeakRef] = {}


static func plant_source(kind: String) -> String:
	if TREE_MODELS.has(kind):
		return TREE_MODELS[kind].resource_path
	return "res://scripts/streetscape/streetscape_builder.gd"


static func is_canopy(kind: String) -> bool:
	return kind in CANOPY or kind in CITY_TREES


static func trunk_radius(kind: String) -> float:
	match kind:
		"sycamore": return .55
		"palm": return .29
		"eucalyptus": return .31
		"italian_cypress": return .16
		_: return .23


static func build(parent: Node3D, placements: Array, streamer: Node3D = null) -> Dictionary:
	return _build(parent, placements, streamer, false)


static func build_game(parent: Node3D, placements: Array, templates: Dictionary = {}, large := false) -> Dictionary:
	return _build(parent, placements, null, true, templates, large)


## Share each variant between individual placements, brush tiles and the
## play copy. Releasing the last placement also releases its mesh buffers.
static func _large_plant(kind: String, variant: int) -> ArrayMesh:
	var key := "%s_%d" % [kind, variant]
	if _large_plants.has(key):
		var cached := _large_plants[key].get_ref() as ArrayMesh
		if cached:
			return cached
	var builder = new()
	var mesh: ArrayMesh = builder._model(kind, variant, true).mesh
	_large_plants[key] = weakref(mesh)
	return mesh


static func configure_large_plant(instance: Node3D, spec: Array) -> void:
	if instance is MeshInstance3D:
		var mesh := _large_plant(spec[0], spec[1])
		if instance.mesh != mesh:
			instance.mesh = mesh


## Apply the same distances to the play session's individual catalog instances.
## Only instance properties change. Meshes, pick shapes and trunk bodies stay intact.
static func configure_game_object(instance: Node3D, id: String, catalog_plants: Dictionary, large := false) -> void:
	if catalog_plants.has(id) and instance is MeshInstance3D:
		var kind: String = catalog_plants[id][0]
		var distance := float(GAME_PLANT_RANGES[kind]) * instance.basis.y.length()
		_set_game_range(instance, maxf(85.0, distance))
		return
	if not Furniture.Library.MODELS.has(id) or Furniture.LOCAL_LIGHTS.has(id):
		return
	var meshes := instance.find_children("*", "MeshInstance3D", true, false)
	if instance is MeshInstance3D:
		meshes.append(instance)
	if meshes.size() != 1:
		if large and meshes.size() > 1:
			_static_parts(instance, meshes)
		return
	# Match Furniture.template's size rule for small individual meshes.
	var mesh := meshes[0] as MeshInstance3D
	var extent := (mesh.get_aabb().size * mesh.global_basis.get_scale()).length()
	if extent <= 4.0:
		_set_game_range(mesh, maxf(85.0, extent * 52.0))


## A compact item such as a case and its reel can have several meshes.
## Only ordinary map placements qualify. Exclude scripts, light markers,
## moving bodies, animation players and authored visibility hierarchies.
static func _static_parts(instance: Node3D, meshes: Array[Node]) -> void:
	if instance.get_meta(&"editor_kind", "") != "object" or instance.get_script() or instance.get_class() != "Node3D":
		return
	for node in instance.find_children("*", "", true, false):
		if node.get_script() or node.get_class() not in ["Node3D", "MeshInstance3D", "StaticBody3D", "CollisionShape3D"]:
			return
	var inverse := instance.global_transform.affine_inverse()
	var bounds := AABB()
	for part: MeshInstance3D in meshes:
		if not part.mesh or part.skin or part.get_blend_shape_count() or part.custom_aabb != AABB() \
				or not part.visibility_parent.is_empty() or part.visibility_range_begin > 0. or part.visibility_range_end > 0.:
			return
		var box := (inverse * part.global_transform) * part.get_aabb()
		bounds = box if bounds == AABB() else bounds.merge(box)
	var extent := (bounds.size * instance.global_basis.get_scale()).length()
	if extent > 4.0:
		return
	# Distance culling uses the centre of each box. Give all parts one
	# centre so a small attachment cannot linger alone on a camera cut.
	var distance := maxf(145.0, extent * 120.0)
	for part: MeshInstance3D in meshes:
		part.custom_aabb = (inverse * part.global_transform).affine_inverse() * bounds
		_set_game_range(part, distance)


static func _set_game_range(node: GeometryInstance3D, distance: float) -> void:
	node.visibility_range_end = distance
	# With fading disabled the margin is hysteresis. A wider gap on the
	# skyline keeps distant trees stable as a chase camera orbits its target.
	node.visibility_range_end_margin = 32.0 if distance >= GAME_PLANT_RANGES.tree else 12.0


static func _build(parent: Node3D, placements: Array, streamer: Node3D, game: bool,
		templates: Dictionary = {}, large := false) -> Dictionary:
	var batches: Dictionary = {}
	var report := {"placed": 0, "batches": 0, "labels": 0, "skipped": 0}
	for placement in placements:
		if not placement is Dictionary or not placement.get("position") is Vector3:
			report.skipped += 1
			continue
		var kind: String = str(placement.get("kind", ""))
		var at: Vector3 = placement.position
		var variant := posmod(int(placement.get("variant", 0)), PLANT_VARIANT_COUNT) if kind in PLANTS else 0
		var model_key := "%s_%d" % [kind, variant]
		if not templates.has(model_key):
			if Furniture.Library.MODELS.has(kind):
				templates[model_key] = Furniture.template(kind)
			elif large and kind in PLANTS:
				templates[model_key] = {"mesh": _large_plant(kind, variant)}
			else:
				var builder = new()
				templates[model_key] = builder._model(kind, variant)
		var model: Dictionary = templates[model_key]
		if model.is_empty():
			report.skipped += 1
			continue
		var size := maxf(0.01, float(placement.get("scale", 1.0)))
		var basis := Basis(Vector3.UP, float(placement.get("rotation", 0.0))).scaled(Vector3.ONE * size)
		var transform := Transform3D(basis, at)
		if model.has("colliders"):
			Furniture.add_collision(parent, model, transform, kind)
		var distant := is_canopy(kind) or bool(placement.get("long_view", false))
		var view_distance := 1820.0 if distant else float(model.get("view_distance", 585.0))
		if streamer != null and not distant:
			streamer.register_instance(model_key, model.mesh, transform, view_distance, Callable())
			report.placed += 1
			continue
		var tile_size := 260.0 if distant else 184.0
		if game:
			view_distance = float(GAME_PLANT_RANGES.get(kind, view_distance))
			# Cull compact groups of nearby detail independently of the canopy.
			tile_size = 160.0 if distant else minf(96.0, view_distance * 0.6)
		var tile := Vector2i(floori(at.x / tile_size), floori(at.z / tile_size))
		var batch_key := "%s_%d_%d_%d" % [model_key, tile.x, tile.y, int(distant)]
		if not batches.has(batch_key):
			batches[batch_key] = {"mesh": model.mesh, "buffer": PackedFloat32Array(),
					"view_distance": view_distance}
		# MultiMesh stores three rows of four floats per transform. Assigning
		# the complete buffer also preserves it in a headless PackedScene save.
		var buffer: PackedFloat32Array = batches[batch_key].buffer
		buffer.append_array(PackedFloat32Array([
				basis.x.x, basis.y.x, basis.z.x, at.x,
				basis.x.y, basis.y.y, basis.z.y, at.y,
				basis.x.z, basis.y.z, basis.z.z, at.z]))
		report.placed += 1
	for batch_key in batches:
		var batch: Dictionary = batches[batch_key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = batch.mesh
		multimesh.instance_count = batch.buffer.size() / 12
		multimesh.buffer = batch.buffer
		var node := MultiMeshInstance3D.new()
		node.name = batch_key
		node.multimesh = multimesh
		if game:
			_set_game_range(node, batch.view_distance)
		else:
			node.visibility_range_end = batch.view_distance
			node.visibility_range_end_margin = 24.0
		parent.add_child(node)
		report.batches += 1
	return report


static func street_lights(placements: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for placement in placements:
		if not placement is Dictionary or not placement.get("position") is Vector3:
			continue
		var kind: String = placement.get("kind", "")
		if kind != "boulevard_lamp" and not Furniture.LOCAL_LIGHTS.has(kind):
			continue
		var rotation := Basis(Vector3.UP, float(placement.get("rotation", 0.0)))
		var scale := maxf(0.01, float(placement.get("scale", 1.0)))
		if Furniture.LOCAL_LIGHTS.has(kind):
			var source: Dictionary = Furniture.LOCAL_LIGHTS[kind]
			result.append({"at": placement.position + rotation * source.lens * scale,
					"beam": rotation * source.beam, "range": source.range * scale, "color": source.color,
					"energy": source.energy, "boulevard": false, "scale": scale})
			continue
		result.append({
			"at": placement.position + rotation * (BOULEVARD_LENS - Vector3.UP * 0.11) * scale,
			"beam": rotation * Vector3(0.0, -1.0, -0.52),
			"scale": scale,
			"boulevard": true,
		})
	return result


func _model(kind: String, variant: int, large := false) -> Dictionary:
	match kind:
		"palm":
			_palm(variant)
		"tree", "pine":
			_tree(kind == "pine", variant)
		"shrub", "agave":
			_shrub(kind == "agave", variant)
		"dune_grass":
			_dune_grass(variant)
		"boulevard_lamp":
			_boulevard_lamp()
		_:
			if not TREE_MODELS.has(kind): return {}
			TREE_MODELS[kind].build(self, variant)
	var lod := PlantLod.new() if large else null
	var mesh := ArrayMesh.new() if not large else null
	for color in surfaces:
		var surface: SurfaceTool = surfaces[color]
		var material := _finish(color)
		if lod:
			lod.append(surface, material, kind, color)
		else:
			surface.set_material(material)
			surface.commit(mesh)
	return {"mesh": lod.finish_mesh() if lod else mesh}


static func _finish(color: String) -> Material:
	if ATLAS.has(color) or color == "fan_tissue":
		var leaves := ShaderMaterial.new()
		leaves.shader = PETAL_SHADER if color == "fan_tissue" else LEAF_SHADER
		if ATLAS.has(color):
			leaves.set_shader_parameter("canopy", ATLAS[color])
		return leaves
	if color in ["palm_bark", "bark"]:
		var bark := ShaderMaterial.new()
		bark.shader = BARK_SHADER
		bark.set_shader_parameter("palm", color == "palm_bark")
		return bark
	if color == "lamp_lens":
		var lens := ShaderMaterial.new()
		lens.shader = LAMP_SHADER
		lens.set_shader_parameter("lens_tint", Color(COLORS[color]))
		lens.set_shader_parameter("day_emission", 0.20)
		return lens
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(COLORS[color.trim_suffix("_blade")])
	material.roughness = 0.48 if color in ["steel", "mint"] else 0.85
	if color == "light_bark":
		Surfaces.triplanar_normal(material, Surfaces.PLASTER_NORMAL, 0.87, 0.55)
	if color == "galvanized":
		material.metallic = 0.42
		material.roughness = 0.57
	return material


func _surface(color: String) -> SurfaceTool:
	if not surfaces.has(color):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[color] = surface
	return surfaces[color]


func _part(mesh: PrimitiveMesh, color: String, at: Vector3, basis := Basis.IDENTITY) -> void:
	_surface(color).append_from(mesh, 0, Transform3D(basis, at))


func _box(at: Vector3, size: Vector3, color: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(mesh, color, at)


func _round(at: Vector3, height: float, base: float, top: float, color: String, sides := 10, basis := Basis.IDENTITY) -> void:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.bottom_radius = base
	mesh.top_radius = top
	mesh.radial_segments = sides
	mesh.rings = 0
	_part(mesh, color, at, basis)


func _pole(a: Vector3, b: Vector3, base: float, top: float, color: String, sides := 8) -> void:
	var up := (b - a).normalized()
	var right := up.cross(Vector3.BACK).normalized() if absf(up.z) < 0.95 else up.cross(Vector3.RIGHT).normalized()
	_round((a + b) / 2.0, a.distance_to(b), base, top, color, sides, Basis(right, up, right.cross(up)))


func _ball(at: Vector3, size: Vector3, color: String) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 9
	mesh.rings = 4
	_part(mesh, color, at, Basis.from_scale(size))


func _palm(variant: int) -> void:
	var height: float = [6.8, 8.9, 10.7, 7.5][variant]
	var radius: float = [0.34, 0.30, 0.24, 0.44][variant]
	var previous := Vector3.ZERO
	var lean := Vector3((variant - 1.4) * 0.49, 0.0, 0.32)
	var previous_radius := radius * 1.31
	for segment in range(1, 13):
		var t := segment / 12.0
		var tip := lean * t * t + Vector3.UP * t * height
		var next_radius := radius * (1.0 - t * 0.29 + 0.31 * exp(-15.0 * t) + 0.26 * pow(t, 6.0))
		_pole(previous, tip, previous_radius, next_radius, "palm_bark", 12)
		previous = tip
		previous_radius = next_radius
	var rng := RandomNumberGenerator.new()
	rng.seed = 13211 + variant * 217
	# Staggered rows of pruned petiole bases form the pineapple-shaped neck.
	for row in 5:
		for spur in 9:
			var angle := (spur + 0.5 * (row % 2)) * TAU / 9.0
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var collar := previous + Vector3.UP * (row * 0.126 - 0.68) + out * radius * 0.80
			var knuckle := collar + out * (0.13 + row * 0.022) + Vector3.UP * 0.19
			_pole(collar, knuckle, 0.114, 0.062, "palm_bark", 5)
	var reach: float = [3.38, 3.75, 2.92, 3.65][variant]
	if variant == 2:
		for leaf in 28:
			var angle := leaf * 2.399963 + rng.randf_range(-0.15, 0.15)
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			_fan_frond(previous, direction, leaf / 27.0, rng)
		return
	for i in 33:
		var elevation := i / 32.0
		var angle := i * 2.399963 + rng.randf_range(-0.15, 0.15)
		var heading := Vector3(cos(angle), 0.0, sin(angle))
		var span := reach * sin(lerpf(0.65, 2.69, elevation)) * rng.randf_range(0.89, 1.06)
		var tip := lerpf(-2.87, 2.63, elevation) * rng.randf_range(0.83, 1.08)
		var color := Color("bb8951").lerp(Color("cfaa6e"), rng.randf()) if i < 4 else Color("c5e0bb").lerp(Color("fff6b8"), elevation * rng.randf_range(0.72, 1.0))
		_palm_frond(previous + Vector3.UP * (elevation - 0.5) * 0.59, heading, span,
				rng.randf_range(0.61, 1.31), tip, reach * rng.randf_range(0.22, 0.30), color)


func _palm_frond(at: Vector3, direction: Vector3, span: float, arch: float, tip: float, width: float, tint: Color) -> void:
	var side := Vector3.UP.cross(direction)
	var surface := _surface("palm_cards")
	var previous := PackedVector3Array()
	for step in range(9):
		var t := step / 8.0
		var center := at + direction * span * t + Vector3.UP * (arch * sin(PI * t) + tip * t)
		center += side * (0.14 * t * t)
		var fold := Vector3.UP * width * (0.32 + 0.57 * sin(t * PI))
		var points := PackedVector3Array([center - side * width - fold, center, center + side * width - fold])
		if step > 0:
			for wing in 2:
				var u := wing * 0.5
				var normal := (Vector3.UP + side * (wing * 2.0 - 1.0) * 0.41 - direction * (tip + PI * arch * cos(PI * t)) / span).normalized()
				for corner: Vector2i in [Vector2i(0,0), Vector2i(0,1), Vector2i(1,0), Vector2i(1,0), Vector2i(0,1), Vector2i(1,1)]:
					surface.set_normal(normal)
					surface.set_uv(Vector2(u + 0.5 * corner.x, 1.0 - (step - 1 + corner.y) / 8.0))
					surface.set_color(tint)
					surface.add_vertex(previous[wing + corner.x] if corner.y == 0 else points[wing + corner.x])
		previous = points


# California fan palm. Joined pleats open into individually hanging, split tips.
func _fan_frond(at: Vector3, direction: Vector3, tier: float, rng: RandomNumberGenerator) -> void:
	var axis := (direction + Vector3.UP * lerpf(-1.32, 1.65, tier)).normalized()
	var hub := at + axis * rng.randf_range(0.94, 1.42)
	_pole(at, hub, 0.055, 0.031, "light_bark", 5)
	var side := Vector3.UP.cross(direction)
	var radius := rng.randf_range(1.02, 1.48)
	var surface := _surface("fan_tissue")
	var dry := tier < 0.19
	var color := Color("896439") if dry else Color("436747").lerp(Color("8fa651"), rng.randf())
	var lift := (Vector3.UP - axis * axis.y).normalized()
	var left := hub
	for rib in range(22):
		var angle := lerpf(-1.39, 1.39, rib / 21.0)
		var aim := axis * cos(angle) + side * sin(angle)
		var lobe := radius * lerpf(0.78, 1.0, cos(angle))
		var joint := hub + aim * lobe * 0.68
		if rib > 0:
			var ridge := (left + joint) * 0.5 + lift * (0.04 + 0.05 * tier)
			var point := hub + aim * lobe * rng.randf_range(0.90, 1.1) - Vector3.UP * rng.randf_range(0.22, 0.56)
			for face: Array in [[hub, left, ridge], [left, point, ridge], [hub, ridge, joint], [ridge, point, joint]]:
				var normal: Vector3 = (face[1] - face[0]).cross(face[2] - face[0]).normalized()
				if normal.dot(lift) < 0.0:
					normal = -normal
				for corner: Vector3 in face:
					surface.set_normal(normal.lerp(lift, 0.34).normalized())
					surface.set_color(color.darkened(0.17) if corner == left else color)
					surface.set_uv(Vector2.ZERO)
					surface.add_vertex(corner)
		left = joint


func _blade(at: Vector3, direction: Vector3, length: float, crown: float, tip: float, width: float, color: String) -> void:
	var lateral := Vector3.UP.cross(direction)
	var last := at
	var last_side := at
	var last_other := at
	for index in range(1, 7):
		var t := index / 6.0
		var next := at + direction * length * t + Vector3.UP * (sin(t * PI) * crown + t * tip)
		var wing := lateral * width * sin(t * PI)
		var side := next + wing - Vector3.UP * wing.length() * 0.46
		var other := next - wing - Vector3.UP * wing.length() * 0.46
		_triangle(last, next, side, color)
		_triangle(last, side, last_side, color)
		_triangle(last, other, next, color)
		_triangle(last, last_other, other, color)
		last = next
		last_side = side
		last_other = other


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: String) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var surface := _surface(color + "_blade")
	for point in [a, b, c]:
		surface.set_normal(normal)
		surface.add_vertex(point)
	for point in [c, b, a]:
		surface.set_normal(-normal)
		surface.add_vertex(point)


func _tree(pine: bool, variant: int) -> void:
	var height: float = [8.6, 10.3, 7.2, 11.6][variant] if pine else [6.8, 7.8, 9.1, 6.6][variant]
	var rng := RandomNumberGenerator.new()
	rng.seed = (190 if pine else 241) + 77 * variant
	var leeward := Vector3((variant - 1.5) * 0.39, 0.0, 0.27)
	var previous := Vector3.ZERO
	for stem in range(1, 9):
		var t := stem / 8.0
		var at := leeward * t * t + Vector3.UP * t * height
		_pole(previous, at, lerpf(0.33, 0.036, (stem - 1) / 8.0), lerpf(0.33, 0.029, t), "bark", 11)
		previous = at
	var leaf_type := "pine_cards" if pine else ("lace_cards" if variant in [1, 3] else "oak_cards")
	for index in range(16 if pine else 12):
		var angle := index * 2.399963 + rng.randf_range(-0.3, 0.3)
		var fraction := 0.39 + index * (0.034 if pine else 0.044)
		var level := height * fraction
		var radial := rng.randf_range(1.7, 3.23) * sin(lerpf(0.96, 2.75, index / 16.0))
		if pine:
			radial *= 1.54 - index * 0.079
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var base := leeward * fraction * fraction + Vector3.UP * (level - 0.6)
		var middle := base + direction * radial * 0.63 + Vector3.UP * 0.34
		var tip := base + direction * radial + Vector3.UP * rng.randf_range(0.67, 1.48)
		_pole(base, middle, lerpf(0.132, 0.056, index / 16.0), 0.059, "bark")
		_pole(middle, tip, 0.058, 0.016, "bark")
		for j in range(12 if pine else 16):
			var center := middle.lerp(tip, rng.randf_range(0.16, 1.0))
			center += Vector3(rng.randf_range(-0.90, 0.90), rng.randf_range(-0.28, 0.88), rng.randf_range(-0.96, 0.96))
			var size := rng.randf_range(1.25, 2.13) if not pine else rng.randf_range(1.24, 2.18)
			var light := clampf(fraction * 0.53 + rng.randf() * 0.56, 0.0, 1.0)
			var shade := Color("b1c6a5").lerp(Color("fff5d6"), light)
			# Only jacarandas flower. The shrubs share this atlas but keep their green sprays.
			# Mark a whole spray with zero vertex alpha so the same colour survives the flat LOD.
			if leaf_type == "lace_cards" and j % 3 != 0 and center.y > level + 0.12:
				shade = Color("8545da").lerp(Color("f3abff"), light)
				shade.a = 0.0
			_leaf_patch(center, angle + j * 2.399963, size, size * (0.88 if pine else 0.96), shade, leaf_type)


func _leaf_patch(at: Vector3, angle: float, width: float, height: float, tint: Color, style: String) -> void:
	var across := Vector3(cos(angle), sin(angle * 2.3) * 0.26, sin(angle)).normalized() * width
	var up := Vector3(-sin(angle) * 0.54, 0.84, cos(angle) * 0.54).normalized() * height
	var rim := across.cross(up).normalized()
	var tip := at + up * 0.5 + rim * (height * 0.14)
	var foot := at - up * 0.5
	var mid := at + rim * (height * 0.24)
	var points := [tip - across * 0.5, tip + across * 0.5, foot - across * 0.5, foot + across * 0.5, mid]
	var uvs := [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE, Vector2(0.5, 0.5)]
	# Rotate the bottom spray so the stem starts at the foot of the card.
	if style == "lace_cards":
		for i in uvs.size():
			uvs[i] = Vector2(0.265 + uvs[i].y * 0.735, 0.596 + uvs[i].x * 0.402)
	var surface := _surface(style)
	var normal := Vector3(at.x, 1.17 + height * 0.4, at.z).normalized()
	for i: int in [0, 1, 4, 1, 3, 4, 3, 2, 4, 2, 0, 4]:
		surface.set_normal((normal + (points[i] - mid) * 0.23).normalized())
		surface.set_uv(uvs[i])
		surface.set_color(tint)
		surface.add_vertex(points[i])


func _shrub(agave: bool, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 702 + 31 * variant
	if agave:
		var size: float = [0.76, 1.03, 1.13, 0.83][variant]
		for index in 22:
			var t := index / 21.0
			var angle := index * 2.399963 + variant
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			var length := size * lerpf(0.80, 0.12, t) * rng.randf_range(0.85, 1.08)
			_blade(Vector3.UP * (0.04 + t * 0.16), direction, length, size * lerpf(0.16, 0.10, t),
					size * lerpf(0.18, 1.12, t), size * lerpf(0.105, 0.044, t),
					["sage", "pine", "sage", "mint"][index % 4])
		return
	var radius: float = [0.90, 0.73, 1.11, 0.69][variant]
	var height: float = [0.59, 0.72, 0.71, 0.62][variant]
	for index in 10:
		var angle := index * 2.399963 + variant
		var direction := Vector3(sin(angle), 0, cos(angle))
		var tip := direction * rng.randf_range(0.32, radius) + Vector3.UP * height * rng.randf_range(0.49, 1.09)
		_pole(Vector3(0.0, 0.035, 0.0), tip, 0.030, 0.011, "bark", 5)
		for leaf in 5:
			var center := tip + direction * rng.randf_range(-0.25, 0.20) + Vector3.UP * rng.randf_range(-0.07, 0.24)
			var size := rng.randf_range(0.53, 0.86)
			_leaf_patch(center, angle + leaf * 2.399, size, size * 0.87, Color("dddab8"),
					"oak_cards" if variant % 2 == 0 else "lace_cards")
		if variant in [1, 3]:
			# Sage inflorescences sit in whorls on stems just above the foliage.
			for spike in 2:
				var origin := tip + direction * rng.randf_range(-0.09, 0.24)
				var top := origin + Vector3.UP * rng.randf_range(0.33, 0.47) + direction * 0.09
				_pole(origin, top, 0.008, 0.003, "sage", 4)
				for whorl in 4:
					var cluster := origin.lerp(top, 0.48 + 0.155 * whorl)
					_round(cluster, 0.039, 0.036 - 0.003 * whorl, 0.024, "rose" if variant == 1 else "yellow", 5)


func _dune_grass(variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6041 + 117 * variant
	for blade in 17:
		var bearing := blade * 2.399963 + rng.randf_range(-0.15, 0.15)
		var along := Vector3(cos(bearing), 0.0, sin(bearing))
		var width := along.cross(Vector3.UP) * rng.randf_range(0.019, 0.034)
		var foot := along * rng.randf_range(0.02, 0.21)
		var height := rng.randf_range(0.32, 0.72)
		var bend := foot + along * 0.18 + Vector3.UP * (height * 0.72)
		var tip := bend + along * rng.randf_range(0.16, 0.44) + Vector3.UP * (height * 0.28)
		tip.x += 0.11
		var color := "dune_straw" if blade % 3 == variant % 3 else "dune_grass"
		_triangle(foot - width * 0.55, bend - width, bend + width, "dune_shade")
		_triangle(foot - width * 0.55, bend + width, foot + width * 0.55, "dune_shade")
		_triangle(bend - width, tip, bend + width, color)


func _boulevard_lamp() -> void:
	_box(Vector3(0, 0.14, 0), Vector3(0.39, 0.27, 0.39), "galvanized")
	_pole(Vector3.UP * 0.12, Vector3.UP * 5.86, 0.111, 0.073, "galvanized", 12)
	var last := Vector3.UP * 5.86
	var radius := 0.073
	for i in range(1, 10):
		var angle := i / 9.0 * PI * 0.5
		var next := Vector3(0, 5.86 + sin(angle) * 1.16, (cos(angle) - 1.0) * 1.68)
		var taper := lerpf(0.073, 0.043, i / 9.0)
		_pole(last, next, radius, taper, "galvanized", 12)
		last = next
		radius = taper
	_ball(last + Vector3(0, 0.013, -0.29), Vector3(0.21, 0.13, 0.51), "steel")
	_ball(BOULEVARD_LENS, Vector3(0.16, 0.043, 0.38), "lamp_lens")
	_box(Vector3(0, 1.19, 0.104), Vector3(0.092, 0.29, 0.023), "steel")
	for y: float in [2.78, 4.24]:
		_pole(Vector3(0.02, y, 0.092), Vector3(0.69, y, 0.092), 0.031, 0.022, "galvanized")
	for i in 12:
		var x0 := lerpf(0.17, 0.64, i / 12.0)
		var x1 := lerpf(0.17, 0.64, (i + 1.0) / 12.0)
		var fold0 := 0.092 + sin((x0 - 0.17) * 19.0) * 0.035
		var fold1 := 0.092 + sin((x1 - 0.17) * 19.0) * 0.035
		var low0 := Vector3(x0, 2.81, fold0)
		var low1 := Vector3(x1, 2.81, fold1)
		var high0 := low0 + Vector3.UP * 1.39
		var high1 := low1 + Vector3.UP * 1.39
		_triangle(low0, high0, high1, "banner_cloth")
		_triangle(low0, high1, low1, "banner_cloth")
		_triangle(low0, high1, high0, "banner_cloth")
		_triangle(low0, low1, high1, "banner_cloth")
