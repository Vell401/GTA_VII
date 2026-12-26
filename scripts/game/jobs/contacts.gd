extends Node3D

## Both contacts use the existing Boardwalk wardrobe and skeleton. Their marks
## sit on level stone beside the doors, off the through pedestrian lanes.
const Crowd := preload("res://scripts/life/pedestrians.gd")
const SHOP_OFFSET := Vector3(.10, 0, 1.12)
const CLOCK_OFFSET := Vector3(-.76, 0, -.93)


class Contact extends Crowd:
	const GREETING := 1.6
	var _player: CharacterBody3D
	var _lea: bool
	var _wanted := false
	var _body := StaticBody3D.new()
	var _focus := Vector2.ZERO
	var _head := Vector2.ZERO
	var _attention := 0.0
	var _curl_angle := Vector2.ZERO
	var _curl_speed := Vector2.ZERO
	var _elapsed := 0.0
	var _gesture := GREETING
	var _noticed := 2.0
	var _engaged := false

	func dress(player: CharacterBody3D, mark: Vector3, offset: Vector3, lea: bool) -> void:
		_player = player
		_lea = lea
		name = "Lea" if lea else "Niko"
		position = mark + offset
		var street := Vector3.LEFT if lea else Vector3.RIGHT
		var facing := (-offset).normalized().lerp(street, .32)
		rotation.y = atan2(-facing.x, -facing.z)
		var person := Walker.new()
		person.idle = true
		person.activity = 1
		person.phase = .7 if lea else 2.8
		person.scale = .95 if lea else 1.05
		person.width = 1.0
		person.wear(Cast.Look.LEA if lea else Cast.Look.NIKO)
		_people.append(person)
		_batches.setup(self, _people)
		for batch: MultiMeshInstance3D in get_children():
			batch.multimesh.custom_aabb = AABB(Vector3(-.8, -.1, -.8), Vector3(1.6, 2.3, 1.6))
		# The record shop and clock arcade have deep overhangs. Keep the
		# light fixed at the door, with no shadow pass or distant influence.
		var entry := OmniLight3D.new()
		entry.name = "DoorLight"
		# Warm spill from the record shop grazes the hair and jacket edge.
		# The arcade needs more frontal fill behind the brass frames.
		entry.position = Vector3(.80,2.19,.84) if lea else Vector3(-1.16,2.37,-1.28)
		entry.light_color = Color("#ffdaac" if lea else "#ffe4c7")
		entry.light_energy = 1.86 if lea else 1.92
		entry.light_specular = .62
		entry.omni_range = 3.9
		entry.distance_fade_enabled = true
		entry.distance_fade_begin = 9.
		entry.distance_fade_length = 5.
		add_child(entry)
		_body.collision_mask = 0
		_body.collision_layer = 0
		add_child(_body)
		var hull := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = .285
		shape.height = 1.74 * person.scale
		hull.position.y = shape.height * .5
		hull.shape = shape
		_body.add_child(hull)
		hide()
		set_physics_process(false)

	func attend(request: bool) -> void:
		_wanted = request
		if request:
			set_physics_process(true)
			_physics_process(0.0)

	func greet() -> void:
		if visible and global_position.distance_squared_to(_player.global_position) < 16.0:
			_gesture = 0.0

	func _physics_process(delta: float) -> void:
		var local := to_local(_player.global_position)
		var distance := local.length_squared()
		# A turn-in can advance the quest while the speaker is in full view.
		# Let them finish the exchange and retire once the player walks away.
		if not _wanted and (not visible or distance > 30.0 * 30.0):
			hide()
			_body.collision_layer = 0
			set_physics_process(false)
			return
		if not visible:
			if distance < .75 * .75:
				return
			show()
			_body.collision_layer = 1
		_gesture = minf(_gesture + delta, GREETING)
		if distance > CLOSE_EXIT * CLOSE_EXIT and not _people[0].detailed and _frame > 0:
			return
		# Eyes acquire a visitor first. Release the target at the side of
		# the doorway, well before atan2 crosses the back of the head.
		var yaw := atan2(-local.x, -local.z)
		var pitch := atan2(local.y+1.65 - 1.578*_people[0].scale, maxf(.45, Vector2(local.x,local.z).length()))
		var attention := (1.-smoothstep(3.2, 7.5, sqrt(distance))) * (1.-smoothstep(.85, 1.8, absf(yaw)))
		if not _engaged and attention > .76:
			_engaged = true
			_noticed = 0.
		elif attention < .17:
			_engaged = false
		_noticed = minf(2., _noticed + delta)
		_attention = lerpf(_attention, attention, 1.-exp(-5.*delta))
		var aim := Vector2(clampf(yaw, -.95, .95), clampf(pitch, -.3, .32)) * attention
		_focus = _focus.lerp(aim, 1.-exp(-24.*delta))
		_head = _head.lerp(_focus * .77, 1.-exp(-6.1*delta))
		# The eyes catch the player first, then the neck, then the upper
		# body. The shoulders keep settling as the hand comes back down.
		var speaker := _people[0]
		var turn_in := smoothstep(.10,.51,_gesture)*(1.-smoothstep(.78,1.58,_gesture))
		var reach := -.103 if _lea else .135
		speaker.torso_turn = lerpf(speaker.torso_turn, .37*_head.x + reach*turn_in, 1.-exp(-5.*delta))
		_elapsed = delta
		_frame += 1
		begin_walkers(delta)
		draw_walker(0, Vector3.ZERO, Vector3.FORWARD, 0, 0, distance)
		finish_walkers(local, delta)

	func _support(_space: PhysicsDirectSpaceState3D, sole: Vector3) -> Dictionary:
		return {"position": sole, "normal": Vector3.UP}

	func _pose_walker(person: Walker, pose: Transform3D, phase: float, gait: float,
			space: PhysicsDirectSpaceState3D, check_floor: bool) -> void:
		super(person, pose, phase, gait, space, check_floor)
		var weight := smoothstep(0, .38, _gesture) * (1.0 - smoothstep(1.02, GREETING, _gesture))
		var lift := smoothstep(.015,.16,_gesture)*(1.-smoothstep(.22,.62,_gesture))
		var nod := smoothstep(.15,.43,_gesture)*(1.-smoothstep(.43,.88,_gesture))
		var exchange := 0. if _lea else smoothstep(.38,.57,_gesture)*(1.-smoothstep(.78,.97,_gesture))
		var breath := sin(_time*1.14 + person.phase)
		var notice := smoothstep(.045,.21,_noticed)*(1.-smoothstep(.27,.64,_noticed))*_attention
		var pitch := _head.y + .012*breath + .027*notice + .043*lift - (.10 if _lea else .15)*nod - .069*exchange
		var look := Quaternion(Vector3.UP, _head.x) * Quaternion(Vector3.RIGHT, pitch)
		look *= Quaternion(Vector3.FORWARD, .023*breath + (.062 if _lea else -.045)*(_attention+weight))
		_batches.blend_joint(2, HEAD_REST, _batches.posed_point(2, HEAD_REST), look, .50+.50*_attention)
		if _lea and person.close_up:
			# Critically damped response of the two loose temple curls.
			# Evaluate in seconds and reset after a cut or a long pause.
			var target_angle := Vector2(_head.x,pitch)
			if _elapsed > .15:
				_curl_angle = target_angle
				_curl_speed = Vector2.ZERO
			var error := _curl_angle - target_angle
			var decay := exp(-18.*_elapsed)
			var impulse := (_curl_speed+18.*error)*_elapsed
			_curl_angle = target_angle + (error+impulse)*decay
			_curl_speed = (_curl_speed-18.*impulse)*decay
			_batches.loose_hair(((target_angle-_curl_angle)*.077).limit_length(.018))
		elif _lea:
			_curl_angle = Vector2(_head.x,pitch)
			_curl_speed = Vector2.ZERO
		if person.close_up:
			# Change fixation between the visitor's eyes, then glance at the
			# handoff before the chin follows. Never steer by the camera.
			var offset := Vector2(_head.x-_focus.x, _focus.y-pitch)
			var check_hand := 0. if _lea else smoothstep(.309,.394,_gesture)*(1.-smoothstep(.698,.80,_gesture))
			offset = offset.lerp(Vector2(.082,-.241),check_hand)
			person.eyes = (person.eyes*(1.-.76*_attention) + offset).limit_length(.33)
			_greeting_face(person, notice, lift, nod, exchange)
		if weight == 0.0:
			return
		# Lea waves, Niko reaches to take the roll. Bend the elbow in the
		# local shoulder frame without moving the hips or either planted foot.
		var shoulder := Vector3(.193, 1.372, .001)
		var elbow := Vector3(.254, 1.123, .010)
		var wrist := Vector3(.286, .880, -.025)
		var start := _batches.posed_point(5, shoulder)
		var wave := sin(13.0 * _gesture)*(.99-.40*smoothstep(.7,1.28,_gesture))
		var target := Vector3(.426 + .043*wave, 1.533+.021*lift, -.181) if _lea else Vector3(.17, 1.21, -.43)
		var hand := _batches.posed_point(6, wrist).lerp(target, weight)
		# Let the elbow lead the salute outwards. A straight interpolation
		# sweeps the fingers over the eyes when seen from the shop window.
		var arc := 4.*weight*(1.-weight)
		hand.z -= (.048 if _lea else .085) * arc
		if _lea:
			hand.x += .093 * arc
		var raised := Vector3(.63, -.51, -.81) if _lea else Vector3(.33, -1, .12)
		var pole := Vector3(.56 if _lea else .33, -.88, .53).lerp(raised, weight)
		var middle := Cast.bend(start, hand, pole, .256, .248)
		_bone_segment(0, 5, shoulder, elbow, start, middle)
		# Blend roll in a common frame. Projecting the desired palm onto
		# the moving arm would flip it as the wrist passes the shoulder.
		var axis := (hand - middle).normalized()
		var rest := (wrist - elbow).normalized()
		var idle := _batches.joint_rotation(6)
		var flat := Quaternion(idle * rest, Vector3.FORWARD) * idle
		var goal := (target - Cast.bend(start, target, raised, .256, .248)).normalized()
		var back := Vector3(.26+.19*wave, 0., 1.) if _lea else Vector3(.55, -.83, 0.)
		var normal := Quaternion(goal, Vector3.FORWARD) * back.slide(goal)
		var roll := (flat * Vector3.RIGHT).slide(Vector3.FORWARD).signed_angle_to(normal, Vector3.FORWARD)
		var turn := Quaternion(Vector3.FORWARD, axis) * Quaternion(Vector3.FORWARD, roll*weight) * flat
		_batches.joint(0, 6, elbow, middle, turn)

	func _greeting_face(person: Walker, notice: float, lift: float, nod: float, exchange: float) -> void:
		# Lea smiles with one cheek first. Niko leads with his eyebrows and
		# rounds his lips before his nod. Keep the two releases independent.
		var t := _gesture
		var grin := smoothstep(.05,.35,t)*(1.-smoothstep(.79,1.57,t))
		var cheek := smoothstep(.19,.48,t)*(1.-smoothstep(.87,1.52,t))
		var tail := smoothstep(.53,.76,t)*(1.-smoothstep(.96,1.5,t))
		person.smile = clampf(.06 + person.smile*.38 + (.345 if _lea else .188)*_attention
				+ (.506 if _lea else .637)*grin + .085*tail - .13*exchange, 0., 1.)
		person.corner = lerpf(person.corner, (.51 if _lea else -.31) + .24*lift - .36*cheek, _attention)
		person.brow = .09*_attention + .36*notice + .58*lift - .28*nod + .07*person.brow - .19*exchange
		person.inner_brow = lerpf(person.inner_brow, -.27 + .42*lift + .36*notice + .24*tail, _attention)
		person.squint = .16*_attention + .27*cheek - .42*lift - .24*notice - .12*tail
		# Link the blink to a nod. Suppress the ambient blink just before
		# and after this one so a passing visitor gets one clean gesture.
		var lid_time := t - (.414 if _lea else .326)
		var suppress := 1.-smoothstep(.155,.33,absf(lid_time-.069))
		person.blink = maxf(person.blink*(1.-suppress), Walker.eyelids(lid_time))
		var beat := t * (1. if _lea else 1.19)
		var first := smoothstep(.102,.282,beat)*(1.-smoothstep(.304,.496,beat))
		var seal := smoothstep(.336,.48,beat)*(1.-smoothstep(.499,.61,beat))
		var release := smoothstep(.50,.644,beat)*(1.-smoothstep(.683,.928,beat))
		person.jaw = (.85 if _lea else .79)*first + (.53 if _lea else .39)*release
		person.purse = (.20 if _lea else .75)*first - .73*seal + (.64 if _lea else .16)*release


var _lea := Contact.new()
var _niko := Contact.new()


func configure(player: CharacterBody3D, shop: Vector3, clock: Vector3) -> void:
	name = "JobContacts"
	_lea.dress(player, shop, SHOP_OFFSET, true)
	_niko.dress(player, clock, CLOCK_OFFSET, false)
	add_child(_lea)
	add_child(_niko)


func show_contacts(lea: bool, niko: bool) -> void:
	_lea.attend(lea)
	_niko.attend(niko)


func greet() -> void:
	_lea.greet()
	_niko.greet()
