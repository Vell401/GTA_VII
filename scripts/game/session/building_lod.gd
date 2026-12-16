extends RefCounted

## One cache per playable district. Only the game copy gains a distant
## sibling. Imported meshes, materials and collision children stay intact.
const MATTE := 0
const POLISHED := 1
const GLASS := 2

var _cache: Dictionary[ArrayMesh, ArrayMesh] = {}
var _finishes: Array[StandardMaterial3D] = [_finish(0.68, 0.04), _finish(0.28, 0.36), _finish(0.20, 0.10)]


class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func append(arrays: Array, color: Color, levels: Array, limit: float, stride: int) -> void:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tint := PackedColorArray()
		tint.resize(vertices.size())
		tint.fill(color)
		colors.append_array(tint)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		var offset := points.size()
		points.append_array(vertices)

		# Each imported LOD is an error in metres followed by packed indices.
		# The coarsest entries can collapse whole rows of glazing or a roof.
		var data := PackedByteArray()
		for i in range(0, levels.size(), 2):
			if float(levels[i]) > limit:
				break
			data = levels[i + 1]
		if not data.is_empty() and stride == 2:
			for i in range(0, data.size(), 2):
				indices.append(offset + data.decode_u16(i))
		else:
			var local: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if data.is_empty() else data.to_int32_array()
			if offset == 0:
				indices.append_array(local)
			else:
				for index: int in local:
					indices.append(offset + index)

	func commit(mesh: ArrayMesh, finish: StandardMaterial3D) -> void:
		if indices.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, finish)


func _init() -> void:
	_finishes[GLASS].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_finishes[GLASS].cull_mode = BaseMaterial3D.CULL_DISABLED


func attach(building: Node3D) -> void:
	var parts := building.find_children("*", "MeshInstance3D", true, false)
	if parts.size() != 1:
		return
	var original := parts[0] as MeshInstance3D
	var source := original.mesh as ArrayMesh
	if not source or source.get_surface_count() <= 3 or source.get_blend_shape_count() > 0:
		return
	if original.material_override or original.material_overlay or not original.visibility_parent.is_empty():
		return
	for i in original.get_surface_override_material_count():
		if original.get_surface_override_material(i):
			return
	if not _cache.has(source):
		_cache[source] = _merge(source)
	if not _cache[source]:
		return
	# The editor places a uniformly scaled root. Keep both siblings in its
	# local frame and scale the transition distance and hysteresis in metres.
	var scale_factor := building.basis.x.length()
	var distant := MeshInstance3D.new()
	distant.name = "DistantBuilding"
	distant.mesh = _cache[source]
	distant.transform = original.transform
	distant.visibility_range_begin = (200.0 + source.get_aabb().size.length() * 0.5) * scale_factor
	distant.visibility_range_begin_margin = 18.0 * scale_factor
	original.get_parent().add_child(distant)
	original.visibility_parent = original.get_path_to(distant)


static func _finish(roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _merge(source: ArrayMesh) -> ArrayMesh:
	var surfaces = source.get("_surfaces")
	if not surfaces is Array or surfaces.size() != source.get_surface_count():
		return null
	var batches: Array[Batch] = [Batch.new(), Batch.new(), Batch.new()]
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if not mat or source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return null
		# Without the texture a sign becomes a solid rectangle. Leave other
		# masked geometry (foliage, screens) on its authored material.
		if mat.resource_name.begins_with("Sign "):
			continue
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture:
			return null
		var arrays := source.surface_get_arrays(i)
		if arrays.is_empty() or arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_INDEX] == null:
			return null
		var group := POLISHED if mat.roughness < 0.41 else MATTE
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			group = GLASS
		# Architecture texture scans modulate the paint with a grey 199–255 mask.
		var color := mat.albedo_color.darkened(0.11) if mat.albedo_texture else mat.albedo_color
		var stride := RenderingServer.mesh_surface_get_format_index_stride(
				source.surface_get_format(i), source.surface_get_array_len(i))
		var levels: Array = surfaces[i].get("lods", [])
		if levels.size() % 2 != 0 or stride not in [2, 4]:
			return null
		batches[group].append(arrays, color, levels, 3.0 if group == MATTE else 1.5, stride)
	var mesh := ArrayMesh.new()
	for i in batches.size():
		batches[i].commit(mesh, _finishes[i])
	mesh.custom_aabb = source.get_aabb()
	return mesh if mesh.get_surface_count() else null
