extends SceneTree

const Fleet := preload("res://scripts/game/session/fleet.gd")
const Parked := preload("res://tools/city_editor/parked_vehicle.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fleet := Fleet.new()
	var catalog := Catalog.new()
	var pose := Transform3D(Basis(Vector3.UP, .48), Vector3(30, 2, 14))
	for spec: Dictionary in Parked.VehicleCatalog.Library.MODELS:
		var model := Parked.VehicleCatalog.model(spec.id)
		var editor := catalog.instantiate_object(spec.id)
		editor.transform = pose
		root.add_child(editor)
		var live := fleet.create(spec.id, pose) as Fleet.Car
		var shapes := live.find_children("*", "CollisionShape3D", true, false)
		Parked.attach_distance(live, spec.id)
		root.add_child(live)
		_check(shapes.size() > 0 and live.find_children("*", "CollisionShape3D", true, false) == shapes
				and live.wheels.size() == 4, spec.id + " keeps the driving rig")
		_verify(editor, model)
		_verify(live, model)
		_check(live.get_node("Distant").mesh == editor.find_child("Distant", true, false).mesh,
				spec.id + " shares the authored distance mesh between modes")
		live.free()
		editor.free()
	print("PARKED_LOD_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _verify(car: Node3D, model: Dictionary) -> void:
	var far := car.find_child("Distant", true, false) as MeshInstance3D
	_check(far and far.mesh == model.distant and far.global_transform.is_equal_approx(car.global_transform)
			and far.visible and far.visibility_parent.is_empty(), model.id + " matches the road origin")
	if not far:
		return
	_check(far.visibility_range_begin - far.visibility_range_begin_margin > 50.0
			and far.visibility_range_end == 0.0,
			model.id + " clear of the driving camera and visible across the island")
	var wheels := 0
	var bodies := 0
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if part == far:
			continue
		_check(part.get_node_or_null(part.visibility_parent) == far, model.id + " switches " + String(part.name))
		if part.mesh == model.wheel:
			wheels += 1
		if part.mesh == model.body:
			bodies += 1
	_check(wheels == 4 and bodies == 1, model.id + " one near car")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)
