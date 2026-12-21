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
	var _gaze := 0.0
	var _gesture := GREETING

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
		entry.position = Vector3(1.12 if lea else -1.32, 2.48, -1.13)
		entry.light_color = Color("#ffcf9c")
		entry.light_energy = 1.6 if lea else 2.7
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
		var aim := clampf(atan2(-local.x, -local.z), -.96, .96)
		var attention := 1.0 - smoothstep(4.0, 9.0, sqrt(distance))
		_gaze = move_toward(_gaze, aim * attention, delta * 2.5)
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
		var nod := -.12 * sin(_gesture * 8.0) * weight
		var breath := sin(_time*1.14 + person.phase)
		var pitch := (.095 if _lea else -.02) + .012 * breath
		var look := Quaternion(Vector3.UP, _gaze) * Quaternion(Vector3.RIGHT, nod + pitch)
		look *= Quaternion(Vector3.FORWARD, .025 * breath + (.047 if _lea else -.026))
		_batches.blend_joint(2, HEAD_REST, _batches.posed_point(2, HEAD_REST), look, .88)
		if weight == 0.0:
			return
		# Lea waves, Niko reaches to take the roll. Bend the elbow in the
		# local shoulder frame without moving the hips or either planted foot.
		var shoulder := Vector3(.193, 1.372, .001)
		var elbow := Vector3(.254, 1.123, .010)
		var wrist := Vector3(.286, .880, -.025)
		var start := _batches.posed_point(5, shoulder)
		var target := Vector3(.37 + .072 * sin(15.0 * _gesture), 1.5, -.27) if _lea else Vector3(.17, 1.20, -.45)
		var hand := _batches.posed_point(6, wrist).lerp(target, weight)
		var middle := Cast.bend(start, hand, Vector3(.58, -1, .34), .256, .248)
		_bone_segment(0, 5, shoulder, elbow, start, middle)
		_bone_segment(0, 6, elbow, wrist, middle, hand)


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
