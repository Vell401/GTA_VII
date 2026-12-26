extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const Site := preload("res://locations/casa_de_la_garza/scripts/site.gd")
const ORIGIN := Vector3(555, 6.06, -1263)
const NEXT := ORIGIN + Vector3(138, 0, 0)
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		errors.append(label)


func _settle() -> void:
	await physics_frame
	await physics_frame


func _ground(node: Node3D, at: Vector3) -> bool:
	# Look across the original height, below the courtyard floor but above
	# the basement. Ignore every collider except the construction terrain.
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 1.8, 1)
	var space := node.get_world_3d().direct_space_state
	var omit: Array[RID] = []
	for i in 16:
		ray.exclude = omit
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			return false
		if node.is_ancestor_of(hit.collider):
			return true
		omit.append(hit.rid)
	return false


func _run() -> void:
	var app: Editor = preload("res://scenes/city_editor.tscn").instantiate()
	app.remember_panels = false
	root.add_child(app)
	var plan := app.doc
	plan.new_empty()
	_check(plan.replace_layer("terrain", [{"op": "flatten", "center": [624, -1263],
			"size": [260, 145], "height": 6.0}]), "Establish a level bench for two placements")
	await _settle()
	_check(_ground(app.ground, ORIGIN), "The original terrain closes the site")
	var id := plan.add_object(Editor.Document.Catalog.ESTATE_ID, ORIGIN, 180)
	await _settle()
	var home := plan.node_for("object", id)
	_check(home and home.has_node("IslandLot/GarzaExcavation"), "Include the excavated slab and retaining walls")
	var ring := Site.opening(home.transform)
	_check(ring.size() == 4 and ring[0].is_equal_approx(Vector2(585, -1243)), "Transform the collar from the court")
	_check(not _ground(app.ground, ORIGIN) and _ground(app.ground, ORIGIN + Vector3.RIGHT * 31),
			"Cut the basement out of the plateau and preserve the adjoining ground")
	app.set_time_minutes(1170)
	await _settle()
	_check(home.gate_lights.size() > 0 and home.gate_lights[0].visible, "Gate lights follow the editor at dusk")
	app.set_time_minutes(720)
	await _settle()
	_check(not home.gate_lights[0].visible, "Daylight restores the gate glass")
	_check(plan.set_transform("object", id, NEXT, 90), "Rotate and move the property")
	await _settle()
	_check(_ground(app.ground, ORIGIN) and not _ground(app.ground, NEXT), "The opening moves with the estate")
	_check(not _ground(app.ground, NEXT + Vector3.BACK * 25) and _ground(app.ground, NEXT + Vector3.RIGHT * 25),
			"The long side of the opening rotates")
	_check(plan.remove("object", id), "Delete the estate")
	await _settle()
	_check(_ground(app.ground, NEXT), "Deletion repairs the hillside")
	_check(plan.undo() and plan.undo(), "Undo the deletion and relocation")
	await _settle()
	_check(not _ground(app.ground, ORIGIN) and _ground(app.ground, NEXT), "Undo restores one opening")
	var path := "res://.godot/garza-lot-%d.tscn" % OS.get_process_id()
	_check(plan.export_scene(path) == OK, "Export the house, excavation and terrain")
	app.free()
	var packed := load(path) as PackedScene
	if packed:
		var block := packed.instantiate() as Node3D
		root.add_child(block)
		await _settle()
		var ground := block.get_node("Terrain") as Node3D
		_check(not _ground(ground, ORIGIN) and _ground(ground, NEXT), "Preserve the ground cut in the exported scene")
		_check(block.find_children("GarzaExcavation", "MeshInstance3D", true, false).size() == 1,
				"Export exactly one excavation per villa")
		block.free()
	else:
		_check(false, "Reload the exported estate")
	await _settle()
	print("GARZA_ISLAND_LOT ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)
