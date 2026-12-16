extends SceneTree

const Player := preload("res://scripts/game/player/player.gd")
const Air := preload("res://scripts/game/transit/aircraft.gd")
const DT := 1.0 / 60.0
const SPAWN := Transform3D(Basis.IDENTITY, Vector3(0, 0.002, 0))

# Observe exactly what Player sent, then run that command on the real airframe.
class Recorder extends Air:
	var last: Dictionary

	func drive(controls: Dictionary, delta: float) -> void:
		last = controls
		super.drive(controls, delta)


var _player := Player.new()
var _stage := Node3D.new()
var _air: Recorder
var _id := ""
var _rotor := false
var _checks := 0
var _failures: Array[String] = []
var _report := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	_box(Vector3(0, -0.5, 0), Vector3(3000, 1, 6000))
	_stage.add_child(_player)
	_player.set_physics_process(false)
	for id: String in Air.Aircraft.MODELS:
		_id = id
		_air = Recorder.new()
		_air.configure(id)
		_stage.add_child(_air)
		_rotor = _air.flight_info().rotorcraft
		await physics_frame
		await physics_frame
		_reset()
		_entrance()
		_keyboard()
		await _camera()
		_gear_cycle()
		_flight()
		_check(_player.try_exit(), "F after full stop")
		_check(_air._door.target == 1. and _air.is_physics_processing(), "finish opening after leaving pilot seat")
		_check(not _player.vehicle and _player.camera.current and is_equal_approx(_player.camera.fov, 62.0),
			"restore third person on foot")
		_air.free()
	_stage.free()
	for block in 10:
		OS.delay_msec(12)
		await process_frame
	_report.checks = _checks
	_report.errors = _failures
	print("PILOT_INPUT_CHECK ", JSON.stringify(_report))
	quit(0 if _failures.is_empty() else 1)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(_id + " " + label)
		push_error(_failures.back())


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_stage.add_child(body)
	return body


func _reset() -> void:
	_air.reset_at(SPAWN)
	_check(_player.board(_air), "board")


func _ticks(count: int) -> void:
	for i in count:
		_player._physics_process(DT)


func _entrance() -> void:
	const LEAVES := {"aster_sj90": "EntryStairs", "cinder_m1": "Canopy",
			"marisma_h7": "SlidingRescueDoor", "oriole_h3": "DoorLeft"}
	var part: Node3D = _air._parts[LEAVES[_id]]
	var half := roundi(_air._door.duration() / DT * .5)
	var parked := part.transform
	_ticks(half)
	var between := part.transform
	_ticks(half + 2)
	var shut := part.transform
	_check(not parked.is_equal_approx(between) and not between.is_equal_approx(shut)
			and _air._door.amount == 0., "animated closing on entry")
	_tap(KEY_E)
	_ticks(half)
	_check(_air._door.moving() and part.transform.is_equal_approx(between), "E opens along the same path")
	_tap(KEY_E)
	_ticks(half + 2)
	_check(part.transform.is_equal_approx(shut), "reverse an opening door")
	_tap(KEY_G)
	_ticks(1)
	_check(_air.flight_info().gear <= 0.0, "no gear retraction on ground")
	_reset()


func _key(code: Key, down: bool, logical: Key = KEY_NONE, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = logical
	event.echo = echo
	event.pressed = down
	if code == KEY_W:
		event.key_label = "Ц".unicode_at(0) as Key
		event.unicode = "ц".unicode_at(0)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _command(power: float, yaw: float, pitch: float, roll: float, brake: bool, label: String) -> void:
	_ticks(1)
	var expected := {"lift": power if _rotor else 0.0, "throttle": 0.0 if _rotor else power,
		"steer": yaw, "pitch": pitch, "roll": roll, "brake": brake}
	_check(_air.last == expected, "%s got %s" % [label, _air.last])


func _keyboard() -> void:
	_key(KEY_W, true, KEY_Z)
	_key(KEY_D, true)
	_key(KEY_KP_8, true, KEY_UP)
	_key(KEY_KP_6, true, KEY_RIGHT)
	_key(KEY_SPACE, true)
	_command(1, 1, -1, 1, true, "physical keys, NumLock off")
	_key(KEY_W, true, KEY_Z, true)
	_key(KEY_UP, true)
	_key(KEY_RIGHT, true)
	_command(1, 1, -1, 1, true, "aliases and repeat do not double the response")
	_key(KEY_KP_8, false, KEY_UP)
	_key(KEY_KP_6, false, KEY_RIGHT)
	_key(KEY_SPACE, false)
	_command(1, 1, -1, 1, false, "arrows still held")
	for code: Key in [KEY_S, KEY_A, KEY_KP_5, KEY_KP_4]:
		_key(code, true)
	_command(0, 0, 0, 0, false, "opposite inputs cancel")
	_key(KEY_W, false, KEY_Z)
	for code: Key in [KEY_D, KEY_UP, KEY_RIGHT]:
		_key(code, false)
	_command(-1, -1, 1, -1, false, "restore held controls")
	for code: Key in [KEY_S, KEY_A, KEY_KP_5, KEY_KP_4]:
		_key(code, false)
	_tap(KEY_DOWN)
	_tap(KEY_LEFT)
	_command(0, 0, 1, -1, false, "brief taps between ticks")
	_key(KEY_SHIFT, true)
	_command(0, 0, 0, 0, false, "no Shift or stale taps")
	_key(KEY_SHIFT, false)
	_key(KEY_CTRL, true)
	_command(0, 0, 0, 0, false, "no Ctrl")
	_key(KEY_CTRL, false)

	var old_pose := _air.global_transform
	var old_view := _player.camera.global_transform
	_tap(KEY_SPACE)
	_player.enabled = false
	_key(KEY_DOWN, true)
	_tap(KEY_V)
	_ticks(20)
	_check(old_pose == _air.global_transform and old_view == _player.camera.global_transform
		and not _player.first_person, "pause freezes physics and view")
	_player.enabled = true
	_command(0, 0, 0, 0, false, "discard menu and pre-pause input")
	_key(KEY_DOWN, false)
	_key(KEY_A, true)
	_player.camera.turn(Vector2(650, 200), true, false)
	_reset()
	_command(0, 0, 0, 0, false, "reset clears controls")
	_key(KEY_A, false)
	_check(_player.camera.global_basis.z.z > 0.9, "reset restores forward view")


func _camera() -> void:
	var camera := _player.camera
	var info := _air.camera_info()
	var start := camera.global_transform
	var anchor := _air.to_global(info.target)
	var radius := start.origin.distance_to(anchor)
	var wall := _box(Vector3(0, 8, info.distance * 0.72), Vector3(30, 20, 0.2))
	await physics_frame
	_ticks(2)
	_check(camera.global_position.z < wall.position.z - 0.16 and
		camera.global_position.distance_to(anchor) > radius * 0.5, "avoid wall behind tail")
	wall.free()
	_ticks(48)
	_check(camera.global_position.distance_to(start.origin) < 0.02, "recover boom length")
	camera.turn(Vector2(890, -520), true, false)
	_ticks(45)
	_check(camera.global_position.y >= 0.20 and camera.global_position.distance_to(anchor) > radius * 0.97
		and camera.global_basis.z.dot(start.basis.z) < 0.4, "hold free look clear of ground and tail")
	var jump := 0.0
	for tick in 220:
		var before := camera.global_basis.get_rotation_quaternion()
		_ticks(1)
		jump = maxf(jump, before.angle_to(camera.global_basis.get_rotation_quaternion()))
	_check(jump < 0.05 and camera.global_position.distance_to(start.origin) < 0.04, "soft look return")
	_tap(KEY_V)
	_check(_player.first_person and camera.global_position.distance_to(_air.to_global(info.eye)) < 0.001,
		"V seats the camera")
	camera.turn(Vector2(1850, 0), true, true)
	_ticks(1)
	_check(camera.global_basis.z.x < -0.75, "cockpit pan stops at the shoulder")
	_tap(KEY_V)
	_check(not _player.first_person and camera.global_position.distance_to(start.origin) < 0.02,
		"V restores chase")
	if not _rotor:
		_attitude_sweep()
		_recovery()
	_reset()


func _attitude_sweep() -> void:
	# Isolate view singularities from steering. Sweep through *exactly* vertical,
	# inverted and reverse at a known rate, with the same seat and camera.
	var camera := _player.camera
	_air.reset_at(Transform3D(Basis.IDENTITY, Vector3(0, 120, 0)))
	_ticks(1)
	var peak := 0.0
	for cockpit in [false, true]:
		if _player.first_person != cockpit:
			_tap(KEY_V)
		var seat := _air.global_transform.affine_inverse() * camera.global_transform
		for axis: Vector3 in [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP]:
			var stable := true
			for degree in range(1, 361):
				var before := camera.global_basis.get_rotation_quaternion()
				_air.global_basis = Basis(axis, deg_to_rad(degree))
				_air.velocity = -_air.global_basis.z * 70.0
				camera.ride(_air, cockpit, DT)
				var frame := camera.global_basis
				stable = stable and camera.global_transform.is_finite() and is_equal_approx(frame.determinant(), 1.0)
				if cockpit:
					var expected := _air.global_transform * seat
					stable = stable and frame.is_equal_approx(expected.basis) and (
						camera.global_position.distance_to(expected.origin) < 0.001)
				else:
					stable = stable and frame.y.y > 0.35 and absf(frame.x.y) < 0.001
					peak = maxf(peak, before.angle_to(frame.get_rotation_quaternion()))
			_check(stable, "360° axis %s cabin %s" % [axis, cockpit])
	_tap(KEY_V)
	_report[_id + "_max_chase_step_deg"] = rad_to_deg(peak)
	_check(peak < deg_to_rad(3.2), "chase discontinuity")


func _recovery() -> void:
	# Repeat on a live trajectory. Release the stick just before completing
	# each figure, then check the first seconds of camera recovery.
	_reset()
	_key(KEY_W, true)
	_key(KEY_KP_5, true)
	for tick in 720:
		_ticks(1)
		if _air.position.y > 1.5:
			break
	_key(KEY_KP_5, false)
	_key(KEY_W, false)
	_ticks(420)
	var camera := _player.camera
	var peak := 0.0
	for code: Key in [KEY_KP_5, KEY_KP_6]:
		_key(code, true)
		var inverted := false
		var coast := 0
		for tick in 1200:
			var before := camera.global_basis.get_rotation_quaternion()
			_ticks(1)
			peak = maxf(peak, before.angle_to(camera.global_basis.get_rotation_quaternion()))
			if _air.global_basis.y.y < -0.92:
				inverted = true
			var finishing := _air.global_basis.y.y > 0.95 and (code != KEY_KP_5 or _air.global_basis.z.y < 0.02)
			if inverted and finishing and coast == 0:
				_key(code, false)
				coast = 100
			if coast > 0:
				coast -= 1
				if coast == 0:
					break
		_key(code, false)
		var look := -camera.global_basis.z.slide(Vector3.UP).normalized()
		var track := _air.velocity.slide(Vector3.UP).normalized()
		_check(inverted and not _air.grounded and _air.global_basis.y.y > 0.90 and look.dot(track) > 0.98,
			"resume tracking after %s inverted=%s height=%.1f up=%.2f aligned=%.3f" %
			[OS.get_keycode_string(code), inverted, _air.position.y, _air.global_basis.y.y, look.dot(track)])
	_report[_id + "_live_step_deg"] = rad_to_deg(peak)
	_check(peak < deg_to_rad(3.2), "smooth loop and roll recovery")


func _gear_cycle() -> void:
	var stairs: Node3D = _air._parts.get("EntryStairs")
	var stair_pose := stairs.transform if stairs else Transform3D.IDENTITY
	var skid: Node3D = _air._parts.get("SkidLeft")
	var fixed := skid.transform if skid else Transform3D.IDENTITY
	_key(KEY_W, true)
	if not _rotor:
		_key(KEY_KP_5, true)
	_ticks(360 if _rotor else (334 if _id == "aster_sj90" else 196))
	_key(KEY_W, false)
	_key(KEY_KP_5, false)
	_ticks(390)
	_check(not _air.grounded and _air.flight_info().altitude > 12., "climb for gear test")
	_tap(KEY_E)
	_ticks(3)
	_check(_air._door.amount == 0., "entrance locked in flight")
	if skid:
		_tap(KEY_G)
		_ticks(120)
		_check(_air._gear == null and fixed.is_equal_approx(skid.transform), "fixed skids stay attached")
	else:
		_check(_air.flight_info().gear == 1., "automatic retraction")
		for tyre in _air._wheels:
			_check(tyre.position.y > .5 and tyre.visible, "physical wheel inside bay " + str(tyre.name))
		for link in _air._gear._links:
			_check(link.shape.disabled, "no invisible landing strut")
		_tap(KEY_G)
		_ticks(30)
		_check(_air.flight_info().gear > 0. and _air.flight_info().gear < 1., "intermediate extension")
		_ticks(166)
		_check(_air.flight_info().gear == 0., "manual extension stays down")
		for link in _air._gear._links:
			_check(not link.shape.disabled, "extended gear is solid")
		_tap(KEY_G)
		_ticks(190)
		_check(_air.flight_info().gear == 1., "return to automatic retraction")
		if stairs:
			_check(stair_pose.is_equal_approx(stairs.transform), "independent entrance and gear clips")
	_reset()
	_check(_air.flight_info().gear <= 0., "reset returns gear to ground pose")


func _flight() -> void:
	var camera := _player.camera
	var start_fov := camera.fov
	_key(KEY_W, true)
	if not _rotor:
		_key(KEY_KP_5, true)
	for tick in 720:
		_ticks(1)
		if _air.position.y > (14.0 if _rotor else 1.5):
			break
	_check(not _air.grounded and not _player.try_exit() and _air.position.y > 1.0, "takeoff, exit locked")
	if _rotor:
		_key(KEY_W, false)
		_check(Vector2(_air.position.x, _air.position.z).length() < 0.2, "W lifts without forward thrust")
		_key(KEY_UP, true)
		_key(KEY_D, true)
		_ticks(42)
		_key(KEY_D, false)
		_ticks(86)
		_key(KEY_UP, false)
		_check(_air.position.z < -0.5 and _air.global_basis.z.x < -0.08,
			"pitch forward, yaw right %s %s" % [_air.position, _air.global_basis.z])
	else:
		_key(KEY_KP_5, false)
		_ticks(45)
		_key(KEY_W, false)
		_check(_air.position.z < -12.0 and _air.position.y > 2.0, "accelerate and rotate")
	_check(camera.fov > start_fov + 0.04, "speed expands field of view")
	_report[_id + "_altitude_m"] = _air.position.y
	_key(KEY_S, true)
	_key(KEY_SPACE, true)
	if not _rotor:
		_key(KEY_KP_8, true)
		for tick in 180:
			_ticks(1)
			if _air.global_basis.z.y >= 0.1:
				break
		_key(KEY_KP_8, false)
	for tick in 1200:
		_ticks(1)
		if _air.can_exit():
			break
	_key(KEY_S, false)
	_key(KEY_SPACE, false)
	_ticks(90)
	_check(_air.grounded and _air.can_exit() and absf(_air.position.y) < 0.04, "land and stop")
	_check(camera.global_basis.z.y > (0.28 if _rotor else 0.15) and absf(camera.fov - start_fov) < 0.1,
		"see landing surface, restore field of view")
