extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Geometry := preload("res://scripts/game/session/district_geometry.gd")
const Footsteps := preload("res://scripts/game/player/footsteps.gd")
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
	_direct_paving()
	await _paving_seams()
	_detached_plots()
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


func _direct_paving() -> void:
	var doc := Document.new()
	var stage := Node3D.new()
	var shore := "sand" if Document.Paving.Styles.STYLES.has("sand") else "gravel"
	for x: float in [-187.12, -84.77, 11.61, 110.49]:
		for i in 2:
			var a := x + i * 6.0
			doc.add_surface({"style": "brick", "points": [[a, .12, 4], [a + 3, .19, 4],
					[a + 2.85, .27, 6], [a, .18, 7]]})
			doc.add_surface({"style": shore, "rect": [a, 11, a + 3, 14]})
	_check(doc.bind_stage(stage) == OK, "Bind editable paving reference")
	var cells := {}
	var local_faces := {}
	for i in doc.surfaces.size():
		var patch := doc.node_for("surface", i)
		var floor := patch.get_node("WalkableSurface/Shape") as CollisionShape3D
		var cell := [doc.surfaces[i].id, Geometry._paving_cell(patch.position)]
		var faces: PackedVector3Array = cells.get(cell, PackedVector3Array())
		local_faces[patch.transform] = floor.shape.get_faces()
		faces.append_array(patch.transform * floor.shape.get_faces())
		cells[cell] = faces
	for span: int in [1, Geometry.REGION_CELLS]:
		var expected := LocalPaving.new()
		expected._paving(doc, span > 1)
		var game := Node3D.new()
		var nodes: Array[Node3D] = []
		Geometry.PavingBatch.build(doc, game, doc.surfaces, [], nodes, Geometry.CELL, span)
		_check(nodes.size() == doc.surfaces.size() and nodes.count(null) == nodes.size(),
				"Keep row indices without allocating a node per slab")
		_check(_triangles(expected) == _triangles(game), "Direct batch matches world geometry and finish")
		var pending := cells.duplicate()
		for body: StaticBody3D in game.find_children("*", "StaticBody3D", true, false):
			var world := PackedVector3Array()
			for owner: int in body.get_shape_owners():
				var shape := body.shape_owner_get_shape(owner, 0) as ConcavePolygonShape3D
				var pose: Transform3D = body.get_parent().transform * body.transform * body.shape_owner_get_transform(owner)
				_check(body.shape_owner_get_shape_count(owner) == 1 and shape and local_faces.get(pose) == shape.get_faces(),
						"Each local collision mesh and pose match the editable slab")
				world.append_array(pose * shape.get_faces())
			var cell: Variant = pending.find_key(world)
			_check(cell != null and body.get_meta(&"footing") == cell[0] and body.collision_layer == 1
					and body.collision_mask == 0, "One exact walking body per cell and footing")
			pending.erase(cell)
		_check(pending.is_empty(), "Keep every sloped top and side wall")
		expected.free()
		game.free()
	stage.free()


func _paving_seams() -> void:
	# The centre of brick 48 and the three oblique joins crossed by the
	# island's pedestrian corridors. Load just the surrounding floor cells.
	var left := Vector3(-1485.72074, .135, 506.308)
	var right := Vector3(-1470.41987, .135, 501.63006)
	var samples := [Vector3(214, .135, -138), Vector3(-320.278432, .135, 32.247361),
			Vector3(-1492.56654, .135, 141.88602), left.lerp(right, 38.0 / 58.0)]
	var nearby := {}
	for p: Vector3 in samples:
		var cell := Geometry._paving_cell(p)
		for x in range(-1, 2):
			for z in range(-1, 2):
				nearby[cell + Vector2i(x, z)] = true
	var doc := Document.new()
	var island: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://locations/luma_bay/island.json"))
	for spec: Dictionary in island.surfaces:
		if spec.style not in ["brick", "stone", "concrete"] or spec.has("strip"):
			continue
		var point: Array = spec.rect if spec.has("rect") else spec.points[0]
		var at := Vector3(point[0], 0, point[1] if spec.has("rect") else point[-1])
		if nearby.has(Geometry._paving_cell(at)):
			doc.surfaces.append(Document.Paving.decode(spec))
	island.clear()
	var stage := Node3D.new()
	var nodes: Array[Node3D] = []
	Geometry.PavingBatch.build(doc, stage, doc.surfaces, [], nodes, Geometry.CELL, Geometry.REGION_CELLS)
	root.add_child(stage)
	await physics_frame
	var space := root.world_3d.direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .36
	capsule.height = 1.8
	query.shape = capsule
	query.collision_mask = 3
	for p: Vector3 in samples:
		for shift: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var feet := p + shift * .002
			var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .43, feet - Vector3.UP * 1.1, 1)
			var floor := space.intersect_ray(ray)
			query.transform.origin = feet + Vector3.UP * .941
			_check(not floor.is_empty() and absf(floor.position.y - feet.y) <= .045
					and floor.collider.get_shape_owners().size() > 1
					and space.intersect_shape(query, 1).is_empty(), "Keep the pedestrian corridor at " + str(feet))
	stage.free()


func _detached_plots() -> void:
	var doc := Document.new()
	for x in [2, 8, 14]:
		doc.add_surface({"style": "lawn", "rect": [x, 1, x + 3, 4]})
		doc.add_surface({"style": "stone", "rect": [x, 8, x + 3, 10], "yaw": .25 if x == 8 else 0})
	doc.add_surface({"style": "worn_path", "strip": [[14, 2], [17, 3]], "width": 1.0})
	for x in [2, 8]:
		doc.add_surface({"style": "clover", "rect": [x, 14, x + 3, 17]})
	var plots: Array[Node3D] = []
	var game := Node3D.new()
	Geometry.build_paving(doc, game, doc.surfaces, Document._paths_in(doc.surfaces), plots)
	# A play copy prepared outside the tree gets its first cover in _ready.
	root.add_child(game)
	_check(not plots[0].mesh and plots[0].has_node("ParkGrassTufts") and not plots[2].mesh,
			"Draw grass above the combined base without individual meshes")
	_check(plots[4].mesh and not plots[4].footpaths.is_empty() and plots[6].has_meta(&"trail_axis"),
			"Preserve wear atlas and the editable trail axis")
	_check(Footsteps.surface(game, Vector3(3, .15, 2)) == "lawn" and
			Footsteps.surface(game, Vector3(3, .15, 15)) == "lawn",
			"Steps on a merged lawn use grass even without an individual wear atlas")
	_check(Footsteps.surface(game, Vector3(15, .15, 2.333)) == "path",
			"Steps on a worn path still use the path material")
	_check(plots[1].mesh and plots[3].mesh and plots[5].mesh,
			"Leave the complete rotated group on the regular batching path")
	game.free()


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
