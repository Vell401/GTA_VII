extends SceneTree

## godot --headless --path . --fixed-fps 60 --script res://tools/game/cars/check_impact_recovery.gd
const Car := preload("res://scripts/game/cars/car.gd")
const DT := 1.0 / 60.0


class Probe extends Car:
	var touched := false
	var ticks := 0
	var sliding := 0
	var peak_yaw := 0.
	var peak_side := 0.
	var side_metres := 0.
	var hit_x := 0.

	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		if state.get_contact_count() > 0:
			touched = true
		super(state)

	func sample() -> void:
		if not touched:
			return
		if ticks == 0:
			hit_x = position.x
		ticks += 1
		var side := absf(linear_velocity.dot(basis.x))
		var yaw := absf(angular_velocity.y)
		peak_yaw = maxf(peak_yaw, yaw)
		peak_side = maxf(peak_side, side)
		side_metres += side * DT
		if side > .6 or yaw > .18:
			sliding = ticks

	func summary() -> Dictionary:
		return {"peak_side_mps": peak_side, "peak_yaw_rps": peak_yaw, "slide_m": side_metres,
				"recovery_s": sliding * DT, "shift_m": position.x - hit_x,
				"yaw_deg": rotation_degrees.y, "forward_mps": -linear_velocity.z}


var stage := Node3D.new()
var errors: Array[String] = []
var report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(stage)
	_box(Vector3(0, -.5, 0), Vector3(1500, 1, 900))
	await _barriers()
	await _side_hits()
	await _oncoming()
	stage.queue_free()
	await process_frame
	await preload("res://tools/game/finish_audio.gd").drain(self)
	report.errors = errors
	print("IMPACT_RECOVERY_CHECK ", JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)


func _barriers() -> void:
	var short := _car("short", "juniper", -600, 13.)
	var panels := _car("panels", "juniper", -500, 13.)
	var sports := _car("sports", "arcflash", -400, 22.)
	var heavy := _car("heavy", "mesa_suntrail", -300, 6.)
	var rubbing := _car("rubbing", "juniper", -200, 10.)
	var pole := _car("pole", "juniper", -100)
	var leave := _car("leave", "juniper", 0., 10.)
	var cars := [short, panels, sports, heavy, rubbing, pole, leave]
	for car: Probe in cars:
		var half := car._rig.half_size
		var x := car.position.x + half.dot(car.basis.inverse().x.abs()) + .55
		if car == pole:
			_box(Vector3(car.position.x + half.x - .10, 1.5, -6), Vector3(.2, 3, .2))
		elif car == short:
			_box(Vector3(x, 1.5, -4), Vector3(.20, 3, 10.))
		else:
			for i in range(-1, 19):
				_box(Vector3(x, 1.5, -3 * i), Vector3(.20, 3, 3.))
	await _settle()
	for car: Probe in cars:
		car.linear_velocity = -car.basis.z * (8. if car in [rubbing, leave] else 15. if car == pole else 22.)
	var release_z := 0.
	var release_x := 0.
	for i in 300:
		rubbing.drive({"throttle": 1., "steer": 1.} if i < 90 else {}, DT)
		leave.drive({"throttle": 1., "steer": 1. if i < 90 else -1. if i < 120 else 0.}, DT)
		sports.drive({"throttle": 1.} if i < 90 else {}, DT)
		await physics_frame
		if i < 90:
			for car: Probe in cars:
				car.sample()
		if i == 89:
			for car: Probe in cars:
				report[car.name] = car.summary()
				_expect(car.touched and car.basis.y.y > .96, car.name + " missing or unstable contact")
			release_z = rubbing.position.z
			release_x = leave.position.x
			_expect(release_z < -11. and -rubbing.linear_velocity.z > 8., "held steering stalls along wall")
			_expect(absf(short.linear_velocity.z - panels.linear_velocity.z) < 1., "seams change scrape speed")
			_expect(-short.linear_velocity.z > 16. and -short.linear_velocity.z < 20., "short scrape loss")
			_expect(-sports.linear_velocity.z > 22., "powered glancing blow stalls car")
			for car: Probe in [short, panels, sports, heavy]:
				_expect(car.sliding * DT < .72 and absf(car.rotation_degrees.y) < 6., car.name + " failed to align")
			_expect(pole.sliding * DT < .8 and absf(pole.rotation_degrees.y) < 20., "post starts a spin")
		if i == 149:
			report.clearance_m = release_x - leave.position.x
			_expect(report.clearance_m > .75 and -leave.linear_velocity.z > 8., "steering away after a scrape")
	report.coast_m = release_z - rubbing.position.z
	report.coast_mps = -rubbing.linear_velocity.z
	_expect(report.coast_m > 12. and report.coast_m < 32. and report.coast_mps < 7., "coasting along wall")
	for car: Probe in cars:
		car.queue_free()
	await process_frame


func _side_hits() -> void:
	var rear := _car("rear", "juniper", 100)
	var front := _car("front", "kelp", 200)
	var power := _car("power", "arcflash", 300)
	var crossing := _car("crossing", "juniper", 400)
	var other := _car("other", "juniper", 394.5, 90.)
	other.position.z = -1.
	var cars := [rear, front, power, crossing]
	await _settle()
	for car: Probe in cars:
		car.linear_velocity = Vector3.FORWARD * 12.
	other.linear_velocity = Vector3.RIGHT * 15.
	for i in 110:
		power.drive({"throttle": 1.}, DT)
		# Use the same input as route traffic. The other lane exercises the
		# rigid-body solver with a real moving car crossing the player's path.
		if i == 6:
			for car: Probe in [rear, front, power]:
				var arm := -1. if car == front else 1.4
				car.receive_traffic_impulse(Vector3.RIGHT * 3.8 * car.mass, car.position + Vector3.BACK * arm)
				car.touched = true
		await physics_frame
		for car: Probe in cars:
			car.sample()
	for car: Probe in cars:
		report[car.name] = car.summary()
		_expect(car.peak_side > 1.5 and car.peak_yaw > .5, car.name + " impact lost translation or torque")
		# The crossing car transfers over 6 m/s laterally (about 1.9 m to
		# arrest at 1 g) and is still in contact for several more ticks.
		var limit := 3.7 if car == crossing else 2.
		_expect(car.sliding * DT < .78 and car.side_metres < limit, car.name + " failed to regain grip")
		_expect(absf(car.rotation_degrees.y) < 25. and car.basis.y.y > .96, car.name + " impact spin")


func _oncoming() -> void:
	# Both drivers predict the same high-speed overlap, from opposite sides.
	# Their excess normal momentum must be exchanged once.
	var a := _car("north", "juniper", -45)
	var b := _car("south", "juniper", -45, 180.)
	b.position.z = -20.
	await _settle()
	a.linear_velocity = Vector3.FORWARD * 38.
	b.linear_velocity = Vector3.BACK * 38.
	var rebound := 0.
	var lift := 0.
	for i in 70:
		await physics_frame
		rebound = maxf(rebound, maxf(a.linear_velocity.z, -b.linear_velocity.z))
		lift = maxf(lift, maxf(a.position.y, b.position.y))
		_expect(a.position.z > b.position.z, "oncoming hulls crossed")
	report.oncoming_rebound_mps = rebound
	report.oncoming_lift_m = lift
	_expect(a.touched and b.touched and rebound < 1. and lift < .3, "oncoming bounce")
	_expect(a.speed_kmh() < 1. and b.speed_kmh() < 1., "oncoming cars failed to settle")


func _car(label: String, id: String, x: float, angle := 0.) -> Probe:
	var car := Probe.new()
	car.name = label
	car.configure(id)
	car.transform = Transform3D(Basis(Vector3.UP, -deg_to_rad(angle)), Vector3.RIGHT * x)
	stage.add_child(car)
	car.set_driver(true)
	car.reset_at(car.global_transform)
	return car


func _settle() -> void:
	for i in 20:
		await physics_frame


func _box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = center
	stage.add_child(body)


func _expect(condition: bool, label: String) -> void:
	if not condition and label not in errors:
		errors.append(label)
