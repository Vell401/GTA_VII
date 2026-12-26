extends RefCounted

const Crowd := preload("res://scripts/life/pedestrians.gd")
const Cast := Crowd.Cast
const Counters := preload("res://scripts/game/interactions/shops/counters.gd")
const EYE := 1.578
const DONE := 2.0

var station: Counters.Station
var person: Crowd.Walker
var pose: Transform3D
var clock := 0.
var greeting := DONE
var thanks := DONE
var _attention := 0.
var _focus := Vector2.ZERO
var _neck := Vector2.ZERO


## Each brand has four swatches at most. A branch keeps the same clothes
## and timing across visits regardless of distance sorting or roster size.
static func costume(model: String, first: int, variation: int) -> Crowd.Walker:
	var mark: Array = Counters.MARKS[model]
	var walker := Crowd.Walker.new()
	var crew: Array = Counters.STALL_LOOKS.get(model, [])
	walker.wear(mark[1] if crew.is_empty() else crew[variation])
	if model == "sienna_tailor":
		walker.haircut = 3 # Ponytail clear of the collar.
	elif model == "seafoam_cycles":
		walker.skin_detail = 2
	walker.index = first + variation
	walker.idle = true
	walker.activity = 1
	walker.width = [.97, 1., 1.04, 1.08][variation]
	walker.scale = mark[3] + [.015, -.01, .0, -.02][variation]
	walker.top = Color(mark[2]).lerp([Color("#eeb353"), Color("#952b46"),
			Color("#183e61"), Color("#4c765e")][variation], .21)
	walker.hair = walker.hair.lerp([Color("#773421"), Color("#2d2227"),
			Color("#794324"), Color("#262526")][variation], .54)
	walker.skin = walker.skin.lerp([Color("#e3b58a"), Color("#9b664b"),
			Color("#c78769"), Color("#8d513a")][variation], .36)
	walker.head_shape = variation
	if not crew.is_empty():
		walker.skin_detail = [1, 0, 3, 0][variation]
		if walker.look == Cast.Look.MARKET:
			walker.hair = Color("#d6c6b3")
		elif walker.look == Cast.Look.BRETON and variation == 2:
			walker.haircut = 3
		walker.trim = Color("#f0ba47" if model == "sol_gelato" else "#e2d9af")
	return walker


func _init(mark: Counters.Station, first: int) -> void:
	station = mark
	var seed_value := hash([mark.shop.model, mark.feet.snapped(Vector3.ONE * .01)])
	var variant := mark.variation if mark.variation >= 0 else posmod(seed_value, Counters.LIMIT)
	person = costume(mark.shop.model, first, variant)
	person.phase = TAU * float(seed_value & 255) / 256.
	clock = person.phase
	pose = person.transform_at(mark.feet, mark.facing)


func advance(eyes: Vector3, delta: float, talking: bool) -> void:
	clock += delta
	greeting = minf(DONE, greeting + delta)
	thanks = minf(DONE, thanks + delta)
	var offset := eyes - station.feet - Vector3.UP * EYE * person.scale
	var local := offset.rotated(Vector3.UP, -atan2(-station.facing.x, -station.facing.z))
	var yaw := atan2(-local.x, -local.z)
	var pitch := atan2(local.y, maxf(.45, Vector2(local.x, local.z).length()))
	var notice := (1. - smoothstep(3.9, 6.4, offset.length())) * (1. - smoothstep(.73, 1.35, absf(yaw)))
	if talking or thanks < 1.15:
		notice = 1.
	_attention = lerpf(_attention, notice, 1. - exp(-7. * delta))
	# Eyes, neck, then shoulders. Feet stay on their original marks.
	var aim := Vector2(clampf(yaw, -.95, .95), clampf(pitch, -.32, .32))
	_focus = _focus.lerp(aim, 1. - exp(-22. * delta))
	_neck = _neck.lerp(.79 * _focus, 1. - exp(-7. * delta))
	person.torso_turn = lerpf(person.torso_turn, .36 * _neck.x * _attention, 1. - exp(-4. * delta))


func respond(rig: Cast) -> void:
	# The greeting rises into a nod. After checkout the clerk glances down
	# at the handoff, offers an open hand and looks back up with a smile.
	var lift := smoothstep(.01, .16, greeting) - smoothstep(.22, .52, greeting)
	var nod := smoothstep(.15, .41, greeting) - smoothstep(.42, .78, greeting)
	var offer := smoothstep(.13, .52, thanks) - smoothstep(.74, 1.22, thanks)
	var glance := smoothstep(.03, .31, thanks) - smoothstep(.38, .77, thanks)
	var pitch := _neck.y + .048 * lift - .14 * nod - .21 * glance
	var look := Quaternion.from_euler(Vector3(pitch, _neck.x, .024 * sin(1.7 * clock) + .043 * offer))
	rig.blend_joint(2, Cast.HEAD_REST, rig.posed_point(2, Cast.HEAD_REST), look, _attention)
	if person.close_up:
		var gaze := Vector2(_neck.x - _focus.x, _focus.y - pitch - .35 * glance)
		person.eyes = person.eyes.lerp(gaze.limit_length(.28), _attention * .92)
		person.smile += .18 * _attention + .26 * nod + .51 * offer
		person.brow += .55 * lift - .18 * nod + .19 * offer
		person.squint += .18 * offer
		var speech := smoothstep(.05, .23, greeting) - smoothstep(.96, 1.37, greeting)
		person.jaw = speech * (.39 + .23 * sin(16.1 * greeting) + .12 * sin(8.7 * greeting))
		person.purse += .26 * speech * cos(13. * greeting)
	if offer > 0.:
		_offer(rig, offer)


func _offer(rig: Cast, weight: float) -> void:
	var start := rig.posed_point(5, Crowd.SHOULDER)
	var hand := rig.posed_point(6, Crowd.WRIST).lerp(Vector3(.17, 1.29, -.44), weight)
	hand.y += .05 * sin(PI * weight)
	hand = start + (hand - start).limit_length(.498)
	var elbow := Cast.bend(start, hand, Vector3(.38, -.93, .26), .256, .248)
	var upper := Quaternion(Crowd.SHOULDER.direction_to(Crowd.ELBOW), start.direction_to(elbow))
	var axis := elbow.direction_to(hand)
	var lower := Quaternion(Crowd.ELBOW.direction_to(Crowd.WRIST), axis)
	var idle := rig.joint_rotation(6)
	var rest := idle * Crowd.ELBOW.direction_to(Crowd.WRIST)
	var palm := Quaternion(axis, -1.32) * lower
	rig.joint(rig.near_count, 5, Crowd.SHOULDER, start, upper)
	rig.joint(rig.near_count, 6, Crowd.ELBOW, elbow, (Quaternion(rest, axis) * idle).slerp(palm, weight))
