extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const Validator := preload("res://tools/city_editor/validate_plan.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const STUDIO := "res://.godot/city-editor-document/"

var doc := Document.new()
var stage := Node3D.new()
var failures: Array[String] = []
var checks := 0
var output := ""


class TrackingCatalog extends Catalog:
	var hits := 0
	var token: WeakRef

	func instantiate_object(id: String, editor_pick := false, scenes: Dictionary[String, PackedScene] = {}) -> Node3D:
		if scenes.has(entry(id).get("path", "")):
			hits += 1
		# An unregistered scene has no references from preloads or other tests.
		if not scenes.has("sentinel"):
			scenes.sentinel = PackedScene.new()
			token = weakref(scenes.sentinel)
		return super(id, editor_pick, scenes)


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _run() -> void:
	output = STUDIO + RenderingServer.get_current_rendering_method()
	DirAccess.make_dir_recursive_absolute(output)
	root.add_child(stage)
	_check(doc.bind_stage(stage) == OK and doc.new_starter() == OK, "Instantiate the editable district")
	_check(doc.presentation.get("traffic", false) and not doc.dirty, "The starter enables traffic without an edit")
	var summary := {"catalog": doc.catalog.entries().size(), "starter_roads": doc.layout.pieces.size(), "starter_objects": doc.objects.size()}
	var bounds := doc.bounds_for("road", 0)
	for placed in doc.entries():
		bounds = bounds.merge(doc.bounds_for(placed.kind, placed.index))
	summary["extent_m"] = [snappedf(bounds.size.x, .1), snappedf(bounds.size.y, .1), snappedf(bounds.size.z, .1)]
	summary["limits_xz"] = [snappedf(bounds.position.x, .1), snappedf(bounds.end.x, .1), snappedf(bounds.position.z, .1), snappedf(bounds.end.z, .1)]
	_check(doc.layout.pieces.size() >= 12 and doc.objects.size() >= 35, "Road modules, shopfronts and props")
	_check(doc.layout.open_ports.size() == 6, "Closed residential loop and both garden branches")
	_check(doc.catalog.entry("northspan_crossing").kind == "road" and
			doc.catalog.entry("architecture/northspan_crossing").kind == "object", "Both Northspan sources identifiable")
	await physics_frame
	await physics_frame
	_check(_ray(Vector3(0, 3, 0), Vector3(0, -2, 0)).get("selection", {}).get("kind") == "road", "Intersection collision is pickable")
	_check(_ray(Vector3(20.8, 24, 16.3), Vector3(20.8, -1, 16.3)).get("selection", {}) == {"kind": "object", "index": 0},
			"Clicking the original bakehouse roof selects its document row")
	_station_camera()
	_walkway()
	summary["grounded_wheels"] = _wheels()
	if "--capture" in OS.get_cmdline_user_args():
		await _capture()
	_history()
	await _files()
	_motion_settings()
	_walker_limits()
	await _layers()
	await _fixture_selection()
	_scene_cache()
	doc.bind_stage(null)
	stage.free()
	summary.merge({"checks": checks, "errors": failures})
	print("CITY_EDITOR_DOCUMENT_CHECK ", JSON.stringify(summary))
	quit(0 if failures.is_empty() else 1)


func _scene_cache() -> void:
	var reuse := TrackingCatalog.new()
	var sample := Document.new()
	sample.catalog = reuse
	sample.layout.pieces.append({"id": "street_bus_bay", "pose": Transform3D.IDENTITY})
	# The shelter is already loaded by the road as a fitting.
	for id in ["paper_nautilus", "ocean_bus_shelter", "paper_nautilus", "ocean_bus_shelter"]:
		sample.objects.append({"id": id, "pose": Transform3D.IDENTITY})
	for attempt in 2:
		_check(sample.bind_stage(stage) == OK and reuse.hits == (attempt + 1) * 3 and not reuse.token.get_ref(),
				"Each build shares templates only until its last placement")
		_check(sample.node_for("object", 0) != sample.node_for("object", 2),
				"Repeated placements have independent scene nodes")
	var previous := sample._content
	var invalid := sample.objects.duplicate()
	invalid.append({"id": "missing", "pose": Transform3D.IDENTITY})
	_check(sample._replace(sample.layout, invalid, "", "", false) == ERR_CANT_CREATE
			and previous == sample._content and reuse.hits == 9 and not reuse.token.get_ref(),
			"A failed build releases its templates and keeps the previous stage")
	sample.bind_stage(null)


func _fixture_selection() -> void:
	doc.bind_stage(null)
	doc.new_empty()
	for i in Catalog.Streetscape.LARGE_PLAN:
		doc.layout.pieces.append({"id": "street_straight_32", "pose": Transform3D(Basis.IDENTITY, Vector3(i * 32, 0, 0))})
	doc.layout.rebuild_ports()
	var bench := doc.add_object("palisade_bench", Vector3(30, 0, 30))
	_check(doc.bind_stage(stage) == OK, "Large plan with street furniture")
	var placed := doc.node_for("object", bench)
	_check(placed.is_visible_in_tree() and placed.global_position.is_equal_approx(stage.to_global(Vector3(30, 0, 30))),
			"Publish the large district at its final position before the first frame")
	var rack := doc.add_object("valencia_bike_rack", Vector3(50, 0, 30), 21)
	_check(doc.set_transform("object", bench, Vector3(40, 0, 30), 47)
			and doc.set_object_scale(bench, 1.5), "Move and scale the compact bench")
	_check(doc.remove("object", rack) and doc.undo(), "Restore a compact rack")
	await physics_frame
	await physics_frame
	for i: int in [bench, rack]:
		var instance := doc.node_for("object", i)
		var body := instance.find_children("*", "StaticBody3D", true, false).front() as StaticBody3D
		var owners := body.get_shape_owners()
		var model: Dictionary = Catalog.Furniture.MODELS[doc.objects[i].id]
		_check(owners.size() == model.collision_boxes and body.get_child_count() == 0,
				"Preserve every collision box directly on the body")
		var point := body.global_transform * body.shape_owner_get_transform(owners[0]).origin
		var hit := _ray(point + Vector3.UP * 2, point - Vector3.UP * 2)
		_check(hit.get("selection") == {"kind": "object", "index": i}, "Pick the transformed or restored item")


func _ray(a: Vector3, b: Vector3, mask := 1, omit: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b, mask, omit)
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.has("collider"):
		hit["selection"] = doc.identify_node(hit.collider)
	return hit


func _wheels() -> int:
	var grounded := 0
	for index in doc.objects.size():
		var row := doc.entry("object", index)
		if row.group != "vehicle":
			continue
		var car := doc.node_for("object", index)
		var body := car.get_node("ParkedBody") as StaticBody3D
		var omit: Array[RID] = [body.get_rid()]
		var count := 0
		for mesh: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			if not String(mesh.name).ends_with("Wheel"):
				continue
			count += 1
			var box := mesh.global_transform * mesh.get_aabb()
			var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
			var hit := _ray(foot + Vector3.UP * .25, foot - Vector3.UP * .25, 1, omit)
			var touches: bool = hit.get("selection", {}).get("kind") == "road" and absf(foot.y - hit.position.y) < .035
			_check(touches, "%s / %s tread on the physical road" % [row.id, mesh.name])
			if touches:
				grounded += 1
		_check(count == 4, "Four independent wheel mounts on %s" % row.id)
	return grounded


func _station_camera() -> void:
	var opening := {"eye": [15, 5, 0], "focus": [0, 0, 0], "station": "Centro"}
	var view := {"camera": opening}
	_check(Document._valid_presentation(view), "A named station can frame the opening view")
	for invalid: Variant in [false, null, "", "  ", "First\nSecond", "Line\rTwo", "Tab\tStop", "a".repeat(33)]:
		opening.station = invalid
		_check(not Document._valid_presentation(view), "Reject a malformed station in the opening view")
	opening.station = "a".repeat(32)
	_check(Document._valid_presentation(view), "Allow the full station name length")


func _walkway() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.68
	capsule.radius = .30
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = capsule
	sweep.collision_mask = 1
	sweep.margin = .005
	for x in range(14, 33):
		var at := Vector3(x, 1.04, 10.37)
		sweep.transform = Transform3D(Basis.IDENTITY, at)
		var floor_hit := _ray(at, at + Vector3.DOWN * 1.35)
		_check(not floor_hit.is_empty() and absf(float(floor_hit.position.y) - .15) < .035, "Continuous shopfront sidewalk at X %d" % x)
		_check(stage.get_world_3d().direct_space_state.intersect_shape(sweep, 1).is_empty(), "Pedestrian clearance at X %d" % x)
	var approach := _ray(Vector3(36, 1, 11.2), Vector3(36, -.1, 11.2))
	_check(not approach.is_empty() and absf(approach.position.y - .115) < .01, "Paving joins the tailor to the curved passage mouth")


func _history() -> void:
	var same_road := doc.node_for("road", 0)
	var revision := doc.road_revision
	var index := doc.add_object("palisade_bench", Vector3(110, .15, 11), 24)
	_check(index >= 0 and doc.dirty and doc.selection.index == index, "Add an independent prop")
	var bench := doc.node_for("object", index)
	_check(doc.set_transform("object", index, Vector3(101, .8, 12), 72), "Transform through the document")
	_check(doc.set_object_scale(index, 1.75) and bench.scale.is_equal_approx(Vector3.ONE * 1.75), "Uniform prop scale applies to its instance")
	_check(doc.node_for("road", 0) == same_road and doc.road_revision == revision and doc.node_for("object", index) == bench,
			"Prop edits preserve existing nodes and road buffers")
	_check(doc.duplicate_selection(Vector3(5, 0, 0)) and is_equal_approx(doc.entry("object", index + 1).scale_num, 1.75),
			"Duplicate carries the scale and yaw in one undo action")
	var copied := doc.node_for("object", index + 1)
	var collider: Node = copied.find_children("*", "StaticBody3D", true, false).front()
	_check(doc.remove("object", 0) and doc.selection.index == index and doc.identify_node(collider) == doc.selection,
			"Removing an earlier row keeps the same selected instance")
	_check(doc.undo() and doc.selection.index == index + 1 and doc.identify_node(collider) == doc.selection,
			"Undo preserves the identity of shifted rows")
	_check(doc.undo() and doc.selection.index == index and doc.redo() and doc.selection.index == index + 1,
			"Duplicate can be undone and redone")


func _files() -> void:
	doc.new_empty()
	_check(doc.entries().is_empty() and doc.file_path.is_empty() and not doc.dirty and not doc.can_undo(),
			"New plan starts empty and has its own history")
	var portal := doc.add_road("street_tunnel_portal", Vector3(2, 0, -1), 35)
	var course := {"profile": "street", "a": [8, 0], "b": [16, -2], "end": [24, 0, -4], "reverse": true}
	var drawn := doc.add_road_pose("drawn", Transform3D(Basis.IDENTITY, Vector3(95, 0, 0)), course)
	_check(portal == 0 and drawn == 1, "Fixed portal and free cubic share one road layout")
	var cut_at := Vector3(96, -2, 5)
	_check(doc.set_transform("road", drawn, cut_at, 27) and
			is_equal_approx(doc.layout.pieces[drawn].curve.ground, 2), "Lowering a street two metres cuts the construction plane")
	var pier := doc.add_road("viaduct_span_32", Vector3(-350, 8, 290))
	_check(not doc.node_for("road", pier).has_node("PierFoundations"), "Standard viaduct feet reach the construction plane")
	doc.set_transform("road", pier, Vector3(-350, 14, 290), 0)
	_check(doc.node_for("road", pier).has_node("PierFoundations") and is_equal_approx(doc.local_bounds("road", pier).position.y, -14.45),
			"Raising a fixed bridge extends its feet to the construction plane")
	doc.remove("road", pier)
	var prop := doc.add_object("redwood_corner", Vector3(114, .2, 19), 10)
	var car := doc.add_object("caprietta", Vector3(122, .06, -10), 90)
	doc.set_object_scale(car, 1.5)
	var palm := doc.add_object("palm", Vector3(138, 0, -10))
	_check(doc.add_road_pose("drawn", Transform3D.IDENTITY, {}) < 0 and doc.layout.pieces.size() == 2,
			"Invalid cubic placement is atomic")
	var json := output + "/district.json"
	_check(doc.save_json(json) == OK and not doc.dirty, "Save mixed map to JSON")
	doc.set_transform("object", prop, Vector3(112, .3, 20), 12)
	var saved_bytes := FileAccess.get_file_as_bytes(json)
	_check(doc.save_json(output + "/missing-parent/sub/district.json") != OK and doc.dirty and
			doc.file_path == json and saved_bytes == FileAccess.get_file_as_bytes(json), "A failed save preserves the previous file and dirty revision")
	_check(doc.undo() and not doc.dirty and doc.redo() and doc.dirty, "Dirty state follows the saved revision")
	_check(doc.save_json(json) == OK, "Replace the existing JSON file")
	doc.undo()
	doc.set_transform("object", prop, Vector3(110, .3, 20), 0)
	_check(doc.dirty and not doc.can_redo(), "Branching before the saved revision invalidates redo")
	_check(doc.load_json(json) == OK and not doc.dirty and not doc.can_undo(), "Open the saved plan with a clean history")
	_check(not doc.presentation.get("traffic", false), "Old plans default to no traffic")
	_check(doc.objects.size() == 3 and doc.layout.pieces[drawn].curve.reverse and
			doc.entry("object", prop).position.is_equal_approx(Vector3(112, .3, 20)) and
			is_equal_approx(doc.entry("object", car).scale_num, 1.5), "Object pose, scale and cubic parameters survive round trip")
	await physics_frame
	await physics_frame
	var car_hit := _ray(Vector3(122, 8, -10), Vector3(122, -1, -10))
	_check(car_hit.get("selection", {}) == {"kind": "object", "index": car} and car_hit.position.y > 1.8, "Scaled parked car has a real body collision")
	var crown := _ray(Vector3(139.25, 16, -10), Vector3(139.25, 0, -10), Catalog.PICK_LAYER)
	_check(crown.get("selection", {}) == {"kind": "object", "index": palm} and _ray(Vector3(139.25, 16, -10), Vector3(139.25, 0, -10)).is_empty(),
			"Canopy picking leaves pedestrian clearance underneath")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(json))
	doc.select("object", 1)
	var previous_node := doc.node_for("object", 1)
	var bad := output + "/invalid.json"
	var broken := data.duplicate(true)
	broken.objects[1].scale = -3
	_write(bad, broken)
	_check(doc.load_json(bad) != OK and doc.node_for("object", 1) == previous_node and doc.selection.index == 1 and
			doc.file_path == json, "Malformed object leaves document, file, selection and live instances intact")
	broken = data.duplicate(true)
	broken.roads.pieces[drawn].curve.end = []
	_write(bad, broken)
	_check(doc.load_json(bad) != OK and doc.node_for("object", 1) == previous_node, "Malformed road leaves active map intact")
	var path := output + "/district.tscn"
	_check(doc.export_scene(path) == OK, "Export objects and road network")
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	_check(packed != null, "Reopen exported scene")
	if packed:
		var scene := packed.instantiate() as Node3D
		root.add_child(scene)
		var exported := scene.get_node("Objects")
		_check(scene.has_node("RoadLighting/Fixtures") and scene.is_in_group(&"road_terrain_network") and
				not scene.get_meta(&"terrain_cutouts_xz", []).is_empty() and not scene.get_meta(&"subsurface_routes", []).is_empty(),
				"Road lights and terrain-excavation metadata survive export")
		var cut_found := false
		for route: Dictionary in scene.get_meta(&"subsurface_routes", []):
			if not route.enclosed and route.points[0].is_equal_approx(cut_at):
				cut_found = true
		_check(cut_found, "Export keeps the open trench at its authored elevation")
		var vehicle := exported.get_child(car) as Node3D
		_check(exported.get_child(prop).scene_file_path.ends_with("/redwood_corner.glb") and
				vehicle.scene_file_path.ends_with("/caprietta.glb") and
				vehicle.has_node("ParkedBody/Shape") and vehicle.scale.is_equal_approx(Vector3.ONE * 1.5),
				"Source GLBs, supplemented collision and uniform scale survive export")
		var wheel := vehicle.find_child("Wheel", true, false) as MeshInstance3D
		_check(vehicle.get_script() == Catalog.ParkedVehicle and vehicle.get("model_id") == "caprietta" and
				wheel.mesh.surface_get_material(0) is ShaderMaterial, "Export restores the original four-wheel coachwork materials")
		_check(exported.get_child(palm).has_node("Trunk/Shape") and not exported.get_child(palm).has_node("EditorPick"),
				"Export contains physical tree trunk and excludes selection volume")
		_check(scene.get_child(drawn).has_node("RoadCollision"), "Drawn road rebuilds its physical surface on reopening")
		scene.free()
	for version: int in [1, 2]:
		var legacy: Dictionary = data.roads.duplicate(true)
		legacy.version = version
		if version == 1:
			legacy.pieces.resize(1)
		var old := output + "/roads-v%d.json" % version
		_write(old, legacy)
		_check(doc.load_json(old) == OK and doc.layout.pieces.size() == version and doc.objects.is_empty() and
				doc.file_path.is_empty() and doc.dirty, "Import road plan v%d as a fresh document" % version)


func _walker_limits() -> void:
	var walks := []
	for i in Document.MAX_WALKER_PATHS:
		walks.append({"points": [[0, .135, i], [25, .135, i]], "count": 4})
	_check(Document._valid_walkers(walks), "Keep neighbourhood walks when adjoining districts are combined")
	walks[0].count += 1
	_check(not Document._valid_walkers(walks), "Bound the total population across walks")
	walks[0].count = 1
	walks.append(walks[0])
	_check(not Document._valid_walkers(walks), "Bound the number of short walks independently")


func _motion_settings() -> void:
	var settings := Document.new()
	var path := output + "/movement.json"
	_check(settings.traffic_seed == 517 and settings.traffic_variation == 1.0
			and settings.set_traffic_options(517, 1.0) and not settings.dirty and settings.presentation.is_empty(),
			"Missing movement settings keep their defaults without upgrading old plans")
	_check(not settings.set_traffic_options(-1, .7) and not settings.set_traffic_options(1.5, 1)
			and not settings.set_traffic_options(10, NAN) and not settings.set_traffic_options(1, INF)
			and not settings.dirty and not settings.can_undo(), "Reject invalid options before touching history")
	_check(settings.set_traffic_options(0, 0) and settings.set_traffic_options(0, 0.0)
			and settings.undo() and not settings.dirty and settings.presentation.is_empty()
			and settings.redo() and settings.traffic_seed == 0 and settings.traffic_variation == 0,
			"Zero is valid. Undo removes both absent fields and skips repeated input")
	_check(settings.save_json(path) == OK, "Save motion settings independently of routes and automatic traffic")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(data.version == 3 and not data.presentation.has("traffic") and settings.load_json(path) == OK
			and settings.traffic_seed == 0 and settings.traffic_variation == 0, "Motion-only plan uses version 3")
	for field: String in ["traffic_seed", "traffic_variation"]:
		var invalid := [-1, null, false, "10", .75, 2147483648] if field == "traffic_seed" else [-.01, null, false, "0.5", 1.01]
		for value: Variant in invalid:
			data.presentation = {field: value}
			_write(path, data)
			_check(settings.load_json(path) == ERR_INVALID_DATA and settings.load_problem.contains(field)
					and not settings.dirty and settings.traffic_seed == 0 and settings.traffic_variation == 0,
					"Reject malformed %s value %s without replacing the open plan" % [field, str(value)])


func _layers() -> void:
	doc.new_empty()
	_check(not doc.presentation.get("traffic", false) and doc.terrain.is_empty()
			and doc.routes.is_empty() and doc.plantings.is_empty(), "Empty plans start with all optional features off")
	doc.add_road("street_straight_32", Vector3.ZERO)
	doc.add_road("street_straight_32", Vector3.RIGHT * 32)
	doc.add_surface({"style": "lawn", "rect": [0, 7, 32, 15]})
	var original := output + "/paving.json"
	_check(doc.save_json(original) == OK, "Save the baseline paving plan")
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(original))
	_check(baseline.version == 2 and not baseline.has("terrain") and not baseline.has("routes") and
			not baseline.has("plantings"), "Paving alone still saves as a compact v2 plan")
	var same_road := doc.node_for("road", 0)
	var road_revision := doc.road_revision
	var terrain_revision := doc.terrain_revision
	var route_revision := doc.route_revision
	var changes: Array[int] = []
	var notice := func() -> void: changes.append(doc.terrain_revision)
	doc.changed.connect(notice)
	var pad := {"op": "flatten", "center": [95, 25], "size": [12, 12], "height": 3.25}
	var stroke := {"op": "raise", "points": [[89, 15], [95, 22]], "radius": 4, "strength": 1.5}
	var route := {"name": "Портовая", "mode": "car", "points": [[2, 1.8], [60, 0, 1.8]], "count": 1}
	_check(not doc.replace_layer("objects", []) and not doc.replace_layer("terrain", [pad, {}]) and
			not doc.replace_layer("routes", [route, null]) and not doc.replace_layer("plantings", [false]) and
			not doc.dirty and changes.is_empty(), "Reject an invalid layer or row before changing any history")
	_check(doc.replace_layer("terrain", [stroke, pad]) and doc.replace_layer("terrain", [stroke, pad])
			and doc.dirty and changes.size() == 1 and changes[0] == terrain_revision + 1,
			"One change and one terrain revision for a whole layer, no edit on a duplicate")
	stroke.points[0][0] = 900
	_check(doc.undo() and not doc.dirty and doc.terrain.is_empty() and doc.redo() and
			doc.terrain.size() == 2 and doc.terrain[0].points[0][0] == 89 and doc.terrain_revision == terrain_revision + 3,
			"Undo and redo preserve an independent copy of the complete brush geometry")
	_check(doc.replace_layer("routes", [route]) and doc.set_traffic(true) and doc.set_traffic(true)
			and doc.route_revision == route_revision + 2 and changes.size() == 5,
			"Route and traffic edits invalidate motion independently of terrain")
	_check(doc.undo() and not doc.presentation.has("traffic") and doc.undo() and doc.routes.is_empty()
			and doc.redo() and doc.redo() and doc.presentation.get("traffic", false),
			"Traffic undo restores an omitted flag and route undo restores all anchors")
	doc.changed.disconnect(notice)
	var planting_revision := doc.planting_revision
	var grove := {"species": ["live_oak"], "points": [[92, 27], [98, 27]], "pattern": "row",
			"radius": 1, "spacing": 6, "seed": 37}
	_check(doc.replace_layer("plantings", [grove]) and doc._planting_node.count == 2
			and doc.undo() and not doc._planting_node and doc.redo() and doc._planting_node.count == 2
			and doc.planting_revision == planting_revision + 3 and doc.routes.size() == 1,
			"Adding and undoing a grove preserves terrain and routes")
	_check(doc.road_revision == road_revision and doc.node_for("road", 0) == same_road,
			"Layer history leaves static road instances and buffers alone")
	_check(doc.set_traffic_options(2147483647, .375) and doc.road_revision == road_revision
			and doc.node_for("road", 0) == same_road, "Movement options keep static instance identity")
	var path := output + "/layers.json"
	_check(doc.save_json(path) == OK, "Save combined district")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(data.version == 3 and data.terrain.size() == 2 and data.plantings.size() == 1
			and data.routes.size() == 1 and data.presentation.traffic
			and data.presentation.traffic_seed == 2147483647 and data.presentation.traffic_variation == .375,
			"Layered plan records complete optional sections")
	_check(doc.load_json(path) == OK and not doc.dirty and not doc.can_undo() and doc.layout.joints.size() == 1
			and doc.surfaces.size() == 1 and doc.terrain[1].height == 3.25 and doc.routes[0].points[1][0] == 60
			and doc.presentation.get("traffic", false) and doc._planting_node.count == 2
			and doc.traffic_seed == 2147483647 and doc.traffic_variation == .375
			and Validator.route_problems(doc).is_empty(), "Paving, raised grove, road joints and valid traffic reopen together")
	doc.select("road", 0)
	same_road = doc.node_for("road", 0)
	doc.set_traffic(false)
	var live_grove := doc._planting_node
	var invalid := output + "/invalid-layers.json"
	for pair: Array in [["terrain", {}], ["terrain", [pad, {"op": "bad"}]], ["routes", [route, 1]],
			["plantings", [null]], ["presentation", {"traffic": 1}], ["version", 3.5]]:
		var broken := data.duplicate()
		broken[pair[0]] = pair[1]
		_write(invalid, broken)
		_check(doc.load_json(invalid) != OK and (pair[0] == "version" or doc.load_problem.contains(pair[0]))
				and doc.file_path == path and doc.dirty and doc.node_for("road", 0) == same_road
				and doc.selection == {"kind": "road", "index": 0} and doc.can_undo() and not doc.presentation.traffic
				and live_grove == doc._planting_node,
				"Reject malformed %s with no change to the live district, history or path" % pair[0])
	_check(doc.undo() and not doc.dirty, "Undo still returns to the saved layers after failed loads")
	var scene_path := output + "/layers.tscn"
	_check(doc.export_scene(scene_path) == OK, "Export layered district")
	var packed := ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	_check(packed != null, "Reopen layered district")
	if packed:
		var instance := packed.instantiate() as Node3D
		root.add_child(instance)
		await physics_frame
		await physics_frame
		var hit := _ray(Vector3(95, 8, 25), Vector3(95, -2, 25))
		_check(instance.has_node("Terrain") and instance.has_node("Surfaces") and
				not hit.is_empty() and absf(hit.position.y - 3.25 - Document.Ground.LEVEL) < .005,
				"Exported paving and baked terrain retain the designed elevation and collision")
		var trees := instance.get_node_or_null("Plantings")
		var motion := instance.get_node_or_null("CityMotion") as Document.CityMotion
		_check(trees and trees.find_children("*", "CollisionShape3D", true, false).size() == 2
				and motion and motion.itineraries.size() > 1 and motion.itineraries[0].name == route.name
				and motion.traffic_seed == doc.traffic_seed and motion.traffic_variation == doc.traffic_variation
				and motion.actors.any(func(actor) -> bool: return actor.active and actor.metres > 0),
				"Reopened scene contains the grove, authored path and moving background traffic")
		instance.free()
	_check_routes(data)
	_check(doc.load_json(original) == OK and doc.terrain.is_empty() and doc.routes.is_empty()
			and doc.plantings.is_empty() and not doc._planting_node
			and not doc.presentation.get("traffic", false) and doc.traffic_seed == 517
			and doc.traffic_variation == 1.0, "Opening v2 clears all v3 layers")


func _check_routes(data: Dictionary) -> void:
	var path := output + "/unresolved.json"
	data.routes.append({"name": "Против движения", "mode": "car", "points": [[30, 1.8], [2, 1.8]]})
	data.routes.append({"id": "missing", "mode": "walk", "points": [[2, 5.4], [500, 70]]})
	_write(path, data)
	_check(doc.load_json(path) == OK and doc.routes.size() == 3, "Broken paths remain editable in a valid plan")
	var problems := Validator.route_problems(doc)
	_check(problems.size() == 2 and problems[0].contains("routes[1] «Против движения»")
			and problems[1].contains("routes[2] «missing»"), "Validator identifies each unreachable route and its reason")
	_check(doc.replace_layer("routes", [doc.routes[0]]) and Validator.route_problems(doc).is_empty()
			and doc.undo() and Validator.route_problems(doc).size() == 2, "Route repairs and undo revalidate on the live network")


static func _write(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _capture() -> void:
	var light := Lighting.new()
	stage.add_child(light)
	var ground := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(700, 700)
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color("#898d82")
	surface.roughness = .95
	floor_mesh.material = surface
	ground.mesh = floor_mesh
	ground.position.y = -.12
	stage.add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 52
	stage.add_child(camera)
	camera.make_current()
	light.follow(camera, [], null)
	var suffix := "-evening" if light.evening else "-day"
	var views := [
		["district", Vector3(54, 52, 68), Vector3(-5, 4, -8)],
		["district-high", Vector3(40, 90, 58), Vector3(-4, 2, -6)],
		["bakehouse", Vector3(16, 1.81, -9.4), Vector3(25, 2.4, 16)],
		["frontage-08m", Vector3(24, 1.81, -9.4), Vector3(33, 2.4, 16)],
		["frontage-16m", Vector3(32, 1.81, -9.4), Vector3(41, 2.4, 16)],
	]
	for view: Array in views:
		camera.look_at_from_position(view[1], view[2], Vector3.UP)
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image != null and image.save_jpg("%s/%s%s.jpg" % [output, view[0], suffix], .92) == OK,
				"Capture %s" % view[0])
	camera.free()
	ground.free()
	light.free()
