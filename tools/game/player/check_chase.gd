extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/player/check_chase.gd
const Car := preload("res://scripts/game/cars/car.gd")
const View := preload("res://scripts/game/player/view.gd")
const DT := 1.0 / 60.0
var _driver := CharacterBody3D.new()
var _car := Car.new()
var _chase := View.new()
var _seat := View.new()
var _checks := 0
var _errors: Array[String] = []
var _report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(1200, 1, 1200))
	# Both axles cross the up and down edges of the same 8 cm road join.
	_box(Vector3(0, 0.04, -140), Vector3(16, 0.08, 24))
	_car.configure("juniper")
	root.add_child(_car)
	root.add_child(_driver)
	_driver.add_child(_chase)
	_driver.add_child(_seat)
	_car.set_driver(true)
	_reset(Transform3D.IDENTITY)
	await _step(60)
	await _parking()
	await _straight()
	await _corner()
	await _look()
	await _lane_change()
	await _inertia()
	await _impact()
	_car.set_driver(false)
	_car.free()
	_driver.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	_report.checks = _checks
	_report.errors = _errors
	print("CAR_CAMERA_CHECK ", JSON.stringify(_report))
	quit(0 if _errors.is_empty() else 1)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(label)
		push_error(label)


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


func _reset(pose: Transform3D) -> void:
	_car.reset_at(pose)
	_chase.take_seat(_car, false)
	_seat.take_seat(_car, true)


func _step(count: int, throttle := 0.0, steer := 0.0, brake := false) -> void:
	for i in count:
		_car.drive({"throttle": throttle, "steer": steer, "brake": brake}, DT)
		await physics_frame
		_chase.ride(_car, false, DT)
		_seat.ride(_car, true, DT)


func _yaw(frame: Basis) -> float:
	return atan2(frame.z.x, frame.z.z)


func _parking() -> void:
	var at_rest := _chase.global_transform
	await _step(30)
	_check(at_rest.origin.distance_to(_chase.global_position) < 0.002, "no parked camera sway")
	var wall := _box(Vector3(0, 2, 4.7), Vector3(12, 4, 0.2))
	await _step(2)
	var close := _chase.global_position.z
	_check(close > 2.8 and close < 4.5, "avoid rear wall")
	wall.free()
	await _step(1)
	_check(_chase.global_position.z > close and _chase.global_position.z < close + 0.6,
		"ease back after wall")
	await _step(40)
	_check(at_rest.origin.distance_to(_chase.global_position) < 0.03, "recover normal distance")
	await _step(106, -1.0)
	_check(_car.linear_velocity.z > 3.5 and _chase.global_basis.z.z > 0.9 and _seat.global_basis.z.z > 0.9,
		"reversing must not flip either view")
	await _step(30, -0.25, 0.5)
	var error := absf(angle_difference(_yaw(_car.global_basis), _yaw(_chase.global_basis)))
	_report.reverse_error_deg = rad_to_deg(error)
	_check(error < 0.09, "parking follows the body closely")
	_reset(Transform3D.IDENTITY)
	await _step(30)


func _head_motion() -> Vector3:
	var eye := _car.to_global(_car.camera_info().eye)
	return _car.global_basis.transposed() * (_seat.global_position - eye)


func _inertia() -> void:
	_reset(Transform3D.IDENTITY)
	await _step(30)
	var rest := _chase.global_position.z - _car.position.z
	await _step(12, 1.0)
	# Repeating a partial frame must not advance any of the camera springs.
	for camera in [_seat, _chase]:
		camera.present_car(_car, _car.global_transform, camera == _seat, DT * .65)
		var pose: Transform3D = camera.global_transform
		for i in 4:
			camera.present_car(_car, _car.global_transform, camera == _seat, DT * .65)
		_check(pose.is_equal_approx(camera.global_transform), "Fractional frames don't integrate camera load")
	await _step(68, 1.0)
	var pull := _head_motion().z
	var chase_pull := _chase.global_position.z - _car.position.z - rest
	await _step(24, -1.0)
	var brake := _head_motion().z
	var chase_brake := _chase.global_position.z - _car.position.z - rest
	_report.head_surge_mm = [pull * 1000, brake * 1000]
	_report.chase_surge_m = [chase_pull, chase_brake]
	_check(pull > .005 and pull < .021 and brake < -.006 and brake > -.023,
			"Cabin settles back on pull and forward on braking")
	_check(chase_pull > .08 and chase_pull < .32 and chase_brake < -.08 and chase_brake > -.36,
			"Chase distance responds to actual acceleration")
	var wall := _box(_chase.global_position + Vector3.FORWARD, Vector3(15, 5, .2))
	await _step(2, 1.0)
	_check(_chase.global_position.z < wall.global_position.z - .1, "The loaded camera still sweeps the rear wall")
	wall.free()
	_reset(Transform3D.IDENTITY)
	_check(_head_motion().length() < .001 and absf(_chase.global_position.z - rest) < .001,
			"Reset releases camera load immediately")


func _impact() -> void:
	var barrier := _box(Vector3(0, 2, -16), Vector3(15, 5, .3))
	await _step(30)
	_car.linear_velocity = Vector3.FORWARD * 27.8
	_seat.take_seat(_car, true)
	_chase.take_seat(_car, false)
	var loss := 0.0
	var head := 0.0
	var surge := 0.0
	var roll := 0.0
	for i in 150:
		var speed := _car.speed_kmh()
		var before := _head_motion()
		await _step(1)
		loss = maxf(loss, speed - _car.speed_kmh())
		head = maxf(head, _head_motion().length())
		surge = maxf(surge, absf(_head_motion().z - before.z))
		roll = maxf(roll, absf(_chase.global_basis.x.y))
	_report.impact_speed_loss_kmh = loss
	_report.impact_eye_mm = head * 1000
	_report.impact_step_mm = surge * 1000
	_check(loss > 60 and head < .031 and surge < .006, "A hard stop cannot throw the driver out of the seat")
	_check(roll < .0001 and _head_motion().length() < .001, "Level horizon and no residual shift after impact")
	barrier.free()


func _straight() -> void:
	var peak_height := 0.0
	var chase_step := 0.0
	var seat_pitch := 0.0
	var seat_delta := 0.0
	var fov_step := 0.0
	for tick in 650:
		var before := _chase.global_position
		var cabin := _seat.global_basis
		var fov := _chase.fov
		await _step(1, 1.0)
		fov_step = maxf(fov_step, absf(_chase.fov - fov))
		if _car.position.z < -118:
			peak_height = maxf(peak_height, _car.position.y)
			chase_step = maxf(chase_step, absf(_chase.global_position.y - before.y))
			seat_pitch = maxf(seat_pitch, cabin.z.angle_to(_seat.global_basis.z))
			var eye := _car.to_global(_car.camera_info().eye)
			seat_delta = maxf(seat_delta, eye.distance_to(_seat.global_position))
		if _car.position.z < -168:
			break
	_report.kmh = _car.speed_kmh()
	_report.joint_peak_m = peak_height
	_report.chase_step_mm = chase_step * 1000.0
	_report.cabin_step_deg = rad_to_deg(seat_pitch)
	_report.head_travel_mm = seat_delta * 1000.0
	_report.fov = [_chase.fov, _seat.fov]
	_report.fov_step_deg = fov_step
	_check(peak_height > 0.06 and _report.kmh > 100, "cross elevated joint at speed")
	_check(chase_step < 0.0055 and seat_pitch < 0.0022, "damp heave and pitch")
	_check(seat_delta < 0.032, "eye stays inside seat")
	_check(_chase.fov > 65.0 and _chase.fov <= 70.0 and _seat.fov > 71.0
		and _seat.fov <= 75.0 and fov_step < 0.12, "progressive lens response")


func _corner() -> void:
	await _step(75, 0.5, 1.0)
	var lead := angle_difference(_yaw(_chase.global_basis), _yaw(_car.global_basis))
	_report.turn_lead_deg = rad_to_deg(lead)
	_report.head_sway_mm = _head_motion().x * 1000
	_check(_report.head_sway_mm < -4 and _report.head_sway_mm > -23, "Head moves outwards in a sustained right turn")
	_check(_car.angular_velocity.y < -0.10 and lead > 0.0 and lead < 0.14, "look into a fast turn")
	var slip := 0.0
	var track_error := 0.0
	var step := 0.0
	var offset := 0.0
	for tick in 190:
		var before := _chase.global_basis
		await _step(1, 0.45, 1.0 if tick < 35 else (-0.75 if tick < 53 else 0.0), tick < 35)
		var velocity := _car.linear_velocity
		var track := atan2(-velocity.x, -velocity.z)
		var drift := absf(angle_difference(_yaw(_car.global_basis), track))
		if drift > slip:
			slip = drift
			track_error = absf(angle_difference(_yaw(_chase.global_basis), track))
		step = maxf(step, _chase.global_basis.z.angle_to(before.z))
		var target := _chase.to_local(_car.to_global(_car.camera_info().target))
		offset = maxf(offset, absf(atan2(target.x, -target.z)))
	_report.drift_deg = rad_to_deg(slip)
	_report.track_error_deg = rad_to_deg(track_error)
	_report.yaw_step_deg = rad_to_deg(step)
	_report.framing_deg = rad_to_deg(offset)
	_check(slip > 0.13 and track_error < slip * 0.8, "follow the path through a slide")
	_check(step < 0.045 and offset < 0.065, "keep the body in frame during countersteer")


func _look() -> void:
	_chase.turn(Vector2(1160, 80), true, false)
	_seat.turn(Vector2(-580, 20), true, true)
	await _step(45, 0.4)
	_check(_chase.global_basis.z.dot(_car.global_basis.z) < 0.0 and
		_seat.global_basis.z.dot(_car.global_basis.z) < 0.5, "hold free look")
	var peak := 0.0
	for tick in 240:
		var before := _chase.global_basis
		await _step(1, 0.4)
		peak = maxf(peak, before.z.angle_to(_chase.global_basis.z))
	_report.recenter_step_deg = rad_to_deg(peak)
	_check(peak < 0.05 and _chase.global_basis.z.dot(_car.global_basis.z) > 0.89
		and _seat.global_basis.z.dot(_car.global_basis.z) > 0.99, "smooth look return")
	_chase.turn(Vector2(270, 100), true, false)
	_reset(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(22, 0, 30)))
	var eye := _car.to_global(_car.camera_info().eye)
	_check(_chase.global_basis.z.x > 0.89 and is_equal_approx(_chase.fov, 62.0) and
		_seat.global_position.distance_to(eye) < 0.001 and is_equal_approx(_seat.fov, 70.0),
		"reset discards previous speed, position and look")


func _lane_change() -> void:
	# Match the 100 km/h lane change in the fleet regression.
	_reset(Transform3D.IDENTITY)
	_car.linear_velocity = Vector3.FORWARD * (100.0 / 3.6)
	var peak := 0.0
	var bias := 0.0
	for tick in 126:
		var steering := 1.0 if tick < 22 else (-1.0 if tick >= 44 and tick < 66 else 0.0)
		var previous := _chase.global_basis
		await _step(1, 0.0, steering)
		var yaw := _yaw(_chase.global_basis)
		peak = maxf(peak, absf(angle_difference(_yaw(previous), yaw)))
		bias = maxf(bias, absf(angle_difference(_yaw(_car.global_basis), yaw)))
	_report.lane_step_deg = rad_to_deg(peak)
	_report.lane_bias_deg = rad_to_deg(bias)
	_check(_car.position.x > 2.0 and peak < 0.0105 and bias < 0.10, "track lane change")
	_check(absf(angle_difference(_yaw(_car.global_basis), _yaw(_chase.global_basis))) < 0.006,
		"settle after lane change")
