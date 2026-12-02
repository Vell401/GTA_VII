extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Retail := preload("res://scripts/buildings/retail_interior.gd")
const StreetReflections := preload("res://scripts/buildings/street_reflections.gd")

const TOWER_VARIANTS := 12
const HOUSE_VARIANTS := 30
const MIDRISE_VARIANTS := 6
const WAREHOUSE_VARIANTS := 4
const MIDRISE_FOOTPRINT := Vector2(0.95, 0.93)
const PALOMA_CORNERS := ["L_07_00_1_0", "L_07_01_0_0"]
const DISTRICT_TILE := 420.0
const HOUSE_SHELL_TILE := 1800.0

const GLASS := Color(0.26, 0.39, 0.45, 0.5)
const ARCHITECTURE := preload("res://scripts/buildings/architecture.gdshader")
const FRAME := Color("#383b3c")
const LIGHT_TRIM := Color("#ded7c3")
const DARK_ROOF := Color("#414753")
const METAL := Color(0.65, 0.68, 0.69, 0.2)
const CONCRETE := Color("#93928a")

# Positions are lot centers. Each row terminates before the existing Arc and Aster approaches.
const PALOMA_INFILL := [
	["Rhea Florist", Vector2(29.3, -786.6), Vector3(11.9, 9.8, 15.2), PI],
	["Paloma Letterpress", Vector2(43.1, -786.0), Vector3(14.8, 17.2, 16.4), PI],
	["Aster Records", Vector2(57.6, -785.9), Vector3(13.45, 13.9, 16.2), PI],
	["Citrus Books", Vector2(131.1, -820.3), Vector3(8.7, 12.4, 17.2), PI * 0.5],
	["Moss & Linen", Vector2(132.6, -810.7), Vector3(9.8, 15.2, 18.0), PI * 0.5],
]


const PALOMA_ROW_CONNECTORS := [
	["Laurel Type Studio", Vector2(-317.5, -782.7), Vector3(9.8, 12.9, 16.4), PI],
	["Marble & Reed", Vector2(-280.5, -781.9), Vector3(13.2, 15.4, 17.9), PI],
	["Kite Workshop", Vector2(-160.5, -781.4), Vector3(13.0, 10.3, 16.9), PI],
	["Blue Salt Tea", Vector2(-120.5, -781.9), Vector3(11.9, 12.1, 17.7), PI],
	["Coral Court West", Vector2(319.5, -571.3), Vector3(9.9, 15.6, 16.6), 0.0],
	["Coral Court East", Vector2(359.5, -572.0), Vector3(8.7, 13.8, 17.3), 0.0],
	["Bixby Court", Vector2(479.5, -741.9), Vector3(12.5, 14.1, 24.7), 0.0],
]

const STREET_STONE := 0
const STREET_TILE := 1
const STREET_RESIDENTIAL := 2
const SKYLINE_STEPS := {
	"L_04_00_1_0": 39.0,
	"L_05_01_0_2": 54.0,
	"L_07_00_0_2": 37.0,
	"L_07_01_1_2": 47.0,
	"L_08_02_0_0": 29.0,
}


const SHOP_PRINT := 0
const SHOP_REPAIR := 1
const SHOP_CAFE := 2
const SHOP_NAMES := ["CIVIC PRESS", "HARBOR REPAIR", "AVA CYCLE WORKS", "BAY LAUREL GOODS", "COAST CERAMICS", "SOUTH BOOKS"]
const SHOP_TYPES := [SHOP_PRINT, SHOP_REPAIR, SHOP_REPAIR, SHOP_CAFE, SHOP_CAFE, SHOP_PRINT]


const SHOP_FEATURES := [
	"L_04_00_1_2", "L_04_00_1_1", "Laurel Type Studio", "Pacific Gallery",
	"Rhea Florist", "Citrus Books", "L_07_00_1_0", "L_07_01_0_0",
]

# Vertex colors select the opaque facade finish. Shop windows use an optional transparent surface.
class Geometry:
	var surface := SurfaceTool.new()
	var solids: Array = []
	var under_canopy: Array[Dictionary] = []
	var cabinet_strip := Vector3.ZERO
	var cabinet_axis := Vector3.RIGHT
	var cabinet_half_length := 0.0
	var cabinet_lens := false
	var glazing: SurfaceTool
	var shop_type := SHOP_PRINT

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_uv(Vector2.ZERO)

	func face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		var normal := (c - a).cross(b - a).normalized()
		for point in [a, b, c]:
			if cabinet_half_length > 0.0:
				var along := clampf((point - cabinet_strip).dot(cabinet_axis), -cabinet_half_length, cabinet_half_length)
				var light_ray: Vector3 = cabinet_strip + along * cabinet_axis - point
				var distance_squared := maxf(light_ray.length_squared(), 0.001)
				var incidence := maxf(normal.dot(light_ray / sqrt(distance_squared)), 0.0)
				var illumination := (incidence + 0.18) / (0.66 + distance_squared * 0.68)
				surface.set_uv(Vector2(illumination, -2.0 if cabinet_lens else -1.0))
			surface.set_normal(normal)
			surface.set_color(color)
			surface.add_vertex(point)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
		face(a, b, c, color)
		face(a, c, d, color)

	# UVs mark the edges of an individual recessed window for interior mapping.
	func window_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
		var normal := (c - a).cross(b - a).normalized()
		var points := [a, b, c, d]
		var corners := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
		for index in [0, 1, 2, 0, 2, 3]:
			surface.set_normal(normal)
			surface.set_color(color)
			surface.set_uv(corners[index])
			surface.add_vertex(points[index])
		surface.set_uv(Vector2.ZERO)

	func box(center: Vector3, size: Vector3, color: Color, solid := false) -> void:
		var lo := center - size * 0.5
		var hi := center + size * 0.5
		var a := Vector3(lo.x, lo.y, lo.z)
		var b := Vector3(hi.x, lo.y, lo.z)
		var c := Vector3(hi.x, hi.y, lo.z)
		var d := Vector3(lo.x, hi.y, lo.z)
		var e := Vector3(lo.x, lo.y, hi.z)
		var f := Vector3(hi.x, lo.y, hi.z)
		var g := Vector3(hi.x, hi.y, hi.z)
		var h := Vector3(lo.x, hi.y, hi.z)
		quad(a, b, c, d, color)
		quad(f, e, h, g, color)
		quad(e, a, d, h, color)
		quad(b, f, g, c, color)
		quad(d, c, g, h, color)
		quad(e, f, b, a, color)
		if solid:
			solids.append([center, size])

	func pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
		if glazing == null:
			glazing = SurfaceTool.new()
			glazing.begin(Mesh.PRIMITIVE_TRIANGLES)
		var normal := (c - a).cross(b - a).normalized()
		for point in [a, b, c, a, c, d]:
			glazing.set_normal(normal)
			glazing.set_color(color)
			glazing.add_vertex(point)

	func rod(a: Vector3, b: Vector3, radius: float, color: Color, sides := 7) -> void:
		var axis := (b - a).normalized()
		var tangent := axis.cross(Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP).normalized()
		var bitangent := axis.cross(tangent)
		for edge in sides:
			var start := TAU * edge / sides
			var end := TAU * (edge + 1) / sides
			var r0 := (tangent * cos(start) + bitangent * sin(start)) * radius
			var r1 := (tangent * cos(end) + bitangent * sin(end)) * radius
			quad(a + r1, a + r0, b + r0, b + r1, color)
			face(a, a + r0, a + r1, color)
			face(b, b + r1, b + r0, color)

	func finish(material: Material, window_material: Material = null) -> ArrayMesh:
		surface.set_material(material)
		surface.index()
		var mesh := surface.commit()
		if glazing != null:
			glazing.set_material(window_material)
			glazing.index()
			glazing.commit(mesh)
		return mesh


static func supplemental_lots(lots: Array) -> Dictionary:
	var infill := _infill_lots(lots, PALOMA_INFILL)
	return {
		"infill": infill,
		"row_connectors": _infill_lots(lots + infill, PALOMA_ROW_CONNECTORS, true),
	}


static func build(parent: Node3D, lots: Array, streamer: Node3D = null,
		include_infill := true) -> Dictionary:
	var material := ShaderMaterial.new()
	material.shader = ARCHITECTURE
	material.set_shader_parameter("plaster_map", Surfaces.PLASTER)
	material.set_shader_parameter("plaster_normal", Surfaces.PLASTER_NORMAL)
	material.set_shader_parameter("brick_map", Surfaces.BRICK)
	material.set_shader_parameter("brick_normal", Surfaces.BRICK_NORMAL)
	var window_material := StandardMaterial3D.new()
	window_material.vertex_color_use_as_albedo = true
	window_material.vertex_color_is_srgb = true
	window_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	window_material.roughness = 0.19
	window_material.metallic_specular = 0.64
	window_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var counts := {"tower": 0, "house": 0, "midrise": 0, "warehouse": 0}
	var catalog := {}
	var retail_models := {}
	var fitted_lights: Array[Dictionary] = []
	var retail_finish := Retail.material()
	var shop_rooms := 0
	var groups := {}
	var house_facades := {}
	var facade_faces := {}
	var house_detail_triangles := 0
	var house_shell_triangles := 0
	var collider_count := 0
	var street_counts := [0, 0, 0]
	var campus_count := 0
	var ordinary_midrise_count := 0
	var root := Node3D.new()
	root.name = "Buildings"
	parent.add_child(root)
	var shape_cache := {}
	var extra := supplemental_lots(lots) if include_infill else {"infill": [], "row_connectors": []}
	var infill: Array = extra.infill
	var row_connectors: Array = extra.row_connectors
	var display_glass := ShaderMaterial.new()
	display_glass.shader = preload("res://scripts/buildings/display_glass.gdshader")
	var reflections := StreetReflections.new(lots + infill + row_connectors)
	reflections.bind(display_glass)
	reflections.bind(material)
	for lot: Dictionary in lots + infill + row_connectors:
		var kind: String = lot.get("kind", "house")
		if not counts.has(kind):
			continue
		var variant_count: int = {
			"tower": TOWER_VARIANTS, "house": HOUSE_VARIANTS,
			"midrise": MIDRISE_VARIANTS, "warehouse": WAREHOUSE_VARIANTS
		}[kind]
		var variant := posmod(int(lot.get("variant", 0)), variant_count)
		var size := Vector3(
			maxf(1.0, float(lot.get("width", 10.0))),
			maxf(2.0, float(lot.get("height", 6.0))),
			maxf(1.0, float(lot.get("depth", 10.0))))
		var lot_id: String = lot.get("id", "")
		var paloma_front := PALOMA_CORNERS.find(lot_id)
		var infill_design: int = lot.get("infill", -1)
		var position: Vector3 = lot.get("position", Vector3.ZERO)
		var street_family := -1
		var skyline_height := 0.0
		var campus: bool = lot.get("campus_front", false)
		var laurel_corner := lot_id == "L_05_00_2_0"
		var atelier := laurel_corner or lot_id in ["Pacific Gallery", "Laurel Type Studio",
			"Marble & Reed", "L_04_00_1_2", "L_04_00_1_1"]
		if campus:
			campus_count += 1
		if kind == "midrise" and paloma_front < 0 and infill_design < 0:
			street_family = lot.get("street_family", street_family_for(lot_id, position))
			if street_family >= 0:
				street_counts[street_family] += 1
				skyline_height = SKYLINE_STEPS.get(lot_id, 0.0)
				if campus and size.y >= 28.0:
					skyline_height = size.y
					size.y *= 0.79
			else:
				ordinary_midrise_count += 1
		var shop_type: int = SHOP_TYPES[variant % SHOP_TYPES.size()]
		if paloma_front >= 0:
			shop_type = SHOP_CAFE if paloma_front == 0 else SHOP_PRINT
		elif infill_design >= 0 or lot.has("street_family"):
			shop_type = _named_shop_type(lot_id, shop_type)
		elif lot_id == "Arc Maritime":
			shop_type = SHOP_REPAIR
		var grid_id := lot_id.split("_") if lot_id.begins_with("L_") else PackedStringArray()
		var open_shop := kind == "midrise" and paloma_front < 0 and street_family < 0 and infill_design < 0 \
			and grid_id.size() == 5 and size.x >= 15.0 and size.z >= 11.0 and size.y >= 8.0
		var geometry_key := [kind, variant, size, paloma_front, infill_design, street_family, skyline_height, laurel_corner, shop_type, atelier, open_shop]
		if not catalog.has(geometry_key):
			var geo := Geometry.new()
			geo.shop_type = shop_type
			match kind:
				"tower": _tower(geo, variant, size)
				"house":
					if streamer:
						var details := Geometry.new()
						_house(geo, variant, size, details)
						var mesh := details.finish(material)
						house_facades[geometry_key] = mesh
						facade_faces[geometry_key] = mesh.surface_get_array_index_len(0) / 3
					else:
						_house(geo, variant, size)
				"midrise":
					if infill_design >= 0:
						_infill_building(geo, size, infill_design)
					elif paloma_front >= 0:
						_paloma_corner(geo, size, paloma_front)
					elif street_family >= 0:
						_street_building(geo, size, street_family, variant, skyline_height, laurel_corner, atelier)
					else:
						_commercial(geo, variant, size, false, open_shop)
				"warehouse": _commercial(geo, variant, size, true)
			catalog[geometry_key] = [geo.finish(material, display_glass if open_shop else window_material),
				geo.solids, geo.under_canopy]
		var pose := Transform3D(Basis(Vector3.UP, float(lot.get("rotation", 0.0))), position)
		for fitting: Dictionary in catalog[geometry_key][2]:
			fitted_lights.append({"mount": pose * fitting.mount, "target": pose * fitting.target,
				"outward": pose.basis * fitting.outward, "stock": fitting.stock})
		if open_shop:
			var tenant := Retail.frontage_style(int(grid_id[1]), int(grid_id[2]), int(grid_id[3]), int(grid_id[4])) % Retail.NAMES.size()
			var front := pose.translated_local(Vector3.FORWARD * size.z * MIDRISE_FOOTPRINT.y * 0.5)
			Retail.stations(root, streamer, retail_models, Geometry, retail_finish, front,
				size.x * MIDRISE_FOOTPRINT.x - 0.46, tenant)
			shop_rooms += 1
		if house_facades.has(geometry_key):
			var facade: Mesh = house_facades[geometry_key]
			streamer.register_house_facade(facade, pose)
			house_detail_triangles += int(facade_faces[geometry_key])
			house_shell_triangles += (catalog[geometry_key][0] as ArrayMesh).surface_get_array_index_len(0) / 3
		if infill_design >= 0:
			_infill_front(root, pose, size, infill_design, lot_id)
		elif paloma_front >= 0:
			_paloma_signs(root, pose, size, paloma_front)
			var start := Vector2(112.6, position.z - size.z * 0.63)
			var extent := Vector2(position.x - size.x * 0.475 + 2.4 - start.x, size.z * 1.26)
			_paved_apron(root, start, extent, Color("#b8a695") if paloma_front == 0 else Color("#abb9b3"))
			_paloma_patios(root, material, position, paloma_front)
		elif lot_id == "Arc Maritime":
			_paved_apron(root, Vector2(position.x - 26.0, position.z + 18.8),
				Vector2(56.0, 15.0), Color("#aaa69b"))
			_paved_apron(root, Vector2(position.x + 23.8, position.z - 17.0),
				Vector2(8.6, 35.9), Color("#aaa69b"))
			_maritime_forecourt(root, material, position)
		if street_family >= 0:
			if not campus:
				_street_front_walk(root, pose, size, street_family)
			if laurel_corner:
				_bay_laurel_side_court(root, material, pose)
				_street_walk_display(root, material, Vector2(-208.3, -848.6), PI * 0.5, false, fitted_lights)
			if street_family != STREET_RESIDENTIAL and (campus or (variant + int(roundf(position.x))) % 3 != 1):
				_street_shop_sign(root, pose, size, variant, lot_id if lot.has("street_family") else "")
			if campus:
				_campus_entry_terrace(root, material, pose, size, street_family, lot.get("campus_apron", 4.0))
			if lot_id == "Pacific Gallery":
				_street_walk_display(root, material, Vector2(-194.8, -583.7), 0.0, true, fitted_lights)
				_gallery_blade_sign(root, material, pose, size)
		if lot_id in SHOP_FEATURES:
			_shop_threshold_display(root, material, pose, size, shop_type)
		# Distant residential bodies have few triangles; use larger instance groups
		# to retain the skyline without a draw call per house or facade cell.
		var tile_size := HOUSE_SHELL_TILE if house_facades.has(geometry_key) else DISTRICT_TILE
		var chunk := Vector2i(floori(position.x / tile_size), floori(position.z / tile_size))
		var group_key := [chunk, geometry_key]
		if not groups.has(group_key):
			groups[group_key] = []
		groups[group_key].append(pose)
		var body := StaticBody3D.new()
		body.name = str(lot.get("id", kind)).validate_node_name()
		root.add_child(body, true)
		body.transform = pose
		for solid: Array in catalog[geometry_key][1]:
			var dimensions: Vector3 = solid[1]
			var cut: float = solid[2] if solid.size() == 3 else 0.0
			var shape_key := [dimensions, cut]
			if not shape_cache.has(shape_key):
				if cut > 0.0:
					var shape := ConvexPolygonShape3D.new()
					var points := PackedVector3Array()
					for point: Vector3 in _footprint(dimensions, cut):
						points.append(point - Vector3.UP * dimensions.y * 0.5)
						points.append(point + Vector3.UP * dimensions.y * 0.5)
					shape.points = points
					shape_cache[shape_key] = shape
				else:
					var shape := BoxShape3D.new()
					shape.size = dimensions
					shape_cache[shape_key] = shape
			var collision := CollisionShape3D.new()
			collision.position = solid[0]
			collision.shape = shape_cache[shape_key]
			body.add_child(collision)
			collider_count += 1
		counts[kind] += 1
	for group_key: Array in groups:
		var transforms: Array = groups[group_key]
		var mesh: ArrayMesh = catalog[group_key[1]][0]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i, transforms[i])
		var display := MultiMeshInstance3D.new()
		display.multimesh = batch
		root.add_child(display)
	counts["house_shell_triangles"] = house_shell_triangles
	counts["house_detail_triangles"] = house_detail_triangles
	counts["geometry_variants"] = catalog.size()
	counts["batches"] = groups.size()
	counts["paloma_infill"] = infill.size()
	counts["row_connectors"] = row_connectors.size()
	counts["campus_fronts"] = campus_count
	counts["recessed_midrise_fronts"] = ordinary_midrise_count
	counts["furnished_shop_rooms"] = shop_rooms
	counts["shop_fitout_models"] = retail_models.size()
	counts["fitted_lights"] = fitted_lights
	counts["historic_fronts"] = street_counts[STREET_STONE]
	counts["ceramic_fronts"] = street_counts[STREET_TILE]
	counts["residential_fronts"] = street_counts[STREET_RESIDENTIAL]
	counts["collision_shapes"] = collider_count
	counts["lots"] = counts["tower"] + counts["house"] + counts["midrise"] + counts["warehouse"]
	return counts


# Build a panel on any side, with u measured along the facade and y above the lot.
static func _panel(geo: Geometry, center: Vector3, size: Vector3, side: int,
		u: float, y: float, width: float, height: float, color: Color, offset := 0.025) -> void:
	var turn := Basis(Vector3.UP, float(side) * PI * 0.5)
	var depth := size.z if side % 2 == 0 else size.x
	var z := -depth * 0.5 - offset
	var x := u - width * 0.5
	var a := center + turn * Vector3(x, y, z)
	var b := center + turn * Vector3(x + width, y, z)
	var c := center + turn * Vector3(x + width, y + height, z)
	var d := center + turn * Vector3(x, y + height, z)
	if color.a > 0.35 and color.a < 0.65 and height > 0.7 and width < 9.0:
		geo.window_quad(a, b, c, d, color)
	else:
		geo.quad(a, b, c, d, color)


static func _footprint(size: Vector3, cut: float) -> PackedVector3Array:
	var x := size.x * 0.5
	var z := size.z * 0.5
	return PackedVector3Array([
		Vector3(-x + cut, 0, -z), Vector3(x - cut, 0, -z),
		Vector3(x, 0, -z + cut), Vector3(x, 0, z - cut),
		Vector3(x - cut, 0, z), Vector3(-x + cut, 0, z),
		Vector3(-x, 0, z - cut), Vector3(-x, 0, -z + cut),
	])


static func _mass(geo: Geometry, center: Vector3, size: Vector3, cut: float, color: Color, corner: Color, solid: bool) -> void:
	if cut <= 0.0:
		geo.box(center, size, color, solid)
		return
	var edge := _footprint(size, cut)
	var half_height := Vector3.UP * size.y * 0.5
	for i in edge.size():
		var a := center + edge[i]
		var b := center + edge[(i + 1) % edge.size()]
		geo.quad(a - half_height, b - half_height, b + half_height, a + half_height, color if i % 2 == 0 else corner)
		if i % 2 != 0 and corner.a < 0.65 and size.y > 4.0:
			var outside := (Vector3.UP.cross(b - a)).normalized() * 0.022
			var intervals := clampi(roundi(size.y / 3.8), 1, 32)
			for floor_index in intervals:
				var y := (floor_index + 0.16) * size.y / intervals - size.y * 0.5
				var low := outside + Vector3.UP * y
				var high := low + Vector3.UP * 0.09
				geo.quad(a + low, b + low, b + high, a + high, color.darkened(0.18))
		geo.face(a + half_height, b + half_height, center + half_height, color)
		geo.face(b - half_height, a - half_height, center - half_height, color)
	if solid:
		geo.solids.append([center, size, cut])


static func _edge_box(geo: Geometry, center: Vector3, size: Vector3, side: int,
		u: float, y: float, reach: float, dimensions: Vector3, color: Color, solid := false) -> void:
	var turn := Basis(Vector3.UP, side * PI * 0.5)
	var depth := size.z if side % 2 == 0 else size.x
	var world_size := dimensions if side % 2 == 0 else Vector3(dimensions.z, dimensions.y, dimensions.x)
	geo.box(center + turn * Vector3(u, y, -depth * 0.5 - reach), world_size, color, solid)


static func _storefront(geo: Geometry, center: Vector3, size: Vector3, side: int,
		span: float, height: float, color: Color, style: int) -> void:
	var accents := [Color("#17645e"), Color("#ae563a"), Color("#31577a"), Color("#986326"), Color("#743d4d"), Color("#375465")]
	var accent: Color = accents[style % accents.size()]
	var units := clampi(roundi(span / 5.2), 1, 13)
	var bay := span * 0.98 / units
	var h := minf(4.5, height * 0.94)
	_edge_box(geo, center, size, side, 0, h * 0.08, 0.04, Vector3(span, h * 0.16, 0.22), color.darkened(0.35))
	for i in units:
		var u := (float(i) + 0.5 - units * 0.5) * bay
		var tint := GLASS.lerp(Color(0.53, 0.40, 0.25, 0.5), 0.52 if (i + side + style) % 4 == 0 else 0.16)
		_panel(geo, center, size, side, u, h * 0.13, bay * 0.88, h * 0.72, FRAME, 0.07)
		_panel(geo, center, size, side, u, h * 0.17, bay * 0.78, h * 0.59, tint, 0.10)
		_edge_box(geo, center, size, side, u - bay * 0.46, h * 0.48, 0.07,
			Vector3(bay * 0.10, h * 0.96, 0.25), color.lightened(0.19))
		_edge_box(geo, center, size, side, u, h * 0.66, 0.12, Vector3(bay * 0.84, 0.08, 0.12), METAL.darkened(0.38))
		_edge_box(geo, center, size, side, u + bay * 0.24, h * 0.39, 0.12, Vector3(0.08, h * 0.53, 0.12), FRAME)
		if side == 0 or i % 2 == 0:
			var awning := minf(bay * 0.24, 0.76)
			_edge_box(geo, center, size, side, u, h * 0.80, awning * 0.42, Vector3(bay * 0.87, 0.15, awning), accent)
			_edge_box(geo, center, size, side, u, h * 0.75, awning * 0.91, Vector3(bay * 0.87, 0.10, 0.07), accent.lightened(0.25))
			_edge_box(geo, center, size, side, u + bay * 0.30, h * 0.40, 0.15, Vector3(0.05, 0.29, 0.08), METAL)


static func _tower_block(geo: Geometry, center: Vector3, size: Vector3, style: int, color: Color, glass: Color,
		cut := 0.0, podium := false) -> void:
	var language := style % 6
	var corner := glass.darkened(0.18) if cut > 0.0 and language in [0, 3, 5] else color.darkened(0.22)
	_mass(geo, center + Vector3.UP * size.y * 0.5, size, cut, color, corner, true)
	var lobby_height := minf(size.y * 0.75, 4.7) if podium else 0.0
	var upper_height := size.y - lobby_height
	var floors := clampi(roundi(upper_height / (4.4 if language in [1, 4] else 3.8)), 1, 32)
	var floor_height := upper_height / floors
	for side in 4:
		var span := (size.x if side % 2 == 0 else size.z) - cut * 2.0
		if podium:
			_storefront(geo, center, size, side, span, lobby_height, color, style)
		var bays := clampi(roundi(span / (3.7 if language in [1, 4] else 2.9)), 1, 14)
		var bay := span / bays
		for i in floors:
			var floor_y := lobby_height + i * floor_height
			var y := floor_y + floor_height * 0.12
			if language in [0, 2, 3, 5]:
				_panel(geo, center, size, side, 0, y, span * 0.993, floor_height * 0.81,
					glass.darkened(0.37) if language in [0, 3, 5] else color.darkened(0.42), 0.035)
			if language in [2, 4] or (language == 5 and i % 3 == 0):
				_edge_box(geo, center, size, side, 0, floor_y + floor_height * 0.08, 0.02,
					Vector3(span, minf(0.18, floor_height * 0.12), minf(0.58, bay * 0.22)), color.lightened(0.22))
			for col in bays:
				var u := (float(col) + 0.5 - bays * 0.5) * bay
				var tint := glass.lightened(float((i * 7 + col * 3 + side * 2 + style) % 11) * 0.024)
				if (i * 11 + col * 13 + side * 5 + style) % 43 == 0:
					tint = Color(0.59, 0.46, 0.28, 0.5)
				var width := bay * ([0.96, 0.74, 0.87, 0.96, 0.65, 0.93][language] as float)
				var height := floor_height * (0.82 if language in [0, 3, 5] else 0.65)
				if language in [1, 4]:
					_panel(geo, center, size, side, u, y + floor_height * 0.035, width * 1.12, height * 1.12, color.darkened(0.48), 0.031)
				_panel(geo, center, size, side, u, y + floor_height * 0.08, width, height, tint, 0.056)
				if language in [0, 3, 5]:
					_panel(geo, center, size, side, u, y + floor_height * 0.10, width, floor_height * 0.13,
						tint.darkened(0.34), 0.065)
				if podium:
					_edge_box(geo, center, size, side, u, y + floor_height * 0.04, 0.02,
						Vector3(width * 1.11, 0.11, 0.24), color.lightened(0.33))
		if language in [0, 1, 3, 5]:
			for col in range(0, bays + 1, 2 if language == 0 else 1):
				var u := (float(col) - bays * 0.5) * bay
				var rib := color.lightened(0.31) if language in [1, 5] else Color(0.37, 0.47, 0.52, 0.2)
				var width := minf(bay * 0.20, 0.28 if language in [0, 3] else 0.54)
				_edge_box(geo, center, size, side, clampf(u, -span * 0.5 + width, span * 0.5 - width),
					lobby_height + upper_height * 0.49, 0.025, Vector3(width, upper_height * 0.98, 0.52), rib)

		if upper_height > 45.0 and style in [0, 2, 8]:
			# Service levels interrupt the floor grid with recessed mechanical louvers.
			var level := lobby_height + floorf(floors * 0.70) * floor_height
			var belt := minf(2.35, floor_height * 0.66)
			_edge_box(geo, center, size, side, 0, level + belt * 0.50, 0.10,
				Vector3(span * 0.98, belt, 0.18), Color("#3d5059"))
			for rail in 4:
				_edge_box(geo, center, size, side, 0, level + (rail + 0.5) * belt / 4.0, 0.22,
					Vector3(span * 0.98, 0.12, 0.21), METAL.darkened(0.13))
		if upper_height > 60.0 and style in [7, 11] and side % 2 == 0:
			# Two exoskeletons run up the outer curtain walls of the twin shafts.
			var face_basis := Basis(Vector3.UP, side * PI * 0.5)
			var facade_z := -size.z * 0.5 - 0.31
			var tiers := maxi(2, roundi(upper_height / (span * 0.95)))
			var brace := Color(0.70, 0.77, 0.78, 0.2)
			for tier in tiers:
				var y0 := lobby_height + upper_height * tier / tiers
				var y1 := lobby_height + upper_height * (tier + 1) / tiers
				var left := -span * 0.46 if tier % 2 == 0 else span * 0.46
				var start := center + face_basis * Vector3(left, y0, facade_z)
				var finish := center + face_basis * Vector3(-left, y1, facade_z)
				geo.rod(start, finish, minf(span * 0.032, 0.40), brace, 6)


static func _crown(geo: Geometry, top: Vector3, size: Vector3, stone: Color, style: int, thickness: float) -> void:
	var screen_h := minf(2.4, thickness * 1.8)
	var screen := Vector3(size.x * 0.48, screen_h, size.z * 0.44)
	var screen_top := top + Vector3.UP * screen_h
	var trim := stone.darkened(0.29)
	geo.box(top + Vector3.UP * screen_h * 0.5, screen, trim)
	for side in 4:
		var span := screen.x if side % 2 == 0 else screen.z
		for i in 5:
			_edge_box(geo, top, screen, side, 0, (i + 0.58) * screen_h / 5.0, 0.035,
				Vector3(span, screen_h * 0.074, 0.12), METAL)
	geo.box(screen_top, Vector3(screen.x * 1.06, thickness * 0.28, screen.z * 1.08), stone.lightened(0.23))
	if minf(size.x, size.z) > 12.0 and style % 3 != 1:
		# Two condenser fans break up the service roof when viewed from above.
		var housing := top + Vector3(size.x * 0.32, 0.60, size.z * 0.075)
		geo.box(housing, Vector3(1.75, 1.20, 3.12), METAL.darkened(0.34))
		for z in [-0.73, 0.73]:
			var hub := housing + Vector3(0, 0.60, z)
			geo.rod(hub, hub + Vector3.UP * 0.09, 0.60, DARK_ROOF, 12)
			for bar in [-1, 0, 1]:
				geo.box(hub + Vector3(bar * 0.23, 0.11, 0), Vector3(0.04, 0.035, 0.98), METAL)
	if style in [0, 3, 5, 7, 9, 11] and size.y > 28.0:
		var ridge := Vector3(screen.x * 0.91, minf(size.y * 0.065, 6.6), screen.z * 0.72)
		var shift := top + Vector3(size.x * 0.13, 0, 0)
		for direction: float in [-1.0, 1.0]:
			geo.box(shift + Vector3(direction * ridge.x * 0.50, ridge.y * 0.50, -ridge.z * 0.35),
				Vector3(minf(0.65, ridge.x * 0.08), ridge.y, 0.64), stone.lightened(0.35))
		geo.box(shift + Vector3(0, ridge.y, -ridge.z * 0.35),
			Vector3(ridge.x, 0.40, 0.68), stone.lightened(0.35))


static func _tower(geo: Geometry, variant: int, size: Vector3) -> void:
	# Block entries are offset X/Z, base, width, depth and height as fractions of the lot.
	var profiles := [
		[[0,0,0,1.0,1.0,0.18], [0,0,0.18,0.79,0.76,0.80]],
		[[-0.19,0,0,0.61,0.92,0.58], [0.20,0,0,0.56,0.73,0.88]],
		[[0,0,0,1.0,0.94,0.49], [0,0,0.49,0.78,0.78,0.28], [0,0,0.77,0.52,0.56,0.14]],
		[[0,0,0,0.93,0.94,0.21], [0,0,0.21,0.73,0.82,0.20], [0,0,0.41,0.82,0.91,0.51]],
		[[0,0,0,1.0,0.91,0.12], [0,-0.10,0.12,0.96,0.66,0.41], [0,0.10,0.53,0.82,0.63,0.24], [0,0.29,0.77,0.66,0.42,0.17]],
		[[-0.22,0,0.047,0.55,0.88,0.82], [0.28,0.12,0.047,0.41,0.72,0.65], [0.20,0,0.697,0.33,0.62,0.13]],
		[[0,0,0,0.89,0.90,0.78], [0,0,0.78,0.69,0.69,0.11], [0,0,0.89,0.44,0.45,0.13]],
		[[0.00,0,0,0.91,1.0,0.14], [-0.20,0,0.14,0.47,0.79,0.83], [0.23,0,0.14,0.47,0.69,0.69], [0.015,0,0.65,0.31,0.54,0.13]],
		[[0,0,0,0.94,0.90,0.30], [-0.06,0.01,0.30,0.77,0.71,0.28], [-0.11,0.06,0.58,0.64,0.63,0.15], [-0.16,0.11,0.73,0.50,0.51,0.10]],
		[[0,0,0,0.96,0.94,0.10], [0,-0.13,0.10,0.86,0.63,0.85], [0,0.27,0.10,0.52,0.44,0.66]],
		[[0,0,0,0.94,0.93,0.61], [-0.11,0,0.61,0.62,0.62,0.35], [0.32,0,0.61,0.27,0.54,0.18]],
		[[-0.25,0,0,0.47,0.86,0.89], [0.25,0,0,0.46,0.84,0.89], [0,0,0.78,0.63,0.72,0.15]],
	]
	var stone := Color(["#8b9b9b","#c2ae91","#ccbea3","#566a70","#bb845e","#a8886e",
		"#c4cbd0","#738b95","#b4a191","#a5b4ab","#a38c86","#7e899c"][variant])
	var glass := Color(["#2b536e","#334b56","#49545e","#36596c","#46706c","#435355",
		"#2f4657","#34556c","#464b62","#2e5554","#563e43","#2e5066"][variant])
	var highest := 0.0
	glass.a = 0.5
	if variant == 5 and size.y * 0.047 >= 7.25:
		_maritime_podium(geo, size)
	for block: Array in profiles[variant]:
		var origin := Vector3(size.x * block[0], size.y * block[2], size.z * block[1])
		if variant == 5 and size.y * 0.047 < 7.25:
			origin.y = maxf(0.0, origin.y - size.y * 0.047)
		var dimensions := Vector3(size.x * block[3], size.y * block[5], size.z * block[4])
		var podium := is_zero_approx(origin.y)
		var cut := minf(dimensions.x, dimensions.z) * ([0.12, 0.0, 0.09, 0.21, 0.06, 0.05, 0.19, 0.12, 0.0, 0.17, 0.06, 0.15][variant] as float)
		if podium and dimensions.y < size.y * 0.32:
			cut = 0.0
		_tower_block(geo, origin, dimensions, variant, stone, glass, cut, podium)
		var top := origin.y + dimensions.y
		var cap_height := clampf(size.y * 0.009, 0.24, 1.15)
		_mass(geo, Vector3(origin.x, top - cap_height * 0.5, origin.z),
			Vector3(dimensions.x, cap_height, dimensions.z), cut, stone.lightened(0.21), glass, false)
		_crown(geo, Vector3(origin.x, top, origin.z), dimensions, stone, variant, cap_height)
		if variant in [4, 8, 10] and top < size.y * 0.85 and minf(dimensions.x, dimensions.z) > 5.0:
			_terrace(geo, Vector3(origin.x, top, origin.z), dimensions, variant, stone)
		if top > highest:
			highest = top
			var summit := Vector3(origin.x, top, origin.z)
			if variant == 5 and dimensions.y > size.y * 0.74:
				_bay_crown(geo, summit, dimensions, Color("#c2a885"), glass)
			elif variant == 7 and dimensions.y > size.y * 0.75:
				_bay_crown(geo, summit, dimensions, Color("#91b6b5"), glass)
			elif variant == 3 and dimensions.y > size.y * 0.45:
				_angled_crown(geo, summit, dimensions, cut, glass, stone)
			elif variant in [2, 6, 8, 11] and top >= size.y * 0.89:
				var mast_height := maxf(1.0, size.y - highest)
				geo.box(summit + Vector3.UP * mast_height * 0.5, Vector3(0.42, mast_height, 0.42), METAL)


static func _maritime_podium(geo: Geometry, size: Vector3) -> void:
	var total := size.y * 0.047
	var base := Vector3(size.x * 0.98, total, size.z * 0.96)
	var wall := Color("#d3bd96")
	var tile := Color(0.35, 0.50, 0.46, 0.89)
	var lobby_glass := Color(0.26, 0.38, 0.39, 0.5)
	var bronze := Color(0.65, 0.44, 0.24, 0.2)
	const FIRST := 5.3
	_corner_podium(geo, base, FIRST, 1, wall, tile, Color("#395450"), bronze, lobby_glass)
	var gallery := Vector3(base.x * 0.88, total - FIRST, base.z * 0.84)
	geo.box(Vector3.UP * ((FIRST + total) * 0.5), gallery, wall, true)
	var deck := Vector3(base.x * 0.989, 0.30, base.z * 0.995)
	geo.box(Vector3.UP * FIRST, deck, wall.darkened(0.17), true)
	geo.box(Vector3.UP * (total - 0.19), Vector3(gallery.x, 0.41, gallery.z), tile)
	for side in 4:
		var length := gallery.x if side % 2 == 0 else gallery.z
		var units := clampi(roundi(length / 6.1), 3, 10)
		var bay := length / units
		for i in units:
			var u := (float(i) + 0.5 - units * 0.5) * bay
			var y := FIRST + 0.47
			var end := gallery.y - 0.94
			_panel(geo, Vector3.ZERO, gallery, side, u, y, bay * 0.66, end, lobby_glass, 0.027)
			_edge_box(geo, Vector3.ZERO, gallery, side, u, y + end * 0.5, 0.06,
				Vector3(0.098, end, 0.13), wall)
			_edge_box(geo, Vector3.ZERO, base, side, u, FIRST + 0.53, -0.22,
				Vector3(bay * 0.91, 0.098, 0.09), bronze)
			for offset in [-1, 0, 1]:
				_edge_box(geo, Vector3.ZERO, base, side, u + offset * bay * 0.44, FIRST + 0.32, -0.23,
					Vector3(0.052, 0.55, 0.052), tile)
			if i % 2 == 0:
				_edge_box(geo, Vector3.ZERO, base, side, u, FIRST + 0.18, -0.63,
					Vector3(bay * 0.76, 0.36, 0.55), wall)
				_edge_box(geo, Vector3.ZERO, base, side, u, FIRST + 0.50, -0.63,
					Vector3(bay * 0.70, 0.32, 0.49), Color("#667a56"))


static func _bay_crown(geo: Geometry, summit: Vector3, size: Vector3, trim: Color, glass: Color) -> void:
	var depth := size.z * 0.67
	var width := size.x * 0.72
	var height := minf(13.0, size.y * 0.064)
	for i in 5:
		var h := height * (1.0 - i * 0.12)
		var x := width * (i / 4.0 - 0.5)
		geo.box(summit + Vector3(x, h * 0.5, -depth * 0.31), Vector3(1.0, h, depth * 0.50), trim)
		geo.box(summit + Vector3(x, h - 0.25, -depth * 0.11), Vector3(1.26, 0.52, depth * 0.73), trim.lightened(0.16))
	var screen := Vector3(width * 0.92, height * 0.37, depth * 0.59)
	geo.box(summit + Vector3(0, screen.y * 0.5, -depth * 0.07), screen, glass)


static func _terrace(geo: Geometry, center: Vector3, size: Vector3, variant: int, stone: Color) -> void:
	var coping := stone.lightened(0.35)
	var rails := Color(0.34, 0.40, 0.35, 0.2)
	for side in 4:
		var span := size.x if side % 2 == 0 else size.z
		_edge_box(geo, center, size, side, 0, 0.30, -0.40, Vector3(span - 0.9, 0.59, 0.60), coping)
		_edge_box(geo, center, size, side, 0, 1.02, -0.40, Vector3(span - 0.9, 0.075, 0.11), rails)
		for index in range(1, 5):
			var u := span * (index / 5.0 - 0.5)
			_edge_box(geo, center, size, side, u, 0.79, -0.40, Vector3(0.10, 0.49, 0.10), rails)
			if (index + side + variant) % 3 != 0:
				_edge_box(geo, center, size, side, u, 0.24, -2.0, Vector3(2.4, 0.48, 1.12), coping)
				_edge_box(geo, center, size, side, u, 0.64, -2.0,
					Vector3(2.23, 0.58, 0.96), Color("#5d7351").lightened(0.07 * (index % 3)))


static func _angled_crown(geo: Geometry, summit: Vector3, shaft: Vector3, cut: float, glass: Color, stone: Color) -> void:
	var size := Vector3(shaft.x * 0.93, 0, shaft.z * 0.90)
	var edge := _footprint(size, cut * 0.96)
	var apex := summit + Vector3(shaft.x * 0.30, shaft.y * 0.095, 0)
	for i in edge.size():
		var a := summit + edge[i]
		var b := summit + edge[(i + 1) % edge.size()]
		var roof_a := apex + edge[i] * 0.56 + Vector3.UP * edge[i].x * 0.30
		var roof_b := apex + edge[(i + 1) % edge.size()] * 0.56 + Vector3.UP * edge[(i + 1) % edge.size()].x * 0.30
		geo.quad(a, b, roof_b, roof_a, glass.lightened(0.16) if i % 2 == 0 else stone)
		geo.face(roof_a, roof_b, apex, stone.lightened(0.22))
		if i % 2 == 0:
			var offset := ((roof_a - a).cross(b - a)).normalized() * 0.038
			geo.quad(a.lerp(roof_a, 0.73) + offset, b.lerp(roof_b, 0.73) + offset,
				b.lerp(roof_b, 0.80) + offset, a.lerp(roof_a, 0.80) + offset, stone)

static func _roof(geo: Geometry, center: Vector3, size: Vector3, rise: float,
		style: int, color: Color) -> void:
	var w := size.x * 0.53
	var d := size.z * 0.54
	var a := center + Vector3(-w, 0, -d)
	var b := center + Vector3(w, 0, -d)
	var c := center + Vector3(w, 0, d)
	var e := center + Vector3(-w, 0, d)
	var ridge_x := w * 0.53 if style == 2 else 0.0
	var ridge_z := d * 0.60 if style == 1 else d
	var front := center + Vector3(ridge_x, rise, -ridge_z)
	var back := center + Vector3(ridge_x, rise, ridge_z)
	geo.quad(a, front, back, e, color)
	geo.quad(front, b, c, back, color.lightened(0.06))
	geo.face(a, b, front, color.darkened(0.07))
	geo.face(c, e, back, color.darkened(0.07))
	geo.box(center - Vector3.UP * 0.04, Vector3(w * 2.0, 0.14, d * 2.0), color.darkened(0.17))


static func _house_block(geo: Geometry, origin: Vector3, size: Vector3, wall: Color,
		trim: Color, style: int, garage: bool, facade: Geometry) -> void:
	geo.box(origin + Vector3.UP * size.y * 0.5, size, wall, true)
	if facade != null:
		geo = facade
	var floors := 2 if size.y >= 5.2 else 1
	var floor_height := size.y / floors
	for side in 4:
		var span := size.x if side % 2 == 0 else size.z
		var panes := clampi(roundi(span / (2.5 if style % 3 == 0 else 3.4)), 1, 5)
		var unit := span / panes
		for floor_index in floors:
			for i in panes:
				if side == 0 and floor_index == 0 and (garage or i == panes / 2):
					continue
				var x := -span * 0.5 + (i + 0.5) * unit
				var y := (floor_index + 0.27) * floor_height
				var h := floor_height * (0.53 if style % 3 == 1 else 0.43)
				var w := unit * (0.78 if style % 3 == 2 else 0.56)
				_panel(geo, origin, size, side, x, y, w, h, trim)
				_panel(geo, origin, size, side, x, y + h * 0.09, w * 0.82, h * 0.82,
					GLASS.lightened(0.045 * float((i + side + style) % 4)), 0.04)
				_edge_box(geo, origin, size, side, x, y - 0.034, 0.015, Vector3(w * 1.10, 0.072, 0.22), trim)
				if style % 3 != 2:
					_panel(geo, origin, size, side, x, y + h * 0.09, 0.045, h * 0.82, trim, 0.06)
		if style % 4 == 0:
			for line in range(1, floori(size.y / 0.30)):
				_panel(geo, origin, size, side, 0, line * 0.30, span, 0.022, wall.darkened(0.18), 0.012)
		_panel(geo, origin, size, side, 0, 0, span, minf(0.33, size.y * 0.13), wall.darkened(0.34), 0.016)
	var door_width := size.x * 0.74 if garage else minf(1.05, size.x * 0.48)
	var door_height := minf(2.35 if garage else 2.12, floor_height * 0.85)
	_panel(geo, origin, size, 0, 0, 0.025, door_width * 1.10, door_height * 1.04, trim, 0.05)
	_panel(geo, origin, size, 0, 0, 0.03, door_width, door_height, wall.darkened(0.44), 0.065)
	if not garage:
		_edge_box(geo, origin, size, 0, door_width * 0.39, door_height * 0.47,
			0.07, Vector3(0.055, 0.18, 0.085), METAL)
	if garage:
		for line in range(1, 6):
			_panel(geo, origin, size, 0, 0, door_height * line / 6.0, door_width, 0.028, trim.darkened(0.36), 0.075)


static func _house(geo: Geometry, variant: int, size: Vector3, facade: Geometry = null) -> void:
	# Three massing treatments for each of ten neighborhood archetypes.
	var type := variant % 10
	var treatment := variant / 10
	var profiles := [
		[[0,0,0.84,0.74,0.62], [0.30,0.16,0.32,0.56,0.53]],
		[[-0.14,0,0.65,0.82,0.67], [0.31,-0.09,0.31,0.59,0.48]],
		[[0,0.06,0.83,0.76,0.75], [-0.24,-0.29,0.40,0.33,0.81]],
		[[-0.16,0.04,0.61,0.89,0.81], [0.26,0.13,0.37,0.69,0.62]],
		[[0,0,0.83,0.83,0.78]],
		[[0,0.13,0.78,0.59,0.66], [-0.27,-0.18,0.33,0.57,0.71], [0.27,-0.15,0.33,0.52,0.51]],
		[[0,0.11,0.83,0.68,0.87], [0.30,-0.25,0.31,0.42,0.40]],
		[[-0.11,-0.06,0.68,0.64,0.69], [0.13,0.30,0.64,0.37,0.55]],
		[[0,0,0.73,0.89,0.75], [-0.32,-0.25,0.28,0.39,0.63]],
		[[-0.18,0.08,0.54,0.77,0.83], [0.26,-0.10,0.39,0.65,0.72]],
	]
	var walls := ["#d9b685","#ead9b5","#acb6b0","#d0c3a5","#a9b9be","#e5c7a6","#b7adb2",
		"#b4b28d","#decbbf","#c08a73","#b8bca7","#d1a588","#9dabb8","#d9c9ad","#c0c6c2",
		"#ddc49b","#aab4aa","#c6b5aa","#a5a9bd","#cba47f","#d7c6ba","#cfb7a3","#99aeaf",
		"#bfadab","#acae9d","#e5d9bb","#94a8b7","#cebea2","#b9afa9","#c29581"]
	var wall := Color(walls[variant])
	var roof_color := DARK_ROOF if type in [2,3,6,8] else Color("#774e42")
	roof_color = roof_color.lightened(float(treatment) * 0.08)
	var roof_style := (type + treatment) % 3
	var is_flat := type in [4,7] and treatment != 1
	for part_index in profiles[type].size():
		var part: Array = profiles[type][part_index]
		var span_factor := 1.0 - float(treatment) * (0.06 if part_index == 0 else 0.14)
		var front_shift := float(treatment) * (0.038 if part_index == 0 else -0.07)
		var block := Vector3(size.x * part[2] * span_factor, size.y * part[4], size.z * part[3])
		var origin := Vector3(size.x * part[0], 0, size.z * (part[1] + front_shift))
		var garage: bool = part_index > 0 and type in [0,1,6,7,9]
		_house_block(geo, origin, block, wall.lightened(0.08 * part_index), LIGHT_TRIM, variant, garage, facade)
		var roof_y := origin + Vector3.UP * block.y
		var rise := size.y * (0.12 + 0.055 * float((type + treatment) % 4)) if part_index == 0 else size.y * 0.12
		if is_flat or (garage and treatment == 2):
			geo.box(roof_y, Vector3(block.x * 1.05, 0.25, block.z * 1.05), roof_color)
			geo.box(roof_y + Vector3(0, 0.22, block.z * 0.28), Vector3(block.x * 0.85, 0.20, 0.16), wall)
		else:
			_roof(geo, roof_y, block, rise, roof_style, roof_color)
		if part_index != 0:
			continue
		var front := origin.z - block.z * 0.5
		var porch_width := block.x * (0.38 + 0.12 * float((type + treatment) % 4))
		var porch_depth := maxf(0.68, size.z * (0.065 + 0.022 * float(treatment)))
		var porch_y := minf(block.y * 0.78, 2.66)
		geo.box(Vector3(origin.x, 0.10, front - porch_depth * 0.46),
			Vector3(porch_width, 0.20, porch_depth), CONCRETE)
		if type != 4 or treatment == 2:
			geo.box(Vector3(origin.x, porch_y, front - porch_depth * 0.45),
				Vector3(porch_width, 0.17, porch_depth), roof_color)
		if type in [0, 2, 5, 6, 8] or treatment == 1:
			for direction in [-1, 1]:
				geo.box(Vector3(origin.x + direction * porch_width * 0.43, porch_y * 0.5, front - porch_depth * 0.83),
					Vector3(0.13, porch_y, 0.13), LIGHT_TRIM)
		if type in [0, 2, 3, 5, 8, 9] or treatment == 2:
			var chimney_height := rise * 0.79 + 0.44
			var chimney := roof_y + Vector3(block.x * 0.34, chimney_height * 0.5, block.z * 0.23)
			geo.box(chimney, Vector3(0.48, chimney_height, 0.50), wall.darkened(0.31))
			geo.box(chimney + Vector3.UP * chimney_height * 0.5, Vector3(0.60, 0.10, 0.63), FRAME)


static func _paved_apron(parent: Node3D, corner: Vector2, dimensions: Vector2, tone: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(Surfaces.plazas())
	var step := dimensions / Vector2(16.0, 24.0)
	for z in 24:
		for x in 16:
			var a := corner + Vector2(x, z) * step
			var b := a + Vector2(step.x, 0)
			var c := a + Vector2(0, step.y)
			var d := a + step
			var tint := tone.lightened(float((x * 7 + z * 5) % 4) * 0.025)
			if z in [0, 23] or x in [0, 15]:
				tint = tone.darkened(0.20)
			for point: Vector2 in [a, b, d, a, d, c]:
				surface.set_normal(Vector3.UP)
				surface.set_color(tint)
				surface.add_vertex(Vector3(point.x, Terrain.surface_at(point.x, point.y) + 0.17, point.y))
	var walk := MeshInstance3D.new()
	walk.mesh = surface.commit()
	walk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(walk)


static func _paloma_patios(parent: Node3D, material: Material, at: Vector3, design: int) -> void:
	var geo := Geometry.new()
	var stone := Color("#bcaa91")
	var leaf := Color("#738752")
	var paint := Color("#8d543c") if design == 0 else Color("#40635e")
	for j in 3:
		var x := 119.0 + (j % 2) * 2.8
		var z := at.z + (j - 1) * 7.0 - 1.9
		var base := Vector3(x, Terrain.surface_at(x, z) + 0.18, z)
		geo.box(base + Vector3.UP * 0.67, Vector3(1.05, 0.095, 0.76), stone)
		geo.box(base + Vector3.UP * 0.32, Vector3(0.13, 0.64, 0.13), paint)
		for direction: float in [-1, 1]:
			var chair := base + Vector3(direction * 0.79, 0, 0.03)
			geo.box(chair + Vector3.UP * 0.40, Vector3(0.41, 0.073, 0.42), paint)
			geo.box(chair + Vector3(direction * 0.20, 0.57, 0), Vector3(0.06, 0.34, 0.43), paint)
			for leg: float in [-1, 1]:
				geo.box(chair + Vector3(direction * 0.09, 0.19, leg * 0.14), Vector3(0.05, 0.38, 0.05), paint)
		geo.box(base + Vector3(0.12, 0.75, 0), Vector3(0.13, 0.09, 0.14), paint)
		if j == 1:
			geo.box(base + Vector3(0, 1.37, -0.22), Vector3(0.095, 2.74, 0.096), paint)
			geo.box(base + Vector3(0, 2.70, -0.22), Vector3(2.26, 0.11, 1.99), paint)
			geo.box(base + Vector3(0, 2.61, -1.20), Vector3(2.26, 0.11, 0.06), stone)
	for x in [117.6, 123.8]:
		var z := at.z + (13.7 if design == 0 else -13.1)
		var base := Vector3(x, Terrain.surface_at(x, z) + 0.17, z)
		geo.box(base + Vector3.UP * 0.21, Vector3(1.75, 0.42, 0.65), stone)
		for i in 4:
			geo.box(base + Vector3((i - 1.5) * 0.37, 0.53, 0), Vector3(0.39, 0.40 + (i % 3) * 0.12, 0.52), leaf)
	_add_site_mesh(parent, geo, material)


static func _maritime_forecourt(parent: Node3D, material: Material, at: Vector3) -> void:
	var geo := Geometry.new()
	var stone := Color("#c2b097")
	var leaf := Color("#647d54")
	var bronze := Color(0.61, 0.44, 0.31, 0.2)
	for j in 5:
		var x := at.x - 21.0 + j * 10.1
		var z := at.z + 28.7 + (j % 2) * 2.8
		var base := Vector3(x, Terrain.surface_at(x, z) + 0.16, z)
		geo.box(base + Vector3.UP * 0.24, Vector3(4.0, 0.48, 1.4), stone)
		geo.box(base + Vector3(0, 0.49, 0.61), Vector3(4.13, 0.12, 0.40), bronze)
		for i in 6:
			geo.box(base + Vector3((i - 2.5) * 0.60, 0.58 + (i % 3) * 0.08, -0.08),
				Vector3(0.66, 0.44 + (i % 3) * 0.16, 0.91), leaf.lightened((i % 2) * 0.065))
	var sculpture := Vector3(at.x + 23.1, 0, at.z + 27.1)
	sculpture.y = Terrain.surface_at(sculpture.x, sculpture.z) + 0.17
	geo.box(sculpture + Vector3.UP * 0.22, Vector3(3.9, 0.44, 2.85), stone)
	geo.box(sculpture + Vector3.UP * 0.50, Vector3(2.84, 0.18, 2.06), Color("#465b60"))
	var patina := Color(0.23, 0.51, 0.48, 0.2)
	for side: int in [-1, 1]:
		var a := sculpture + Vector3(-1.3 * side, 0.58, -0.5 * side)
		var b := sculpture + Vector3(0.82 * side, 0.58, 0.10 * side)
		var c := sculpture + Vector3(0.93 * side, 2.62 - side * 0.25, 0.75 * side)
		var d := sculpture + Vector3(0.25 * side, 3.74 - side * 0.37, 0.85 * side)
		var e := sculpture + Vector3(-0.56 * side, 1.65, 0.29 * side)
		# Two folded bronze sheets form the public artwork's sails.
		var faces := [[a, b, e], [b, c, e], [c, d, e]]
		for triangle: Array in faces:
			geo.face(triangle[0], triangle[1], triangle[2], patina)
			geo.face(triangle[2], triangle[1], triangle[0], patina.darkened(0.10))
	_add_site_mesh(parent, geo, material)

	for side: int in [0, 1]:
		var title := Label3D.new()
		title.text = "ARC MARITIME"
		title.font_size = 60
		title.pixel_size = 0.022
		title.modulate = Color("#d3b88a")
		title.outline_size = 2
		title.outline_modulate = Color("#223b3e")
		title.rotation.y = side * PI * 0.5
		title.position = at + (Vector3(0.70, 4.65, 21.76) if side == 0 else Vector3(27.61, 4.65, -2.0))
		parent.add_child(title)


static func _add_site_mesh(parent: Node3D, geo: Geometry, material: Material) -> void:
	var site := MeshInstance3D.new()
	site.mesh = geo.finish(material)
	parent.add_child(site)


static func _lot_bounds(at: Vector2, width: float, depth: float, angle: float) -> Rect2:
	var span := Vector2(absf(cos(angle)) * width + absf(sin(angle)) * depth,
		absf(sin(angle)) * width + absf(cos(angle)) * depth)
	return Rect2(at - span * 0.5, span)


static func _infill_lots(existing: Array, entries: Array, connectors := false) -> Array:
	var result := []
	# Checking against the actual plan protects the infill if a neighboring lot moves.
	for design in entries.size():
		var entry: Array = entries[design]
		var at: Vector2 = entry[1]
		var size: Vector3 = entry[2]
		var angle: float = entry[3]
		var footprint := _lot_bounds(at, size.x + 0.12, size.z + 0.12, angle)
		var clear := true
		for lot: Dictionary in existing + result:
			var origin: Vector3 = lot.position
			var other := _lot_bounds(Vector2(origin.x, origin.z), lot.width, lot.depth, lot.rotation)
			if other.intersects(footprint):
				clear = false
				break
		if not clear:
			continue
		var floor := Terrain.surface_at(at.x, at.y)
		for point in [footprint.position, footprint.end, Vector2(footprint.position.x, footprint.end.y),
				Vector2(footprint.end.x, footprint.position.y)]:
			floor = maxf(floor, Terrain.surface_at(point.x, point.y))
		var lot := {"kind": "midrise", "variant": design, "id": entry[0],
			"position": Vector3(at.x, floor + 0.055, at.y), "rotation": angle,
			"width": size.x, "height": size.y, "depth": size.z}
		if connectors:
			lot["street_family"] = STREET_RESIDENTIAL if design >= 4 else design % 2
		else:
			lot["infill"] = design
		result.append(lot)
	return result


static func _infill_front(parent: Node3D, pose: Transform3D, size: Vector3, design: int, title: String) -> void:
	var position := pose.origin
	var tint := Color("#b2a292") if design % 2 == 0 else Color("#aea99c")
	if design < 3:
		var south := position.z + size.z * 0.5 - 1.03
		_paved_apron(parent, Vector2(position.x - size.x * 0.5, south), Vector2(size.x, -768.03 - south), tint)
	else:
		var west := position.x - size.z * 0.5 + 1.20
		_paved_apron(parent, Vector2(112.6, position.z - size.x * 0.51), Vector2(west - 112.6, size.x * 1.02), tint)
	_infill_threshold(parent, pose, size)
	var label := Label3D.new()
	label.text = title.to_upper()
	label.font_size = 57
	label.pixel_size = 0.0085
	label.outline_size = 2
	label.modulate = Color("#eed9ad")
	label.outline_modulate = Color("#4c5349")
	label.position = pose * Vector3(-size.x * 0.07, 3.36, -size.z * 0.5 - 0.18)
	label.rotation.y = pose.basis.get_euler().y + PI
	parent.add_child(label)


static func _infill_threshold(parent: Node3D, pose: Transform3D, size: Vector3) -> void:
	var inner := pose * Vector3(size.x * 0.30, 0.13, -size.z * 0.495 + 0.20)
	var outer := pose * Vector3(size.x * 0.30, 0, -size.z * 0.495 - 0.95)
	outer.y = Terrain.surface_at(outer.x, outer.z) + 0.044
	var direction := inner - outer
	var orientation := Basis.looking_at(direction, Vector3.UP)
	var dimensions := Vector3(minf(size.x * 0.28, 2.0), 0.09, direction.length())
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var ramp := StaticBody3D.new()
	parent.add_child(ramp)
	ramp.transform = Transform3D(orientation, (inner + outer) * 0.5 - orientation.y * 0.045)
	ramp.add_child(collision)
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#a99c87")
	material.roughness = 0.91
	mesh.material = material
	var finish := MeshInstance3D.new()
	finish.mesh = mesh
	ramp.add_child(finish)


static func _infill_building(geo: Geometry, size: Vector3, design: int) -> void:
	var wall := Color(["#c79c71", "#cfc3a2", "#77978a", "#a07661", "#c1b288"][design])
	var trim := Color(["#973f27", "#8d7862", "#456669", "#9d5940", "#40766d"][design])
	var tile := trim
	tile.a = 0.79 if design in [0, 3] else 0.89
	var stone := Color("#b3a58a").lerp(wall, 0.20)
	var glass := Color(0.27, 0.38, 0.36, 0.5)
	var shop := Vector3(size.x * 0.975, 3.76, size.z * 0.98)
	var floor_count := [2, 4, 3, 3, 4][design] as int
	var top := Vector3(shop.x * (0.95 if design != 2 else 0.88), size.y - shop.y - 0.57,
		shop.z * (0.94 if design != 2 else 0.89))
	var upper := Vector3((design % 3 - 1) * shop.x * 0.015, shop.y, (shop.z - top.z) * 0.30)
	geo.box(Vector3.DOWN * 0.29, Vector3(shop.x, 0.58, shop.z), stone, true)
	geo.box(upper + Vector3.UP * top.y * 0.5, top, wall, true)
	_infill_shop(geo, shop, design, wall, trim, tile, glass)
	for side in 4:
		_infill_upper_side(geo, upper, top, side, design, floor_count, stone, tile, glass)
	if design == 0:
		_roof(geo, upper + Vector3.UP * top.y, top * Vector3(0.95, 1, 0.93), 1.43, 1, trim.darkened(0.20))
	else:
		geo.box(upper + Vector3.UP * (top.y + 0.16), Vector3(top.x + 0.17, 0.29, top.z + 0.17), trim)
		var crown := Vector3(top.x * (0.43 if design == 1 else 0.61), 1.44 if design == 1 else 0.83, top.z * 0.40)
		geo.box(upper + Vector3.UP * (top.y + crown.y * 0.5), crown, tile)
		if design == 2:
			_terrace(geo, upper + Vector3.UP * top.y, top, 2, stone)


static func _infill_shop(geo: Geometry, shop: Vector3, design: int, wall: Color, trim: Color,
		tile: Color, glass: Color) -> void:
	var rear := Vector3(0, 0, 1.55)
	var core := Vector3(shop.x, shop.y, shop.z - 3.10)
	var room := wall.lightened(0.12)
	room.a = 0.69
	var wood := Color("#ae835d")
	var brass := Color(0.62, 0.47, 0.30, 0.2)
	geo.box(rear + Vector3.UP * shop.y * 0.5, core, room, true)
	geo.box(Vector3.UP * (shop.y - 0.12), Vector3(shop.x, 0.24, shop.z), _stone_tone(wall))
	geo.box(Vector3(0, 0.07, -shop.z * 0.5 + 1.40), Vector3(shop.x, 0.14, 3.1), wall.darkened(0.22))
	for u in [-shop.x * 0.46, shop.x * 0.19, shop.x * 0.46]:
		_edge_box(geo, Vector3.ZERO, shop, 0, u, shop.y * 0.5, -0.07,
			Vector3(0.36, shop.y, 0.46), tile, true)
		_edge_box(geo, Vector3.ZERO, shop, 0, u, 0.20, -0.02, Vector3(0.46, 0.40, 0.56), _stone_tone(wall))
	var display := rear
	_shop_interior(geo, core, 0, -shop.x * 0.15, shop.x * 0.60, design % 2, wood, trim, display)
	_podium_doors(geo, core, 0, shop.x * 0.31, shop.x * 0.27, glass, wood, trim, display)
	var awning := shop.x * (0.75 if design == 1 else 0.88)
	_edge_box(geo, Vector3.ZERO, shop, 0, -0.12, 3.12, 0.26,
		Vector3(awning, 0.14, 1.11 if design == 3 else 0.95), trim)
	_edge_box(geo, Vector3.ZERO, shop, 0, -0.12, 3.05, 0.76, Vector3(awning, 0.09, 0.085), brass)
	for side in [1, 2, 3]:
		var span := core.x if side % 2 == 0 else core.z
		for i in 3:
			var u := span * (i - 1) * 0.27
			if i == 1 and design == 2 and side == 1:
				_podium_doors(geo, core, side, u, span * 0.20, glass, wood, trim, rear)
				_edge_box(geo, rear, core, side, u, 0.083, 0.27, Vector3(1.70, 0.167, 0.56), _stone_tone(wall), true)
			else:
				_panel(geo, rear, core, side, u, 0.65, span * 0.18 + 0.11, 2.00, trim, 0.021)
				_panel(geo, rear, core, side, u, 0.72, span * 0.17, 1.85, glass, 0.045)
				_edge_box(geo, rear, core, side, u, 0.73, 0.055, Vector3(span * 0.20, 0.095, 0.21), _stone_tone(wall))


static func _stone_tone(wall: Color) -> Color:
	return wall.lerp(Color("#b8aa94"), 0.55)


static func _infill_upper_side(geo: Geometry, origin: Vector3, size: Vector3, side: int,
		design: int, floors: int, stone: Color, tile: Color, glass: Color) -> void:
	var span := size.x if side % 2 == 0 else size.z
	var units := clampi(roundi(span / (3.4 if design in [1, 4] else 3.9)), 2, 6)
	var bay := span / units
	var h := size.y / floors
	for floor in floors:
		var y := (floor + 0.18) * h
		var tall := floor % 2 == design % 2
		var aperture := h * (0.63 if tall else 0.49)
		for j in units:
			var u := (float(j) + 0.5 - units * 0.5) * bay
			var width := bay * (0.67 if tall else 0.52)
			_panel(geo, origin, size, side, u, y - 0.07, width + 0.31, aperture + 0.18, tile.darkened(0.28), 0.042)
			for k in [-1, 1]:
				_panel(geo, origin, size, side, u + float(k) * width * 0.251, y, width * 0.47,
					aperture, glass.lightened(float((j + floor * 3 + side + k) % 4) * 0.025), 0.067)
			_edge_box(geo, origin, size, side, u, y + aperture * 0.74, 0.077,
				Vector3(width + 0.14, 0.075, 0.12), stone)
			_edge_box(geo, origin, size, side, u, y + aperture + 0.09, 0.075,
				Vector3(width + 0.30, 0.15 if design in [0, 3] else 0.24, 0.26), tile)
			if side == 0 and tall and (j + floor) % 2 == 0:
				_balcony(geo, origin, size, side, u, y - 0.02, bay * 0.81, stone, tile)
				if floor == 0 or design == 3:
					var pose := _shop_space(origin, size, side).translated_local(Vector3(u, y + aperture + 0.16, 0))
					_canvas_shade(geo, pose, bay * 0.85, 1.18, tile.darkened(0.20))
			else:
				_edge_box(geo, origin, size, side, u, y - 0.04, 0.06, Vector3(width + 0.32, 0.11, 0.34), stone)
	var edge_y := size.y - 0.13
	_edge_box(geo, origin, size, side, 0, edge_y, 0.06, Vector3(span, 0.22, 0.40), stone)
	if design == 1:
		for j in units * 4:
			var u := (float(j) + 0.5 - units * 2.0) * bay * 0.25
			_edge_box(geo, origin, size, side, u, edge_y - 0.26, 0.075, Vector3(0.12, 0.23, 0.24), stone)
	elif design == 4:
		for direction in [-1, 1]:
			_edge_box(geo, origin, size, side, direction * span * 0.41, size.y * 0.53, 0.07,
				Vector3(0.39, size.y * 0.96, 0.33), tile)


static func street_family_for(lot_id: String, at: Vector3) -> int:
	if not lot_id.begins_with("L_") or at.x < -380.0 or at.x > 580.0 or at.z < -920.0 or at.z > -420.0:
		return -1
	var column := int(lot_id.get_slice("_", 1))
	var row := int(lot_id.get_slice("_", 2))
	return STREET_RESIDENTIAL if column >= 8 and row >= 1 else (column + row) % 2


static func _street_front_walk(parent: Node3D, pose: Transform3D, size: Vector3, family: int) -> void:
	var a := pose * Vector3(-size.x * 0.47, 0, -size.z * 0.47)
	var b := pose * Vector3(size.x * 0.47, 0, -size.z * 0.47 - 4.7)
	var first := Vector2(minf(a.x, b.x), minf(a.z, b.z))
	var dimensions := Vector2(absf(a.x - b.x), absf(a.z - b.z))
	var tone := Color(["#b5a590", "#abb8ab", "#bfb2a0"][family])
	_paved_apron(parent, first, dimensions, tone)


static func _bay_laurel_side_court(parent: Node3D, material: Material, pose: Transform3D) -> void:
	var origin := pose.origin
	var corner := Vector2(-212.65, -828.4)
	_paved_apron(parent, corner, Vector2(30.2, 10.6), Color("#b2a08a"))
	var geo := Geometry.new()
	var base := Color("#a8a397")
	var wood := Color("#7d664e")
	var foliage := Color("#617954")
	for x in [-203.5, -185.9]:
		var z := -822.47
		var point := Vector3(x, Terrain.surface_at(x, z) + 0.17, z)
		geo.box(point + Vector3.UP * 0.22, Vector3(6.6, 0.44, 1.45), base)
		geo.box(point + Vector3(0, 0.42, 0.65), Vector3(6.6, 0.12, 0.37), wood)
		for j in 7:
			var shrub := point + Vector3((j - 3.0) * 0.86, 0.45, -0.08)
			_court_shrub(geo, shrub, Vector3(0.56, 0.42 + (j % 4) * 0.10, 0.55), foliage.lightened((j % 3) * 0.07))
	var entry := Label3D.new()
	entry.text = "BAY LAUREL  /  COURT ENTRY"
	entry.font_size = 53
	entry.pixel_size = 0.0072
	entry.modulate = Color("#eed6aa")
	entry.outline_modulate = Color("#34413d")
	entry.outline_size = 3
	entry.position = Vector3(origin.x + 1.2, origin.y + 3.70, -827.12)
	parent.add_child(entry)
	_add_site_mesh(parent, geo, material)


static func _campus_entry_terrace(parent: Node3D, material: Material, pose: Transform3D,
		size: Vector3, family: int, reach: float) -> void:
	var near := -size.z * 0.48
	var first := pose * Vector3(-size.x * 0.48, 0, near + 0.16)
	var last := pose * Vector3(size.x * 0.48, 0, near - reach)
	var corner := Vector2(minf(first.x, last.x), minf(first.z, last.z))
	_paved_apron(parent, corner, Vector2(absf(first.x - last.x), absf(first.z - last.z)), Color("#b6a99b"))
	if reach < 3.8:
		return
	var plaza := Geometry.new()
	var stone := Color("#bbab92")
	var wood := Color("#927056")
	var leaf := Color("#777f57")
	var tone := Color("#93654b") if family == STREET_STONE else Color("#51776c")
	for i in 3:
		var u := size.x * (float(i) - 1.0) * 0.34
		var point := pose * Vector3(u, 0, near - reach * (0.50 + 0.08 * (i % 2)))
		point.y = Terrain.surface_at(point.x, point.z) + 0.18
		var dimensions := Vector3(3.9, 0.45, 1.0)
		if absf(pose.basis.z.x) > 0.5:
			dimensions = Vector3(dimensions.z, dimensions.y, dimensions.x)
		plaza.box(point + Vector3.UP * 0.23, dimensions, stone)
		plaza.box(point + Vector3.UP * 0.49, dimensions * Vector3(1.02, 0.18, 1.02), tone)
		for j in 5:
			var x := (j - 2.0) * 0.66
			var foliage := point + pose.basis.x * x + Vector3.UP * 0.49
			_court_shrub(plaza, foliage, Vector3(0.44, 0.36 + 0.11 * (j % 3), 0.43), leaf.lightened((j % 2) * 0.10))
		if i != 1:
			var seat := point + pose.basis.z * -0.75
			plaza.box(seat + Vector3.UP * 0.42, dimensions * Vector3(0.94, 0.18, 0.49), wood)
	_add_site_mesh(parent, plaza, material)


static func _street_walk_display(parent: Node3D, material: Material, at: Vector2, angle: float, gallery: bool,
		fixtures: Array[Dictionary]) -> void:
	var geo := Geometry.new()
	var facing := Basis(Vector3.UP, angle)
	var base := Vector3(at.x, Terrain.surface_at(at.x, at.y) + 0.16, at.y)
	var pose := Transform3D(facing, base)
	# A work light on the back of the display reaches the prints or the repair bench.
	var bracket := pose * Vector3(0, 1.89, 0.23)
	var arm := bracket - facing.z * 0.53
	for hand: float in [-0.37, 0.37]:
		var bar := facing.x * hand
		geo.rod(base + bar + facing.z * 0.19 + Vector3.UP * 0.70, bracket + bar, 0.027, METAL, 6)
		geo.rod(bracket + bar, arm + bar, 0.028, METAL, 6)
	fixtures.append({"mount": arm, "target": base + Vector3.UP * 0.83, "outward": -facing.z, "stock": true})
	var oak := Color("#916e48")
	var ivory := Color("#c2b095")
	var accent := Color("#326d64") if gallery else Color("#a7543e")
	var stand_size := Vector3(1.47, 0.12, 0.44) if gallery else Vector3(0.44, 0.12, 1.47)
	geo.box(pose * Vector3(0, 0.70, 0), stand_size, oak)
	for direction: int in [-1, 1]:
		var x := direction * 0.59
		geo.rod(pose * Vector3(x, 0, 0), pose * Vector3(x, 0.72, 0), 0.063, accent, 6)
	var bench_size := Vector3(2.42, 0.11, 0.55) if gallery else Vector3(0.55, 0.11, 2.42)
	var bench_base := pose * Vector3(-2.87, 0, 0.05)
	bench_base.y = Terrain.surface_at(bench_base.x, bench_base.z) + 0.17
	geo.box(bench_base + Vector3.UP * 0.45, bench_size, oak)
	for direction: int in [-1, 1]:
		geo.box(bench_base + facing.x * direction * 0.88 + Vector3.UP * 0.22, Vector3(0.29, 0.44, 0.27), ivory)
	var board_size := Vector3(0.41, 0.55, 0.07) if gallery else Vector3(0.07, 0.55, 0.41)
	for i in 3:
		var point := pose * Vector3((i - 1.0) * 0.44, 1.01, 0.08)
		geo.box(point, board_size, ivory.darkened(i * 0.13))
		geo.rod(point - facing.z * 0.038, point - facing.z * 0.047,
			0.10 + (i % 2) * 0.031, accent.lightened(i * 0.12), 10)
		var pen := pose * Vector3((i - 1.0) * 0.44 + 0.08, 0.96, 0.027)
		geo.rod(pen, pen + Vector3.UP * 0.17, 0.020, Color("#bd8157"), 5)
	var label := Label3D.new()
	label.text = "NEW PRINTS" if gallery else "CYCLE SERVICE"
	label.font_size = 56
	label.pixel_size = 0.0039
	label.modulate = Color("#eed6aa")
	label.outline_size = 3
	label.outline_modulate = Color("#30423a")
	label.rotation.y = angle + PI
	label.position = pose * Vector3(0, 0.70, -0.224)
	parent.add_child(label)
	_add_site_mesh(parent, geo, material)


static func _court_shrub(geo: Geometry, base: Vector3, extent: Vector3, color: Color) -> void:
	var rings := [0.0, 0.47, 0.86]
	for r in range(2):
		for edge in 8:
			var a := TAU * edge / 8.0
			var b := TAU * (edge + 1) / 8.0
			var lower: float = rings[r]
			var upper: float = rings[r + 1]
			var low_scale := [0.87, 0.99, 0.53][r] as float
			var high_scale := [0.87, 0.99, 0.53][r + 1] as float
			var low_a := base + Vector3(cos(a) * extent.x * low_scale, extent.y * lower, sin(a) * extent.z * low_scale)
			var low_b := base + Vector3(cos(b) * extent.x * low_scale, extent.y * lower, sin(b) * extent.z * low_scale)
			var high_a := base + Vector3(cos(a) * extent.x * high_scale, extent.y * upper, sin(a) * extent.z * high_scale)
			var high_b := base + Vector3(cos(b) * extent.x * high_scale, extent.y * upper, sin(b) * extent.z * high_scale)
			var tint := color.lightened(float((edge * 5 + r) % 4) * 0.045)
			geo.quad(low_a, low_b, high_b, high_a, tint)
			if r == 1:
				geo.face(high_a, high_b, base + Vector3.UP * extent.y, tint)


static func _named_shop_type(title: String, fallback: int) -> int:
	var name := title.to_lower()
	for word in ["print", "books", "records", "press", "letterpress", "gallery", "design"]:
		if name.contains(word):
			return SHOP_PRINT
	for word in ["florist", "tea", "citrus", "moss", "terrace", "baths"]:
		if name.contains(word):
			return SHOP_CAFE
	for word in ["works", "atelier", "workshop", "hall", "thread"]:
		if name.contains(word):
			return SHOP_REPAIR
	return fallback


static func _gallery_blade_sign(parent: Node3D, material: Material, pose: Transform3D, size: Vector3) -> void:
	var geo := Geometry.new()
	var mount := pose * Vector3(1.7, 4.12, -size.z * 0.475)
	var bronze := Color("#674935")
	var enamel := Color("#287069")
	geo.box(mount + Vector3(0, 0, -0.91), Vector3(0.13, 0.14, 2.26), bronze)
	var panel := mount + Vector3(0, -0.88, -1.12)
	for hook in [-0.62, 0.62]:
		var anchor := mount + Vector3(0, -0.06, -1.12 + hook)
		geo.rod(anchor, anchor + Vector3.DOWN * 0.22, 0.033, METAL, 8)
	geo.box(panel, Vector3(0.15, 1.26, 1.83), enamel)
	for edge in [-1, 1]:
		geo.box(panel + Vector3.UP * edge * 0.60, Vector3(0.17, 0.043, 1.82), Color("#bca878"))
	for direction in [-1, 1]:
		var title := Label3D.new()
		title.text = "PACIFIC\nGALLERY"
		title.font_size = 63
		title.pixel_size = 0.0051
		title.line_spacing = -6
		title.modulate = Color("#fff1cc")
		title.outline_size = 0
		title.rotation.y = direction * PI * 0.5
		title.position = panel + Vector3.RIGHT * direction * 0.080
		parent.add_child(title)
	_add_site_mesh(parent, geo, material)


static func _street_shop_sign(parent: Node3D, pose: Transform3D, size: Vector3, style: int, title: String) -> void:
	var shop := Label3D.new()
	shop.text = SHOP_NAMES[style] if title.is_empty() else title.to_upper()
	shop.font_size = 56
	shop.pixel_size = 0.0068
	shop.modulate = Color("#eed6aa")
	shop.outline_modulate = Color("#34413d")
	shop.outline_size = 4
	shop.rotation.y = pose.basis.get_euler().y + PI
	shop.position = pose * Vector3(-size.x * 0.17, 3.86, -size.z * 0.475 - 0.12)
	parent.add_child(shop)


static func _street_building(geo: Geometry, size: Vector3, family: int, variation: int, skyline_height: float, laurel_corner: bool, atelier: bool) -> void:
	var wall := Color(["#c4a386", "#c5c6b6", "#d4c6a9"][family])
	var accents := [Color("#8c5741"), Color("#417f77"), Color("#997550")]
	var tile: Color = accents[family]
	tile = tile.lightened(float(variation % 3) * 0.055)
	tile.a = 0.79 if family == STREET_STONE else 0.89
	var stone := Color("#b2a28a")
	var glass := Color(0.31, 0.41, 0.41, 0.5).darkened(0.08 * (variation % 3))
	var podium_height := 3.8 if family == STREET_RESIDENTIAL else 4.7
	var local_height := size.y * (0.66 if family == STREET_RESIDENTIAL else 0.88)
	local_height = maxf(local_height, 10.1)
	var base := Vector3(size.x * 0.97, podium_height, size.z * 0.95)
	geo.box(Vector3.DOWN * 0.25, Vector3(base.x, 0.50, base.z), stone, true)
	var upper := Vector3(base.x * (0.92 if family == STREET_RESIDENTIAL else 0.96),
		local_height - podium_height, base.z * (0.82 if family == STREET_RESIDENTIAL else 0.94))
	var datum := Vector3((variation % 3 - 1) * size.x * 0.012, podium_height, size.z * 0.021)
	if family == STREET_RESIDENTIAL:
		_street_stoops(geo, base, stone, tile, glass)
	else:
		_street_shopfront(geo, base, family, variation, wall, tile, glass, laurel_corner)
	var cut := upper.z * 0.068 if family == STREET_TILE else 0.0
	_mass(geo, datum + Vector3.UP * upper.y * 0.5, upper, cut, wall, tile, true)
	var floors := clampi(roundi(upper.y / (3.28 if family == STREET_RESIDENTIAL else 3.73)), 2, 6)
	for side in 4:
		_street_elevation(geo, datum, upper, side, floors, family, variation, cut, stone, tile, glass, atelier and side in [0, 1])
	if family == STREET_RESIDENTIAL:
		_roof(geo, datum + Vector3.UP * upper.y, upper, 1.53 + variation % 3 * 0.23, 1, Color("#594941"))
	else:
		var y := local_height
		geo.box(datum + Vector3.UP * (upper.y + 0.08),
			Vector3(upper.x * 0.96, 0.22, upper.z * 0.97), tile)
		_crown(geo, Vector3.UP * y, upper, stone, variation, 0.5)
	if skyline_height > local_height:
		_street_tier(geo, size, local_height, skyline_height, family, variation, wall, tile, glass)


static func _street_shopfront(geo: Geometry, base: Vector3, family: int, variation: int,
		wall: Color, tile: Color, glass: Color, laurel_corner: bool) -> void:
	var core := base
	core.z -= 2.45
	var core_origin := Vector3.BACK * 1.225
	var warm := wall.lightened(0.03)
	warm.a = 0.69
	var bronze := Color(0.66, 0.48, 0.28, 0.2)
	var frame := Color("#314949") if family == STREET_TILE else Color("#634435")
	var wood := Color("#a17549")
	geo.box(core_origin + Vector3.UP * core.y * 0.5, core, warm, true)
	geo.box(Vector3.UP * (base.y - 0.17), Vector3(base.x, 0.34, base.z), tile)
	geo.box(Vector3(0, 0.06, -base.z * 0.5 + 1.14), Vector3(base.x, 0.12, 2.43), Color("#aaa08b"))
	var count := clampi(roundi(base.x / 5.4), 3, 7)
	var bay := base.x / count
	var door_bay := posmod(-variation, 3)
	var stock_bay := (door_bay + 1) % count
	for j in count:
		var u := (float(j) + 0.5 - count * 0.5) * bay
		var width := bay * 0.86
		var pier_x := u - width * 0.52
		_edge_box(geo, Vector3.ZERO, base, 0, pier_x, base.y * 0.49, -0.16,
			Vector3(bay * 0.13, base.y * 0.98, 0.39), tile, true)
		_edge_box(geo, Vector3.ZERO, base, 0, u, base.y - 0.59, 0.011,
			Vector3(width, 0.29, 0.13), wall)
		if (variation + j) % 3 == 0:
			_podium_doors(geo, core, 0, u, width, glass, wood, frame, core_origin)
		else:
			_shop_interior(geo, core, 0, u, width, (variation + j) % 2, wood, frame, core_origin)
		if (j + variation) % 2 == 0:
			_edge_box(geo, Vector3.ZERO, base, 0, u, 3.44, 0.18,
				Vector3(width, 0.13, 0.83), frame)
			_edge_box(geo, Vector3.ZERO, base, 0, u, 3.38, 0.57,
				Vector3(width, 0.10, 0.12), bronze)
		if j == door_bay or j == stock_bay:
			var front := -base.z * 0.5
			var shaded := (j + variation) % 2 == 0
			var mount := Vector3(u, 3.373 if shaded else base.y - 0.335, front + (-0.17 if shaded else 0.65))
			var target := Vector3(u, 0.96 if j == stock_bay else 0.10, front + (0.90 if j == stock_bay else -1.65))
			geo.under_canopy.append({"mount": mount, "target": target, "outward": Vector3.FORWARD, "stock": j == stock_bay})
	for side in [1, 2, 3]:
		var span := core.x if side % 2 == 0 else core.z
		var units := clampi(roundi(span / 4.6), 2, 7)
		var width := span / units
		for i in units:
			var u := (float(i) + 0.5 - units * 0.5) * width
			if laurel_corner and side == 1 and i == units / 2:
				_podium_doors(geo, core, side, u, width * 0.85, glass, wood, frame, core_origin)
				_edge_box(geo, core_origin, core, side, u, 3.29, 0.46, Vector3(width, 0.18, 1.42), tile)
				_edge_box(geo, core_origin, core, side, u, 0.075, 0.48, Vector3(width * 0.75, 0.15, 1.35), wall, true)
				var front := _shop_space(core_origin, core, side)
				geo.under_canopy.append({"mount": front * Vector3(u, 3.20, -0.56),
					"target": front * Vector3(u, 0.11, -2.35), "outward": -front.basis.z, "stock": false})
				continue
			if laurel_corner and side == 1 and i == units / 2 - 1:
				_shop_interior(geo, core, side, u, width * 0.88, 0, wood, frame, core_origin)
				continue
			_panel(geo, core_origin, core, side, u, 0.38, width * 0.72, 2.66, frame, 0.027)
			_panel(geo, core_origin, core, side, u, 0.66, width * 0.64, 2.13, glass, 0.050)
			_edge_box(geo, core_origin, core, side, u, 2.75, 0.06, Vector3(width * 0.75, 0.15, 0.24), tile)
			if laurel_corner and side == 1:
				# External sliding cedar screens leave an unequal strip of glazing exposed.
				var shutter := width * (0.25 if i % 2 == 0 else 0.36)
				var offset := u + (width * 0.32 - shutter * 0.5) * (-1.0 if i % 2 == 0 else 1.0)
				_edge_box(geo, core_origin, core, side, offset, 1.70, 0.10, Vector3(shutter, 2.02, 0.10), frame)
				for blade in 9:
					_edge_box(geo, core_origin, core, side, offset, 0.80 + 0.221 * blade, 0.17,
						Vector3(shutter * 0.93, 0.147, 0.091), wood)


static func _street_stoops(geo: Geometry, base: Vector3, stone: Color, tile: Color, glass: Color) -> void:
	var plaster := Color("#c1b29a")
	geo.box(Vector3.UP * base.y * 0.5, base, plaster, true)
	var units := clampi(roundi(base.x / 6.6), 3, 5)
	var bay := base.x / units
	for i in units:
		var u := (float(i) + 0.5 - units * 0.5) * bay
		var entry_u := u + bay * 0.22
		var window_u := u - bay * 0.20
		_panel(geo, Vector3.ZERO, base, 0, entry_u, 0.22, bay * 0.28, 2.55, tile.darkened(0.27), 0.045)
		_panel(geo, Vector3.ZERO, base, 0, entry_u, 1.57, bay * 0.18, 0.85, glass, 0.066)
		_panel(geo, Vector3.ZERO, base, 0, window_u, 1.03, bay * 0.38, 1.59, tile, 0.031)
		_panel(geo, Vector3.ZERO, base, 0, window_u, 1.13, bay * 0.34, 1.39, glass, 0.052)
		_edge_box(geo, Vector3.ZERO, base, 0, entry_u, 2.84, 0.29, Vector3(bay * 0.38, 0.16, 0.85), tile)
		for stair in 3:
			var reach := 0.25 + float(stair) * 0.25
			var height := 0.29 - float(stair) * 0.095
			_edge_box(geo, Vector3.ZERO, base, 0, entry_u, height * 0.5, reach,
				Vector3(bay * 0.34 + 0.06 * stair, height, 0.30), stone, true)
		_edge_box(geo, Vector3.ZERO, base, 0, window_u, 0.67, 0.22,
			Vector3(bay * 0.32, 0.31, 0.45), tile)
		_edge_box(geo, Vector3.ZERO, base, 0, window_u, 0.87, 0.22,
			Vector3(bay * 0.29, 0.21, 0.38), Color("#71855b"))
	for side in [1, 2, 3]:
		var span := base.x if side == 2 else base.z
		for i in 4:
			var u := (float(i) - 1.5) * span * 0.22
			_panel(geo, Vector3.ZERO, base, side, u, 1.17, span * 0.15, 1.19, glass, 0.038)
			_edge_box(geo, Vector3.ZERO, base, side, u, 1.14, 0.06, Vector3(span * 0.17, 0.14, 0.27), stone)


static func _street_elevation(geo: Geometry, datum: Vector3, size: Vector3, side: int,
		floors: int, family: int, variation: int, cut: float, stone: Color, tile: Color, glass: Color, atelier: bool) -> void:
	var span := (size.x if side % 2 == 0 else size.z) - cut * 2.0
	var units := clampi(roundi(span / (4.4 if family == STREET_RESIDENTIAL else 3.8)), 3, 9)
	var bay := span / units
	var h := size.y / floors
	var rail := tile.darkened(0.26)
	var frontage := _shop_space(datum, size, side)
	if atelier:
		var x := span * 0.5 - 0.23
		var pipe := Vector3(x, 0.17, -0.22)
		geo.rod(frontage * pipe, frontage * (pipe + Vector3.UP * (size.y - 0.36)), 0.082, METAL, 10)
		for floor_index in floors:
			_edge_box(geo, datum, size, side, x, (floor_index + 0.43) * h, 0.15,
				Vector3(0.23, 0.10, 0.25), rail)
	for i in floors:
		var y := (i + 0.16) * h
		if family == STREET_STONE or i == 0:
			_edge_box(geo, datum, size, side, 0, i * h, 0.075, Vector3(span, 0.22, 0.39), stone)
		for j in units:
			var u := (float(j) + 0.5 - units * 0.5) * bay
			var paired := (j + variation) % 3 != 1
			var raised := i < floors - 1 and (j + variation) % 3 == 0
			var width := bay * (0.70 if paired else 0.55)
			var window := h * (0.67 if paired else 0.55)
			var reach := (0.30 if family == STREET_TILE else 0.19) if raised else 0.0
			if atelier and j % 3 == 0:
				_oriel(geo, frontage.translated_local(Vector3(u, i * h, 0)),
					bay * 0.87, h, tile, stone, glass)
				continue
			if raised:
				_edge_box(geo, datum, size, side, u, y + window * 0.5, reach * 0.24,
					Vector3(width + 0.33, window + 0.27, reach * 1.5 + 0.08), tile)
			else:
				_panel(geo, datum, size, side, u, y - 0.09, width + 0.25, window + 0.18, tile.darkened(0.19), 0.034)
			for k in [-1, 1]:
				var tint := glass.lightened(float((j + i * 2 + side + k + 1) % 4) * 0.035)
				_panel(geo, datum, size, side, u + float(k) * width * 0.25, y,
					width * 0.46, window, tint, reach + 0.058)
			_edge_box(geo, datum, size, side, u, y + window + 0.12, reach + 0.04,
				Vector3(width + 0.26, 0.18, 0.29), stone if family == STREET_STONE else tile)
			if atelier and i == 0 and j % 3 == 1:
				_balcony(geo, datum, size, side, u, y - 0.05, bay * 0.90, stone, rail)
				_canvas_shade(geo, frontage.translated_local(Vector3(u, y + window + 0.24, 0)),
					bay * 0.89, 1.33, tile.darkened(0.24))
			elif side == 0 and ((family == STREET_RESIDENTIAL and (j + i + variation) % 3 == 0)
					or (family == STREET_TILE and i == floors - 1 and j % 3 == 1)):
				_balcony(geo, datum, size, side, u, y - 0.05, bay * 0.87, stone, rail)
			else:
				_edge_box(geo, datum, size, side, u, y - 0.045, reach + 0.04,
					Vector3(width + 0.23, 0.15, 0.30), stone)
	_edge_box(geo, datum, size, side, 0, size.y - 0.045, 0.075, Vector3(span, 0.30, 0.46), stone)
	if family == STREET_STONE:
		for j in units * 3:
			var u := (float(j) + 0.5 - units * 1.5) * bay / 3.0
			_edge_box(geo, datum, size, side, u, size.y - 0.29, 0.13, Vector3(0.14, 0.23, 0.18), stone)


# Three recessed glazed faces share a continuous copper apron and a projecting stone cap.
static func _oriel(geo: Geometry, pose: Transform3D, width: float, height: float,
		cladding: Color, stone: Color, glass: Color) -> void:
	var points := PackedVector3Array([Vector3(-width * 0.5, 0, 0), Vector3(-width * 0.34, 0, -0.91),
		Vector3(width * 0.34, 0, -0.91), Vector3(width * 0.5, 0, 0)])
	var frame := Color("#4c4840")
	var bottom := 0.11
	var top := height - 0.09
	var sill := height * 0.24
	var head := height * 0.88
	for i in 3:
		var a := points[i]
		var b := points[i + 1]
		var across := b - a
		var outward := Vector3.UP.cross(across).normalized()
		geo.quad(pose * (a + Vector3.UP * bottom), pose * (b + Vector3.UP * bottom),
			pose * (b + Vector3.UP * top), pose * (a + Vector3.UP * top), cladding)
		var divisions := 2 if i == 1 else 1
		for k in divisions:
			var left := a + across * (float(k) / divisions) + across.normalized() * 0.07 + outward * 0.02
			var right := a + across * (float(k + 1) / divisions) - across.normalized() * 0.07 + outward * 0.02
			geo.window_quad(pose * (left + Vector3.UP * sill), pose * (right + Vector3.UP * sill),
				pose * (right + Vector3.UP * head), pose * (left + Vector3.UP * head), glass)
		for level: float in [sill, head - 0.43]:
			var strip := Vector3.UP * level + outward * 0.041
			geo.quad(pose * (a + strip), pose * (b + strip),
				pose * (b + strip + Vector3.UP * 0.065), pose * (a + strip + Vector3.UP * 0.065), frame)
		var lip_a := a * Vector3(1.035, 1, 1.10)
		var lip_b := b * Vector3(1.035, 1, 1.10)
		for level: float in [bottom, top]:
			var ledge := Vector3.UP * level
			geo.quad(pose * (lip_a + ledge), pose * (lip_b + ledge),
				pose * (lip_b + ledge + Vector3.UP * 0.13), pose * (lip_a + ledge + Vector3.UP * 0.13), stone)
			var center := Vector3.UP * (level + 0.13)
			geo.face(pose * (lip_a + center), pose * (lip_b + center), pose * center, stone)
			geo.face(pose * (lip_b + ledge), pose * (lip_a + ledge), pose * ledge, stone)


static func _canvas_shade(geo: Geometry, pose: Transform3D, width: float, reach: float, cloth: Color) -> void:
	var stripe := Color("#dbceaa")
	var pitch := 0.42
	var sections := clampi(roundi(width / 0.41), 5, 15)
	for i in sections:
		var left := width * (float(i) / sections - 0.5)
		var right := left + width / sections
		var outer_l := Vector3(left, -pitch, -reach)
		var outer_r := Vector3(right, -pitch, -reach)
		var dye := stripe if i % 4 == 1 else cloth
		var inner_l := Vector3(left, 0, -0.08)
		var inner_r := Vector3(right, 0, -0.08)
		geo.quad(pose * outer_l, pose * outer_r, pose * inner_r, pose * inner_l, dye)
		geo.quad(pose * inner_l, pose * inner_r, pose * outer_r, pose * outer_l, dye)
		var drop := Vector3.DOWN * 0.18
		geo.quad(pose * (outer_l + drop), pose * (outer_r + drop), pose * outer_r, pose * outer_l, dye)
		var middle := (outer_l + outer_r) * 0.5 + Vector3.DOWN * 0.24
		geo.face(pose * (outer_l + drop), pose * middle, pose * (outer_r + drop), dye)
	for x: float in [-width * 0.45, width * 0.45]:
		geo.rod(pose * Vector3(x, -0.98, 0), pose * Vector3(x, -pitch - 0.035, -reach), 0.034, METAL, 6)


static func _street_tier(geo: Geometry, lot: Vector3, base: float, summit: float,
		family: int, variation: int, wall: Color, tile: Color, glass: Color) -> void:
	var height := summit - base
	var stem := Vector3(lot.x * 0.62, height * 0.72, lot.z * 0.61)
	var shift := Vector3((variation % 3 - 1) * lot.x * 0.07, base, lot.z * 0.082)
	var cut := minf(stem.x, stem.z) * 0.10
	_tower_block(geo, shift, stem, 2 if family == STREET_STONE else 5, wall.darkened(0.12), glass, cut)
	var top := Vector3(stem.x * 0.72, height - stem.y, stem.z * 0.73)
	var ledge := shift + Vector3.UP * stem.y
	_terrace(geo, ledge, stem, variation, tile)
	_tower_block(geo, ledge + Vector3(-stem.x * 0.09, 0, stem.z * 0.09),
		top, 1 if family == STREET_RESIDENTIAL else 3, wall, glass, cut * 0.57)
	_crown(geo, shift + Vector3.UP * height, top, tile, variation, 0.54)


static func _paloma_signs(parent: Node3D, pose: Transform3D, size: Vector3, design: int) -> void:
	var spans := Vector2(size.x * 0.95, size.z * 0.93)
	var first_floor := 5.2 if design == 0 else 6.25
	var side_index := 3 if design == 0 else 1
	var title := ["ASTER COFFEE", "PALOMA GALLERY"][design] as String
	var corner_title := ["BAKERY  /  ESPRESSO", "BOOKS  /  PRINTS"][design] as String
	for side: int in [0, side_index]:
		var span := spans.x if side == 0 else spans.y
		var sections := clampi(roundi(span / (5.8 if design == 0 else 5.3)), 4, 8)
		var depth := spans.y if side == 0 else spans.x
		var u := span / sections * (0.50 if sections % 2 == 0 else 0.0)
		var heading := side * PI * 0.5
		var local := Basis(Vector3.UP, heading) * Vector3(u, first_floor * 0.78, -depth * 0.5 - 0.13)
		var sign := Label3D.new()
		sign.text = title if side == side_index else corner_title
		sign.font_size = 54
		sign.pixel_size = 0.0085
		sign.modulate = Color("#fcdfae")
		sign.outline_size = 0
		sign.no_depth_test = false
		parent.add_child(sign)
		sign.position = pose * local
		sign.rotation.y = pose.basis.get_euler().y + heading + PI


static func _paloma_corner(geo: Geometry, size: Vector3, design: int) -> void:
	var wall := Color("#d5a77f") if design == 0 else Color("#d6ceb4")
	var pier := Color("#a9563e") if design == 0 else Color("#6a857e")
	pier.a = 0.79 if design == 0 else 0.89
	var dark := Color("#163940") if design == 0 else Color("#17494d")
	var brass := Color(0.65, 0.45, 0.28, 0.2)
	var glass := Color(0.22, 0.34, 0.37, 0.5)
	var main := Vector3(size.x * 0.95, size.y * 0.88, size.z * 0.93)
	var first_floor := 5.2 if design == 0 else 6.25
	_paloma_upper(geo, main, first_floor, design, wall, pier, glass)
	_corner_podium(geo, main, first_floor, design, wall, pier, dark, brass, glass)


static func _paloma_upper(geo: Geometry, main: Vector3, start: float, design: int,
		wall: Color, pier: Color, glass: Color) -> void:
	var datum := Vector3.UP * start
	var depth := main.y - start
	var tiers := 3 if design == 0 else 4
	var floor := depth / tiers
	var trim := Color("#a17e59") if design == 0 else Color("#a9a798")
	var mass := Vector3(main.x, depth, main.z)
	geo.box(datum + Vector3.UP * depth * 0.5, mass, wall, true)
	for side in 4:
		var units := 5 if design == 0 else 6
		var span := main.x if side % 2 == 0 else main.z
		var bay := span / units
		for i in tiers:
			var y := (i + 0.14) * floor
			var ledge := 0.29 if i == 0 else (0.41 if i % 2 == design else 0.16)
			_edge_box(geo, datum, main, side, 0, i * floor, 0.05, Vector3(span, ledge, 0.53), trim)
			for j in units:
				var u := (float(j) + 0.5 - units * 0.5) * bay
				var tall := i == tiers - 1
				var w := bay * (0.72 if tall else 0.64)
				var h := floor * (0.55 if tall else 0.72)
				var inset := trim.darkened(0.35)
				_panel(geo, datum, main, side, u, y, w + 0.27, h + 0.20, inset, 0.022)
				var panes := 3 if tall else (2 if design == 0 else 3)
				var sash := w / panes
				for k in panes:
					var v := u + (float(k) + 0.5 - panes * 0.5) * sash
					var tint := glass.lightened(0.037 * ((j + i + k * 2 + side) % 4))
					_panel(geo, datum, main, side, v, y + 0.12, sash - 0.07, h - 0.02, tint, 0.062)
				_edge_box(geo, datum, main, side, u, y + h * 0.70, 0.065, Vector3(w + 0.14, 0.075, 0.12), trim)
				_edge_box(geo, datum, main, side, u, y + h + 0.23, 0.085,
					Vector3(w + 0.54, 0.20 if design == 0 else 0.31, 0.42), pier)
				if (j + i * 2 + side) % (2 if design == 0 else 3) == 0 and not tall:
					_balcony(geo, datum, main, side, u, y - 0.08, bay * 0.88, trim, pier)
					if i == 0 and side in [0, 1, 3]:
						var pose := _shop_space(datum, main, side).translated_local(Vector3(u, y + h + 0.27, 0))
						_canvas_shade(geo, pose, bay * 0.83, 1.46, pier.darkened(0.23))
				elif not tall:
					_edge_box(geo, datum, main, side, u, y + 0.04, 0.08, Vector3(w + 0.32, 0.16, 0.52), trim)
		_edge_box(geo, datum, main, side, 0, depth - 0.06, 0.09, Vector3(span, 0.37, 0.68), trim)
		_edge_box(geo, datum, main, side, 0, depth + 0.34, -0.18, Vector3(span * 0.98, 0.72, 0.41), pier)
		if design == 1:
			for u in [-span * 0.35, span * 0.35]:
				_edge_box(geo, datum, main, side, u, depth + 0.84, -0.18, Vector3(span * 0.27, 0.31, 0.68), trim)
	_crown(geo, Vector3.UP * main.y, main, wall, design, 0.8)


static func _balcony(geo: Geometry, datum: Vector3, wall: Vector3, side: int,
		u: float, y: float, width: float, slab: Color, rail: Color) -> void:
	_edge_box(geo, datum, wall, side, u, y, 0.52, Vector3(width, 0.20, 1.15), slab)
	_edge_box(geo, datum, wall, side, u, y + 0.86, 1.04, Vector3(width, 0.07, 0.10), rail)
	for i in 7:
		var x := u + width * (i / 6.0 - 0.5) * 0.97
		_edge_box(geo, datum, wall, side, x, y + 0.46, 1.04, Vector3(0.040, 0.82, 0.040), rail)
	_edge_box(geo, datum, wall, side, u + width * 0.25, y + 0.21, 0.72, Vector3(width * 0.31, 0.27, 0.33), slab)
	_edge_box(geo, datum, wall, side, u + width * 0.25, y + 0.40, 0.72,
		Vector3(width * 0.29, 0.21, 0.30), Color("#697d50"))


static func _corner_podium(geo: Geometry, main: Vector3, height: float, design: int,
		wall: Color, pier: Color, dark: Color, brass: Color, glass: Color) -> void:
	const RECESS := 3.05
	var core := Vector3(main.x - RECESS * 2.0, height, main.z - RECESS * 2.0)
	var backing := wall.darkened(0.23)
	backing.a = 0.69
	var timber := Color("#a67850")
	geo.box(Vector3.UP * core.y * 0.5, core, backing, true)
	geo.box(Vector3.UP * (height - 0.15), Vector3(main.x, 0.30, main.z), wall)
	for side in 4:
		var length := main.x if side % 2 == 0 else main.z
		var sections := clampi(roundi(length / (5.8 if design == 0 else 5.3)), 4, 8)
		var bay := length / sections
		_edge_box(geo, Vector3.ZERO, core, side, 0, 0.08, RECESS * 0.5,
			Vector3(length - RECESS * 0.60, 0.16, RECESS + 0.15), wall.darkened(0.23))
		for j in sections + 1:
			var u := clampf((j - sections * 0.5) * bay, -length * 0.5 + 0.56, length * 0.5 - 0.56)
			_edge_box(geo, Vector3.ZERO, main, side, u, height * 0.5, -0.43,
				Vector3(0.61 if design == 0 else 0.81, height, 0.81), pier, true)
			_edge_box(geo, Vector3.ZERO, main, side, u, height - 0.28, -0.41,
				Vector3(0.96, 0.31, 0.87), wall)
			_edge_box(geo, Vector3.ZERO, main, side, u, 0.30, -0.44,
				Vector3(0.96, 0.61, 0.91), wall.darkened(0.20))
			if j > 0 and j < sections:
				_edge_box(geo, Vector3.ZERO, core, side, u, 1.96, 0.85, Vector3(0.15, 3.64, 1.76), wall)
		for j in sections:
			var u := (float(j) + 0.5 - sections * 0.5) * bay
			var width := minf(length - RECESS * 2.0 - absf(u) * 2.0 + 1.85, bay * 0.84)
			if width < 0.7:
				continue
			var entry := j == sections / 2
			var canopy := height - 1.54 if design == 0 else height - 1.89
			if entry or j % 3 == design:
				_edge_box(geo, Vector3.ZERO, main, side, u, canopy, 0.31,
					Vector3(bay * 0.91, 0.17, 1.59), pier if design == 0 else dark)
				_edge_box(geo, Vector3.ZERO, main, side, u, canopy - 0.06, 1.09,
					Vector3(bay * 0.90, 0.11, 0.09), brass)
			if entry:
				_podium_doors(geo, core, side, u, width, glass, timber, dark)
			else:
				_shop_interior(geo, core, side, u, width, design, timber, dark)
			_edge_box(geo, Vector3.ZERO, core, side, u, minf(height - 0.84, 3.82), 1.02,
				Vector3(width * 0.30, 0.075, 0.17), Color(0.97, 0.79, 0.49, 0.69))


static func _podium_doors(geo: Geometry, core: Vector3, side: int, u: float, width: float,
		glass: Color, wood: Color, frame: Color, origin := Vector3.ZERO) -> void:
	var door := minf(width * 0.72, 2.63)
	var depth := 0.72
	_panel(geo, origin, core, side, u, 0.20, door + 0.14, 2.86, Color(0.61, 0.46, 0.30, 0.69), 0.027)
	_edge_box(geo, origin, core, side, u, 0.38, 0.22, Vector3(door * 0.64, 0.72, 0.32), frame)
	_edge_box(geo, origin, core, side, u, 0.76, 0.23, Vector3(door * 0.70, 0.07, 0.34), wood)
	_edge_box(geo, origin, core, side, u, 2.56, 0.31, Vector3(door * 0.54, 0.09, 0.22), Color(1.0, 0.78, 0.49, 0.69))
	_shop_glass(geo, origin, core, side, u, 0.39, door, 2.62, depth, glass)
	for j in [-1, 0, 1]:
		_edge_box(geo, origin, core, side, u + j * door * 0.49, 1.62, depth, Vector3(0.10, 2.98, 0.16), wood)
	for j in [-1, 1]:
		_edge_box(geo, origin, core, side, u + j * 0.16, 1.33, depth + 0.1, Vector3(0.055, 0.52, 0.10), METAL)
	_edge_box(geo, origin, core, side, u, 0.28, depth, Vector3(door, 0.29, 0.13), frame)
	_edge_box(geo, origin, core, side, u, 3.08, depth, Vector3(door + 0.3, 0.11, 0.17), wood)


static func _shop_threshold_display(parent: Node3D, material: Material, pose: Transform3D,
		size: Vector3, shop_type: int) -> void:
	var local := Vector3(-size.x * 0.29, 0, -size.z * 0.493 - 0.72)
	var base := pose * local
	base.y = Terrain.surface_at(base.x, base.z) + 0.16
	var stand := Geometry.new()
	var oak := Color("#85674c")
	var plate := Color("#c4ad87")
	var paint := Color(["#677b6e", "#8a4738", "#47765c"][shop_type])
	var depth := 0.43
	var width := 1.18
	var cross := pose.basis.x
	var inward := pose.basis.z
	var box_size := Vector3(width, 0.095, depth) if absf(cross.x) > 0.5 else Vector3(depth, 0.095, width)
	stand.box(base + Vector3.UP * 0.69, box_size, oak)
	for side: int in [-1, 1]:
		var foot := base + cross * side * 0.43
		stand.box(foot + Vector3.UP * 0.31, Vector3(0.10, 0.63, 0.10), paint)
	if shop_type == SHOP_PRINT:
		for i in 3:
			var title := base + cross * (i - 1.0) * 0.29 + Vector3.UP * 0.85
			var dims := Vector3(0.20, 0.23 + i * 0.046, 0.07) if absf(cross.x) > 0.5 else Vector3(0.07, 0.23 + i * 0.046, 0.20)
			stand.box(title, dims, paint.lightened(i * 0.16))
			stand.rod(title - pose.basis.z * 0.045, title - pose.basis.z * 0.058, 0.063, plate, 9)
	elif shop_type == SHOP_REPAIR:
		stand.box(base + Vector3.UP * 0.79, box_size * Vector3(0.82, 2.3, 0.82), paint)
		for i in 3:
			var mark := base + cross * (i - 1.0) * 0.23 + inward * 0.025 + Vector3.UP * 0.94
			stand.rod(mark - cross * 0.09, mark + cross * 0.09 + inward * 0.04, 0.025, METAL, 6)
	else:
		for i in 3:
			var pot := base + cross * (i - 1.0) * 0.28 + Vector3.UP * 0.73
			stand.rod(pot, pot + Vector3.UP * 0.15, 0.094, plate, 8)
			for stem in 3:
				var tip := pot + Vector3.UP * (0.32 + stem * 0.031) + cross * (stem - 1.0) * 0.07
				stand.rod(pot + Vector3.UP * 0.14, tip, 0.014, paint, 5)
				_court_shrub(stand, tip - Vector3.UP * 0.046, Vector3(0.051, 0.098, 0.056), Color("#cd8053").lightened(stem * 0.11))
	var sign_at := base + cross * width * 0.72
	stand.rod(sign_at, sign_at + Vector3.UP * 0.88, 0.039, paint, 6)
	var sign := Label3D.new()
	sign.text = ["PRINTS", "REPAIRS", "TODAY"][shop_type]
	sign.font_size = 39
	sign.pixel_size = 0.0040
	sign.modulate = Color("#eed6aa")
	sign.outline_size = 3
	sign.outline_modulate = Color("#303e36")
	sign.rotation.y = pose.basis.get_euler().y + PI
	sign.position = sign_at + Vector3.UP * 0.93 - inward * 0.027
	parent.add_child(sign)
	_add_site_mesh(parent, stand, material)
	var light := OmniLight3D.new()
	light.light_color = Color("#ffd8a4")
	light.light_energy = 0.65
	light.omni_range = 3.1
	light.omni_attenuation = 2.0
	light.position = pose * Vector3(-size.x * 0.28, 2.63, -size.z * 0.45 + 0.95)
	parent.add_child(light)


static func _shop_space(origin: Vector3, core: Vector3, side: int) -> Transform3D:
	var facing := Basis(Vector3.UP, side * PI * 0.5)
	var depth := core.z if side % 2 == 0 else core.x
	return Transform3D(facing, origin - facing.z * depth * 0.5)


static func _shop_glass(geo: Geometry, origin: Vector3, core: Vector3, side: int,
		u: float, y: float, width: float, height: float, reach: float, glass: Color) -> void:
	var pose := _shop_space(origin, core, side)
	var x := u - width * 0.5
	var z := -reach
	var tint := glass.lightened(0.44)
	tint.a = 0.14
	geo.pane(pose * Vector3(x, y, z), pose * Vector3(x + width, y, z),
		pose * Vector3(x + width, y + height, z), pose * Vector3(x, y + height, z), tint)



static func _shop_interior(geo: Geometry, core: Vector3, side: int, u: float, width: float,
		design: int, wood: Color, frame: Color, origin := Vector3.ZERO) -> void:
	const COUNTER := 1.48
	var lamp := Color(1.0, 0.84, 0.58, 0.69)
	var pale := Color(["#aa9a89", "#8ba29b", "#af987d"][geo.shop_type])
	pale.a = 0.69
	var pose := _shop_space(origin, core, side)
	_edge_box(geo, origin, core, side, u, 0.44, COUNTER, Vector3(width * 0.82, 0.87, 0.42), frame)
	_edge_box(geo, origin, core, side, u, 0.88, COUNTER, Vector3(width * 0.87, 0.095, 0.49), wood)
	# Box the three returns behind the glass so the merchandise sits in shadow at noon.
	var reveal := wood.lerp(Color("#b3a68e"), 0.63)
	reveal.a = 0.69
	for end in [-1, 1]:
		_edge_box(geo, origin, core, side, u + end * width * 0.43, 2.01, COUNTER * 0.49,
			Vector3(0.09, 2.25, COUNTER), reveal)
	_edge_box(geo, origin, core, side, u, 3.13, COUNTER * 0.49,
		Vector3(width * 0.87, 0.12, COUNTER), wood.darkened(0.23))
	for j in [-1, 1]:
		_edge_box(geo, origin, core, side, u + j * width * 0.43, 2.02, COUNTER, Vector3(0.11, 2.23, 0.12), frame)
	_edge_box(geo, origin, core, side, u, 3.15, COUNTER, Vector3(width * 0.86, 0.12, 0.14), frame)
	# Illuminate the contents from their own fitted strip, including in the GL light budget.
	# Opaque cabinet vertices use the otherwise empty UV channel for the diffuse falloff.
	geo.cabinet_strip = pose * Vector3(u, 2.81, -1.33)
	geo.cabinet_axis = pose.basis.x
	geo.cabinet_half_length = width * 0.38
	geo.cabinet_lens = true
	_edge_box(geo, origin, core, side, u, 2.81, 1.33, Vector3(width * 0.76, 0.085, 0.16), lamp)
	geo.cabinet_lens = false
	_panel(geo, origin, core, side, u, 1.00, width * 0.76, 1.66, pale, 0.040)
	match geo.shop_type:
		SHOP_PRINT:
			_print_display(geo, origin, core, side, u, width, design, wood, pose)
		SHOP_REPAIR:
			_repair_display(geo, origin, core, side, u, width, wood, pose)
		SHOP_CAFE:
			_cafe_display(geo, origin, core, side, u, width, design, wood, pose)
	geo.cabinet_half_length = 0.0
	geo.surface.set_uv(Vector2.ZERO)
	if width > 1.4:
		_shop_glass(geo, origin, core, side, u, 0.94, width * 0.83, 2.12,
			COUNTER - 0.05, Color(0.32, 0.43, 0.43))


static func _print_display(geo: Geometry, origin: Vector3, core: Vector3, side: int,
		u: float, width: float, design: int, wood: Color, pose: Transform3D) -> void:
	# Screen-printed coastal diptych above the bookcase.
	var print_w := minf(0.90, width * 0.28)
	for leaf in 2:
		var x := u + (leaf - 0.5) * print_w * 1.15
		var art_y := 2.40
		_edge_box(geo, origin, core, side, x, art_y, 0.094,
			Vector3(print_w, 0.53, 0.06), Color("#5b4639"))
		_panel(geo, origin, core, side, x, art_y - 0.236, print_w * 0.95, 0.472,
			Color("#e9dbbc"), 0.131)
		_panel(geo, origin, core, side, x, art_y - 0.195, print_w * 0.84, 0.39,
			Color("#a7beb6") if leaf == 0 else Color("#d0b38b"), 0.139)
		var disc := pose * Vector3(x + (leaf - 0.5) * print_w * 0.30, art_y + 0.057, -0.149)
		geo.rod(disc, disc - pose.basis.z * 0.005, minf(print_w * 0.14, 0.095), Color("#bb694f"), 12)
		var left := x - print_w * 0.42
		geo.quad(pose * Vector3(left, art_y - 0.194, -0.157),
			pose * Vector3(x + print_w * 0.42, art_y - 0.194, -0.157),
			pose * Vector3(x + print_w * 0.42, art_y - 0.014 + leaf * 0.05, -0.157),
			pose * Vector3(left, art_y + 0.077 - leaf * 0.09, -0.157), Color("#47726c"))
	var inks := [Color("#ac503b"), Color("#d0a254"), Color("#557d79"), Color("#534b61"), Color("#ddcc9f")]
	for level in 2:
		var y := 1.31 + level * 0.54
		_edge_box(geo, origin, core, side, u, y, 0.35, Vector3(width * 0.82, 0.08, 0.36), wood)
		for book in 9:
			var x := u + (book - 4.0) * width * 0.077
			var spine := minf(width * 0.036 + (book % 3) * 0.021, 0.22)
			var height := 0.20 + ((book + level) % 4) * 0.038
			_edge_box(geo, origin, core, side, x, y + 0.042 + height * 0.5, 0.47,
				Vector3(spine, height, 0.19), inks[(book * 3 + level + design) % inks.size()])
			_edge_box(geo, origin, core, side, x, y + height * 0.73, 0.571, Vector3(spine * 0.72, 0.017, 0.01), Color("#e6d3ac"))
	for sleeve in 3:
		var x := u + (sleeve - 1.0) * minf(width * 0.23, 0.72)
		var ink: Color = inks[(sleeve + design) % inks.size()]
		_edge_box(geo, origin, core, side, x, 1.105, 1.23, Vector3(0.36, 0.37, 0.06), ink)
		var a := pose * Vector3(x, 1.10, -1.265)
		var b := pose * Vector3(x, 1.10, -1.279)
		geo.rod(a, b, 0.112, Color("#373637"), 12)
		geo.rod(b, b.lerp(pose * Vector3(x, 1.10, -1.29), 0.60), 0.044, Color("#e7b969"), 8)


static func _repair_display(geo: Geometry, origin: Vector3, core: Vector3, side: int,
		u: float, width: float, wood: Color, pose: Transform3D) -> void:
	var metal := Color("#405154")
	var rubber := Color("#303735")
	var red := Color("#bd5940")
	_edge_box(geo, origin, core, side, u, 2.14, 0.15, Vector3(width * 0.72, 0.74, 0.12), Color("#6a614f"))
	for i in 6:
		var x := u + (i - 2.5) * width * 0.105
		var a := pose * Vector3(x, 2.30, -0.237)
		var b := pose * Vector3(x + 0.037 * ((i % 3) - 1), 2.02 - 0.035 * (i % 2), -0.262)
		geo.rod(a, b, 0.030 + (i % 2) * 0.009, metal, 6)
	var span := minf(width * 0.52, 1.30)
	var r := span * 0.24
	var rear := Vector2(u - span * 0.38, 1.02 + r)
	var front := Vector2(u + span * 0.38, 1.02 + r)
	var wheel_z := -1.06
	for hub: Vector2 in [rear, front]:
		for i in 12:
			var a := TAU * i / 12.0
			var b := TAU * (i + 1) / 12.0
			var p := pose * Vector3(hub.x + cos(a) * r, hub.y + sin(a) * r, wheel_z)
			var q := pose * Vector3(hub.x + cos(b) * r, hub.y + sin(b) * r, wheel_z)
			geo.rod(p, q, 0.025, rubber, 5)
			if i % 2 == 0:
				geo.rod(p, pose * Vector3(hub.x, hub.y, wheel_z), 0.010, metal, 5)
	var seat := Vector2(u - span * 0.24, 1.06 + r * 2.6)
	var handle := Vector2(u + span * 0.26, 1.08 + r * 2.9)
	var middle := Vector2(u - span * 0.11, 1.05 + r * 0.85)
	for bar: Array in [[rear, seat], [seat, handle], [handle, front], [rear, middle], [middle, seat], [middle, handle]]:
		var a: Vector2 = bar[0]
		var b: Vector2 = bar[1]
		geo.rod(pose * Vector3(a.x, a.y, wheel_z), pose * Vector3(b.x, b.y, wheel_z), 0.024, red, 6)
	_edge_box(geo, origin, core, side, seat.x, seat.y + 0.05, 1.06, Vector3(0.18, 0.055, 0.11), rubber)
	_edge_box(geo, origin, core, side, u - width * 0.28, 1.024, 1.28, Vector3(0.31, 0.19, 0.17), wood)


static func _cafe_display(geo: Geometry, origin: Vector3, core: Vector3, side: int,
		u: float, width: float, design: int, wood: Color, pose: Transform3D) -> void:
	var cream := Color("#ead5b0")
	var leaf := Color("#477652")
	var bloom := [Color("#d38c57"), Color("#b85d58"), Color("#d6be74"), Color("#716f9b")]
	_edge_box(geo, origin, core, side, u, 1.49, 0.41, Vector3(width * 0.80, 0.08, 0.32), wood)
	for cup in 5:
		var x := u + (cup - 2.0) * width * 0.126
		geo.rod(pose * Vector3(x, 1.53, -0.52), pose * Vector3(x, 1.68 + (cup % 2) * 0.056, -0.52), 0.071, cream, 8)
		geo.rod(pose * Vector3(x + 0.081, 1.57, -0.52), pose * Vector3(x + 0.081, 1.63, -0.52), 0.027, cream, 6)
	for vase in 3:
		var x := u + (vase - 1.0) * minf(width * 0.23, 0.72)
		var color: Color = bloom[(vase + design) % bloom.size()]
		var p := pose * Vector3(x, 0.94, -1.21)
		geo.rod(p, p + Vector3.UP * 0.27, 0.10 + vase % 2 * 0.023, cream, 8)
		for stem in 4:
			var tip := pose * Vector3(x + (stem - 1.5) * 0.095, 1.59 + ((stem * 3 + vase) % 4) * 0.076, -1.19 + (stem % 2) * 0.095)
			geo.rod(p + Vector3.UP * 0.23, tip, 0.014, leaf, 5)
			_court_shrub(geo, tip - Vector3.UP * 0.049, Vector3(0.079, 0.13, 0.077), color)


static func is_ordinary_midrise(lot: Dictionary) -> bool:
	return lot.kind == "midrise" and lot.id not in PALOMA_CORNERS and int(lot.get("infill", -1)) < 0 \
		and int(lot.get("street_family", street_family_for(lot.id, lot.position))) < 0


static func _commercial(geo: Geometry, variant: int, size: Vector3, warehouse: bool, open_shop := false) -> void:
	var color := Color(["#aa9b85","#a4ada5","#c1a380","#aaa0a0","#b1a491","#8d9ba4"][variant])
	var accent := Color(["#6d483e","#395751","#695044","#56616e","#875d45","#3d505b"][variant])
	var main := Vector3(size.x * MIDRISE_FOOTPRINT.x, size.y * (0.76 if warehouse else 0.90),
		size.z * MIDRISE_FOOTPRINT.y)
	if warehouse:
		geo.box(Vector3.UP * main.y * 0.5, main, color, true)
		if variant in [1,3]:
			_roof(geo, Vector3.UP * main.y, main, size.y * 0.19, variant % 3, accent)
		else:
			geo.box(Vector3.UP * main.y, Vector3(main.x * 1.035, 0.48, main.z * 1.035), accent)
		var doors := clampi(roundi(main.x / 7.0), 1, 7)
		var spacing := main.x / doors
		for i in doors:
			var x := -main.x * 0.5 + (i + 0.5) * spacing
			var door := Vector2(minf(spacing * 0.74, 4.7), minf(main.y * 0.74, 4.4))
			_panel(geo, Vector3.ZERO, main, 0, x, 0, door.x * 1.10, door.y * 1.08, FRAME)
			_panel(geo, Vector3.ZERO, main, 0, x, 0, door.x, door.y, METAL, 0.04)
			for line in range(1, 8):
				_panel(geo, Vector3.ZERO, main, 0, x, door.y * line / 8.0, door.x, 0.04, FRAME, 0.06)
			if variant != 3:
				geo.box(Vector3(x, door.y * 1.11, -main.z * 0.51), Vector3(door.x * 1.16, 0.18, 0.76), accent)
		for side in [1,2,3]:
			var span := main.x if side == 2 else main.z
			var seam_count := clampi(roundi(span / 0.75), 2, 70)
			for seam in seam_count:
				var u := span * (float(seam + 0.5) / seam_count - 0.5)
				_panel(geo, Vector3.ZERO, main, side, u, main.y * 0.16, 0.043, main.y * 0.74, color.darkened(0.26), 0.017)
			_edge_box(geo, Vector3.ZERO, main, side, 0, main.y * 0.07, 0.035,
				Vector3(span, main.y * 0.14, 0.14), color.darkened(0.28))
			var bays := clampi(roundi(span / 3.0), 2, 20)
			for i in bays:
				var x := span * (float(i + 0.5) / bays - 0.5)
				_panel(geo, Vector3.ZERO, main, side, x, main.y * 0.68, span * 0.72 / bays,
					main.y * 0.13, GLASS)
	else:
		var glazing := Color(["#38575c", "#40555b", "#534a4b", "#394a61", "#455354", "#2f5260"][variant])
		glazing.a = 0.5
		if variant in [2,3,5]:
			main.y *= 0.75
			var second := Vector3(main.x * 0.68, size.y - main.y - 0.4, main.z * 0.72)
			var upper := Vector3(main.x * (-0.12 if variant == 3 else 0.08), main.y, main.z * 0.07)
			second.y = maxf(0.35, second.y)
			_tower_block(geo, upper, second, variant, color.lightened(0.15), glazing)
			geo.box(upper + Vector3.UP * second.y, Vector3(second.x * 1.05, 0.30, second.z * 1.05), accent)
		_mixed_use_block(geo, main, variant, color, accent, glazing, open_shop)
		geo.box(Vector3.UP * main.y, Vector3(main.x * 1.02, 0.23, main.z * 1.02), color.darkened(0.15))
		for side in 4:
			var span := main.x if side % 2 == 0 else main.z
			_edge_box(geo, Vector3.ZERO, main, side, 0, main.y + 0.13, 0.04, Vector3(span, 0.34, 0.18), accent)
		_crown(geo, Vector3.UP * main.y, main, accent, variant, 0.38)
	var units := 2 if variant % 2 == 0 else 3
	for i in units:
		geo.box(Vector3(main.x * (float(i) * 0.10 - 0.22), main.y + 0.65, main.z * 0.27),
			Vector3(1.25, 0.80, 1.0), METAL)


static func _mixed_use_block(geo: Geometry, size: Vector3, style: int, wall: Color, accent: Color,
		glass: Color, open_shop: bool) -> void:
	var cut := minf(0.23, minf(size.x, size.z) * 0.065)
	var outline := _footprint(size, cut)
	geo.solids.append([Vector3.UP * size.y * 0.5, size, cut])
	var roof := Vector3.UP * size.y
	if style == 2:
		wall = Color("#a88671")
		wall.a = 0.80
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		geo.face(a + roof, b + roof, roof, wall.darkened(0.12))
		geo.face(b, a, Vector3.ZERO, wall.darkened(0.12))
		if i % 2 == 1:
			geo.quad(a, b, b + roof, a + roof, wall.lightened(0.12))
	var lobby := minf(size.y * 0.58, 4.09)
	var floors := clampi(roundi((size.y - lobby) / (3.45 if style in [0, 2, 4] else 3.80)), 1, 16)
	var step := (size.y - lobby) / floors
	var ledge := wall.lightened(0.24)
	ledge.a = 1.0
	var frame := Color(accent.darkened(0.41), 0.22)
	for side in 4:
		var depth := size.z if side % 2 == 0 else size.x
		var width := (size.x if side % 2 == 0 else size.z) - cut * 2.0
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var facade := Transform3D(turn, turn * Vector3(0, 0, -depth * 0.5))
		_mixed_use_lobby(geo, facade, width, depth, lobby, side, style, wall, frame, glass, open_shop and side == 0)
		var pitch: float = [3.28, 4.05, 2.78, 4.65, 3.15, 4.35][style]
		var openings := clampi(roundi(width / pitch), 1, 14)
		var bay := width / openings
		var opening_width := bay * float([0.66, 0.76, 0.58, 0.73, 0.63, 0.79][style])
		var sill := step * float([0.21, 0.16, 0.24, 0.12, 0.22, 0.16][style])
		var opening_height := step * float([0.60, 0.66, 0.58, 0.68, 0.62, 0.65][style])
		var recess := minf(depth * 0.29, float([0.33, 0.29, 0.48, 0.33, 0.48, 0.27][style]))
		for i in floors:
			var y := lobby + step * i
			for column in openings:
				var left := column * bay - width * 0.5
				var center := left + bay * 0.5
				var cell := Rect2(left, y, bay, step)
				var opening := Rect2(center - opening_width * 0.5, y + sill, opening_width, opening_height)
				var gallery := style == 1 and side in [0, 3] and openings >= 5 \
					and (column < 2 or column >= openings - 2)
				if gallery and column in [1, openings - 2]:
					opening.size.y = opening.end.y - y - 0.13
					opening.position.y = y + 0.13
				var tint := glass.lightened(float((i * 13 + column * 7 + side * 3 + style) % 12) * 0.018)
				if style == 4 and side in [0, 1] and column % 3 == 1:
					# Stacked, three-sided reading bays distinguish the older street frontage.
					_facade_quad(geo, facade, cell, 0.0, wall)
					var oriel := facade.translated_local(Vector3(center, y + 0.035, -0.035))
					_oriel(geo, oriel, bay * 0.96, step - 0.05, accent, ledge, tint)
					continue
				_open_masonry(geo, facade, cell, opening, recess, wall, ledge)
				var mullions := 2 if style in [1, 3, 5] else 1
				_recessed_window(geo, facade, opening, recess, frame, tint, mullions)
				if style != 5 and not gallery:
					_edge_box(geo, Vector3.ZERO, size, side, center, opening.position.y + 0.012, 0.041,
						Vector3(opening_width * 1.10, 0.085, 0.19), ledge)
				if style == 3 and side in [0, 1] and (i + column) % 3 == 1 and bay > 2.6:
					_balcony(geo, Vector3.ZERO, size, side, center, y + sill - 0.15,
						opening_width * 1.17, ledge.darkened(0.10), accent)
				if gallery and column in [1, openings - 1]:
					_apartment_gallery(geo, facade, size, side, center - bay * 0.5, y + 0.075,
						bay * 1.91, ledge, accent, i)
				if style == 5 and side in [0, 3]:
					_sunshade(geo, facade, center, opening.end.y + 0.08, bay * 0.94, ledge, accent)
			if style in [0, 4, 5]:
				_edge_box(geo, Vector3.ZERO, size, side, 0.0, y + 0.035, 0.04,
					Vector3(width, minf(0.12, step * 0.12), 0.15), ledge)
		if style in [2, 4] and width > 8.0:
			# Downspout and standoffs follow the outer pier between opening and corner.
			var pipe := width * 0.5 - 0.22
			geo.rod(facade * Vector3(pipe, size.y - 0.34, -0.115),
				facade * Vector3(pipe, 0.30, -0.115), 0.058, METAL.darkened(0.18), 6)
			for row in floors + 1:
				var y := minf(lobby * 0.5 + row * step, size.y - 0.43)
				_edge_box(geo, Vector3.ZERO, size, side, pipe, y, 0.083, Vector3(0.15, 0.07, 0.18), frame)


static func _apartment_gallery(geo: Geometry, facade: Transform3D, size: Vector3, side: int,
		x: float, y: float, width: float, slab: Color, accent: Color, floor_index: int) -> void:
	_edge_box(geo, Vector3.ZERO, size, side, x, y, 0.67, Vector3(width, 0.20, 1.48), slab, true)
	var guard := Color(accent.darkened(0.22), 0.27)
	var outer := 1.32
	var span := width - 0.19
	_edge_box(geo, Vector3.ZERO, size, side, x, y + 0.57, outer,
		Vector3(span, 0.88, 0.092), slab.darkened(0.09), true)
	for z: float in [1.32, 0.12]:
		_edge_box(geo, Vector3.ZERO, size, side, x, y + (1.13 if z > 1.0 else -0.03), z,
			Vector3(span + 0.07, 0.066, 0.088), guard)
	var panels := maxi(2, roundi(span / 1.66))
	for i in panels + 1:
		var post := x + span * (float(i) / panels - 0.5)
		_edge_box(geo, Vector3.ZERO, size, side, post, y + 0.64, outer + 0.065,
			Vector3(0.046, 0.98, 0.052), guard)
	for end_sign: int in [-1, 1]:
		var end := x + end_sign * span * 0.5
		_edge_box(geo, Vector3.ZERO, size, side, end, y + 0.54, outer * 0.49,
			Vector3(0.115, 0.84, outer), slab, true)
		geo.rod(facade * Vector3(end, y + 1.13, -outer), facade * Vector3(end, y + 1.13, -0.08),
			0.035, guard, 6)
	if floor_index % 2 == 0:
		var at := facade * Vector3(x + width * 0.32, y + 0.13, -0.73)
		geo.rod(at, at + Vector3.UP * 0.38, 0.21, Color("#a66f4d"), 10)
		_court_shrub(geo, at + Vector3.UP * 0.35, Vector3(0.38, 0.88, 0.35), Color("#5b754f"))


static func _sunshade(geo: Geometry, facade: Transform3D, center: float, y: float, width: float,
		trim: Color, accent: Color) -> void:
	# Tilted ceramic blades on real steel brackets cast separate shadows over the glass.
	var ceramic := trim.lerp(Color("#93afa4"), 0.45)
	ceramic.a = 0.89
	var bracket := Color(accent, 0.22)
	for hand: float in [-0.39, 0.39]:
		var x := center + width * hand
		geo.rod(facade * Vector3(x,y+0.14,0.01), facade * Vector3(x,y-0.18,-0.83), 0.034, bracket, 6)
	for i in 3:
		var z := -0.19 - i * 0.25
		var x := center - width * 0.5
		var a := facade * Vector3(x,y,z)
		var b := facade * Vector3(x+width,y,z)
		var lip := facade.basis * Vector3(0,-0.11,-0.16)
		var edge := facade.basis * Vector3(0,-0.041,0)
		geo.quad(a,a+lip,b+lip,b,ceramic)
		geo.quad(a+lip,a+lip+edge,b+lip+edge,b+lip,ceramic.darkened(0.09))
		geo.quad(a+edge,b+edge,b+lip+edge,a+lip+edge,ceramic.darkened(0.17))


static func _mixed_use_lobby(geo: Geometry, facade: Transform3D, width: float, depth: float, height: float,
		side: int, style: int, wall: Color, frame: Color, glass: Color, open_shop: bool) -> void:
	var bays := clampi(roundi(width / (4.75 if side == 0 else 5.55)), 1, 12)
	var bay := width / bays
	var entrance := floori(bays * 0.5)
	var finish := wall.darkened(0.08)
	var reveal := wall.lightened(0.17)
	reveal.a = 1.0
	for column in bays:
		var left := column * bay - width * 0.5
		var street_entry := side == 0 and column == entrance
		var cell := Rect2(left, 0, bay, height)
		var display := side != 2
		var sill := 0.035 if street_entry else height * (0.13 if display else 0.33)
		var head := height * (0.78 if display else 0.63)
		var opening_width := minf(bay * (0.85 if display else 0.60), 5.15)
		var opening := Rect2(left + (bay - opening_width) * 0.5, sill, opening_width, head - sill)
		var recess := minf(depth * 0.29, 0.78 if street_entry else 0.47)
		_open_masonry(geo, facade, cell, opening, recess, finish, reveal)
		var tint := glass.lerp(Color("#b39a79"), 0.18 + ((column + side + style) % 3) * 0.11)
		tint.a = 0.625 if street_entry else (0.60 if display else 0.50)
		_recessed_window(geo, facade, opening, recess, frame, tint, 3 if display else 2, open_shop)
		if street_entry:
			var door_width := opening_width * 0.43
			var door_height := minf(2.62, opening.size.y * 0.86)
			var center := opening.get_center().x
			var rail := minf(0.092, door_width * 0.15)
			var z := recess * 0.79
			var start := center - door_width * 0.5
			var door_frame := frame.darkened(0.28)
			for edge: float in [start, start + door_width - rail]:
				_facade_quad(geo, facade, Rect2(edge, sill, rail, door_height), z, door_frame)
			_facade_quad(geo, facade, Rect2(start + rail, sill, door_width - 2.0 * rail, 0.15), z, door_frame)
			_facade_quad(geo, facade, Rect2(start + rail, sill + door_height - rail, door_width - 2.0 * rail, rail), z, door_frame)
			var handle_x := start + door_width - rail * 1.65
			var handle_y := sill + minf(0.83, door_height * 0.44)
			var handle_top := handle_y + minf(0.41, door_height * 0.15)
			var metal := Color(0.73, 0.62, 0.43, 0.20)
			var grip := z - 0.085
			geo.rod(facade * Vector3(handle_x, handle_y, grip), facade * Vector3(handle_x, handle_top, grip),
				minf(0.026, rail * 0.43), metal, 8)
			for y: float in [handle_y, handle_top]:
				geo.rod(facade * Vector3(handle_x, y, grip), facade * Vector3(handle_x, y, z), 0.017, metal, 6)
	var plinth := height * 0.085
	var threshold := (entrance + 0.5) * bay - width * 0.5
	if open_shop:
		Retail.shell(geo, facade, width, height, threshold, style)
	if side == 0:
		# Leave the center of the entrance open down to its threshold.
		var door := minf(bay * 0.85, 5.15)
		var gap_a := threshold - door * 0.5
		var gap_b := threshold + door * 0.5
		_facade_quad(geo, facade, Rect2(-width * 0.5, 0, gap_a + width * 0.5, plinth), -0.033, finish.darkened(0.34))
		_facade_quad(geo, facade, Rect2(gap_b, 0, width * 0.5 - gap_b, plinth), -0.033, finish.darkened(0.34))
	else:
		_facade_quad(geo, facade, Rect2(-width * 0.5, 0, width, plinth), -0.033, finish.darkened(0.34))


static func _open_masonry(geo: Geometry, facade: Transform3D, cell: Rect2, opening: Rect2, depth: float,
		wall: Color, reveal: Color) -> void:
	var lo := cell.position
	var hi := cell.end
	var a := opening.position
	var b := opening.end
	_facade_quad(geo, facade, Rect2(lo.x, lo.y, cell.size.x, a.y - lo.y), 0.0, wall)
	_facade_quad(geo, facade, Rect2(lo.x, b.y, cell.size.x, hi.y - b.y), 0.0, wall)
	_facade_quad(geo, facade, Rect2(lo.x, a.y, a.x - lo.x, opening.size.y), 0.0, wall)
	_facade_quad(geo, facade, Rect2(b.x, a.y, hi.x - b.x, opening.size.y), 0.0, wall)
	var low_left := facade * Vector3(a.x, a.y, 0)
	var low_right := facade * Vector3(b.x, a.y, 0)
	var top_left := facade * Vector3(a.x, b.y, 0)
	var top_right := facade * Vector3(b.x, b.y, 0)
	var inside := facade.basis.z * depth
	geo.quad(low_left, low_left + inside, top_left + inside, top_left, reveal)
	geo.quad(low_right + inside, low_right, top_right, top_right + inside, reveal)
	geo.quad(low_left, low_right, low_right + inside, low_left + inside, reveal.lightened(0.07))
	geo.quad(top_left + inside, top_right + inside, top_right, top_left, reveal.darkened(0.17))


static func _recessed_window(geo: Geometry, facade: Transform3D, opening: Rect2, depth: float,
		frame: Color, glass: Color, panes: int, clear := false) -> void:
	var lo := opening.position
	var hi := opening.end
	var trim := minf(0.071, minf(opening.size.x, opening.size.y) * 0.095)
	var z := depth - trim * 0.47
	# Continuous glazing closes the opening behind the frame at grazing angles.
	var glazing := opening.grow(trim * 0.15)
	if clear:
		var a := glazing.position
		var b := glazing.end
		geo.pane(facade * Vector3(a.x, a.y, depth), facade * Vector3(b.x, a.y, depth),
			facade * Vector3(b.x, b.y, depth), facade * Vector3(a.x, b.y, depth), Color(0.52,0.64,0.64,0.088))
	else:
		_facade_quad(geo, facade, glazing, depth, glass, true)
	_facade_quad(geo, facade, Rect2(lo.x, lo.y, opening.size.x, trim), z, frame)
	_facade_quad(geo, facade, Rect2(lo.x, hi.y - trim, opening.size.x, trim), z, frame)
	_facade_quad(geo, facade, Rect2(lo.x, lo.y + trim, trim, opening.size.y - trim * 2.0), z, frame)
	_facade_quad(geo, facade, Rect2(hi.x - trim, lo.y + trim, trim, opening.size.y - trim * 2.0), z, frame)
	for i in range(1, panes):
		var left := lo.x + opening.size.x * i / panes - trim * 0.5
		_facade_quad(geo, facade, Rect2(left, lo.y + trim, trim, opening.size.y - trim * 2.0), z, frame)


static func _facade_quad(geo: Geometry, facade: Transform3D, rect: Rect2, depth: float,
		color: Color, window := false) -> void:
	var minp := rect.position
	var maxp := rect.end
	var a := facade * Vector3(minp.x, minp.y, depth)
	var b := facade * Vector3(maxp.x, minp.y, depth)
	var c := facade * Vector3(maxp.x, maxp.y, depth)
	var d := facade * Vector3(minp.x, maxp.y, depth)
	if window:
		geo.window_quad(a, b, c, d, color)
	else:
		geo.quad(a, b, c, d, color)
