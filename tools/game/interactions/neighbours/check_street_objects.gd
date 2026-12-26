extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const Objects := preload("res://scripts/game/interactions/street_objects.gd")
const IDS := ["palisade_bench", "paseo_refill", "juniper_stop_post", "side_b_records", "seabright_charging_post"]

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)
		push_error(what)


func _run() -> void:
	var doc := Document.new()
	var stage := Node3D.new()
	stage.transform = Transform3D(Basis(Vector3.UP, .24), Vector3(-42, 1, 21))
	root.add_child(stage)
	_check(Objects.for_plan(doc, IDS).is_empty(), "An empty plan has no targets")
	doc.add_object("paseo_refill", Vector3(-9, 3.2, 15), -51.)
	doc.set_object_scale(0, 1.2)
	doc.add_object("palisade_bench", Vector3(3, 0, 6), 137.)
	doc.add_road("street_retail_64", Vector3(13, 1, -60), 38.)
	doc.add_road("avenue_parking_48", Vector3(65, 0, 18), -17.)
	doc.add_road("quay_32", Vector3(75, 4, 33), 90.)
	_check(Objects.for_plan(doc, IDS).is_empty(), "Uninstantiated rows are not playable objects")
	_check(doc.bind_stage(stage) == OK, "Instantiate shops, service points and the quay")
	var found := Objects.for_plan(doc, IDS)
	var expected: Array[Dictionary] = []
	for item in doc.objects:
		expected.append({"id": item.id, "pose": Document._render_pose(item)})
	for item in doc.layout.roadside_objects():
		if item.id in IDS:
			expected.append(item)
	_check(found.size() == expected.size() and found.size() > 5, "Select direct and nested objects exactly once")
	var keys := {}
	for i in mini(found.size(), expected.size()):
		var row := found[i]
		_check(row.id == expected[i].id and not keys.has(row.key), "Unique fitting %s" % row.key)
		keys[row.key] = true
		_check(row.owner.global_transform.is_equal_approx(stage.transform * expected[i].pose) and
				row.pose.is_equal_approx(row.owner.global_transform), "Preserve transforms of %s" % row.key)
	_check(Objects.for_plan(doc, []).is_empty(), "No implicit wildcard")
	stage.free()
	print("STREET_OBJECTS_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)
