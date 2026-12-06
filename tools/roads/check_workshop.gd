extends SceneTree

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
const Workshop := preload("res://tools/roads/workshop.gd")
const SCENE := preload("res://scenes/road_workshop.tscn")

var errors: Array[String] = []
var samples := 0
var workshop: Workshop
var output_dir: String


func _initialize() -> void:
	_run.call_deferred()


func _check(success: bool, message: String) -> void:
	if not success:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	output_dir = "res://.godot/road-kit-qa/" + renderer
	DirAccess.make_dir_recursive_absolute(output_dir)
	workshop = SCENE.instantiate()
	root.add_child(workshop)
	current_scene = workshop
	await process_frame
	await process_frame
	_check(workshop.layout.pieces.size() == 9, "Starting assembly")
	_check(workshop.layout.open_ports.size() == 2, "Two open ports in assembled example")
	_check(not workshop.files.visible, "File dialog hidden on startup")
	if "--capture" in OS.get_cmdline_user_args():
		await _capture("workshop")
	await _surfaces()
	_widths_and_history()
	_files()
	_loop()
	await _grid_and_flight()
	if "--capture" in OS.get_cmdline_user_args():
		workshop.get_node("%Example").pressed.emit()
		workshop._orbit_perspective = false
		workshop._focus = Vector3(3, 0, 7)
		workshop._yaw = deg_to_rad(-38)
		workshop._pitch = deg_to_rad(30)
		workshop._span = 60
		workshop._camera_update()
		await _capture("junction")
		workshop.get_node("%Evening").button_pressed = true
		await _capture("junction-evening")
	print("ROAD_WORKSHOP_CHECK ", JSON.stringify({"parts": Parts.PARTS.size(), "surface_probes": samples,
			"errors": errors, "renderer": renderer, "window": str(root.size)}))
	quit(0 if errors.is_empty() else 1)


func _capture(label: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and not frame.is_empty(), "Rendered " + label)
	if frame:
		_check(frame.get_size() == root.size, "Full window render " + str(frame.get_size()))
		_check(frame.save_jpg(output_dir + "/" + label + ".jpg", .94) == OK, "Save " + label)


func _surfaces() -> void:
	for id: String in Parts.PARTS:
		var part := Layout.instantiate_piece(id)
		if not part:
			_check(false, "Missing " + id)
			continue
		root.add_child(part)
		await physics_frame
		await physics_frame
		var data: Dictionary = Parts.PARTS[id]
		_check(part.get_meta("road_id", "") == id, id + " metadata")
		_check(not part.find_children("*", "CollisionShape3D", true, false).is_empty(), id + " physical shapes")
		for i in data.ports.size():
			var marker := part.get_node_or_null("Ports/Port%d" % (i + 1)) as Marker3D
			var pose := Layout.local_port(id, i)
			if not marker:
				_check(false, id + " port missing")
				continue
			_check(marker.transform.is_equal_approx(pose), id + " oriented marker %d" % i)
			var width := 7.23 if data.ports[i].profile == "avenue" else 3.70
			var walk := 9.0 if width > 4 else 5.2
			for offset: float in [0.0, -width * .5, width * .5, -walk, walk]:
				var sample := pose * Vector3(-.25, 0, offset)
				var query := PhysicsRayQueryParameters3D.create(sample + Vector3.UP, sample + Vector3.DOWN)
				var hit := part.get_world_3d().direct_space_state.intersect_ray(query)
				var expected := sample.y + (.15 if absf(offset) > width else .055 * (1.0 - absf(offset) / width))
				_check(not hit.is_empty() and absf(hit.position.y - expected) < .04, "%s port %d surface %.2f" % [id, i, offset])
				samples += 1
		part.free()


func _choose(id: String) -> void:
	for i in workshop.palette.item_count:
		if workshop.palette.get_item_metadata(i) == id:
			workshop.palette.select(i)
			workshop.palette.item_selected.emit(i)
			return
	_check(false, "Palette row " + id)


func _widths_and_history() -> void:
	workshop.get_node("%New").pressed.emit()
	_choose("avenue_straight_32")
	workshop.get_node("%Place").pressed.emit()
	_check(workshop.layout.pieces.size() == 1, "Place first section")
	_choose("street_straight_32")
	_check(workshop.get_node("%Place").disabled, "Reject wrong profile")
	_choose("avenue_to_street")
	workshop.get_node("%Place").pressed.emit()
	_check(workshop.layout.open_ports[workshop.target].profile == "street", "Transition exposes street profile")
	_choose("street_curve_left_90")
	var original := workshop.input_slot
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.pressed = true
	workshop._input(event)
	_check(workshop.input_slot != original, "R reverses socket")
	workshop.get_node("%Place").pressed.emit()
	var last: Transform3D = workshop.layout.pieces[-1].pose
	workshop.get_node("%Undo").pressed.emit()
	_check(workshop.layout.pieces.size() == 2, "Undo placement")
	workshop.get_node("%Redo").pressed.emit()
	_check(workshop.layout.pieces.size() == 3 and workshop.layout.pieces[-1].pose.is_equal_approx(last), "Redo placement")
	var target_pos: Vector3 = workshop.layout.open_ports[0].pose.origin + Vector3.UP * .25
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = workshop.overlay.screen_point(target_pos)
	click.pressed = true
	workshop.overlay.gui_input.emit(click)
	click.pressed = false
	workshop.overlay.gui_input.emit(click)
	_check(workshop.target == 0, "Pick a port in the viewport")


func _files() -> void:
	var draft := ProjectSettings.globalize_path(output_dir + "/road_check.json")
	var dest := ProjectSettings.globalize_path(output_dir + "/road_check.tscn")
	workshop.get_node("%Save").pressed.emit()
	workshop.files.file_selected.emit(draft)
	workshop.files.hide()
	_check(FileAccess.file_exists(draft), "Save layout through workshop")
	workshop.get_node("%New").pressed.emit()
	workshop.get_node("%Open").pressed.emit()
	workshop.files.file_selected.emit(draft)
	workshop.files.hide()
	_check(workshop.layout.pieces.size() == 3, "Load draft through workshop")
	_check(workshop.layout.save_plan(draft) == OK, "Replace existing draft")
	workshop.get_node("%Export").pressed.emit()
	workshop.files.file_selected.emit(dest)
	workshop.files.hide()
	var packed := ResourceLoader.load(dest, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not packed:
		_check(false, "Reopen exported scene")
		return
	var opened := packed.instantiate() as Node3D
	_check(opened.get_child_count() == 3, "Exported section count")
	for i in opened.get_child_count():
		var child := opened.get_child(i) as Node3D
		var piece := workshop.layout.pieces[i]
		_check(child.scene_file_path == Parts.PARTS[piece.id].path and child.transform.is_equal_approx(piece.pose),
				"External instance and pose survive export " + piece.id)
		_check(not child.find_children("*", "CollisionShape3D", true, false).is_empty(), "Exported collision " + piece.id)
	opened.free()
	var malformed := output_dir + "/bad-layout.json"
	var stream := FileAccess.open(malformed, FileAccess.WRITE)
	stream.store_string('{"version":1,"pieces":[{"id":"missing"}]}')
	stream.close()
	_check(workshop.layout.load_plan(malformed) != OK and workshop.layout.pieces.size() == 3, "Reject damaged plan without losing edits")


func _loop() -> void:
	var ring := Layout.new()
	ring.add_piece("street_curve_left_90", Transform3D.IDENTITY)
	for i in range(1, 4):
		var pose := Layout.snap("street_curve_left_90", 0, ring.port_at(i - 1, 1))
		ring.add_piece("street_curve_left_90", pose)
	_check(ring.open_ports.is_empty(), "Four quarters close the loop")


func _grid_and_flight() -> void:
	workshop.get_node("%New").pressed.emit()
	_choose("avenue_straight_32")
	workshop.get_node("%Place").pressed.emit()
	workshop.get_node("%OnGrid").button_pressed = true
	workshop._grid_pick(workshop.overlay.screen_point(Vector3.ZERO))
	_check(workshop.get_node("%Place").disabled, "Overlapping asphalt is blocked")
	workshop._grid_pick(workshop.overlay.screen_point(Vector3(0, 0, 40)))
	_check(not workshop.get_node("%Place").disabled, "Separate road on empty grid")
	workshop.get_node("%Place").pressed.emit()
	_check(workshop.layout.pieces.size() == 2 and workshop.layout.open_ports.size() == 4, "Two separate road runs")
	await physics_frame
	await physics_frame
	workshop._pick_piece(workshop.overlay.screen_point(Vector3(12, .05, 40)))
	workshop.get_node("%Delete").pressed.emit()
	_check(workshop.layout.pieces.size() == 1, "Delete picked mesh")
	workshop.get_node("%Undo").pressed.emit()
	_check(workshop.layout.pieces.size() == 2, "Restore removed segment")
	var raised := Transform3D(Basis.IDENTITY, Vector3(0, 4, 0))
	_check(not workshop._overlap.conflicts("avenue_straight_32", raised, workshop.layout.pieces), "Independent road above the first")
	workshop.get_node("%Fly").button_pressed = true
	_check(workshop.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and not workshop._ghost.visible, "Inspect at road level")
	var origin := workshop.camera.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	workshop._process(.25)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	_check(origin.distance_to(workshop.camera.position) > 2.0, "Fly forward")
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	workshop._input(key)
	_check(workshop.camera.projection == Camera3D.PROJECTION_ORTHOGONAL and workshop.overlay.visible, "Return to assembly")
