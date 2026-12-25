extends RefCounted

## Index offsets into the original triangles. Every level uses the same
## vertices, pigments, UVs and wind shader, including in the shadow pass.
const CARD := [0, 1, 4, 4, 7, 0]
const PLEAT := [0, 1, 4, 6, 10, 8]
# Two consecutive steps of _palm_frond become one, retaining both wings
# and the folded spine from the base all the way to the tip.
const FROND := [0, 13, 2, 2, 13, 17, 6, 19, 8, 8, 19, 23]
# _blade emits six steps of eight triangles. Bridge opposite edges at
# steps 2 and 4, using the original back-face normals on the underside.
const BLADE := [
	0, 37, 26, 26, 37, 85, 26, 85, 74, 74, 85, 121,
	27, 40, 5, 88, 40, 27, 75, 88, 27, 124, 88, 75,
]
# A sage flower is a five-sided CylinderMesh without intermediate rings.
# Keep a closed prism through corners 0, 2 and 4 of each whorl.
const WHORL := [
	0, 12, 2, 12, 14, 2, 12, 24, 14, 24, 26, 14,
	24, 0, 26, 0, 2, 26, 32, 44, 38, 46, 52, 58,
]

var mesh := ArrayMesh.new()
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()
var _indices := PackedInt32Array()
var _distant := PackedInt32Array()


static func _reduce(full: PackedInt32Array, stride: int, pattern: Array) -> PackedInt32Array:
	var reduced := PackedInt32Array()
	for i in range(0, full.size(), stride):
		for corner: int in pattern:
			reduced.append(full[i + corner])
	return reduced


func append(surface: SurfaceTool, material: Material, kind: String, finish: String) -> void:
	surface.index()
	var card := finish in ["oak_cards", "lace_cards", "pine_cards"]
	var pleat := kind == "palm" and finish == "fan_tissue"
	var wood_surface := finish in ["bark", "palm_bark", "light_bark"]
	if wood_surface or kind == "dune_grass":
		surface.optimize_indices_for_cache()
	var arrays := surface.commit_to_arrays()
	var lods := {}
	if card or pleat:
		var error := 0.12 if pleat or kind == "shrub" else 0.28
		lods[error] = _reduce(arrays[Mesh.ARRAY_INDEX], 12, CARD if card else PLEAT)
	elif finish == "palm_cards":
		lods[0.14] = _reduce(arrays[Mesh.ARRAY_INDEX], 24, FROND)
	elif wood_surface:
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
		_append_paint(arrays, material.albedo_color, kind, finish)
		return
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _append_paint(arrays: Array, color: Color, kind: String, finish: String) -> void:
	var offset := _points.size()
	_points.append_array(arrays[Mesh.ARRAY_VERTEX])
	_normals.append_array(arrays[Mesh.ARRAY_NORMAL])
	var paint := PackedColorArray()
	paint.resize(_points.size() - offset)
	paint.fill(color)
	_tints.append_array(paint)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		_indices.append(offset + index)
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var reduced := PackedInt32Array()
	if kind == "agave":
		reduced = _reduce(full, 144, BLADE)
	elif kind == "shrub":
		# The four-sided stems retain their sides without the tiny caps.
		reduced = _reduce(full, 48, range(24)) if finish == "sage" else _reduce(full, 60, WHORL)
	for index in reduced:
		_distant.append(offset + index)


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
		var lods := {} if _distant.is_empty() else {0.05: _distant}
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh
