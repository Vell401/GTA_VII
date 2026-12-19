extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_sport_steering.gd
const Car := preload("res://scripts/game/cars/car.gd")
const Camera := preload("res://scripts/game/player/view.gd")
const DT := 1.0 / 60.0
const POWER_CARS := [&"tamarack", &"redtail", &"corona"]
var stage := Node3D.new()
var cars: Array[Car] = []
var chase := Camera.new()
var seat := Camera.new()
var errors: Array[String] = []
var report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(stage)
	var road := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1100, 1, 500)
	collider.shape = box
	road.position.y = -.5
	road.add_child(collider)
	stage.add_child(road)
	for id in POWER_CARS + [&"juniper", &"mistral"]:
		var car := Car.new()
		car.name = id
		car.configure(id)
		stage.add_child(car)
		car.set_driver(true)
		cars.append(car)
		report[id] = {}
	var driver := CharacterBody3D.new()
	stage.add_child(driver)
	driver.add_child(chase)
	driver.add_child(seat)
	_reset(0)
	await _step(60)
	for kmh in [60, 90, 120]:
		await _lane(kmh)
		await _reverse_lock(kmh)
	for kmh in [40, 54, 90]:
		await _power(kmh, false)
		await _power(kmh, true)
	await _handbrake()
	await _broadside()
	await _airborne()
	stage.queue_free()
	await process_frame
	await preload("res://tools/game/finish_audio.gd").drain(self)
	report.errors = errors
	print("SPORT_STEERING_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)


func _lane(kmh: int) -> void:
	_reset(kmh)
	await _step(6, 0, 1)
	await _step(54)
	for i in cars.size():
		var car := cars[i]
		var offset := car.position.x - _lane_x(i)
		_expect(offset > .04 and offset < .28 and absf(car.angular_velocity.y) < .01,
				car, "short tap at %d" % kmh)
	_reset(kmh)
	await _step(22, 0, 1)
	await _step(22)
	await _step(22, 0, -1)
	await _step(60)
	for i in cars.size():
		var car := cars[i]
		var shift := car.position.x - _lane_x(i)
		report[car.name]["lane_%d_m" % kmh] = snappedf(shift, .01)
		_expect(shift > 1.75 and shift < 4.5 and absf(car.rotation_degrees.y) < .9,
				car, "lane change at %d" % kmh)


func _reverse_lock(kmh: int) -> void:
	# Time the chassis, not just the sign change at the front wheels.
	_reset(kmh)
	await _step(42, 0, 1)
	for car in cars:
		_expect(car.angular_velocity.y < -.2, car, "enter turn at %d" % kmh)
	var delay := {}
	for tick in 36:
		await _step(1, 0, -1)
		for car in cars:
			if car.angular_velocity.y > 0.0 and not delay.has(car.name):
				delay[car.name] = tick + 1
			if tick >= 20:
				_expect(car.angular_velocity.y > .05, car, "lost opposite turn at %d" % kmh)
	await _step(48)
	for car in cars:
		var frames: int = delay.get(car.name, 36)
		report[car.name]["reversal_%d_ms" % kmh] = roundi(1000 * frames * DT)
		_expect(frames <= 17, car, "slow reversal at %d" % kmh)
		_expect(absf(_slip(car)) < 1 and absf(car.angular_velocity.y) < .05,
				car, "unsettled after reversal at %d" % kmh)


func _power(kmh: int, counter: bool) -> void:
	# Only digital inputs. Lift with the wheel held, or stay on the gas
	# and give opposite lock for a sixth of a second, then go straight.
	_reset(kmh)
	var direction := -1.0 if counter else 1.0
	var peaks := {}
	for tick in 70:
		await _step(1, 1, direction)
		for car in cars:
			peaks[car.name] = maxf(peaks.get(car.name, 0.0), direction * _slip(car))
	for car in cars:
		var angle := direction * _slip(car)
		var peak: float = peaks[car.name]
		if car.name in POWER_CARS:
			_expect(angle > 7 and peak < 17 and car.speed_kmh() > kmh,
					car, "hold power slide at %d" % kmh)
		else:
			_expect(peak < 6, car, "uncommanded power slide at %d" % kmh)
		if not counter:
			report[car.name]["power_%d_deg" % kmh] = snappedf(peak, .01)
	if not counter:
		await _step(45, 0, 1)
		for car in cars:
			_expect(car.angular_velocity.y < -.05 and absf(_slip(car)) < 7.5,
					car, "recover on lift while still cornering at %d" % kmh)
		return
	var unsettled := {}
	for tick in 70:
		await _step(1, 1, 1 if tick < 10 else 0)
		for car in cars:
			var angle := direction * _slip(car)
			_expect(angle > -1.5, car, "rear swung across on countersteer at %d" % kmh)
			if absf(angle) > 2.0 or absf(rad_to_deg(car.angular_velocity.y)) > 5.0:
				unsettled[car.name] = tick + 1
	for car in cars:
		var frames: int = unsettled.get(car.name, 0)
		report[car.name]["catch_%d_ms" % kmh] = roundi(1000 * frames * DT)
		_expect(frames <= 42 and absf(_slip(car)) < .8, car, "residual yaw on gas at %d" % kmh)


func _handbrake() -> void:
	_reset(54)
	await _step(18, 1, 1)
	await _step(28, 0, 1, true)
	var peaks := {}
	var backtrack := 0.0
	var seat_step := 0.0
	for tick in 60:
		var before := chase.heading
		var cabin := seat.global_basis.z
		await _step(1, 0, -1 if tick < 14 else 0)
		for car in cars:
			var angle := _slip(car)
			peaks[car.name] = maxf(peaks.get(car.name, 0.0), angle)
			_expect(angle > -1.5, car, "pendulum after handbrake")
			if tick >= 42:
				_expect(absf(angle) < 2 and absf(car.angular_velocity.y) < .1, car, "handbrake recovery")
		# The path still turns right as the driver catches the rear.
		backtrack += maxf(0.0, angle_difference(before, chase.heading))
		seat_step = maxf(seat_step, cabin.angle_to(seat.global_basis.z))
	for car in cars:
		report[car.name].handbrake_deg = snappedf(peaks[car.name], .01)
		_expect(peaks[car.name] > 9 and peaks[car.name] < 25, car, "handbrake angle")
	report.backtrack_deg = snappedf(rad_to_deg(backtrack), .01)
	_expect(backtrack < .02 and seat_step < .03, cars[0], "camera swing on recovery")


func _broadside() -> void:
	# Isolate tyre recovery from the initial impact. A few centimetres
	# per second of longitudinal motion must not select a spin direction.
	for drift in [-.04, .04]:
		_reset(0)
		for car in cars:
			car.linear_velocity = Vector3(10, 0, drift)
		await _step(90)
		for car in cars:
			_expect(absf(car.rotation_degrees.y) < 3 and car.speed_kmh() < .5,
					car, "straight broadside shove")


func _airborne() -> void:
	_reset(80, 8)
	for car in cars:
		car.linear_velocity += Vector3.RIGHT * 6
	await _step(30, 1, 1, true)
	for car in cars:
		_expect(car.contacts == 0 and car.angular_velocity.length() < .001
				and absf(_slip(car) + rad_to_deg(atan(6 * 3.6 / 80))) < .01, car, "airborne assist")


func _reset(kmh: int, height := 0.0) -> void:
	for i in cars.size():
		cars[i].reset_at(Transform3D(Basis.IDENTITY, Vector3(_lane_x(i), height, 0)))
		cars[i].linear_velocity = Vector3.FORWARD * kmh / 3.6
	chase.take_seat(cars[0], false)
	seat.take_seat(cars[0], true)


func _lane_x(i: int) -> float:
	return (i - 2) * 170.0


func _step(count: int, throttle := 0.0, steer := 0.0, brake := false) -> void:
	var controls := {"throttle": throttle, "steer": steer, "brake": brake}
	for tick in count:
		for car in cars:
			car.drive(controls, DT)
		await physics_frame
		chase.ride(cars[0], false, DT)
		seat.ride(cars[0], true, DT)


func _slip(car: Car) -> float:
	var v := car.global_basis.inverse() * car.linear_velocity
	return rad_to_deg(atan2(-v.x, maxf(.1, -v.z)))


func _expect(condition: bool, car: Car, label: String) -> void:
	if not condition:
		var error := "%s %s" % [car.name, label]
		if error not in errors:
			errors.append(error)
