extends RefCounted

## Statistics describe the selected model. Index counts include its instances,
## while shared mesh buffers, materials and textures each own their storage once.
var triangle_counts: Array[int] = [0]
var vertices := 0
var mesh_count := 0
var material_count := 0
var texture_count := 0
var mesh_bytes := 0
var texture_bytes := 0
var unknown_textures := 0
var source_bytes := -1
var source_path := ""

var _nodes: Dictionary[GeometryInstance3D, Resource] = {}
var _surfaces: Dictionary[Mesh, Array] = {}
var _stored_meshes := {}
var _materials := {}
var _textures := {}
var _blocks := {}


func inspect(model: Node3D, source: String) -> void:
	source_path = source
	if FileAccess.file_exists(source):
		var file := FileAccess.open(source, FileAccess.READ)
		if file:
			source_bytes = file.get_length()
	var uses: Dictionary[Mesh, int] = {}
	var batches := {}
	for node: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh
		var copies := 1
		if node is MeshInstance3D and node.mesh:
			mesh = node.mesh
			_nodes[node] = mesh
			for i in node.get_surface_override_material_count():
				_read_material(node.get_surface_override_material(i))
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var batch: MultiMesh = node.multimesh
			mesh = batch.mesh
			_nodes[node] = batch
			copies = batch.instance_count if batch.visible_instance_count < 0 else batch.visible_instance_count
			if not batches.has(batch):
				batches[batch] = true
				var floats := 12 if batch.transform_format == MultiMesh.TRANSFORM_3D else 8
				floats += 4 * (int(batch.use_colors) + int(batch.use_custom_data))
				mesh_bytes += 4 * floats * batch.instance_count
		else:
			continue
		uses[mesh] = uses.get(mesh, 0) + copies
		_read_material(node.material_override)
		_read_material(node.material_overlay)
	mesh_count = uses.size()
	for mesh: Mesh in uses:
		_read_mesh(mesh, uses[mesh])
	material_count = _materials.size()
	texture_count = _textures.size()


func _read_mesh(mesh: Mesh, copies: int) -> void:
	var descriptions: Array[Dictionary] = []
	var has_lods := false
	var count_bytes := not _stored_meshes.has(mesh)
	_stored_meshes[mesh] = true
	for i in mesh.get_surface_count():
		var raw := RenderingServer.mesh_get_surface(mesh.get_rid(), i)
		var count: int = raw.vertex_count
		var base_count: int = raw.get("index_count", count)
		var lods: Array = raw.get("lods", [])
		var stride := RenderingServer.mesh_surface_get_format_index_stride(raw.format, count)
		var levels: Array[int] = [_triangles(raw.primitive, base_count)]
		var indices: Array[PackedByteArray] = []
		for lod: Dictionary in lods:
			var data: PackedByteArray = lod.index_data
			indices.append(data)
			levels.append(_triangles(raw.primitive, data.size() / stride))
		descriptions.append({"primitive": raw.primitive, "format": raw.format, "stride": stride, "indices": indices})
		has_lods = has_lods or not indices.is_empty()
		vertices += count * copies
		while triangle_counts.size() < levels.size():
			triangle_counts.append(triangle_counts.back())
		for level in triangle_counts.size():
			triangle_counts[level] += levels[mini(level, levels.size() - 1)] * copies
		if count_bytes:
			mesh_bytes += _buffer_bytes(raw)
		_read_material(mesh.surface_get_material(i))
	if has_lods:
		_surfaces[mesh] = descriptions
	if mesh is ArrayMesh and mesh.shadow_mesh and not _stored_meshes.has(mesh.shadow_mesh):
		var shadow: Mesh = mesh.shadow_mesh
		_stored_meshes[shadow] = true
		for i in shadow.get_surface_count():
			mesh_bytes += _buffer_bytes(RenderingServer.mesh_get_surface(shadow.get_rid(), i))


static func _triangles(primitive: int, elements: int) -> int:
	match primitive:
		Mesh.PRIMITIVE_TRIANGLES: return elements / 3
		Mesh.PRIMITIVE_TRIANGLE_STRIP: return maxi(0, elements - 2)
	return 0


static func _buffer_bytes(surface: Dictionary) -> int:
	var total := 0
	for key in ["vertex_data", "attribute_data", "skin_data", "index_data", "blend_shape_data"]:
		if key in surface:
			total += surface[key].size()
	for lod: Dictionary in surface.get("lods", []):
		total += lod.index_data.size()
	return total


func _read_material(material: Material) -> void:
	if not material or _materials.has(material):
		return
	_materials[material] = true
	if material is BaseMaterial3D:
		for slot in BaseMaterial3D.TEXTURE_MAX:
			_read_texture(material.get_texture(slot))
	elif material is ShaderMaterial and material.shader:
		for uniform: Dictionary in material.shader.get_shader_uniform_list():
			if uniform.type != TYPE_OBJECT and uniform.type != TYPE_ARRAY:
				continue
			var value: Variant = material.get_shader_parameter(uniform.name)
			if value == null:
				value = material.shader.get_default_texture_parameter(uniform.name)
			if value is Texture:
				_read_texture(value)
			elif value is Array:
				for element in value:
					if element is Texture:
						_read_texture(element)
	_read_material(material.next_pass)


func _read_texture(texture: Texture) -> void:
	if not texture:
		return
	if texture is AtlasTexture:
		_read_texture(texture.atlas)
		return
	var key: Variant = texture.get_rid()
	if not (key as RID).is_valid():
		key = texture
	if _textures.has(key):
		return
	_textures[key] = true
	var bytes := _texture_size(texture)
	if bytes < 0:
		unknown_textures += 1
	else:
		texture_bytes += bytes


## Prefer the device's mip count: some Texture2D implementations report zero
## even when the underlying image has mipmaps. Formats use whole pixel blocks.
func _texture_size(texture: Texture) -> int:
	if not (texture is Texture2D or texture is TextureLayered or texture is Texture3D):
		return -1
	var fmt: int = texture.get_format()
	if fmt < 0 or fmt >= Image.FORMAT_MAX:
		return -1
	if not _blocks.has(fmt):
		var sample := Image.create_empty(1, 1, false, fmt)
		var side := 1
		if sample.is_compressed():
			side = 8 if fmt in [Image.FORMAT_ASTC_8x8, Image.FORMAT_ASTC_8x8_HDR] else 4
		_blocks[fmt] = Vector2i(side, sample.get_data_size())
	var block: Vector2i = _blocks[fmt]
	var w: int = texture.get_width()
	var h: int = texture.get_height()
	if w <= 0 or h <= 0:
		return -1
	var layers: int = texture.get_layers() if texture is TextureLayered else 1
	var depth: int = texture.get_depth() if texture is Texture3D else 1
	var levels_left: int = texture.get_mipmap_count() if texture is Texture2D else (32 if texture.has_mipmaps() else 0)
	var device := RenderingServer.get_rendering_device()
	if device and texture.get_rid().is_valid():
		var handle := RenderingServer.texture_get_rd_texture(texture.get_rid())
		if handle.is_valid():
			var storage := device.texture_get_format(handle)
			w = storage.width
			h = storage.height
			depth = storage.depth
			layers = storage.array_layers
			levels_left = storage.mipmaps - 1
	elif levels_left == 0 and (texture is ImageTexture or texture is PortableCompressedTexture2D or texture is CompressedTexture2D):
		var image: Image = texture.get_image()
		if image:
			return image.get_data_size()
	var total := 0
	while true:
		total += ((w + block.x - 1) / block.x) * ((h + block.x - 1) / block.x) * block.y * depth * layers
		if levels_left <= 0 or (w == 1 and h == 1 and depth == 1):
			break
		levels_left -= 1
		w = maxi(1, w / 2)
		h = maxi(1, h / 2)
		depth = maxi(1, depth / 2)
	return total


## LODs are per surface. Beyond its last index buffer each surface stays on its
## coarsest level. Build only the current preview and keep all imported resources intact.
func show_level(level: int) -> void:
	var meshes: Dictionary[Mesh, Mesh] = {}
	var batches: Dictionary[MultiMesh, MultiMesh] = {}
	for node: GeometryInstance3D in _nodes:
		var original: Resource = _nodes[node]
		var mesh: Mesh = original.mesh if original is MultiMesh else original
		if not _surfaces.has(mesh):
			continue
		if level < 0:
			if node is MultiMeshInstance3D:
				node.multimesh = original
			else:
				_set_mesh(node, original)
			continue
		if not meshes.has(mesh):
			meshes[mesh] = _fixed_mesh(mesh, level)
		if node is MultiMeshInstance3D:
			var batch := original as MultiMesh
			if not batches.has(batch):
				batches[batch] = _fixed_batch(batch, meshes[mesh])
			node.multimesh = batches[batch]
		else:
			_set_mesh(node, meshes[mesh])


static func _fixed_batch(source: MultiMesh, mesh: Mesh) -> MultiMesh:
	var result := MultiMesh.new()
	result.transform_format = source.transform_format
	result.use_colors = source.use_colors
	result.use_custom_data = source.use_custom_data
	result.physics_interpolation_quality = source.physics_interpolation_quality
	result.custom_aabb = source.custom_aabb
	result.mesh = mesh
	result.instance_count = source.instance_count
	var data := source.buffer
	if not data.is_empty():
		result.buffer = data
	result.visible_instance_count = source.visible_instance_count
	return result


static func _set_mesh(node: MeshInstance3D, mesh: Mesh) -> void:
	if node.mesh == mesh:
		return
	var weights := PackedFloat32Array()
	for i in node.get_blend_shape_count():
		weights.append(node.get_blend_shape_value(i))
	node.mesh = mesh
	for i in weights.size():
		node.set_blend_shape_value(i, weights[i])


func _fixed_mesh(source: Mesh, level: int) -> ArrayMesh:
	var result := ArrayMesh.new()
	if source is ArrayMesh:
		result.blend_shape_mode = source.blend_shape_mode
		result.custom_aabb = source.custom_aabb
	for i in source.get_blend_shape_count():
		result.add_blend_shape(source.get_blend_shape_name(i))
	for i in source.get_surface_count():
		var description: Dictionary = _surfaces[source][i]
		var indices: Array = description.indices
		var arrays := source.surface_get_arrays(i)
		if level > 0 and not indices.is_empty():
			var data: PackedByteArray = indices[mini(level, indices.size()) - 1]
			if description.stride == 4:
				arrays[Mesh.ARRAY_INDEX] = data.to_int32_array()
			else:
				var unpacked := PackedInt32Array()
				unpacked.resize(data.size() / 2)
				for k in unpacked.size():
					unpacked[k] = data.decode_u16(k * 2)
				arrays[Mesh.ARRAY_INDEX] = unpacked
		result.add_surface_from_arrays(description.primitive, arrays, source.surface_get_blend_shape_arrays(i), {}, description.format)
		result.surface_set_material(i, source.surface_get_material(i))
		if source is ArrayMesh:
			result.surface_set_name(i, source.surface_get_name(i))
	return result
