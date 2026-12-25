extends SceneTree

const Player := preload("res://scripts/game/player/player.gd")
const Car := preload("res://scripts/game/cars/car.gd")
const SuntrailRoute := preload("res://tools/game/cars/suntrail_route.gd")

var _player := Player.new()
var _stage := Node3D.new()
var _errors := PackedStringArray()
var _report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_box(Vector3(0, 0.095, -5), Vector3(6, 0.19, 6))
	_box(Vector3(0, 1.5, -6.5), Vector3(6, 3, 0.3))
	_stage.add_child(_player)
	await _walk()
	await _locomotion()
	await _camera()
	await _car()
	await _motorhome()
	_stage.free()
	if AudioServer.get_driver_name() == "Dummy":
		# The dummy mixer drops stopped footstep references in real time
		# even when --fixed-fps has already simulated the entire walk.
		for block in 8:
			OS.delay_msec(12)
			await process_frame
	_report.passed = _errors.is_empty()
	for problem in _errors:
		push_error(problem)
	print("GAME_PLAYER_CHECK ", JSON.stringify(_report))
	quit(0 if _errors.is_empty() else 1)


func _walk() -> void:
	_spawn(Vector3.ZERO)
	await _ticks(5)
	var capsule := _player._capsule.shape as CapsuleShape3D
	_expect(is_equal_approx(capsule.height, 1.8) and is_equal_approx(capsule.radius, 0.36), "Wrong capsule dimensions")
	_expect(_player.is_on_floor() and _player.camera.current, "Expected floor and current camera")
	for cut in [9, 10, 8]:
		_tap(KEY_C)
		await _ticks(2)
		for style in [8, 9, 10]:
			var outfit := _player._avatar.get_node("Look%d" % style) as MultiMeshInstance3D
			_expect(outfit.multimesh.visible_instance_count == int(style == cut), "Only the selected outfit is drawn")
	var thigh := _player._avatar._rig._poses.get_pixel(14, 0)
	_key(KEY_W, true)
	await _ticks(30)
	_report.walk_mps = -_player.velocity.z
	_expect(absf(_report.walk_mps - Player.WALK) < 0.05, "W should walk forward")
	_expect(thigh != _player._avatar._rig._poses.get_pixel(14, 0), "Walking should move the thigh")
	_key(KEY_SHIFT, true)
	await _ticks(32)
	_report.run_mps = -_player.velocity.z
	_expect(absf(_report.run_mps - Player.RUN) < 0.05, "Shift should accelerate to a run")
	_expect(_player.position.y > 0.18 and _player.position.z < -2.35, "The runner stalled at a curb")
	await _ticks(42)
	_expect(_player.position.z > -6.02 and _player.position.z < -5.9, "Did not stop at the wall")
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	_spawn(Vector3(0, 0, -1.1))
	_key(KEY_W, true)
	await _ticks(45)
	_key(KEY_W, false)
	_expect(_player.position.y > 0.18 and _player.position.z < -2.35, "The walker stalled at a curb")
	_spawn(Vector3(8, 0, 0))
	await _ticks(5)
	_tap(KEY_SPACE)
	var peak := 0.0
	var tuck := 0.0
	var at_landing := 0.0
	var lowest := INF
	for tick in 50:
		await physics_frame
		peak = maxf(peak, _player.position.y)
		if _player.position.y > .70:
			tuck = maxf(tuck, _joint_point(9, Vector3(-.09,.105,.018)).y)
		if peak > .7 and _player.is_on_floor():
			var pelvis := _joint_point(0, Player.Avatar.Cast.HIP_REST)
			if at_landing == 0.0:
				at_landing = pelvis.y
				var ankle := _joint_point(9, Vector3(-.09,.105,.018))
				_expect(absf(ankle.y - .105) < .008, "Knees tucked again on touchdown")
			lowest = minf(lowest, pelvis.y)
	_report.jump_m = peak
	_expect(peak > 0.68 and peak < 1.2 and _player.is_on_floor(), "Jump or landing failed")
	_report.landing_compression_m = at_landing - lowest
	_expect(tuck > .19 and at_landing - lowest > .035, "Expected knee tuck and progressive landing")
	var saved := _player.position
	_player.enabled = false
	_key(KEY_W, true)
	_tap(KEY_V)
	_tap(KEY_SPACE)
	await _ticks(9)
	_expect(saved == _player.position and not _player.first_person, "Disabled player received input")
	_player.enabled = true
	_player.camera.turn(Vector2(PI * 0.5 / Player.View.SENSITIVITY, 0), false, false)
	await _ticks(24)
	_key(KEY_W, false)
	_expect(_player.position.x > saved.x + 0.5 and _player.is_on_floor(), "W should follow camera yaw")


func _joint_point(id: int, rest: Vector3) -> Vector3:
	var pose := _player._avatar._rig._poses
	var q := pose.get_pixel(2 * id, 0)
	var p := pose.get_pixel(2 * id + 1, 0)
	return Quaternion(q.r, q.g, q.b, q.a) * rest + Vector3(p.r, p.g, p.b)


func _locomotion() -> void:
	# Measure the loaded point on the sole, not the ankle. During a roll
	# the heel or toe should stay planted while the ankle moves above it.
	_spawn(Vector3(14, 0, 15))
	await _ticks(5)
	var avatar := _player._avatar
	var rest := Vector3(-.09, .105, .018)
	var idle := _joint_point(9, rest)
	var left := _joint_point(4, Vector3(-.286, .880, -.025))
	var right := _joint_point(6, Vector3(.286, .880, -.025))
	_expect(Vector2(left.y, left.z).distance_to(Vector2(right.y, right.z)) > .035,
			"Idle wrists should rest at different heights and depths")
	_expect(left.z < _joint_point(4, Vector3(-.254, 1.123, .010)).z - .046
			and right.z < _joint_point(6, Vector3(.254, 1.123, .010)).z - .046,
			"Idle forearms should bend forward")
	await _ticks(45)
	_expect(idle.distance_to(_joint_point(9, rest)) < .001, "Idle weight shift moved a planted foot")
	_key(KEY_W, true)
	for run: bool in [false, true]:
		_key(KEY_SHIFT, run)
		await _ticks(27)
		var stance := Player.Avatar.RUN_STANCE if run else Player.Avatar.Crowd.STANCE
		var stride := Player.Avatar.RUN_STRIDE if run else Player.Avatar.Crowd.STRIDE
		var du := .0001
		for u in [0., 1.-du]:
			var a := Player.Avatar._swing_path(u, stride, stance, float(run))
			var b := Player.Avatar._swing_path(u+du, stride, stance, float(run))
			var tangent := (b-a) / (du*(1.-stance))
			_expect(tangent.distance_to(Vector2(stride, 0.)) < .012,
					"Swing must meet the sole's ground velocity at both ends")
		var last := Vector3.ZERO
		var prev := 2
		var slip := 0.0
		var height_error := 0.0
		var support := 0.0
		var samples := 0
		for tick in 75:
			await physics_frame
			var phase := avatar._phase
			support -= _joint_point(0, Player.Avatar.Cast.HIP_REST).x * sin(phase)
			if phase / TAU > stance:
				prev = 2
				continue
			var pitch := _joint_point(9, rest + Vector3.UP).z - _joint_point(9, rest).z
			var pivot := int(signf(pitch)) if absf(pitch) > .0001 else 0
			var z := .108 if pivot > 0 else (-.152 if pivot < 0 else .018)
			var point := avatar.to_global(_joint_point(9, Vector3(rest.x, .005, z)))
			height_error = maxf(height_error, absf(point.y - .005))
			if pivot == prev:
				slip = maxf(slip, point.distance_to(last))
				samples += 1
			last = point
			prev = pivot
		_report["run_foot" if run else "walk_foot"] = {
			"slip_mm": snappedf(slip * 1000, .001), "height_error_mm": snappedf(height_error * 1000, .001),
			"support_shift_mm": snappedf(support * 1000 / 75, .01),
		}
		_expect(samples > 6 and slip < .004 and height_error < .004, "Stance foot slipped or floated")
		_expect(support / 75 > .003, "Pelvis did not transfer weight towards the loaded leg")
	_key(KEY_SHIFT, false)
	_key(KEY_W, false)


func _camera() -> void:
	_spawn(Vector3(10, 0, 0))
	await _ticks(6)
	var wall := _box(Vector3(10, 1.5, 1.5), Vector3(4, 3, 0.2))
	await _ticks(4)
	_report.boom_z = _player.camera.global_position.z
	_expect(_report.boom_z > 0.5 and _report.boom_z < 1.3, "Camera should retract at the wall")
	wall.queue_free()
	await _ticks(30)
	_expect(_player.camera.global_position.z > 3.2, "Camera did not extend past cleared wall")
	_tap(KEY_V)
	await _ticks(3)
	var eye := _player.global_position + Vector3.UP * 1.65
	_expect(_player.first_person and _player.camera.global_position.is_equal_approx(eye), "Eye height")
	_expect(_player._avatar._shadow_only, "Head must not clip into first person")
	_tap(KEY_V)
	await _ticks(3)
	_expect(not _player.first_person and not _player._avatar._shadow_only, "Missing third person body")


func _car() -> void:
	var car := Car.new()
	car.configure("juniper")
	car.set_meta(&"title", "Juniper LX")
	car.add_to_group(&"game_transport")
	_stage.add_child(car)
	car.reset_at(Transform3D(Basis.IDENTITY, Vector3(20, 0, 0)))
	await _ticks(5)
	_expect(not _player.try_enter(), "A distant car should not be accessible")
	var left := car.to_global(car.access_points()[0])
	var right := car.to_global(car.access_points()[1])
	_spawn(left + Vector3.LEFT)
	var fence := _box(left + Vector3(-0.5, 1.5, 0), Vector3(0.1, 3, 3))
	await _ticks(6)
	_expect(not _player.try_enter(), "Entry through a fence")
	fence.queue_free()
	await _ticks(4)
	_expect(_player.hint().contains("Juniper"), "Missing entry hint")
	_tap(KEY_F)
	await _ticks(24)
	_expect(_player.vehicle == car and car._occupied, "F should board the car")
	_expect(_player._capsule.disabled and not _player._avatar.visible, "Walker active in car")
	_tap(KEY_C)
	_expect(_player._avatar._outfit == 0, "No wardrobe changes while driving")
	_tap(KEY_V)
	await _ticks(3)
	var eye := car.to_global(car.camera_info().eye)
	_expect(_player.first_person and _player.camera.global_position.distance_to(eye) < 0.02, "Cabin eye")
	_tap(KEY_V)
	await _ticks(3)
	_expect(_player.camera.global_position.z > car.position.z + 4.0, "Car camera collided with own hull")
	var one := _box(left + Vector3.UP * 1.25, Vector3(0.5, 2.5, 1))
	var two := _box(right + Vector3.UP * 1.25, Vector3(0.5, 2.5, 1))
	await _ticks(4)
	_expect(not _player.try_exit() and _player.vehicle == car, "Must stay inside if exits are blocked")
	two.queue_free()
	await _ticks(4)
	_tap(KEY_F)
	await _ticks(5)
	_expect(_player.vehicle == null and _player.position.distance_to(right) < 0.08, "Use other door")
	_expect(not _player._capsule.disabled and _player.is_on_floor(), "Missing support after exit")
	one.queue_free()
	await _ticks(3)
	_expect(_player.try_enter(), "Re-entry from the passenger side")
	await _ticks(12)
	_expect(_player.try_exit() and _player.position.distance_to(right) < 0.08, "Remember the entry door")
	_expect(_player.hint().contains("Juniper"), "Can board again after exiting")
	_expect(_player.board(car), "Direct boarding failed")
	_key(KEY_W, true)
	await _ticks(64)
	_report.car_kmh = car.speed_kmh()
	_expect(car.speed_kmh() > 5.0 and not _player.try_exit(), "Allow driving, block exit at speed")
	_key(KEY_W, false)
	car.reset_at(Transform3D(Basis.IDENTITY, Vector3(20, 8, 0)))
	await _ticks(2)
	_expect(not _player.try_exit(), "Airborne exit")
	_spawn(Vector3(14, 0, 0))
	await _ticks(5)
	_expect(not car._occupied and _player.vehicle == null and _player.is_on_floor(), "Respawn on foot")


func _spawn(at: Vector3) -> void:
	_player.spawn_at(at + Vector3.UP * 0.015, at + Vector3.FORWARD * 4.0 + Vector3.UP * 1.65)


func _motorhome() -> void:
	var car := Car.new()
	car.configure("mesa_suntrail")
	car.set_meta(&"title", "Mesa Suntrail 27")
	car.add_to_group(&"game_transport")
	car.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(33.0)), Vector3(0, .012, 18))
	_stage.add_child(car)
	# A raised sidewalk at the initial stop, then flat road at the second one.
	var curb := _box(car.to_global(Vector3(3.2, .058, -1.25)), Vector3(2.7, .14, 5))
	curb.basis = car.basis
	_spawn(car.to_global(Vector3(3.38, .14, -1.6)))
	var route := SuntrailRoute.new()
	await route.run(_player, car)
	_report.suntrail = route.report
	for failure in route.errors:
		_errors.append("Suntrail " + failure)
	_expect(_player.try_enter(), "Board the relocated Suntrail")
	var landing := car.to_global(car.access_points()[0])
	var obstacle := _box(landing + Vector3.UP, Vector3(.65, 2, .65))
	await _ticks(10)
	_expect(not _player.try_exit() and _player.vehicle == car, "Blocked Suntrail exit")
	obstacle.queue_free()
	await _ticks(4)
	_expect(_player.try_exit() and _player.position.distance_to(landing) < .1, "Free Suntrail exit")


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	var collision := CollisionShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = center
	body.add_child(collision)
	_stage.add_child(body)
	return body


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message + " at " + str(_player.position))
