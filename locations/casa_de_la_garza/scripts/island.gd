extends Node3D

## Same villa as the standalone visit. On the island the city owns the
## surrounding soil and the clock. The excavation moves with the building.
const EstateSite := preload("res://locations/casa_de_la_garza/scripts/site.gd")
var _city_light: Node3D
var _gate_lit := false


func _ready() -> void:
	var earth := StandardMaterial3D.new()
	earth.roughness = .97
	earth.vertex_color_use_as_albedo = true
	earth.vertex_color_is_srgb = true
	EstateSite.build_cut(self, earth, _soil)
	get_parent().ready.connect(_sync_gate, CONNECT_ONE_SHOT)


func _sync_gate() -> void:
	for host: Node3D in get_tree().get_nodes_in_group(&"coastal_light_host"):
		if host.get_world_3d() == get_world_3d():
			_city_light = host
			_gate_lit = host.evening
			break
	get_parent().set_evening(_gate_lit)


func _process(_delta: float) -> void:
	if is_instance_valid(_city_light) and _city_light.evening != _gate_lit:
		_gate_lit = _city_light.evening
		get_parent().set_evening(_gate_lit)


static func _soil(_x: float, _z: float, height: float) -> Color:
	return Color("#493533").lerp(Color("#977b5c"), smoothstep(EstateSite.BED, EstateSite.GRADE, height))
