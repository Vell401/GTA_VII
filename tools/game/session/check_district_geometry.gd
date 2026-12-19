extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const District := preload("res://scripts/game/session/district.gd")
const Geometry := preload("res://scripts/game/session/district_geometry.gd")
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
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
	print("DISTRICT_GEOMETRY_CHECK ", JSON.stringify({"errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _lamps() -> void:
	var district := District.new()
	root.add_child(district)
	district.add_child(district.ground)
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
	_check(district.nearby_road_lamps(Vector3.ZERO, 195) == expected, "Include lamps across cell boundaries only in this world")
	_check(district.nearby_road_lamps(Vector3(390, 0, 0), 12).size() == 1, "Follow the camera across the island")
	isolated.free()
	district.free()
