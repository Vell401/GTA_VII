extends SceneTree

const Inspection := preload("res://tools/asset_inspection.gd")
const Browser := preload("res://scenes/asset_browser.tscn")
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _run() -> void:
	_shared_meshes()
	_wide_indices()
	var browser := Browser.instantiate()
	root.add_child(browser)
	await process_frame
	var search: LineEdit = browser.get_node("%Search")
	var groups: OptionButton = browser.get_node("%Groups")
	groups.select(browser.Catalog.Group.ALL)
	groups.item_selected.emit(groups.selected)
	_search(search, "brisa_courtyard_park")
	await process_frame
	var info = browser.get_node("%ModelInfo")
	var report: Inspection = info.report
	if report:
		var file := FileAccess.open("res://assets/streetscape/brisa_courtyard_park.glb", FileAccess.READ)
		_check(report.source_bytes == file.get_length(), "Disk size is the selected GLB byte length")
		_check(report.texture_count > 0 and report.texture_bytes > 0 and report.mesh_bytes > 0, "Imported mesh and texture memory")
		_check(report.triangle_counts.size() > 1, "The park exposes its imported simplifications")
		var camera: Camera3D = browser.get_node("%Camera")
		var original_camera := camera.transform
		for row in range(1, info.levels.item_count):
			_select(info.levels, row)
			_check(_drawn_triangles(browser._model) == report.triangle_counts[row - 1], "Displayed index buffers match LOD %d" % (row - 1))
			_check(camera.transform.is_equal_approx(original_camera), "Fixed comparison viewpoint at LOD %d" % (row - 1))
		_select(info.levels, 0)
		_check(info.levels.get_selected_metadata() == -1, "Automatic distance selection restored")
	else:
		_check(false, "Park information opens with the catalog")
	report = null
	await process_frame
	_search(search, "northspan_crossing")
	await process_frame
	_check(info.report != null and info.levels.disabled and info.levels.item_count == 1, "The bridge exposes only its baked base mesh")
	_search(search, "not-an-id-in-the-collection")
	_check(not info.visible and info.report == null and info.levels.item_count == 0, "Empty results clear the previous report and controls")
	browser.free()
	await process_frame
	await process_frame
	print("ASSET_INSPECTION_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _shared_meshes() -> void:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD,
			Vector3(1,0,-1), Vector3(2,0,0), Vector3(2,0,-1)])
	var base := PackedInt32Array([0,2,1,1,2,3,1,3,4,4,3,5])
	var coarse := PackedInt32Array([0,2,4,4,2,5])
	var coarsest := PackedInt32Array([0,2,5])
	arrays[Mesh.ARRAY_INDEX] = base
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {1.0: coarse, 2.0: coarsest})
	arrays[Mesh.ARRAY_INDEX] = coarse
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	var image := Image.create_empty(8, 8, true, Image.FORMAT_RGBA8)
	paint.albedo_texture = ImageTexture.create_from_image(image)
	mesh.surface_set_material(0, paint)
	mesh.surface_set_material(1, paint)
	var model := Node3D.new()
	var single := MeshInstance3D.new()
	single.mesh = mesh
	single.set_surface_override_material(1, paint)
	model.add_child(single)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = 3
	batch.visible_instance_count = 2
	var pose := Transform3D(Basis(Vector3.UP, .4), Vector3(8, 0, 3))
	batch.set_instance_transform(1, pose)
	# The headless renderer has no instance data. Compare against what the
	# active backend retained. Both graphical renderers also exercise the pose.
	var stored_pose := batch.get_instance_transform(1)
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = batch
	model.add_child(instances)
	var report := Inspection.new()
	report.inspect(model, "")
	_check(report.triangle_counts == [18, 12, 9], "Mixed surface LOD depths and visible MultiMesh instances")
	_check(report.mesh_count == 1 and report.material_count == 1 and report.texture_count == 1, "Shared resources are counted once")
	_check(report.texture_bytes == image.get_data_size(), "Texture storage includes all generated mip levels")
	for level in [2, 1, 0, 2]:
		report.show_level(level)
		_check(single.mesh == instances.multimesh.mesh and single.mesh != mesh, "Shared fixed mesh at LOD %d" % level)
		_check(instances.multimesh.visible_instance_count == 2 and instances.multimesh.get_instance_transform(1).is_equal_approx(stored_pose),
				"Preserve instance transforms and visibility")
		_check(_drawn_triangles(model) == report.triangle_counts[level], "Draw mixed geometry at LOD %d" % level)
		_check(single.get_surface_override_material(1) == paint and single.mesh.surface_get_material(0) == paint, "Preserve materials")
	report.show_level(-1)
	_check(single.mesh == mesh and instances.multimesh == batch and batch.mesh == mesh, "Restore original shared resources")
	_check(RenderingServer.mesh_get_surface(mesh.get_rid(), 0).lods.size() == 2, "Source LOD chain survives all switches")
	model.free()


func _wide_indices() -> void:
	var model := Node3D.new()
	var single := MeshInstance3D.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	points.resize(65537)
	points[1] = Vector3.RIGHT
	points[2] = Vector3.FORWARD
	points[65536] = Vector3(1,0,-1)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,2,1,1,2,65536])
	var expected := PackedInt32Array([0,2,65536])
	single.mesh = ArrayMesh.new()
	single.mesh.add_blend_shape("Flex")
	var morph := []
	morph.resize(Mesh.ARRAY_MAX)
	morph[Mesh.ARRAY_VERTEX] = points
	single.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [morph], {1.0: expected})
	single.set_blend_shape_value(0, .45)
	model.add_child(single)
	var report := Inspection.new()
	report.inspect(model, "")
	report.show_level(1)
	_check(single.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] == expected, "32-bit LOD indices retain vertices beyond 65535")
	_check(is_equal_approx(single.get_blend_shape_value(0), .45), "Manual LOD preserves the morph pose")
	report.show_level(-1)
	_check(is_equal_approx(single.get_blend_shape_value(0), .45), "Automatic LOD restores the same morph pose")
	model.free()


static func _drawn_triangles(model: Node3D) -> int:
	var total := 0
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh
		var copies := 1
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			copies = node.multimesh.visible_instance_count
			if copies < 0:
				copies = node.multimesh.instance_count
		if not mesh:
			continue
		for surface in mesh.get_surface_count():
			var raw := RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
			total += copies * int(raw.get("index_count", raw.vertex_count)) / 3
	return total


static func _search(search: LineEdit, query: String) -> void:
	search.text = query
	search.text_changed.emit(query)


static func _select(options: OptionButton, row: int) -> void:
	options.select(row)
	options.item_selected.emit(row)
