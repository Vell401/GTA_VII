extends RefCounted

## A short, local layer on one Boardwalk walker. Keep the route tangent
## independent of the visible turn so traffic never sees a change of lane.
const Cast := preload("res://scripts/life/walker_batches.gd")

var remaining := 0.0
var finished := false
var _yaw: float
var _focus := Vector2.ZERO
var _weight := 0.0
var _reply := -1.0
var _point := Vector3.ZERO
var _distance := 0.0
var _receiving := false


func _init(heading: Vector3) -> void:
	_yaw = atan2(-heading.x, -heading.z)


func answer(seconds: float, point := Vector3.ZERO, receiving := false) -> void:
	remaining = seconds
	_reply = 0.0
	_receiving = receiving
	_point = point.slide(Vector3.UP).normalized()


func turn(heading: Vector3, to_eyes: Vector3, delta: float) -> Vector3:
	remaining = maxf(0.0, remaining - delta)
	var route := atan2(-heading.x, -heading.z)
	var aim := atan2(-to_eyes.x, -to_eyes.z)
	_distance = Vector2(to_eyes.x, to_eyes.z).length()
	_weight = move_toward(_weight, 1.0 if remaining > 0 else 0.0, delta * 5.2)
	if _reply >= 0.0:
		_reply += delta
	# Eyes meet the visitor first. Pivot only as far as the neck needs,
	# then unwind towards the original route when the exchange ends.
	if remaining > 0.0:
		var error := angle_difference(_yaw, aim)
		_yaw = rotate_toward(_yaw, aim - clampf(error, -.34, .34), delta * 6.1 * _weight)
	else:
		_yaw = rotate_toward(_yaw, route, delta * 6.7)
		finished = _weight <= 0.0 and absf(angle_difference(_yaw, route)) < .001
	var pitch := atan2(to_eyes.y, maxf(.45, _distance))
	var look := Vector2(clampf(angle_difference(_yaw, aim), -.98, .98), clampf(pitch, -.33, .33))
	_focus = _focus.lerp(look, 1.0 - exp(-13.0 * delta))
	return Vector3.FORWARD.rotated(Vector3.UP, _yaw)


func pose(rig: Cast, person: Cast.Appearance) -> void:
	var nod := smoothstep(.16, .40, _reply) * (1.0 - smoothstep(.42, .78, _reply))
	var gesture := smoothstep(.26, .62, _reply) * (1.0 - smoothstep(.93, 1.42, _reply)) * _weight
	var point := _point.rotated(Vector3.UP, -_yaw)
	var point_yaw := atan2(-point.x, -point.z) if not point.is_zero_approx() else 0.0
	var head := _focus * .77 + Vector2(0, -.125 * nod)
	if _receiving:
		head.y -= .27 * gesture
		gesture = smoothstep(.14, .51, _reply) * _weight
	if not point.is_zero_approx():
		head.x = lerpf(head.x, clampf(point_yaw, -.95, .95), .75 * gesture)
	var look := Quaternion(Vector3.UP, head.x) * Quaternion(Vector3.RIGHT, head.y)
	rig.blend_joint(2, Cast.HEAD_REST, rig.posed_point(2, Cast.HEAD_REST), look, _weight)
	if person.close_up:
		var eyes := Vector2(head.x - _focus.x, _focus.y - head.y)
		person.eyes = person.eyes.lerp(eyes.limit_length(.25), _weight)
		person.brow += .13 * nod * _weight
		person.smile += (.53 if _receiving else .27) * _weight
		if _reply >= .10:
			var beat := .35 + .16 * sin(21.3 * _reply) + .09 * cos(13.5 * _reply)
			person.jaw += beat * _weight * smoothstep(0., .3, remaining)
	# Leave the basket and the messenger strap in their owner's hands.
	# A place behind the speaker gets a glance over the shoulder instead.
	if gesture <= 0.0 or absf(point_yaw) > 1.82 or _distance < .95 or person.prop >= 0:
		return
	var left := point.x < -.02 if not point.is_zero_approx() else person.look == Cast.Look.COURIER
	if (left and person.look == Cast.Look.MARKET) or (not left and person.look == Cast.Look.COURIER):
		return
	_hand(rig, left, point, gesture)


func _hand(rig: Cast, left: bool, point: Vector3, weight: float) -> void:
	var id := 3 if left else 5
	var side := -1.0 if left else 1.0
	var shoulder := Vector3(side * .193, 1.372, .001)
	var elbow := Vector3(side * .254, 1.123, .010)
	var wrist := Vector3(side * .286, .880, -.025)
	var start := rig.posed_point(id, shoulder)
	var target := start + point * .47 + Vector3.DOWN * .08
	if _receiving:
		var take := Vector3(side * .18, 1.24, -.47)
		target = take.lerp(Vector3(side * .23, 1.14, -.31), smoothstep(.60, 1.35, _reply))
	elif point.is_zero_approx():
		target = Vector3(side * (.39 + .038 * sin(13. * _reply)), 1.50, -.20)
	var hand := rig.posed_point(id + 1, wrist).lerp(target, weight)
	hand.z -= .24 * weight * (1.0 - weight)
	hand = start + (hand - start).limit_length(.501)
	var middle := Cast.bend(start, hand, Vector3(.54 * side, -.84, .23), .256, .248)
	var upper := Quaternion(shoulder.direction_to(elbow), start.direction_to(middle))
	var lower := Quaternion(elbow.direction_to(wrist), middle.direction_to(hand))
	rig.blend_joint(id, shoulder, start, upper, weight)
	rig.blend_joint(id + 1, elbow, middle, lower, weight)
