extends RefCounted

const WEST := -2600.0
const EAST := 2600.0
const NORTH := -1860.0
const SOUTH := 1720.0
const SEA_LEVEL := 0.30
const CELL := 10.0
const TILE_CELLS := 26
const COLUMNS := 520
const ROWS := 358

const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const WATER_SHADER := preload("res://shaders/bay.gdshader")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const EstateSite := preload("res://scripts/world/estate_site.gd")
const Bluff := preload("res://scripts/districts/lomas_bluff.gd")

static var _surface_samples := PackedFloat32Array()
static var _bluff_patches: Dictionary = {}


static func coast_distance(x: float, z: float) -> float:
	var north_edge := -1170.0 - 75.0 * sin(x / 340.0) - 65.0 * cos(x / 630.0)
	north_edge += -230.0 * _hill(x, -1780.0, 470.0) + 154.0 * _hill(x, -1070.0, 245.0)
	north_edge += 142.0 * _hill(x, 1660.0, 480.0)
	var west_edge := -2050.0 - 245.0 * _hill(z, -600.0, 510.0)
	west_edge += 310.0 * _hill(z, 1350.0, 400.0) + 105.0 * sin(z * 0.004)
	var east_edge := 2130.0 + 160.0 * sin((z + 110.0) * 0.003)
	east_edge += -211.0 * _hill(z, -400.0, 840.0) + 245.0 * _hill(z, 930.0, 650.0)
	var south_edge := 1500.0 + 168.0 * _hill(x, 1320.0, 800.0)
	south_edge += -190.0 * _hill(x, -1780.0, 470.0) + 60.0 * sin(x * 0.003)
	# Rounded joins make the headlands read as one shoreline.
	return _smooth_min(_smooth_min(z - north_edge, x - west_edge, 110.0),
			_smooth_min(east_edge - x, south_edge - z, 110.0), 160.0)


static func height_at(x: float, z: float) -> float:
	if EstateSite.PIT.has_point(Vector2(x, z)):
		return EstateSite.BED
	return _graded_height(x, z)


static func _graded_height(x: float, z: float) -> float:
	var distance := coast_distance(x, z)
	if distance < 0.0:
		return maxf(distance * 0.29, -70.0)

	var rolling := 6.2 + 1.65 * sin(x * 0.0051 + z * 0.002) + 1.7 * cos(z * 0.0071)
	var hills := 87.0 * _hill(x, -1170.0, 510.0) * _hill(z, 670.0, 490.0)
	hills += 97.0 * _hill(x, -1800.0, 430.0) * _hill(z, 160.0, 570.0)
	hills += 55.0 * _hill(x, -1990.0, 385.0) * _hill(z, -880.0, 330.0)
	hills += 45.0 * _hill(x, 500.0, 520.0) * _hill(z, 1435.0, 250.0)
	hills += 29.0 * _hill(x, 1900.0, 310.0) * _hill(z, 65.0, 515.0)
	var ridge_detail := sin(x * 0.022) * cos(z * 0.017) + 0.55 * sin((x + z) * 0.039)
	rolling += hills + ridge_detail * smoothstep(13.0, 58.0, hills) * 2.8
	var foreshore_width := lerpf(28.0, 58.0, _hill(x, -1010.0, 350.0))
	var beach := smoothstep(-1590.0, -1080.0, x) * (1.0 - smoothstep(880.0, 1130.0, x))
	var dune_band := smoothstep(21.0, 32.0, distance) * (1.0 - smoothstep(66.0, 91.0, distance))
	var wind := 0.46 + 0.27 * sin(x * 0.038 + z * 0.032) + 0.25 * sin(x * 0.013 + 2.0)
	var paloma := 1.0 - _hill(x, -47.0, 112.0)
	var park := 1.0 - _hill(x, 465.0, 83.0)
	var backdune := _hill(x, 309.0, 60.0) * _hill(distance, 83.0 + 5.5 * sin(x * 0.058), 27.0)
	backdune *= (1.0 - _hill(x, 267.0, 11.0) * _hill(distance, 65.0, 12.0))
	var tide_spur := _hill(x, 710.0, 25.0) * _hill(distance, 54.0, 24.0)
	var dunes := 2.35 * beach * dune_band * wind * paloma * park + 3.25 * backdune + 2.05 * tide_spur
	var natural := rolling * smoothstep(0.0, foreshore_width, distance) + dunes
	if absf(x - EstateSite.ORIGIN.x) < 80.0 and absf(z - EstateSite.ORIGIN.z) < 90.0:
		return EstateSite.grade_at(x, z, natural)
	return natural


static func surface_at(x: float, z: float) -> float:
	if EstateSite.PIT.has_point(Vector2(x, z)):
		return EstateSite.BED
	if _surface_samples.is_empty() or x < WEST or x > EAST or z < NORTH or z > SOUTH:
		return height_at(x, z)
	var gx := (x - WEST) / CELL
	var gz := (z - NORTH) / CELL
	var column := mini(floori(gx), COLUMNS - 1)
	var row := mini(floori(gz), ROWS - 1)
	var fx := gx - column
	var fz := gz - row
	var stride := COLUMNS + 1
	var index := row * stride + column
	if x < Bluff.BOUNDS.end.x and _bluff_patches.has(Vector2i(column, row)):
		var fine_x := fx * Bluff.SUBDIVISIONS
		var fine_z := fz * Bluff.SUBDIVISIONS
		var ix := mini(floori(fine_x), Bluff.SUBDIVISIONS - 1)
		var iz := mini(floori(fine_z), Bluff.SUBDIVISIONS - 1)
		var fine_stride := Bluff.SUBDIVISIONS + 1
		return Bluff.interpolate(_bluff_patches[Vector2i(column, row)], iz * fine_stride + ix,
				fine_stride, fine_x - ix, fine_z - iz)
	return Bluff.interpolate(_surface_samples, index, stride, fx, fz)


static func build(parent: Node3D) -> Dictionary:
	var terrain_group := Node3D.new()
	terrain_group.name = "CoastalTerrain"
	parent.add_child(terrain_group)
	var ground_material := ShaderMaterial.new()
	ground_material.shader = GROUND_SHADER
	ground_material.set_shader_parameter("grass_map", Surfaces.GRASS)
	ground_material.set_shader_parameter("sand_map", Surfaces.SAND)
	ground_material.set_shader_parameter("grass_normal", Surfaces.GRASS_NORMAL)
	ground_material.set_shader_parameter("sand_normal", Surfaces.SAND_NORMAL)
	ground_material.set_shader_parameter("bluff_map", Surfaces.BLUFF_ROCK)
	ground_material.set_shader_parameter("bluff_normal", Surfaces.BLUFF_NORMAL)

	var heights := PackedFloat32Array()
	var colors := PackedColorArray()
	var stride := COLUMNS + 1
	heights.resize(stride * (ROWS + 1))
	colors.resize(heights.size())
	var land_cells := 0
	for row in range(ROWS + 1):
		var z := NORTH + row * CELL
		for column in range(stride):
			var x := WEST + column * CELL
			var index := row * stride + column
			var altitude := _graded_height(x, z)
			heights[index] = altitude
			colors[index] = _ground_color(x, z, altitude)
			if column < COLUMNS and row < ROWS and altitude > SEA_LEVEL:
				land_cells += 1
	_surface_samples = heights
	_bluff_patches = Bluff.refine(heights, stride, Vector2(WEST, NORTH), CELL, coast_distance, _graded_height)

	var triangles := 0
	var tiles := 0
	for row in range(0, ROWS, TILE_CELLS):
		for column in range(0, COLUMNS, TILE_CELLS):
			var count := _build_tile(terrain_group, ground_material, heights, colors, column, row)
			if count > 0:
				triangles += count
				tiles += 1
	triangles += EstateSite.build_cut(terrain_group, ground_material, _ground_color)
	var coast_rocks := Bluff.build_rocks(terrain_group, surface_at, coast_distance)
	_add_water(parent)
	return {"tiles": tiles, "triangles": triangles, "land_km2": land_cells * CELL * CELL / 1e6,
			"bluff_cells": _bluff_patches.size(), "shore_rocks": coast_rocks}


static func _build_tile(parent: Node3D, material: ShaderMaterial, heights: PackedFloat32Array,
		colors: PackedColorArray, first_x: int, first_z: int) -> int:
	var columns := mini(TILE_CELLS, COLUMNS - first_x)
	var rows := mini(TILE_CELLS, ROWS - first_z)
	var stride := COLUMNS + 1
	var highest := -100.0
	for row in range(first_z, first_z + rows + 1):
		for column in range(first_x, first_x + columns + 1):
			highest = maxf(highest, heights[row * stride + column])
	if highest < -8.0:
		return 0

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var vertex_colors := PackedColorArray()
	var indices := PackedInt32Array()
	for row in range(first_z, first_z + rows + 1):
		for column in range(first_x, first_x + columns + 1):
			var index := row * stride + column
			var west := heights[row * stride + maxi(0, column - 1)]
			var east := heights[row * stride + mini(COLUMNS, column + 1)]
			var north := heights[maxi(0, row - 1) * stride + column]
			var south := heights[mini(ROWS, row + 1) * stride + column]
			vertices.append(Vector3((column - first_x) * CELL, heights[index], (row - first_z) * CELL))
			normals.append(Vector3(west - east, 2.0 * CELL, north - south).normalized())
			vertex_colors.append(colors[index])

	var tile_origin := Vector2(WEST + first_x * CELL, NORTH + first_z * CELL)
	var has_cut := Rect2(tile_origin, Vector2(columns, rows) * CELL).intersects(EstateSite.COLLAR)
	var has_bluff := Rect2(tile_origin, Vector2(columns, rows) * CELL).intersects(Bluff.BOUNDS)
	var refined_cells: Array[Vector2i] = []
	for row in range(rows):
		for column in range(columns):
			if has_cut and EstateSite.COLLAR.has_point(tile_origin + Vector2(column + 0.5, row + 0.5) * CELL):
				continue
			if has_bluff and _bluff_patches.has(Vector2i(first_x + column, first_z + row)):
				refined_cells.append(Vector2i(column, row))
				continue
			var a := row * (columns + 1) + column
			var b := a + 1
			var c := a + columns + 1
			indices.append_array(PackedInt32Array([a, b, c, b, c + 1, c]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = vertex_colors
	arrays[Mesh.ARRAY_INDEX] = indices
	for cell: Vector2i in refined_cells:
		var patch: PackedFloat32Array = _bluff_patches[Vector2i(first_x, first_z) + cell]
		Bluff.mesh_cell(arrays, patch, Vector2(cell) * CELL, tile_origin, CELL, surface_at, _ground_color)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tile := MeshInstance3D.new()
	tile.name = "Tile_%d_%d" % [first_x, first_z]
	tile.mesh = mesh
	tile.material_override = material
	tile.position = Vector3(WEST + first_x * CELL, 0.0, NORTH + first_z * CELL)
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tile)
	if highest > -0.5:
		tile.create_trimesh_collision()
	return arrays[Mesh.ARRAY_INDEX].size() / 3


static func _ground_color(x: float, z: float, altitude: float) -> Color:
	var grove := 0.5 + 0.24 * sin(x * 0.019 + z * 0.010) + 0.26 * cos(z * 0.021 - x * 0.0061)
	var grass := Color("#44683c").lerp(Color("#7c914d"), grove)
	var sand := Color("#e8cb9d").lerp(Color("#c5ad7f"), grove * 0.6)
	var natural := grass.lerp(Color("#a2a488"), smoothstep(55.0, 120.0, altitude) * 0.53)
	var downtown := _hill(x, 80.0, 1150.0) * _hill(z, -330.0, 865.0)
	var dust := Color("#727f49").lerp(Color("#a2a070"), grove)
	natural = natural.lerp(dust, downtown * 0.58)
	var coast := coast_distance(x, z)
	var strand := _hill(x, 465.0, 465.0) * (1.0 - smoothstep(-1150.0, -1040.0, z))
	var vegetation := smoothstep(17.0, lerpf(61.0, 122.0, strand) + (grove - 0.5) * 23.0, coast)
	var color := sand.lerp(natural, vegetation)
	var rock_shelf := _hill(x, 710.0, 35.0) * _hill(coast, 52.0, 16.0) * grove
	var dune_grass := _hill(x, 309.0, 52.0) * _hill(coast, 80.0, 26.0)
	color = color.lerp(Color("#a3987a"), rock_shelf * 0.55)
	color = color.lerp(Color("#80874d"), dune_grass * (0.32 + 0.18 * grove))
	var ledge := smoothstep(18.0, 54.0, altitude) * (1.0 - smoothstep(40.0, 133.0, coast))
	color = color.lerp(Color("#9e9680"), ledge * 0.8)
	color.a = clampf(1.0 - vegetation - dune_grass * 0.28 + rock_shelf * 0.16, 0.0, 1.0)
	return color


static func _add_water(parent: Node3D) -> void:
	var water := MeshInstance3D.new()
	water.name = "LumaBayWater"
	var plane := PlaneMesh.new()
	plane.size = Vector2(28000.0, 28000.0)
	water.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter("panorama", Surfaces.SKY)
	material.set_shader_parameter("wave_field", preload("res://assets/surfaces/bay_wave_field.png"))
	material.set_shader_parameter("sky_offset", Surfaces.SKY_OFFSET)
	material.set_shader_parameter("sun_vector", Surfaces.SUN)
	water.material_override = material
	water.position.y = SEA_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)


static func set_mooring_contacts(parent: Node3D, contacts: PackedVector4Array) -> void:
	var water := parent.get_node("LumaBayWater") as MeshInstance3D
	var material := water.material_override as ShaderMaterial
	material.set_shader_parameter("moorings", contacts)


static func _hill(value: float, center: float, radius: float) -> float:
	var t := (value - center) / radius
	return exp(-t * t)


static func _smooth_min(a: float, b: float, corner: float) -> float:
	var t := maxf(corner - absf(a - b), 0.0) / corner
	return minf(a, b) - t * t * corner * 0.25
