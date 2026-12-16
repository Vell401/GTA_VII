@tool
extends EditorScenePostImport

const SOLID_MATERIALS := ["Fine charcoal road aggregate", "Paved asphalt shoulder", "Broom finished pedestrian concrete",
		"Pale precast edge", "Salt washed pier concrete", "Sea green box girder steel", "Galvanized rail caps",
		"Harbor clay pavers", "Compacted park gravel"]
const TIDAL_WATER := preload("res://locations/juniper_quay/harbor_water.gdshader")


func _post_import(scene: Node) -> Object:
	var file := FileAccess.open(get_source_file(), FileAccess.READ)
	file.seek(12)
	var length := file.get_32()
	file.get_32()
	var document: Dictionary = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	var extras: Dictionary = document.scenes[int(document.scene)].extras
	scene.set_meta("road_id", extras.id)
	var ports := Node3D.new()
	ports.name = "Ports"
	scene.add_child(ports)
	ports.owner = scene
	for port: Dictionary in extras.ports:
		var marker := Marker3D.new()
		marker.name = "Port%d" % (ports.get_child_count() + 1)
		marker.position = Vector3(port.at[0], port.at[1], port.at[2])
		marker.rotation.y = atan2(-float(port.out[1]), float(port.out[0]))
		marker.set_meta("profile", port.profile)
		if port.has("mate"):
			marker.set_meta("mate", port.mate)
		ports.add_child(marker)
		marker.owner = scene

	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		meshes.append(scene)
	for instance: MeshInstance3D in meshes:
		var faces := PackedVector3Array()
		for i in instance.mesh.get_surface_count():
			var material := instance.mesh.surface_get_material(i) as Material
			if material and material.resource_name == "Northspan tidal water":
				var water := ShaderMaterial.new()
				water.shader = TIDAL_WATER
				water.resource_name = material.resource_name
				water.set_shader_parameter("shore_water", true)
				instance.set_surface_override_material(i, water)
				continue
			if not material or material.resource_name not in SOLID_MATERIALS:
				continue
			var arrays := instance.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for j in range(0, indices.size(), 3):
				var a := verts[indices[j]]
				var b := verts[indices[j + 1]]
				var c := verts[indices[j + 2]]
				# Vertical end caps would put an interior wall across the joint of two tiles.
				if not _end_cap(a, b, c, ports):
					faces.append(a)
					faces.append(b)
					faces.append(c)
		if not faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(faces)
			shape.backface_collision = true
			var body := StaticBody3D.new()
			body.name = "RoadCollision"
			instance.add_child(body)
			body.owner = scene
			var collision := CollisionShape3D.new()
			collision.shape = shape
			body.add_child(collision)
			collision.owner = scene
	return scene


func _end_cap(a: Vector3, b: Vector3, c: Vector3, ports: Node3D) -> bool:
	for port: Node3D in ports.get_children():
		var axis := port.basis.x
		if absf((a - port.position).dot(axis)) < .0005 and absf((b - port.position).dot(axis)) < .0005 and absf((c - port.position).dot(axis)) < .0005:
			return true
	return false
