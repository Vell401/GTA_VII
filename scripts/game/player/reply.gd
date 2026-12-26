extends RefCounted

## One short answer on Boardwalk's own face and arm. The world-space
## attachment is sampled before the pose row is uploaded to the GPU.
const Cast := preload("res://scripts/life/walker_batches.gd")
const RELEASE := .54
var offering := false
var beside_box := false
var age := 0.
var palm := Vector3.INF
var receiver := Vector3.INF
var hold := Basis.IDENTITY
var _avatar: Node3D
var _at: Vector3
var _receiver_left := false


func _init(avatar: Node3D, at: Vector3, gift := false, takes_left := false) -> void:
	_avatar = avatar
	_at = at
	offering = gift
	beside_box = gift and avatar.hands.box != null
	_receiver_left = takes_left


func visible() -> bool:
	return is_instance_valid(_avatar) and _avatar.reply == self and _avatar.is_visible_in_tree() \
			and not _avatar._shadow_only and palm.is_finite()


func advance(speed: float, delta: float) -> bool:
	age += delta
	if age > 1.17 or _avatar.street_pose:
		return false
	# Only a stationary visitor turns in place. Walking, the capsule and
	# the camera retain their ordinary controls throughout an exchange.
	if speed < .12 and age < .56:
		var gap := _at - _avatar.global_position
		var yaw := atan2(-gap.x, -gap.z)
		_avatar.rotation.y = rotate_toward(_avatar.rotation.y, yaw, 7.6 * delta)
	return true


func reach() -> float:
	return smoothstep(.16, RELEASE, age) * (1. - smoothstep(.66, 1.04, age))


func arm_side(outfit: int) -> float:
	var left := outfit == Cast.Look.COURIER or (offering and not _receiver_left and outfit != Cast.Look.MARKET)
	return -1. if left else 1.


func pose(person: Cast.Appearance, carrying: bool) -> void:
	var rig: Cast = _avatar._rig
	var focus := smoothstep(0., .18, age) * (1. - smoothstep(.76, 1.17, age))
	var nod := smoothstep(.06, .25, age) * (1. - smoothstep(.27, .53, age))
	var head := rig.posed_point(2, Cast.HEAD_REST)
	var gap := _avatar.to_local(_at) - head
	var yaw := clampf(atan2(-gap.x, -gap.z), -.74, .74)
	var pitch := clampf(atan2(gap.y - .1, maxf(.45, gap.slide(Vector3.UP).length())), -.32, .30)
	var look := Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch - .15 * nod)
	rig.blend_joint(2, Cast.HEAD_REST, head, look, focus)
	person.smile += .38 * focus
	person.brow += .13 * nod
	# With both hands supporting a delivery, acknowledge a greeting with
	# the nod alone. A personal gift can still be passed beside the box.
	if carrying and not offering:
		return
	_arm(rig, person.look, arm_side(person.look), carrying)


func _arm(rig: Cast, outfit: int, side: float, carrying: bool) -> void:
	var id := 3 if side < 0 else 5
	var shoulder := Vector3(.193 * side, 1.372, .001)
	var elbow := Vector3(.254 * side, 1.123, .010)
	var end := Vector3(.286 * side, .880, -.025)
	var lift := smoothstep(.02, .38, age) * (1. - smoothstep(.70, 1.08, age))
	var swing := sin(15. * (age - .30))
	var goal := Vector3(side * (.38 + .06 * swing), 1.50 + .015 * swing, -.21)
	if offering:
		var width := .277 if outfit == Cast.Look.VISITOR else .253
		end = Vector3(side * width, .815, -.042)
		goal = Vector3(.21 * side, 1.21, -.54)
		if receiver.is_finite():
			var meet := _avatar.to_local(receiver) + Vector3(0, -.015, .062)
			meet.x = side * clampf(side * meet.x, -.05, .36)
			meet.y = clampf(meet.y, 1.04, 1.37)
			meet.z = clampf(meet.z, -.59, -.35)
			goal = goal.lerp(meet, smoothstep(.27, RELEASE, age))
		if carrying:
			goal = Vector3(side * .46, 1.23, -.34).lerp(Vector3(side * .39, 1.31, -.51), reach())
		else:
			goal = Vector3(side * .36, 1.08, -.30).lerp(goal, smoothstep(.16, RELEASE, age))
	var start := rig.posed_point(id, shoulder)
	var upper := shoulder.distance_to(elbow)
	var lower := elbow.distance_to(end)
	goal = start + (goal - start).limit_length(upper + lower - .004)
	var middle := Cast.bend(start, goal, Vector3(.68 * side, -.84, .23), upper, lower)
	var axis := middle.direction_to(goal)
	var fore := Quaternion(elbow.direction_to(end), axis)
	if not offering:
		# Present the palm to the neighbour, with the thumb to the inside.
		var normal := (fore * Vector3.LEFT * side).slide(axis).normalized()
		var face := Vector3.FORWARD.slide(axis).normalized()
		fore = Quaternion(axis, normal.signed_angle_to(face, axis)) * fore
	# Keep both ends of the elbow together while blending out the gait.
	var arm := Quaternion(shoulder.direction_to(elbow), start.direction_to(middle))
	arm = rig.joint_rotation(id).slerp(arm, lift).normalized()
	var previous := rig.joint_rotation(id + 1)
	if offering:
		fore = previous.slerp(fore, lift)
	else:
		# A swinging arm can be more than half a turn from the raised
		# palm. Pass in front on both arcs, even when the stride changes.
		var forward := Quaternion(elbow.direction_to(end), Vector3.FORWARD)
		previous = previous.slerp(forward, lift)
		fore = previous.slerp(forward.slerp(fore, lift), lift)
	middle = start + arm * (elbow - shoulder)
	rig.joint(0, id, shoulder, start, arm)
	fore = fore.normalized()
	rig.joint(0, id + 1, elbow, middle, fore)
	if offering:
		palm = _avatar.to_global(middle + fore * (end - elbow))
		hold = _avatar.global_basis.orthonormalized() * Basis(Vector3.UP, PI)
		hold *= Basis(Vector3.FORWARD, -.24 * side) * Basis(Vector3.RIGHT, .19)
