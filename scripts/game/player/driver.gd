extends Node3D

## The player keeps the only wardrobe, face and joint texture. These two
## views of the live batches follow the sprung cabin while the walking
## avatar, its footsteps and the carried objects remain under the player.
const Car := preload("res://scripts/game/cars/car.gd")
const Avatar := preload("res://scripts/game/player/avatar.gd")
const Crowd := Avatar.Crowd
const Cast := Avatar.Cast
const Arms := preload("res://scripts/game/player/cockpit_arms.gd")
# The touring seat in fittings.py is 247 mm under the column. Centre
# the hips on the front insert and keep the soles on the 357 mm drop.
# Each validated cabin has a scale, a seated tuck and a knee drop.
const TALL := Vector3(.923, 0., .094)
const LOW := Vector3(.840, .102, 0.)
const SALOON := Vector3(.840, .114, 0.)
const CABINS := {
	"sunline_taxi": TALL, "cannery": TALL, "tideline": TALL, "tidepool": TALL, "wickline": TALL,
	"headland_crossover": Vector3(.850, .053, .119),
	"saltmarsh": Vector3(.850, .065, .119),
	"belltower": Vector3(.850, .065, .119),
	"breakwater_pickup": Vector3(.850, .045, .119),
	"mesa_suntrail": Vector3(.926, 0., 0.),
	"agave_lx": Vector3(.883, .018, 0.),
	"clifftop_4x4": Vector3(.888, .015, 0.),
	"glider": Vector3(.850, .047, 0.),
	"mistral": LOW, "lowtide": LOW, "kestrel": LOW, "tamarack": LOW,
	"pacifica_wagon": SALOON, "solena": SALOON, "juniper": SALOON,
}
const UP := Vector3(0, .9539392, -.30)
var _avatar: Avatar
var _moving: ShaderMaterial
var _arms: Arms
var _eye: Vector3
var _body := MultiMeshInstance3D.new()
var _hair := MultiMeshInstance3D.new()
var _cloth: ShaderMaterial
var _person: Cast.Appearance
var _rig: Cast
var _hub: Vector3
var _seat: Vector3
var _fit: Vector3
var _pedals := false
var _radius := .164
var _angle := .56
var _recline := 0.
var _elbow := .294
var _drop := .357
var _footwell := Vector2(.508, .642)
var _spread := Vector2(.63, .61)
var _coach: MeshInstance3D
var _original: Material
var _cabin: ShaderMaterial
var _last_turn := 0.
var _clock := 0.
var _tall := 0.
var _grips := Vector4.ZERO


func mount(avatar: Avatar, car: Car, first_person: bool) -> void:
	name = "CabDriver"
	_avatar = avatar
	_hub = car._rig.hub
	_eye = car._rig.camera.eye - car._rig._sprung.position
	_seat = _hub + Vector3(0, -.247, .2664)
	var model := String(car.get_meta(&"model_id"))
	_fit = CABINS[model]
	_pedals = model == "sunline_taxi"
	if model == "mesa_suntrail":
		_suntrail(car)
	elif _fit == LOW or _fit == SALOON:
		_low_cabin(model)
	_moving = car._rig._moving
	_moving.set_shader_parameter(&"avatar_driver", true)
	add_child(_body)
	add_child(_hair)
	car._rig._sprung.add_child(self)
	advance(0., first_person)
	reset_physics_interpolation()


func release() -> void:
	_moving.set_shader_parameter(&"avatar_driver", false)
	if is_instance_valid(_coach) and _coach.get_surface_override_material(0) == _cabin:
		_coach.set_surface_override_material(0, _original)
	hide()
	queue_free()


func _suntrail(car: Car) -> void:
	# The furnished coach has a separate upholstered cabin. Its wheel
	# belongs to Interior, not the trim surface animated on the body.
	_seat = _hub + Vector3(0, -.3295, .278)
	_radius = .201
	_angle = .832
	_recline = -.037
	_elbow = .352
	_drop = .470
	_coach = car.find_child("Interior", true, false)
	_original = _coach.get_surface_override_material(0)
	_cabin = _coach.get_active_material(0).duplicate(false)
	_cabin.set_shader_parameter(&"wheel_turn", Vector2.RIGHT)
	_coach.set_surface_override_material(0, _cabin)


func _low_cabin(model: String) -> void:
	# Sit a little further forward on the reclined back. The two
	# sport seats sit lower over a shallower footwell and smaller rim.
	_seat.z -= .022
	_elbow = .194
	if model == "kestrel" or model == "tamarack":
		_seat.y -= .030
		_radius = .150
		if model == "tamarack":
			_drop = .261
			_footwell = Vector2(.516, .702)
			_spread = Vector2(.647, .490)
		else:
			_drop = .327
			_footwell.y = .653
			_spread.y = .59
	elif model == "solena":
		_drop = .370


func _dress(person: Cast.Appearance) -> void:
	if _arms:
		_arms.hide()
		_arms.queue_free()
		_arms = null
	_person = person
	_rig = _avatar._rig
	# Allow the higher knots, visors and brims under the front headliner.
	_tall = 1. if person.haircut in [7, 10, 13] else .46 if person.haircut in [11, 14, 15] else 0.
	if _cabin:
		_tall = 0.
	elif _fit == LOW or _fit == SALOON:
		# Sit upright with the runner's projecting ponytail.
		_recline = .020 if person.haircut == 13 else .138
	scale = (_fit.x - .024 * _tall) * _avatar.scale
	position = _seat - Vector3.UP * (.354 * scale.y + .23 * _fit.y)
	var clothes := _rig._close_body[person.look]
	var hair := _rig._close_hair[person.haircut]
	_hair.multimesh = hair.mesh
	_hair.material_override = hair.original
	_body.multimesh = clothes.mesh
	_cloth = clothes.original.duplicate(false)
	_body.material_override = _cloth
	var center := _hub - position
	_cloth.set_shader_parameter(&"driver_wheel", Vector4(center.x, center.y, center.z, _radius))
	_cloth.set_shader_parameter(&"driver_scale", scale)
	if person.look == Cast.Look.MARKET:
		_cloth.set_shader_parameter(&"stow_basket", true)
	_grips = Vector4.ZERO


func advance(delta: float, first_person: bool, orbit := 0.) -> void:
	_body.visible = not first_person
	_hair.visible = not first_person
	var steering = _moving.get_shader_parameter(&"turn")
	var turn := float(steering) if steering != null else 0.
	if _cabin and turn != _last_turn:
		_last_turn = turn
		_cabin.set_shader_parameter(&"wheel_turn", Vector2.from_angle(turn))
	var wearer := _avatar._wardrobe[_avatar._outfit]
	if wearer != _person or _avatar._rig != _rig:
		_dress(wearer)
	var grips := Vector4(-cos(turn - _angle), -sin(turn - _angle), cos(turn + _angle), sin(turn + _angle))
	if _grips != grips:
		_grips = grips
		_cloth.set_shader_parameter(&"driver_grips", grips)
	if first_person:
		_cockpit(orbit)
		return
	if _arms:
		_arms.hide()
	_clock += delta
	var inhale := sin(_clock * 1.78)
	var pelvis := Vector3(0, .478, 0)
	var hips := Quaternion(Vector3.RIGHT, .105 + _recline)
	var chest := pelvis + hips * (Cast.CHEST_REST - Cast.HIP_REST)
	chest += Vector3(.009 * turn, .003 * inhale - .015 * _tall - .405 * _fit.y, .0035 * inhale)
	var torso := Quaternion.from_euler(Vector3(.083 + _recline + .008 * inhale, .080 * turn, -.031 * turn))
	var neck := chest + torso * (Cast.HEAD_REST - Cast.CHEST_REST)
	neck.y -= .012 * _tall + .405 * _fit.y
	if _fit == LOW or _fit == SALOON:
		neck.z -= .032
	var gaze := Quaternion.from_euler(Vector3(-.084 + .012 * inhale, .225 * turn + .022 * sin(.89*_clock), -.024 * turn))
	_rig.begin()
	_rig.joint(0, 0, Cast.HIP_REST, pelvis, hips)
	_rig.joint(0, 1, Cast.CHEST_REST, chest, torso)
	_rig.joint(0, 2, Cast.HEAD_REST, neck, gaze)
	for i in 2:
		var mirror := Vector3(2*i-1, 1, 1)
		_leg(mirror, 7 + 3*i, pelvis)
		var radial := Vector3.RIGHT * grips[2*i] + UP * grips[2*i+1]
		var start := chest + torso * (Crowd.SHOULDER * mirror - Cast.CHEST_REST)
		_arm(mirror, 3 + 2*i, start, radial)
	wearer.express(_clock, .4)
	wearer.eyes.x -= turn * .09
	wearer.hair_lag = Vector2(.0012 * inhale, .001 * turn)
	_rig.draw(wearer, Transform3D.IDENTITY, 0., 0., true, false)
	_rig.finish()


func _leg(mirror: Vector3, leg: int, pelvis: Vector3) -> void:
	# Spread the knees around the lower rim, then put the soles on the
	# floor without stretching the shins. The apron folds to the outside.
	var side := mirror.x
	var width := _avatar.scale.x/1.02 - 1.
	var root := pelvis + Vector3((.123 - .10*width)*side, 0., .015)
	var knee: Vector3
	var shoe := Vector3(.140 * side, .100 + (_seat.y - _drop - position.y) / scale.y, 0.)
	var toe := -.055 * side
	if _cabin:
		# Both feet fit below the pedals, between the seat and dash.
		root.x *= .83
		shoe.x = .085 * side
		shoe.z = (-.360 if side < 0 else -.367) / scale.z
		var hint := Vector3((.375 - .38 * width) * side, 0., -1.)
		knee = Cast.bend(root, shoe, hint, .407, .397)
	elif _pedals:
		# The taxi's wheel well extends into the driver's footwell.
		# Rest the left boot inboard, beside the forward right foot.
		shoe.x = -.012 if side < 0 else .165
		shoe.z = (-.437 if side < 0 else -.611) / scale.z
		toe = -.16 if side < 0 else toe
		var hint := Vector3((.675 - .8 * width) * side, 0, -1.)
		knee = Cast.bend(root, shoe, hint, .407, .397)
	elif _fit.z == 0.:
		# Keep both boots between the front wheel well and console.
		var index := 0 if side < 0 else 1
		shoe.x = -.045 if side < 0 else .118
		shoe.z = -_footwell[index]
		toe = .03
		var hint := Vector3((_spread[index] - .8 * width) * side, 0., -1.)
		knee = Cast.bend(root, shoe, hint, .407, .397)
	else:
		var dx := .145 * (1.-width)
		knee = root + Vector3(dx * side, -_fit.z, -sqrt(.407*.407 - dx*dx - _fit.z*_fit.z))
		shoe.z = knee.z
		shoe.z -= sqrt(maxf(0., .397 * .397 - shoe.distance_squared_to(knee)))
	var twist := .74 if _person.look == Cast.Look.BARISTA else -.27
	_avatar._segment(leg, Crowd.HIP * mirror, Crowd.KNEE * mirror, root, knee, twist * side)
	_avatar._segment(leg+1, Crowd.KNEE * mirror, Crowd.ANKLE * mirror, knee, shoe)
	_rig.joint(0, leg+2, Crowd.ANKLE * mirror, shoe, Quaternion(Vector3.UP, toe))


func _cockpit(orbit: float) -> void:
	if not _arms:
		_arms = Arms.new()
		_arms.dress(_body, _person)
		add_child(_arms)
	_arms.follow(_grips, orbit)
	if not _arms.visible:
		return
	# The cockpit eye sits lower than the full driver's head. Set the
	# shoulders below the lens, leaving the two rim targets unchanged.
	for i in 2:
		var side := 2.*i - 1.
		var radial := Vector3.RIGHT * _grips[2*i] + UP * _grips[2*i+1]
		var shoulder := _eye + Vector3(.181 * side, -.184, .054)
		var start := (shoulder - position) / scale
		_arm(Vector3(side, 1, 1), 3 + 2*i, start, radial)
	_rig._pose_texture.update(_rig._poses)


func _arm(mirror: Vector3, arm: int, start: Vector3, radial: Vector3) -> void:
	var side := mirror.x
	var shoulder := Crowd.SHOULDER * mirror
	var elbow := Crowd.ELBOW * mirror
	var palm := _pad(side)
	var end := (_hub + radial * _radius - position) / scale
	if _arms and _arms.visible:
		var reach := elbow.distance_to(palm) + shoulder.distance_to(elbow)
		start = end + (start - end).limit_length(reach - .002)
	# Close the longer segment first. Near full lock the upper arm
	# folds back to keep even the inside palm in contact with the rim.
	var hint := Vector3(_elbow * side, -.87, .60)
	var joint := Cast.bend(end, start, hint, elbow.distance_to(palm), shoulder.distance_to(elbow))
	_avatar._segment(arm, shoulder, elbow, start, joint)
	var axis := joint.direction_to(end)
	var pose_rotation := Quaternion(elbow.direction_to(palm), axis)
	var normal := (pose_rotation * (Vector3.LEFT * side)).slide(axis).normalized()
	var inside := (-radial / scale).slide(axis).normalized()
	_avatar._segment(arm+1, elbow, palm, joint, end, normal.signed_angle_to(inside, axis))


func _pad(side: float) -> Vector3:
	var x := .256
	match _person.look:
		Cast.Look.CREW: x = .270
		Cast.Look.COURIER: x = .259
		Cast.Look.MARKET: x = .254 if side < 0. else .260
		Cast.Look.VISITOR: x = .280
	return Vector3(x * side, .805 if _person.look == Cast.Look.MARKET and side < 0. else .792, -.036)
