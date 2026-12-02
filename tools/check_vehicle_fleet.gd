extends SceneTree
## Run with Godot --headless --path . --script res://tools/check_vehicle_fleet.gd

const Traffic := preload("res://scripts/life/traffic.gd")
const Stream := preload("res://scripts/world/city_streamer.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Outer := preload("res://scripts/districts/outer_landmarks.gd")
const Luxury := preload("res://scripts/districts/luxury_district.gd")
const Site := preload("res://scripts/world/estate_site.gd")
const Explorer := preload("res://scripts/player/explorer.gd")
const ORIGINAL_IDS := ["mistral", "sundial", "tamarack", "harbor_van", "sunline_taxi",
	"breakwater_pickup", "headland_crossover"]

var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var models := Traffic.catalog()
	var ids: Array[String] = []
	var supercars := 0
	for model in models:
		_expect(model.id not in ids, "Duplicate vehicle id " + String(model.id))
		ids.append(model.id)
		supercars += int(model.category == "supercar")
		_check_model(model)
	_expect(ids.size() >= 40 and supercars >= 8, "Fleet requires at least 40 vehicles and eight supercars")
	_expect(ids.slice(0, ORIGINAL_IDS.size()) == ORIGINAL_IDS, "Original seven ids or catalog order changed")
	if models.is_empty():
		_finish({"models": 0})
		return

	var layout := Layout.generate()
	Outer.prepare(layout)
	Luxury.prepare(layout)
	layout.home_garage = Site.garage_bay()
	var stage := Node3D.new()
	root.add_child(stage)
	var player := Explorer.new()
	stage.add_child(player)
	player.set_physics_process(false)
	var stream := Stream.new()
	stage.add_child(stream)
	var traffic := Traffic.new()
	stage.add_child(traffic)
	var report := traffic.setup(layout, player, stream)
	traffic.set_physics_process(false)
	var unstreamed := Traffic.new()
	stage.add_child(unstreamed)
	var other := unstreamed.setup(layout, player)
	unstreamed.set_physics_process(false)
	_expect(report == other, "Streaming changed traffic or parking counts")
	_expect(traffic._parked.is_empty() and traffic._parked_models.is_empty(), "Streamed parking kept redundant pose arrays")
	var represented := {}
	var moving_exotics := 0
	for i in traffic._moving.size():
		var car := traffic._moving[i]
		var repeated := unstreamed._moving[i]
		_expect(car.model == repeated.model and car.distance == repeated.distance and car.finish == repeated.finish,
			"Seeded traffic changed on repeated setup")
		var model := models[car.model]
		represented[model.id] = true
		moving_exotics += int(model.category == "supercar")
		if float(model.length) > Traffic.MAX_CURB_LENGTH:
			_expect(car.route.speed >= 11.4, "Long vehicle assigned to a tight route")
	_expect(represented.size() == ids.size(), "Some catalog vehicles never entered traffic")
	_expect(moving_exotics > 0 and moving_exotics < traffic._moving.size() / 4, "Unexpected share of exotic cars")
	for i in unstreamed._parked_models.size():
		if i == unstreamed._garage_slot:
			continue
		var parked := models[unstreamed._parked_models[i]]
		_expect(parked.length <= Traffic.MAX_CURB_LENGTH and parked.width <= Traffic.MAX_CURB_WIDTH
			and parked.category != "transit", "Vehicle too large for a curb space")
	_check_garage(traffic, stream, layout.home_garage)
	_check_yielding(traffic)
	if not traffic._moving.is_empty():
		var car := traffic._moving[0]
		player.reveal(car.point + Vector3(3, 1.65, 3), car.point)
		var initial_spin := car.spin
		traffic._physics_process(Traffic.UPDATE_INTERVAL)
		_expect(not is_equal_approx(initial_spin, car.spin), "Moving wheel rotation was lost")
		var close := 0
		var far := 0
		for pool in traffic._used_pools:
			close += pool.bodies.visible_instance_count
			far += pool.distant.visible_instance_count
			_expect(pool.bodies.visible_instance_count * 4 == pool.wheels.visible_instance_count,
				"Wheel instance count disagrees with detailed bodies")
		_expect(close > 0 and far > 0, "Street view did not populate both detail ranges")
		report.merge({"visible_close": close, "visible_distant": far})
	report.merge({"supercars": supercars, "moving_supercars": moving_exotics, "models_in_traffic": represented.size()})
	stage.free()
	_finish(report)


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


func _check_garage(traffic: Node3D, stream: Node3D, anchor: Transform3D) -> void:
	var collider := traffic.find_child("GarageSundial", true, false) as CollisionShape3D
	_expect(collider != null and traffic._garage_slot >= 0, "GarageSundial is missing")
	if collider == null or traffic._garage_model < 0:
		return
	var shape := collider.shape as BoxShape3D
	var expected := anchor.translated_local(Vector3.UP * (shape.size.y * .5 + .12))
	_expect(collider.global_transform.is_equal_approx(expected), "Sundial collider left its garage bay")
	var garage: Dictionary = traffic._models[traffic._garage_model]
	var meshes: Array[Mesh] = [garage.body, garage.wheel, garage.distant]
	var found := {}
	for cell in stream._cells.values():
		for batch in cell.batches:
			if not batch.mesh in meshes or not batch.common_bounds.has_point(anchor.origin):
				continue
			found[batch.mesh] = batch.common_bounds
			if batch.mesh == garage.distant:
				_expect(is_equal_approx(batch.begin_distance, Traffic.DETAIL_DISTANCE), "Distant parking begins at the wrong range")
			else:
				_expect(is_equal_approx(batch.distance, Traffic.DETAIL_DISTANCE), "Detailed parking ends at the wrong range")
	if found.size() == 3:
		_expect(found[garage.body] == found[garage.wheel] and found[garage.body] == found[garage.distant],
			"Parked body, wheels and distant model do not switch together")
	else:
		_expect(false, "Garage is missing a body, a wheel set or a distant model")


func _check_yielding(traffic: Node3D) -> void:
	var follower := Traffic.Car.new()
	follower.half_length = 3.6
	follower.half_width = 1.15
	follower.speed = 13.0
	follower.cruise = 13.0
	var leader := Traffic.Car.new()
	leader.half_length = 3.65
	leader.half_width = 1.15
	leader.point = Vector3(0, 0, -11.65)
	var grid := {Traffic._cell(leader.point): [leader]}
	_expect(traffic._safe_speed(follower, Vector3.FORWARD, grid) < follower.cruise, "Long vehicle did not brake for the lead bumper")
	leader.point.x = 5.7
	_expect(is_equal_approx(traffic._safe_speed(follower, Vector3.FORWARD, grid), follower.cruise),
		"An adjacent lane stopped traffic")


func _expect(condition: bool, message: String) -> void:
	if not condition and message not in errors:
		errors.append(message)


func _finish(report: Dictionary) -> void:
	report.errors = errors
	print("VEHICLE_FLEET_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)
