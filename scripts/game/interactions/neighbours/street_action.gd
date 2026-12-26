extends RefCounted

## Walk to an already tested standing spot with ordinary locomotion. The
## capsule never enters the bench. Only the hips move back onto the seat.
const Cast := preload("res://scripts/life/walker_batches.gd")
const NOZZLE := Vector3(-.251, .861, -.111)
const SIP := Vector3(-.251, .93, -.039)

var exit: Dictionary
var weight := 0.0
var finished := false
var drunk := false
var eye_offset := Vector3.ZERO
var _owner: Node3D
var _anchor: Vector3
var _landing: Vector3
var _heading: float
var _leg_offset: float
var _approach := true
var _leaving := false
var _elapsed := 0.0
var _progress := 0.0
var _drinking := false
var _sip := 0.0
var _jet: CPUParticles3D


func _init(target: Dictionary, place: Dictionary) -> void:
	_owner = target.owner
	_anchor = place.anchor
	_landing = place.landing
	_drinking = target.quick == "drink"
	var facing: Vector3 = -place.front if _drinking else place.front
	_heading = atan2(-facing.x, -facing.z)
	_leg_offset = clampf((_landing - _anchor).dot(place.front) - .535, .07, .19)
	exit = {"id": target.id + ".leave", "title": target.title, "kind": target.kind,
			"hint": "Отойти" if _drinking else "Встать", "quick": "stop" if _drinking else "stand",
			"point": _anchor}


func rise() -> void:
	_leaving = true
	if is_instance_valid(_jet):
		_jet.emitting = false


func finish() -> void:
	if is_instance_valid(_jet):
		_jet.queue_free()


## The slanted bubbler sends a short arc back into the side basin.
## Allocate a single particle emitter only while the valve is pressed.
func _flow() -> void:
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(.62, .91, 1., .64)
	var drop := QuadMesh.new()
	drop.size = Vector2(.009, .011)
	drop.material = material
	_jet = CPUParticles3D.new()
	_jet.name = "Bubbler"
	_jet.mesh = drop
	_jet.position = NOZZLE
	_jet.local_coords = true
	_jet.direction = Vector3(0, .854, .520)
	_jet.spread = .68
	_jet.gravity = Vector3.DOWN * 9.81
	_jet.initial_velocity_min = 1.33
	_jet.initial_velocity_max = 1.36
	_jet.lifetime = .29
	_jet.amount = 56
	_owner.add_child(_jet)


func advance(player, intent: Vector3, delta: float) -> Vector3:
	_elapsed += delta
	var gap: Vector3 = (_landing - player.global_position).slide(Vector3.UP)
	if not is_instance_valid(_owner) or not _owner.is_visible_in_tree() or not player.can_interact() \
			or player._reaction.active or (not _approach and gap.length_squared() > .15 * .15):
		finished = true
		return Vector3.ZERO
	if (_elapsed > .2 and not intent.is_zero_approx()) or player._jump > 0.0:
		rise()
	if _leaving:
		_progress = maxf(0.0, _progress - delta / .48)
		finished = _progress == 0.0
		weight = smoothstep(0.0, 1.0, _progress)
		return Vector3.ZERO
	if _approach:
		if _elapsed > 1.6:
			# A moving chassis or passer-by can cut in during the approach.
			finished = true
			return Vector3.ZERO
		if gap.length_squared() > .05 * .05:
			return (gap * 6.5).limit_length()
		player.velocity = Vector3.ZERO
		_approach = false
	var avatar: Node3D = player._avatar
	avatar.rotation.y = rotate_toward(avatar.rotation.y, _heading, 8.0 * delta)
	if player.first_person and _progress < .4:
		player.camera.heading = rotate_toward(player.camera.heading, _heading, 8.0 * delta)
		if not _drinking:
			player.camera._pitch = move_toward(player.camera._pitch, -.08, delta * 1.5)
	if absf(angle_difference(avatar.rotation.y, _heading)) < .04:
		_progress = minf(1.0, _progress + delta / .60)
		weight = smoothstep(0.0, 1.0, _progress)
		if _drinking and weight >= .63 and not _jet:
			_flow()
		if _drinking and _progress >= 1.0:
			_sip += delta
			if _sip >= .85:
				drunk = true
				player.sprint_bonus_left = maxf(player.sprint_bonus_left, 15.)
				rise()
	return Vector3.ZERO


func foot(step: Vector3, side: float) -> Vector3:
	if _drinking:
		return step.lerp(Vector3(side * .15, .105, side * .058), weight)
	return step.lerp(Vector3(side * .128, .105, _leg_offset + side * .044), weight)


## Reuse the avatar's measured feet, wardrobe and sole shadows. Closing
## each chain with the same two-bone solver keeps the shoes on sloping
## pavement as the pelvis transfers its weight onto the slats.
func pose(avatar) -> void:
	var rig: Cast = avatar._rig
	var shift := 4.0 * weight * (1.0 - weight)
	var breath := sin(avatar._clock * 1.7)
	var hips_goal := Quaternion(Vector3.RIGHT, -.065)
	var pelvis_goal: Vector3 = avatar.to_local(_anchor + Vector3.UP * .078)
	var lean := -.15 - .39 * shift + .017 * breath
	var look := Quaternion(Vector3.UP, .20 * sin(avatar._clock * .64))
	look *= Quaternion(Vector3.RIGHT, -.06 * shift - .018 + .02 * breath)
	if _drinking:
		# Solve back from the lip contact rather than assigning a fixed
		# pelvis height to every fountain on a sloping or scaled site.
		look = Quaternion(Vector3.RIGHT, -1.08)
		lean = -1.31
		hips_goal = Quaternion(Vector3.RIGHT, -.84)
		pelvis_goal = avatar.to_local(_owner.to_global(SIP)) - look * Vector3(0, .04, -.11) \
				- Quaternion(Vector3.RIGHT, lean) * (Cast.HEAD_REST - Cast.CHEST_REST) \
				- hips_goal * (Cast.CHEST_REST - Cast.HIP_REST)
		pelvis_goal.y = clampf(pelvis_goal.y, .64, .89)
	var hips := rig.joint_rotation(0).slerp(hips_goal, weight)
	var pelvis := rig.posed_point(0, Cast.HIP_REST).lerp(pelvis_goal, weight)
	var chest := pelvis + hips * (Cast.CHEST_REST - Cast.HIP_REST)
	chest.y += .003 * breath
	var torso := rig.joint_rotation(1).slerp(Quaternion(Vector3.RIGHT, lean), weight)
	var head := chest + torso * (Cast.HEAD_REST - Cast.CHEST_REST)
	rig.joint(0, 0, Cast.HIP_REST, pelvis, hips)
	rig.joint(0, 1, Cast.CHEST_REST, chest, torso)
	rig.joint(0, 2, Cast.HEAD_REST, head, rig.joint_rotation(2).slerp(look, weight))
	for i in 2:
		var side := float(i * 2 - 1)
		var hip := Cast.HIP_REST + Vector3.RIGHT * .09 * side
		var knee := Vector3(.095 * side, .5, -.022)
		var ankle := Vector3(.09 * side, .105, .018)
		var start := pelvis + hips * (hip - Cast.HIP_REST)
		var shoe: Vector3 = avatar._ankles[i]
		var bend := Cast.bend(start, shoe, Vector3(side * .14, 0, -1), .407, .397)
		avatar._segment(7 + i * 3, hip, knee, start, bend)
		avatar._segment(8 + i * 3, knee, ankle, bend, shoe)
		_arm(avatar, rig, side, i, chest, torso, bend)
	eye_offset = avatar.global_basis * (head - Cast.HEAD_REST)


func _arm(avatar, rig: Cast, side: float, index: int, chest: Vector3, torso: Quaternion, knee: Vector3) -> void:
	var shoulder := Vector3(.193 * side, 1.372, .001)
	var elbow := Vector3(.254 * side, 1.123, .010)
	var wrist := Vector3(.286 * side, .880, -.025)
	var id := 3 + index * 2
	var start := chest + torso * (shoulder - Cast.CHEST_REST)
	var goal := knee + Vector3(0, .108, .03)
	if _drinking and index == 0:
		goal = avatar.to_local(_owner.to_global(Vector3(-.116, .727, -.192)))
	var hand := rig.posed_point(id + 1, wrist).lerp(goal, weight)
	hand = start + (hand - start).limit_length(.501)
	var bend := Cast.bend(start, hand, Vector3(.48 * side, -.80, .55), .256, .248)
	avatar._segment(id, shoulder, elbow, start, bend)
	avatar._segment(id + 1, elbow, wrist, bend, hand, -.28 * side)
