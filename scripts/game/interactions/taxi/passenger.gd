extends RefCounted

## One customer, owned and advanced by the current fare. No traffic actor,
## steering input, physics body or independent processing in the district.
const Crowd := preload("res://scripts/life/pedestrians.gd")
enum State { WAIT, APPROACH, ENTER, RIDE, EXIT, RETURN, THANK, WALK, DONE }
const SEAT := Vector3(.423, .459, .874)
const FLOOR := .415
const SCALE := .975
const HANDLE := Vector3(.946, .951, 1.284)
var seated := false
var finished := true
var state := State.DONE
var _view: Rider
var _car: Node3D
var _district: Node3D
var _side := 1
var _time := 0.
var _clock := 0.
var _door := Vector3.ZERO
var _kerb := Vector3.ZERO
var _away := Vector3.ZERO
var _start := Vector3.ZERO
var _end := Vector3.ZERO
var _duration := 0.
var _cab_at := Vector3.ZERO
var _driver := Vector3.ZERO
var _wave := 0.
var _focus := 0.


func wait_at(district: Node3D, feet: Vector3, facing: Vector3, identity: String) -> void:
	clear()
	_district = district
	_view = Rider.new()
	district.add_child(_view)
	_view.dress(identity)
	_view.global_position = feet
	_view.rotation.y = atan2(-facing.x, -facing.z)
	finished = false
	_clock = 0.
	_wave = 0.
	_focus = 0.
	_change(State.WAIT)
	advance(0.)


func board(car: Node3D, door: Vector3, side := 1) -> void:
	if state != State.WAIT or not is_instance_valid(car) or not door.is_finite():
		return
	_car = car
	_side = side
	_door = door
	_cab_at = car.global_position
	_walk(State.APPROACH, door)


func leave(district: Node3D, feet: Vector3, away: Vector3, door := Vector3.INF) -> void:
	if not seated or not is_instance_valid(_car) or not feet.is_finite():
		return
	_district = district
	_cab_at = _car.global_position
	_driver = _car.to_global(_car.camera_info().eye)
	_door = door if door.is_finite() else _car.to_global(Vector3(1.42 * _side, 0, .98))
	_kerb = feet
	_away = away
	_change(State.EXIT)


func clear() -> void:
	if is_instance_valid(_view):
		_view.hide()
		_view.queue_free()
	_view = null
	_district = null
	_car = null
	finished = true
	seated = false
	_change(State.DONE)


func _change(next: State) -> void:
	state = next
	_time = 0.


func _walk(next: State, destination: Vector3) -> void:
	_start = _view.global_position
	_end = destination
	_duration = .25 + _start.distance_to(_end) / 1.62
	_change(next)


func _step(delta: float) -> float:
	var edge := minf(.22, _duration * .36)
	var t := minf(_duration, _time)
	var s := t - .5 * edge
	if t < edge:
		s = .5 * t * t / edge
	elif _duration - t < edge:
		s = _duration - edge - .5 * (_duration - t) * (_duration - t) / edge
	var next := _start.lerp(_end, s / (_duration - edge))
	var travel := next - _view.global_position
	_view.global_position = next
	_view.turn(_end - _start, delta)
	_view.phase += travel.length() * TAU / (SCALE * Crowd.WALK_STRIDES[_view.person.look])
	return minf(1., travel.length() / maxf(.001, delta))


func _seat() -> void:
	# The spring node also receives the interpolated presentation pose.
	_view.reparent(_car._rig._sprung, false)
	_view.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SCALE),
			Vector3(SEAT.x * _side, SEAT.y, SEAT.z))
	_view.reset_physics_interpolation()
	seated = true


func _outside() -> void:
	_view.reparent(_district, false)
	_view.global_position = _door
	var facing := _kerb - _door
	_view.rotation.y = atan2(-facing.x, -facing.z)
	_view.reset_physics_interpolation()
	seated = false
	_car = null


func advance(delta: float) -> void:
	if finished:
		return
	var needs_car := seated or state in [State.APPROACH, State.ENTER]
	if not is_instance_valid(_view) or not _view.is_inside_tree() or not is_instance_valid(_district) \
			or (needs_car and (not is_instance_valid(_car) or _car.is_queued_for_deletion() or not _car.is_inside_tree())):
		clear()
		return
	_time += delta
	_clock += delta
	var gait := 0.
	var fade := 0.
	var duck := 0.
	var handle := Vector3.INF
	# The taxi has no independently rigged door. Duck at the outside
	# handle, transfer behind the opaque sill and settle on the cushion.
	# Never drag the customer through the shell or beside a departing cab.
	if (state == State.APPROACH or (state == State.ENTER and not seated) or (state == State.EXIT and seated)) \
			and (_car.global_position.distance_to(_cab_at) > .38 or _car.speed_kmh() > 2.):
		if state == State.EXIT:
			_outside()
			_time = .28
		else:
			_seat()
			_change(State.ENTER)
			_time = .50
	match state:
		State.WAIT:
			var beat := fposmod(_time, 3.75)
			_wave = smoothstep(.08, .55, beat) * (1. - smoothstep(1.61, 2.08, beat))
		State.APPROACH:
			_wave = move_toward(_wave, 0., delta / .34)
			gait = _step(delta)
			if _time >= _duration:
				_change(State.ENTER)
		State.ENTER:
			_wave = 0.
			fade = smoothstep(.31, .49, _time) * (1. - smoothstep(.50, .72, _time))
			if _time < .50:
				_view.turn(-_car.global_basis.x * _side, delta)
				duck = smoothstep(0., .41, _time)
				handle = _view.to_local(_car._rig._sprung.to_global(Vector3(HANDLE.x * _side, HANDLE.y, HANDLE.z)))
			else:
				if not seated:
					_seat()
				duck = 1. - smoothstep(.50, .91, _time)
				if _time >= .91:
					_change(State.RIDE)
		State.EXIT:
			fade = smoothstep(.09, .27, _time) * (1. - smoothstep(.28, .46, _time))
			if _time >= .28 and seated:
				_outside()
			duck = smoothstep(0., .25, _time) * (1. - smoothstep(.28, .62, _time))
			if _time >= .62:
				_walk(State.RETURN, _kerb)
		State.RETURN:
			gait = _step(delta)
			if _time >= _duration:
				_change(State.THANK)
		State.THANK:
			_view.turn(_driver - _view.global_position, delta)
			_wave = smoothstep(.18, .52, _time) * (1. - smoothstep(.73, 1.04, _time))
			if _time >= 1.06:
				_walk(State.WALK, _kerb + _away)
		State.WALK:
			gait = _step(delta)
			fade = smoothstep(_duration - .23, _duration, _time)
			if _time >= _duration:
				clear()
				return
	var turn := clampf(_car.angular_velocity.y, -2., 2.) if seated else 0.
	var answer := 0.
	var watching := false
	if state == State.RIDE:
		answer = smoothstep(.15, .55, _time) * (1. - smoothstep(1.40, 1.94, _time))
		var camera := _view.get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_squared_to(_car.to_global(_car.camera_info().eye)) < .12:
			var toward := camera.global_position.direction_to(_view.to_global(Vector3.UP * 1.10))
			watching = -camera.global_basis.z.dot(toward) > .67
	_focus = move_toward(_focus, 1. if watching else answer, delta * 3.6)
	_view.draw_pose(_clock, gait, _wave, seated, duck, handle, fade, turn, _focus, answer)


class Rider extends Crowd:
	const CUTS := [Cast.Look.BRETON, Cast.Look.CLUB, Cast.Look.VARSITY, Cast.Look.BARISTA, Cast.Look.RUNNER]
	var person := Walker.new()
	var phase := 0.

	func dress(identity: String) -> void:
		name = "SunlinePassenger"
		set_physics_process(false)
		var key := identity.hash()
		person.wear(CUTS[posmod(key, CUTS.size())])
		# These two outfits otherwise include tall tied hair or headgear.
		# Use their shorter Boardwalk cuts both outside and inside the car.
		if person.look == Cast.Look.RUNNER:
			person.haircut = 0
		elif person.look == Cast.Look.BARISTA:
			person.haircut = 1
		person.skin_detail = posmod(key >> 4, 3)
		person.head_shape = posmod(key >> 7, 5)
		person.phase = float(key & 255) * TAU / 256.
		person.close_up = true
		person.scale = 1.
		person.width = 1.
		scale = Vector3.ONE * SCALE
		_batches.setup(self, [person], AABB(Vector3(-.72, -.15, -.88), Vector3(1.44, 2., 1.65)), 1, true)
		_batches.prepare_camera()

	func turn(direction: Vector3, delta: float) -> void:
		if direction.slide(Vector3.UP).length_squared() > .001:
			rotation.y = rotate_toward(rotation.y, atan2(-direction.x, -direction.z), 8.8 * delta)

	func draw_pose(clock: float, pace: float, wave: float, seated: bool, duck: float,
			handle: Vector3, fade: float, yaw: float, focus := 0., answer := 0.) -> void:
		_pose_clock = clock
		person.gait = pace
		person.arm_drive = pace
		person.seated = seated
		person.camera_fade = fade if fade > 0. else -1.
		person.torso_turn = .10 + clampf(-.09 * yaw, -.12, .12) if seated else 0.
		person.express(clock, pace)
		_batches.begin()
		_pose_walker(person, Transform3D.IDENTITY, phase, pace, get_world_3d().direct_space_state, not seated)
		if seated:
			_footwell()
			if focus > 0.:
				_lean(focus)
			var glance := .21 + .29 * sin(clock * 1.23 + person.phase)
			var angle := Quaternion.from_euler(Vector3(-.08 - .32 * duck, glance + .20, -.04 * yaw))
			angle = angle.slerp(Quaternion.from_euler(Vector3(.023, .43, -.025)), focus)
			_batches.blend_joint(2, HEAD_REST, _batches.posed_point(2, HEAD_REST), angle, 1.)
			person.eyes.x -= .10 + .13 * focus
			person.eyes.y -= .18 * focus
			person.smile += .22 * focus
			person.jaw += answer * (.28 + .15 * sin(18. * clock))
		elif duck > 0.:
			_crouch(duck, handle)
		elif wave > 0.:
			_hail(wave)
		_batches.draw(person, Transform3D.IDENTITY, phase, pace, true, false)
		_batches.finish()

	func _lean(weight: float) -> void:
		# Lean forward from the hips to speak past the driver's headrest.
		# Keep the pelvis planted and the hands supported by the thighs.
		var pelvis := _batches.posed_point(0, HIP_REST)
		var chest := pelvis + Quaternion(Vector3.RIGHT, -.33) * (CHEST_REST - HIP_REST)
		var torso := Quaternion(Vector3.RIGHT, -.45) * Quaternion(Vector3.UP, .24)
		_batches.blend_joint(1, CHEST_REST, chest, torso, weight)
		var head := chest + torso * (HEAD_REST - CHEST_REST)
		_batches.blend_joint(2, HEAD_REST, head, _batches.joint_rotation(2), weight)
		for i in 2:
			var mirror := Vector3(i * 2 - 1, 1, 1)
			var id := 3 + 2 * i
			var arm := _batches.posed_point(1, SHOULDER * mirror)
			var wrist := _batches.posed_point(id + 1, WRIST * mirror) + Vector3.FORWARD * .042 * weight
			var bend := Cast.bend(arm, wrist, Vector3(.35 * mirror.x, -.86, .51), .2566, .2476)
			_bone_segment(0, id, SHOULDER * mirror, ELBOW * mirror, arm, bend)
			_bone_segment(0, id + 1, ELBOW * mirror, WRIST * mirror, bend, wrist)

	func _footwell() -> void:
		# The .799 m cushion supports the trousers. Only the ankles move
		# down to meet the .415 m floor. Re-close both legs at the knees.
		for i in 2:
			var mirror := Vector3(i * 2 - 1, 1, 1)
			var leg := 7 + 3*i
			var hip := _batches.posed_point(leg, HIP * mirror)
			var ankle := _batches.posed_point(leg + 2, ANKLE * mirror)
			ankle.y = .100 + (FLOOR - SEAT.y) / SCALE
			var knee := Cast.bend(hip, ankle, Vector3(.09 * mirror.x, 0, -1), .407, .397)
			_bone_segment(0, leg, HIP * mirror, KNEE * mirror, hip, knee)
			_bone_segment(0, leg + 1, KNEE * mirror, ANKLE * mirror, knee, ankle)
			_batches.joint(0, leg + 2, ANKLE * mirror, ankle, _batches.joint_rotation(leg + 2))

	func _support(space: PhysicsDirectSpaceState3D, sole: Vector3) -> Dictionary:
		var at := to_global(sole)
		_foot_ray.from = at + Vector3.UP * .32
		_foot_ray.to = at - Vector3.UP * .37
		_foot_ray.collision_mask = 1
		var hit := space.intersect_ray(_foot_ray)
		if not hit or hit.normal.y < .84:
			return {}
		return {"position": to_local(hit.position), "normal": (global_basis.transposed() * hit.normal).normalized()}

	func _hail(weight: float) -> void:
		var wrist := Vector3(.395 + .061 * sin(13. * _pose_clock), 1.59, -.18)
		var start := _batches.posed_point(5, SHOULDER)
		var elbow := Cast.bend(start, wrist, Vector3(.62, -.93, .26), .2566, .2476)
		var arm := _batches.joint_rotation(5).slerp(Quaternion(_arm_axis, start.direction_to(elbow)), weight)
		var axis := elbow.direction_to(wrist)
		var fore := Quaternion(_forearm_axis, axis)
		var normal := (fore * Vector3.LEFT).slide(axis).normalized()
		fore = Quaternion(axis, normal.signed_angle_to(Vector3.FORWARD.slide(axis).normalized(), axis)) * fore
		var forward := Quaternion(_forearm_axis, Vector3.FORWARD)
		var lift := _batches.joint_rotation(6).slerp(forward, weight)
		_batches.joint(0, 5, SHOULDER, start, arm)
		_batches.joint(0, 6, ELBOW, start + arm * (ELBOW - SHOULDER), lift.slerp(forward.slerp(fore, weight), weight))
		person.smile += .39 * weight
		person.brow += .15 * weight

	func _crouch(weight: float, handle: Vector3) -> void:
		var hips := _batches.joint_rotation(0).slerp(Quaternion(Vector3.RIGHT, -.34), weight)
		var pelvis := _batches.posed_point(0, HIP_REST) + Vector3(0, -.19, .035) * weight
		var chest := pelvis + hips * (CHEST_REST - HIP_REST)
		var torso := _batches.joint_rotation(1).slerp(Quaternion(Vector3.RIGHT, -.59), weight)
		var head := chest + torso * (HEAD_REST - CHEST_REST)
		_batches.joint(0, 0, HIP_REST, pelvis, hips)
		_batches.joint(0, 1, CHEST_REST, chest, torso)
		_batches.joint(0, 2, HEAD_REST, head, _batches.joint_rotation(2).slerp(Quaternion(Vector3.RIGHT, -.39), weight))
		for i in 2:
			var side := float(i * 2 - 1)
			var mirror := Vector3(side, 1., 1.)
			var hip := pelvis + hips * (HIP * mirror - HIP_REST)
			var ankle := _batches.posed_point(9 + i * 3, ANKLE * mirror)
			var knee := Cast.bend(hip, ankle, Vector3(.12 * side, 0, -1), .407, .397)
			_bone_segment(0, 7 + 3*i, HIP * mirror, KNEE * mirror, hip, knee)
			_bone_segment(0, 8 + 3*i, KNEE * mirror, ANKLE * mirror, knee, ankle)
			var start := chest + torso * (SHOULDER * mirror - CHEST_REST)
			var palm := Vector3(.265 * side, .807, -.039)
			var target := handle if handle.is_finite() and handle.x * side > 0 else knee + Vector3(.08 * side, .09, -.12)
			var end := _batches.posed_point(4 + i * 2, palm).lerp(target, weight)
			end = start + (end - start).limit_length(.56)
			var elbow := Cast.bend(start, end, Vector3(.61 * side, -.80, .38), .2566, palm.distance_to(ELBOW*mirror))
			_bone_segment(0, 3 + i * 2, SHOULDER * mirror, ELBOW * mirror, start, elbow)
			_bone_segment(0, 4 + i * 2, ELBOW * mirror, palm, elbow, end)
