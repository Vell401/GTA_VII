extends RefCounted

## Large-plan templates keep every leaf and its texture coordinates. At a
## distance only the raised centre of a card or a fan's pleat flattens out.
## Offsets refer to the four triangles emitted by _leaf_patch and _fan_frond.
const CARD := [0, 1, 4, 4, 7, 0]
const PLEAT := [0, 1, 4, 6, 10, 8]

var mesh := ArrayMesh.new()
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()
var _indices := PackedInt32Array()


func append(surface: SurfaceTool, material: Material, kind: String, finish: String) -> void:
	surface.index()
	var card := finish in ["oak_cards", "lace_cards", "pine_cards"]
	var pleat := kind == "palm" and finish == "fan_tissue"
	if not card and not pleat:
		surface.optimize_indices_for_cache()
	var arrays := surface.commit_to_arrays()
	var lods := {}
	if card or pleat:
		var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var flat := PackedInt32Array()
		var pattern := CARD if card else PLEAT
		for i in range(0, full.size(), 12):
			for corner: int in pattern:
				flat.append(full[i + corner])
		lods[0.36 if card else 0.23] = flat
	elif finish in ["bark", "palm_bark", "light_bark"]:
		# Simplify the opaque wood independently of transparent cards.
		# Stop before a whole limb could disappear on the skyline.
		var wood := ImporterMesh.new()
		wood.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		wood.generate_lods(25.0, 60.0, [])
		arrays = wood.get_surface_arrays(0)
		for i in wood.get_surface_lod_count(0):
			var error := wood.get_surface_lod_size(0, i)
			if error <= 0.5:
				lods[maxf(0.075, error * 0.4)] = wood.get_surface_lod_indices(0, i)
	elif material is StandardMaterial3D and not material.albedo_texture and not material.normal_enabled \
			and is_equal_approx(material.roughness, 0.85):
		_append_paint(arrays, material.albedo_color)
		return
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _append_paint(arrays: Array, color: Color) -> void:
	var offset := _points.size()
	_points.append_array(arrays[Mesh.ARRAY_VERTEX])
	_normals.append_array(arrays[Mesh.ARRAY_NORMAL])
	var paint := PackedColorArray()
	paint.resize(_points.size() - offset)
	paint.fill(color)
	_tints.append_array(paint)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		_indices.append(offset + index)


func finish_mesh() -> ArrayMesh:
	# All coloured blades of an agave, or the stems and flowers of a
	# shrub, share one finish and one shadow draw.
	if not _indices.is_empty():
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.85
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _tints
		arrays[Mesh.ARRAY_INDEX] = _indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh
