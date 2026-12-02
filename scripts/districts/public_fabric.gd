extends RefCounted

const Pieces := preload("res://scripts/world/landmarks.gd").Pieces


static func awning(p: Pieces, at: Vector3, outward: Vector3, width: float,
		reach: float, drop: float, palette: Array[Color], sections: int, hem_drop := 0.24) -> void:
	var cloth: SurfaceTool
	if p.group.has_meta("public_cloth"):
		cloth = p.group.get_meta("public_cloth")
	if cloth == null:
		cloth = SurfaceTool.new()
		cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
		p.group.set_meta("public_cloth", cloth)
	var lateral := outward.cross(Vector3.UP)
	for stripe in sections:
		var left := width * (float(stripe) / sections - 0.5)
		var right := left + width / sections
		var tint := palette[stripe % palette.size()]
		for row in 5:
			var near := float(row) / 5.0
			var far := float(row + 1) / 5.0
			var a := _canopy(at, outward, lateral, left, reach, drop, near)
			var b := _canopy(at, outward, lateral, right, reach, drop, near)
			var c := _canopy(at, outward, lateral, left, reach, drop, far)
			var d := _canopy(at, outward, lateral, right, reach, drop, far)
			quad(cloth, a, b, d, c, tint)
		var edge := _canopy(at, outward, lateral, left, reach, drop, 1.0)
		var end := edge + lateral * (right - left)
		var hem := (edge + end) * 0.5 - Vector3.UP * hem_drop
		triangle(cloth, edge, end, hem, tint.darkened(0.10))
	for side: float in [-0.5, 0.5]:
		var rail := at + lateral * width * side
		p.beam(rail - Vector3.UP * 0.52, rail + outward * reach - Vector3.UP * drop, 0.065,
			Color("#253e43"))
	var edge := at + outward * reach - Vector3.UP * drop
	p.beam(edge - lateral * width * 0.5, edge + lateral * width * 0.5, 0.037,
		palette[0].darkened(0.24))


static func finish(p: Pieces) -> void:
	if p.group.has_meta("public_cloth"):
		mesh(p, p.group.get_meta("public_cloth"))
		p.group.remove_meta("public_cloth")


static func _canopy(at: Vector3, outward: Vector3, lateral: Vector3, across: float,
		reach: float, drop: float, t: float) -> Vector3:
	return at + lateral * across + outward * reach * t - Vector3.UP * (drop * t - sin(t * PI) * 0.13)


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
	material.roughness = roughness
	surface.set_material(material)
	var result := MeshInstance3D.new()
	result.mesh = surface.commit()
	p.group.add_child(result)
