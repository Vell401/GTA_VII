extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_contacts.gd
const Car := preload("res://scripts/game/cars/car.gd")
var stage := Node3D.new()
var errors: Array[String] = []
var report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(stage)
	_box(Vector3(0, -.5, 0), Vector3(1100, 1, 1500))
	await _barriers()
	await _cars()
	stage.queue_free()
	await process_frame
	await preload("res://tools/game/finish_audio.gd").drain(self)
	report.errors = errors
	print("CAR_CONTACT_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)


func _barriers() -> void:
	var sedan := _car("juniper", Vector3(-360, 0, 0), 12.)
	var mesa := _car("mesa_suntrail", Vector3(-300, 0, 0), 5.)
	var corner := _car("kelp", Vector3(-240, 0, 0), 45.)
	var rubbing := _car("juniper", Vector3(-180, 0, 0), 10.)
	for car in [sedan, mesa, corner, rubbing]:
		var half_size: Vector3 = car._rig.half_size
		var wall_x: float = car.position.x + half_size.dot(car.basis.inverse().x.abs()) + .55
		# Individual wall panels expose edges a single long box could hide.
		for i in range(-1, 15):
			_box(Vector3(wall_x, 1.8, -3 * i), Vector3(.20, 3.6, 3.))
	var pole := _car("juniper", Vector3(-120, 0, 0))
	_box(Vector3(pole.position.x + pole._rig.half_size.x - .10, 1.5, -6), Vector3(.2, 3, .2))
	var head_on := _car("arcflash", Vector3(-60, 0, 0))
	_box(Vector3(-60, 1.5, -12), Vector3(10, 3, .15))
	await _ticks(20)
	for car in [sedan, mesa, corner, rubbing, pole, head_on]:
		var speed := 22.
		if car == rubbing:
			speed = 5.
		elif car == pole:
			speed = 15.
		elif car == head_on:
			speed = 55.
		car.linear_velocity = -car.basis.z * speed
	var rebound := 0.
	var farthest := 0.
	var peak_tilt := 0.
	for i in 95:
		rubbing.drive({"throttle": 1., "steer": 1.}, 1. / 60.)
		head_on.drive({"throttle": 1.}, 1. / 60.)
		await physics_frame
		rebound = maxf(rebound, head_on.linear_velocity.z)
		farthest = maxf(farthest, -head_on.position.z)
		for car in [sedan, mesa, corner, pole, head_on]:
			peak_tilt = maxf(peak_tilt, rad_to_deg(acos(clampf(car.basis.y.y, -1., 1.))))
		if i == 39:
			for car in [sedan, mesa, corner]:
				var tangent: float = -car.linear_velocity.z
				var ratio := tangent / (22. * cos(deg_to_rad(car.get_meta(&"angle"))))
				report[car.name] = {"tangent_fraction": ratio, "yaw_deg": car.rotation_degrees.y}
				_expect(ratio > .86 and ratio < 1.01, car.name + " lost or gained tangent speed")
				_expect(absf(car.rotation_degrees.y) < 6., car.name + " failed to align")
			report.pole_mps = -pole.linear_velocity.z
			report.pole_yaw = pole.rotation_degrees.y
			_expect(report.pole_mps > 7. and report.pole_yaw > 4., "corner caught on post")
	report.peak_tilt_deg = peak_tilt
	report.rebound_mps = rebound
	report.rubbing_mps = -rubbing.linear_velocity.z
	_expect(peak_tilt < 12., "body lifted on impact")
	_expect(report.rubbing_mps > 6. and rubbing.position.z < -8., "steering into wall stalled car")
	_expect(farthest > 9. and farthest < 10.8 and rebound < 1., "wall penetration or rebound")
	_expect(head_on.speed_kmh() < 1., "failed to settle against wall")
	for i in 90:
		head_on.drive({"throttle": -1.}, 1. / 60.)
		await physics_frame
	report.reverse_mps = head_on.linear_velocity.z
	_expect(report.reverse_mps > 2. and head_on.position.z > -8., "failed to reverse away")
	for car in [sedan, mesa, corner, rubbing, pole, head_on]:
		car.queue_free()
	await process_frame


func _cars() -> void:
	var pairs := []
	for id in ["kelp", "juniper", "baylink_shuttle", "mesa_suntrail"]:
		var start := Vector3(60 + pairs.size() * 50, 0, 0)
		var mover := _car("juniper", start)
		var target := _car(id, start + Vector3.FORWARD * 11., 0., false)
		pairs.append([mover, target])
	var fast := _car("arcflash", Vector3(290, 0, 0))
	var stopped := _car("juniper", Vector3(290, 0, -20), 0., false)
	var left := _car("juniper", Vector3(340, 0, 0))
	var right := _car("juniper", Vector3(341, 0, -12), 180.)
	var impulse := _car("juniper", Vector3(400, 0, 0), 0., false)
	var bystander := _car("juniper", Vector3(62.5, 0, -11), 0., false)
	await _ticks(20)
	for pair in pairs:
		pair[0].linear_velocity = Vector3.FORWARD * 12.
	fast.linear_velocity = Vector3.FORWARD * 70.
	left.linear_velocity = Vector3.FORWARD * 11.
	right.linear_velocity = Vector3.BACK * 11.
	impulse.receive_traffic_impulse(Vector3.RIGHT * .1 * impulse.mass, impulse.position)
	_expect(impulse.freeze, "trivial nudge released parking")
	impulse.receive_traffic_impulse(Vector3.FORWARD * 5. * impulse.mass, impulse.position + Vector3.RIGHT * .4)
	var speeds := {}
	var fast_lift := 0.
	var yaw := 0.
	for i in 300:
		await physics_frame
		for pair in pairs:
			var target: Car = pair[1]
			speeds[target._model_id] = maxf(speeds.get(target._model_id, 0.), -target.linear_velocity.z)
		fast_lift = maxf(fast_lift, maxf(fast.position.y, stopped.position.y))
		yaw = maxf(yaw, absf(left.angular_velocity.y))
		if i == 40:
			report.fast_mps = [-fast.linear_velocity.z, -stopped.linear_velocity.z]
			_expect(fast.position.z > stopped.position.z and absf(report.fast_mps[0] - report.fast_mps[1]) < 3.,
				"high-speed bumpers crossed or separated")
		_expect(bystander.freeze, "neighbour in parallel bay woke up")
	report.parked_mps = speeds
	report.fast_lift_m = fast_lift
	report.offset_yaw_rps = yaw
	_expect(fast_lift < .3, "bumper launched high-speed car")
	_expect(yaw > .4 and left.basis.y.y > .96 and right.basis.y.y > .96, "offset car impact")
	for pair in pairs:
		var mover: Car = pair[0]
		var target: Car = pair[1]
		var peak: float = speeds[target._model_id]
		if target.has_door():
			_expect(peak == 0. and is_equal_approx(target.position.z, -11.), "walkable cabin moved")
		else:
			var expected := 12. * mover.mass / (mover.mass + target.mass)
			_expect(absf(peak - expected) < .8, target.name + " mass response")
			_expect(target.position.z < -11.2, target.name + " did not move")
		_expect(target.freeze and target.speed_kmh() == 0., target.name + " failed to park")
	_expect(impulse.freeze and impulse.position.z < -1. and absf(impulse.rotation.y) > .02, "route traffic impulse")
	stopped.reset_at(Transform3D(Basis.IDENTITY, Vector3(290, 0, -20)))
	_expect(stopped.freeze and stopped.speed_kmh() == 0., "reset while sliding")


func _car(id: String, start: Vector3, angle := 0., driven := true) -> Car:
	var car := Car.new()
	car.name = id
	car.configure(id)
	car.set_meta(&"angle", angle)
	car.transform = Transform3D(Basis(Vector3.UP, -deg_to_rad(angle)), start)
	stage.add_child(car)
	if driven:
		car.set_driver(true)
		car.reset_at(car.global_transform)
	return car


func _box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = center
	stage.add_child(body)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition and label not in errors:
		errors.append(label)
