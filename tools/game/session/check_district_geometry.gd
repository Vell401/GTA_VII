extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Geometry := preload("res://scripts/game/session/district_geometry.gd")
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	_occlusion_faces()
	_paving_regions()
	_play_paving()
	var doc := Document.new()
	var stage := Node3D.new()
	root.add_child(stage)
	doc.add_surface({"style": "lawn", "rect": [3, 5, 6, 8]})
	doc.add_surface({"style": "lawn", "rect": [8, 5, 12, 8], "yaw": .25})
	doc.add_surface({"style": "lawn", "rect": [15, 5, 22, 8]})
	doc.add_surface({"style": "worn_path", "strip": [[16, 6], [21, 7]], "width": 1.1})
	doc.add_surface({"style": "lawn", "rect": [-8, 5, -4, 8]})
	doc.add_object("paper_nautilus", Vector3(-20, 0, -40))
	doc.add_object("paper_nautilus", Vector3(20, 0, -40))
	_check(doc.bind_stage(stage) == OK, "Bind static district")
	var first := doc.node_for("surface", 0) as MeshInstance3D
	var second := doc.node_for("surface", 1) as MeshInstance3D
	var faces := first.transform * first.mesh.get_faces()
	faces.append_array(second.transform * second.mesh.get_faces())
	var grass := first.get_node("ParkGrassTufts") as MultiMeshInstance3D
	var geometry := Geometry.new()
	geometry.prepare(doc)
	root.use_occlusion_culling = false
	stage.add_child(geometry)
	var batches := geometry.find_children("*", "MeshInstance3D", true, false)
	_check(batches.size() == 1 and not first.mesh and not second.mesh, "One draw for two adjacent plots")
	if batches.size() == 1:
		var batch := batches[0] as MeshInstance3D
		var merged := batch.transform * batch.mesh.get_faces()
		_check(merged.size() == faces.size(), "Same number of faces")
		for i in mini(merged.size(), faces.size()):
			_check(merged[i].distance_to(faces[i]) < .001, "Keep transformed paving vertex %d" % i)
	_check(doc.node_for("surface", 2).mesh and doc.node_for("surface", 4).mesh, "Keep wear and adjacent blocks separate")
	_check(grass.is_visible_in_tree() and grass.multimesh.instance_count > 0, "Keep vegetation above the batched lawn")
	var walls := stage.find_children("*", "OccluderInstance3D", true, false)
	_check(walls.size() == 2 and walls[0].occluder == walls[1].occluder, "Repeat the original bookshop occluder")
	await physics_frame
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(Vector3(4, 4, 6), Vector3(4, -1, 6), 1)
	_check(root.world_3d.direct_space_state.intersect_ray(ray).get("collider") == first.get_node("WalkableSurface"),
			"Keep each collision body in place")
	stage.remove_child(geometry)
	_check(not root.use_occlusion_culling, "Restore viewport on detaching district")
	root.use_occlusion_culling = true
	stage.add_child(geometry)
	stage.free()
	_check(root.use_occlusion_culling, "Respect existing viewport setting")
	_lamps()
	_editor_lamps()
	_faded_lamps()
	print("DISTRICT_GEOMETRY_CHECK ", JSON.stringify({"errors": errors}))
	quit(0 if errors.is_empty() else 1)


class LocalPaving extends Geometry:
	# Leave the source meshes available for the game pass.
	func _replace_patches(_batch: MeshInstance3D, _patches: Array) -> void:
		pass


func _play_paving() -> void:
	var editor := Document.new()
	var stage := Node3D.new()
	root.add_child(stage)
	editor.add_surface({"style": "brick", "points": [[.113, .1, 0], [3.5, .45, 0], [3.5, .46, 3], [.113, .12, 3]]})
	editor.add_surface({"style": "brick", "rect": [5, 0, 9, 3]})
	editor.add_surface({"style": "concrete", "rect": [12, 0, 15, 3]})
	_check(editor.bind_stage(stage) == OK and editor.set_surface_style(2, "stone"), "Paint the live slab")
	var source := editor.node_for("surface", 0) as MeshInstance3D
	var collision := source.get_node("WalkableSurface/Shape") as CollisionShape3D
	var reference := source.mesh.create_trimesh_shape()
	_check(collision.shape.get_faces().to_byte_array() == reference.get_faces().to_byte_array(),
			"Preserve the indexed top and side faces on a slope")
	var plan := preload("res://scripts/game/session/district.gd").PlayPlan.new()
	plan.surfaces = editor.surfaces.duplicate(true)
	plan.preview = editor
	editor.surfaces.append(editor.surfaces[0])
	_check(plan._paving_source(3, editor.surfaces[3]) == null, "A row without a live slab cannot be shared")
	editor.surfaces.pop_back()
	_check(plan.bind_stage(stage) == OK, "Bind the private play copy")
	plan.preview = null
	var slab := plan.node_for("surface", 0) as MeshInstance3D
	var copy := slab.get_node("WalkableSurface/Shape") as CollisionShape3D
	_check(slab != source and slab.mesh == source.mesh and collision != copy and collision.shape == copy.shape
			and collision.get_parent() != copy.get_parent(), "Share only immutable mesh and shape resources")
	_check(plan.node_for("surface", 2).mesh != editor.node_for("surface", 2).mesh
			and plan.node_for("surface", 2).get_active_material(0) == Document.Paving.Styles.material_for("stone"),
			"The game takes the current finish after a live style change")
	var geometry := Geometry.new()
	geometry.prepare(plan)
	_check(not slab.mesh and source.mesh and source.get_active_material(0) == Document.Paving.Styles.material_for("brick"),
			"Batching the play copy leaves the editor drawing intact")
	_check(editor.undo() and plan.node_for("surface", 2).get_active_material(0) == Document.Paving.Styles.material_for("stone"),
			"Editor undo cannot repaint the play copy")
	_check(editor.new_empty() == OK and copy.shape.get_faces().to_byte_array() == reference.get_faces().to_byte_array(),
			"Replacing the source plan cannot discard the active floor")
	geometry.free()
	stage.free()


func _paving_regions() -> void:
	var doc := Document.new()
	var stage := Node3D.new()
	root.add_child(stage)
	for x: float in [-180.23, -83.12, 8.781, 106.27]:
		for i in 2:
			var a := x + i * 4.7
			doc.add_surface({"style": "lawn", "rect": [a, 1, a + 2.71, 3.8], "yaw": .27})
			doc.add_surface({"style": "brick", "rect": [a, 6, a + 2.53, 8.9]})
			doc.add_surface({"style": "stone", "rect": [a, 10, a + 2.53, 12.9]})
		doc.add_surface({"style": "clover", "rect": [x, 15, x + 1.8, 17]})
	_check(doc.bind_stage(stage) == OK, "Bind paving across the world origin")
	for i in doc.surfaces.size():
		if doc.surfaces[i].id == "stone":
			doc.node_for("surface", i).mesh.surface_set_material(0, null)
	var local := LocalPaving.new()
	local._paving(doc)
	var game := Geometry.new()
	game.prepare(doc)
	var combined := RenderingServer.get_current_rendering_method() == "forward_plus"
	_check(local.get_child_count() == 12 and game.get_child_count() == (6 if combined else 12),
			"Combine matching materials inside each Forward+ region")
	_check(_triangles(local) == _triangles(game), "Keep exact world triangles, normals, UVs and shadows")
	for i in doc.surfaces.size():
		if doc.surfaces[i].id == "clover":
			_check(doc.node_for("surface", i).mesh != null, "Keep singleton plots independent")
	game.free()
	local.free()
	stage.free()


func _triangles(geometry: Node3D) -> Dictionary:
	var groups := {}
	for batch: MeshInstance3D in geometry.get_children():
		var points: Array = groups.get_or_add(batch.get_active_material(0), [])
		var arrays := batch.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = batch.transform * arrays[Mesh.ARRAY_VERTEX]
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			points.append([vertices[index], arrays[Mesh.ARRAY_NORMAL][index],
					arrays[Mesh.ARRAY_TEX_UV][index], batch.cast_shadow])
	return groups


func _occlusion_faces() -> void:
	# Many solid fins separated by real openings, plus one very large pane.
	# The occlusion geometry must remain a subset of the solid triangles.
	for height in [4.0, 60.0]:
		var budget := Geometry.WALL_TRIANGLES if height < 40 else Geometry.TOWER_TRIANGLES
		var mesh := ArrayMesh.new()
		for glass in [false, true]:
			var vertices := PackedVector3Array()
			for i in range(budget + 16):
				var x := 8.0 * i
				var width := 7.0 if glass else 1.1 + float(i) / budget
				var z := 10.0 if glass else 0.0
				vertices.append_array([Vector3(x, 0, z), Vector3(x, height, z), Vector3(x + width, 0, z)])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(vertices.size()))
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var material := StandardMaterial3D.new()
			if glass:
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		var faces := Geometry._opaque_faces(mesh).get_vertices()
		_check(faces.size() == budget * 3, "Bound the occlusion cost of repeated buildings")
		for j in range(0, faces.size(), 3):
			var a := faces[j]
			var b := faces[j + 1]
			var c := faces[j + 2]
			_check(a.x >= 8 * 16 and a.z == 0 and b == a + Vector3.UP * height and c.z == 0 and
					c.x > a.x and c.x < a.x + 3, "Use only the original opaque faces without spanning a gap")


func _lamps() -> void:
	var district := Lighting.new()
	root.add_child(district)
	district.configure_plan(true)
	var sun := district._sun
	_check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			and sun.directional_shadow_max_distance == 360.0, "Street shadows on a large district")
	district.set_flight_shadows(true)
	_check(sun.directional_shadow_max_distance == 320.0, "Keep aircraft shadow range")
	district.set_flight_shadows(false)
	_check(sun.directional_shadow_max_distance == 360.0, "Recover street shadows on landing")
	var isolated := SubViewport.new()
	isolated.own_world_3d = true
	root.add_child(isolated)
	var expected: Array[Node] = []
	for x in [-360, -192, -1, 0, 170, 390]:
		var marker := Marker3D.new()
		marker.position.x = x
		marker.add_to_group(&"road_kit_lamp")
		if x == 0:
			isolated.add_child(marker)
		else:
			district.add_child(marker)
			if absi(x) <= 195:
				expected.append(marker)
	const GROUP := &"road_kit_lamp"
	_check(district.nearby_road_lamps(Vector3.ZERO, 195, GROUP) == expected, "Include lamps across cell boundaries only in this world")
	_check(district.nearby_road_lamps(Vector3(390, 0, 0), 12, GROUP).size() == 1, "Follow the camera across the island")
	_check(district.nearby_road_lamps(Vector3.ZERO, 195, &"road_kit_day_lamp").is_empty(), "Keep day and evening lamps separate")
	var live := Marker3D.new()
	live.position.x = 800
	live.add_to_group(GROUP)
	live.set_meta(&"fixture", "marina")
	district.add_child(live)
	district.configure_plan(true, true)
	district.nearby_road_lamps(Vector3.ZERO, 195, GROUP)
	live.position.x = 3
	_check(district.nearby_road_lamps(Vector3.ZERO, 195, GROUP).has(live), "Follow a placed light during a drag")
	_check(sun.directional_shadow_max_distance == 680.0, "Retain the skyline shadow range")
	live.free()
	district.configure_plan(true, true)
	_check(district.nearby_road_lamps(Vector3.ZERO, 195, GROUP) == expected, "Remove stale lamp entries on edit")
	district.configure_plan(false)
	_check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "Small plans recover their lighting")
	isolated.free()
	district.free()


func _faded_lamps() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	var lighting := Lighting.new()
	stage.add_child(camera)
	stage.add_child(lighting)
	lighting.set_process(false)
	lighting._forward_plus = true
	lighting.configure_plan(true)
	lighting.set_evening(true)
	# Reserve all but one slot. The forward distance bonus would let a
	# completely faded fixture beat a still useful one behind the viewer.
	var lights: Array[Marker3D] = []
	for i in Lighting.MAX_LAMPS + 1:
		var marker := Marker3D.new()
		marker.set_meta(&"fixture", "boulevard")
		marker.set_meta(&"beam", Vector3.DOWN)
		marker.set_meta(&"road_lightmap", true)
		marker.add_to_group(&"road_kit_lamp")
		stage.add_child(marker)
		marker.position = Vector3(i - 6, 0, -8)
		lights.append(marker)
	var front := lights[-1]
	var behind := lights[-2]
	front.position.z = -Lighting.LIGHTMAP_END
	behind.position.z = Lighting.LIGHTMAP_END - 8.0
	lighting.follow(camera, [], null)
	var last := lighting._lamps[-1]
	_check(last.visible and last.global_position == behind.global_position and last.light_energy > 0.0,
			"Fully faded lights leave the slot to an active source")
	front.remove_meta(&"road_lightmap")
	lighting._refresh_lamps()
	_check(last.visible and last.global_position == front.global_position and last.light_energy > 0.0,
			"Dynamic fixtures without a lightmap retain their full range")
	stage.free()


func _editor_lamps() -> void:
	const GROUP := &"road_kit_lamp"
	var host := Node3D.new()
	root.add_child(host)
	var lighting := Lighting.new()
	root.add_child(lighting)
	var doc := Document.new()
	doc.bind_stage(host)
	doc.changed.connect(lighting.configure_plan.bind(true, true))
	lighting.selected_placement = func():
		return null if doc.selection.is_empty() else doc.node_for("object", doc.selection.index)
	var far := Vector3(-430, 0, 0)
	var a := doc.add_object("marina_streetlamp", far)
	var b := doc.add_object("marina_streetlamp", Vector3(3, 0, 0))
	var pole := doc.node_for("object", a)
	var first := pole.get_node("MarinaLens")
	var second := doc.node_for("object", b).get_node("MarinaLens")
	var static_pole := Node3D.new()
	static_pole.set_meta(&"road_piece", 0)
	host.add_child(static_pole)
	var fixed := Marker3D.new()
	fixed.set_meta(&"fixture", "marina")
	fixed.add_to_group(GROUP)
	static_pole.add_child(fixed)
	fixed.position = far
	var local := func() -> Array[Node]: return lighting.nearby_road_lamps(Vector3.ZERO, 12, GROUP)
	_check(local.call() == [second], "No far manual or generated lamps in editor candidates")
	doc.select("object", a)
	pole.position = Vector3(-3, 0, 0)
	_check(local.call() == [first, second], "A moving light enters in placement order")
	pole.position = far
	doc.select("object", b)
	_check(local.call() == [second], "Cancel and select another lamp before the next refresh")
	doc.select("object", a)
	pole.position = Vector3(-3, 0, 0)
	lighting.configure_plan(true, true)
	_check(local.call() == [first, second], "Index created during a drag")
	pole.position = far
	doc.clear_selection()
	_check(local.call() == [second], "Restore the pre-drag position after rebuilding the index")
	_check(doc.set_transform("object", a, Vector3(-3, 0, 0), 0) and local.call() == [first, second]
			and doc.undo() and local.call() == [second] and doc.redo() and local.call() == [first, second],
			"Programmatic placement, undo and redo update the grid")
	var detached := SubViewport.new()
	detached.own_world_3d = true
	root.add_child(detached)
	lighting.reparent(detached, false)
	_check(local.call().is_empty(), "A detached viewport cannot keep its previous light grid")
	lighting.reparent(root, false)
	_check(local.call() == [first, second], "Restore markers on return to the original viewport")
	doc.bind_stage(null)
	lighting.free()
	host.free()
	detached.free()
