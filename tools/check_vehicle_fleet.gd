extends SceneTree
## Run with Godot --headless --path . --script res://tools/check_vehicle_fleet.gd

const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")
const TrafficModels := preload("res://scripts/mobility/traffic_models.gd")
const Inspection := preload("res://tools/asset_inspection.gd")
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
	_expect("mesa_camper" in ids and "mesa_suntrail" in ids, "Cabover and Suntrail have independent entries")
	_check_traffic(ids)
	_finish({"models": ids.size(), "supercars": supercars})


func _check_traffic(ids: Array[String]) -> void:
	var pool := TrafficModels.all_models()
	var seen := {}
	for key in range(128):
		var tickets := TrafficModels.for_seed(key)
		_expect(tickets == TrafficModels.for_seed(key), "Same city seed must restore the traffic roster")
		var roster := {}
		var exotic := 0
		for id in tickets:
			_expect(id in ids and id in pool, "Unknown traffic vehicle " + id)
			if id not in ids:
				continue
			roster[id] = true
			seen[id] = true
			exotic += int(Vehicles.model(id).category == "supercar")
		_expect(roster.size() == TrafficModels.SLOTS.size(), "Two traffic slots selected the same model")
		_expect(exotic == 1 and tickets.size() == 40, "Keep supercars rare in city traffic")
	_expect(seen.size() == pool.size(), "Unreachable or repeated car in traffic roster")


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
	_check_lods(model, body, "body")
	_check_lods(model, wheel, "wheel")
	_check_lods(model, far, "distant")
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
	if id == "mesa_suntrail":
		_check_motorhome(model)


func _check_lods(model: Dictionary, mesh: ArrayMesh, part: String) -> void:
	# Unused vertices keep the original AABB even if a LOD loses its tyres.
	var label: String = model.id + " " + part
	var radius := float(model.radius)
	var limit := .5 * float(model.tire)
	if part != "distant" and not model.has("parts"):
		limit = minf(limit, .035)
	for i in mesh.get_surface_count():
		var raw := RenderingServer.mesh_get_surface(mesh.get_rid(), i)
		var stride := RenderingServer.mesh_surface_get_format_index_stride(raw.format, raw.vertex_count)
		var vertices: PackedVector3Array
		for lod: Dictionary in raw.get("lods", []):
			_expect(lod.edge_length <= limit + .00001, label + " excessive LOD error")
			if part == "body":
				continue
			if vertices.is_empty():
				vertices = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var data: PackedByteArray = lod.index_data
			var grounded := false
			for offset in range(0, data.size(), stride):
				var index := data.decode_u16(offset) if stride == 2 else data.decode_u32(offset)
				var height := vertices[index].y + (radius if part == "wheel" else 0.)
				if absf(height) < .05 * radius:
					grounded = true
					break
			_expect(grounded, label + " tyres floated above the road at reduced LOD")


func _check_motorhome(model: Dictionary) -> void:
	var preview := Node3D.new()
	Vehicles.instantiate_model(preview, model)
	var anchors := preview.find_child("Anchors", true, false)
	for key in ["EntryOutside", "EntryInside", "DriverSeat", "PassengerSeat", "BenchFront",
			"BenchRear", "Table", "CashBox", "Kitchen", "Bed"]:
		_expect(anchors != null and anchors.get_node_or_null(key) is Node3D, "Missing Suntrail anchor " + key)
	var interior := preview.find_child("Interior", true, false) as MeshInstance3D
	_expect(interior != null and interior.mesh != null and interior.visibility_range_end > model.length,
			"Suntrail has a furnished interior with a distance limit")
	var door := preview.find_child("EntryDoor", true, false) as MeshInstance3D
	var lid := preview.find_child("CashBoxLid", true, false) as MeshInstance3D
	_expect(door != null and door.has_node("Collision/Box0") and door.position.x > 1.0,
			"Suntrail entrance collision follows the hinge")
	_expect(lid != null and lid.position.x < 0 and lid.get_aabb().size.z > .2,
			"Suntrail cash box lid pivots below the bench")
	var report := Inspection.new()
	report.inspect(preview, model.source)
	_expect(report.triangle_counts.size() > 1, "Suntrail has a simplified near mesh")
	report.show_level(report.triangle_counts.size() - 1)
	var wheel := preview.find_child("Wheel", true, false) as MeshInstance3D
	# Check the rendered indices, since unused vertices keep the original AABB.
	var grounded := false
	for vertex: Vector3 in wheel.mesh.get_faces():
		if vertex.y < -.95 * float(model.radius):
			grounded = true
			break
	_expect(grounded, "Suntrail tyres still reach the ground at the coarsest preview LOD")
	preview.free()


func _expect(condition: bool, message: String) -> void:
	if not condition and message not in errors:
		errors.append(message)


func _finish(report: Dictionary) -> void:
	report.errors = errors
	print("VEHICLE_FLEET_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)
