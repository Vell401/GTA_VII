extends "res://tools/game/interactions/commerce/cargo_case.gd"

## Run with -- --capture for the kerb, handle, window, driver's view and
## farewell. Use --rendering-method gl_compatibility for the second pass.
const Landing := preload("res://scripts/game/interactions/taxi/landing.gd")
const Passenger := preload("res://scripts/game/interactions/taxi/passenger.gd")
const Cast := Passenger.Crowd.Cast
const Contacts := preload("res://scripts/mobility/traffic_contacts.gd")
var car: Car
var landing: Landing
var rider := Passenger.new()


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/taxi-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "TAXI_PASSENGER_CHECK", "taxi-passenger")


func _cleanup() -> void:
	_check(not paused and rider.finished, "The fare releases the only passenger")


func _campaign() -> void:
	await _ticks()
	car = game.district.find_car("sunline_taxi")
	if not _check(is_instance_valid(car), "Stock Sunline on the street"):
		return
	var parked := car.global_transform
	landing = Landing.new(game)
	var at := landing.sample(parked)
	if not _check(at.is_finite() and at.y > parked.origin.y + .075, "Waiting on the raised sidewalk"):
		return
	_check(not landing.sample(parked.translated(Vector3.UP * 3.)).is_finite(), "Never use the deck below")
	_check(not landing.sample(parked.translated_local(Vector3.LEFT * 3.8)).is_finite(),
			"Do not cross another lane to reach a distant pavement")
	var access := landing.access(car, at)
	if not _check(not access.is_empty(), "Clear approach to the right rear door"):
		return
	await _obstacle(access)
	await _kerb(parked, at)
	if not _check(game.player.board(car), "Driver enters the actual Sunline"):
		return
	await _ticks(18)
	var direction := (-car.global_basis.x - 1.35 * car.global_basis.z).normalized()
	rider.wait_at(game.district, at, direction, "fare_1")
	var body := rider._view
	var person := body.person
	await _advance(46)
	_check(_point(6, Passenger.Crowd.WRIST).y - at.y > 1.48 and not body.is_physics_processing(),
			"Raise a palm without creating a background simulation")
	await _angle("01-hail", Vector3(1.69, 1.53, -2.13), Vector3(1.81, 1.05, .91), 41.)
	rider.board(car, access.door, access.side)
	for i in 200:
		await _advance(1)
		if rider.state == Passenger.State.ENTER and rider._time >= .33:
			break
	var grip := _point(4, Vector3(-.265, .807, -.039))
	var handle := car._rig._sprung.to_global(Passenger.HANDLE)
	_check(grip.distance_to(handle) < .09, "Reach the rear handle before switching sides of the sill")
	await _angle("02-handle", Vector3(2.84, 1.31, -.88), Vector3(1.27, 1.09, 1.04), 38.)
	await _advance(51)
	if not _check(rider.seated and rider._view == body and rider._view.person == person
			and body.get_parent() == car._rig._sprung, "Same walker rides on the sprung body"):
		return
	_check(game.district.find_children("SunlinePassenger", "", true, false).size() == 1, "No kerb double")
	_clearance()
	await _angle("03-window", Vector3(2.04, 1.48, .19), Vector3(.43, 1.36, .86), 33.)
	await _driver()
	await _drive_short()
	car.reset_at(parked)
	await _advance(18)
	_check(body.position.is_equal_approx(Passenger.SEAT), "A reset cannot separate the customer and cushion")
	_check(game.player.try_exit(), "The driver can leave the occupied cab")
	await _advance(12)
	_check(rider.seated and body.position.is_equal_approx(Passenger.SEAT), "The rear occupant stays in place")
	if not _check(game.player.board(car), "Driver returns"):
		return
	await _advance(12)
	access = landing.access(car)
	if not _check(not access.is_empty(), "Confirm a safe exit at the actual door"):
		return
	rider.leave(game.district, access.feet, access.away, access.door)
	for i in 240:
		await _advance(1)
		if rider.state == Passenger.State.THANK and rider._time >= .58:
			break
	_check(not rider.seated and body.get_parent() == game.district and body.global_position.distance_to(access.feet) < .02
			and _point(6, Passenger.Crowd.WRIST).y - access.feet.y > 1.47, "Wave from the verified pavement")
	await _angle("05-farewell", Vector3(1.81, 1.41, -2.03), Vector3(1.66, 1.02, .87), 42.)
	await _advance(52)
	_check(body.global_position.distance_to(access.feet) > .21, "Walk away along the pavement")
	await _angle("06-leaving", Vector3(1.72, 1.48, -2.62), Vector3(1.88, 1.02, .51), 39.)
	await _advance(76)
	_check(rider.finished and not is_instance_valid(body), "Free the cast when the walk ends")
	await _outfits(access)


func _kerb(parked: Transform3D, waiting: Vector3) -> void:
	# Foot on the road, right at the step and on the sloping kerbstone.
	for gap: float in [.33, .24, .09]:
		var stop := parked.translated_local(Vector3.LEFT * gap)
		car.reset_at(stop)
		await _ticks(2)
		var approach := landing.access(car, waiting)
		var exit := landing.access(car)
		if not _check(landing.sample(stop).is_finite() and not approach.is_empty() and not exit.is_empty(),
				"An unobstructed kerb permits both directions at %.2f m" % gap):
			continue
		var step := car.to_local(approach.door)
		_check(step.x >= 1.339 and step.x < 1.641 and approach.door.is_equal_approx(exit.door),
				"Stable footing within reach of the actual rear handle")
		if gap == .24:
			var doorway := car.to_global(Vector3(Landing.DOOR_X, step.y, Landing.DOOR_Z))
			await _obstacle(approach, doorway)
	car.reset_at(parked)
	await _ticks(2)


func _obstacle(access: Dictionary, doorway := Vector3.INF) -> void:
	if not doorway.is_finite():
		doorway = access.door
	var obstacle := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.22, 1.8, .22)
	obstacle.add_child(shape)
	game.district.add_child(obstacle)
	obstacle.global_position = doorway + Vector3.UP * .9
	await _ticks(2)
	_check(landing.access(car, access.feet).is_empty() and landing.access(car).is_empty(),
			"Reject pickup and exit beside a blocked door")
	shape.shape.size = Vector3(3., 1.8, .14)
	obstacle.global_position = doorway.lerp(access.feet, .51) + Vector3.UP * .9
	await _ticks(2)
	_check(landing.access(car, access.feet).is_empty() and landing.access(car).is_empty(),
			"A wall between passenger and door blocks both directions")
	obstacle.global_position += Vector3.UP * 2.4
	await _ticks(2)
	_check(not landing.access(car, access.feet).is_empty() and not landing.access(car).is_empty(),
			"A high arch permits both directions")
	obstacle.free()
	await _ticks(2)
	# Traffic actors do not have a PhysicsBody3D. Put a temporary pedestrian
	# in the live contacts list and remove it before the next simulation tick.
	var local := game.district.motion._contacts._local
	var walker := Contacts.Actor.new()
	walker.mode = "walk"
	walker.at = game.district.motion.to_local(doorway)
	var crossing := Contacts.Body.new(walker, null)
	local.append(crossing)
	_check(landing.access(car, access.feet).is_empty() and landing.access(car).is_empty(),
			"A passer-by can block both directions")
	walker.at.y += 3.
	_check(not landing.access(car, access.feet).is_empty(), "Ignore a pedestrian on the upper floor")
	local.erase(crossing)
	_check(not landing.access(car, access.feet).is_empty(), "Recheck the cleared sidewalk")


func _advance(count: int) -> void:
	for i in count:
		await physics_frame
		rider.advance(1. / 60.)


func _driver() -> void:
	var player := game.player
	player.toggle_view()
	player.camera.turn(Vector2(1050., -105.), true, true)
	await _advance(33)
	var face := _point(2, Vector3(0, 1.575, -.111))
	var mouth := _point(2, Vector3(0, 1.512, -.124))
	var camera := player.camera
	_check(player.first_person and camera.is_position_in_frustum(face)
			and _sight(camera.global_position, face) and _sight(camera.global_position, mouth),
			"Visible face at the real limit of the driver's pan")
	_clearance()
	await _shot("04-driver")
	player.toggle_view()


func _sight(eye: Vector3, face: Vector3) -> bool:
	var body := car._rig._body
	var a := body.to_local(eye)
	var b := body.to_local(face)
	for surface in body.mesh.get_surface_count():
		if surface == car._rig._glass:
			continue
		var data := body.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var j := indices[i]
			# The cockpit shader hides the baked traffic driver.
			if surface == car._rig._trim and floori(data[Mesh.ARRAY_TEX_UV][j].x * 32.) in [14, 15, 16]:
				continue
			if Geometry3D.segment_intersects_triangle(a, b, points[j], points[indices[i+1]], points[indices[i+2]]) != null:
				return false
	return true


func _drive_short() -> void:
	var start := car.global_position
	_down(KEY_W, true)
	await _advance(43)
	_down(KEY_W, false)
	_down(KEY_SPACE, true)
	await _advance(86)
	_down(KEY_SPACE, false)
	await _advance(30)
	_check(start.distance_to(car.global_position) > .6 and rider._view.position.is_equal_approx(Passenger.SEAT),
			"Drive and brake with the original rear-seat transform")


func _joint(id: int) -> Transform3D:
	var poses := rider._view._batches._poses
	var q := poses.get_pixel(2 * id, 0)
	var t := poses.get_pixel(2 * id + 1, 0)
	return Transform3D(Basis(Quaternion(q.r, q.g, q.b, q.a)), Vector3(t.r, t.g, t.b))


func _point(id: int, rest: Vector3) -> Vector3:
	return rider._view.to_global(_joint(id) * rest)


func _clearance() -> void:
	var body := rider._view
	var rig := body._batches
	var joints: Array[Transform3D] = []
	for i in Cast.JOINTS:
		joints.append(body.transform * _joint(i))
	var data := rig._close_body[body.person.look].mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var weights: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var bottom := INF
	var bounds := AABB(Passenger.SEAT, Vector3.ZERO)
	for i in vertices.size():
		var a := floori(16 * weights[i].x)
		var b := floori(16 * weights[i].y)
		var q := joints[a] * vertices[i]
		if a != b:
			var blend := clampf((16 * weights[i].x - a - .12) / .46, 0., 1.)
			q = q.lerp(joints[b] * vertices[i], blend)
		bounds = bounds.expand(q)
		if q.z > .778 and absf(q.x - .423) < .163:
			bottom = minf(bottom, q.y)
	for point: Vector3 in rig._close_hair[body.person.haircut].mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		bounds = bounds.expand(joints[2] * point)
	_check(absf(bottom - .7993) < .009 and absf(bounds.position.y - .415) < .004,
			"Trouser fabric on the cushion and soles on the floor")
	_check(bounds.end.y < 1.747 and bounds.end.x < .764 and bounds.position.z > .21 and bounds.end.z < 1.1,
			"Clear the headliner, glass, partition and headrest")


func _outfits(access: Dictionary) -> void:
	var looks := {}
	for i in 5:
		rider.wait_at(game.district, access.feet, -car.global_basis.x, "fare_%d" % i)
		rider.board(car, access.door)
		rider.advance(5.)
		rider.advance(1.)
		looks[rider._view.person.look] = true
		_clearance()
		rider.clear()
		await _ticks(2)
	_check(looks.size() == 5, "All five passenger cuts")


func _angle(id: String, eye: Vector3, aim: Vector3, lens: float) -> void:
	if capture.is_empty():
		return
	var frame := car._rig._sprung.global_transform.orthonormalized()
	var camera := game.player.camera
	var original := camera.global_transform
	var fov := camera.fov
	paused = true
	game.ui.hide()
	camera.fov = lens
	camera.global_position = frame * eye
	camera.look_at(frame * aim)
	await _shot(id)
	camera.global_transform = original
	camera.fov = fov
	game.ui.show()
	paused = false
