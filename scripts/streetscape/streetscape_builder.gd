extends RefCounted

const COLORS := {
	"steel": "21434a", "edge": "102e35", "cream": "e9d8bd", "wood": "ae7751",
	"bark": "826651", "light_bark": "aa886a", "dark_leaf": "24533c", "leaf": "3f7650",
	"lime": "688f4d", "pine": "356354", "sage": "739b77", "mint": "72abb2",
	"white": "f5ecd8", "red": "bb4238", "yellow": "f3b747", "green": "4bb36c",
	"water": "66c7ca", "rose": "c57465", "glass": "8ac4c6", "soil": "66533f",
	"dune_grass": "84904f", "dune_straw": "b3a36a", "dune_shade": "737b4d",
	"galvanized": "7f8988", "lamp_lens": "e1dbbb", "lantern_lens": "f3b747", "banner_cloth": "4e8d85",
}
const VARIANTS := ["palm", "tree", "pine", "shrub", "agave", "dune_grass", "bicycle"]
const CANOPY := ["palm", "tree", "pine"]
const LEAF_SHADER := preload("res://shaders/coastal_foliage.gdshader")
const BARK_SHADER := preload("res://shaders/coastal_bark.gdshader")
const LAMP_SHADER := preload("res://shaders/street_lamp_lens.gdshader")
const BOULEVARD_LENS := Vector3(0, 6.938, -2.0)
const LANTERN_LENS := Vector3(0, 4.15, -0.62)
const ATLAS := {
	"palm_cards": preload("res://assets/landscape/date_frond.png"),
	"oak_cards": preload("res://assets/landscape/live_oak_bough.png"),
	"lace_cards": preload("res://assets/landscape/jacaranda_canopy.png"),
	"pine_cards": preload("res://assets/landscape/shore_pine_spray.png"),
}
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Furniture := preload("res://scripts/streetscape/street_furniture.gd")

var surfaces: Dictionary = {}
var label_spec: Dictionary = {}


static func build(parent: Node3D, placements: Array, streamer: Node3D = null) -> Dictionary:
	var templates: Dictionary = {}
	var batches: Dictionary = {}
	var report := {"placed": 0, "batches": 0, "labels": 0, "skipped": 0}
	for placement in placements:
		if not placement is Dictionary or not placement.get("position") is Vector3:
			report.skipped += 1
			continue
		var kind: String = str(placement.get("kind", ""))
		var at: Vector3 = placement.position
		var variant: int = posmod(int(placement.get("variant", 0)), 4) if kind in VARIANTS else 0
		var model_key := "%s_%d" % [kind, variant]
		if not templates.has(model_key):
			if Furniture.Library.MODELS.has(kind):
				templates[model_key] = Furniture.template(kind)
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
		var distant := kind in CANOPY or kind == "pier_lantern"
		var view_distance := float(model.get("view_distance", 1820.0 if distant else 585.0))
		if streamer != null and not distant:
			var caption := Callable()
			if not model.label.is_empty():
				caption = _add_label.bind(transform, model.label, str(placement.get("text", "")))
				report.labels += 1
			streamer.register_instance(model_key, model.mesh, transform, view_distance, caption)
			report.placed += 1
			continue
		var tile_size := 260.0 if distant else 184.0
		var tile := Vector2i(floori(at.x / tile_size), floori(at.z / tile_size))
		var batch_key := "%s_%d_%d" % [model_key, tile.x, tile.y]
		if not batches.has(batch_key):
			batches[batch_key] = {"mesh": model.mesh, "transforms": [],
					"view_distance": view_distance}
		batches[batch_key].transforms.append(transform)
		if not model.label.is_empty():
			_add_label(parent, transform, model.label, str(placement.get("text", "")))
			report.labels += 1
		report.placed += 1
	for batch_key in batches:
		var batch: Dictionary = batches[batch_key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = batch.mesh
		multimesh.instance_count = batch.transforms.size()
		for index in multimesh.instance_count:
			multimesh.set_instance_transform(index, batch.transforms[index])
		var node := MultiMeshInstance3D.new()
		node.name = batch_key
		node.multimesh = multimesh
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
		if kind not in ["boulevard_lamp", "lantern", "pier_lantern"] and not Furniture.LOCAL_LIGHTS.has(kind):
			continue
		var boulevard := kind == "boulevard_lamp"
		var lens := BOULEVARD_LENS if boulevard else LANTERN_LENS
		var rotation := Basis(Vector3.UP, float(placement.get("rotation", 0.0)))
		var scale := maxf(0.01, float(placement.get("scale", 1.0)))
		if Furniture.LOCAL_LIGHTS.has(kind):
			var source: Dictionary = Furniture.LOCAL_LIGHTS[kind]
			result.append({"at": placement.position + rotation * source.lens * scale,
					"beam": rotation * source.beam, "range": source.range * scale, "color": source.color,
					"energy": source.energy, "boulevard": false, "scale": scale})
			continue
		result.append({
			"at": placement.position + rotation * (lens - Vector3.UP * 0.11) * scale,
			"beam": rotation * Vector3(0.0, -1.0, -0.52 if boulevard else -0.35),
			"scale": scale,
			"boulevard": boulevard,
		})
	return result


static func _add_label(parent: Node3D, transform: Transform3D, spec: Dictionary, custom: String) -> void:
	var label := Label3D.new()
	label.text = (custom.strip_edges() if not custom.strip_edges().is_empty() else str(spec.text)).left(72)
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = minf(spec.height / 64.0, spec.width / (maxi(label.text.length(), 1) * 43.0))
	label.modulate = Color(COLORS.get(spec.color, spec.color))
	label.double_sided = false
	label.visibility_range_end = 115.0
	label.transform = transform * Transform3D(Basis(Vector3.UP, PI), spec.at)
	parent.add_child(label)


func _model(kind: String, variant: int) -> Dictionary:
	match kind:
		"palm":
			_palm(variant)
		"tree", "pine":
			_tree(kind == "pine", variant)
		"shrub", "agave":
			_shrub(kind == "agave", variant)
		"dune_grass":
			_dune_grass(variant)
		"bicycle":
			_bicycle(variant)
		"lantern", "pier_lantern", "traffic_light":
			_light(kind == "traffic_light")
		"boulevard_lamp":
			_boulevard_lamp()
		"stop_sign", "speed_sign", "direction_sign", "street_sign", "wayfinding":
			_sign(kind)
		"bench", "bollard", "bus_stop", "fountain", "planter", "hydrant", "bin", "bike_rack", "lifeguard_tower":
			_furniture(kind)
		_:
			return {}
	var mesh := ArrayMesh.new()
	for color in surfaces:
		var surface: SurfaceTool = surfaces[color]
		if ATLAS.has(color) or color == "fan_tissue":
			var leaves := ShaderMaterial.new()
			leaves.shader = LEAF_SHADER
			if ATLAS.has(color):
				leaves.set_shader_parameter("canopy", ATLAS[color])
			surface.set_material(leaves)
			surface.commit(mesh)
			continue
		if color in ["palm_bark", "bark"]:
			var bark := ShaderMaterial.new()
			bark.shader = BARK_SHADER
			bark.set_shader_parameter("palm", color == "palm_bark")
			surface.set_material(bark)
			surface.commit(mesh)
			continue
		if color in ["lamp_lens", "lantern_lens"]:
			var lens := ShaderMaterial.new()
			lens.shader = LAMP_SHADER
			lens.set_shader_parameter("lens_tint", Color(COLORS[color]))
			lens.set_shader_parameter("day_emission", 0.20 if color == "lamp_lens" else 0.0)
			surface.set_material(lens)
			surface.commit(mesh)
			continue
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(COLORS[color.trim_suffix("_blade")])
		material.roughness = 0.48 if color in ["water", "glass", "steel", "mint"] else 0.85
		if color == "light_bark":
			Surfaces.triplanar_normal(material, Surfaces.PLASTER_NORMAL, 0.87, 0.55)
		if color == "glass":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color.a = 0.32
		if color == "galvanized":
			material.metallic = 0.42
			material.roughness = 0.57
		surface.set_material(material)
		surface.commit(mesh)
	return {"mesh": mesh, "label": label_spec}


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
		var color := Color("958052").lerp(Color("b2a46e"), rng.randf()) if i < 4 else Color("c2d5a5").lerp(Color("fff3c4"), elevation * rng.randf_range(0.72, 1.0))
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
	var color := Color("836645") if dry else Color("516f55").lerp(Color("86a071"), rng.randf())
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
			var shade := Color("b1c6a5").lerp(Color("fff5d6"), clampf(fraction * 0.53 + rng.randf() * 0.56, 0.0, 1.0))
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
	# Jacaranda's source sheet contains three separate sprays. Isolate the upper one.
	if style == "lace_cards":
		for i in uvs.size():
			uvs[i] = Vector2(0.13, 0.005) + uvs[i] * Vector2(0.86, 0.35)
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


func _bicycle(variant: int) -> void:
	var color := ["red", "pine", "mint", "yellow"][variant] as String
	var tire := TorusMesh.new()
	tire.inner_radius = 0.296
	tire.outer_radius = 0.363
	tire.rings = 20
	tire.ring_segments = 8
	var rim := TorusMesh.new()
	rim.inner_radius = 0.276
	rim.outer_radius = 0.310
	rim.rings = 20
	rim.ring_segments = 7
	var wheel_plane := Basis(Vector3.BACK, PI * 0.5)
	var front_wheel := Vector3(0, 0.365, -0.626)
	var rear_wheel := Vector3(0, 0.365, 0.591)
	for axle: Vector3 in [front_wheel, rear_wheel]:
		_part(tire, "edge", axle, wheel_plane)
		_part(rim, "cream", axle, wheel_plane)
		_pole(axle - Vector3.RIGHT * 0.078, axle + Vector3.RIGHT * 0.078, 0.025, 0.025, "steel")
		for i in 12:
			var segment := Vector2.from_angle(i * TAU / 12.0)
			var spoke := axle + Vector3(0, segment.x, segment.y) * 0.292
			_pole(axle, spoke, 0.0039, 0.0031, "steel", 5)
	var saddle := Vector3(0, 0.944, 0.25)
	var bracket := Vector3(0, 0.41, 0.12)
	var head := Vector3(0, 0.928, -0.43)
	var fork := head + Vector3(0, -0.16, -0.048)
	for tube: Array in [[saddle, head], [head, bracket], [bracket, saddle]]:
		_pole(tube[0], tube[1], 0.023, 0.022, color)
	for side: float in [-1.0, 1.0]:
		var dropout := Vector3.RIGHT * (side * 0.059)
		_pole(rear_wheel + dropout, bracket, 0.012, 0.018, color)
		_pole(rear_wheel + dropout, saddle, 0.013, 0.017, color)
		_pole(front_wheel + dropout, fork, 0.014, 0.022, color)
		var crank := bracket + Vector3(side * 0.095, 0.105 * side, 0.03)
		_pole(bracket + Vector3.RIGHT * side * 0.073, crank, 0.010, 0.013, "steel")
		_box(crank + Vector3.RIGHT * side * 0.042, Vector3(0.10, 0.029, 0.064), "edge")
	_pole(fork, head + Vector3(-0.02, 0.132, 0.014), 0.018, 0.014, "steel")
	_pole(saddle, saddle + Vector3(-0.006, 0.113, 0.017), 0.016, 0.016, "steel")
	_box(saddle + Vector3(0, 0.114, 0.036), Vector3(0.134, 0.052, 0.25), "edge")
	var bar := head + Vector3(0, 0.132, 0.01)
	_pole(bar - Vector3.RIGHT * 0.27, bar + Vector3.RIGHT * 0.27, 0.014, 0.014, "steel")
	_box(bar + Vector3(0, 0.018, -0.063), Vector3(0.077, 0.052, 0.105), "white")
	for side: float in [-1.0, 1.0]:
		_pole(bar + Vector3(side * 0.271, 0, 0.065), bar + Vector3.RIGHT * side * 0.174, 0.021, 0.018, "edge")
	_box(rear_wheel + Vector3(0, 0.342, 0.025), Vector3(0.083, 0.049, 0.11), "red")

func _light(traffic: bool) -> void:
	var height := 4.7 if traffic else 4.4
	_round(Vector3.UP * 0.26, 0.52, 0.26, 0.18, "edge")
	_pole(Vector3.ZERO, Vector3.UP * height, 0.108, 0.065, "steel")
	_round(Vector3.UP * (height - 0.08), 0.12, 0.14, 0.14, "cream")
	if traffic:
		_box(Vector3(0, height - 0.51, -0.22), Vector3(0.52, 1.27, 0.34), "edge")
		for index in 3:
			var at := Vector3(0, height - 0.12 - 0.38 * index, -0.411)
			_box(at + Vector3(0, 0.14, -0.075), Vector3(0.32, 0.07, 0.24), "steel")
			_round(at, 0.055, 0.121, 0.121, ["red", "yellow", "green"][index], 14, Basis(Vector3.RIGHT, PI / 2.0))
	else:
		_pole(Vector3.UP * (height - 0.19), Vector3(0, height, -0.58), 0.065, 0.047, "steel")
		_round(Vector3(0, height - 0.13, -0.62), 0.18, 0.34, 0.13, "steel")
		_round(LANTERN_LENS, 0.11, 0.26, 0.33, "lantern_lens", 12)
		_round(Vector3(0, height - 0.32, -0.62), 0.045, 0.29, 0.29, "edge", 12)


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


func _sign(kind: String) -> void:
	var height := 2.42 if kind == "stop_sign" or kind == "speed_sign" else 2.94
	_round(Vector3.UP * height / 2.0, height, 0.081, 0.061, "steel")
	_round(Vector3.UP * 0.075, 0.15, 0.16, 0.16, "cream")
	if kind == "stop_sign":
		var facing := Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, PI / 8.0)
		_round(Vector3(0, height, -0.075), 0.085, 0.55, 0.55, "white", 8, facing)
		_round(Vector3(0, height, -0.12), 0.025, 0.51, 0.51, "red", 8, facing)
		label_spec = {"text": "STOP", "at": Vector3(0, height, -0.143), "height": 0.28, "width": 0.84, "color": "white"}
	elif kind == "speed_sign":
		_box(Vector3(0, height, -0.085), Vector3(0.64, 0.81, 0.07), "edge")
		_box(Vector3(0, height, -0.124), Vector3(0.58, 0.75, 0.018), "white")
		label_spec = {"text": "25", "at": Vector3(0, height, -0.139), "height": 0.48, "width": 0.52, "color": "102e35"}
	else:
		var wide := 1.85 if kind == "direction_sign" else 1.40
		var deep := 0.53 if kind == "wayfinding" else 0.35
		_box(Vector3(0, height, -0.094), Vector3(wide + 0.085, deep + 0.08, 0.12), "cream")
		_box(Vector3(0, height, -0.155), Vector3(wide, deep, 0.022), "steel" if kind == "street_sign" else "pine")
		var caption: String = {"street_sign": "OCEAN AVE", "direction_sign": "PIER  →", "wayfinding": "BAY WALK"}[kind]
		label_spec = {"text": caption, "at": Vector3(0, height, -0.174), "height": deep * 0.82, "width": wide - 0.14, "color": "white"}


func _bench() -> void:
	for x in [-0.84, 0.84]:
		_box(Vector3(x, 0.22, 0), Vector3(0.13, 0.44, 0.47), "steel")
		_box(Vector3(x, 0.42, 0.23), Vector3(0.10, 0.82, 0.12), "steel")
		_box(Vector3(x, 0.65, -0.02), Vector3(0.09, 0.09, 0.55), "steel")
	for index in 5:
		_box(Vector3(0, 0.45, -0.24 + index * 0.107), Vector3(2.15, 0.065, 0.092), "wood")
	for index in 3:
		_box(Vector3(0, 0.61 + index * 0.102, 0.286), Vector3(2.15, 0.083, 0.06), "wood")


func _furniture(kind: String) -> void:
	match kind:
		"bench":
			_bench()
		"bollard":
			_round(Vector3.UP * 0.48, 0.96, 0.115, 0.115, "steel")
			_round(Vector3.UP * 0.83, 0.09, 0.121, 0.121, "cream")
			_round(Vector3.UP * 0.06, 0.12, 0.17, 0.15, "edge")
		"bus_stop":
			_bench()
			for x in [-1.62, 1.62]:
				_box(Vector3(x, 1.29, 0.69), Vector3(0.13, 2.58, 0.13), "steel")
				_box(Vector3(x, 1.29, -0.59), Vector3(0.11, 2.58, 0.11), "steel")
				_box(Vector3(x, 1.53, 0.06), Vector3(0.035, 1.82, 1.19), "glass")
			_box(Vector3(0, 1.52, 0.69), Vector3(3.21, 1.86, 0.035), "glass")
			_box(Vector3(0, 2.62, 0.02), Vector3(3.61, 0.16, 1.67), "steel")
			_box(Vector3(0, 2.74, 0.02), Vector3(3.49, 0.11, 1.59), "mint")
			_box(Vector3(0, 2.60, -0.825), Vector3(1.55, 0.25, 0.04), "edge")
			label_spec = {"text": "COAST TRANSIT", "at": Vector3(0, 2.60, -0.852), "height": 0.20, "width": 1.4, "color": "white"}
		"fountain":
			_round(Vector3.UP * 0.18, 0.36, 2.48, 2.48, "cream", 24)
			_round(Vector3.UP * 0.367, 0.025, 2.29, 2.29, "water", 24)
			for index in 24:
				var angle := index * TAU / 24.0
				_round(Vector3(cos(angle) * 2.36, 0.43, sin(angle) * 2.36), 0.14, 0.33, 0.32, "cream", 8)
			_round(Vector3.UP * 0.75, 0.76, 0.57, 0.23, "cream", 16)
			_round(Vector3.UP * 1.12, 0.17, 0.31, 0.71, "cream", 16)
			_round(Vector3.UP * 1.21, 0.032, 0.63, 0.63, "water", 16)
			_round(Vector3.UP * 1.43, 0.45, 0.06, 0.035, "water", 10)
			_ball(Vector3.UP * 1.66, Vector3(0.12, 0.07, 0.12), "water")
		"planter":
			_round(Vector3.UP * 0.34, 0.68, 0.56, 0.76, "rose")
			_round(Vector3.UP * 0.63, 0.14, 0.78, 0.81, "cream")
			_round(Vector3.UP * 0.715, 0.04, 0.72, 0.72, "soil")
			for index in 8:
				var angle := index * TAU / 8.0
				_blade(Vector3.UP * 0.72, Vector3(cos(angle), 0, sin(angle)), 0.63, 0.27, 0.46, 0.12, ["pine", "sage", "lime"][index % 3])
		"hydrant":
			_round(Vector3.UP * 0.09, 0.18, 0.24, 0.24, "edge")
			_round(Vector3.UP * 0.43, 0.62, 0.17, 0.18, "red")
			_round(Vector3.UP * 0.76, 0.12, 0.22, 0.15, "red")
			_round(Vector3.UP * 0.84, 0.09, 0.084, 0.084, "cream", 6)
			for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
				var at: Vector3 = Vector3.UP * 0.48 + direction * 0.08
				_pole(at, at + direction * 0.15, 0.10, 0.09, "red")
				_pole(at + direction * 0.15, at + direction * 0.20, 0.10, 0.10, "cream", 6)
		"bin":
			_round(Vector3.UP * 0.47, 0.94, 0.32, 0.40, "steel")
			_round(Vector3.UP * 0.95, 0.17, 0.43, 0.32, "edge")
			_box(Vector3(0, 0.90, -0.374), Vector3(0.37, 0.20, 0.083), "edge")
			_round(Vector3.UP * 0.69, 0.05, 0.397, 0.397, "mint")
		"bike_rack":
			for x in [-0.58, 0.0, 0.58]:
				_pole(Vector3(x, 0, -0.27), Vector3(x, 0.70, -0.27), 0.047, 0.047, "steel")
				_pole(Vector3(x, 0.70, -0.27), Vector3(x, 0.83, -0.13), 0.047, 0.047, "steel")
				_pole(Vector3(x, 0.83, -0.13), Vector3(x, 0.83, 0.13), 0.047, 0.047, "steel")
				_pole(Vector3(x, 0.83, 0.13), Vector3(x, 0.70, 0.27), 0.047, 0.047, "steel")
				_pole(Vector3(x, 0.70, 0.27), Vector3(x, 0, 0.27), 0.047, 0.047, "steel")
		"lifeguard_tower":
			_tower()


func _tower() -> void:
	for x in [-1.42, 1.42]:
		for z in [-1.30, 1.30]:
			_pole(Vector3(x * 1.10, 0, z * 1.11), Vector3(x, 1.75, z), 0.14, 0.14, "wood", 4)
	_box(Vector3(0, 1.79, 0), Vector3(3.72, 0.25, 3.40), "wood")
	_box(Vector3(0, 2.89, 0.32), Vector3(2.82, 2.12, 2.28), "mint")
	for x in [-0.82, 0.82]:
		_box(Vector3(x, 3.20, -0.85), Vector3(0.86, 0.67, 0.055), "edge")
		_box(Vector3(x, 3.20, -0.886), Vector3(0.73, 0.54, 0.030), "glass")
	_box(Vector3(0, 4.06, 0.32), Vector3(3.40, 0.27, 2.82), "cream")
	_box(Vector3(0, 4.23, 0.32), Vector3(3.08, 0.13, 2.59), "rose")
	for index in 9:
		_box(Vector3(0, 0.21 + index * 0.196, -3.60 + index * 0.227), Vector3(0.95, 0.10, 0.30), "wood")
	for x in [-0.57, 0.57]:
		_pole(Vector3(x, 0.76, -3.62), Vector3(x, 2.65, -1.60), 0.043, 0.043, "cream")
		for index in 4:
			var top := Vector3(x, 0.76 + index * 0.63, -3.62 + index * 0.673)
			_pole(top - Vector3.UP * 0.65, top, 0.039, 0.039, "cream")
	_box(Vector3(0, 2.58, -0.856), Vector3(1.68, 0.32, 0.055), "edge")
	label_spec = {"text": "LIFEGUARD 01", "at": Vector3(0, 2.58, -0.892), "height": 0.25, "width": 1.58, "color": "white"}

