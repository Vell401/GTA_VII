extends SceneTree

const Browser := preload("res://tools/asset_browser_catalog.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Panels := preload("res://tools/city_editor/panels.gd")
const EXPECTED := {
	"brisa_runabout": "Катера", "palisade_rib": "Катера", "kelp_sound": "Катера",
	"lucerna_flybridge": "Яхты", "serein_sloop": "Яхты", "isla_twin": "Яхты",
}
const OUTPUT := "res://.godot/vessel-check"

var doc := Document.new()
var stage := Node3D.new()
var poses: Dictionary[String, Transform3D] = {}
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)
	return condition


func _run() -> void:
	root.add_child(stage)
	_check(doc.bind_stage(stage) == OK, "Bind an empty city plan")
	_palette()
	var transit := {}
	for item: Dictionary in Browser.collect():
		if item.group == Browser.Group.TRANSIT:
			_check(not transit.has(item.id), "Unique transit ID: " + item.id)
			transit[item.id] = item
	for id: String in ["harbor_launch", "bay_ferry", "madrigal", "juniper_sound", "ocean_line"]:
		_check(transit.has(id), "Original transport entry: " + id)
	for id: String in EXPECTED:
		var item := doc.catalog.entry(id)
		if not _check(transit.has(id) and not item.is_empty(), "Both catalogs include " + id):
			continue
		var source := "res://assets/vessels/%s.glb" % id
		var browser: Dictionary = transit[id]
		_check(browser.source == source and browser.details == EXPECTED[id] and browser.title == item.name
				and browser.search.contains(id) and browser.search.contains(String(EXPECTED[id]).to_lower()),
				"Searchable name, type and GLB in browser: " + id)
		_check(item.group == "vessel" and item.category == "Транспорт" and item.subcategory == EXPECTED[id]
				and item.path == source, "Vessel placement entry: " + id)
		var holder := Node3D.new()
		browser.assemble.call(holder)
		if _check(holder.get_child_count() == 1, "Browser opens " + id):
			_check_asset(id, holder.get_child(0))
		holder.free()
		var index := doc.add_object(id, Vector3(40 * poses.size(), 0, 0))
		if not _check(index >= 0, "Place " + id):
			continue
		var at := Vector3(40 * index + 2.5, 1.75 + index * .35, -7.5)
		var yaw := 27.0 + index * 31.0
		poses[id] = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
		_check(doc.set_transform("object", index, at, yaw), "Move and rotate " + id)
	if poses.size() == EXPECTED.size():
		await _round_trip()
	doc.bind_stage(null)
	stage.free()
	print("VESSEL_LIBRARY_CHECK ", JSON.stringify({"placed": poses.size(), "checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _palette() -> void:
	var panels := Panels.new()
	panels.doc = doc
	panels.catalog = Tree.new()
	panels.catalog.columns = 2
	panels.find_asset = LineEdit.new()
	panels.refresh_catalog()
	var parents := {}
	for family: TreeItem in panels.catalog.get_root().get_children():
		if family.get_text(0) == "Транспорт":
			for section: TreeItem in family.get_children():
				for row: TreeItem in section.get_children():
					parents[row.get_metadata(0)] = section.get_text(0)
	for id: String in EXPECTED:
		_check(parents.get(id, "") == EXPECTED[id], "F5 palette branch: " + id)
	panels.find_asset.free()
	panels.catalog.free()
	# This palette-only fixture never attaches the time slider to the editor.
	panels.time_slider.free()


func _check_asset(id: String, vessel: Node3D) -> void:
	var box := doc.catalog.bounds(id)
	var meshes: Array[AABB] = []
	Document.Catalog._collect_bounds(vessel, Transform3D.IDENTITY, meshes)
	if not _check(not meshes.is_empty(), "Visible geometry: " + id):
		return
	var actual := meshes[0]
	for part: AABB in meshes:
		actual = actual.merge(part)
	_check(box.position.distance_to(actual.position) < .02 and box.end.distance_to(actual.end) < .02
			and actual.position.y < 0 and actual.end.y > 0, "Registry matches mesh above and below water: " + id)
	_check(vessel.get_meta(&"vessel_id", "") == id and is_zero_approx(vessel.get_meta(&"waterline_y", INF))
			and vessel.has_meta(&"deck_probe"), "Waterline pivot and deck metadata: " + id)
	var glass := false
	for node: MeshInstance3D in vessel.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(i) as BaseMaterial3D
			if material and material.albedo_color.a > 0 and material.albedo_color.a < 1:
				# Carrier.set_first_person clears only alpha-blended cabin glass.
				glass = glass or (material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
						and material.cull_mode == BaseMaterial3D.CULL_DISABLED)
	_check(glass, "Two-sided cabin glass supports first-person view: " + id)
	var body := vessel.get_node_or_null("VesselCollision") as StaticBody3D
	if not _check(body != null and body.get_collision_layer_value(1), "Physical hull: " + id):
		return
	var submerged := false
	for child in body.get_children():
		if not _check(child is CollisionShape3D and child.shape is BoxShape3D, "Simple collision: " + id):
			continue
		submerged = submerged or child.position.y - child.shape.size.y * .5 < 0
	_check(submerged, "Physical hull extends below the waterline: " + id)


func _round_trip() -> void:
	var output := OUTPUT.path_join(str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(output)
	var json := output.path_join("fleet.json")
	var tscn := output.path_join("fleet.tscn")
	if not _check(doc.save_json(json) == OK and doc.new_empty() == OK and doc.load_json(json) == OK,
			"Save and reopen the fleet plan"):
		return
	await physics_frame
	await physics_frame
	_check(doc.objects.size() == EXPECTED.size(), "All six vessels survive JSON")
	for i in doc.objects.size():
		var id: String = doc.objects[i].id
		var vessel := doc.node_for("object", i)
		if _check(poses.has(id) and vessel.transform.is_equal_approx(poses[id]), "Restored placement: " + id):
			var hit := _deck_hit(vessel)
			_check(doc.identify_node(hit.get("collider")) == {"kind": "object", "index": i}, "Pick the deck: " + id)
	if not _check(doc.export_scene(tscn) == OK, "Export the placed GLBs"):
		return
	doc.bind_stage(null)
	var packed := ResourceLoader.load(tscn, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not _check(packed != null, "Reopen the exported scene"):
		return
	var exported := packed.instantiate() as Node3D
	stage.add_child(exported)
	await physics_frame
	await physics_frame
	var objects := exported.get_node("Objects")
	_check(objects.get_child_count() == EXPECTED.size(), "Export includes every vessel")
	for vessel: Node3D in objects.get_children():
		var id: String = vessel.get_meta(&"vessel_id", "")
		if _check(poses.has(id), "Export preserves the authored vessel ID: " + id):
			_check(vessel.scene_file_path == doc.catalog.entry(id).path and vessel.transform.is_equal_approx(poses[id]),
					"Export references the GLB and preserves the waterline pose: " + id)
			_deck_hit(vessel)
	exported.free()


func _deck_hit(vessel: Node3D) -> Dictionary:
	var probe: Vector3 = vessel.get_meta(&"deck_probe", Vector3.ZERO)
	var point := vessel.to_global(probe)
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .45, point - Vector3.UP * .50, 1)
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(hit.get("collider") == vessel.get_node_or_null("VesselCollision") and not hit.is_empty()
			and point.distance_to(hit.position) < .08 and Vector3.UP.dot(hit.normal) > .95,
			"Walkable deck at the authored point: %s %s" % [vessel.name, probe])
	return hit
