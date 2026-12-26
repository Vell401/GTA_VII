extends "res://tools/game/interactions/commerce/cargo_case.gd"


func _initialize() -> void:
	_run.call_deferred(_campaign, _plan, "MESA_KERB_CHECK", "mesa-kerb")


func _campaign() -> void:
	await _ticks()
	var car := game.district.find_car("mesa_suntrail") as Car
	var offer := commerce._work._roads.offer(Shifts.fresh())
	var bay := Shifts.point(offer.stops[2])
	# Aim the inside edge of a shoe at the bevel on the actual recipient's
	# street, a little farther out in the lane than the unloading marker.
	var pose := Transform3D(Basis.looking_at(Vector3.LEFT), bay)
	car.reset_at(pose.translated_local(Vector3.LEFT * 1.035))
	await _ticks()
	await _stop(car)


func _plan() -> void:
	var plan := Session.Document.new()
	var base := Transform3D(Basis(Vector3.UP, 1.08), Vector3(12, 0, -23))
	plan.layout.add_piece("avenue_straight_32", base)
	plan.objects.append({"id": "mesa_suntrail", "pose": base * Transform3D(Basis.looking_at(Vector3.LEFT),
			Vector3(13, .02, -4.36))})
	if not _start(plan, false):
		return
	var car := game.district.find_car("mesa_suntrail") as Car
	await _ticks()
	await _stop(car)
	await _gap(car)
	game.free()


func _gap(car: Car) -> void:
	# A platform in reach is not a continuous pavement. Leave a gap
	# directly below the original anchor, clear of the street below.
	car.reset_at(car.global_transform.translated(Vector3.UP * 5.))
	var door := car.access_points()[0]
	var outside := door + Vector3.RIGHT * .45
	var platform := _barrier(car, outside, Vector3(.56, .06, 1.))
	await _ticks(2)
	var access := game.player._access
	_check(access._landing(car, outside, false).is_finite() and not access.exit_point(car, 0).is_finite(),
			"A missing landing is not a kerb")
	platform.queue_free()


func _stop(car: Car) -> void:
	var door := car.access_points()[0]
	var player := game.player
	var access := player._access
	var expected := car.to_global(door)
	var landing := access.exit_point(car, 0)
	print("MESA_KERB ", " anchor=", expected, " landing=", landing)
	if not _check(not access._landing(car, door, false).is_finite(), "At least one foot would be on a bevel") \
			or not _check(landing.is_finite() and landing.distance_to(expected) < .53
			and car.to_local(landing).x > door.x + .3, "A single step onto the same pavement"):
		return
	if not player.first_person:
		player.toggle_view()
	player.spawn_at(landing + Vector3.UP * .03, car.to_global(Vector3(0, 1.1, door.z)))
	await _ticks()
	if not _check(player.is_on_floor() and player.hint().contains("Suntrail"), "Enter from the pavement"):
		return
	_tap(KEY_F)
	await _ticks(84)
	if not _check(player.vehicle == car and car._rig.door.amount == 0., "F enters and shuts the door"):
		return
	for at: Vector3 in [Vector3(2.45, .35, door.z), Vector3(1.95, 1.12, door.z - .64),
			Vector3(3.28, 1.0, door.z)]:
		var rail := _barrier(car, at)
		await _ticks(3)
		_tap(KEY_F)
		await _ticks(6)
		_check(player.vehicle == car and car._rig.door.amount == 0. and not access.exit_point(car, 0).is_finite(),
				"No exit past an obstacle at %s" % at)
		rail.queue_free()
		await _ticks(3)
	_tap(KEY_F)
	await _ticks(84)
	if not _check(not player.vehicle and player.is_on_floor() and car._rig.door.amount == 1.
			and not car._rig._ramp.disabled, "F exits, opens the door and deploys the steps"):
		return
	_check(player.global_position.distance_to(landing) < .12 and player.hint().contains("Suntrail"),
			"Land on the pavement and allow re-entry")
	var aisle := car.to_global(Vector3(.48, .72, door.z))
	var direction := aisle - player.global_position
	player.camera.heading = atan2(-direction.x, -direction.z)
	_down(KEY_W, true)
	for tick in 154:
		await physics_frame
		if (aisle - player.global_position).slide(Vector3.UP).length() < .08:
			break
	_down(KEY_W, false)
	await _ticks()
	_check(player.global_position.distance_to(aisle) < .13 and player.is_on_floor(),
			"Walk up the actual steps and into the aisle")


func _barrier(car: Car, local: Vector3, size := Vector3(.045, .18, .24)) -> StaticBody3D:
	var obstacle := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	obstacle.add_child(collider)
	game.add_child(obstacle)
	obstacle.global_transform = car.global_transform.translated_local(local)
	return obstacle
