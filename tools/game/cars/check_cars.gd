extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_cars.gd
const Car := preload("res://scripts/game/cars/car.gd")
const Library := preload("res://scripts/vehicles/vehicle_library.gd")

var cars: Array[Car] = []
var sedan: Car
var errors: Array[String] = []
var stage := Node3D.new()
var verbose := "--verbose-cars" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(stage)
	_box(Vector3(0, -.5, 0), Vector3(5300, 1, 1500))
	for spec in Library.MODELS:
		var car := Car.new()
		car.name = spec.id
		car.configure(spec.id)
		car.position = _start(cars.size())
		stage.add_child(car)
		cars.append(car)
		if spec.id == "juniper":
			sedan = car
		_check_build(car, spec)
	await _step(8)
	for car in cars:
		_expect(car.speed_kmh() == 0.0 and car.freeze, car, "parking")
		car.set_driver(true)
	await _step(80)
	for car in cars:
		_expect(car.contacts == 4 and car.can_exit(), car, "idle contacts")
		_expect(absf(car.position.y) < .02 and car.speed_kmh() < .15, car, "idle suspension")
	await _step(210, 1.0)
	var acceleration := {}
	var stopping := {}
	for car in cars:
		_expect(car.speed_kmh() > 25 and car.position.z < -10.0, car, "forward")
		_expect(not car.can_exit(), car, "exit at speed")
		_expect(absf(car.position.x - _start(cars.find(car)).x) < .12, car, "straight")
		_expect(car.wheels[0].spin > .001, car, "wheel rotation")
		acceleration[car.name] = car.speed_kmh()
		stopping[car.name] = car.position.z
	var stop_distance := 0.0
	for tick in 220:
		await _step(1, -1.0)
		if stop_distance == 0.0 and sedan.linear_velocity.z >= -.25:
			stop_distance = stopping[sedan.name] - sedan.position.z
	for car in cars:
		_expect(car.linear_velocity.z > .8, car, "reverse after braking")
		_expect(car.global_basis.y.y > .97, car, "pitch under braking")
	_expect(stop_distance > 5.0 and stop_distance < 32.0, sedan, "braking distance")
	_reset()
	await _step(150, 1.0)
	await _step(60, .40, 1.0)
	for i in cars.size():
		var car := cars[i]
		_expect(car.position.x > _start(i).x + .60 and car.global_basis.z.x < -.10, car, "right turn")
		_expect(car.global_basis.y.y > .93 and car.contacts >= 3, car, "cornering stability")
		_expect(car.wheels[0].angle > 0.0 and car.wheels[1].angle > car.wheels[0].angle, car, "Ackermann")
	var turn_degrees := -rad_to_deg(sedan.rotation.y)
	await _step(28, .3, 1.0, true)
	var slide := _slip(sedan)
	_expect(slide > 8, sedan, "handbrake slide")
	await _step(14, .3, -.75)
	await _step(130, .45)
	for car in cars:
		_expect(car.contacts >= 3 and car.global_basis.y.y > .96, car, "slide stability")
		_expect(_slip(car) < 6 and absf(car.angular_velocity.y) < .25, car, "slide recovery")
	var recovered := _slip(sedan)
	_reset()
	await _step(20)
	for i in cars.size():
		var car := cars[i]
		_expect(car.position.distance_to(_start(i)) < .04 and car.can_exit(), car, "reset")
	var steering := await _steering()
	_reset()
	var road := await _obstacle()
	sedan.set_driver(false)
	stage.queue_free()
	await process_frame
	await preload("res://tools/game/finish_audio.gd").drain(self)
	var report := {"models": cars.size(), "juniper_kmh_3.5s": acceleration[&"juniper"],
		"camper_kmh_3.5s": acceleration[&"mesa_suntrail"], "arcflash_kmh_3.5s": acceleration[&"arcflash"],
		"stop_m": stop_distance, "right_deg": turn_degrees, "slide_deg": slide,
		"recovered_deg": recovered, "steering": steering, "road": road, "errors": errors}
	print("CAR_DRIVING_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)


func _check_build(car: Car, spec: Dictionary) -> void:
	_expect(car.collision_layer == 2 and car.collision_mask == 3 and car.has_node("Hull"), car, "collision")
	_expect(car.find_children("*", "StaticBody3D", true, false).is_empty(), car, "static child")
	_expect(car.wheels.size() == 4, car, "wheel count")
	var eye: Vector3 = car.camera_info().eye
	_expect(eye.y < spec.height and eye.x < -.22 and eye.z > -spec.length / 2, car, "camera")
	for point in car.access_points():
		_expect(absf(point.x) > spec.width * .5 + .55 and is_zero_approx(point.y), car, "entry")
	if spec.id == "mesa_suntrail":
		for tag in ["Interior", "EntryDoor", "CashBoxLid", "DriverSeat"]:
			_expect(car.find_child(tag, true, false) != null, car, "missing " + tag)
	if verbose:
		print(car.name, " hub ", car._rig.hub, " eye ", eye)
	car.set_first_person(true)
	car.set_first_person(false)


func _rolling_start(speed: float) -> void:
	# All cars get the same approach speed, except the limited street sweeper.
	_reset()
	for car in cars:
		car.linear_velocity = Vector3.FORWARD * minf(speed / 3.6, car.handling.top_speed)


func _steering() -> Dictionary:
	var samples := {}
	# Six ticks at 60 Hz. Measure course and lateral travel one second after
	# the start of the tap, leaving 0.9 s for the steering and yaw to settle.
	_rolling_start(100.0)
	await _step(6, 0, 1)
	await _step(54)
	for i in cars.size():
		var car := cars[i]
		var heading := -car.rotation_degrees.y
		var offset := car.position.x - _start(i).x
		var residual := absf(rad_to_deg(car.angular_velocity.y))
		_expect(heading > .10 and heading < 1.10 and offset > .03 and offset < .40,
			car, "short correction %.3f deg, %.3f m" % [heading, offset])
		_expect(is_zero_approx(car.steering) and residual < .12, car, "steering return %.3f deg/s" % residual)
		if car.name in [&"juniper", &"arcflash", &"mistral", &"mesa_suntrail"]:
			samples[car.name] = {"tap_deg": heading, "tap_m": offset, "residual_dps": residual}

	# Full turn followed immediately by opposite lock.
	_rolling_start(100.0)
	await _step(60, 0, 1)
	for car in cars:
		_expect(-car.rotation_degrees.y > 14 and car.contacts >= 3, car, "sustained highway turn")
		if car.name in samples:
			samples[car.name].sweep_deg = -car.rotation_degrees.y
	await _step(12, 0, -1)
	for car in cars:
		_expect(car.steering < 0, car, "steering reversal after 0.2 s")
		if car.name in samples:
			samples[car.name].reversal_deg = rad_to_deg(car.steering)

	# Change lanes with equal right/left inputs separated by a short coast.
	_rolling_start(100.0)
	await _step(22, 0, 1)
	await _step(22)
	await _step(22, 0, -1)
	await _step(60)
	for i in cars.size():
		var car := cars[i]
		var shift := car.position.x - _start(i).x
		_expect(shift > 1.8 and shift < 5 and absf(car.rotation_degrees.y) < 1.5,
			car, "lane change %.3f m, %.3f deg" % [shift, -car.rotation_degrees.y])
		if car.name in samples:
			samples[car.name].shift_m = shift
			samples[car.name].shift_deg = -car.rotation_degrees.y

	_rolling_start(12.0)
	await _step(45, 0, 1)
	for car in cars:
		_expect(is_equal_approx(car.steering, car.handling.steering_lock), car, "parking lock")
		if car.name in samples:
			samples[car.name].parking_deg = rad_to_deg(car.steering)
	return samples


func _obstacle() -> Dictionary:
	# A raised road section followed by a solid wall. Keep this isolated to
	# Juniper so an accidental overrun into the barrier is easy to diagnose.
	for car in cars:
		if car != sedan:
			car.set_driver(false)
	_box(Vector3(sedan.position.x, .04, -34), Vector3(9, .08, 32))
	_box(Vector3(sedan.position.x, 1.50, -46), Vector3(10, 3, .50))
	var peak := 0.0
	var farthest := 0.0
	for tick in 260:
		await _step(1, 1.0)
		if sedan.position.z > -40:
			peak = maxf(peak, sedan.position.y)
		farthest = maxf(farthest, -sedan.position.z)
	_expect(peak > .067 and peak < .23, sedan, "raised joint")
	_expect(farthest > 42 and farthest < 45, sedan, "solid wall")
	_expect(sedan.global_basis.y.y > .90, sedan, "wall impact")
	# Reset in the middle of a vacant lane, clear of the parked fleet.
	sedan.reset_at(Transform3D(Basis(Vector3.UP, PI * .5), Vector3(0, .03, 20)))
	await _step(80, 1.0)
	_expect(sedan.position.x < -2.0 and absf(sedan.position.z - 20) < .1, sedan, "rotated reset")
	return {"joint_peak_m": peak, "wall_m": farthest}


func _start(i: int) -> Vector3:
	return Vector3((i - 21) * 112.0, 0.0, 0.0)


func _reset() -> void:
	for i in cars.size():
		cars[i].reset_at(Transform3D(Basis.IDENTITY, _start(i)))


func _slip(car: Car) -> float:
	var local := car.global_basis.inverse() * car.linear_velocity
	return rad_to_deg(atan2(absf(local.x), maxf(.1, absf(local.z))))


func _step(count: int, throttle := 0.0, steer := 0.0, brake := false) -> void:
	var controls := {"throttle": throttle, "steer": steer, "brake": brake}
	for i in count:
		for car in cars:
			car.drive(controls, 1.0 / Engine.physics_ticks_per_second)
		await physics_frame
		if verbose and Engine.get_physics_frames() % 15 == 0:
			print(Engine.get_physics_frames(), " pos ", sedan.position, " vel ", sedan.linear_velocity,
				" rot ", sedan.rotation_degrees, " contacts ", sedan.contacts, " slip ", _slip(sedan))


func _box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = center
	stage.add_child(body)


func _expect(condition: bool, car: Car, label: String) -> void:
	if not condition:
		errors.append("%s %s" % [car.name, label])
