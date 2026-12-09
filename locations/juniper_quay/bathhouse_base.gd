extends Node3D

const Concrete := preload("res://assets/surfaces/quay_concrete_albedo.jpg")


func _ready() -> void:
	# Footprint of the Palisade tank's ground slab, inset from the existing shell.
	var outline := PackedVector2Array()
	for i in range(-16, 17):
		var angle := PI * i / 32.0
		outline.append(Vector2(24.92 * sin(angle), -2.20 + 18.48 * cos(angle)))
	outline.append_array(PackedVector2Array([
		Vector2(24.92, -8.57), Vector2(22.12, -11.22),
		Vector2(-22.12, -11.22), Vector2(-24.92, -8.57),
	]))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var edge := (b - a).normalized()
		surface.set_normal(Vector3(-edge.y, 0, edge.x))
		for p: Vector3 in [Vector3(a.x, 0.02, a.y), Vector3(a.x, -3.2, a.y), Vector3(b.x, 0.02, b.y),
				Vector3(b.x, 0.02, b.y), Vector3(a.x, -3.2, a.y), Vector3(b.x, -3.2, b.y)]:
			surface.add_vertex(p)
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = Concrete
	stone.albedo_color = Color("#d0c2ab")
	stone.roughness = 0.91
	stone.uv1_scale = Vector3.ONE * 0.46
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	var base := MeshInstance3D.new()
	base.name = "ConcretePlinth"
	base.mesh = surface.commit()
	base.material_override = stone
	add_child(base)
