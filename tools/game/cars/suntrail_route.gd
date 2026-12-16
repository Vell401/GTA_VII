extends RefCounted

## Run with the real playable character both on the test pad and in Marea.
const Player := preload("res://scripts/game/player/player.gd")
const Car := preload("res://scripts/game/cars/car.gd")

var errors: Array[String] = []
var report := {}
var _player: Player
var _car: Car
var _door: Node3D
var _shot: Callable


func run(player: Player, car: Car, shot := Callable()) -> void:
	_player = player
	_car = car
	_shot = shot
	_door = car.find_child("EntryDoor", true, false)
	var origin := car.global_position
	await _ticks(10)
	_expect(player.hint().contains("Suntrail") and player.is_on_floor(), "F at start")
	_check_door(false)
	await _capture("start")
	# Reverse halfway through a manual close. Both the collision shape and
	# the treads must return before the visitor walks through the opening.
	await _tap(KEY_E)
	await _ticks(21)
	_check_moving()
	await _tap(KEY_E)
	await _ticks(36)
	_check_door(false)
	await _tap(KEY_F)
	_expect(player.vehicle == car and car.contacts == 4, "F outside")
	_check_door(true)
	await _capture("driving")
	await _tap(KEY_V)
	await _capture("wheel")
	await _tap(KEY_F)
	_check_outside()
	await _capture("door")
	var aisle := Vector3(0, .72, -1.24)
	var seat := Vector3(0, .72, -2.80)
	await _walk(aisle)
	report.floor_m = _local().y
	_expect(_player.hint().contains("Suntrail"), "F inside the entrance")
	await _capture("dining")
	await _walk(seat)
	await _capture("cockpit")
	await _walk(Vector3(0, .72, 2.08))
	_expect(_player.hint().is_empty(), "Boarding from the rear bed")
	await _capture("bed")
	await _walk(seat)
	_expect(_player.hint().contains("Suntrail"), "F by driver seat")
	await _tap(KEY_F)
	_expect(player.vehicle == car, "F from inside")
	_check_door(true)
	if not player.vehicle:
		return
	_key(KEY_W, true)
	await _ticks(115)
	_key(KEY_W, false)
	_expect(car.speed_kmh() > 14.0 and car.contacts == 4, "Accelerate")
	_key(KEY_SPACE, true)
	await _ticks(150)
	_key(KEY_SPACE, false)
	report.moved_m = car.global_position.distance_to(origin)
	_expect(report.moved_m > 6 and car.speed_kmh() < .25, "Brake at new stop")
	# In Marea this stop can line up with the palm at the kerb. Press F
	# there first, then pull past it so the steps have room to deploy.
	if _player.hint().begins_with("Нет места для выхода"):
		_key(KEY_F, true)
		_key(KEY_F, false)
		await _ticks(12)
		_expect(_player.vehicle == car, "Do not open into a blocked landing")
		_check_door(true)
		_key(KEY_W, true)
		await _ticks(76)
		_key(KEY_W, false)
		_key(KEY_SPACE, true)
		await _ticks(105)
		_key(KEY_SPACE, false)
		report.clear_stop_m = car.global_position.distance_to(origin)
		_expect(report.clear_stop_m > report.moved_m + 2 and car.speed_kmh() < .25, "Stop past obstruction")
	await _tap(KEY_F)
	_check_outside()
	await _walk(aisle)
	await _capture("moved")
	await _walk(car.access_points()[0])
	_check_outside()
	await _tap(KEY_F)
	_expect(player.vehicle == car, "F at new stop")
	_check_door(true)
	await _tap(KEY_F)
	_check_outside()
	await _tap(KEY_V)


func _check_door(closed: bool) -> void:
	_expect(absf(_door.rotation_degrees.y - (-103.0 if closed else 0.0)) < .01, "Door angle")
	_expect(_car.get_node("Hull").disabled != closed, "Driving hull")
	_expect(_car.freeze != closed, "Parking brake")
	# Check the actual solver geometry, including the box in hinge space.
	_expect(_blocked(Vector3(1.95, 1.6, -1.24), Vector3(1.95, 1.6, -2.3)) != closed, "Open leaf")
	_expect(_blocked(Vector3(1.55, 1.6, -1.24), Vector3(0, 1.6, -1.24)) == closed, "Doorway")
	var step := _car.find_child("StepLower", true, false) as MeshInstance3D
	var box := step.transform * step.get_aabb()
	_expect(box.end.x < 1.21 if closed else box.end.x > 1.95, "Step clears body or extends over road")


func _check_moving() -> void:
	_expect(_door.rotation_degrees.y > -102. and _door.rotation_degrees.y < -1., "Door passes through a partial pose")
	var center := _door.transform * Vector3(-.046, .96, .545).rotated(Vector3.UP, deg_to_rad(103.))
	var normal := _door.basis * Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(103.))
	_expect(_blocked(center - normal*.13, center + normal*.13), "Collision follows moving leaf")


func _blocked(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(_car.to_global(from), _car.to_global(to), 2)
	var hit := _car.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("collider") == _car


func _check_outside() -> void:
	_check_door(false)
	_expect(_player.vehicle == null and _player.is_on_floor() and _local().x > 2.45
		and _local().y < .25 and _player.hint().contains("Suntrail"), "Outside landing")


func _walk(local: Vector3) -> void:
	var goal := _car.to_global(local)
	var direction := (goal - _player.global_position).slide(Vector3.UP)
	_player.camera.heading = atan2(-direction.x, -direction.z)
	_key(KEY_W, true)
	for tick in 220:
		if (goal - _player.global_position).slide(Vector3.UP).length() < .095:
			break
		await _player.get_tree().physics_frame
	_key(KEY_W, false)
	await _ticks(12)
	_expect((_local() - local).slide(Vector3.UP).length() < .09 and
			absf(_local().y - local.y) < .20 and _player.is_on_floor(), "Walk to %s" % local)


func _capture(label: String) -> void:
	if _shot.is_valid():
		await _shot.call(label)


func _local() -> Vector3:
	return _car.to_local(_player.global_position)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		errors.append("%s (local feet %s)" % [label, _local()])


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)
	await _ticks(12)
	if code == KEY_F:
		await _ticks(21)
		_check_moving()
		await _ticks(45)


func _ticks(count: int) -> void:
	for i in count:
		await _player.get_tree().physics_frame
