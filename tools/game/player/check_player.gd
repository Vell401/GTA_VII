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
	for tick in 50:
		await physics_frame
		peak = maxf(peak, _player.position.y)
	_report.jump_m = peak
	_expect(peak > 0.68 and peak < 1.2 and _player.is_on_floor(), "Jump or landing failed")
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
