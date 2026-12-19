extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_tyre_grip.gd
const Car := preload("res://scripts/game/cars/car.gd")
const FLEET := ["tamarack", "corona", "redtail", "arcflash", "alta_rally",
		"juniper", "mistral", "mesa_suntrail", "kelp"]
const DT := 1.0 / 60.0
var stage := Node3D.new()
var cars: Array[Car] = []
var errors: Array[String] = []
var report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(stage)
	_box(Vector3(0, -.5, 0), Vector3(1500, 1, 600))
	for id in FLEET:
		var car := Car.new()
		car.name = id
		car.configure(id)
		stage.add_child(car)
		car.set_driver(true)
		cars.append(car)
		report[id] = {}
	_start(0.)
	await _step(60)
	await _corner(.35, "partial")
	await _corner(1., "power")
	await _brakes()
	await _trail_braking()
	await _kerb("kerb", .6, false)
	await _kerb("edge", 1., true)
	await _kerb("coast", 0., true)
	await _hill(.45, "hill_m")
	await _hill(PI * .5, "cross_m")
	stage.queue_free()
	await process_frame
	await preload("res://tools/game/finish_audio.gd").drain(self)
	report.errors = errors
	print("TYRE_GRIP_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)


func _corner(throttle: float, key: String) -> void:
	_start(13.5)
	await _step(24, .3, .9)
	for car in cars:
		report[car.name][key] = 0.
	for i in 84:
		await _step(1, throttle, .9)
		for car in cars:
			var data: Dictionary = report[car.name]
			var angle := _slip(car)
			data[key] = maxf(data[key], angle)
			if i == 83 and key == "power":
				data.turn = -car.rotation_degrees.y
				data.exit_kmh = car.speed_kmh()
				data.sustained = angle
				_expect(data.turn > 47. and data.exit_kmh > 49., car, "stalled in corner")
	await _step(66)
	for car in cars:
		var data: Dictionary = report[car.name]
		data[key + "_lift"] = _slip(car)
		_expect(_slip(car) < 2. and absf(car.angular_velocity.y) < .14, car, key + " lift recovery")
		if key == "power":
			_expect(data.power < 18., car, "spin on power")
			if car.name in [&"tamarack", &"corona", &"redtail"]:
				_expect(data.power > data.partial + 3. and data.power > 7., car, "no power oversteer")
				_expect(data.sustained > 6., car, "cannot hold slide")
			else:
				_expect(data.power < 9., car, "excess slip")


func _brakes() -> void:
	_start(25.)
	await _step(60, -.5)
	for car in cars:
		var decel := 25. + car.linear_velocity.z
		report[car.name].half_decel = decel
		_expect(decel > 3.5 and decel < 7., car, "half braking")
	_start(25.)
	for i in 222:
		await _step(1, -1.)
		for car in cars:
			var data: Dictionary = report[car.name]
			if car.linear_velocity.z >= -.25 and not data.has("stop_m"):
				data.stop_m = -car.position.z
			if i == 59:
				data.decel = 25. + car.linear_velocity.z
	for car in cars:
		var data: Dictionary = report[car.name]
		_expect(data.has("stop_m") and data.stop_m < 40., car, "long stopping distance")
		_expect(data.decel > 1.6 * data.half_decel, car, "brake modulation")
		_expect(car.linear_velocity.z > .1, car, "reverse not engaged")
	_start(1.67)
	await _step(14, -1.)
	for car in cars:
		report[car.name].crawl_m = -car.position.z
	await _step(30)
	for car in cars:
		var travel := absf(-car.position.z - report[car.name].crawl_m)
		_expect(travel < .015, car, "creep on release")
		_expect(car.speed_kmh() < .08 and car.position.z < -.055 and car.position.z > -.25,
			car, "parking stop")
	await _step(30, .65)
	for car in cars:
		_expect(car.linear_velocity.z < -.6, car, "no drive after stop")


func _trail_braking() -> void:
	_start(22.)
	await _step(24, .3, .85)
	for car in cars:
		report[car.name].brake_turn = car.rotation_degrees.y
		report[car.name].brake_slip = 0.
	for i in 60:
		await _step(1, -1., .85)
		for car in cars:
			var data: Dictionary = report[car.name]
			data.brake_slip = maxf(data.brake_slip, _slip(car))
	for car in cars:
		var data: Dictionary = report[car.name]
		data.brake_turn -= car.rotation_degrees.y
		data.brake_kmh = car.speed_kmh()
		_expect(data.brake_turn > 5. and data.brake_slip < 12. and data.brake_kmh < 64.,
				car, "trail braking")
	await _step(30, .8)
	for car in cars:
		_expect(car.speed_kmh() > report[car.name].brake_kmh + 1. and _slip(car) < 3.,
				car, "brake to power")


func _kerb(key: String, throttle: float, repeated: bool) -> void:
	# Only the right pair climbs and drops off a 15 cm pavement. Narrow
	# blocks in the repeated tests reach the tyre shoulder but miss its centre.
	var blocks := []
	for i in cars.size():
		if repeated:
			var edge := cars[i].wheels[1].mount.x + .03
			for j in 4:
				blocks.append(_box(_lane(i) + Vector3(edge + .32, .075, -9. - 3. * j),
						Vector3(.64, .15, 1.7)))
		else:
			blocks.append(_box(_lane(i) + Vector3(1.5, .075, -13), Vector3(3, .15, 10)))
		report[cars[i].name][key] = {"load": 0., "roll": 0., "slip": 0., "light": 0}
	_start(18.)
	for tick in 126:
		await _step(1, throttle)
		for car in cars:
			var data: Dictionary = report[car.name][key]
			data.slip = maxf(data.slip, _slip(car))
			data.roll = maxf(data.roll, absf(car.rotation_degrees.z))
			var loaded := 0
			for wheel in car.wheels:
				if wheel.grounded and wheel.normal_load > .05:
					loaded += 1
					data.load = maxf(data.load, wheel.normal_load)
			if loaded < 3:
				data.light += 1
	for i in cars.size():
		var car := cars[i]
		var data: Dictionary = report[car.name][key]
		data.drift_m = absf(car.position.x - _lane(i).x)
		data.yaw = absf(car.rotation_degrees.y)
		_expect(data.roll > .7 and data.roll < 9. and data.load < 4., car, key + " impact")
		_expect(data.light <= (16 if repeated else 3), car, key + " lost support")
		_expect(data.slip < 4. and data.drift_m < .75, car, key + " deviation")
		_expect(car.contacts == 4 and car.position.z < -32 and _slip(car) < .5, car, key + " landing")
	for body in blocks:
		body.queue_free()
	await process_frame


func _hill(angle: float, key: String) -> void:
	# Twelve percent grade. Turning across the slope also checks sideways creep.
	var hill := Basis(Vector3.RIGHT, atan(.12))
	var top := Vector3(0, 10, 0)
	var slope := _box(top - hill.y * .5, Vector3(1500, 1, 75), hill)
	for i in cars.size():
		cars[i].reset_at(Transform3D(hill * Basis(Vector3.UP, angle), top + _lane(i)))
	await _step(120, 0., 0., true)
	for i in cars.size():
		var car := cars[i]
		var drift := car.position.distance_to(top + _lane(i))
		report[car.name][key] = drift
		_expect(drift < .025 and car.speed_kmh() < .08, car, "hill hold")
	await _step(90, 1.)
	for car in cars:
		_expect(-car.linear_velocity.dot(car.basis.z) > 1. and car.contacts == 4, car, "hill start")
	slope.queue_free()
	await process_frame


func _lane(index: int) -> Vector3:
	return Vector3((index - 4) * 145, 0, 0)


func _start(speed: float) -> void:
	for i in cars.size():
		cars[i].reset_at(Transform3D(Basis.IDENTITY, _lane(i)))
		cars[i].linear_velocity = Vector3.FORWARD * speed


func _step(count: int, throttle := 0., steer := 0., brake := false) -> void:
	var controls := {"throttle": throttle, "steer": steer, "brake": brake}
	for i in count:
		for car in cars:
			car.drive(controls, DT)
		await physics_frame


func _slip(car: Car) -> float:
	var local := car.basis.inverse() * car.linear_velocity
	return rad_to_deg(atan2(absf(local.x), maxf(.1, -local.z)))


func _box(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.transform = Transform3D(basis, center)
	stage.add_child(body)
	return body


func _expect(condition: bool, car: Car, label: String) -> void:
	if not condition:
		errors.append("%s %s" % [car.name, label])
