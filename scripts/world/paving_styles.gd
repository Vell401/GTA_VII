extends RefCounted

const Surfaces := preload("res://scripts/world/surface_materials.gd")
const PAVING_SHADER := preload("res://shaders/paving_surface.gdshader")

const STYLES := {
	"concrete": {
		"name": "Тротуарный бетон", "color": Color("#c3b39a"),
		"finish": {
			"albedo_map": Surfaces.QUAY_CONCRETE, "normal_map": Surfaces.QUAY_CONCRETE_NORMAL,
			"tile_metres": 3.2, "roughness": .89, "normal_strength": .28,
			"slab_metres": Vector2(4.0, 2.0), "half_joint": Vector2(.014, .01),
		},
	},
	"brick": {
		"name": "Тёплый клинкер", "color": Color("#c58d72"),
		"finish": {
			"albedo_map": Surfaces.PAVING, "normal_map": Surfaces.PAVING_NORMAL,
			"tile_metres": 2.04, "roughness": .91, "normal_strength": .55, "contrast": 2.1,
		},
	},
	"stone": {
		"name": "Прибрежный камень", "color": Color("#9ca5a6"),
		"finish": {
			"albedo_map": preload("res://assets/surfaces/bluff_rock_albedo.jpg"),
			"normal_map": preload("res://assets/surfaces/bluff_rock_normal.jpg"),
			"tile_metres": 1.85, "roughness": .81, "normal_strength": .34,
			"slab_metres": Vector2(.84, .42), "half_joint": Vector2(.005, .005),
			"stagger": .5, "slab_variation": .23,
		},
	},
	"asphalt": {
		"name": "Асфальт двора", "color": Color("#484e50"),
		"finish": {
			"albedo_map": preload("res://assets/surfaces/asphalt_albedo.jpg"),
			"normal_map": preload("res://assets/surfaces/asphalt_normal.jpg"),
			"tile_metres": 2.0, "roughness": .91, "normal_strength": .48, "contrast": 1.6,
			"aggregate_map": Surfaces.QUAY_CONCRETE, "aggregate_normal": Surfaces.QUAY_CONCRETE_NORMAL,
			"aggregate_metres": 1.2, "aggregate_amount": .55,
		},
	},
	"gravel": {
		"name": "Гравийная дорожка", "color": Color("#c2a678"),
		"finish": {
			"albedo_map": preload("res://assets/surfaces/sand_albedo.jpg"),
			"normal_map": preload("res://assets/surfaces/sand_normal.jpg"),
			"tile_metres": 1.35, "roughness": .97, "normal_strength": .82, "contrast": 1.8,
			"aggregate_map": Surfaces.QUAY_CONCRETE, "aggregate_normal": Surfaces.QUAY_CONCRETE_NORMAL,
			"aggregate_metres": 2.6, "aggregate_amount": 1.8,
		},
	},
	"lawn": {
		"name": "Газон", "color": Color("#63885c"),
		"shader": preload("res://shaders/courtyard_turf.gdshader"),
		"finish": {
			"albedo_map": preload("res://assets/surfaces/grass_albedo.jpg"),
			"normal_map": preload("res://assets/surfaces/grass_normal.jpg"),
			"blade_map": preload("res://assets/surfaces/courtyard_turf_blades.png"),
			"soil_map": preload("res://assets/surfaces/sand_albedo.jpg"),
		},
	},
}

static var _materials: Dictionary[String, Material] = {}


static func material_for(id: String) -> Material:
	if not STYLES.has(id):
		id = "concrete"
	if not _materials.has(id):
		var style: Dictionary = STYLES[id]
		var material := ShaderMaterial.new()
		material.resource_name = style.name
		material.shader = style.get("shader", PAVING_SHADER)
		material.set_shader_parameter("tint", style.color)
		for parameter: String in style.finish:
			material.set_shader_parameter(parameter, style.finish[parameter])
		_materials[id] = material
	return _materials[id]
