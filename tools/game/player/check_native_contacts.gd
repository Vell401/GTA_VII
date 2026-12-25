extends SceneTree

## Run normally to exercise the installed path, or pass -- --no-delirium
## / -- --require-delirium to pin a specific side of the optional boundary.
const Player := preload("res://scripts/game/player/player.gd")
const Crowd := preload("res://scripts/life/pedestrians.gd")
const Reaction := preload("res://scripts/life/reaction.gd")
const Native := preload("res://scripts/life/native_fall.gd")
const Audio := preload("res://tools/game/finish_audio.gd")
const DT := 1.0 / 60.0
const MATCH_FIRST := 9
const MATCH_LAST := 20
var _stage := Node3D.new()
var _errors := PackedStringArray()
var _report := {}
var _enabled := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -.5
	_stage.add_child(floor_body)
	var args := OS.get_cmdline_user_args()
	_enabled = OS.has_feature("windows") and OS.has_feature("x86_64") and "--no-delirium" not in args and \
			FileAccess.file_exists(Native.EXTENSION) and FileAccess.file_exists(Native.PATH + "delirium_physics.dll") and \
			FileAccess.file_exists(Native.PATH + "delirium_studio.dll")
	var player := _enter()
	await physics_frame
	if "--require-delirium" in args:
		_expect(_enabled, "Delirium required, but the local build is absent or disabled")
	_expect(ClassDB.class_exists(&"DeliriumRuntime") == _enabled, "Unexpected native module state")
	_expect(Native._free.size() == (Native.LIMIT if _enabled else 0), "Could not prepare native worlds")
	await _falls(player)
	player.free()
	if _enabled:
		await _budget_gap()
	await _slope()
	await _reenter()
	_stage.free()
	await Audio.drain(self)
	_report.native = _enabled
	_report.passed = _errors.is_empty()
	for problem in _errors:
		push_error(problem)
	print("NATIVE_CONTACT_CHECK ", JSON.stringify(_report))
	quit(0 if _errors.is_empty() else 1)


func _enter() -> Player:
	var player := Player.new()
	_stage.add_child(player)
	player.set_physics_process(false)
	return player


func _falls(player: Player) -> void:
	var crowd := Crowd.new()
	_stage.add_child(crowd)
	crowd.setup_controlled(3, player)
	if not _enabled:
		# Compare the same resting chest pose while the hit is still blending in.
		crowd._people[0].phase = crowd._people[1].phase
	var near := Reaction.new()
	var far := Reaction.new()
	var extra := Reaction.new()
	for who: Reaction in [near, far, extra]:
		who.hit(Vector3.BACK * 7.0)
	player.receive_traffic_impulse(Vector3.RIGHT * 6.7)
	var changed := 0.0
	var best_match := 0
	var max_angle := 0.0
	var previous: Array[Quaternion] = []
	for tick in 124:
		await physics_frame
		# The player claims the first world on tick zero. Give the measured
		# walker first use of each subsequent tick through raw readback.
		# Otherwise a slow player step can legitimately fade the walker
		# towards the procedural pose, which is tested in _budget_gap.
		var walker_first := _enabled and tick > 0 and tick <= MATCH_LAST
		if not walker_first:
			player._move(Vector3.ZERO, false, DT)
		for who: Reaction in [near, far, extra]:
			who.advance(DT)
		# Draw the far pedestrian first so even an available slot is refused.
		crowd.begin_walkers(DT)
		crowd.draw_walker(0, Vector3(20, 0, 0), Vector3.FORWARD, 0.0, 0.0, 400, far)
		crowd.draw_walker(1, Vector3(0, 0, 5), Vector3.FORWARD, 0.0, 0.0, 25, near)
		crowd.draw_walker(2, Vector3(0, 0, 7), Vector3.FORWARD, 0.0, 0.0, 49, extra)
		crowd.finish_walkers(Vector3.ZERO, DT)
		if walker_first:
			player._move(Vector3.ZERO, false, DT)
		_expect(not far._native and not extra._native, "Distant or over-budget native actor")
		var poses := crowd._batches._poses
		for i in 13:
			var rotation := _rotation(poses, i, 1)
			if tick > 0:
				max_angle = maxf(max_angle, previous[i].angle_to(rotation))
				previous[i] = rotation
			else:
				previous.append(rotation)
		if tick < 30:
			_expect((_enabled == (near._native != null)) and (_enabled == (player._reaction._native != null)),
					"Missing local pose on player or nearest route walker")
			_expect(Native._steps <= Native.LIMIT, "Native catch-up exceeded the step cap")
			changed = maxf(changed, _rotation(poses, 1, 0).angle_to(_rotation(poses, 1, 1)))
			if near._native and tick >= MATCH_FIRST and tick <= MATCH_LAST:
				_expect(near.age - near._native._time <= DT + .00001, "Late sample during native readback")
				best_match = maxi(best_match, _compare_frames(near._native, poses))
		if tick == 45:
			_expect(not near._native and not player._reaction._native, "Retained the solver during get-up")
			_expect(_point(poses, 2, Crowd.HEAD_REST).y < .3, "Did not return to the grounded pose")
	_report.matched_joints = best_match
	_report.max_chest_difference_deg = rad_to_deg(changed)
	_report.max_joint_step_deg = rad_to_deg(max_angle)
	_expect(max_angle < deg_to_rad(34), "Discontinuity in the physics or get-up transition")
	_expect(not near.active and _point(crowd._batches._poses, 2, Crowd.HEAD_REST).y > 1.39, "No recovery")
	if _enabled:
		_expect(changed > .12 and best_match >= 8, "No measurable transfer from the real part_frames")
	else:
		_expect(changed < .01, "Near and far fallback poses diverged")
	crowd.free()


## Exhaust the shared budget before the second walker gets its first sample,
## then long enough to fade out entirely. Use the real solver on other ticks.
func _budget_gap() -> void:
	var crowd := Crowd.new()
	_stage.add_child(crowd)
	crowd.setup_controlled(2, null)
	var hit := Reaction.new()
	var fallback := Reaction.new()
	hit.hit(Vector3.BACK * 7.)
	fallback.hit(Vector3.BACK * 7.)
	var previous: Array[Quaternion] = []
	var peak := 0.
	for tick in 46:
		await physics_frame
		hit.advance(DT)
		fallback.advance(DT)
		var blocked := tick < 3 or (tick >= 13 and tick < 24)
		if blocked or tick == 3:
			# Model one slot already used on the first recovery tick. Exactly
			# one real sample can run, regardless of the machine's speed.
			Native._tick = Engine.get_physics_frames()
			Native._steps = 0 if blocked else Native.LIMIT - 1
			Native._usec = Native.BUDGET_USEC if blocked else 0
		crowd.begin_walkers(DT)
		crowd.draw_walker(1, Vector3(0, 0, 5), Vector3.FORWARD, 0., 0., 25., hit)
		crowd.draw_walker(0, Vector3(20, 0, 0), Vector3.FORWARD, 0., 0., 400., fallback)
		crowd.finish_walkers(Vector3.ZERO, DT)
		_expect(Native._steps <= (0 if blocked else Native.LIMIT), "Skipped or catch-up step exceeded budget")
		if tick == 2 or tick == 3:
			var solved := 0. if blocked else Native.STEP
			_expect(hit._native and hit._native._time == solved, "Expected delayed first sample")
		elif tick == 23:
			_expect(hit._native and hit._native._previous.is_empty(), "Retained a stale pose after a full fade")
		for i in 13:
			var q := _rotation(crowd._batches._poses, i, 0)
			if tick == 23:
				_expect(q.angle_to(_rotation(crowd._batches._poses, i, 1)) < .01,
						"Budget fallback diverged at joint %d" % i)
			if tick == 0:
				previous.append(q)
			else:
				peak = maxf(peak, previous[i].angle_to(q))
				previous[i] = q
	_report.budget_joint_step_deg = rad_to_deg(peak)
	_expect(peak < deg_to_rad(34), "Discontinuity after exhausting the native step budget")
	crowd.free()


func _compare_frames(slot: Native, poses: Image) -> int:
	# Read back the live agent independently of the retargeting cache.
	var raw: PackedFloat32Array = slot._world.part_frames(slot._actor)
	if raw.size() != 147 or Vector2(raw[0], raw[1]).length() < .08:
		return 0
	var hip := _point(poses, 0, Crowd.HIP_REST)
	_expect(Vector2(hip.x, hip.z).length() < .025, "Native travel added a second horizontal offset")
	var count := 0
	for joint in 13:
		var i: int = Native.MAP[joint] * 7 + 3
		var state := Quaternion(raw[i], raw[i+2], -raw[i+1], raw[i+3]).normalized()
		var bind := Quaternion(slot._rest[i], slot._rest[i+2], -slot._rest[i+1], slot._rest[i+3]).normalized()
		var delta := state * bind.inverse()
		if delta.get_angle() > .02 and delta.angle_to(_rotation(poses, joint, 1)) < .01:
			count += 1
	return count


func _slope() -> void:
	var ramp := StaticBody3D.new()
	var surface := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, .32, 8)
	surface.shape = box
	ramp.add_child(surface)
	var at := Vector3(8, 5, -11)
	ramp.rotation.z = deg_to_rad(13.5)
	var up := ramp.basis.y
	ramp.position = at - up * .16
	_stage.add_child(ramp)
	var crowd := Crowd.new()
	_stage.add_child(crowd)
	crowd.setup_controlled(1, null)
	crowd._people[0].scale = 1.0
	crowd._people[0].width = 1.0
	for axis: Vector3 in [Vector3.LEFT, Vector3.RIGHT]:
		var hit := Reaction.new()
		hit.hit(axis * 7.0)
		var gap := 1.0
		for i in 46:
			await physics_frame
			hit.advance(DT)
			crowd.begin_walkers(DT)
			crowd.draw_walker(0, at, Vector3.FORWARD, 0, 0, 25, hit)
			crowd.finish_walkers(at, DT)
			var poses := crowd._batches._poses
			var left := _point(poses, 9, Native.REST[9], 0)
			var right := _point(poses, 12, Native.REST[12], 0)
			gap = minf(gap, left.distance_to(right))
			var head := _point(poses, 2, Crowd.HEAD_REST, 0)
			_expect(head.dot(up) > .09, "Head below the inclined ground")
			if i == 45:
				var hip := _point(poses, 0, Crowd.HIP_REST, 0)
				_expect(absf((head - hip).dot(up)) < .055, "Body not aligned with incline")
		_expect(gap > .11, "Ankles crossed on a side impact")
	crowd.free()


func _reenter() -> void:
	var initial := _world_ids()
	for i in 3:
		var player := _enter()
		await physics_frame
		player.receive_traffic_impulse(Vector3.RIGHT * 2.2)
		player._move(Vector3.ZERO, false, DT)
		_expect(not player._reaction._native, "A light step borrowed a native actor")
		player.receive_traffic_impulse(Vector3.LEFT * 7.1)
		player._move(Vector3.ZERO, false, DT)
		if _enabled:
			_expect(Native._free.size() == Native.LIMIT - 1, "Missing actor after returning to Game")
		player.free()
		_expect(initial == _world_ids(), "World leak or duplicate initialization on immediate exit")


func _world_ids() -> Array[int]:
	var ids: Array[int] = []
	for world in Native._free:
		ids.append(world.get_instance_id())
	ids.sort()
	return ids


func _rotation(poses: Image, id: int, row: int) -> Quaternion:
	var q := poses.get_pixel(id * 2, row)
	return Quaternion(q.r, q.g, q.b, q.a)


func _point(poses: Image, id: int, rest: Vector3, row := 1) -> Vector3:
	var offset := poses.get_pixel(id * 2 + 1, row)
	return _rotation(poses, id, row) * rest + Vector3(offset.r, offset.g, offset.b)


func _expect(condition: bool, message: String) -> void:
	if not condition and message not in _errors:
		_errors.append(message)
