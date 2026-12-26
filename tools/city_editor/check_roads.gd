extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const RoadTool := preload("res://tools/city_editor/road_tool.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const Frontage := preload("res://tools/city_editor/frontage.gd")

var doc := Document.new()
var tool := RoadTool.new()
var stage := Node3D.new()
var camera := Camera3D.new()
var canvas := Control.new()
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	root.add_child(stage)
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(camera)
	camera.fov = 46.0
	camera.far = 6000.0
	camera.current = true
	_camera_at(Vector3(38, 135, 120), Vector3(38, 0, 0))
	doc.bind_stage(stage)
	stage.add_child(tool)
	tool.setup(stage, camera, canvas, doc)
	tool.commit_road.connect(doc.add_road_pose)
	await process_frame
	await process_frame
	_sections()
	_end_profiles()
	_curve_join()
	_inactive_ports()
	_profiles()
	_grid_and_foundations()
	_driveways()
	_roadside_export()
	_check(tool.preview._mesh_root.find_children("*", "CollisionObject3D", true, false).is_empty(), "Transient preview never enters picking or physics")
	_check(tool.preview.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Port overlay leaves navigation and canvas input available")
	stage.free()
	canvas.free()
	await _editor_input()
	print("CITY_EDITOR_ROAD_CHECK ", JSON.stringify({"profiles": RoadCurve.TEMPLATES.size(), "checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _camera_at(eye: Vector3, target: Vector3) -> void:
	camera.position = eye
	camera.look_at(target, Vector3.UP)


func _driveways() -> void:
	doc.new_empty()
	doc.add_road("street_driveway_32", Vector3(-12.2, 0, .34), 27.3)
	var end: Transform3D = doc.layout.port_at(0, 2).pose
	for id: String in Frontage.APRONS:
		var fit := Frontage.align(doc, id, end.origin, 1.12)
		_check(not fit.is_empty(), id + " has an apron")
		if fit.is_empty(): continue
		var index := doc.add_object(id, fit.position, fit.yaw)
		doc.set_object_scale(index, 1.12)
		var building: Transform3D = doc.node_for("object", index).transform
		var threshold: Vector3 = building * Frontage.APRONS[id]
		_check(threshold.distance_to(end.origin + Vector3.UP * .055) < .003 and
				building.basis.z.normalized().dot(end.basis.x) > .99999, id + " meets the off-grid entrance")
		_check(tool.preview.ports.size() == 2, id + " consumes entrance")
		doc.remove("object", index)
		_check(tool.preview.ports.size() == 3, id + " releases entrance")
	var frontage := Frontage.align(doc, "side_b_records", doc.layout.pieces[0].pose * Vector3(7.42, 0, -6.4))
	_check(not frontage.is_empty() and absf(frontage.yaw + 152.7) < .01, "Facade follows an arbitrary street bearing")
	doc.new_empty()
	doc.add_object("point_relay_garage", Vector3(8, 0, 22), -12.0)
	tool.select_part("street_driveway_32")
	var garage: Transform3D = tool.preview.ports[0].pose
	_check(_click(garage.origin, false) and tool.preview.ports.size() == 2, "Attach a driveway to an existing garage")
	_check(doc.undo() and tool.preview.ports.size() == 1, "Undo makes garage socket available")
	_check(doc.redo() and tool.preview.ports.size() == 2, "Redo closes garage socket")


func _roadside_export() -> void:
	doc.new_empty()
	var x := 0.0
	for id in ["street_parking_48", "street_bus_bay", "street_retail_64", "street_taxi_bay"]:
		doc.add_road(id, Vector3(x, 0, 0))
		x += Layout.local_port(id, 1).origin.x
	_check(doc.layout.open_ports.size() == 2, "Street variants meet at standard Northspan ends")
	var path := "res://.godot/roadside-check.tscn"
	_check(doc.export_scene(path) == OK, "Save dressed streets")
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not packed:
		_check(false, "Reload streets and attachments")
		return
	var scene := packed.instantiate() as Node3D
	for item in doc.layout.roadside_objects():
		var fitting := scene.find_child(item.id + "_*", true, false) as Node3D
		_check(fitting != null and fitting.get_child_count() > 0, "Restored " + item.id)
	_check(not scene.find_children("ParkedBody", "StaticBody3D", true, false).is_empty(), "Exported parking collision")
	scene.free()


func _motion(point: Vector3, ground := true) -> void:
	var cursor := tool.preview.screen_at(point)
	var pixel := tool.preview.viewport_at(cursor)
	var hit: Variant = Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
	tool.move(hit if ground and hit is Vector3 else Vector3.INF, cursor)


func _click(point: Vector3, ground := true) -> bool:
	_motion(point, ground)
	return tool.drop(tool._world, tool._cursor)


func _sections() -> void:
	doc.new_empty()
	tool.select_part("street_straight_32")
	_check(_click(Vector3(-32, 0, 0)), "Place the first independent catalogue section")
	_check(doc.layout.pieces.size() == 1 and doc.layout.pieces[0].pose.origin.distance_to(Vector3(-32, 0, 0)) < .003, "First origin follows the picked surface")
	if doc.layout.pieces.is_empty():
		return
	var origin: Dictionary = doc.layout.port_at(0, 1)
	var target: Vector3 = origin.pose.origin
	tool.select_part("street_curve_left_90")
	_motion(target, false)
	_check(tool.preview.hovered == doc.layout.find_open(0, 1), "Pick the drawn socket even when the terrain ray misses")
	tool.rotate()
	_check(tool.input_slot == 1, "R selects another compatible end")
	var snapped := Layout.snap("street_curve_left_90", 1, origin)
	_check(_click(target, false) and doc.layout.pieces.size() == 2, "Attach a reversed bend through its projected socket")
	if doc.layout.pieces.size() != 2:
		return
	_check(doc.layout.pieces[1].pose.is_equal_approx(snapped) and doc.layout.open_ports.size() == 2, "Exact tangent and datum consume the two mated sockets")
	tool.select_part("avenue_straight_16")
	var street_end: Vector3 = doc.layout.port_at(1, 0).pose.origin
	_check(not _click(street_end) and doc.layout.pieces.size() == 2 and "профил" in tool.hint.to_lower(), "Mismatched lanes reject the candidate before insertion")
	tool.select_part("street_straight_32")
	var crossing := Vector3(-16, 0, 15)
	_motion(crossing)
	tool.rotate()
	tool.rotate()
	_check(not _click(crossing) and doc.layout.pieces.size() == 2 and "перекрыт" in tool.hint, "A level crossing fails the real travel-volume check")
	_check(doc.undo() and doc.layout.pieces.size() == 1, "Rejected placements create no undo entries")
	_check(doc.redo() and doc.layout.pieces.size() == 2, "Redo restores the socket topology")
	_camera_at(Vector3(38, 1600, 60), Vector3(38, 0, 0))
	_motion(street_end)
	_check(tool.preview.hovered == doc.layout.find_open(1, 0), "Small distant sockets stay pickable at overview scale")
	_camera_at(Vector3(38, 135, 120), Vector3(38, 0, 0))


func _end_profiles() -> void:
	doc.new_empty()
	doc.add_road_pose("street_straight_32", Transform3D(Basis.IDENTITY, Vector3(-32, 0, 0)))
	doc.add_road_pose("avenue_straight_16", Transform3D(Basis.IDENTITY, Vector3(32, 0, 0)))
	tool.select_part("street_straight_32")
	_check(not _click(Vector3.ZERO) and doc.layout.pieces.size() == 2, "Free end cannot silently close onto a different road profile")


func _curve_join() -> void:
	doc.new_empty()
	doc.add_road_pose("street_straight_32", Transform3D(Basis.IDENTITY, Vector3(-32, 0, 0)))
	var end := Vector3(96, 1.5, 23)
	doc.add_road_pose("street_straight_32", Transform3D(Basis(Vector3.UP, deg_to_rad(-27)), end))
	tool.set_curve("street")
	tool.set_rise(12)
	_check(_click(Vector3.ZERO, false) and tool.step == 1, "First click takes the start socket")
	_check(_click(Vector3(49, 0, 7)) and tool.step == 2, "Second click records a tangent point")
	_check(tool.back() and tool.step == 1, "Escape reopens the last construction step")
	_click(Vector3(48, 0, 2))
	_motion(end, false)
	_check(tool.preview._strip.visible and tool.preview._paths.size() == 3, "The cursor previews the centreline and both road edges")
	_check(_click(end, false) and doc.layout.pieces.size() == 3 and doc.layout.open_ports.size() == 2, "Third click closes both sockets")
	if doc.layout.pieces.size() == 3:
		var curve := Layout.alignment(doc.layout.pieces[2])
		var axis := curve.frame_at(curve.length).basis.x
		_check(is_equal_approx(curve.rise, end.y) and absf(rad_to_deg(atan2(axis.z, axis.x)) - 27.0) < .02, "Destination position, height and terminal tangent override the free rise")
		_check(doc.node_for("road", 2).get_node_or_null("RoadCollision") != null, "Committed freehand road has a real collision body")
	var open_end: Vector3 = doc.layout.port_at(1, 1).pose.origin
	_click(open_end, false)
	doc.new_empty()
	_check(tool.step == 0 and tool.preview.ports.is_empty(), "Replacing the document discards stale construction sockets")


func _inactive_ports() -> void:
	tool.set_tool(false)
	doc.new_empty()
	doc.add_road("street_straight_32", Vector3.ZERO)
	doc.add_object("palisade_bench", Vector3(-12, 0, 20))
	doc.add_object("point_relay_garage", Vector3(12, 0, 40))
	doc.add_object("mesa_starter", Vector3(90, 0, 42))
	_check(tool._ports.is_empty() and tool.preview.ports.is_empty(), "No socket work outside road tools")
	tool.select_part("street_driveway_32")
	_check(tool.preview.ports.size() == 4 and tool.preview.ports[2].piece == -2 and tool.preview.ports[3].piece == -3
			and tool.preview.ports.slice(0, 2) == doc.layout.open_ports, "Road ends precede the garage on activation")
	tool.set_tool(false)
	_check(doc.remove("object", 0) and doc.set_object_scale(0, 1.1)
			and doc.set_transform("object", 0, Vector3(44, 0, 50), 24) and doc.undo() and doc.redo(),
			"Move and renumber a garage while editing objects")
	_check(tool._ports.is_empty(), "Undo and redo keep the inactive tool idle")
	tool.set_curve("alley")
	_check(tool.preview.ports.size() == 4 and tool.preview.ports == Frontage.open_ports(doc)
			and tool.preview.ports[2].piece == -1 and tool.preview.ports[3].piece == -2,
			"Curve mode picks up the new garage index and transform")
	tool.set_tool(false)
	doc.new_empty()
	tool.select_part("street_straight_32")
	_check(tool.preview.ports.is_empty(), "A replacement plan cannot reuse old sockets")


func _profiles() -> void:
	for id: String in RoadCurve.TEMPLATES:
		doc.new_empty()
		tool.set_curve(id)
		tool.set_rise(3.0)
		var start := Vector3(-32, 0, -16)
		_motion(start)
		if id == "rail":
			tool.rotate()
		_click(start)
		_click(Vector3(8, 0, -16))
		var end := Vector3(62, 0 if id == "canal" else 3, 8)
		var added := _click(end)
		_check(added and doc.layout.pieces.size() == 1, "Three-click construction of " + id)
		if doc.layout.pieces.size() != 1:
			continue
		var record: Dictionary = doc.layout.pieces[0]
		var curve := Layout.alignment(record)
		_check(curve.profile == id and is_equal_approx(curve.rise, end.y) and doc.layout.port_at(0, 1).pose.origin.distance_to(end) < .004,
				"Free rise and cursor projection match the finished " + id)
		if id == "rail":
			_check(curve.backwards and doc.layout.port_at(0, 0).profile == "avenue_rail_end", "Reverse monorail keeps the proper handed sockets")
	doc.new_empty()
	tool.set_curve("street")
	tool.set_rise(60)
	_click(Vector3.ZERO)
	_click(Vector3(30, 0, 0))
	_check(not _click(Vector3(60, 60, 0)) and doc.layout.pieces.is_empty() and tool.step == 2, "Excessive rest-to-rest grade fails without losing editable points")


func _grid_and_foundations() -> void:
	doc.new_empty()
	tool.select_part("street_straight_32")
	tool.set_grid(true, 4)
	_click(Vector3(11.1, 0, 5.9))
	_check(doc.layout.pieces.size() == 1 and doc.layout.pieces[0].pose.origin.is_equal_approx(Vector3(12, 0, 4)), "Detached road placement uses the chosen grid spacing")
	tool.set_grid(false, 4)
	var at := Vector3(-1750, 16, 180)
	var record := {"id": "viaduct_span_32", "pose": Transform3D(Basis.IDENTITY, at)}
	_check(absf(tool._overlap._bounds(record).position.y + 16.45) < .02, "Viaduct clearance includes the foundation at construction grade")


func _editor_input() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 800)
	var app := (load("res://scenes/city_editor.tscn") as PackedScene).instantiate()
	app.remember_panels = false
	root.add_child(app)
	app.command("new")
	app.navigation.frame_from(Vector3(38, 135, 120), Vector3(38, 0, 0))
	await physics_frame
	await physics_frame
	await process_frame
	app.panels.find_asset.text = "street_straight_32"
	app.panels.find_asset.text_changed.emit("street_straight_32")
	var row: TreeItem = app.panels.catalog.get_root().get_first_child().get_first_child()
	row.select(0)
	app.panels.catalog.item_selected.emit()
	var overlay: Control = app.roads.preview
	_mouse(overlay.screen_at(Vector3(-32, 0, 0)), MOUSE_BUTTON_LEFT)
	_check(app.doc.layout.pieces.size() == 1, "A catalogue row followed by a real LMB over the SubViewport places a road")
	var next: Vector2 = overlay.screen_at(Vector3.ZERO)
	_motion_event(next)
	_key_event(KEY_R)
	_mouse(next, MOUSE_BUTTON_RIGHT)
	_check(app.doc.layout.pieces.size() == 1 and app.roads.input_slot == 1, "R changes end while RMB stays with navigation")
	_mouse(next, MOUSE_BUTTON_LEFT)
	_check(app.doc.layout.pieces.size() == 2 and app.doc.layout.open_ports.size() == 2, "The editor submits the snapped section to its live document")
	_key_event(KEY_5)
	var profiles: OptionButton = app.panels.route_profile
	profiles.select(RoadCurve.TEMPLATES.keys().find("street"))
	profiles.item_selected.emit(profiles.selected)
	app.panels.rise.value = 3
	var start: Vector2 = overlay.screen_at(Vector3(32, 0, 0))
	_mouse(start, MOUSE_BUTTON_LEFT)
	_key_event(KEY_ESCAPE)
	_check(app.roads.active and app.roads.step == 0, "Escape undoes the active point in the editor canvas")
	_mouse(start, MOUSE_BUTTON_LEFT)
	_mouse(overlay.screen_at(Vector3(63, 0, 1)), MOUSE_BUTTON_LEFT)
	var end: Vector2 = overlay.screen_at(Vector3(96, 3, 18))
	_motion_event(end)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		for i in 12:
			await process_frame
		_motion_event(end)
		await RenderingServer.frame_post_draw
		var folder := "res://.godot/city-editor-qa/" + RenderingServer.get_current_rendering_method()
		DirAccess.make_dir_recursive_absolute(folder)
		_check(root.get_texture().get_image().save_jpg(folder + "/drawing-road.jpg", .94) == OK, "Save the full editor road preview")
	_mouse(end, MOUSE_BUTTON_LEFT)
	_check(app.doc.layout.pieces.size() == 3 and app.doc.layout.pieces[-1].id == "drawn" and is_equal_approx(app.doc.layout.pieces[-1].curve.end[1], 3.0),
			"Three canvas clicks from the curve toolbar create the graded road in the editor")
	app.free()


func _motion_event(pos: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move, true)


func _mouse(pos: Vector2, button: MouseButton) -> void:
	_motion_event(pos)
	var event := InputEventMouseButton.new()
	event.position = pos
	event.global_position = pos
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _key_event(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)
