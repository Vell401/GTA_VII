extends RefCounted

const Pieces := preload("res://scripts/world/model_pieces.gd")


static func end_plate(surface: SurfaceTool, rail: Vector3, chine: Vector3, bilge: Vector3,
		keel: Vector3, paint: Color, bottom: Color) -> void:
	var center_rail := Vector3(keel.x, rail.y, rail.z)
	var center_chine := Vector3(keel.x, chine.y, chine.z)
	quad(surface, rail, center_rail, center_chine, chine, paint)
	quad(surface, chine, center_chine, keel, bilge, bottom)


static func quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	triangle(surface, a, b, c, tint)
	triangle(surface, a, c, d, tint)


static func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for vertex in [a, b, c]:
		surface.set_normal(normal)
		surface.set_color(tint)
		surface.add_vertex(vertex)
	for vertex in [a, c, b]:
		surface.set_normal(-normal)
		surface.set_color(tint)
		surface.add_vertex(vertex)


static func mesh(p: Pieces, surface: SurfaceTool, roughness := 0.77) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.metallic = .16
	material.roughness = roughness
	surface.set_material(material)
	var result := MeshInstance3D.new()
	result.mesh = surface.commit()
	p.group.add_child(result)


static func finish(p: Pieces, glazing: Array[Color]) -> void:
	p.finish()
	# Pieces batches the superstructure by colour. Keep those batches, but
	# drop the world-space plaster normal that would slide over a moving hull.
	for batch in p.group.get_children():
		if not batch is MultiMeshInstance3D:
			continue
		var shape := batch.multimesh.mesh as PrimitiveMesh
		var material := shape.material as StandardMaterial3D
		material.normal_enabled = false
		material.normal_texture = null
		material.uv1_triplanar = false
		material.uv1_world_triplanar = false
		if material.albedo_color in glazing:
			# These cabins have solid cores. Reflect the sky on opaque panes.
			material.albedo_color = material.albedo_color.darkened(.22)
			material.metallic = .43
			material.roughness = .18
			material.metallic_specular = .72
		else:
			material.metallic = .18
			material.roughness = .47
