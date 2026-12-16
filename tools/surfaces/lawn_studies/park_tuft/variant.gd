extends RefCounted

const Scatter := preload("res://tools/surfaces/lawn_studies/scatter.gd")
const BED_DETAIL := preload("res://assets/surfaces/courtyard_turf_blades.png")
const TURF_SHADER := preload("res://tools/surfaces/lawn_studies/park_tuft/turf.gdshader")
const DENSITY := 112.0
const CROWN_RADIUS := .147
const EDGE_CLEARANCE := .031
const DETAIL_RANGE := 20.0
const LEAF_COUNT := 8
# Progress along the ground, height, and width of each cross-section.
const LEAF_PROFILE: Array[Vector3] = [
	Vector3(.00, .00, .31), Vector3(.10, .45, .83), Vector3(.36, .84, 1.0),
	Vector3(.70, 1.0, .80), Vector3(1.0, .89, .35),
]

static var _sod: ShaderMaterial
static var _tuft: ArrayMesh
static var _tile_blades: ShaderMaterial
static var _growth: FastNoiseLite


static func ground_material() -> ShaderMaterial:
	if _sod == null:
		_prepare()
	return _sod


static func apply(patch: MeshInstance3D, row: Dictionary) -> void:
	patch.set_surface_override_material(0, ground_material())
	var clusters := Scatter.scatter_cover(patch, row, _tuft, DENSITY, EDGE_CLEARANCE, 4817,
			_coverage, Scatter.DEFAULT_CANDIDATE_LIMIT, DETAIL_RANGE, CROWN_RADIUS)
	for i in clusters.size():
		clusters[i].name = "ParkGrassTufts" if i == 0 else "ParkGrassTufts_%02d" % i
		# The dark sward fills the contacts. Thin blades still receive the tree shadows.
		clusters[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if clusters[i].visibility_range_end > 0.0:
			clusters[i].material_override = _tile_blades


static func _prepare() -> void:
	var shader := TURF_SHADER
	_sod = ShaderMaterial.new()
	_sod.shader = shader
	_sod.set_shader_parameter("bed_detail", BED_DETAIL)
	_sod.set_shader_parameter("sward_dark", Color("#455643"))
	_sod.set_shader_parameter("sward_light", Color("#657659"))
	_sod.set_shader_parameter("soil_dark", Color("#493e31"))
	_sod.set_shader_parameter("soil_light", Color("#675844"))
	var leaves := _sod.duplicate() as ShaderMaterial
	leaves.set_shader_parameter("raised_blades", true)
	leaves.set_shader_parameter("leaf_root", Color("#43563f"))
	leaves.set_shader_parameter("leaf_sage", Color("#718b6b"))
	leaves.set_shader_parameter("leaf_olive", Color("#808f6b"))
	_tile_blades = leaves.duplicate() as ShaderMaterial
	_tile_blades.set_shader_parameter("blade_detail_range", DETAIL_RANGE)
	_tuft = _build_tuft(leaves)

	_growth = FastNoiseLite.new()
	_growth.seed = 4817
	_growth.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_growth.fractal_type = FastNoiseLite.FRACTAL_NONE
	_growth.frequency = .53


static func _coverage(world: Vector2) -> float:
	return lerpf(.70, .97, smoothstep(-.55, .55, _growth.get_noise_2dv(world)))


static func _build_tuft(material: Material) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(material)
	var rng := RandomNumberGenerator.new()
	rng.seed = 821425
	for blade in LEAF_COUNT:
		var yaw := float(blade) / LEAF_COUNT * TAU + rng.randf_range(-.34, .34)
		var forward := Vector3(cos(yaw), 0.0, sin(yaw))
		var across := Vector3(-forward.z, 0.0, forward.x)
		var upright := float(blade % 3 == 1)
		var root := forward * rng.randf_range(.004, .023) + across * rng.randf_range(-.009, .009)
		var reach := rng.randf_range(.074, .109) - .033 * upright
		var rise := rng.randf_range(.049, .060) + .015 * upright
		var width := rng.randf_range(.011, .017) - .002 * upright
		var curve := rng.randf_range(-.016, .016)
		var roll := rng.randf_range(-.32, .32)
		var tone := rng.randf()
		for i in LEAF_PROFILE.size():
			var part: Vector3 = LEAF_PROFILE[i]
			var arc := float(i) / float(LEAF_PROFILE.size() - 1)
			var center := root + forward * reach * part.x + across * curve * part.x * part.x
			center.y = rise * part.y - .002
			var side := across.rotated(forward, roll * (.36 + .64 * arc))
			var normal := Vector3.UP - forward * lerpf(.55, .14, arc)
			for edge: float in [-1.0, 1.0]:
				mesh.set_uv(Vector2(arc, edge))
				mesh.set_uv2(Vector2(tone, upright))
				mesh.set_normal((normal + across * (.19 * edge)).normalized())
				mesh.add_vertex(center + side * (.5 * width * part.z * edge))
		for i in range(LEAF_PROFILE.size() - 1):
			var start := 2 * (blade * LEAF_PROFILE.size() + i)
			for offset: int in [0, 2, 1, 1, 2, 3]:
				mesh.add_index(start + offset)
	return mesh.commit()
