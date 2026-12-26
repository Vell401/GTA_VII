extends Node3D

## Static geometry for large plans. Group pavement by material within
## a block. Each source keeps its own walking collider and vegetation children.
const Document := preload("res://tools/city_editor/document.gd")
const CELL := 96.0
const MIN_AREA := 2.0
const WALL_TRIANGLES := 36
const TOWER_TRIANGLES := 144
var _occluders: Dictionary[ArrayMesh, ArrayOccluder3D] = {}
var _restore_culling := false


func prepare(plan: Document) -> void:
	name = "DistrictGeometry"
	_paving(plan)
	for i in plan.objects.size():
		if plan.catalog.entry(plan.objects[i].id).get("group") == "architecture":
			_walls(plan.node_for("object", i))


func _enter_tree() -> void:
	# The district can be detached during a transfer to the airport or port.
	_sync_culling()


func _sync_culling() -> void:
	var view := get_viewport()
	if _occluders.is_empty():
		_release_culling()
	elif not view.use_occlusion_culling:
		_restore_culling = true
		view.use_occlusion_culling = true


func _exit_tree() -> void:
	_release_culling()


func _release_culling() -> void:
	if _restore_culling:
		get_viewport().use_occlusion_culling = false
		_restore_culling = false


static func _paving_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func _paving(plan: Document) -> void:
	var blocks := {}
	for i in plan.surfaces.size():
		var patch := plan.node_for("surface", i) as Document.Paving.LawnSurface
		# Worn patches have a local wear atlas. Trail axes have no surface.
		if not patch or not patch.mesh or not _batchable(patch):
			continue
		blocks.get_or_add(_paving_cell(patch.position), []).append(patch)
	for key: Vector2i in blocks:
		_pave_cell(key, blocks[key])


func _pave_cell(key: Vector2i, pieces: Array) -> void:
	var origin := Vector3(key.x * CELL, 0.0, key.y * CELL)
	var materials := {}
	for patch: MeshInstance3D in pieces:
		materials.get_or_add(patch.get_active_material(0), []).append(patch)
	for material: Material in materials:
		var patches: Array = materials[material]
		if patches.size() < 2:
			continue
		var surface := SurfaceTool.new()
		for patch: MeshInstance3D in patches:
			surface.append_from(patch.mesh, 0, patch.transform.translated(-origin))
		var batch := MeshInstance3D.new()
		batch.mesh = surface.commit()
		batch.material_override = material
		batch.position = origin
		add_child(batch)
		_replace_patches(batch, patches)


func _batchable(patch: Document.Paving.LawnSurface) -> bool:
	return patch.footpaths.is_empty()


func _replace_patches(_batch: MeshInstance3D, patches: Array) -> void:
	for patch: MeshInstance3D in patches:
		# Drop only the slab's draw. Hiding the parent would also
		# hide grass, while a zero layer mask still enters light lists.
		patch.set_surface_override_material(0, null)
		patch.mesh = null


func _walls(building: Node3D) -> void:
	for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var source := part.mesh as ArrayMesh
		if not source or not part.visible or part.material_override or part.material_overlay:
			continue
		if part.get_surface_override_material_count() > 0 and _has_overrides(part):
			continue
		if not _occluders.has(source):
			_occluders[source] = _opaque_faces(source)
		if _occluders[source]:
			var wall := OccluderInstance3D.new()
			wall.occluder = _occluders[source]
			part.add_child(wall)


static func _has_overrides(part: MeshInstance3D) -> bool:
	for i in part.get_surface_override_material_count():
		if part.get_surface_override_material(i):
			return true
	return false


## Use large, truly opaque triangles, never the outer box of a building.
## This preserves gaps below skybridges and through open arcades and glazing.
static func _opaque_faces(source: ArrayMesh) -> ArrayOccluder3D:
	var points := PackedVector3Array()
	var ranked: Array[Vector2] = []
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if not mat or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.resource_name.begins_with("Sign "):
			continue
		var arrays := source.surface_get_arrays(i)
		if arrays[Mesh.ARRAY_INDEX] == null or source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for k in range(0, indices.size(), 3):
			var a := vertices[indices[k]]
			var b := vertices[indices[k + 1]]
			var c := vertices[indices[k + 2]]
			var cross := (b - a).cross(c - a)
			var size_sq := cross.length_squared()
			if size_sq < 4.0 * MIN_AREA * MIN_AREA:
				continue
			# Retain the largest walls, with less weight on horizontal slabs.
			# A high-rise otherwise spends its entire budget on repeated floors.
			ranked.append(Vector2(points.size(), size_sq - .76 * cross.y * cross.y))
			points.append(a)
			points.append(b)
			points.append(c)
	if points.is_empty():
		return null
	# All instances share the mesh but the CPU occlusion hierarchy still
	# expands every face of every placement. At island scale this can stall
	# the very first frame. Drop minor faces, never fill in an opening.
	var budget := TOWER_TRIANGLES if source.get_aabb().size.y > 40.0 else WALL_TRIANGLES
	if ranked.size() > budget:
		ranked.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return a.y > b.y if a.y != b.y else a.x < b.x)
		var walls := PackedVector3Array()
		walls.resize(budget * 3)
		for i in budget:
			var first := int(ranked[i].x)
			for j in 3:
				walls[i * 3 + j] = points[first + j]
		points = walls
	var ids := PackedInt32Array()
	ids.resize(points.size())
	for i in ids.size():
		ids[i] = i
	var result := ArrayOccluder3D.new()
	result.set_arrays(points, ids)
	return result
