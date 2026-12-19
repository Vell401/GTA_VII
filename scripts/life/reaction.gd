extends RefCounted

## One contact clock for both the playable walker and route walkers.
## CityMotion can advance it even while the figure is outside the camera.
const Cast := preload("res://scripts/life/walker_batches.gd")
const NativeFall := preload("res://scripts/life/native_fall.gd")
const FALL_SPEED := 4.0
const IMPACT := .46
const GET_UP := 1.80
const END := 2.0

var active := false
var locked := false
var age := 0.0
var _direction := Vector3.ZERO
var _strength := 0.0
var _fall := false
var _landed := false
var _back := 0.0
var _lead := 0.0
var _speed := 0.0
var _native: NativeFall


func hit(delta_v: Vector3) -> void:
	var kick := delta_v.slide(Vector3.UP)
	var speed := kick.length()
	# Persistent contact may still move the capsule. It must not repeatedly
	# restart the fall or hold a pedestrian in the first frame of a flinch.
	if speed < .6 or locked or (active and speed < FALL_SPEED):
		return
	active = true
	age = 0.0
	_direction = kick / speed
	_speed = speed
	_strength = smoothstep(.4, 5.2, speed)
	_fall = speed >= FALL_SPEED
	_landed = false
	locked = _fall
	_back = 0.0


func advance(delta: float) -> void:
	if not active:
		return
	age += delta
	locked = _fall and age < GET_UP
	active = age < (END if _fall else .61)
	if _native and age >= NativeFall.FINISH:
		release_native()


func release_native() -> void:
	if _native:
		_native.close()
		_native = null


func take_landing() -> bool:
	if not locked or age < IMPACT or _landed:
		return false
	_landed = true
	return true


func _drop() -> float:
	# The hips fall roughly one metre under gravity, then rebound once.
	var time := minf(1.0, age / IMPACT)
	var rebound := sin(PI * clampf((age - IMPACT) / .16, 0.0, 1.0))
	return time * time - rebound * .053 - .25 * smoothstep(1.08, 1.42, age) - .75 * smoothstep(1.35, 1.90, age)


func eye_drop() -> float:
	if not active:
		return 0.0
	if _fall:
		return 1.22 * (.48 * _drop() + .52 * smoothstep(.08, .55, age) * (1.0 - smoothstep(.93, 1.7, age)))
	return .09 * _strength * smoothstep(0.0, .13, age) * (1.0 - smoothstep(.17, .55, age))


## The regular gait has already supplied this row. Only a reacting person
## needs a second pose, and the same 13 joints drive clothes, hair and bags.
func pose(rig: Cast, world: Transform3D, space: PhysicsDirectSpaceState3D,
		batch_pose := Transform3D.IDENTITY, distance_sq := 0.0) -> void:
	var local := world.basis.orthonormalized().transposed()
	var direction := local * _direction
	if _back == 0.0:
		_back = 1.0 if direction.z >= 0.0 else -1.0
		_lead = 1.0 if direction.x >= 0.0 else -1.0
		if _fall and age < .065 and distance_sq < NativeFall.NEAR * NativeFall.NEAR:
			var slot := NativeFall.new()
			if slot.start(direction * _speed):
				_native = slot
	var frame := Quaternion.IDENTITY
	var weight := smoothstep(0.0, .135, age)
	var room := 1.0
	var reach := 1.0
	var pelvis := Cast.HIP_REST
	var hips := Quaternion.IDENTITY
	var torso := Quaternion.IDENTITY
	var look := Quaternion.IDENTITY
	if _fall:
		weight *= 1.0 - smoothstep(1.68, END, age)
		var yaw := atan2(direction.x * _back, direction.z * _back)
		var turn := smoothstep(.01, .53, age) * (1.0 - smoothstep(1.20, 1.79, age))
		frame = Quaternion(Vector3.UP, yaw * turn)
		var drop := _drop()
		pelvis.y -= .745 * drop
		var press := smoothstep(.95, 1.45, age)
		var stand := smoothstep(1.36, 1.90, age)
		var pitch := _back * 1.565 * smoothstep(.025, .48, age)
		var lean := _back * 1.57 * smoothstep(.075, .54, age)
		# Sit against a wall if there isn't room to lie flat. On sloped
		# pavements align the back with the surface under the pelvis.
		var feet := world.origin
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				feet + Vector3.UP * .32, feet - Vector3.UP * .36, 1))
		if not floor_hit.is_empty() and floor_hit.normal.y > .65:
			var slope := Quaternion(Vector3.UP, (local * Vector3(floor_hit.normal)).normalized())
			frame = Quaternion.IDENTITY.slerp(slope, drop) * frame
		var origin := feet + Vector3.UP * .32
		room = _clearance(space, origin, _direction, world.basis.y.length())
		reach = _clearance(space, origin, -_direction, world.basis.y.length())
		var limit := asin(clampf((room - .14) / .84, 0.0, 1.0))
		pitch = clampf(pitch, -limit, limit)
		lean = clampf(lean, -limit, limit)
		hips = Quaternion(Vector3.RIGHT, lerpf(pitch, -.42, press) * (1.0 - stand))
		torso = Quaternion(Vector3.RIGHT, lerpf(lean, -.83, press) * (1.0 - stand))
		torso *= Quaternion(Vector3.BACK, .16 * _lead * turn)
		look = torso * Quaternion(Vector3.UP, _lead * turn * (.44 if _back > 0 else 1.18))
		look *= Quaternion(Vector3.RIGHT, -.28 * (1.0 - smoothstep(.24, .56, age)) + .15 * (press - stand))
	else:
		weight *= (.38 + .62 * _strength) * (1.0 - smoothstep(.22, .61, age))
		pelvis += direction * .065 - Vector3.UP * .094
		var axis := Vector3.UP.cross(direction).normalized()
		hips = Quaternion(axis, .15)
		torso = Quaternion(axis, lerpf(.34, -.15, smoothstep(.13, .40, age)))
		look = Quaternion(axis, lerpf(-.18, .16, smoothstep(.07, .27, age)))
	var chest := pelvis + hips * (Cast.CHEST_REST - Cast.HIP_REST)
	var head := chest + torso * (Cast.HEAD_REST - Cast.CHEST_REST)
	rig.blend_joint(0, Cast.HIP_REST, frame * pelvis, frame * hips, weight)
	rig.blend_joint(1, Cast.CHEST_REST, frame * chest, frame * torso, weight)
	rig.blend_joint(2, Cast.HEAD_REST, frame * head, frame * look, weight)
	for i in 2:
		var side := float(i * 2 - 1)
		var hip := pelvis + hips * Vector3(side * .09, 0, 0)
		var shoulder := chest + torso * (Vector3(side * .193, 1.372, .001) - Cast.CHEST_REST)
		_leg(rig, frame, weight, i, hip, direction, reach)
		_arm(rig, frame, weight, i, shoulder, torso)
	if _native:
		if distance_sq >= NativeFall.FAR * NativeFall.FAR:
			release_native()
		else:
			_native.apply(rig, age, room, reach, Quaternion(Vector3.UP, frame * Vector3.UP), distance_sq)
	for i in 2:
		var side := float(i * 2 - 1)
		# Reuse the two sole shadows beneath the back or chest while down.
		var down := _fall and age > .39 and age < 1.27
		var point := rig.posed_point(i, Cast.HIP_REST if i == 0 else Cast.CHEST_REST + Vector3.UP * .12) if down else \
				rig.posed_point(9 + i * 3, Vector3(side * .09, 0, -.026))
		var up := frame * Vector3.UP
		var lift := maxf(0.0, point.dot(up) - (.15 if down else 0.0))
		if lift < .20:
			var size := batch_pose.basis.y.length() * (1.76 if down else 1.0)
			rig.shoe_contact(batch_pose * point.slide(up), (batch_pose.basis * up).normalized(),
					batch_pose.basis * (frame * Vector3.BACK), size, lift)


static func _clearance(space: PhysicsDirectSpaceState3D, origin: Vector3, direction: Vector3, scale_y: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + direction * scale_y, 3))
	if hit.is_empty() or hit.normal.y > .65:
		return 1.0
	return origin.distance_to(hit.position) / scale_y


func _leg(rig: Cast, frame: Quaternion, weight: float, index: int, hip: Vector3,
		direction: Vector3, reach: float) -> void:
	var side := float(index * 2 - 1)
	var lead := side == _lead
	var ankle := Vector3(side * .13, .105, side * .06)
	var pitch := 0.0
	if _fall:
		# Let the feet trail the hips, then plant one sole ahead of the
		# other. The trailing leg remains bent through the push off.
		var offset := 0.0 if lead else .17
		var sweep := smoothstep(.07, .48, age) * (1.0 - smoothstep(.84 + offset, 1.27 + offset, age))
		var kick := sin(PI * clampf((age - .08 - offset * .5) / .55, 0.0, 1.0))
		var span := .765 if _back < 0.0 else (.72 if lead else .62)
		if _back > 0:
			ankle.z -= (.23 if lead else .10) * (1.0 - smoothstep(1.20, 1.63, age)) * smoothstep(.82, 1.07, age)
		ankle.z = lerpf(ankle.z, -_back * minf(span, maxf(.18, reach - .10)), sweep)
		ankle.x += side * sweep * (.07 if lead else .025)
		pitch = _back * 1.41 * sweep * (1.0 - smoothstep(.88 + offset, 1.16 + offset, age))
		var sole := .099 if pitch > 0 else -.19
		ankle.y += (.21 if lead else .08) * kick + maxf(0.0, sole * sin(pitch) - .10 * (1.0 - cos(pitch)))
	elif lead:
		ankle += direction * .32 * smoothstep(.01, .25, age)
		ankle.y += .135 * sin(PI * clampf(age / .25, 0.0, 1.0))
	ankle = hip + (ankle - hip).limit_length(.803)
	var axis := ankle - hip
	var knee := _bend(hip, ankle, Vector3(side * .15, -axis.z, axis.y), .407, .397, side)
	var id := 7 + index * 3
	var a := Cast.HIP_REST + Vector3.RIGHT * side * .09
	var b := Vector3(side * .095, .50, -.022)
	var c := Vector3(side * .09, .105, .018)
	_segment(rig, frame, weight, id, a, b, hip, knee)
	_segment(rig, frame, weight, id + 1, b, c, knee, ankle)
	rig.blend_joint(id + 2, c, frame * ankle, frame * Quaternion(Vector3.RIGHT, pitch), weight)


func _arm(rig: Cast, frame: Quaternion, weight: float, index: int, shoulder: Vector3, torso: Quaternion) -> void:
	var side := float(index * 2 - 1)
	var lead := side == _lead
	var hand := shoulder + torso * Vector3(side * .18, .025 if lead else -.14, -.35)
	var hint := torso * Vector3(side * .76, -.86, .4)
	if _fall:
		var release := .86 if lead else 1.25
		var brace := smoothstep(.21, .53, age) * (1.0 - smoothstep(release, release + .35, age))
		var support := Vector3(side * .37, .14, -.39 if lead else -.56)
		if _back > 0:
			support = Vector3(side * .47, .12, .29 if lead else .14)
			if not lead:
				support = support.lerp(Vector3(side * .29, .12, .34), smoothstep(.85, 1.13, age))
			var elbow_out := smoothstep(.15, .37, age) * (1.0 - smoothstep(1.18, 1.50, age))
			hint = hint.lerp(Vector3(side * .85, -.46, .92), elbow_out)
		hand = hand.lerp(support, brace)
		hand.y = maxf(hand.y, .12)
	hand = shoulder + (hand - shoulder).limit_length(.502)
	var elbow := _bend(shoulder, hand, hint, .256, .248, side)
	var id := 3 + index * 2
	var a := Vector3(side * .193, 1.372, .001)
	var b := Vector3(side * .254, 1.123, .010)
	var c := Vector3(side * .286, .880, -.025)
	_segment(rig, frame, weight, id, a, b, shoulder, elbow)
	_segment(rig, frame, weight, id + 1, b, c, elbow, hand)


## Swivel around the line joining the two endpoints when an elbow or
## knee meets the ground. Both bone lengths stay fixed.
static func _bend(start: Vector3, end: Vector3, hint: Vector3, upper: float, lower: float, side: float) -> Vector3:
	var middle := Cast.bend(start, end, hint, upper, lower)
	if middle.y >= .08:
		return middle
	var axis := start.direction_to(end)
	var center := start + axis * axis.dot(middle - start)
	var radius := middle.distance_to(center)
	var up := Vector3.UP.slide(axis).normalized()
	var across := axis.cross(up)
	if across.x * side < 0.0:
		across = -across
	var lift := clampf((.08 - center.y) / maxf(.001, up.y), -radius, radius)
	return center + up * lift + across * sqrt(maxf(0.0, radius * radius - lift * lift))


static func _segment(rig: Cast, frame: Quaternion, weight: float, id: int,
		a: Vector3, b: Vector3, start: Vector3, end: Vector3) -> void:
	var turn := Quaternion((b - a).normalized(), (end - start).normalized())
	rig.blend_joint(id, a, frame * start, frame * turn, weight)
