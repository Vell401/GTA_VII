extends SceneTree

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Shadows := preload("res://scripts/roads/fixture_shadows.gd")
const Lighting := preload("res://scripts/roads/kit_lighting.gd")

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(valid: bool, message: String) -> void:
	checks += 1
	if not valid:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var layout := Layout.new()
	for i in Layout.Catalog.Streetscape.LARGE_PLAN:
		var id := "avenue_straight_32"
		if i == 0:
			id = "avenue_cross"
		elif i == 1:
			id = "street_t"
		layout.pieces.append({"id": id, "pose": Transform3D(Basis.IDENTITY, Vector3(i * 68, 0, 0))})
	layout.rebuild_ports()
	var stage := Node3D.new()
	layout.rebuild_fixtures(stage)
	var network := stage.get_node("RoadLighting") as Lighting
	var templates := {}
	var count := 0
	for model: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		if model is Shadows.Caster:
			count += 1
			if not templates.has(model.mesh):
				templates[model.mesh] = model.shadow_mesh
				_check_template(model.mesh, model.shadow_mesh)
			_check(templates[model.mesh] == model.shadow_mesh and not model.shadow_instance.is_valid(),
					"Share geometry and defer rendering until entering a world")
	_check(templates.size() == 4, "Both lamp types, mast and extension")
	var shapes := _fixture_shapes(stage, false)
	var first := network.get_node("Fixtures").find_children("*", "MeshInstance3D", true, false)[0] as Shadows.Caster
	var shared := first.shadow_mesh
	root.add_child(stage)
	_check(first.shadow_instance.is_valid() and first.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"Only the merged instance casts shadows")
	var handle := first.shadow_instance
	network.standalone_evening = true
	network._sync_standalone()
	var clock := stage.get_node("TrafficSignals") as Layout.TrafficSignals.PhaseClock
	clock.advance(17000)
	first.hide()
	stage.position = Vector3(12, 3, 5)
	first.show()
	first.force_update_transform()
	_check(first.shadow_instance == handle and network._lightmap.built and clock.lenses.size() == 6,
			"Changing day, visibility, placement or signal phase keeps the fixture")
	root.remove_child(stage)
	_check(not first.shadow_instance.is_valid() and first.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
			"Release the old world and restore the original caster")
	root.add_child(stage)
	_check(first.shadow_instance.is_valid() and first.shadow_instance != handle, "Recreate a caster in the current world")
	layout.rebuild_fixtures(stage)
	var next := network.get_node("Fixtures").find_children("*", "MeshInstance3D", true, false)[0] as Shadows.Caster
	_check(not is_instance_valid(first) and next and next.shadow_mesh == shared and next.shadow_instance.is_valid(),
			"Live rebuild reuses geometry and releases old instances")
	var exported := layout.scene_root()
	_check(not exported.get_node("RoadLighting").has_meta(Shadows.CACHE) and _originals(exported),
			"Export uses native lights, signals and original shadow settings")
	_check(not shapes.is_empty() and _fixture_shapes(exported, true) == shapes
			and _fixture_shapes(stage, false) == shapes, "Keep every exported collision shape after live rebuild")
	exported.free()
	layout.pieces.resize(1)
	layout.rebuild_fixtures(stage)
	_check(not is_instance_valid(next) and _originals(stage), "Return to ordinary casters on small plans")
	layout.pieces.clear()
	layout.rebuild_fixtures(stage)
	_check(not stage.has_node("RoadLighting") and not stage.has_node("TrafficSignals"), "No orphan network")
	stage.free()
	print("FIXTURE_SHADOWS ", JSON.stringify({"checks": checks, "instances": count, "models": templates.size(), "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _fixture_shapes(stage: Node3D, native_nodes: bool) -> Array:
	var result := []
	for path in ["RoadLighting/Fixtures", "TrafficSignals"]:
		var branch := stage.get_node(path)
		for body: StaticBody3D in branch.find_children("*", "StaticBody3D", true, false):
			var owners := body.get_shape_owners()
			_check(not owners.is_empty(), "Keep the static collider on each mast")
			for id in owners:
				var shape := body.shape_owner_get_shape(id, 0)
				var owner := body.shape_owner_get_owner(id)
				_check((owner is CollisionShape3D if native_nodes else owner == body)
						and not body.is_shape_owner_disabled(id), "Active shape with expected owner")
				result.append([body.shape_owner_get_shape_index(id, 0), body.shape_owner_get_transform(id),
						shape.get_class(), PhysicsServer3D.shape_get_data(shape.get_rid())])
	return result


func _originals(parent: Node3D) -> bool:
	for path in ["RoadLighting/Fixtures", "TrafficSignals"]:
		for model: MeshInstance3D in parent.get_node(path).find_children("*", "MeshInstance3D", true, false):
			if model is Shadows.Caster or model.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				return false
	return true


func _check_template(source: ArrayMesh, merged: ArrayMesh) -> void:
	var masks := 0
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := 0
	var changes := {}
	var data: Array = source.get("_surfaces")
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if mat and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			_check(merged.surface_get_material(masks) == mat and merged.surface_get_arrays(masks) == source.surface_get_arrays(i),
					"Preserve alpha texture, UVs and indices of the sign")
			masks += 1
			continue
		var arrays := source.surface_get_arrays(i)
		points.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		var prev := source.surface_get_array_index_len(i)
		triangles += (prev if prev else source.surface_get_array_len(i)) / 3
		var lods: Array = data[i].get("lods", [])
		for j in range(0, lods.size(), 2):
			var count: int = lods[j + 1].size() / 2
			changes[lods[j]] = changes.get(lods[j], 0) + (count - prev) / 3
			prev = count
	var combined := merged.surface_get_arrays(masks)
	_check(merged.get_surface_count() == masks + 1 and merged.custom_aabb == source.get_aabb()
			and points == combined[Mesh.ARRAY_VERTEX] and triangles * 3 == combined[Mesh.ARRAY_INDEX].size(),
			"Same positions, bounds and triangle count for %s" % source.resource_name)
	var valid := true
	for i in normals.size():
		if normals[i].dot(combined[Mesh.ARRAY_NORMAL][i]) < .999:
			valid = false
			break
	_check(valid, "Retain normals for shadow bias")
	var levels: Array = merged.get("_surfaces")[masks].get("lods", [])
	var keys := changes.keys()
	keys.sort()
	_check(levels.size() == keys.size() * 2, "Keep every LOD threshold")
	for i in keys.size():
		triangles += changes[keys[i]]
		_check(levels[i * 2] == keys[i] and levels[i * 2 + 1].size() == 6 * triangles,
				"Match the source silhouette at %s" % keys[i])
