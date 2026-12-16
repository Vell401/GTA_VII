extends SceneTree

const Air := preload("res://scripts/game/transit/aircraft.gd")
const Boat := preload("res://scripts/game/transit/boat.gd")
const Train := preload("res://scripts/game/transit/train.gd")
const DT := 1.0 / 60.0
const FULL := {"throttle": 1.0}
const BRAKE := {"brake": true}
const BACK := {"throttle": -1.0}

var _failures: Array[String] = []
var _checks := 0
var _name := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(_name + " " + label)
		push_error(_failures.back())


func _drive(body, command: Dictionary, seconds: float) -> void:
	for i in roundi(seconds / DT):
		body.drive(command, DT)


func _configure(body, id: String) -> void:
	_name = id
	body.configure(id)
	root.add_child(body)
	body.reset_at(Transform3D.IDENTITY)
	await physics_frame
	await physics_frame
	_check(body.can_exit(), "exit at spawn")
	_check(body.collision_layer == 2 and body.collision_mask == 3 and body.get_shape_owners().size() > 0,
			"physical hull")
	_drive(body, FULL, 1.0)
	_check(body.position.is_zero_approx(), "parked")
	body.set_driver(true)
	body.set_first_person(true)
	_check(body.camera_info().eye.y > 0.8 and not body.access_points().is_empty(), "seat and access")
	body.set_first_person(false)


func _slab(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	body.position = center
	root.add_child(body)
	return body


func _run() -> void:
	var floor_body := _slab(Vector3(0, -0.5, 0), Vector3(3000, 1, 6000))
	for id: String in Air.Aircraft.MODELS:
		var craft := Air.new()
		await _configure(craft, id)
		if Air.AIRFRAMES[id].has("climb"):
			_rotorcraft(craft)
		else:
			_jet(craft)
		_check(craft.grounded and absf(craft.position.y) < 0.035 and craft.can_exit(),
				"touchdown %s, speed %.2f" % [craft.position, craft.speed_kmh()])
		craft.set_driver(false)
		craft.free()
	floor_body.free()
	for id: String in Boat.HULLS:
		var vessel := Boat.new()
		var entry: Dictionary = Boat.Vessels.MODELS.get(id, Boat.EXTRA_VESSELS.get(id))
		var beam: float = entry.bounds[1][0]
		var pier := _slab(Vector3(beam + 1.5, 0.12, 0), Vector3(2.0, 1.0, 18.0))
		await _configure(vessel, id)
		_boat(vessel)
		vessel.free()
		pier.free()
	var train := Train.new()
	await _configure(train, "ocean_line_train")
	await _train(train)
	train.free()
	print("TRANSIT_DRIVE_CHECK ", JSON.stringify({"checks": _checks, "errors": _failures}))
	quit(0 if _failures.is_empty() else 1)


func _jet(body: Air) -> void:
	_drive(body, {"steer": 1.0, "throttle": 1.0}, 2.4)
	_check(body.grounded and body.position.x > 0.4 and body.rotation.y < -0.15, "steer on taxiway")
	_drive(body, BRAKE, 2.0)
	_check(body.can_exit(), "taxi brake")
	body.reset_at(Transform3D.IDENTITY)
	_drive(body, {"throttle": 1.0, "pitch": 1.0}, 1.5)
	_check(body.grounded and body.position.z < -2.0 and body.speed_kmh() > 16.0, "takeoff roll")
	for i in roundi(7.8 / DT):
		var rotate: bool = body.flight_info().altitude < 0.6
		body.drive({"throttle": 1.0, "pitch": 1.0 if rotate else 0.0}, DT)
	_check(not body.can_exit() and body.position.y > 11.0, "takeoff %s" % body.position)
	_drive(body, {"roll": 1.0}, 0.5)
	_drive(body, {}, 1.2)
	_check(body.rotation.z < -0.2 and body.rotation.y < -0.05 and body.position.x > 0.15,
			"banked turn %s %s" % [body.position, body.rotation])
	_drive(body, {"roll": -1.0}, 0.5)
	_drive(body, {}, 1.0)
	_check(absf(body.basis.x.y) < 0.04, "level by opposite aileron")
	for i in roundi(22.0 / DT):
		var approach: bool = body.flight_info().altitude > 3.0
		body.drive({"pitch": -1.0 if approach and body.basis.z.y < 0.11 else 0.0,
				"throttle": -1.0, "brake": not approach}, DT)


func _rotorcraft(body: Air) -> void:
	var rotor := body.model.find_child("MainRotor", true, false) as Node3D
	_drive(body, {"lift": 1.0}, 3.2)
	_check(not body.can_exit() and body.position.y > 10.0 and not rotor.basis.is_equal_approx(Basis.IDENTITY),
			"vertical takeoff and rotor animation")
	_drive(body, {}, 2.2)
	var hover := body.position
	_drive(body, {}, 1.8)
	_check(body.position.distance_to(hover) < 0.05, "hover")
	_drive(body, {"steer": 0.7, "pitch": -1.0}, 1.2)
	_check(body.position.x > 0.1 and body.position.z < -0.6 and body.rotation.y < -0.2, "cyclic and pedal")
	_drive(body, {"lift": -1.0, "brake": true}, 6.0)


func _boat(body: Boat) -> void:
	var deep := _name in ["madrigal", "juniper_sound"]
	_drive(body, FULL, 17.0 if deep else 6.0)
	var cruise := body.speed_kmh()
	_drive(body, {}, 0.6)
	_check(cruise > 20.0 and body.speed_kmh() < cruise and body.speed_kmh() > 0.65 * cruise, "coasting")
	_drive(body, {"steer": 1.0, "throttle": 1.0}, 5.0 if deep else 1.4)
	_check(body.rotation.y < -0.15 and body.position.x > 0.1 and body.model.rotation.z < -0.01,
			"turn and heel")
	_drive(body, BRAKE, 18.0 if deep else 7.0)
	_check(body.speed_kmh() < 0.05 and not body.can_exit(), "stop in open water")
	var stern := body.position
	_drive(body, BACK, 1.0)
	_check((body.position - stern).dot(body.basis.z) > 0.2, "reverse propeller")
	body.reset_at(Transform3D.IDENTITY)
	_check(body.can_exit(), "return to berth")


func _train(body: Train) -> void:
	_check(body.model.has_method(&"set_doors") and body._doors.size() == 12, "twelve imported door leaves")
	_check(_clear_door(body, 1) and not _clear_door(body, -1), "only platform side open")
	_drive(body, FULL, 0.5)
	_check(body.position.is_zero_approx() and not body.can_exit() and body.door_travel > 0.2, "door interlock")
	_drive(body, FULL, 7.0)
	await physics_frame
	_check(body.speed_kmh() > 28.0 and body.door_travel == 0.0, "traction")
	_check(not _clear_door(body, 1), "physical doors closed in motion")
	_drive(body, BRAKE, 5.0)
	_check(body.speed_kmh() < 0.1 and not body.can_exit(), "brake away from platform")
	for i in range(1, Train.STOPS.size()):
		_to_station(body, FULL, Train.STOPS[i])
	_to_station(body, BACK, Train.STOPS[1])
	_check(body.camera_info().reverse, "rear driving cab")
	_to_station(body, BACK, 0.0)


func _clear_door(body: Train, side: int) -> bool:
	var center := body.position + Vector3(0, 1.94, 0.2)
	var ray := PhysicsRayQueryParameters3D.create(center + Vector3.RIGHT * side * 2.4, center, 2)
	return body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _to_station(body: Train, command: Dictionary, station: float) -> void:
	for i in range(60 * 45):
		body.drive(command, DT)
		if absf(body.distance - station) < 0.1 and body.can_exit():
			break
	_check(body.can_exit() and body.speed_kmh() == 0.0 and body.position.distance_to(Vector3(0, 0, -station)) < 0.02,
			"automatic stop at %.1f, got %s" % [station, body.position])
