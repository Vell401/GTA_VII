extends RefCounted

## Extend the existing pier shafts of a fixed module when placed above their cast footings.
const BASE := {"viaduct_rise_8": -.45, "viaduct_span_32": -8.45, "stack_interchange": -.45,
		"diamond_interchange": -.45, "clover_interchange": -.45, "trumpet_interchange": -.45,
		"avenue_ramp_4": -9.65, "northspan_approach": -9.65}
const PIER_MATERIAL := "Salt washed pier concrete"
const NODE_NAME := &"PierFoundations"
static var _sources := {}


static func bottom(id: String, placement_y: float) -> float:
	# Keep standard shafts with at least 16 cm of embedment in the -0.12 m pad.
	if not BASE.has(id) or placement_y + float(BASE[id]) <= -.279:
		return NAN
	return -.45 - placement_y


static func apply(instance: Node3D, id: String, placement_y: float, ghost_material: Material = null) -> void:
	var foot := bottom(id, placement_y)
	var old := instance.get_node_or_null(NodePath(NODE_NAME)) as MeshInstance3D
	if old:
		if is_finite(foot) and is_equal_approx(old.get_meta(&"bottom"), foot) and old.material_override == ghost_material:
			return
		old.free()
	if not is_finite(foot):
		return
	if not _sources.has(id):
		_sources[id] = _shaft_bottoms(instance, BASE[id])
	var source: Dictionary = _sources[id]
	if source.caps.is_empty():
		return
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(source.material)
	for pair: PackedVector3Array in source.edges.values():
		var a := pair[0]
		var b := pair[1]
		var low_a := Vector3(a.x, foot, a.z)
		var low_b := Vector3(b.x, foot, b.z)
		var normal := (b - a).cross(Vector3.UP).normalized()
		for p: Vector3 in [a, b, low_b, a, low_b, low_a]:
			_vertex(builder, p, normal)
	for p: Vector3 in source.caps:
		_vertex(builder, Vector3(p.x, foot, p.z), Vector3.DOWN)
	builder.index()
	builder.generate_tangents()
	var extension := MeshInstance3D.new()
	extension.name = NODE_NAME
	extension.set_meta(&"bottom", foot)
	extension.mesh = builder.commit()
	instance.add_child(extension)
	if ghost_material:
		extension.material_override = ghost_material
		extension.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var body := StaticBody3D.new()
	body.name = &"PierCollision"
	extension.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := extension.mesh.create_trimesh_shape()
	shape.backface_collision = true
	collision.shape = shape
	body.add_child(collision)


static func assign_owner(instance: Node3D, scene: Node3D) -> void:
	var extension := instance.get_node_or_null(NodePath(NODE_NAME))
	if extension:
		extension.owner = scene
		for node in extension.find_children("*", "", true, false):
			node.owner = scene


static func _shaft_bottoms(instance: Node3D, base: float) -> Dictionary:
	var meshes := instance.find_children("*", "MeshInstance3D", true, false)
	if instance is MeshInstance3D:
		meshes.append(instance)
	var edges := {}
	var caps := PackedVector3Array()
	var concrete: Material
	for node: MeshInstance3D in meshes:
		var frame := Transform3D.IDENTITY
		var child: Node = node
		while child != instance:
			if child is Node3D:
				frame = child.transform * frame
			child = child.get_parent()
		for i in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(i)
			if not material or material.resource_name != PIER_MATERIAL:
				continue
			concrete = material
			var data := node.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for j in range(0, indices.size(), 3):
				if (frame.basis * normals[indices[j]]).y > -.999:
					continue
				var a := frame * vertices[indices[j]]
				var b := frame * vertices[indices[j + 1]]
				var c := frame * vertices[indices[j + 2]]
				if maxf(absf(a.y - base), maxf(absf(b.y - base), absf(c.y - base))) > .002:
					continue
				caps.append_array(PackedVector3Array([a, b, c]))
				_outline_edge(edges, a, b)
				_outline_edge(edges, b, c)
				_outline_edge(edges, c, a)
	return {"edges": edges, "caps": caps, "material": concrete}


static func _outline_edge(edges: Dictionary, a: Vector3, b: Vector3) -> void:
	var p := Vector2i((Vector2(a.x, a.z) * 1000).round())
	var q := Vector2i((Vector2(b.x, b.z) * 1000).round())
	var reverse := Vector4i(q.x, q.y, p.x, p.y)
	if p != q and not edges.erase(reverse):
		edges[Vector4i(p.x, p.y, q.x, q.y)] = PackedVector3Array([a, b])


static func _vertex(builder: SurfaceTool, p: Vector3, normal: Vector3) -> void:
	var uv := Vector2(p.x if absf(normal.z) >= absf(normal.x) else p.z, -p.y)
	if normal.y < -.9:
		uv = Vector2(p.x, -p.z)
	builder.set_uv(uv / 3.2)
	builder.set_normal(normal)
	builder.add_vertex(p)
