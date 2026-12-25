@tool
extends EditorScenePostImport

## Bake static collision into the imported Godot scene. The portable GLB stays visual-only.
const MIN_FACE_AREA := .09 # Square metres.


func _post_import(scene: Node) -> Object:
	# Match the falloff of the district's street lamps. Only nearby workshops
	# need to cast moving shadows under the equipment.
	for light: Light3D in scene.find_children("*", "Light3D", true, false):
		light.distance_fade_enabled = true
		light.distance_fade_begin = 55.0
		light.distance_fade_shadow = 19.0
		light.distance_fade_length = 25.0
		if light is SpotLight3D:
			light.spot_attenuation = .88
			light.spot_angle_attenuation = .70
			light.light_specular = .62
			light.shadow_enabled = true
			light.shadow_bias = .055
	var meshes: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		meshes.append(scene)
	for instance: MeshInstance3D in meshes:
		var faces := PackedVector3Array()
		for i in instance.mesh.get_surface_count():
			var material := instance.mesh.surface_get_material(i)
			if material:
				var finish := material.resource_name
				# Alondra's painted joints and markings sit a few millimetres
				# above the continuous slab. Only the slab supports the player.
				if finish.begins_with("Alondra flush "):
					continue
				if finish.begins_with("Sign ") or finish.to_lower().ends_with("water"):
					continue
			var arrays := instance.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var surface := PackedVector3Array()
			surface.resize(indices.size())
			var structural := false
			for j in range(0, indices.size(), 3):
				var a := vertices[indices[j]]
				var b := vertices[indices[j + 1]]
				var c := vertices[indices[j + 2]]
				surface[j] = a
				surface[j + 1] = b
				surface[j + 2] = c
				# Keep complete curved and tiled surfaces whenever they share structural faces.
				# A material used solely on small fittings contributes no collision surface.
				if not structural and (b - a).cross(c - a).length_squared() >= 4 * MIN_FACE_AREA * MIN_FACE_AREA:
					structural = true
			if structural:
				faces.append_array(surface)
		if faces.is_empty():
			continue
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		var body := StaticBody3D.new()
		body.name = "Structure"
		instance.add_child(body)
		body.owner = scene
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		collider.owner = scene
	return scene
