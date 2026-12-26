extends RefCounted

const Surfaces := preload("res://scripts/world/surface_materials.gd")
const PAVING_SHADER := preload("res://shaders/paving_surface.gdshader")
const Park := preload("res://tools/surfaces/lawn_studies/park_tuft/variant.gd")
const Clover := preload("res://tools/surfaces/lawn_studies/clover_court/variant.gd")
const TRAIL := "worn_path"

const STYLES := {
	"concrete": {
		"name": "Тротуарный бетон", "color": Color("#c3b39a"),
		"finish": {
			"albedo_map": Surfaces.QUAY_CONCRETE, "normal_map": Surfaces.QUAY_CONCRETE_NORMAL,
			"tile_metres": 3.2, "roughness": .87, "normal_strength": .35,
			"slab_metres": Vector2(4.0, 2.0), "half_joint": Vector2(.014, .01),
			"slab_variation": .11,
		},
	},
	"brick": {
		"name": "Тёплый клинкер", "color": Color("#c58d72"),
		"finish": {
			"albedo_map": Surfaces.PAVING, "normal_map": Surfaces.PAVING_NORMAL,
			"tile_metres": 2.04, "roughness": .82, "normal_strength": .76, "contrast": 2.1,
			"herringbone": true, "slab_variation": .34,
		},
	},
	"stone": {
		"name": "Прибрежный камень", "color": Color("#9ca5a6"),
		"finish": {
			"albedo_map": preload("res://assets/surfaces/bluff_rock_albedo.jpg"),
			"normal_map": preload("res://assets/surfaces/bluff_rock_normal.jpg"),
			"tile_metres": 1.85, "roughness": .79, "normal_strength": .37,
			"slab_metres": Vector2(.84, .42), "half_joint": Vector2(.005, .005),
			"stagger": .5, "slab_variation": .28,
		},
	},
	"asphalt": {
		"name": "Асфальт двора", "color": Color("#656969"),
		"finish": {
			"albedo_map": preload("res://assets/surfaces/asphalt_albedo.jpg"),
			"normal_map": preload("res://assets/surfaces/asphalt_normal.jpg"),
			"tile_metres": 2.0, "roughness": .85, "normal_strength": .65, "contrast": 2.55,
			"scan_mean": .32, "weathering": .29,
			"aggregate_map": Surfaces.QUAY_CONCRETE, "aggregate_normal": Surfaces.QUAY_CONCRETE_NORMAL,
			"aggregate_metres": 1.2, "aggregate_amount": .94,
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
	"sand": {
		"name": "Пляжный песок", "color": Color("#d9c198"),
		"shader": preload("res://shaders/shore_sand.gdshader"),
		"finish": {
			"albedo_map": preload("res://assets/surfaces/sand_albedo.jpg"),
			"normal_map": preload("res://assets/surfaces/sand_normal.jpg"),
		},
	},
	"lawn": {
		"name": "Городской сквер", "color": Color("#82976c"),
	},
	"clover": {"name": "Клеверный двор", "color": Color("#58794d")},
	TRAIL: {"name": "Протоптанная тропа", "color": Color("#a58b6a")},
}

static var _materials: Dictionary[String, Material] = {}

static func is_lawn(id: String) -> bool:
	return id == "lawn" or id == "clover"


static func material_for(id: String) -> Material:
	if id == "lawn": return Park.ground_material()
	if id == "clover": return Clover.ground_material()
	if id == TRAIL: return null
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
