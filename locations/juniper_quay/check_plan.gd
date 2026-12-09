extends SceneTree

const SCENE := preload("res://scenes/city_editor.tscn")
const PLAN := "res://locations/juniper_quay/juniper_quay.json"
const COPY := "res://.godot/juniper-roundtrip.json"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := SCENE.instantiate()
	app.remember_panels = false
	root.add_child(app)
	await process_frame
	var starter_title: String = app.doc.title
	app.command("open")
	app.files.hide()
	app.files.file_selected.emit(ProjectSettings.globalize_path(PLAN))
	_expect(app.doc.title == "Причал Джунипер", "The File menu opens the Juniper plan")
	var used := {}
	for row in app.doc.entries():
		used[row.id] = true
	for model in app.doc.catalog.entries():
		_expect(used.has(model.id), "Missing catalog asset: " + model.id)
	await physics_frame
	await physics_frame
	_expect(_floor_at(app.stage, 110, 183, -4.25), "The basin's floor replaces the editor construction plane")
	_expect(_floor_at(app.stage, 112, 108, .14), "The promenade supports the visitor")
	_expect(_floor_at(app.stage, 154, 138, .14), "The timber dock has a walkable surface")
	_expect(_floor_at(app.stage, -231, 49, .14), "The recreation court supports the visitor")
	_expect(_floor_at(app.stage, -207, 40, .15), "The west street has a paved approach to the court")
	_expect(_floor_at(app.stage, 147.1, 41, .14), "The pedestrian cut between the school and library is paved")
	_expect(_floor_at(app.stage, -19.0, 71, .14), "The common is level with the boulevard sidewalk")
	_expect(_floor_at(app.stage, 362, -189, .055), "The interchange connects to the depot road")
	for z: float in [32, 36, 40, 44, 48, 52]:
		_expect(_clear_walk(app.stage, Vector3(147.1, .14, z)), "The passage fits the walking capsule")
	for x: float in [-217, -211, -205, -199, -193]:
		_expect(_clear_walk(app.stage, Vector3(x, .15, 40)), "The court approach fits the walking capsule")
	var crowd: Node = app.walkers.get_node_or_null("PedestrianLife")
	_expect(crowd != null and crowd._people.size() == 94, "The thirteen outdoor routes place 94 pedestrians")
	_expect(app._storefronts.size() == 7, "The evening scene has seven preview fixtures at the shops")
	app.command("walk")
	await physics_frame
	await physics_frame
	var eye: Vector3 = app.camera.global_position
	_expect(app.navigation.walking and absf(eye.y - 1.80) < .12 and eye.z > 8.0 and eye.z < 10.77,
			"Walking from the initial camera lands on the shopping street's sidewalk")
	app.command("flight")
	var presentation: Dictionary = app.doc.presentation.duplicate(true)
	var count: int = app.doc.entries().size()
	_expect(app.doc.save_json(COPY) == OK and app.doc.load_json(COPY) == OK,
			"The city can be saved and reopened normally")
	_expect(app.doc.presentation == presentation and app.doc.entries().size() == count,
			"Saving preserves all placements and the presentation")
	app.command("starter")
	_expect(app.doc.title == starter_title and app.walkers.get_child_count() == 0
			and app._storefronts.is_empty() and app.doc.harbor_poses().is_empty(),
			"Restoring Marea drops Juniper-specific terrain, lighting and pedestrians")
	print("JUNIPER_PLAN_CHECK ", JSON.stringify({"placements": count,
		"catalog": app.doc.catalog.entries().size(), "errors": _failures}))
	app.free()
	quit(0 if _failures.is_empty() else 1)


static func _floor_at(stage: Node3D, x: float, z: float, grade: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 8, z), Vector3(x, -10, z), 1)
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and absf(hit.position.y - grade) < .06


static func _clear_walk(stage: Node3D, feet: Vector3) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = .36
	capsule.height = 1.80
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * .94)
	return stage.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		push_error(message)
