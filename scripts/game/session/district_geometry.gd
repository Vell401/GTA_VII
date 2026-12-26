extends Node3D

## Static geometry for large plans. Game-only batches keep walking
## surfaces and vegetation separate from the editor's editable plots.
const Document := preload("res://tools/city_editor/document.gd")
const Details := preload("res://scripts/game/session/block_details.gd")
const PavingBatch := preload("res://scripts/game/session/paving_batch.gd")
const CELL := 96.0
const REGION_CELLS := 3
const MIN_AREA := 2.0
const WALL_TRIANGLES := 36
const TOWER_TRIANGLES := 144
var _occluders: Dictionary[ArrayMesh, ArrayOccluder3D] = {}
var _restore_culling := false


static func build_paving(plan: Document, content: Node3D, paving: Array[Dictionary],
		paths: Array[Dictionary], surface_nodes: Array[Node3D]) -> void:
	var span := REGION_CELLS if RenderingServer.get_current_rendering_method() == "forward_plus" else 1
	PavingBatch.build(plan, content, paving, paths, surface_nodes, CELL, span)


func prepare(plan: Document) -> void:
	name = "DistrictGeometry"
	# Compatibility chooses lights per instance. Keep the smaller local bounds there.
	_paving(plan, RenderingServer.get_current_rendering_method() == "forward_plus")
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


func _paving(plan: Document, combine := false) -> void:
	var blocks := {}
	for i in plan.surfaces.size():
		var patch := plan.node_for("surface", i) as Document.Paving.LawnSurface
		# Worn patches have a local wear atlas. Trail axes have no surface.
		if not patch or not patch.mesh or not _batchable(patch):
			continue
		blocks.get_or_add(_paving_cell(patch.position), []).append(patch)
	var regions := {}
	for key: Vector2i in blocks:
		if not combine:
			_pave_cell(key, blocks[key])
			continue
		var grid := (Vector2(key) / REGION_CELLS).floor()
		_collect_cell(regions.get_or_add(grid, {}), key, blocks[key])
	for region: Dictionary in regions.values():
		_draw_paving(region)


func _pave_cell(key: Vector2i, pieces: Array) -> void:
	var local := {}
	_collect_cell(local, key, pieces)
	_draw_paving(local)


static func _collect_cell(groups: Dictionary, key: Vector2i, pieces: Array) -> void:
	var origin := Vector3(key.x * CELL, 0.0, key.y * CELL)
	var materials := {}
	for patch: MeshInstance3D in pieces:
		materials.get_or_add(patch.get_active_material(0), []).append(patch)
	for material: Material in materials:
		var patches: Array = materials[material]
		# Keep individual slabs in their original transform and normal encoding.
		if patches.size() >= 2:
			groups.get_or_add(material, {})[origin] = patches


func _draw_paving(groups: Dictionary) -> void:
	for material: Material in groups:
		var cells: Dictionary = groups[material]
		var surface := SurfaceTool.new()
		var patches := []
		var counts := {}
		for origin: Vector3 in cells:
			var count := 0
			for patch: MeshInstance3D in cells[origin]:
				surface.append_from(patch.mesh, 0, patch.transform.translated(-origin))
				count += patch.mesh.surface_get_array_len(0)
			counts[origin] = count
			patches.append_array(cells[origin])
		var batch := MeshInstance3D.new()
		if cells.size() == 1:
			batch.mesh = surface.commit()
			batch.position = cells.keys()[0]
		else:
			batch.mesh = _world_mesh(surface.commit_to_arrays(), counts)
		batch.material_override = material
		add_child(batch)
		_replace_patches(batch, patches)


## Apply each cell translation after its local transform, just as the old draw
## did. Direct world transforms round some shared corners differently.
static func _world_mesh(arrays: Array, counts: Dictionary) -> ArrayMesh:
	var local: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var world := PackedVector3Array()
	var start := 0
	for origin: Vector3 in counts:
		var end: int = start + counts[origin]
		world.append_array(Transform3D(Basis.IDENTITY, origin) * local.slice(start, end))
		start = end
	arrays[Mesh.ARRAY_VERTEX] = world
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _batchable(patch: Document.Paving.LawnSurface) -> bool:
	return patch.footpaths.is_empty()


func _replace_patches(_batch: MeshInstance3D, patches: Array) -> void:
	for patch: MeshInstance3D in patches:
		# Drop only the slab's draw. Hiding the parent would also
		# hide grass, while a zero layer mask still enters light lists.
		patch.set_surface_override_material(0, null)
		patch.mesh = null


func _walls(building: Node3D) -> void:
	# Occlusion follows the original walls even if the close mesh is unloaded.
	if building is Details.Anchor:
		_add_wall(building, building.model.mesh, building.model.mesh_pose)
		return
	for part: MeshInstance3D in Document.BuildingLod.source_parts(building):
		var source := part.mesh as ArrayMesh
		if not source or not part.visible or part.material_override or part.material_overlay:
			continue
		if Document.BuildingLod.has_custom_overrides(part):
			continue
		_add_wall(part, source, Transform3D.IDENTITY)


func _add_wall(parent: Node3D, source: ArrayMesh, pose: Transform3D) -> void:
	if not _occluders.has(source):
		_occluders[source] = _opaque_faces(source)
	if _occluders[source]:
		var wall := OccluderInstance3D.new()
		wall.occluder = _occluders[source]
		wall.transform = pose
		parent.add_child(wall)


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
