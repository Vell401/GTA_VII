extends SceneTree

## godot --headless --path . --fixed-fps 165 --script res://tools/game/player/check_drive_presentation.gd
const Player := preload("res://scripts/game/player/player.gd")
const Car := Player.View.Car
const FinishAudio := preload("res://tools/game/finish_audio.gd")

class Observer extends Node:
	signal sampled

	func _process(_delta: float) -> void:
		sampled.emit()

var _driver := Player.new()
var _car := Car.new()
var _observer := Observer.new()
var _errors: Array[String] = []
var _between := Vector2i.ZERO
var _speed := 0.0
var _max_eye := 0.0
var _max_error := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	root.add_child(body)
	return body


static func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _check(condition: bool, message: String) -> void:
	if not condition and message not in _errors:
		_errors.append(message)
		push_error(message)


func _run() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(800, 1, 800))
	var wall := _box(Vector3(0, 2, 4.7), Vector3(12, 4, 0.2))
	_car.configure("juniper")
	root.add_child(_car)
	root.add_child(_driver)
	_observer.process_priority = 100
	root.add_child(_observer)
	_driver.board(_car)
	for i in 30:
		await _observer.sampled
	_check(_driver.camera.global_position.z < 4.5, "The camera boom respects the rear wall")
	wall.free()
	await _drive()
	_check(_speed > 80.0, "The car accelerated under keyboard input")
	_check(_between.x > 150 and _between.y > 150, "Run at 165 frames per second with 60 physics ticks")
	_check(_max_error < 0.0002, "Only the visual pose lies between the solved chassis states")
	_check(_max_eye < 0.032, "The camera remains inside the moving driver's seat")
	await _reset()
	_driver.free()
	_car.free()
	await FinishAudio.drain(self)
	print("DRIVE_PRESENTATION_CHECK ", JSON.stringify({"chase": _between.x, "cab": _between.y,
			"speed_kmh": _speed, "eye_m": _max_eye, "pose_error_m": _max_error, "errors": _errors}))
	quit(0 if _errors.is_empty() else 1)


func _drive() -> void:
	var body := _car._rig._body
	var wheel := _car._rig.wheels[0]
	var camera := _driver.camera
	var last_tick := Engine.get_physics_frames()
	var previous := _car.global_transform
	var model := body.global_transform
	var view := camera.global_transform
	var spin := wheel.basis
	_key(KEY_W, true)
	for frame in 1120:
		match frame:
			535: _driver.toggle_view()
			612: _key(KEY_D, true)
			703: _key(KEY_D, false)
			784: camera.turn(Vector2(82, 8), true, true)
			910: _key(KEY_SPACE, true)
			981: _key(KEY_SPACE, false)
		await _observer.sampled
		var tick := Engine.get_physics_frames()
		var speed := _car.speed_kmh()
		_speed = maxf(_speed, speed)
		if _driver.first_person:
			var seat: Vector3 = body.global_transform * Vector3(_car.camera_info().eye)
			_max_eye = maxf(_max_eye, seat.distance_to(camera.global_position))
		if tick == last_tick and speed > 20.0:
			_between[int(_driver.first_person)] += 1
			_check(_car.global_transform == previous, "The chassis changed between physics ticks")
			_check(body.global_transform != model and camera.global_transform != view, "Car or camera stalled")
			_check(wheel.basis != spin, "The rolling front wheel stalled")
			var solved := PhysicsServer3D.body_get_state(_car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D
			var pose := previous.interpolate_with(solved, Engine.get_physics_interpolation_fraction())
			_max_error = maxf(_max_error, pose.origin.distance_to(body.global_position))
		last_tick = tick
		previous = _car.global_transform
		model = body.global_transform
		view = camera.global_transform
		spin = wheel.basis
	_key(KEY_W, false)
	_check(_car._rig._moving.get_shader_parameter("cockpit") == true, "Hide the seated driver in first person")
	_check(body.get_surface_override_material(_car._rig._glass) != null, "Keep the cockpit windscreen")


func _reset() -> void:
	var pose := _car._rig._body.global_transform
	var camera := _driver.camera.global_transform
	paused = true
	for i in 6:
		await process_frame
	_check(pose == _car._rig._body.global_transform and camera == _driver.camera.global_transform, "Pause freezes the view")
	paused = false
	var spawn := Transform3D(Basis(Vector3.UP, 1.7), Vector3(-115, 0.02, 10))
	_car.reset_at(spawn)
	_driver.board(_car)
	_check(_car._rig._body.global_transform.is_equal_approx(spawn), "Discard the previous offset on a reset")
	_driver.spawn_at(Vector3.ZERO, Vector3.FORWARD)
	_check(_car._rig.visuals.transform == Transform3D.IDENTITY, "Dismount restores the parked car")
