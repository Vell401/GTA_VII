extends SceneTree
## Run with Godot --headless --path . --script res://tools/check_vehicle_fleet.gd

const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")
const ORIGINAL_IDS := ["mistral", "sundial", "tamarack", "harbor_van", "sunline_taxi",
	"breakwater_pickup", "headland_crossover"]

var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var models := Vehicles.catalog()
	var ids: Array[String] = []
	var supercars := 0
	for model in models:
		_expect(model.id not in ids, "Duplicate vehicle id " + String(model.id))
		ids.append(model.id)
		supercars += int(model.category == "supercar")
		_check_model(model)
	_expect(ids.size() >= 40 and supercars >= 8, "Fleet requires at least 40 vehicles and eight supercars")
	_expect(ids.slice(0, ORIGINAL_IDS.size()) == ORIGINAL_IDS, "Original seven ids or catalog order changed")
	_finish({"models": ids.size(), "supercars": supercars})


func _check_model(model: Dictionary) -> void:
	var body: ArrayMesh = model.body
	var wheel: ArrayMesh = model.wheel
	var far: ArrayMesh = model.distant
	var id: String = model.id
	_expect(body.get_surface_count() == 3 and wheel.get_surface_count() == 1 and far.get_surface_count() == 1,
		id + " draw surfaces differ from paint, trim, glass / wheel / distant")
	var triangles := 0
	for i in body.get_surface_count():
		triangles += body.surface_get_array_index_len(i) / 3
	_expect(far.surface_get_array_index_len(0) / 3 < triangles, id + " distant mesh does not reduce triangles")
	_expect(absf(wheel.get_aabb().position.y + model.radius) < .015, id + " wheel is not centred on its rolling radius")
	_expect(absf(far.get_aabb().position.y) < .07, id + " distant tyres lost their contact plane")
	var mounts: PackedVector3Array = model.wheel_positions
	var axles: Vector2 = model.axles
	_expect(mounts.size() == 4 and axles.x < 0 and axles.y > 0, id + " missing front or rear axle")
	if mounts.size() == 4:
		for i in mounts.size():
			var z := axles.x if i < 2 else axles.y
			var x := float(model.track) * (-0.5 if i % 2 == 0 else 0.5)
			_expect(mounts[i].is_equal_approx(Vector3(x, model.radius, z)), id + " wheel mount does not match the model")
	if id == "sundial":
		_expect(axles.is_equal_approx(Vector2(-1.42, 1.42)) and is_equal_approx(model.radius, .351)
			and Vector3(model.width, model.height, model.length).is_equal_approx(Vector3(1.92, 1.45, 4.78)),
			"Sundial no longer fits the original garage trim")


func _expect(condition: bool, message: String) -> void:
	if not condition and message not in errors:
		errors.append(message)


func _finish(report: Dictionary) -> void:
	report.errors = errors
	print("VEHICLE_FLEET_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)
