extends RefCounted

## Shared by the generated lamp and signal branches of one live network.
## The visible meshes, controller material overrides and editor selection
## targets stay intact. Exports instantiate the source fixtures separately.
const CACHE := &"fixture_shadow_meshes"
const LENS := "res://shaders/street_lamp_lens.gdshader"
var _meshes: Dictionary[ArrayMesh, ArrayMesh] = {}


## The fixture itself owns the extra render instance. No extra scene node,
## processing loop or per-frame traversal of the installed fixtures.
class Caster extends MeshInstance3D:
	var shadow_mesh: ArrayMesh
	var shadow_instance := RID()

	func install(model: ArrayMesh) -> void:
		shadow_mesh = model
		set_notify_transform(true)
		if is_inside_tree():
			_create_instance()

	func _enter_tree() -> void:
		_create_instance()

	func _create_instance() -> void:
		if not shadow_mesh or shadow_instance.is_valid():
			return
		shadow_instance = RenderingServer.instance_create2(shadow_mesh.get_rid(), get_world_3d().scenario)
		RenderingServer.instance_geometry_set_cast_shadows_setting(shadow_instance,
				RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		RenderingServer.instance_geometry_set_visibility_range(shadow_instance, visibility_range_begin,
				visibility_range_end, visibility_range_begin_margin, visibility_range_end_margin,
				RenderingServer.VISIBILITY_RANGE_FADE_DISABLED)
		RenderingServer.instance_geometry_set_lod_bias(shadow_instance, lod_bias)
		RenderingServer.instance_set_layer_mask(shadow_instance, layers)
		RenderingServer.instance_set_transform(shadow_instance, global_transform)
		RenderingServer.instance_set_visible(shadow_instance, is_visible_in_tree())
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _notification(what: int) -> void:
		if not shadow_instance.is_valid():
			return
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			RenderingServer.instance_set_transform(shadow_instance, global_transform)
		elif what == NOTIFICATION_VISIBILITY_CHANGED:
			RenderingServer.instance_set_visible(shadow_instance, is_visible_in_tree())

	func _exit_tree() -> void:
		if shadow_instance.is_valid():
			RenderingServer.free_rid(shadow_instance)
			shadow_instance = RID()
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


static func for_network(network: Node3D) -> RefCounted:
	if not network.has_meta(CACHE):
		network.set_meta(CACHE, new())
	return network.get_meta(CACHE)


func attach(source: MeshInstance3D) -> void:
	if source.get_script() or source.material_override or source.material_overlay:
		return
	if source.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or not source.visibility_parent.is_empty():
		return
	var mesh := source.mesh as ArrayMesh
	if not mesh or mesh.get_surface_count() < 3:
		return
	if not _meshes.has(mesh):
		_meshes[mesh] = _combine(mesh)
	if not _meshes[mesh]:
		return
	source.set_script(Caster)
	(source as Caster).install(_meshes[mesh])


## Each imported surface can switch its own index buffer at a different
## screen error. Merge their sorted breakpoints, keeping the exact indices
## that the individual surfaces would select at each transition.
static func _combine(mesh: ArrayMesh) -> ArrayMesh:
	var data: Array = mesh.get("_surfaces")
	var masked := []
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var changes := {}
	var active: Array[PackedInt32Array] = []
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if mat is BaseMaterial3D:
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				masked.append(data[i])
				continue
			if mat.cull_mode != BaseMaterial3D.CULL_BACK:
				return null
		elif not (mat is ShaderMaterial and mat.shader and mat.shader.resource_path == LENS):
			return null
		if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return null
		var arrays := mesh.surface_get_arrays(i)
		if arrays.is_empty() or arrays[Mesh.ARRAY_NORMAL] == null:
			return null
		var start := points.size()
		points.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		var base := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] == null:
			base = PackedInt32Array(range(start, points.size()))
		else:
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				base.append(start + index)
		var slot := active.size()
		active.append(base)
		var levels: Array = data[i].get("lods", [])
		var stride := RenderingServer.mesh_surface_get_format_index_stride(
				mesh.surface_get_format(i), mesh.surface_get_array_len(i))
		if levels.size() % 2 or (not levels.is_empty() and stride not in [2, 4]):
			return null
		for j in range(0, levels.size(), 2):
			var bytes: PackedByteArray = levels[j + 1]
			var reduced := PackedInt32Array()
			for k in range(0, bytes.size(), stride):
				reduced.append(start + (bytes.decode_u16(k) if stride == 2 else bytes.decode_u32(k)))
			changes.get_or_add(levels[j], {})[slot] = reduced
	if active.size() < 2:
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _join(active)
	var lods := {}
	var thresholds := changes.keys()
	thresholds.sort()
	for threshold: float in thresholds:
		for slot: int in changes[threshold]:
			active[slot] = changes[threshold][slot]
		lods[threshold] = _join(active)
	var result := ArrayMesh.new()
	if not masked.is_empty():
		result.set("_surfaces", masked)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	result.custom_aabb = mesh.get_aabb()
	return result


static func _join(surfaces: Array[PackedInt32Array]) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for surface in surfaces:
		indices.append_array(surface)
	return indices
