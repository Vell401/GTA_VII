extends Node3D

const Crowd := preload("res://scripts/life/pedestrians.gd")
const Cast := preload("res://scripts/life/walker_batches.gd")
const Reaction := preload("res://scripts/life/reaction.gd")
const Footsteps := preload("res://scripts/game/player/footsteps.gd")
const Styles := preload("res://scripts/life/style_book.gd")
const HandPose := preload("res://scripts/game/player/hand_pose.gd")
const Reply := preload("res://scripts/game/player/reply.gd")
const Sip := preload("res://scripts/game/player/sip.gd")
const RUN_STRIDE := 3.14
const RUN_STANCE := .285
const LEG_REACH := .800

var _wardrobe: Array[Crowd.Walker] = []
var _outfit := 0:
	set(value):
		_outfit = value
		if value >= 0 and value < _wardrobe.size():
			_update_build()
var _style := Styles.DEFAULT.duplicate()
var _rig := Cast.new()
var _parts: Array[MultiMeshInstance3D] = []
var _steps := Footsteps.new()
var _clock := 0.0
var _phase := 0.0
var _gait := 0.0
var _run := 0.0
var _speed := 0.0
var _drive := 0.0
var _turn := 0.0
var _air := 0.0
var _vertical := 0.0
var _impact := 0.0
var _recovery := 1.0
var _lead := 1.0
var _rest_lead := 1.0
var _shadow_only := false
var _ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shoes: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _foot_ray := PhysicsRayQueryParameters3D.new()
var street_pose: RefCounted
var hands := HandPose.new()
var reply: Reply
var drink: Sip


func _ready() -> void:
	_foot_ray.collision_mask = 3
	_dress(_style)
	add_child(_steps)
	visibility_changed.connect(_steps.reset)


func style() -> Dictionary:
	var current := _wardrobe[_outfit].look
	if current not in Styles.HERO_CUTS or _style.look in Styles.HERO_CUTS:
		var data := _style.duplicate()
		data.look = current
		return data
	return Styles.fresh(current)


func apply_style(data: Dictionary) -> void:
	# Wardrobe changes never reset contact phase, movement or view mode.
	var shadow := _shadow_only
	_shadow_only = false
	for part in _parts:
		part.free()
	_parts.clear()
	_wardrobe.clear()
	_rig = Cast.new()
	_dress(Styles.validated(data))
	shadows_only(shadow)


func _dress(data: Dictionary) -> void:
	_style = data.duplicate()
	var cuts := Styles.HERO_CUTS.duplicate()
	if data.look not in cuts:
		# The three quick-change slots are also used by inventory and
		# campaign saves. A resident becomes the city outfit, index zero.
		cuts[0] = data.look
	for cut: int in cuts:
		var look := Crowd.Walker.new()
		look.index = _wardrobe.size()
		if cut == data.look or data.look in Styles.HERO_CUTS:
			var outfit := data.duplicate()
			outfit.look = cut
			Styles.dress(look,outfit)
		else:
			Styles.dress(look,Styles.fresh(cut))
		look.close_up = true
		_wardrobe.append(look)
	_outfit = cuts.find(data.look)
	_rig.setup(self, _wardrobe, AABB(Vector3(-1.1, -0.5, -1.1), Vector3(2.2, 2.6, 2.2)), 1, true)
	for part in get_children():
		if part is MultiMeshInstance3D:
			_parts.append(part)
	hands.dress(self)


func _update_build() -> void:
	var custom: bool = _wardrobe[_outfit].look == _style.look or _style.look in Styles.HERO_CUTS
	var width: float = Styles.WIDTH[_style.build] if custom else 1.
	scale = Vector3(1.02*width, 1.018, 1.025)


func next_outfit() -> void:
	_outfit = (_outfit + 1) % _wardrobe.size()


func sip(reusable := false) -> void:
	if hands.box or reply or drink or street_pose or not is_visible_in_tree():
		return
	drink = Sip.new(reusable)
	add_child(drink)


func _end_sip() -> void:
	if drink:
		drink.hide()
		drink.queue_free()
		drink = null


func shadows_only(value: bool) -> void:
	if value == _shadow_only:
		return
	_shadow_only = value
	hands.visibility(value)
	if drink:
		drink.visibility(value)
	for part in _parts:
		if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			part.visible = not value
		else:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if value else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func reset(yaw: float) -> void:
	reply = null
	_end_sip()
	_steps.reset()
	rotation.y = yaw
	_clock = 0.0
	_phase = 0.0
	_gait = 0.0
	_run = 0.0
	_speed = 0.0
	_drive = 0.0
	_turn = 0.0
	_air = 0.0
	_vertical = 0.0
	_impact = 0.0
	_recovery = 1.0
	_lead = 1.0
	_rest_lead = 1.0
	animate(Vector3.ZERO, true, 0.0)


func animate(motion: Vector3, grounded: bool, delta: float, reaction: Reaction = null) -> void:
	_clock += delta
	if drink:
		drink.age += delta
		if drink.age >= Sip.DURATION or hands.box or reply or street_pose or not grounded or (reaction and reaction.active):
			_end_sip()
	if hands.box:
		hands.advance(self, delta, reaction and reaction.active)
	var speed := Vector2(motion.x, motion.z).length()
	var falling := reaction and reaction.locked
	if falling:
		speed = 0.0
	var before := rotation.y
	if reply and (not grounded or (reaction and reaction.active) or not reply.advance(speed, delta)):
		reply = null
	if speed > 0.12 and (not reaction or not reaction.active or reaction.age > .28):
		var yaw := atan2(-motion.x, -motion.z)
		rotation.y = rotate_toward(rotation.y, yaw, 12.0 * delta)
	# Follow the capsule without filtering the distance used for footsteps.
	# A brief forward lean leads the first step, then settles at cruise.
	if delta > 0.0:
		var response := 1.0 - exp(-10.0 * delta)
		var acceleration := (speed - _speed) / (19.0 * delta)
		_drive = lerpf(_drive, clampf(acceleration, -1.0, 1.0), response)
		_turn = lerpf(_turn, angle_difference(before, rotation.y) / (12.0 * delta), response)
	_speed = speed
	var target := smoothstep(.08, 1.1, speed)
	var stopping := grounded and not falling and target < _gait
	if stopping and _gait == 1.0:
		# Keep whichever heel leads as braking starts, even at a wall.
		_rest_lead = 1.0 if cos(_phase - .28) >= 0. else -1.0
	_gait = move_toward(_gait, target, delta * (4.8 if stopping else 7.5))
	_run = move_toward(_run, smoothstep(1.95, 5.85, speed), delta * 4.5)
	if falling and grounded and reaction.take_landing():
		Footsteps.Sounds.one(_steps, "land1", Footsteps.LAND_DB, .93)
	if not falling and grounded and _air > .8 and _vertical < 0.0:
		_steps.contact(_run, true)
		_impact = smoothstep(1.0, 7.2, -_vertical)
		_recovery = 0.0
	if not falling and not grounded and _air == 0.0:
		if motion.y > 1.0:
			_steps.takeoff()
		else:
			_steps.stop()
		_lead = 1.0 if cos(_phase + .16) >= 0.0 else -1.0
	_vertical = 0.0 if grounded else motion.y
	_air = move_toward(_air, 0.0 if grounded else 1.0, delta * 9.0)
	_recovery = minf(1.0, _recovery + delta / .31)
	# Keep the sole fixed during stance. Stride and stance time both
	# change with speed, leaving a flight phase between running steps.
	var stride := lerpf(Crowd.STRIDE, RUN_STRIDE, _run)
	if grounded:
		var previous := _phase
		_phase = fposmod(_phase + speed * delta * TAU / (stride * scale.z), TAU)
		# Each ankle begins stance at cycle zero, half a stride apart.
		if (_phase >= PI) != (previous >= PI) and _air == 0.0 and speed > 0.25:
			_steps.contact(_run, false)
	elif _air == 1.0 and _vertical < 0.0:
		# The gait has faded out completely. Resume at heel strike on the
		# foot that led the jump, rather than landing halfway through swing.
		_phase = 0.0 if _lead > 0.0 else PI
	_pose(stride, grounded and (not reaction or not reaction.active), reaction)


func _pose(stride: float, grounded: bool, reaction: Reaction = null) -> void:
	_rig.begin()
	var airborne := smoothstep(0.0, 1.0, _air)
	var gait := smoothstep(0.0, 1.0, _gait) * (1.0 - airborne)
	var rest := 1.0 - gait - airborne
	var fall := 1.0 if grounded else smoothstep(0.0, 5.9, -_vertical)
	var rise := smoothstep(0.0, 5.8, _vertical)
	# Reach for the first contact during descent. Keep the arms and spine
	# in recovery for longer than the feet so the legs take the impact.
	var flight := airborne * (1.0 - fall)
	var stride_weight := smoothstep(0.0, 1.0, _gait) * (1.0 - flight)
	var tuck := flight * (1.0 - .66 * rise)
	var load := _impact * smoothstep(0.0, .28, _recovery) * (1.0 - smoothstep(.28, 1.0, _recovery))
	var breath := sin(_clock * 1.76 + .31 * sin(_clock * .64))
	var settle := .78 * sin(.76 * _clock + 1.24) + .22 * sin(1.39 * _clock + .63)
	var support := sin(_phase - .23)
	var reach := cos(_phase - .10)
	# The loaded hip moves over the planted shoe. The free hip drops and
	# swings forward, with the rib cage turning in the opposite direction.
	var shift := rest * (.013 + .034 * settle) - gait * lerpf(.030, .014, _run) * support
	var roll := (.042 * support + .012 * sin(_phase * 2.0)) * gait - rest * .075 * settle
	var hips := Quaternion(Vector3.UP, -.105 * gait * reach - .10 * rest - .085 * _lead * tuck)
	hips *= Quaternion(Vector3.FORWARD, roll)
	var pelvis := Vector3(shift, .894, .006 + .016 * rest - .024 * _drive)
	# Move the loaded hip over the front foot before heel strike, so the
	# trailing shin can recover without a snap at full extension.
	pelvis.z -= gait * (.016 + .032 * _run)
	var walk_y := .878 - .018 * cos(2.0 * _phase - .51)
	var run_y := .839 - .038 * cos(2.0 * _phase - 1.57)
	pelvis.y += gait * (lerpf(walk_y, run_y, _run) - .894)
	pelvis.y -= .106 * load + .025 * tuck + .010 * absf(_drive)
	# Blend the contact distance, not just its duration. Otherwise a
	# half-run would overextend the knee more than a full sprint.
	var stance := lerpf(Crowd.STRIDE * Crowd.STANCE, RUN_STRIDE * RUN_STANCE, _run) / stride
	var side_axis := hips * Vector3.RIGHT * .09
	for i in 2:
		_foot(i, stride, stance, stride_weight, flight, tuck, grounded)
		var offset := side_axis * float(i * 2 - 1)
		var span := pelvis + offset - _ankles[i]
		var height := sqrt(maxf(0.0, LEG_REACH * LEG_REACH - span.x * span.x - span.z * span.z))
		pelvis.y = minf(pelvis.y, _ankles[i].y - offset.y + height)

	var chest := pelvis + hips * (Crowd.CHEST_REST - Crowd.HIP_REST)
	chest.y += breath * (.002 + .004 * rest)
	var twist := (.118 + .055 * _run) * cos(_phase - .24) * gait
	twist += (.087 + .021 * sin(_clock * .64)) * rest + .16 * _lead * tuck
	var lean := (.054 + .143 * _run) * gait + .13 * _drive + .17 * load + .19 * tuck
	lean += (.036 - .014 * breath) * rest
	if hands.carrying:
		# Brace the upper body while the pelvis and foot clocks stay free.
		twist *= .43
		lean = .52 * lean - .025
	elif reply and reply.offering:
		var extension := reply.reach()
		twist = lerpf(twist, .13 * reply.arm_side(_wardrobe[_outfit].look), extension)
		lean += .20 * extension
	var torso := Quaternion(Vector3.UP, twist + .135 * _turn)
	torso *= Quaternion(Vector3.FORWARD, -.74 * roll - .155 * _turn)
	torso *= Quaternion(Vector3.RIGHT, -lean)
	var head := chest + torso * (Crowd.HEAD_REST - Crowd.CHEST_REST)
	var look := Quaternion(Vector3.UP, .24 * _turn + .12 * sin(_clock * .72) * rest + .16 * twist)
	look *= Quaternion(Vector3.RIGHT, -.037 * sin(_clock * 1.1 + .6) * rest - .06 * load - .045 * tuck)
	look *= Quaternion(Vector3.FORWARD, -.25 * roll - .056 * _turn)
	_rig.joint(0, 0, Crowd.HIP_REST, pelvis, hips)
	_rig.joint(0, 1, Crowd.CHEST_REST, chest, torso)
	_rig.joint(0, 2, Crowd.HEAD_REST, head, look)
	for i in 2:
		var side := float(i * 2 - 1)
		var hip := Crowd.HIP_REST + Vector3.RIGHT * side * .09
		var start := pelvis + side_axis * side
		var knee := Vector3(side * .095, .50, -.022)
		var ankle := Vector3(side * .09, .105, .018)
		var bend := Cast.bend(start, _ankles[i], Vector3(side * (.097 + .19 * rest), 0, -1), .407, .397)
		_segment(7 + i * 3, hip, knee, start, bend)
		_segment(8 + i * 3, knee, ankle, bend, _ankles[i])
		_rig.joint(0, 9 + i * 3, ankle, _ankles[i], _shoes[i])
		if not hands.carrying:
			_arm(i, chest, torso, gait, rest, airborne, tuck, load, settle)
	if hands.carrying:
		hands.support(self, chest, torso, gait, airborne, load)
	if street_pose and street_pose.weight > 0.0:
		street_pose.pose(self)
	if reaction and reaction.active:
		reaction.pose(_rig, global_transform, get_world_3d().direct_space_state)
	var wearer := _wardrobe[_outfit]
	wearer.express(_clock, gait, maxf(_run, _air) if not (reaction and reaction.active) else 1.0)
	wearer.eyes.x = clampf(wearer.eyes.x - .215*_turn, -.34, .34)
	wearer.eyes.y -= .13*load + .15*airborne*fall
	wearer.squint += .43*load
	wearer.blink = maxf(wearer.blink, load*.52)
	wearer.hair_lag = Vector2(.005*support*gait-.012*_turn, .006*cos(2.*_phase-1.6)*gait + .009*load-.006*rise)
	if reply:
		reply.pose(wearer, hands.carrying)
	elif drink:
		drink.pose(self, wearer)
	_rig.draw(wearer, Transform3D.IDENTITY, _phase, gait, true, true)
	_rig.finish()


## The distance clock remains in the capsule. Match its ground speed and
## zero vertical velocity at both ends of the airborne part of each step.
static func _swing_path(u: float, stride: float, stance: float, run: float) -> Vector2:
	var back := 1.0 - u
	var arc := sin(PI*u)
	arc *= arc * (2.5 - 1.5*arc)
	var travel := stride*stance * (.5 - smoothstep(0., 1., u))
	# A runner sweeps the foot down close to the body before extending
	# the heel. Shorten both end tangents away from the contact points.
	var tangent := lerpf(back*back - u*u, back**4 - u**10, run)
	travel += stride * (1.-stance) * u * back * tangent
	return Vector2(travel, arc * (.065 + run*(.237 + .15*cos(PI*u))))


func _foot(i: int, stride: float, stance: float, gait: float, flight: float, tuck: float,
		grounded: bool) -> void:
	var side := float(i * 2 - 1)
	var cycle := fposmod(_phase / TAU + .5 * i, 1.0)
	var swing := maxf(0.0, (cycle - stance) / (1.0 - stance))
	var reach := stride * stance * .5
	var travel := cycle * stride - reach
	var lift := 0.0
	if swing > 0.0:
		var path := _swing_path(swing, stride, stance, _run)
		travel = path.x
		lift = path.y
	var roll := minf(1.0, cycle / stance) * Crowd.STANCE + swing * (1.0 - Crowd.STANCE)
	var tilt := Crowd._shoe_angle(roll)
	tilt *= gait * (1.0 + _run * (.41 if tilt < 0.0 else -.42))
	var rest := 1.0 - gait - flight
	var width := lerpf(.084, .067, _run)
	var step := Vector3(side * (.115 * rest + width * gait + .108 * flight), .105,
			.018 + travel * gait + side * .066 * rest * _rest_lead)
	lift *= gait
	# Unweight the reaching foot as the two shoes open or close their
	# stance. The opposite sole stays down for the weight transfer.
	if rest > 0.0 and gait > 0.0:
		lift += .17 * rest * gait * smoothstep(.0, .24, travel if _drive < 0.0 else -travel)
	if flight > 0.0:
		var front := side * _lead < 0.0
		step.z += (-.16 if front else .23) * flight + (-.061 if front else .128) * tuck
		lift += (.236 if front else .14) * tuck + (.012 if front else .065) * flight
		tilt -= (.20 if front else .74) * flight
	# The unrotated ground point travels exactly one stride per cycle.
	# Rotate the ankle about the heel or toe, keeping that pivot stationary.
	var pivot := .090 if tilt > 0.0 else -.170
	var foot_yaw := Quaternion(Vector3.UP, -side * (.148 * rest + .042 * gait))
	var pitch := Quaternion(Vector3.RIGHT, tilt)
	var anchor := Vector3(0, -.100, pivot)
	var roll_offset := foot_yaw * (anchor - pitch * anchor)
	var slope := Quaternion.IDENTITY
	if street_pose and street_pose.weight > 0.0:
		step = street_pose.foot(step, side)
	if grounded:
		var sole := Vector3(step.x, 0, step.z) + foot_yaw * Vector3(0, 0, -.046 + tilt * .11)
		step += roll_offset
		var at := to_global(sole)
		_foot_ray.from = at + Vector3.UP * .36
		_foot_ray.to = at - Vector3.UP * .42
		var hit := get_world_3d().direct_space_state.intersect_ray(_foot_ray)
		if not hit.is_empty() and hit.normal.y > .68:
			var normal := (global_basis.transposed() * Vector3(hit.normal)).normalized()
			var contact := to_local(hit.position)
			slope = Quaternion(Vector3.UP, normal)
			step = contact + slope * (step - sole)
			_rig.shoe_contact(contact, normal, foot_yaw * Vector3.BACK, 1.0, lift)
	else:
		step += roll_offset
	step.y += lift
	_ankles[i] = step
	_shoes[i] = slope * foot_yaw * pitch


func _arm(i: int, chest: Vector3, torso: Quaternion, gait: float, rest: float, airborne: float,
		tuck: float, load: float, settle: float) -> void:
	var side := float(i * 2 - 1)
	var shoulder := Vector3(side * .193, 1.372, .001)
	var elbow := Vector3(side * .254, 1.123, .010)
	var wrist := Vector3(side * .286, .880, -.025)
	var arm := chest + torso * (shoulder - Crowd.CHEST_REST)
	# The elbow leads the wrist. Flex it on the forward swing and draw
	# the hand inward, keeping the rear hand clear of the hip.
	var swing := -side * cos(_phase - .14)
	var lag := -side * cos(_phase - .49)
	arm.y += (.005+.008*_run)*gait*absf(swing) + (.003*side*settle+.003*sin(1.76*_clock))*rest
	arm.z += (.011+.009*_run)*gait*swing
	var look := _wardrobe[_outfit].look
	if look == Cast.Look.COURIER and i == 1:
		# Keep the hand on the shoulder strap throughout a turn or jump.
		var grip := chest + torso * Vector3(.14,.126+.004*settle,-.14)
		var bend := Cast.bend(arm,grip,torso*Vector3(.49,-1.,.03),.2566,.2476)
		_segment(5,shoulder,elbow,arm,bend)
		_segment(6,elbow,wrist,bend,grip,-.3)
		return
	var upper := (-.13 - .23 * _run - (.39 + .32 * _run) * swing) * gait
	var fore := (.30 + .86 * _run - (.46 + .24 * _run) * lag) * gait
	upper -= (.18 + .09 * side + .044 * settle) * rest
	fore += (.42 + .151 * side + .049 * sin(_clock * 1.64 + side)) * rest
	upper += side * _lead * (.58 + .04 * _vertical) * tuck - .21 * airborne - .32 * load
	fore += (.74 + side * _lead * .52) * airborne + .23 * tuck + .21 * load
	var flare := .044 + .077 * airborne + .038 * load + rest * (.006 - .011 * side)
	var inward := gait * (.035 + .050 * _run) * (1.0 - lag) * .5
	var reach := rest * (.012 - .023 * side) + .018 * gait - inward - .043 * tuck
	var basket := look == Cast.Look.MARKET and i == 0
	if look in [Cast.Look.VISITOR,Cast.Look.CREW,Cast.Look.MARKET]:
		flare += .022
		reach += .015
	if basket:
		# The basket is bound to the lower arm. Counter the forward lean
		# and restrict its swing so the handle stays below the hip.
		upper = -.07-.15*gait*swing-.1*tuck
		fore = -.062-.08*lag*gait+.05*airborne
		flare = .067+.014*airborne
		reach = .037
	var middle := arm + _arm_vector(side * flare, upper, .2566)
	var hand := middle + _arm_vector(side * reach, fore, .2476)
	_segment(3 + i * 2, shoulder, elbow, arm, middle)
	# Rotate around the forearm itself. This turns the palm inward on the
	# forward swing without changing wrist position or adding a hand bone.
	var pronation := .17 + rest * (.07 + .11 * side) + .17 * tuck
	pronation += (.10 + .18 * _run) * gait * (1.0 - lag) * .5
	if basket:
		pronation = .08
	_segment(4 + i * 2, elbow, wrist, middle, hand, -side * pronation)


static func _arm_vector(across: float, angle: float, length: float) -> Vector3:
	var reach := sqrt(length * length - across * across)
	return Vector3(across, -cos(angle) * reach, -sin(angle) * reach)


func _segment(id: int, a: Vector3, b: Vector3, start: Vector3, end: Vector3, twist := 0.0) -> void:
	var axis := start.direction_to(end)
	var turn := Quaternion(a.direction_to(b), axis)
	if twist != 0.0:
		turn = Quaternion(axis, twist) * turn
	_rig.joint(0, id, a, start, turn)
