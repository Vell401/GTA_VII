extends RefCounted

const STREET_SURFACE := preload("res://shaders/street_surface.gdshader")
const ROAD_MARKING := preload("res://shaders/road_marking.gdshader")
const PUBLIC_PAVING := preload("res://shaders/public_paving.gdshader")
const DOCK_TIMBER := preload("res://shaders/dock_timber.gdshader")
const ASPHALT := preload("res://assets/surfaces/asphalt_albedo.jpg")
const ASPHALT_NORMAL := preload("res://assets/surfaces/asphalt_normal.jpg")
const PAVING := preload("res://assets/surfaces/paving_albedo.jpg")
const PAVING_NORMAL := preload("res://assets/surfaces/paving_normal.jpg")
const PLASTER := preload("res://assets/surfaces/plaster_albedo.jpg")
const PLASTER_NORMAL := preload("res://assets/surfaces/plaster_normal.jpg")
const BLUFF_ROCK := preload("res://assets/surfaces/bluff_rock_albedo.jpg")
const BLUFF_NORMAL := preload("res://assets/surfaces/bluff_rock_normal.jpg")
const BRICK := preload("res://assets/surfaces/town_brick_albedo.jpg")
const BRICK_NORMAL := preload("res://assets/surfaces/town_brick_normal.jpg")
const DOCK_WOOD := preload("res://assets/surfaces/dock_wood_albedo.jpg")
const DOCK_WOOD_NORMAL := preload("res://assets/surfaces/dock_wood_normal.jpg")
const QUAY_CONCRETE := preload("res://assets/surfaces/quay_concrete_albedo.jpg")
const QUAY_CONCRETE_NORMAL := preload("res://assets/surfaces/quay_concrete_normal.jpg")
const SAND := preload("res://assets/surfaces/sand_albedo.jpg")
const SAND_NORMAL := preload("res://assets/surfaces/sand_normal.jpg")
const GRASS := preload("res://assets/surfaces/grass_albedo.jpg")
const GRASS_NORMAL := preload("res://assets/surfaces/grass_normal.jpg")
const SKY := preload("res://assets/sky/coastal_sky.hdr")
const SKY_OFFSET := 0.21
const SUN := Vector3(-0.695, 0.365, -0.619)


static func road(kind: String, tint: Color) -> Material:
	match kind:
		"sidewalk":
			var walkway := surface(tint, QUAY_CONCRETE, QUAY_CONCRETE_NORMAL, 0.81, 0.32, 0.55)
			walkway.set_shader_parameter("concrete_walk", true)
			return walkway
		"promenade":
			return surface(tint, PAVING, PAVING_NORMAL, 0.49, 0.45, 0.65)
		"trail":
			var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
			var sand_tint := tint.darkened(0.14) if compatibility else tint
			return surface(sand_tint, SAND, SAND_NORMAL, 0.38, 0.47, 0.57)
		"street", "avenue", "service", "highway", "ramp":
			var pavement := surface(tint, ASPHALT, ASPHALT_NORMAL, 0.62, 0.52, 0.74)
			pavement.set_shader_parameter("carriageway", true)
			pavement.set_shader_parameter("rough", 0.84)
			return pavement
		"white", "yellow":
			return road_marking(tint)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.88
	if kind in ["curb", "structure", "rail"]:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		triplanar_normal(material, PLASTER_NORMAL, 0.45, 0.32)
	if kind == "planting_soil":
		triplanar_normal(material, SAND_NORMAL, 0.86, 0.38)
	if kind == "cast_iron":
		material.roughness = 0.76
		material.metallic = 0.32
	return material


static func road_marking(tint := Color.WHITE, vertex_tint := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ROAD_MARKING
	material.set_shader_parameter("aggregate_map", ASPHALT)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("vertex_tint", vertex_tint)
	return material


static func plazas() -> ShaderMaterial:
	var material := surface(Color.WHITE, PAVING, PAVING_NORMAL, 0.49, 0.46, 0.63)
	material.set_shader_parameter("vertex_tint", true)
	return material


static func public_paving(stone_scale: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PUBLIC_PAVING
	material.set_shader_parameter("stone_scale", stone_scale)
	material.set_shader_parameter("stone_map", QUAY_CONCRETE)
	material.set_shader_parameter("stone_normal", QUAY_CONCRETE_NORMAL)
	return material


static func timber(rotated := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = DOCK_TIMBER
	material.set_shader_parameter("grain_map", DOCK_WOOD)
	material.set_shader_parameter("grain_normal", DOCK_WOOD_NORMAL)
	material.set_shader_parameter("rotate_boards", rotated)
	return material


static func painted_prop(material: StandardMaterial3D) -> void:
	triplanar_normal(material, PLASTER_NORMAL, 0.64, 0.36)


static func triplanar_normal(material: StandardMaterial3D, image: Texture2D, scale_value: float, depth: float) -> void:
	material.uv1_scale = Vector3.ONE * scale_value
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.normal_enabled = true
	material.normal_texture = image
	material.normal_scale = depth


static func surface(tint: Color, image: Texture2D, normal: Texture2D,
		frequency: float, depth: float, detail: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = STREET_SURFACE
	material.set_shader_parameter("diffuse_map", image)
	material.set_shader_parameter("normal_map", normal)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("texel_scale", frequency)
	material.set_shader_parameter("normal_depth", depth)
	material.set_shader_parameter("tone_detail", detail)
	return material
