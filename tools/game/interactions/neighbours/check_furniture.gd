extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Furniture := preload("res://scripts/game/interactions/neighbours/furniture.gd")
const Cast := Furniture.StreetAction.Cast
const UP := Vector3.UP
var game: Session
var furniture: Furniture
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _run() -> void:
	await _custom()
	await _marea()
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("FURNITURE_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _start(doc: Session.Document) -> bool:
	game = Session.new()
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	var ok := game.start(doc, false) == OK
	_check(ok, "Load district")
	if not ok:
		game.free()
		return false
	furniture = null
	for provider in game.interactions._providers:
		if provider is Furniture:
			furniture = provider
	_check(furniture != null, "Register real street furniture")
	if not furniture:
		game.free()
	return furniture != null


func _ticks(frames: int) -> void:
	for i in frames:
		await physics_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		root.push_input(key, true)


func _joint(index: int, rest: Vector3) -> Vector3:
	var avatar := game.player._avatar
	var poses := avatar._rig._poses
	var q := poses.get_pixel(index * 2, 0)
	var offset := poses.get_pixel(index * 2 + 1, 0)
	return avatar.to_global(Quaternion(q.r, q.g, q.b, q.a) * rest + Vector3(offset.r, offset.g, offset.b))


func _visit(item: Dictionary, back := false) -> void:
	var feet: Vector3 = item.approach + item.front * .50
	if back:
		feet -= item.front * 2.45
	game.player.spawn_at(feet + UP * .025, item.point)
	await _ticks(10)


func _sit(item: Dictionary) -> bool:
	var player := game.player
	await _visit(item)
	_check(game.interactions.current.get("id") == item.id, "See the front of %s" % item.id)
	_key(KEY_E)
	await _ticks(100)
	var action := player.street_action
	_check(action and action.weight == 1.0, "Sit all the way down on %s" % item.id)
	if not action:
		return false
	var pelvis := _joint(0, Cast.HIP_REST)
	_check(pelvis.distance_to(item.seat + UP * .078) < .03, "Seat supports the hips on %s" % item.id)
	_check(player.can_interact() and not player._capsule.disabled and player.is_on_floor(),
			"Keep a real standing area on the pavement")
	for i in 2:
		var foot := _joint(9 + i * 3, Vector3((i * 2 - 1) * .09, .105, .018))
		_check(absf(foot.y - player.global_position.y - .105) < .04, "Keep foot %d planted" % i)
	_check(game.interactions.current.get("quick") == "stand", "Offer standing even when looking away")
	return true


func _rise(key: Key) -> void:
	var origin := game.player.global_position
	_key(key)
	await _ticks(40)
	_check(not paused and not game.player.street_action and game.player.can_interact(),
			"Restore ordinary ground controls using %s" % OS.get_keycode_string(key))
	_check(game.player.global_position.distance_to(origin) < .06, "Stand up without teleporting")


func _water(repeat: bool) -> void:
	var points := game.interactions.targets("Питьевой фонтанчик")
	_check(not points.is_empty(), "Paseo has a drinking point")
	if points.is_empty():
		return
	var point := points[0]
	var player := game.player
	await _visit(point, true)
	_check(game.interactions.current.get("id") != point.id, "The service hatch is not a spout")
	await _visit(point)
	_check(game.interactions.current.get("id") == point.id, "Find the drinking basin")
	_key(KEY_E)
	await _ticks(70)
	var action := player.street_action
	_check(action and action.weight == 1 and is_instance_valid(action._jet), "Lean and turn on the water")
	if not action:
		return
	var mouth := _joint(2, Cast.HEAD_REST + Vector3(0, .04, -.11))
	_check(mouth.distance_to(point.owner.to_global(Furniture.StreetAction.SIP)) < .045,
			"The lips reach the arc from the live nozzle")
	_check(player.sprint_bonus_left <= 0, "No bonus before the first sip")
	if repeat:
		_key(KEY_E)
		await _ticks(35)
		_check(not player.street_action and not action.drunk and player.sprint_bonus_left == 0,
				"Cancelling does not grant a bonus")
		_check(not is_instance_valid(action._jet), "Cancel the emitter with the action")
		_key(KEY_E)
	await _ticks(155)
	_check(not player.street_action and player.sprint_bonus_left > 11. and player.sprint_bonus_left <= 15.,
			"A real sip gives a brief sprint bonus and releases the player")
	_check(not point.owner.has_node("Bubbler"), "Water turns off after use")
	if repeat:
		player.sprint_bonus_left = 40.
		_key(KEY_E)
		await _ticks(158)
		_check(not player.street_action and player.sprint_bonus_left > 37 and player.sprint_bonus_left < 38,
				"Never shorten or stack a longer purchased bonus")


func _custom() -> void:
	var doc := Session.Document.new()
	doc.add_object("palisade_bench", Vector3(-4, 0, 10), 53.)
	doc.set_object_scale(0, 1.1)
	doc.add_object("tide_court_bench", Vector3(3, 0, 8), -61.)
	doc.add_object("palisade_bench", Vector3(-1, 6, 4))
	doc.add_object("palisade_bench", Vector3(16, 0, 6))
	doc.set_object_scale(3, 2.)
	doc.add_object("paseo_refill", Vector3(-15, 0, 13), -33.)
	doc.set_object_scale(4, .94)
	doc.add_road("street_taxi_bay", Vector3(20, 0, 21), 17.)
	# A scaled display car uses the session's F transfer beside the first bench.
	var frame: Transform3D = doc.objects[0].pose
	var display := doc.add_object("juniper", frame * Vector3(2.8, 0, 0), 53.)
	doc.set_object_scale(display, 1.5)
	if not _start(doc):
		return
	var seats := game.interactions.targets("Скамья")
	_check(seats.size() == 9, "Direct seats, both sides of the crescent and taxi bay, without the giant model")
	if seats.is_empty():
		game.free()
		return
	var bench := seats[0]
	await _visit(bench, true)
	_check(game.interactions.current.get("id") != bench.id, "Cannot sit through a backrest")
	await _visit(bench)
	_check(not furniture._placement(bench).is_empty(), "A rotated and scaled bench has a clear approach")
	var obstacle := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.15, 2., .15)
	obstacle.add_child(shape)
	obstacle.position = bench.approach + UP
	game.district.add_child(obstacle)
	await _ticks(2)
	_check(furniture._placement(bench).is_empty(), "Check the full player capsule against an occupied approach")
	obstacle.free()
	if await _sit(bench):
		game.pause_game()
		var pelvis := _joint(0, Cast.HIP_REST)
		await _ticks(6)
		_check(paused and _joint(0, Cast.HIP_REST).is_equal_approx(pelvis), "Pause preserves the seated pose")
		game.resume()
		_key(KEY_V)
		await _ticks(2)
		var eye := game.player.camera.global_position
		_check(game.player.first_person and eye.y - pelvis.y > .53 and eye.y - pelvis.y < .86,
				"First-person eyes follow the seated head")
		_check((-game.player.camera.global_basis.z).dot(bench.front) > .96,
				"First-person view starts facing out from the backrest")
		await _rise(KEY_E)
		_key(KEY_V)
	if await _sit(bench):
		await _rise(KEY_W)
	if await _sit(bench):
		_check(game.district.transfer_at(game.player.global_position) == "juniper" and game._hint().is_empty(),
				"The first F belongs to the occupied bench")
		await _rise(KEY_F)
		_key(KEY_SPACE)
		await _ticks(6)
		_key(KEY_F)
		await _ticks(2)
		_check(not game.player.is_on_floor() and not game.player.vehicle and game._hint().is_empty(),
				"No transfer in midair")
		await _ticks(38)
		game.player.receive_traffic_impulse(bench.front * 4.1)
		_key(KEY_F)
		await _ticks(2)
		_check(game.player._reaction.locked and not game.player.vehicle and game._hint().is_empty(),
				"No transfer during a fall")
		await _ticks(110)
		_key(KEY_F)
		await _ticks(4)
		_check(game.player.vehicle and game.player.vehicle.get_meta(&"model_id") == "juniper",
				"F transfers to the car after standing up")
		game.return_home()
	if await _sit(bench):
		game.player.receive_traffic_impulse(Vector3.RIGHT * .85)
		_check(not game.player.street_action and game.player._reaction.active, "A collision interrupts the pose")
	for item in seats:
		if item.model == "tide_court_bench" and item.id.contains(".0."):
			if await _sit(item):
				await _rise(KEY_F)
		elif item.id.begins_with("bench.road."):
			if await _sit(item):
				var car := game.district.find_car("sunline_taxi")
				_check(game.player.board(car) and not game.player.street_action and not game.player._avatar.street_pose,
						"A transport transfer releases the seat")
				game.return_home()
				await _ticks(5)
				_check(game.player.can_interact(), "Returning from the vehicle restores walking")
		elif item.seat.y > 4.0:
			await _visit(item)
			_check(furniture._placement(item).is_empty(), "A floating seat cannot borrow the lower deck")
	await _water(true)
	game.free()


func _marea() -> void:
	if not _start(null):
		return
	var seats := game.interactions.targets("Скамья")
	_check(not seats.is_empty(), "Marea has places to rest")
	if not seats.is_empty() and await _sit(seats[0]):
		await _rise(KEY_SPACE)
	var park := seats.find_custom(func(t): return t.model == "tide_court_bench" and t.id.contains(".0."))
	_check(park >= 0, "Find the crescent in the park")
	if park >= 0 and await _sit(seats[park]):
		game.return_home()
		await _ticks(8)
		_check(not game.player.street_action and game.player.can_interact(), "Home clears the old seat")
	await _water(false)
	game.free()
