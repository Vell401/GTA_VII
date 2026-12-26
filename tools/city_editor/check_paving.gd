extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const SCENE := preload("res://scenes/city_editor.tscn")
const Patch := preload("res://scripts/world/paving_patch.gd")
const Frontage := preload("res://tools/city_editor/frontage.gd")
const OUT := "res://.godot/city-editor-paving/"

var app: Editor
var errors: Array[String] = []
var checks := 0
var folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, action: String) -> void:
	checks += 1
	if not ok:
		errors.append(action)
		push_error(action)


func _settle() -> void:
	await physics_frame
	await physics_frame
	await process_frame


func _mouse(at: Vector3, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = app.outline.screen(at)
	app.canvas.gui_input.emit(e)


func _click(x: float, z: float) -> void:
	var p := Vector3(x, app.placement.paving.height, z)
	_mouse(p, true)
	_mouse(p, false)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)


func _hit(x: float, z: float) -> Dictionary:
	var from := Vector3(x, 4, z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8, 1)
	return app.stage.get_world_3d().direct_space_state.intersect_ray(query)


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	folder = OUT + ("headless-" if DisplayServer.get_name() == "headless" else "") + renderer + "/"
	DirAccess.make_dir_recursive_absolute(folder)
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1280, 720)
	app = SCENE.instantiate()
	app.remember_panels = false
	root.add_child(app)
	await _settle()
	await _tools()
	await _files()
	await _lawn_paths()
	_compare_cover()
	await _streaming()
	_snap_index()
	_import_grid()
	app._replace_plan("new")
	app.command("paving_example")
	await _settle()
	_check(app.doc.surfaces.size() == 10 and app.doc.file_path.is_empty() and not app.doc.dirty, "Open the paving and trail example as an editable plan")
	var styles := {}
	for row in app.doc.surfaces: styles[row.id] = true
	_check(styles.size() == Patch.Styles.STYLES.size(), "Every paving style and the worn-path brush load through the example panel")
	var beach := _hit(-30.8, 24.7)
	_check(not beach.is_empty() and beach.collider.get_meta(&"footing", "") == "sand"
			and preload("res://scripts/game/player/footsteps.gd").surface(app.stage, beach.position) == "path",
			"Use the loose sand grip and a soft footstep at the edge of the court")
	_check(Patch.Styles.material_for("sand").shader != Patch.Styles.material_for("gravel").shader,
			"Wind ripples only on beach sand")
	var lot := app.doc.catalog.instantiate_object(Editor.Document.Catalog.LAWN_ID)
	var lawn := lot.get_node("Surface") as MeshInstance3D
	var lawn_index := app.doc.surfaces.find_custom(func(row: Dictionary) -> bool: return row.id == "lawn")
	var drawn := app.doc.node_for("surface", lawn_index) as MeshInstance3D
	_check(drawn != null and drawn.get_active_material(0).shader == lawn.get_active_material(0).shader,
			"Painted park and the existing Marea lawn use the same turf shader")
	lot.free()
	for probe in [[-27.0, 6.37, "road"], [-27.0, 6.43, "surface"], [-28.0, 9.02, "surface"], [-18.98, 17.0, "surface"]]:
		var hit := _hit(probe[0], probe[1])
		var pick := app.doc.identify_node(hit.get("collider"))
		_check(pick.get("kind") == probe[2] and absf(hit.get("position", Vector3.INF).y - .15) < .008, "Walkable shared edge at %s" % str(probe))
	var snap_point := app.placement.paving.snap_point(Vector3(23, .15, -6.59), 1)
	_check(absf(snap_point.z + 6.4) < .002, "Snap to the actual 6.40 m residential street edge")
	await _walk_seams()
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless": await _capture()
	print("CITY_EDITOR_PAVING_CHECK ", JSON.stringify({"checks": checks, "errors": errors, "renderer": renderer}))
	app.free()
	quit(0 if errors.is_empty() else 1)


func _snap_index() -> void:
	app._replace_plan("new")
	var doc := app.doc
	var tool := app.placement.paving
	doc.add_road("street_straight_32", Vector3(-80, 0, -70.1))
	var point := Vector3(-64, .15, -63.85)
	var fit := Frontage.align(doc, "side_b_records", point)
	var streets := app.placement._streets
	_check(not fit.is_empty() and Frontage.align(doc, "side_b_records", point, 1, -1, streets) == fit
			and is_equal_approx(tool.snap_point(point, 1).z, -63.7), "Snap on a negative cell boundary")
	doc.set_transform("road", 0, Vector3(150, 0, 130), 37)
	var other: Vector3 = doc.layout.pieces[0].pose * Vector3(16, .15, 6.44)
	var rotated := Frontage.align(doc, "side_b_records", other)
	_check(not rotated.is_empty() and app.placement._streets.near(point).is_empty()
			and Frontage.align(doc, "side_b_records", other, 1, -1, app.placement._streets) == rotated
			and tool.snap_point(point, 1).z == -64.0, "Move and rotate both snapping targets")
	_check(doc.undo() and not app.placement._streets.near(point).is_empty()
			and is_equal_approx(tool.snap_point(point, 1).z, -63.7), "Undo restores curb guides")
	_check(doc.redo() and app.placement._streets.near(point).is_empty()
			and tool.snap_point(point, 1).z == -64.0, "Redo retires the old guides")
	var edges := tool._streets
	var patch := doc.add_surface({"style": "stone", "rect": [0, .3, 5, 5]})
	var probe := Vector3(2, .15, .41)
	_check(edges == tool._streets and is_equal_approx(tool.snap_point(probe, 1).z, .3),
			"Adding a patch leaves the road guides intact")
	tool.edit(patch)
	_check(tool.snap_point(probe, 1).z == 0.0, "Ignore the edited patch itself")
	tool.clear()
	_check(is_equal_approx(tool.snap_point(probe, 1).z, .3), "Restore guides when editing ends")
	var indexed := tool._patches
	var guide := indexed.near(probe)[0]
	_check(doc.set_surface_style(patch, "brick") and is_same(guide, tool._patches.near(probe)[0]),
			"Keep the original snap contour when only the finish changes")
	var second := doc.add_surface({"style": "brick", "rect": [1, -.30, 5, -4]})
	_check(second == 1 and tool._patches == indexed and indexed.near(probe).size() == 2,
			"Append a nearby surface without rebuilding the other guides")
	var other_cell := Vector3(-130, .15, 135)
	_check(doc.set_transform("surface", patch, other_cell, 36) and tool._patches == indexed
			and indexed.near(probe).size() == 1 and indexed.near(other_cell)[0].patch == patch,
			"Moving across several cells drops the old guide")
	_check(doc.undo() and indexed.near(other_cell).is_empty() and indexed.near(probe)[0].patch == patch
			and indexed.near(probe)[1].patch == second, "Undo preserves patch priority on a shared boundary")
	_check(doc.remove("surface", patch) and tool._patches.near(probe)[0].patch == 0
			and doc.undo() and tool._patches.near(probe)[1].patch == 1, "Renumber later contours on deletion and insertion")
	indexed = tool._patches
	_check(doc.remove("surface", second) and tool._patches == indexed and indexed.near(probe).size() == 1,
			"Drop the last patch without resetting earlier guides")
	var trail := doc.add_surface({"style": "worn_path", "strip": [[-5, 0], [8, 0]], "width": 1.0})
	_check(trail == 1 and indexed.near(probe).size() == 1 and doc.undo() and tool._patches == indexed,
			"Trail edits do not insert snap guides")
	var grid := Frontage.SnapGrid.new()
	grid.insert({"index": 1}, AABB(Vector3(-65, 0, -1), Vector3(1, 1, 2)))
	grid.insert({"index": 2}, AABB(-Vector3.ONE * 1.0e6, Vector3.ONE * 2.0e6))
	_check(grid.near(Vector3(-64, 0, 0)) == [{"index": 1}, {"index": 2}],
			"Keep document order when a large surface falls back to a scan")


func _import_grid() -> void:
	var grid := Patch.ImportGrid.new()
	var rows: Array[Dictionary] = []
	for spec in [
			{"style":"brick", "rect":[-50,-50,-15,-15]},
			{"style":"stone", "rect":[-41,-40,-32,-32], "y":3},
			{"style":"worn_path", "strip":[[-24,-39],[-65,-20]], "width":1.0},
			{"style":"lawn", "rect":[-32,-32,0,-12]},
			{"style":"concrete", "rect":[-39,-47,-38,31], "yaw":.76},
			{"style":"gravel", "rect":[-9000,-9000,9000,9000]},
			{"style":"brick", "points":[[-48,-49],[-26,-39],[-41,-25]]}]:
		var patch := Patch.decode(spec)
		var candidates := grid.insert(patch, rows.size())
		var expected := []
		var actual := []
		for i in rows.size():
			if Patch.overlaps(rows[i], patch):
				expected.append(i)
		for i: int in candidates:
			if Patch.overlaps(rows[i], patch):
				actual.append(i)
		_check(actual == expected, "Import preserves coplanar conflicts in document order")
		rows.append(patch)


func _walk_seams() -> void:
	var walker := app.navigation.walker.duplicate() as CharacterBody3D
	(walker.get_child(0) as CollisionShape3D).disabled = false
	app.stage.add_child(walker)
	walker.position = Vector3(-4.5, .152, 5.8)
	var grounded := true
	for i in 90:
		await physics_frame
		walker.velocity = Vector3(0, -1.5, 4)
		walker.move_and_slide()
		if i >= 3 and not walker.is_on_floor(): grounded = false
	_check(grounded and walker.position.z > 11.4 and absf(walker.position.y - .15) < .02,
			"Editor capsule walks from the street across concrete and brick")
	walker.free()


func _tools() -> void:
	app.command("new")
	app.navigation.frame_from(Vector3(0, 20, 17), Vector3.ZERO)
	await _settle()
	_key(KEY_6)
	var tool := app.placement.paving
	_check(app.placement.mode == "pave" and app.shell.active[1] == "paving", "Shortcut opens the paving tool and dock")
	_click(-4, -2)
	_click(3, 2)
	_check(app.doc.surfaces.size() == 1 and tool.points.is_empty(), "Two canvas clicks complete one rectangle")
	if app.doc.surfaces.is_empty(): return
	await _settle()
	var hit := _hit(1, 0)
	_check(app.doc.identify_node(hit.get("collider")) == app.doc.selection and absf(hit.position.y - .15) < .002, "Visible top and physical floor coincide")
	app.doc.set_surface_style(0, "brick")
	var floor_body := hit.get("collider") as StaticBody3D
	_check(app.doc.surfaces[0].id == "brick" and floor_body.get_meta(&"footing") == "brick"
			and app.doc.undo() and app.doc.surfaces[0].id == "concrete" and floor_body.get_meta(&"footing") == "concrete"
			and app.doc.redo() and floor_body.get_meta(&"footing") == "brick", "Change a finish and undo/redo on the same floor")
	app.command("edit_paving")
	_mouse(Vector3(3, .15, 2), true)
	_mouse(Vector3(4, .15, 3), false)
	_key(KEY_ENTER)
	_check(tool.edit_index == -1 and app.doc.bounds_for("surface", 0).end.x > 3.9, "Drag a saved rectangle corner and apply it")
	app.panels.paving_form.select(1)
	app.panels.paving_form.item_selected.emit(1)
	for coord in [[-8,-2], [-6,-2], [-6,0], [-7,0], [-7,3], [-8,3]]:
		_click(coord[0], coord[1])
	_key(KEY_ENTER)
	_check(app.doc.surfaces.size() == 2, "Complete a concave outline from the dock")
	await _settle()
	_check(app.doc.identify_node(_hit(-7.5, 2.5).get("collider")).get("kind") == "surface" and
			app.doc.identify_node(_hit(-6.5, 2.5).get("collider")).is_empty(), "Concave top and collision leave the notch open")
	var count := app.doc.surfaces.size()
	_click(6, 3)
	_key(KEY_ESCAPE)
	_check(tool.points.is_empty() and app.doc.surfaces.size() == count, "Esc removes the pending point")


func _files() -> void:
	var doc := app.doc
	doc.new_empty()
	var rect := {"style": "concrete", "rect": [0,0,4,4]}
	_check(doc.add_surface(rect) == 0, "World-coordinate rectangle")
	_check(doc.add_surface({"style":"stone", "rect":[4,0,8,4]}) == 1, "Shared edge is accepted")
	_check(doc.add_surface(rect) == -1, "Coplanar area overlap is rejected")
	_check(doc.add_surface({"style":"stone","rect":[0,0,4,4],"y":3}) == 2, "Independent upper terrace")
	_check(doc.add_surface({"style":"gravel","strip":[[12,0],[12,7],[17,7]],"width":2.4}) == 3, "One bent ribbon with a width")
	_check(doc.add_surface({"style":"lawn","points":[[-5,0,0],[-1,0,0],[-1,1,6],[-5,1,6]]}) == 4, "Per-vertex ground elevation")
	var folded := Patch.decode({"style":"stone","points":[[12,0,20],[15,0,20],[15,1,24],[12,0,24]]})
	_check(Patch.overlaps(folded, folded), "Repeated non-planar paving cannot flicker along a shared facet")
	var tile := Patch.decode({"style":"stone", "points":[[483.33569,106.01773],
			[474.3485,106.49786], [475.54401,128.87594], [492.75946,127.95624]]})
	var saved_tile := Patch.decode(JSON.parse_string(JSON.stringify(Patch.encode(tile))))
	_check(not saved_tile.is_empty() and tile.pose == saved_tile.pose and tile.ring == saved_tile.ring,
			"Slanted paving keeps its shared vertices after saving and reopening")
	_check(doc.add_surface({"style":"bad","rect":[0,0,1,1]}) < 0 and
			doc.add_surface({"style":"stone","points":[[0,0],[6,6],[0,6],[6,0]]}) < 0 and
			doc.add_surface({"style":"stone","rect":[0,0,0,4]}) < 0, "Bad style, bow-tie and zero area are rejected")
	await _settle()
	_check(absf(_hit(-3, 3).get("position", Vector3.INF).y - .5) < .006, "Capsule support halfway up a sloped contour")
	_check(doc.set_transform("surface", 0, Vector3(23, .15, 2), 28), "Rotate and move a rectangle")
	doc.select("surface", 3)
	_check(doc.duplicate_selection(Vector3(0,0,14)) and doc.remove("surface", 0) and doc.undo() and doc.undo(), "Duplicate, delete and restore patches")
	var record: Dictionary = Patch.encode(doc.surfaces[0])
	var json := folder + "paving.json"
	_check(doc.save_json(json) == OK and doc.new_empty() == OK and doc.load_json(json) == OK, "Save and reopen a mixed paving plan")
	if doc.surfaces.size() != 5:
		_check(false, "All five saved surfaces restored")
		return
	var roundtrip := Patch.encode(doc.surfaces[0])
	_check(record.has("rect") and roundtrip.rect == record.rect and absf(record.yaw - roundtrip.yaw) < .00001, "Rotated rectangle preserves its two corners and angle")
	_check(Patch.encode(doc.surfaces[3]).has("strip") and Patch.encode(doc.surfaces[1]).has("rect"), "Compact authored forms survive a round trip")
	var bad := folder + "bad.json"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(json))
	data.surfaces.append({"style": "unknown", "rect": [0,0,1,1]})
	var file := FileAccess.open(bad, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_check(doc.load_json(bad) == ERR_INVALID_DATA and doc.file_path == json and doc.surfaces.size() == 5, "Invalid file leaves the current document intact")
	var path := folder + "district.tscn"
	_check(doc.export_scene(path) == OK, "Export standalone district")
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not packed:
		_check(false, "Reload exported scene")
		return
	var restored := packed.instantiate()
	var patches := restored.get_node_or_null("Surfaces")
	_check(patches != null and patches.get_child_count() == 5, "Export contains five surface meshes")
	if patches:
		var mesh := patches.get_child(3) as MeshInstance3D
		_check(mesh != null and mesh.mesh.surface_get_material(0) != null and mesh.get_node("WalkableSurface/Shape").shape is ConcavePolygonShape3D, "Reload exact mesh, material and collider")
	restored.free()


func _plants(node: Node) -> int:
	var total := 0
	for batch: MultiMeshInstance3D in node.find_children("*", "MultiMeshInstance3D", true, false):
		total += batch.multimesh.instance_count
	return total


func _has_wear(node: MeshInstance3D) -> bool:
	var value: Variant = node.get_active_material(0).get_shader_parameter("worn_lawn_tile_metres")
	return value is float and value > 0


func _check_cover(node: MeshInstance3D, detail_range: float) -> void:
	for batch: MultiMeshInstance3D in node.find_children("*", "MultiMeshInstance3D", true, false):
		var bounds := batch.global_transform * batch.multimesh.get_aabb()
		_check(is_equal_approx(batch.visibility_range_end, detail_range + bounds.size.length() * .5),
				"Cull grass beyond the shader fade at the nearest edge of " + str(batch.name))


func _compare_cover() -> void:
	# Loading a plan in parallel must scatter exactly the same plants as
	# adding each lawn separately, including the tiles of a larger patch.
	var plots: Array[Node3D] = []
	for i in 6:
		var style := "lawn" if i % 2 == 0 else "clover"
		var width := 14 if i < 2 else 4
		var row := Patch.decode({"style": style, "rect": [i * 20, 0, i * 20 + width, width], "yaw": .31})
		plots.append(Patch.build(row))
	Patch.prepare_plots(plots)
	for plot in plots:
		root.add_child(plot)
		var buffers := _cover_buffers(plot)
		plot._grow()
		_check(not buffers.is_empty() and buffers == _cover_buffers(plot), "Reproduce vegetation after repainting")
		plot.free()


func _cover_buffers(plot: Node3D) -> Dictionary:
	var buffers := {}
	for batch: MultiMeshInstance3D in plot.find_children("*", "MultiMeshInstance3D", true, false):
		buffers[batch.name] = [batch.multimesh.instance_count, batch.multimesh.buffer, batch.visibility_range_end]
	return buffers


func _approach(stream: Patch.LawnStream, point: Vector3) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		stream.focus(point)
		if stream._working.is_empty() and stream._pending.is_empty():
			return
		await process_frame
	_check(false, "Complete grass jobs near the visitor")


func _streaming() -> void:
	var plan := Editor.Document.new()
	for i in Patch.LawnStream.MIN_PLOTS:
		plan.add_surface({"style": "lawn" if i % 2 == 0 else "clover",
				"rect": [i * 100.0, 0, i * 100.0 + 5, 6]})
	var stage := Node3D.new()
	root.add_child(stage)
	_check(plan.bind_stage(stage) == OK, "Bind a city of widely separated lawns")
	var stream := plan._content.get_node("NearbyGrass") as Patch.LawnStream
	stream.set_process(false)
	var first := plan.node_for("surface", 0) as Patch.LawnSurface
	var second := plan.node_for("surface", 1) as Patch.LawnSurface
	_check(first.streamed and second.streamed and _cover_buffers(first).is_empty()
			and first.has_node("WalkableSurface") and first.get_active_material(0) != null,
			"Keep ground and collision while distant blades are absent")
	var expected := Patch.build(plan.surfaces[0])
	root.add_child(expected)
	var reference := _cover_buffers(expected)
	expected.free()
	await _approach(stream, Vector3.ZERO)
	_check(not reference.is_empty() and _cover_buffers(first) == reference and _cover_buffers(second).is_empty(),
			"An approaching camera gets the exact original grid")
	# Play mode folds the grass bed into a larger pavement mesh.
	second.mesh = null
	await _approach(stream, Vector3(100, 1, 0))
	_check(_cover_buffers(first).is_empty() and _cover_buffers(second).size() == 3,
			"Unload the far lawn and grow all three clover batches on the merged surface")
	await _approach(stream, Vector3.ZERO)
	_check(_cover_buffers(first) == reference, "Return to the same grass without resampling the rest of the city")
	stream.focus(Vector3(200, 1, 0))
	var third := plan.node_for("surface", 2) as Patch.LawnSurface
	third.configure(Patch.decode({"style": "lawn", "rect": [201, 2, 206, 8]}), [])
	var edited := _cover_buffers(third)
	await _approach(stream, Vector3(200, 1, 0))
	_check(not third.streamed and not edited.is_empty() and edited == _cover_buffers(third),
			"Moving a patch invalidates the previous worker result")
	stream.focus(Vector3(300, 1, 0))
	stage.free()
	var path := folder + "grass-stream.tscn"
	_check(plan.export_scene(path) == OK, "Export a district with local grass detail")
	var scene := (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	stream = scene.get_node("Surfaces/NearbyGrass") as Patch.LawnStream
	stream.set_process(false)
	first = scene.get_node("Surfaces").get_child(0) as Patch.LawnSurface
	_check(first.streamed and _cover_buffers(first).is_empty(), "Packed scene initializes grass only on approach")
	await _approach(stream, Vector3.ZERO)
	_check(reference == _cover_buffers(first), "Export uses the same grass seed and density")
	scene.free()


func _lawn_paths() -> void:
	var doc := app.doc
	doc.new_empty()
	doc.add_surface({"style":"lawn", "rect":[-6,-3,0,3]})
	doc.add_surface({"style":"clover", "rect":[0,-3,6,3]})
	app.navigation.frame_from(Vector3(0, 15, 11), Vector3.ZERO)
	app.command("pave")
	var menu: OptionButton = app.panels.paving_style
	for i in menu.item_count:
		if menu.get_item_metadata(i) == Patch.Styles.TRAIL:
			menu.select(i)
			menu.item_selected.emit(i)
			break
	await _settle()
	var park := doc.node_for("surface", 0) as MeshInstance3D
	var clover := doc.node_for("surface", 1) as MeshInstance3D
	var plants := _plants(park) + _plants(clover)
	_check_cover(park, Patch.Styles.Park.DETAIL_RANGE)
	_check_cover(clover, Patch.Styles.Clover.DETAIL_RANGE)
	_check(plants > 100 and app.placement.paving.form == "strip" and app.panels.paving_form.disabled,
			"Both lawn styles grow vegetation and the trail palette selects a brush")
	var center := Vector3(1, .15, .55)
	_mouse(Vector3(-4, .15, -.5), true)
	for spot: Vector3 in [Vector3(-2, .15, -.05), center, Vector3(3.2, .15, .4)]:
		var move := InputEventMouseMotion.new()
		move.position = app.outline.screen(spot)
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		app.canvas.gui_input.emit(move)
	_mouse(Vector3(4, .15, .22), false)
	if doc.surfaces.size() != 3:
		_check(false, "Dragging the brush commits one editable stroke at release")
		return
	var trail := doc.surfaces[2]
	_check(trail.id == Patch.Styles.TRAIL and trail.controls.size() >= 3 and doc.trail_at(center) == 2,
			"Curved stroke retains the brush centreline and can be picked on grass")
	_check(_has_wear(park) and _has_wear(clover) and _plants(park) + _plants(clover) < plants,
			"Stroke crosses the seam and clears raised blades on both materials")
	_check(doc.identify_node(_hit(1, .55).get("collider")).get("index") == 1 and
			doc.node_for("surface", 2).find_children("*", "CollisionShape3D", true, false).is_empty(), "Feet stay on the original lawn")
	_check(doc.undo() and not _has_wear(park) and not _has_wear(clover) and _plants(park) + _plants(clover) == plants,
			"One undo restores both original lawns")
	_check(doc.redo() and _has_wear(park) and _has_wear(clover), "Redo restores both sides of the trail")
	app.command("select")
	_click(1, .55)
	_check(doc.selection == {"kind": "surface", "index": 2}, "Clicking the path selects its editable axis above the grass")
	app.command("edit_paving")
	app.panels.paving_width.value = 1.65
	_key(KEY_ENTER)
	_check(is_equal_approx(doc.surfaces[2].width, 1.65) and doc.undo() and
			is_equal_approx(doc.surfaces[2].width, trail.width), "Edit and undo brush width on an existing path")
	app.command("pave")
	_click(-4, 1.25)
	_click(-2, 1.8)
	_check(doc.surfaces.size() == 3 and app.placement.paving.points.size() == 2, "Clicks lay anchors without committing a dragged stroke")
	_key(KEY_ENTER)
	_check(doc.surfaces.size() == 4 and doc.undo(), "Enter commits the anchor-defined stroke")
	_check(doc.set_transform("surface", 2, trail.pose.origin + Vector3.UP * 4, 17) and not _has_wear(park) and
			not _has_wear(clover) and doc.undo() and _has_wear(park), "A trail on another level does not paint the lower lawn")
	doc.set_surface_style(0, "clover")
	park = doc.node_for("surface", 0)
	_check(park.get_node_or_null("CloverTrifoliate") != null and _has_wear(park), "Restyling retains the path")
	doc.add_object(Editor.Document.Catalog.LAWN_ID, Vector3(34, .15, 0), 25)
	doc.set_object_scale(0, .7)
	doc.add_surface({"style":"worn_path", "strip":[[31,0],[34,1],[37,0]], "width":1.1})
	var lot := doc.node_for("object", 0).get_node("Surface") as MeshInstance3D
	_check(_plants(lot) > 0 and _has_wear(lot), "A rotated and scaled Marea park accepts the same brush")
	_check_cover(lot, Patch.Styles.Park.DETAIL_RANGE)
	var grass_batch := lot.find_children("*", "MultiMeshInstance3D", true, false).front() as MultiMeshInstance3D
	_check(is_equal_approx(grass_batch.global_basis.x.length(), 1) and
			is_equal_approx(lot.get_active_material(0).get_shader_parameter("worn_lawn_uv_metres"), .7),
			"Scaling a lot preserves grass blade size and the brush width in world metres")
	var json := folder + "lawns.json"
	_check(doc.save_json(json) == OK and doc.new_empty() == OK and doc.load_json(json) == OK,
			"Reopen both editable stroke centrelines from compact JSON")
	var scene := folder + "lawns.tscn"
	_check(doc.export_scene(scene) == OK, "Export worn lawns with planting recipes")
	var district := (load(scene) as PackedScene).instantiate()
	var exported: MeshInstance3D = district.get_node("Surfaces").get_child(0)
	_check(_plants(exported) == 0, "Export stores compact planting recipes")
	root.add_child(district)
	_check(_plants(exported) > 0 and _has_wear(exported) and
			_has_wear(district.get_node("Objects").get_child(0).get_node("Surface")),
			"Standalone packed district regrows both the grass and its paths")
	district.free()

func _capture() -> void:
	app.shell.set_panel("catalog", false)
	app.command("pave")
	app.placement.paving.leave()
	var start := Time.get_ticks_msec()
	for i in 12: await RenderingServer.frame_post_draw
	print("PAVING_CAPTURE ", RenderingServer.get_video_adapter_name(), " ", app.viewport.size, " warmup_ms=", Time.get_ticks_msec() - start)
	root.get_texture().get_image().save_jpg(folder + "tool.jpg", .95)
	app.command("select")
	app.shell.set_panel("paving", false)
	var view: Dictionary = app.doc.presentation.camera
	var shots := [[Editor.Document.Layout.point(view.eye), Editor.Document.Layout.point(view.focus)]]
	for x in [-18.0, -10.0, -2.0]:
		shots.append([Vector3(x, 1.8, 9.8), Vector3(x + 7, .60, 22.1)])
	for i in shots.size():
		app.navigation.frame_from(shots[i][0], shots[i][1])
		for version: String in ["before", "after"]:
			for j in app.doc.surfaces.size():
				app.doc.node_for("surface", j).visible = version == "after"
			for n in 12: await RenderingServer.frame_post_draw
			var frame := app.viewport.get_texture().get_image()
			_check(frame.save_jpg(folder + "%s-%d.jpg" % [version, i], .96) == OK, "Save paving view")
