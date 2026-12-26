extends SceneTree

const Doc := preload("res://tools/city_editor/document.gd")
const Finishes := Doc.Facades
const Lod := Doc.BuildingLod
const City := preload("res://scenes/city_editor.tscn")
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
	_materials()
	_editor()
	# Let the mixer retire playback handles after the editor and its
	# placement and undo sounds have been removed from the scene tree.
	if DisplayServer.get_name() != "headless":
		for frame in 4:
			await process_frame
	print("FACADE_FINISHES_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _mesh(model: Node) -> MeshInstance3D:
	return model.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D


func _materials() -> void:
	var finishes := Finishes.new()
	var lod := Lod.new(true)
	for id: String in Finishes.WALLS:
		var template := load("res://assets/architecture/" + id + ".glb") as PackedScene
		var reference := template.instantiate()
		var source := _mesh(reference).mesh as ArrayMesh
		var slots := Finishes.slots(source)
		_check(not slots.is_empty(), "Named wall layers in " + id)
		if slots.is_empty():
			reference.free()
			continue
		var base := source.surface_get_material(slots[0]) as StandardMaterial3D
		var initial := base.albedo_color
		var street: Mesh
		var distant: Mesh
		for i in Finishes.NAMES.size():
			var coat: String = Finishes.NAMES.keys()[i]
			var model := template.instantiate() as Node3D
			var part := _mesh(model)
			_check(finishes.apply(model, id, coat), "Paint " + id + " " + coat)
			var near := part.get_surface_override_material(slots[0]) as StandardMaterial3D
			_check(near and near.albedo_color.to_html(false) == Finishes.WALLS[id][1][i]
					and near.albedo_texture == base.albedo_texture and near.normal_texture == base.normal_texture
					and near.roughness == base.roughness, "Preserve the surface finish in " + id)
			var only_walls := true
			for surface in source.get_surface_count():
				if (surface in slots) != (part.get_surface_override_material(surface) != null):
					only_walls = false
			_check(only_walls and not Lod.has_custom_overrides(part), "Only the outer wall changes on " + id)
			lod.attach(model)
			var mid := model.find_child("StreetBuilding", true, false) as MeshInstance3D
			var far := model.find_child("DistantBuilding", true, false) as MeshInstance3D
			_check(mid and far, "Retain LODs in " + id)
			if mid and far:
				_check(i == 0 or (street == mid.mesh and distant == far.mesh), "Share both meshes in " + id)
				street = mid.mesh
				distant = far.mesh
				for level in [mid, far]:
					_batch(level, base, near, i == 0)
			part.set_surface_override_material(slots[0], base.duplicate())
			_check(Lod.has_custom_overrides(part), "Respect a user's own override on " + id)
			model.free()
		_check(initial == base.albedo_color and not _mesh(reference).get_surface_override_material(slots[0]),
				"Leave the original " + id + " unchanged")
		reference.free()


func _batch(part: MeshInstance3D, base: StandardMaterial3D, near: StandardMaterial3D, inspect: bool) -> void:
	var found := false
	for i in part.mesh.get_surface_count():
		var mat := part.get_surface_override_material(i) as ShaderMaterial
		if not mat or mat.shader != Finishes.SHADER:
			continue
		var tint: Vector3 = mat.get_shader_parameter("wall_tint")
		var result := base.albedo_color * Color(tint.x, tint.y, tint.z)
		found = result.is_equal_approx(near.albedo_color)
		if inspect:
			var parameters: PackedVector2Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2]
			var wall := false
			var other := false
			for uv in parameters:
				wall = wall or uv.y > .5
				other = other or uv.y < .5
				if wall and other:
					break
			_check(wall and other, "Separate painted and untouched faces for " + base.resource_name)
	_check(found, "Match near and distant colour of " + base.resource_name)


func _editor() -> void:
	var app := City.instantiate()
	app.remember_panels = false
	root.add_child(app)
	app.command("new")
	var doc: Doc = app.doc
	var index := doc.add_object("paper_nautilus", Vector3.ZERO)
	var menu: OptionButton = app.panels.facade
	_check(menu.visible and menu.selected == 0, "Start with the model's original finish")
	menu.select(2)
	menu.item_selected.emit(2)
	_check(doc.objects[index].get("facade") == "tide", "Inspector applies the selected colour")
	_check(doc.duplicate_selection(Vector3(38, 0, 0)), "Copy a painted shop")
	var copy := doc.selection.index as int
	var part := _mesh(doc.node_for("object", index))
	var slot := Finishes.slots(part.mesh)[0]
	var paint := part.get_surface_override_material(slot)
	_check(paint and _mesh(doc.node_for("object", copy)).get_surface_override_material(slot) == paint,
			"Both placements reuse a finish")
	_check(doc.set_object_facade(copy, "") and not doc.objects[copy].has("facade")
			and not _mesh(doc.node_for("object", copy)).get_surface_override_material(slot),
			"Restore the GLB by dropping the optional field")
	_check(doc.undo() and menu.selected == 2 and doc.redo() and menu.selected == 0,
			"Undo and redo keep the inspector in sync")
	var bench := doc.add_object("palisade_bench", Vector3(12, 0, 0))
	_check(not menu.visible and not doc.set_object_facade(bench, "tide")
			and not doc.set_object_facade(index, "invalid"), "Hide unsupported finishes")
	var path := "res://.godot/painted-street-%d" % OS.get_process_id()
	var restored := Doc.new()
	_check(doc.save_json(path + ".json") == OK and restored.load_json(path + ".json") == OK
			and restored.objects[index].get("facade") == "tide" and not restored.objects[copy].has("facade"),
			"Round trip original and painted placements")
	_check(restored.export_scene(path + ".tscn") == OK, "Export painted shops")
	var scene := load(path + ".tscn") as PackedScene
	if scene:
		var instance := scene.instantiate()
		root.add_child(instance)
		var shop := _mesh(instance.get_node("Objects").get_child(index))
		var exported := shop.get_surface_override_material(slot) as StandardMaterial3D
		_check(exported and exported.albedo_color.is_equal_approx(paint.albedo_color)
				and shop.mesh == part.mesh and shop.has_node("Structure"), "Keep linked geometry on export")
		instance.free()
	_check(not Finishes.accepts("paper_nautilus", 2) and not Finishes.accepts("paper_nautilus", "unknown"),
			"Reject malformed or unknown paint entries")
	app.free()
