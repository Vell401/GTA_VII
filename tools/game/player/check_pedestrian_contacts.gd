extends SceneTree

const Player := preload("res://scripts/game/player/player.gd")
const Crowd := preload("res://scripts/life/pedestrians.gd")
const Reaction := preload("res://scripts/life/reaction.gd")
const Audio := preload("res://tools/game/finish_audio.gd")
const DT := 1.0 / 60.0
var _player := Player.new()
var _stage := Node3D.new()
var _errors := PackedStringArray()
var _report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	_box(StaticBody3D.new(), Vector3(0, -.5, 0), Vector3(60, 1, 60))
	_box(StaticBody3D.new(), Vector3(0, 1.5, -1.5), Vector3(12, 3, .3))
	_box(StaticBody3D.new(), Vector3(4.85, 1.5, 0), Vector3(.2, 3, 5))
	_stage.add_child(_player)
	_player.set_physics_process(false)
	await physics_frame
	await _walls()
	await _push()
	await _moving_hull()
	_route_poses()
	_stage.free()
	await Audio.drain(self)
	_report.passed = _errors.is_empty()
	for problem in _errors:
		push_error(problem)
	print("PEDESTRIAN_CONTACT_CHECK ", JSON.stringify(_report))
	quit(0 if _errors.is_empty() else 1)


func _walls() -> void:
	_spawn(Vector3(-3, 0, -.94))
	await _move(38, Vector3.FORWARD)
	_expect(absf(_player.position.x + 3.0) < .01 and _player.velocity.length() < .02, "Head-on wall drift")
	var oblique := Vector3.FORWARD.rotated(Vector3.DOWN, deg_to_rad(9))
	await _move(45, oblique)
	var start := _player.position
	await _move(60, oblique)
	_report.wall_mps = _player.position.x - start.x
	_expect(absf(_report.wall_mps - oblique.x * Player.RUN) < .07, "Shallow wall slide lost its tangent")
	_spawn(Vector3(4, 0, -.6))
	await _move(40, Vector3(1, 0, -1).normalized())
	_expect(_player.position.x < 4.4 and _player.position.z > -1 and _player.velocity.length() < .03, "Inside corner")
	await _move(20, Vector3.BACK)
	_expect(_player.position.z > -.4, "Trapped on leaving the corner")
	_spawn(Vector3(0, 0, 0))
	var shift := _player.push_pedestrian(Vector3(8, 0, -5))
	_expect(shift.x > 4.3 and shift.x < 4.4 and shift.z > -1 and shift.z < -.95, "Push through a corner")
	var side := RigidBody3D.new()
	side.freeze = true
	side.collision_layer = 2
	side.collision_mask = 3
	_box(side, Vector3(-12, .75, 0), Vector3(8, 1.3, 2))
	_spawn(Vector3(-14, 0, 1.38))
	await _move(65, oblique)
	_expect(_player.position.x > -13.32 and not _player._reaction.active, "Parked vehicle blocked or struck the walker")


func _push() -> void:
	_spawn(Vector3(0, 0, 5))
	_player.receive_traffic_impulse(Vector3.RIGHT * 2.4)
	await _move(14)
	_report.stagger_m = _player.position.x
	_expect(_player._reaction.active and not _player._reaction.locked and _player.position.x > .15, "Missing sidestep")
	await _move(30)
	_expect(not _player._reaction.active and _player.position.x < .65, "A light hit must settle promptly")
	_player.receive_traffic_impulse(Vector3.RIGHT * 7.0)
	await _move(42, Vector3.FORWARD)
	var head := _point(_player._avatar._rig._poses, 2, Crowd.HEAD_REST)
	_expect(_player._reaction.locked and head.y < .28 and head.x > .43, "Fall direction or depth")
	_expect(_player.position.x > 1.35 and absf(_player.position.z - 5) < .05, "Input overrode impact")
	_player.toggle_view()
	_expect(_player.camera.global_position.y < .7 and _player.camera.global_position.y > .25, "First-person fall")
	await _move(90, Vector3.FORWARD)
	_expect(not _player._reaction.active and _player.position.z < 4.3, "Did not regain movement")
	_expect(absf(_player.camera.global_position.y - Player.View.EYE) < .04, "Eye did not recover")
	_player.toggle_view()
	_spawn(Vector3(0, 0, -.7))
	_player.receive_traffic_impulse(Vector3.FORWARD * 11.0)
	await _move(44)
	head = _player._avatar.to_global(_point(_player._avatar._rig._poses, 2, Crowd.HEAD_REST))
	_expect(_player.position.z > -1.0 and head.z > -1.26, "Fell through a solid wall")


func _moving_hull() -> void:
	_spawn(Vector3(6, 0, 9))
	_expect(not _player._reaction.active, "Respawn retained the fall")
	var hull := RigidBody3D.new()
	hull.gravity_scale = 0.0
	hull.mass = 1250
	hull.collision_layer = 2
	hull.collision_mask = 3
	_box(hull, Vector3(3.9, .74, 9), Vector3(2, 1.2, 6))
	hull.linear_velocity = Vector3.RIGHT * 7.0
	await _move(23)
	_report.hull_push_m = _player.position.x - 6.0
	_expect(_player._reaction.locked and _player._reaction.age > .16 and _report.hull_push_m > 1.5,
			"Moving side panel did not strike once and carry the player")
	hull.queue_free()


func _route_poses() -> void:
	var crowd := Crowd.new()
	_stage.add_child(crowd)
	crowd.setup_controlled(1, _player)
	var largest_turn := 0.0
	for axis: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
		var reaction := Reaction.new()
		reaction.hit(axis * 7)
		var previous: Array[Quaternion] = []
		for i in 124:
			if i == 21:
				reaction.hit(axis * 4.2)
			crowd.begin_walkers(DT)
			crowd.draw_walker(0, Vector3(-5, 0, 8), Vector3.FORWARD, 0.0, 0.0, 16, reaction)
			crowd.finish_walkers(Vector3.ZERO, DT)
			var poses := crowd._batches._poses
			for j in 13:
				var rotation := _rotation(poses, j)
				_expect(rotation.is_normalized(), "Invalid skinning quaternion")
				if i == 0:
					previous.append(rotation)
				else:
					largest_turn = maxf(largest_turn, previous[j].angle_to(rotation))
					previous[j] = rotation
			if i == 43:
				var head := _point(poses, 2, Crowd.HEAD_REST)
				_expect(head.y > .1 and head.y < .3 and axis.dot(head) > .43, "Wrong route fall " + str(axis))
			reaction.advance(DT)
		_expect(not reaction.active and _point(crowd._batches._poses, 2, Crowd.HEAD_REST).y > 1.38,
				"Route walker never stood up")
	_report.peak_joint_degrees = rad_to_deg(largest_turn)
	_expect(largest_turn < deg_to_rad(32), "A limb flipped across frames")


func _rotation(poses: Image, id: int) -> Quaternion:
	var q := poses.get_pixel(id * 2, 0)
	return Quaternion(q.r, q.g, q.b, q.a)


func _point(poses: Image, id: int, rest: Vector3) -> Vector3:
	var offset := poses.get_pixel(id * 2 + 1, 0)
	return _rotation(poses, id) * rest + Vector3(offset.r, offset.g, offset.b)


func _box(body: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collision := CollisionShape3D.new()
	collision.shape = box
	body.position = at
	body.add_child(collision)
	_stage.add_child(body)


func _spawn(at: Vector3) -> void:
	_player.spawn_at(at + Vector3.UP * .01, at + Vector3.FORWARD * 4.0 + Vector3.UP * 1.66)


func _move(ticks: int, direction := Vector3.ZERO) -> void:
	for i in ticks:
		await physics_frame
		_player._move(direction, true, DT)


func _expect(condition: bool, message: String) -> void:
	if not condition and message not in _errors:
		_errors.append(message)
