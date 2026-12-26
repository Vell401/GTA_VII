extends MeshInstance3D

## tools/game/interactions/gestures/bake_cups.gd extracts these two small
## meshes. Taking a drink needs neither disk access nor the Suntrail scene.
const Cast := preload("res://scripts/life/walker_batches.gd")
const Look := Cast.Look
const TAKEAWAY := preload("res://assets/people/boardwalk_takeaway.res")
const LIRIO := preload("res://assets/people/lirio_mug.res")
const DURATION := 1.84
var reusable := false
var age := 0.


func _init(personal: bool) -> void:
	reusable = personal
	name = "LirioMug" if reusable else "Takeaway"
	mesh = LIRIO if reusable else TAKEAWAY
	hide()


func visibility(shadow_only: bool) -> void:
	visible = not shadow_only and age > .16 and age < 1.66


func pose(avatar, person: Cast.Appearance) -> void:
	visibility(avatar._shadow_only)
	var rig: Cast = avatar._rig
	var weight := smoothstep(0., .29, age) * (1. - smoothstep(1.54, DURATION, age))
	var raise := smoothstep(.22, .72, age) * (1. - smoothstep(1.10, 1.56, age))
	var sip := smoothstep(.61, .83, age) * (1. - smoothstep(1.06, 1.24, age))
	var side := -1. if person.look == Look.COURIER else 1.
	var glance := Quaternion(Vector3.RIGHT, -.12 + .14 * raise + .072 * sip)
	glance *= Quaternion(Vector3.UP, -.082 * side * (1. - raise))
	rig.blend_joint(2, Cast.HEAD_REST, rig.posed_point(2, Cast.HEAD_REST), glance, weight)
	person.eyes.y -= .15 * weight
	person.purse = lerpf(person.purse, .88, sip)
	person.jaw *= 1. - sip
	person.smile *= 1. - sip
	person.squint += .19 * sip
	# Tilt about the point where the near rim meets the lower lip.
	# Only the wearer changes width when a different build is selected.
	var rim := Vector3(0, .054, .046) if reusable else Vector3(0, .073, .038)
	var frame := Basis(Quaternion.IDENTITY.slerp(rig.joint_rotation(2), raise))
	frame *= Basis(Vector3.RIGHT, .36 * raise + .12 * sip)
	frame = frame.scaled(avatar.scale.inverse())
	var lip := rig.posed_point(2, Vector3(.003 * side, 1.512, -.130))
	var lower := rig.posed_point(1, Cast.CHEST_REST) + Vector3(.205 * side, -.013, -.301)
	var center := lower.lerp(lip - frame * rim, raise)
	center += Vector3(.04 * side, 0, -.092) * 4. * raise * (1. - raise)
	center = _arm(rig, person.look, side, center, frame, weight, raise, avatar.scale.x)
	if reusable:
		frame *= Basis(Vector3.UP, -side * PI / 2.)
	transform = Transform3D(frame, center)


func _arm(rig: Cast, outfit: int, side: float, center: Vector3, frame: Basis, weight: float,
		raise: float, build: float) -> Vector3:
	var id := 3 if side < 0 else 5
	var shoulder := Vector3(.193 * side, 1.372, .001)
	var elbow := Vector3(.254 * side, 1.123, .010)
	# The fingers curl round the sleeve or handle. As the forearm rises
	# the contact rolls from the pads to the inner edges of the fingers.
	var finger := Vector3(.247 * side, .765, -.030)
	var offset := .062 + .046 * raise * raise if reusable else .033 + .036 * raise * raise
	offset += .039 * (build - 1.02) * raise
	if outfit >= Look.CREW and outfit <= Look.MARKET:
		var width: float = [.276, .265, .269][outfit - Look.CREW]
		finger = Vector3(width * side, .789, -.030)
		offset += lerpf(.008, -.004, smoothstep(.83, 1., raise)) + .014 * (1. - weight)
	elif outfit == Look.VISITOR:
		finger.x += .024 * side
	var start := rig.posed_point(id, shoulder)
	var grip := frame * Vector3(offset * side, .009, 0)
	var hand := center + grip
	var hint := Vector3(.58 * side, -.8, .10 - 1.15 * raise)
	# Solve from the longer side. With the rim at the mouth the elbow
	# can project behind the shoulder on the shoulder-to-hand axis.
	var middle := Cast.bend(hand, start, hint, elbow.distance_to(finger), shoulder.distance_to(elbow))
	var axis := middle.direction_to(hand)
	var upper := Quaternion(shoulder.direction_to(elbow), start.direction_to(middle))
	var fore := Quaternion(axis, -.24 * side) * Quaternion(elbow.direction_to(finger), axis)
	upper = rig.joint_rotation(id).slerp(upper, weight).normalized()
	fore = rig.joint_rotation(id + 1).slerp(fore, weight).normalized()
	middle = start + upper * (elbow - shoulder)
	rig.joint(0, id, shoulder, start, upper)
	rig.joint(0, id + 1, elbow, middle, fore)
	return middle + fore * (finger - elbow) - grip
