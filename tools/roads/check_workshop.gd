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
	if "--catalog-frames" in OS.get_cmdline_user_args():
		await _catalog_frames()
		quit(0 if errors.is_empty() else 1)
		return
	_check(workshop.layout.pieces.size() >= 20 and workshop.get_node("%Landmark").item_count == 8, "Connected multimodal starting assembly")
	_check(not workshop.files.visible, "File dialog hidden on startup")
	if "--capture" in OS.get_cmdline_user_args():
		await _capture("workshop")
		for i in range(1, workshop.get_node("%Landmark").item_count):
			workshop._landmark(i)
			await _capture("network-%d" % i)
			workshop.get_node("%Evening").button_pressed = true
			await _capture("network-%d-evening" % i)
			workshop.get_node("%Evening").button_pressed = false
	workshop.get_node("%Example").pressed.emit()
	_check(workshop.layout.pieces.size() == 9 and workshop.layout.open_ports.size() == 2, "Original Northspan example still joins")
	await _northspan_walkways()
	await _surfaces()
	_widths_and_history()
	await _catalog()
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
		if label.begins_with("network-"):
			var view := workshop.camera.get_viewport().get_texture().get_image()
			_check(view.save_jpg(output_dir + "/" + label + "-view.jpg", .94) == OK, "Save viewport " + label)


func _catalog_frames() -> void:
	var folder := output_dir + "/catalog"
	DirAccess.make_dir_recursive_absolute(folder)
	var camera := workshop.camera
	var view := camera.get_viewport() as SubViewport
	for id: String in Parts.PARTS:
		workshop.layout.pieces.clear()
		var pose := Transform3D.IDENTITY
		if id == "viaduct_span_32":
			pose.origin.y = 8
		workshop.layout.add_piece(id, pose)
		workshop._refresh()
		workshop._ghost.hide()
		var bb: AABB = pose * Layout.bounds_for(workshop.layout.pieces[0])
		var above := 9.0 if Parts.PARTS[id].ports[0].profile.begins_with("avenue") else 5.0
		bb = bb.expand(Vector3(bb.get_center().x, bb.end.y + (0.0 if bb.size.y > 7 else above), bb.get_center().z))
		bb.position.y = maxf(bb.position.y, -.46) if id != "street_tunnel_portal" else bb.position.y
		var aim := bb.get_center()
		var dir_ := Vector3(-.52, .94, 1.3) if id != "street_tunnel_straight_32" else Vector3(-1.4, .55, .8)
		camera.look_at_from_position(aim + dir_.normalized() * (bb.size.length() + 70), aim)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		var extent := Vector2.ZERO
		for i in 8:
			var delta := bb.get_endpoint(i) - aim
			extent = extent.max(Vector2(absf(camera.basis.x.dot(delta)), absf(camera.basis.y.dot(delta))))
		view.size = Vector2i(864, 468)
		camera.size = maxf(extent.y, extent.x / (864.0 / 468.0)) * 2.13
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		_check(image.save_jpg(folder + "/" + id + ".jpg", .94) == OK, "Catalogue render " + id)
	print("ROAD_CATALOG_FRAMES ", Parts.PARTS.size())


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
			var profile: String = data.ports[i].profile
			var foot := profile in ["park", "path", "quay_start", "quay_end"]
			var width := 7.23 if profile.begins_with("avenue") else 3.70
			var walk := 9.0 if width > 4 else 5.2
			if profile == "alley":
				width = Parts.PROFILES.alley.x
				walk = Parts.PROFILES.alley.y - .12
			if foot:
				width = 1.8 if profile == "park" else 2.4
				walk = width - .06
			if profile == "canal":
				width = 7.0
				walk = 9.4
			for offset: float in [0.0, -width * .5, width * .5, -walk, walk]:
				var sample := pose * Vector3(-.25, 0, offset)
				var query := PhysicsRayQueryParameters3D.create(sample + Vector3.UP, sample + Vector3.DOWN * 5)
				var hit := part.get_world_3d().direct_space_state.intersect_ray(query)
				var expected := sample.y + (.15 if foot or absf(offset) > width else .055 * (1.0 - absf(offset) / width))
				if data.get("shoulder", false) and profile != "alley" and absf(offset) > width:
					expected = sample.y
				if profile == "canal" and absf(offset) < width:
					expected = sample.y - 4.25
				_check(not hit.is_empty() and absf(hit.position.y - expected) < .04, "%s port %d surface %.2f" % [id, i, offset])
				samples += 1
		part.free()


func _northspan_walkways() -> void:
	await physics_frame
	await physics_frame
	var space := workshop.stage.get_world_3d().direct_space_state
	for record in workshop.layout.pieces:
		if record.id == "northspan_approach":
			var pose: Transform3D = workshop.stage.global_transform * record.pose
			for side: float in [-1, 1]:
				_northspan_side(space, pose, side)
			return
	_check(false, "Northspan approach missing from the bridge example")


func _northspan_side(space: PhysicsDirectSpaceState3D, pose: Transform3D, side: float) -> void:
	var outward := pose.basis.z * side
	var ramp_length := Layout.local_port("avenue_ramp_4", 1).origin.x
	var approach_length := Layout.local_port("northspan_approach", 1).origin.x
	# Run from the second ramp onto the original bridge, probing either side of each seam.
	for i in range(-roundi(10 * ramp_length), roundi(10 * (approach_length + 2.0))):
		var axis := pose * Vector3((i + .5) * .1, 0, 0)
		var crown := _northspan_hit(space, axis + Vector3.UP * 2, axis + Vector3.DOWN * 5)
		if not crown.is_finite():
			_check(false, "Missing Northspan road surface at %s" % axis)
			return
		var walk_level := crown + Vector3.UP * (.15 - .055)
		for offset: float in [8.05, 8.80, 9.55]:
			var foot := walk_level + outward * offset
			var hit := _northspan_hit(space, foot + Vector3.UP * 1.80, foot + Vector3.DOWN * .05)
			if absf(hit.y - foot.y) > .035:
				_check(false, "Northspan walkway obstructed or missing at %s" % foot)
				return
		# From the outside, both the cap and its concrete base must stop a lateral ray.
		for height: float in [1.09, .20]:
			var level := walk_level + Vector3.UP * height
			var hit := _northspan_hit(space, level + outward * 10.55, level + outward * 10.09)
			if not hit.is_finite():
				_check(false, "Missing Northspan parapet %.2f m above walkway at %s" % [height, level + outward * 10.31])
				return


func _northspan_hit(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, end))
	samples += 1
	return Vector3.INF if hit.is_empty() else hit.position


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


func _catalog() -> void:
	var before := workshop._snapshot()
	var undo_size := workshop._undo.size()
	var slot := workshop.input_slot
	var part := workshop.part_id
	var button := workshop.get_node("%ModelCatalog") as Button
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await process_frame
	var window := workshop.model_catalog
	_check(window.visible and window.get_child_count() == 1, "Open the catalog from the road workshop toolbar")
	if not window.visible or window.get_child_count() == 0:
		return
	var browser := window.get_child(0)
	button.pressed.emit()
	_check(window.get_child_count() == 1 and window.get_child(0) == browser, "A second click reuses the catalog")
	_check(window.own_world_3d and window.find_world_3d() != root.find_world_3d(), "Separate catalog window world")
	if DisplayServer.get_name() != "headless":
		_check(not window.is_embedded(), "Desktop catalog has its own native window")
	var stage := browser.get_node("%Stage") as Node3D
	_check(stage.get_world_3d() != workshop.stage.get_world_3d() and stage.get_world_3d().environment != workshop.stage.get_world_3d().environment,
			"Catalog lighting is isolated from the road preview")
	var search := browser.get_node("%Search") as LineEdit
	search.text = "citrus_market"
	search.text_changed.emit(search.text)
	var listing := browser.get_node("%AssetList") as ItemList
	_check(listing.item_count == 1 and listing.get_item_tooltip(0).contains(search.text), "Search the architecture collection by model ID")
	var selected := stage.get_node_or_null("SelectedAsset")
	_check(selected != null and not selected.find_children("*", "MeshInstance3D", true, false).is_empty(), "Catalog instantiates the chosen 3D model")
	var camera := browser.get_node("%Camera") as Camera3D
	var pose := camera.transform
	var turn := InputEventMouseMotion.new()
	turn.relative = Vector2(30, 5)
	turn.button_mask = MOUSE_BUTTON_MASK_LEFT
	browser.get_node("%Preview").gui_input.emit(turn)
	_check(not pose.is_equal_approx(camera.transform), "Orbit the active catalog model")
	var enter := InputEventKey.new()
	enter.pressed = true
	enter.physical_keycode = KEY_ENTER
	window.push_input(enter, true)
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var image := window.get_texture().get_image()
		_check(image != null and image.save_jpg(output_dir + "/catalog.jpg", .94) == OK, "Save the catalog window capture")
	window.close_requested.emit()
	await process_frame
	_check(not window.visible and before == workshop._snapshot() and undo_size == workshop._undo.size()
			and part == workshop.part_id and slot == workshop.input_slot, "Closing the catalog retains the unsaved road, port, part and history")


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
	_check(opened.get_child_count() == 4 and opened.has_node("RoadLighting"), "Exported section and lighting counts")
	for i in workshop.layout.pieces.size():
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
	var raised := Transform3D(Basis.IDENTITY, Vector3(0, 8, 0))
	_check(not workshop._overlap.conflicts("avenue_straight_32", raised, workshop.layout.pieces), "Independent road above the first")
	raised.origin.y = 2.5
	_check(workshop._overlap.conflicts("avenue_straight_32", raised, workshop.layout.pieces), "Reject insufficient headroom")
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
