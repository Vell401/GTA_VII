extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const SCENE := preload("res://scenes/city_editor.tscn")
const Patch := preload("res://scripts/world/paving_patch.gd")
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
	app._replace_plan("new")
	app.command("paving_example")
	await _settle()
	_check(app.doc.surfaces.size() == 7 and app.doc.file_path.is_empty() and not app.doc.dirty, "Open editable six-style sample as a new document")
	var styles := {}
	for row in app.doc.surfaces: styles[row.id] = true
	_check(styles.size() == 6, "All six library styles load through the example panel command")
	var lot := app.doc.catalog.instantiate_object(Editor.Document.Catalog.LAWN_ID)
	var lawn := lot.get_node("Surface") as MeshInstance3D
	var lawn_index := app.doc.surfaces.find_custom(func(row: Dictionary) -> bool: return row.id == "lawn")
	var drawn := app.doc.node_for("surface", lawn_index) as MeshInstance3D
	_check(drawn != null and drawn.get_active_material(0) == lawn.get_active_material(0),
			"Drawn grass and the existing Marea lawn use the same turf material")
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
	_check(app.doc.surfaces[0].id == "brick" and app.doc.undo() and app.doc.surfaces[0].id == "concrete" and app.doc.redo(), "Change a finish and undo/redo")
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
