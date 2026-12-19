extends SceneTree

const Patrol := preload("res://scripts/game/jobs/patrol.gd")
const Jobs := preload("res://scripts/game/jobs/jobs.gd")
const Marea := preload("res://scripts/game/session/marea.gd")
const Course := preload("res://scripts/mobility/motion_path.gd")

var checks := 0
var errors: Array[String] = []
var network := Patrol.RouteNetwork.new()
var patrol := Patrol.new()
var hall: Vector3
var witness: Vector3
var housing: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var jobs := Jobs.new()
	hall = jobs.place("hall")
	witness = jobs.place("witness")
	var doc := Marea.Document.new()
	Marea.build(doc)
	network.build(doc.layout)
	# Keep the real stairs, palm trunks and the block used to break sight.
	for row in doc.objects:
		var point: Vector3 = row.pose.origin
		if absf(point.x) > 40 or point.z > -130 or row.id not in ["luma_music_hall", "aliso_court", "palm"]:
			continue
		var model := doc.catalog.instantiate_object(row.id)
		model.transform = row.pose
		root.add_child(model)
		if row.id == "aliso_court":
			housing = model
	root.add_child(patrol)
	patrol.configure(network, witness, hall)
	await physics_frame
	await physics_frame
	var commute := {"mode": "car", "points": [[62, -165.2], [-55, -165.2]]}
	var before := network.resolve(commute)
	await _warning()
	var caught := _wait_for_arrest()
	_cover()
	_turn()
	var escaped := _run_home()
	await _drive()
	var after := network.resolve(commute)
	_check(before.ok and after.ok and before.points == after.points, "Shared traffic lanes remain available")
	patrol.start()
	patrol.advance(8, hall)
	root.remove_child(patrol)
	_check(_off(), "Removing the district clears the alert, body and sound")
	patrol.free()
	# The dummy mixer releases stopped playbacks on a real-time thread,
	# including when the simulation is accelerated with --fixed-fps.
	for block in 8:
		OS.delay_msec(12)
		await process_frame
	print("PATROL_CHECK ", JSON.stringify({"checks": checks, "errors": errors,
			"caught_seconds": caught, "escaped_seconds": escaped}))
	quit(0 if errors.is_empty() else 1)


func _off() -> bool:
	var car := patrol._car
	return patrol.status().phase == "idle" and not patrol.status().at.is_finite() and not patrol._witness.visible \
			and not car.visible and car.collision_layer == 0 and not car._siren.playing


func _warning() -> void:
	_check(_off(), "No witness or patrol before the hall objective")
	patrol.standby(true)
	var person := patrol._witness
	var phone := person.get_node("Phone") as MultiMeshInstance3D
	_check(person.is_visible_in_tree() and person.position == witness and phone.multimesh.visible_instance_count == 1
			and person.near_count() == 1, "Boardwalk witness with phone at the authored mark")
	var hand := person._batches._poses.get_pixel(27, 0).g
	var initial := person.rotation.y
	patrol.start()
	patrol.advance(1.0, hall)
	_check(person._batches._poses.get_pixel(27, 0).g > hand + .25 and absf(person.rotation.y - initial) > .3,
			"Witness turns and raises the phone")
	var warning := patrol.status()
	paused = true
	patrol.advance(8.0, hall)
	_check(patrol.status() == warning, "Pause freezes dispatch")
	paused = false
	patrol.advance(4.0, hall)
	_check(patrol.status().phase == "warning" and not patrol.status().at.is_finite(), "At least five seconds to react")
	patrol.advance(1.0, hall)
	await physics_frame
	var car := patrol._car
	_check(car.name == &"marea_patrol" and patrol.status().at == car.position and car.is_visible_in_tree() and car.collision_layer == 2
			and not car.is_in_group(&"game_transport"), "Visible patrol belongs to the mission only")
	_check(car._body.mesh.visible_instance_count == 1 and car._wheels.mesh.visible_instance_count == 4
			and car._siren.playing and car._siren.max_distance < 120, "Occupied Juniper, wheels and local siren")
	patrol.advance(.18, hall)
	var first := car._lights[0].light_energy > car._lights[1].light_energy
	patrol.advance(.34, hall)
	_check(first and car._lights[0].light_energy < car._lights[1].light_energy, "Alternating red and blue beacons")


func _wait_for_arrest() -> float:
	var time := 6.52
	var result := ""
	var danger := 0.0
	var lost := false
	var peak := 0.0
	var last := 0.0
	while result.is_empty() and time < 18.0:
		result = patrol.advance(1.0 / 60, hall)
		time += 1.0 / 60
		var phase: String = patrol.status().phase
		lost = lost or phase == "search"
		if phase == "danger":
			danger += 1.0 / 60
			last = patrol._car._siren.volume_linear
			peak = maxf(last, peak)
	_check(not lost, "A single palm trunk does not interrupt the approach")
	_check(peak > .1 and last < peak * .1, "The siren fades before release")
	_check(result == "caught" and time >= 12 and danger > 3, "Standing still leads to a sustained visible arrest")
	_check(_off() and patrol.advance(2, hall).is_empty(), "Terminal event fires once and releases the road")
	patrol.start()
	_check(patrol.advance(18, hall + Vector3(0, .45, -2.0)) == "caught", "Patrol stops alongside the upper steps")
	return snappedf(time, .01)


func _cover() -> void:
	patrol.start()
	patrol.advance(9.0, hall)
	var behind := Vector3(25, .14, -130)
	var eye := patrol.status().at as Vector3
	var ray := PhysicsRayQueryParameters3D.create(eye + Vector3.UP * 1.24, behind + Vector3.UP * 1.4, 1)
	var hit := root.world_3d.direct_space_state.intersect_ray(ray)
	_check(eye.distance_to(behind) < 40 and not hit.is_empty() and housing.is_ancestor_of(hit.collider),
			"Aliso Court hides a nearby person on the far side of the block")
	patrol.advance(.5, behind)
	_check(patrol.status().phase == "search" and patrol.status().progress > 0, "Breaking sight starts search")
	patrol.advance(.5, hall)
	_check(patrol.status().phase == "chase" and patrol.status().progress == 0, "Seeing the player cancels escape")
	_check(patrol.advance(6, behind) == "escaped" and _off(), "Staying behind the building ends the pursuit")


func _turn() -> void:
	patrol.start()
	var previous := Vector3.INF
	var heading := Vector3.LEFT
	var smooth := true
	for i in range(1, 241):
		patrol.advance(.05, hall + Vector3.BACK * (.1 * i))
		var at: Vector3 = patrol.status().at
		var front := -patrol._car.basis.z
		if previous.is_finite():
			var step := at - previous
			smooth = smooth and step.length() <= .54 and heading.dot(front) > .98 and step.normalized().dot(front) > .93
		previous = at
		heading = front
	_check(smooth and heading.z > .7 and previous.z > -156, "The car faces along its lane into the southbound turn")
	patrol.stop()
	_check(_off(), "Cancellation clears pursuit")


func _run_home() -> float:
	patrol.start()
	var result := ""
	var time := 0.0
	while result.is_empty() and time < 22.0:
		time += .05
		result = patrol.advance(.05, hall + Vector3.BACK * (time * 6.0))
	_check(result == "escaped" and time >= 11, "A six-metre-per-second runner can escape towards Side B")
	return snappedf(time, .01)


func _drive() -> void:
	var route := network.resolve({"mode": "car", "points": [[0, -165.2], [-165.2, -90], [-165.2, 45]]})
	var street := Course.new(route)
	var car := StaticBody3D.new()
	car.collision_layer = 2
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.5, 4.6)
	var shape := CollisionShape3D.new()
	shape.position.y = .75
	shape.shape = box
	car.add_child(shape)
	car.transform = Transform3D(Basis.looking_at(street.heading(0, 1)), street.sample(0))
	root.add_child(car)
	await physics_frame
	patrol.start()
	patrol.advance(7, car.position, car)
	_check(patrol.status().phase == "chase", "The driver's own hull cannot mask them from patrol")
	var result := ""
	for i in range(1, 150):
		var distance := 2.2 * i
		car.transform = Transform3D(Basis.looking_at(street.heading(distance, 1)), street.sample(distance))
		result = patrol.advance(.1, car.position, car)
		if not result.is_empty():
			break
	_check(result == "escaped" and _off(), "Driving out of range works while remaining in the car")
	car.free()
