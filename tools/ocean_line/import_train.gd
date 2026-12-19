@tool
extends EditorScenePostImport

const MeshLods := preload("res://tools/mesh_lods.gd")
const CABIN_LAYER := 1 << 9


func _post_import(scene: Node) -> Object:
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://scripts/vehicles/enamel.gdshader")
	var trim := ShaderMaterial.new()
	trim.shader = preload("res://locations/ocean_line/interior.gdshader")
	var distant_trim := trim.duplicate() as ShaderMaterial
	distant_trim.set_shader_parameter("horizon", true)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://scripts/vehicles/open_windscreen.gdshader")
	glass.set_shader_parameter("roof_height", 2.92)
	var checked := {}
	for item: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if item.name == "Horizon":
			item.transform = Transform3D.IDENTITY
			item.visibility_range_begin = 104.
			item.visibility_range_begin_margin = 5.
		if item.name.ends_with("Interior"):
			item.layers |= CABIN_LAYER
			for z in [-2.42, 0., 2.42]:
				var light := OmniLight3D.new()
				light.name = "CabinLight%d" % item.get_child_count()
				light.light_cull_mask = CABIN_LAYER
				light.light_color = Color("#ffebc5")
				light.omni_range = 3.65
				light.light_energy = .83
				light.light_specular = .02
				light.distance_fade_enabled = true
				light.distance_fade_begin = 20.
				light.distance_fade_length = 9.
				light.position = Vector3(0, 2.69, z)
				item.add_child(light)
				light.owner = scene
		var mesh := item.mesh as ArrayMesh
		if checked.has(mesh):
			continue
		MeshLods.limit_error(mesh, .065, checked)
		for index in mesh.get_surface_count():
			var material := mesh.surface_get_material(index) as StandardMaterial3D
			match material.resource_name:
				"Paint":
					var c := material.albedo_color.srgb_to_linear()
					enamel.set_shader_parameter("parked_paint", Vector3(c.r, c.g, c.b))
					mesh.surface_set_material(index, enamel)
				"Trim":
					mesh.surface_set_material(index, distant_trim if item.name == "Horizon" else trim)
				"Glass":
					mesh.surface_set_material(index, glass)
	return scene
