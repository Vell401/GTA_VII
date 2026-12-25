extends SceneTree

const Street := preload("res://scripts/streetscape/streetscape_builder.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Catalog := Document.Catalog

var checks := 0
var errors: Array[String] = []
var before := Vector3i.ZERO
var after := Vector3i.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		errors.append(label)
		push_error(label)


func _run() -> void:
	for kind: String in Street.PLANTS:
		for variant in Street.PLANT_VARIANT_COUNT:
			_template(kind, variant)
	_check(before.z == after.z and after.x < before.x and after.y < before.y,
			"Fewer surfaces and vertices, all original near triangles")
	_editable()
	_brush()
	print("PLANT_LOD_CHECK ", JSON.stringify({"checks": checks, "errors": errors,
			"surfaces": [before.x, after.x], "vertices": [before.y, after.y], "triangles": after.z}))
	quit(0 if errors.is_empty() else 1)


func _size(mesh: ArrayMesh) -> Vector3i:
	var size := Vector3i(mesh.get_surface_count(), 0, 0)
	for i in mesh.get_surface_count():
		var count := mesh.surface_get_array_len(i)
		var indices := mesh.surface_get_array_index_len(i)
		size.y += count
		size.z += (indices if indices else count) / 3
	return size


func _template(kind: String, variant: int) -> void:
	var label := "%s %d" % [kind, variant]
	var source: ArrayMesh = Street.new()._model(kind, variant).mesh
	var mesh := Street._large_plant(kind, variant)
	var full := _size(source)
	var packed := _size(mesh)
	before += full
	after += packed
	_check(mesh == Street._large_plant(kind, variant) and mesh.get_aabb().is_equal_approx(source.get_aabb()),
			label + " shared mesh and original bounds")
	_check(packed.z == full.z and packed.y <= full.y and packed.x <= full.x, label + " near geometry")
	var wood := false
	var surfaces: Array = mesh.get("_surfaces")
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as ShaderMaterial
		var levels: Array = surfaces[i].get("lods", [])
		if not mat:
			if kind == "agave":
				_check(_rim(mesh, i, levels, [0, 26, 37, 74, 85, 121], 144, 24),
						label + " retain blade bases, edges and tips")
			elif kind == "shrub":
				_check(_blooms(mesh, i, levels), label + " retain all stems and coloured whorls")
			continue
		if mat.shader == Street.BARK_SHADER:
			wood = wood or not levels.is_empty()
		elif mat.shader == Street.PETAL_SHADER and kind == "palm":
			_check(_rim(mesh, i, levels, [0, 1, 4, 8]), label + " retain every split fan tip")
		elif mat.shader == Street.LEAF_SHADER:
			var atlas: Texture2D = mat.get_shader_parameter("canopy")
			_check(atlas in Street.ATLAS.values(), label + " retain the foliage mask")
			if atlas == Street.ATLAS.palm_cards:
				_check(_rim(mesh, i, levels, [0, 2, 8, 13, 17, 23], 24, 12),
						label + " retain both frond wings and the spine")
			else:
				_check(_rim(mesh, i, levels, [0, 1, 4, 7]), label + " retain all four corners of each leaf card")
	if kind in ["tree", "palm", "pine"]:
		_check(wood, label + " an independent wood LOD")


func _rim(mesh: ArrayMesh, surface: int, levels: Array, corners: Array, near_size := 12, far_size := 6) -> bool:
	if levels.size() != 2 or levels[0] <= 0.0:
		return false
	var arrays := mesh.surface_get_arrays(surface)
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var data: PackedByteArray = levels[1]
	var stride := RenderingServer.mesh_surface_get_format_index_stride(
			mesh.surface_get_format(surface), vertices.size())
	if full.size() % near_size or data.size() * near_size != full.size() * stride * far_size:
		return false
	for i in range(0, full.size(), near_size):
		var rim := PackedVector3Array()
		for j in far_size:
			var offset := (i / near_size * far_size + j) * stride
			var index := data.decode_u16(offset) if stride == 2 else data.decode_u32(offset)
			if index >= vertices.size():
				return false
			rim.append(vertices[index])
		for corner: int in corners:
			if not rim.has(vertices[full[i + corner]]):
				return false
	return true


func _blooms(mesh: ArrayMesh, surface: int, levels: Array) -> bool:
	if levels.size() != 2 or levels[0] <= 0.0:
		return false
	var arrays := mesh.surface_get_arrays(surface)
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var data: PackedByteArray = levels[1]
	var stride := RenderingServer.mesh_surface_get_format_index_stride(
			mesh.surface_get_format(surface), vertices.size())
	# Each of the 20 stems has four separate whorls on the same painted surface.
	if data.size() != 100 * 24 * stride or full.size() != 20 * 48 + 80 * 60:
		return false
	for part in 100:
		var start := part * 48 if part < 20 else 20 * 48 + (part - 20) * 60
		var original := full.slice(start, start + (48 if part < 20 else 60))
		for j in 24:
			var offset := (part * 24 + j) * stride
			var index := data.decode_u16(offset) if stride == 2 else data.decode_u32(offset)
			if not original.has(index):
				return false
	return true


func _editable() -> void:
	var doc := Document.new()
	var stage := Node3D.new()
	root.add_child(stage)
	doc.bind_stage(stage)
	for id: String in Catalog.PLANTS:
		var i := doc.add_object(id, Vector3(doc.objects.size() * 20, 0, 0))
		var plant := doc.node_for("object", i) as MeshInstance3D
		var first := plant.transform
		var shapes := plant.find_children("*", "CollisionShape3D", true, false)
		Street.configure_large_plant(plant, Catalog.PLANTS[id])
		var target := first.origin + Vector3(2, 0, 3)
		_check(doc.select("object", i) and doc.set_transform("object", i, target, 45.0)
				and doc.set_object_scale(i, 1.3) and plant.position.is_equal_approx(target)
				and is_equal_approx(plant.scale.x, 1.3) and doc.undo() and doc.undo()
				and plant.transform.is_equal_approx(first) and plant.is_visible_in_tree()
				and shapes == plant.find_children("*", "CollisionShape3D", true, false),
				id + " selectable, movable, scalable and reversible")
	doc.bind_stage(null)
	stage.free()


func _brush() -> void:
	var doc := Document.new()
	doc.plantings.append({"species": ["fan_palm"], "points": [[0, 0]], "radius": 1,
			"spacing": 10, "variation": 0.0})
	var brush := Document.Plantings.new()
	root.add_child(brush)
	brush.refresh(doc)
	var original: ArrayMesh = brush._templates.palm_2.mesh
	var range_end := _range(brush)
	for i in Street.LARGE_PLAN:
		doc.layout.pieces.append({"id": "avenue_straight_32",
				"pose": Transform3D(Basis.IDENTITY, Vector3(800, 0, i * 32))})
	doc.layout.rebuild_ports()
	brush.refresh(doc)
	var mesh: ArrayMesh = brush._templates.palm_2.mesh
	_check(mesh != original and mesh == Street._large_plant("palm", 2) and brush.count == 1
			and _range(brush) == range_end, "Crossing the large-plan threshold preserves planting and range")
	brush.refresh(doc, true)
	_check(brush._templates.palm_2.mesh != mesh and _size(brush._templates.palm_2.mesh) == _size(original),
			"Scene exports keep the original templates")
	brush.free()


func _range(brush: Node3D) -> float:
	var batch := brush.find_children("*", "MultiMeshInstance3D", true, false).front() as MultiMeshInstance3D
	return batch.visibility_range_end
