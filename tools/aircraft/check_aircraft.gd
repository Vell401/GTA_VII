extends SceneTree

const Browser := preload("res://tools/asset_browser_catalog.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Inspection := preload("res://tools/asset_inspection.gd")
const Library := preload("res://scripts/aircraft/aircraft_library.gd")
const EXPECTED := {
	"aster_sj90": "Самолёты", "cinder_m1": "Самолёты",
	"marisma_h7": "Вертолёты", "oriole_h3": "Вертолёты",
}

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
	return ok


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = EXPECTED.keys() if args.is_empty() else Array(args)
	var stage := Node3D.new()
	root.add_child(stage)
	var doc := Document.new()
	doc.bind_stage(stage)
	var entries := {}
	for item: Dictionary in Browser.collect():
		if item.group == Browser.Group.AIRCRAFT:
			_check(not entries.has(item.id), "Unique aircraft ID: " + item.id)
			entries[item.id] = item
	for id: String in ids:
		if not _check(EXPECTED.has(id) and Library.MODELS.has(id) and entries.has(id), "Available aircraft: " + id):
			continue
		var definition: Dictionary = Library.MODELS[id]
		var city := doc.catalog.entry(id)
		var item: Dictionary = entries[id]
		_check(city.get("group") == "aircraft" and city.get("category") == "Транспорт"
				and city.get("subcategory") == EXPECTED[id], "F5 transport category: " + id)
		_check(item.source == definition.path and item.details == EXPECTED[id]
				and String(item.search).contains(String(definition.role).to_lower()), "Catalog role and source: " + id)
		var holder := Node3D.new()
		item.assemble.call(holder)
		if _check(holder.get_child_count() == 1, "Catalog opens: " + id):
			_inspect(id, holder.get_child(0), definition, doc.catalog.bounds(id))
		holder.free()
		var at := Vector3(47.0 * doc.objects.size(), 1.75, -9.0)
		var index := doc.add_object(id, at)
		if _check(index >= 0, "Place in a city plan: " + id):
			doc.set_transform("object", index, at, 33.0)

	var count := doc.objects.size()
	if count > 0:
		var folder := "res://.godot/aircraft-check/%d" % OS.get_process_id()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		var json := folder.path_join("aircraft.json")
		var scene := folder.path_join("aircraft.tscn")
		if _check(doc.save_json(json) == OK and doc.new_empty() == OK and doc.load_json(json) == OK,
				"Save and reopen aircraft placements"):
			await physics_frame
			await physics_frame
			_check(doc.objects.size() == count, "JSON restores every aircraft")
			for i in doc.objects.size():
				_ground_contacts(doc.node_for("object", i))
			if _check(doc.export_scene(scene) == OK, "Export placed GLBs"):
				var packed := ResourceLoader.load(scene, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
				if _check(packed != null, "Reopen aircraft export"):
					var exported := packed.instantiate() as Node3D
					var objects := exported.get_node("Objects")
					_check(objects.get_child_count() == count, "Export includes every aircraft")
					for i in objects.get_child_count():
						var copy := objects.get_child(i) as Node3D
						var original := doc.node_for("object", i)
						_check(copy.scene_file_path == original.scene_file_path and copy.transform.is_equal_approx(original.transform)
								and copy.has_node("AircraftCollision"), "Export preserves GLB, pose and physics: " + str(copy.name))
					exported.free()
	doc.bind_stage(null)
	stage.free()
	print("AIRCRAFT_LIBRARY_CHECK ", JSON.stringify({"placed": count, "checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _inspect(id: String, plane: Node3D, definition: Dictionary, expected_box: AABB) -> void:
	_check(plane.get_meta(&"aircraft_id", "") == id and int(plane.get_meta(&"seats", 0)) == int(definition.seats),
			"Aircraft identity and seat capacity: " + id)
	var boxes: Array[AABB] = []
	Document.Catalog._collect_bounds(plane, Transform3D.IDENTITY, boxes)
	if not _check(not boxes.is_empty(), "Visible geometry: " + id):
		return
	var box := boxes[0]
	for part: AABB in boxes:
		box = box.merge(part)
	_check(box.position.distance_to(expected_box.position) < .035 and box.end.distance_to(expected_box.end) < .035
			and absf(box.position.y) < .03, "Visual bounds and parked ground origin: " + id)
	var glass := false
	for node: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var mat := node.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and mat.albedo_color.a > 0 and mat.albedo_color.a < 1:
				# Carrier.set_first_person clears only alpha-blended cabin glass.
				glass = glass or (mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
						and mat.cull_mode == BaseMaterial3D.CULL_DISABLED)
	_check(glass, "Two-sided cockpit glass supports first-person view: " + id)
	var inspection := Inspection.new()
	inspection.inspect(plane, definition.path)
	var counts := inspection.triangle_counts
	_check(counts.size() > 1 and counts.back() < counts.front(), "Imported LODs reduce triangles: " + id)
	var required: Array = []
	match id:
		"marisma_h7", "oriole_h3":
			required = ["MainRotor", "TailRotor"]
		"aster_sj90":
			required = ["EngineFanL", "EngineFanR", "EntryStairs"]
			var seats := plane.find_children("CabinSeat*", "MeshInstance3D", true, false)
			_check(seats.size() == 8 and definition.seats == seats.size() + 2,
					"Aster seats eight guests and two pilots")
			_check(seats.all(func(seat: MeshInstance3D) -> bool:
				return seat.visibility_range_end > box.size.z and seat.visibility_range_end < 4.0 * box.size.z),
					"Club seats are visible nearby and culled in the distance")
			var left := plane.find_child("EngineFanL", true, false) as MeshInstance3D
			var right := plane.find_child("EngineFanR", true, false) as MeshInstance3D
			_check(left != null and right != null and left.position.x < 0 and right.position.x > 0
					and minf(left.position.z, right.position.z) > box.get_center().z,
					"Aster engines flank the rear fuselage")
		"cinder_m1":
			required = ["Canopy"]
			_check(definition.seats == 1, "Exactly one seat in the microjet")
			if counts.size() > 1:
				inspection.show_level(counts.size() - 1)
				_check_wings(plane)
				inspection.show_level(-1)
	for label: String in required:
		var moving := plane.find_child(label, true, false) as MeshInstance3D
		_check(moving != null and moving.mesh != null and moving.position.length() > .01, "Physical pivot: " + id + "/" + label)
	if id == "marisma_h7":
		_check(plane.find_child("Beam", true, false) is SpotLight3D, "Rescue searchlight on the gimbal")
	print("AIRCRAFT_MODEL ", JSON.stringify({"id": id, "size": str(box.size), "seats": definition.seats, "triangles": counts}))


func _check_wings(plane: Node3D) -> void:
	# Check the actual indexed triangles between the fuselage and coloured tips.
	# Vertex bounds alone still include unused points from the high-detail mesh.
	var airframe := plane.find_child("Airframe", true, false) as MeshInstance3D
	if not _check(airframe != null, "Find Cinder wing mesh"):
		return
	var faces := airframe.mesh.get_faces()
	for x in [-2.55, -1.50, 1.50, 2.55]:
		var start := Vector3(x, 1.8, .38)
		var end := Vector3(x, 0, .38)
		var hit := false
		for i in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(start, end, faces[i], faces[i+1], faces[i+2]) != null:
				hit = true
				break
		_check(hit, "Coarsest microjet LOD keeps the wing at X = %.2f" % x)


func _ground_contacts(plane: Node3D) -> void:
	var contacts: PackedVector3Array = plane.get_meta(&"ground_contacts", PackedVector3Array())
	var body := plane.get_node_or_null("AircraftCollision")
	var id: String = plane.get_meta(&"aircraft_id", "")
	if not _check(body is StaticBody3D and contacts.size() >= 3, "Physical landing gear: " + id):
		return
	var space := plane.get_world_3d().direct_space_state
	for local: Vector3 in contacts:
		var point := plane.to_global(local)
		var ray := PhysicsRayQueryParameters3D.create(point - .25 * Vector3.UP, point + .25 * Vector3.UP, 1)
		var hit := space.intersect_ray(ray)
		_check(hit.get("collider") == body and hit.position.distance_to(point) < .065
				and hit.normal.dot(Vector3.DOWN) > .9, "Underside of landing gear: %s %s" % [id, local])
	if id == "aster_sj90":
		var stairs := plane.find_child("EntryStairs", true, false) as Node3D
		if not stairs:
			return
		# Sample the centre of the deployed stairs after turning and reopening the plan.
		var top := stairs.global_position - plane.global_basis.x * .8
		var down := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 1.2, 1)
		var ramp := space.intersect_ray(down)
		_check(ramp.get("collider") == body and ramp.normal.y > cos(deg_to_rad(49.0))
				and ramp.normal.dot(plane.global_basis.x) < -.2, "Aster boarding ramp rises toward the door")
