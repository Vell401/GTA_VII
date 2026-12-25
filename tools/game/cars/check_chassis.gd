extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_chassis.gd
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
	var road := _box(Vector3(0, -.5, 0), Vector3(1500, 1, 600))
	for id in FLEET:
		var car := Car.new()
		car.name = id
		car.configure(id)
		stage.add_child(car)
		_expect(car.gear == 0 and car.rpm == 0., car, "parked instruments")
		car.set_driver(true)
		cars.append(car)
		report[id] = {}
	_start(0.)
	await _step(60)
	await _launch()
	for speed: int in [90, 120, 150, 180, 220]:
		await _bend(speed)
	await _bend(120, 1.)
	await _bend(180, 1.)
	await _stop("dry")
	await _reverse()
	await _landing()
	await _joint()
	road.queue_free()
	await process_frame
	await _patch()
	var shoulders: Array[StaticBody3D] = []
	for i in cars.size():
		_box(_lane(i) + Vector3(-35, -.5, 0), Vector3(70, 1, 600))
		var shoulder := _box(_lane(i) + Vector3(35, -.5, 0), Vector3(70, 1, 600))
		shoulder.set_meta(&"footing", "gravel")
		shoulders.append(shoulder)
	await _stop("split")
	await _avoid(-1.)
	await _avoid(1.)
	for shoulder in shoulders:
		shoulder.set_meta(&"footing", "lawn")
	await _stop("fast")
	await _pulse(-1.)
	await _pulse(1.)
	stage.queue_free()
	await process_frame
	await preload("res://tools/game/finish_audio.gd").drain(self)
	report.errors = errors
	print("CHASSIS_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)


func _launch() -> void:
	for car in cars:
		var idle := car.rpm == 0. if car.handling.electric else car.rpm >= 650. and car.rpm <= 1000.
		_expect(idle and car.gear == 1, car, "idle instruments")
	await _step(60, 1.)
	for car in cars:
		report[car.name].launch_deg = snappedf(car.rotation_degrees.x, .01)
		_expect(car.rotation_degrees.x > .25 and car.wheels[0].normal_load < .95, car, "rear load transfer")
	await _step(180, 1.)
	for car in cars:
		report[car.name].kmh_4s = snappedf(car.speed_kmh(), .1)
		if car.handling.electric:
			_expect(car.gear == 1 and car.revs > .3 and car.rpm == 0., car, "electric drive")
		else:
			_expect(car.gear > 1 and car.gear == car._audio._gear + 1 and car.rpm > 1200.
					and is_equal_approx(car.revs, car._audio._rpm), car, "gear or engine speed")
	_expect(report.arcflash.kmh_4s > report.tamarack.kmh_4s + 20.
			and report.tamarack.kmh_4s > report.juniper.kmh_4s + 12.
			and report.juniper.kmh_4s > report.mesa_suntrail.kmh_4s + 20., cars[0], "class acceleration")


func _bend(kmh: int, throttle := 0., patch := false) -> void:
	# Measure the course of the velocity vector. Rotating the body in a
	# slide without actually turning the path must not pass this check.
	var key := "patch" if patch else ("gas_" if throttle else "coast_") + str(kmh)
	var samples := {}
	for i in cars.size():
		var car := cars[i]
		var speed := minf(kmh / 3.6, car.handling.top_speed)
		car.reset_at(Transform3D(Basis.IDENTITY, _lane(i)))
		car.linear_velocity = Vector3.FORWARD * speed
		samples[car.name] = {"speed": speed, "roll": 0., "slip": 0., "loose": false}
	for tick in 120:
		await _step(1, throttle, 1.)
		for i in cars.size():
			var car := cars[i]
			var data: Dictionary = samples[car.name]
			data.roll = maxf(data.roll, absf(car.rotation_degrees.z))
			data.slip = maxf(data.slip, _slip(car))
			data.loose = data.loose or car.wheels[0].loose_surface
			if tick == 59:
				data.course = atan2(car.linear_velocity.x, -car.linear_velocity.z)
				data.shift = car.position.x - _lane(i).x
	for car in cars:
		var data: Dictionary = samples[car.name]
		var course := atan2(car.linear_velocity.x, -car.linear_velocity.z)
		var target := 9.81 * car.handling.grip
		if car.mass > 3000.:
			target *= .85
		_expect(data.slip < 10. and data.roll < 8. and car.contacts == 4, car, key + " stability")
		if patch:
			_expect(data.loose and not car.wheels[0].loose_surface and data.shift < report[car.name].gas_m
					and data.shift > report[car.name].gas_m * .55, car, "loose strip")
			continue
		_expect(data.course * data.speed > target * (.69 if throttle else .81)
				and data.shift > .275 * target and course > data.course * 2., car, key + " cornering")
		if kmh == 120:
			if throttle:
				report[car.name].gas_m = snappedf(data.shift, .01)
			else:
				report[car.name].roll_deg = snappedf(data.roll, .01)
		if car == cars[0]:
			report[key] = {"course_deg": snappedf(rad_to_deg(data.course), .01),
					"shift_m": snappedf(data.shift, .01), "course_2s_deg": snappedf(rad_to_deg(course), .01)}
	await _step(60, throttle)
	for car in cars:
		_expect(_slip(car) < 1. and absf(car.angular_velocity.y) < .05, car, key + " release")


func _patch() -> void:
	# Eighteen metres of grass between two paved sections, with no lip.
	var entry := _box(Vector3(0, -.5, 96), Vector3(1500, 1, 208))
	var grass := _box(Vector3(0, -.5, -17), Vector3(1500, 1, 18))
	var exit := _box(Vector3(0, -.5, -126), Vector3(1500, 1, 200))
	grass.set_meta(&"footing", "lawn")
	await _bend(120, 1., true)
	for body in [entry, grass, exit]:
		body.queue_free()
	await process_frame


func _stop(surface: String) -> void:
	# The 180 km/h stress test puts even the slower classes under the same
	# initial aerodynamic load, without changing their actual speed limit.
	var fast := surface == "fast"
	_start(50. if fast else 25.)
	var key := surface + "_m"
	var drift := "fast_drift_m" if fast else "drift_m"
	for tick in (490 if fast else 255):
		await _step(1, -1.)
		for i in cars.size():
			var car := cars[i]
			var data: Dictionary = report[car.name]
			if data.has(key):
				continue
			if surface == "dry":
				data.dive_deg = maxf(data.get("dive_deg", 0.), -car.rotation_degrees.x)
			else:
				data[drift] = maxf(data.get(drift, 0.), absf(car.position.x - _lane(i).x))
			if car.linear_velocity.z > -.25:
				data[key] = snappedf(-car.position.z, .01)
	for car in cars:
		var data: Dictionary = report[car.name]
		_expect(data.has(key), car, surface + " failed to stop")
		if surface == "dry":
			data.dive_deg = snappedf(data.dive_deg, .01)
			_expect(data.dive_deg > .75 and data.dive_deg < 3., car, "brake dive")
		elif data.has("dry_m") and data.has(key):
			data[drift] = snappedf(data[drift], .001)
			var ratio: float = data[key] / data.dry_m
			if fast:
				_expect(data[drift] < .8 and ratio > 4. and ratio < 4.6, car, "fast mixed stop")
			else:
				_expect(data[drift] < .25 and ratio > 1.05 and ratio < 1.16, car, "brake pull or lost grip")


func _avoid(steer: float) -> void:
	# After half a second on split friction the driver must still be able
	# to avoid an obstacle, towards either the gravel or the asphalt.
	_start(25.)
	await _step(32, -1.)
	await _step(51, -1., steer)
	for i in cars.size():
		var car := cars[i]
		_expect((car.position.x - _lane(i).x) * steer > .8 and -steer * car.rotation_degrees.y > 10.
				and _slip(car) < 8., car, "steering under split braking")


func _pulse(steer: float) -> void:
	# Apply and release the pedal smoothly while holding full left/right.
	_start(50.)
	for tick in 72:
		await _step(1, -sin(PI * tick / 71.), steer)
		for car in cars:
			_expect(car.angular_velocity.y * steer < .01 and _slip(car) < 10., car, "brake pulse spin")
	for i in cars.size():
		var car := cars[i]
		_expect((car.position.x - _lane(i).x) * steer > 2. and car.speed_kmh() < 157.,
				car, "brake pulse trajectory")
	await _step(60)
	for car in cars:
		_expect(_slip(car) < 1.8 and absf(car.angular_velocity.y) < .04, car, "brake pulse release")


func _reverse() -> void:
	_start(0.)
	await _step(130, -1.)
	for car in cars:
		report[car.name].reverse_deg = 0.
	for tick in 90:
		await _step(1, -1., 1.)
		for car in cars:
			var data: Dictionary = report[car.name]
			data.reverse_deg = maxf(data.reverse_deg, _slip(car))
	for car in cars:
		var data: Dictionary = report[car.name]
		data.reverse_deg = snappedf(data.reverse_deg, .01)
		_expect(car.gear == -1 and car.rotation_degrees.y > 40. and data.reverse_deg < 25.,
				car, "reverse lock")
	await _step(60)
	for car in cars:
		_expect(_slip(car) < .5 and absf(car.angular_velocity.y) < .05, car, "reverse recovery")


func _landing() -> void:
	_start(22., .5)
	for tick in 54:
		await _step(1, .6)
		for car in cars:
			var data: Dictionary = report[car.name]
			data.drop_m = minf(data.get("drop_m", 0.), car.position.y)
			_expect(car.linear_velocity.y < .6, car, "landing rebound")
	for car in cars:
		var data: Dictionary = report[car.name]
		data.drop_m = snappedf(-data.drop_m, .001)
		_expect(car.contacts == 4 and data.drop_m > .01 and data.drop_m < .1 and absf(car.position.y) < .01
				and absf(car.linear_velocity.y) < .23, car, "landing travel or settling")


func _joint() -> void:
	# A 5 cm raised section under the right wheels only.
	var blocks := []
	for i in cars.size():
		blocks.append(_box(_lane(i) + Vector3(1.5, .025, -13), Vector3(3, .05, 2.4)))
	_start(19.)
	for tick in 110:
		await _step(1, .25)
		for car in cars:
			var data: Dictionary = report[car.name]
			data.roll_rps = maxf(data.get("roll_rps", 0.), absf(car.angular_velocity.z))
			data.load = maxf(data.get("load", 0.), car.wheels[1].normal_load)
	for car in cars:
		var data: Dictionary = report[car.name]
		data.load = snappedf(data.load, .01)
		data.roll_rps = snappedf(data.roll_rps, .001)
		_expect(data.load > 2.1 and data.load < 3.8 and data.roll_rps > (.06 if car.mass > 3000. else .13)
				and absf(car.rotation_degrees.z) < .12 and car.contacts == 4, car, "joint response")
	for body in blocks:
		body.queue_free()


func _lane(index: int) -> Vector3:
	return Vector3((index - 4) * 145, 0, 0)


func _start(speed: float, height := 0.) -> void:
	for i in cars.size():
		cars[i].reset_at(Transform3D(Basis.IDENTITY, _lane(i) + Vector3.UP * height))
		cars[i].linear_velocity = Vector3.FORWARD * speed


func _step(count: int, throttle := 0., steer := 0.) -> void:
	var controls := {"throttle": throttle, "steer": steer}
	for i in count:
		for car in cars:
			car.drive(controls, DT)
		await physics_frame


func _slip(car: Car) -> float:
	var local := car.basis.inverse() * car.linear_velocity
	return rad_to_deg(atan2(absf(local.x), maxf(.1, absf(local.z))))


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = center
	stage.add_child(body)
	return body


func _expect(condition: bool, car: Car, label: String) -> void:
	if not condition:
		var error := "%s %s" % [car.name, label]
		if error not in errors:
			errors.append(error)
