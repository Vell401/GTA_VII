extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const SCENE := preload("res://scenes/city_editor.tscn")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const OUTPUT := "res://.godot/city-editor-ground"
const PORTAL_AT := Vector3(18, 0, -12)
const STREET_AT := Vector3(76, -2, 61)
const BENCH_AT := Vector3(108, 6.25, -724.5)

var app: Editor
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _settle() -> void:
	await physics_frame
	await physics_frame


func _hit(at: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4, at - Vector3.UP * 14, 1)
	return app.stage.get_world_3d().direct_space_state.intersect_ray(ray)


func _choose_file(action: String, path: String) -> void:
	app.command(action)
	app.files.hide()
	app.files.file_selected.emit(ProjectSettings.globalize_path(path))


func _run() -> void:
	root.size = Vector2i(1280, 800)
	app = SCENE.instantiate()
	app.remember_panels = false
	root.add_child(app)
	app.command("new")
	await _settle()
	var stage_nodes := app.stage.get_child_count()
	var original_ground := app.ground._ground.mesh
	var portal_pose := Transform3D(Basis(Vector3.UP, .37), PORTAL_AT)
	var ramp := portal_pose * Vector3(68, 0, 1.77)
	var verge := portal_pose * Vector3(68, 0, 13)
	var ground_body: Node = _hit(ramp).get("collider")
	_check(ground_body != null and ground_body.has_meta(&"editor_ground"), "Blank plan provides a pickable construction plane")
	var output := OUTPUT.path_join(RenderingServer.get_current_rendering_method())
	DirAccess.make_dir_recursive_absolute(output)
	var path := output.path_join("waterfront.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"format": "luma-bay-city", "version": 1, "name": "Авторская набережная", "base_world": "luma_bay",
		"roads": {"version": 2, "pieces": [
			{"id": "street_tunnel_portal", "at": [18, 0, -12], "yaw": .37},
			{"id": "drawn", "at": [76, -2, 61], "yaw": -.7,
			  "curve": {"profile": "street", "a": [8, 0], "b": [16, -2], "end": [24, -1, -4], "reverse": true, "ground": 11.0}}]},
		"objects": [{"id": "palisade_bench", "at": [108, 6.25, -724.5], "yaw": .43, "scale": 1.4}]}))
	file.close()
	var original_file := FileAccess.get_file_as_bytes(path)
	_choose_file("open", path)
	await _settle()
	var doc := app.doc
	_check(doc.title == "Авторская набережная" and doc.file_path == ProjectSettings.globalize_path(path) and
			doc.layout.pieces.size() == 2 and doc.objects.size() == 1, "Open the saved placements and title through the file dialog")
	if doc.layout.pieces.size() == 2 and doc.objects.size() == 1:
		var bench := doc.entry("object", 0)
		var street := doc.layout.pieces[1]
		_check(doc.node_for("road", 0).transform.is_equal_approx(portal_pose) and bench.id == "palisade_bench" and
				bench.position.is_equal_approx(BENCH_AT) and is_equal_approx(deg_to_rad(bench.yaw), .43) and is_equal_approx(bench.scale_num, 1.4),
				"Opening preserves the portal transform and the independent bench pose and scale")
		_check(street.id == "drawn" and street.pose.is_equal_approx(Transform3D(Basis(Vector3.UP, -.7), STREET_AT)) and
				street.curve.reverse and Layout.alignment(street).end == Vector2(24, -4) and is_equal_approx(street.curve.ground, 2),
				"The cubic retains its authored course and uses the construction plane for its walls")
		_check(app.stage.get_child_count() == stage_nodes and not app.panels.controls.grid.disabled and app.camera.is_current() and
				FileAccess.get_file_as_bytes(path) == original_file, "Opening keeps the editor stage and leaves the input file intact")
		var hit := _hit(ramp)
		_check(app.ground._ground.mesh != original_ground and not hit.is_empty() and hit.position.y < -.5 and
				doc.identify_node(hit.collider) == {"kind": "road", "index": 0} and _hit(verge).get("collider") == ground_body,
				"Rotated portal opens its visible and physical access ramp while its verge stays walkable")
		doc.select("road", 0)
		app.command("delete")
		await _settle()
		_check(_hit(ramp).get("collider") == ground_body, "Deleting the migrated portal closes its opening")
		app.command("undo")
		await _settle()
		_check(doc.identify_node(_hit(ramp).get("collider")) == doc.selection and not doc.dirty,
				"Undo restores the portal, its opening and the saved revision")
		app.command("save")
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_check(not saved.has("base_world") and saved.name == doc.title and saved.objects.size() == 1 and
				saved.roads.pieces.size() == 2 and is_equal_approx(saved.roads.pieces[1].curve.ground, 2), "Saving in place writes a standalone plan")
		app.command("new")
		await _settle()
		_check(app.ground._ground.mesh == original_ground and _hit(ramp).get("collider") == ground_body and doc.entries().is_empty(),
				"Opening a blank plan restores the original plane and collider")
		_choose_file("open", path)
		await _settle()
		_check(doc.entries().size() == 3 and doc.entry("object", 0).get("position") == BENCH_AT and not doc.can_undo(),
				"Reopening the normalized plan restores the authored placements with fresh history")
		var bore_pose := Layout.snap("street_tunnel_straight_32", 0, doc.layout.port_at(0, 1))
		_check(doc.add_road_pose("street_tunnel_straight_32", bore_pose) == 2 and doc.layout.find_open(0, 1) < 0,
				"A new tunnel section docks onto the restored portal at its underground elevation")
		var scene_path := output.path_join("waterfront.tscn")
		_choose_file("export", scene_path)
		var packed := ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		_check(packed != null, "Reopen the exported district")
		if packed:
			var scene := packed.instantiate() as Node3D
			var routes: Array = scene.get_meta(&"subsurface_routes", [])
			var has_bore := false
			for route: Dictionary in routes:
				if route.enclosed and route.points[0].is_equal_approx(bore_pose.origin):
					has_bore = true
			_check(has_bore and scene.is_in_group(&"road_terrain_network") and not scene.get_meta(&"terrain_cutouts_xz", []).is_empty(),
					"Export carries the portal footprint and the connected enclosed bore centerline")
			_check(scene.get_node("Objects").get_child_count() == 1 and scene.get_node("Objects").get_child(0).position.is_equal_approx(BENCH_AT) and
					scene.find_children("*", "Camera3D", true, false).is_empty(), "Export retains the bench at its original elevation")
			scene.free()
	await _channel_access()
	app.free()
	print("CITY_EDITOR_GROUND_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _channel_access() -> void:
	var doc := app.doc
	doc.new_empty()
	var water := doc.add_object(doc.catalog.WATER_ID, Vector3(3, -1.05, 165), 17.4)
	var harbor := doc.harbor_poses()[0]
	var dock := doc.Shoreline.dock("canal_32", harbor * Vector3(12.62, 1, -151), doc.harbor_poses())
	_check(not dock.is_empty(), "Canal mouth snaps to a rotated bank without grid rounding")
	if dock.is_empty(): return
	var frame: Transform3D = dock.pose
	doc.add_road_pose("canal_32", frame)
	var bridge := Layout.snap("canal_bridge", 0, doc.layout.port_at(0, 1))
	doc.add_road_pose("canal_bridge", bridge)
	await _settle()
	var source := doc.node_for("object", water)
	_check(source.get("inlets").size() == 1, "The sea wall opens at the channel")
	var mouth := PhysicsRayQueryParameters3D.create(frame * Vector3(-2, -.65, 0), frame * Vector3(12, -.65, 0))
	var space := app.stage.get_world_3d().direct_space_state
	_check(space.intersect_ray(mouth).is_empty(), "No collision wall across the mouth")
	var bed := _hit(frame * Vector3(7, 0, 0))
	_check(not bed.is_empty() and absf(bed.position.y + 4.25) < .02, "The construction plane is cut down to the canal bed")
	for side in [-1, 1]:
		var ray := PhysicsRayQueryParameters3D.create(bridge * Vector3(1, 2.24, side * 9.4), bridge * Vector3(31, 2.24, side * 9.4))
		_check(space.intersect_ray(ray).is_empty(), "Continuous promenade under bridge")
	doc.remove("road", 0)
	await _settle()
	_check(source.get("inlets").is_empty(), "Removing the channel restores the bank")
	doc.undo()
	await _settle()
	_check(source.get("inlets").size() == 1 and space.intersect_ray(mouth).is_empty(), "Undo reopens the inlet for navigation")
	var marina := doc.Shoreline.dock("marina_32", harbor * Vector3(80, 1, -151), doc.harbor_poses())
	var pier := doc.add_road_pose("marina_32", marina.pose)
	doc.add_road_pose("quay_32", Layout.snap("quay_32", 0, doc.layout.port_at(pier, 1)))
	await _settle()
	_check(source.get("inlets").size() == 3, "Quay and marina join the same tidal basin")
	var slip := PhysicsRayQueryParameters3D.create(marina.pose * Vector3(29, -.48, 28), marina.pose * Vector3(29, -.48, 39))
	_check(space.intersect_ray(slip).is_empty(), "Open water from the berth to the bay")
