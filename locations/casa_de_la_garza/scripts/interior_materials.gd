extends RefCounted

const Surface := preload("res://scripts/world/surface_materials.gd")
const Projected := preload("res://locations/casa_de_la_garza/scripts/interior_surface.gdshader")
const ROOT := "res://locations/casa_de_la_garza/art/finishes/"


static func _project(e: Node3D, key: String, diffuse: Texture2D, normal: Texture2D,
		rough: Texture2D, tint: String, scale_m: Vector2, response: Vector2,
		strength: float, exposure := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Projected
	mat.set_shader_parameter("colour_map", diffuse)
	mat.set_shader_parameter("relief_map", normal)
	if rough:
		mat.set_shader_parameter("rough_map", rough)
	mat.set_shader_parameter("origin", e.global_position)
	mat.set_shader_parameter("stain", Color(tint))
	mat.set_shader_parameter("repeat_per_metre", scale_m)
	mat.set_shader_parameter("finish", response)
	mat.set_shader_parameter("relief", strength)
	mat.set_shader_parameter("brightness", exposure)
	e.materials[key] = mat
	return mat


static func _scan(e: Node3D, key: String, name: String, scale_m: Vector2, tint: String,
		response: Vector2, strength: float, exposure := 1.0) -> void:
	_project(e, key, load(ROOT+name+"_albedo.jpg"), load(ROOT+name+"_normal.jpg"),
		load(ROOT+name+"_roughness.jpg"), tint, scale_m, response, strength, exposure)


static func _plain(e: Node3D, key: String, tint: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint)
	material.roughness = rough
	material.metallic = metal
	e.materials[key] = material
	return material


static func install(e: Node3D) -> void:
	_scan(e,"parquet","parquet",Vector2(0.43,0.43),"#fae3c9",Vector2(0.21,0.56),0.52,1.25)
	_scan(e,"cotto","cotto",Vector2(0.31,0.31),"#fff0dd",Vector2(0.52,0.83),0.62,2.4)
	e.materials["cotto"].set_shader_parameter("saturation",0.51)
	_scan(e,"oak","joinery",Vector2(0.43,0.76),"#ead4bd",Vector2(0.25,0.55),0.43)
	_scan(e,"walnut","joinery",Vector2(0.54,0.85),"#93603f",Vector2(0.19,0.52),0.46)
	_scan(e,"marble","marble",Vector2(0.60,0.60),"#fff7e7",Vector2(0.12,0.36),0.24,1.3)
	_scan(e,"hide","leather",Vector2(2.4,2.4),"#f3d9b2",Vector2(0.29,0.59),0.82,1.42)
	var stone := _project(e,"garage_screed",Surface.QUAY_CONCRETE,Surface.QUAY_CONCRETE_NORMAL,
		null,"#afafa5",Vector2(0.34,0.34),Vector2(0.64,0.85),0.24,1.24)
	stone.set_shader_parameter("industrial",true)
	_project(e,"lab_screed",Surface.QUAY_CONCRETE,Surface.QUAY_CONCRETE_NORMAL,null,
		"#889593",Vector2(0.67,0.67),Vector2(0.46,0.65),0.29).set_shader_parameter("industrial",true)
	for pair: Array in [["lime","#ebe1c9"],["bath_lime","#cdd3bd"],["smoke","#adb4ad"]]:
		_project(e,pair[0],Surface.PLASTER,Surface.PLASTER_NORMAL,null,pair[1],
			Vector2(0.63,0.63),Vector2(0.65,0.84),0.83).set_shader_parameter("plaster",true)
	var tile := _project(e,"flor_azul",preload("res://locations/casa_de_la_garza/art/azulejo.png"),
		Surface.PLASTER_NORMAL,null,"#fff9ed",Vector2(1.08,1.08),Vector2(0.24,0.34),0.12)
	tile.set_shader_parameter("brightness",1.04)
	_plain(e,"bronze","#a58652",0.30,0.72)
	_plain(e,"patina","#3b6058",0.42,0.48)
	_plain(e,"ivory_glaze","#f2ead5",0.20)
	_plain(e,"blue_glaze","#1f485b",0.20)
	_plain(e,"edge_oil","#554539",0.63)
	_plain(e,"bay_line","#b9a36b",0.78)
	var pane := _plain(e,"casement_glass","#bcced1",0.08)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color.a = 0.085
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
