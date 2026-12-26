extends SceneTree

const Motion := preload("res://scripts/mobility/city_motion.gd")
const Car := preload("res://scripts/game/cars/car.gd")
const Fleet := preload("res://scripts/game/session/fleet.gd")
var errors: Array[String] = []
var checks := 0
var city := Motion.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _verify(label: String, driver: Node3D = null) -> void:
	city._grid.cells.clear()
	city._index_group(city._parked, true, driver)
	var expected := Motion.MotionStep.Grid.new()
	var inverse := city.global_transform.affine_inverse()
	var correct := true
	for actor in city._parked:
		if city._drivers.has(actor):
			var body := city._drivers[actor]
			if not is_instance_valid(body) or not body.is_inside_tree():
				continue
			if actor.at != inverse * body.global_position or actor.forward != -body.global_basis.z:
				correct = false
			if driver == body:
				continue
		expected.insert(actor)
	_check(correct, label + " poses")
	_check(city._grid.cells == expected.cells, label + " ordered cells")


class ParkingPlan:
	var bodies: Array[Node3D] = []

	func node_for(_kind: String, index: int) -> Node3D:
		return bodies[index]


func _registered(lot: Node3D, pilot: Car, adjacent: Node3D) -> void:
	var plan := ParkingPlan.new()
	plan.bodies.assign(lot.get_children())
	for i in Motion.ParkingIndex.MIN_CARS:
		city.parking.append({"id": "juniper", "scale": 1.0, "pose": Transform3D.IDENTITY,
				"index": i if i < plan.bodies.size() else -1})
	city._start(plan)
	_verify("Registered plan")
	_check(city._parked.is_read_only() and city._drivers.is_read_only(), "Freeze only registration tables")
	var initial: WeakRef = weakref(city._parking_index._poses)
	paused = true
	adjacent.global_position += Vector3(80, 3, 0)
	city._parked[-1].at += Vector3(0, 0, 120)
	_verify("Moved bodies and fixed slots", pilot)
	lot.remove_child(adjacent)
	_verify("Unloaded registered body")
	lot.add_child(adjacent)
	_verify("Reconnect and exit")
	paused = false
	_check(initial.get_ref() == city._parking_index._poses, "Boarding and relocation keep one pose observer")
	city._clear()
	_check(not initial.get_ref() and not city._parked.is_read_only() and not city._drivers.is_read_only()
			and adjacent.get_signal_connection_list(&"parking_pose_changed").is_empty(), "Clear releases the sealed plan")
	plan.bodies.reverse()
	city._start(plan)
	_verify("Rebuild with different owners")
	_check(city._drivers[city._parked[0]] == plan.bodies[0]
			and adjacent.get_signal_connection_list(&"parking_pose_changed").size() == 1, "Connect each new body once")
	city._clear()


func _run() -> void:
	root.add_child(city)
	var area := Node3D.new()
	root.add_child(area)
	var lot := Node3D.new()
	area.add_child(lot)
	var fleet := Fleet.new()
	var size := Motion.ParkingIndex.MIN_CARS
	for i in size:
		var actor := Motion.Actor.new()
		actor.vehicle_size("juniper")
		actor.at = Vector3((i % 23) * 5, 0, (i / 23) * 9)
		city._parked.append(actor)
		if i >= size - 2:
			continue
		var body: RigidBody3D
		if i == 0:
			body = fleet.create("juniper", Transform3D.IDENTITY) as RigidBody3D
		elif i == 1:
			body = RigidBody3D.new()
		else:
			body = Car.new()
		body.freeze = true
		body.position = actor.at
		lot.add_child(body)
		city._drivers[actor] = body
	var pilot := city._drivers[city._parked[0]] as Car
	var adjacent := city._drivers[city._parked[3]]
	_verify("First tick")
	_verify("Unchanged")
	paused = true
	adjacent.rotate_y(.625)
	_verify("Immediate rotation in pause")
	adjacent.position += Vector3(.9, .35, 0)
	_verify("Within a cell")
	adjacent.global_position = Vector3(-60.01, .11, 89.99)
	_verify("Cross two boundaries")
	lot.rotate_y(.2)
	_verify("Parent rotation before tree notification")
	area.position.z = 24
	_verify("Grandparent movement")
	city.position.x = -20
	_verify("Change the traffic origin")
	city._parked[-1].at += Vector3(96, 0, 0)
	city._drivers[city._parked[1]].position.z -= 48.0
	_verify("Stationary slot and generic chassis")
	lot.remove_child(adjacent)
	_verify("Remove without freeing")
	area.add_child(adjacent)
	_verify("Back under a new parent")
	adjacent.reparent(lot, false)
	_verify("Reparent")
	paused = false
	await process_frame
	_verify("After deferred notification")
	_verify("Board", pilot)
	_verify("Exit")
	pilot.freeze = false
	pilot.linear_velocity = Vector3(0, 0, 25.0)
	var start := pilot.global_position
	for i in 12:
		await physics_frame
		_verify("Active rigid body %d" % i)
	_check(pilot.global_position.distance_to(start) > .05, "Body must have moved")
	pilot.freeze = true
	_verify("Park again")
	city._drivers[city._parked[8]].free()
	_verify("Freed chassis")
	_verify("Next tick after removal")
	city._drivers.erase(city._parked[8])
	city._drivers[city._parked[8]] = adjacent
	_verify("Reassign a slot")
	city._drivers.erase(city._parked[8])
	city._parked.reverse()
	_verify("New order")
	var rng := RandomNumberGenerator.new()
	rng.seed = 714
	for tick in 48:
		for j in 3:
			var actor := city._parked[rng.randi_range(0, size - 1)]
			if not city._drivers.has(actor):
				continue
			var target := city._drivers[actor]
			target.position += Vector3(rng.randf_range(-45, 45), 0, rng.randf_range(-45, 45))
			target.rotate_y(.33)
		_verify("Several edits in one frame %d" % tick)
	city._clear()
	_check(adjacent.get_signal_connection_list(&"parking_pose_changed").is_empty(), "Release pose observers")
	_registered(lot, pilot, adjacent)
	city.free()
	area.free()
	print("PARKING_POSES_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)
