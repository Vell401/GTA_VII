extends SceneTree

const Contacts := preload("res://scripts/game/jobs/contacts.gd")
const Jobs := preload("res://scripts/game/jobs/jobs.gd")
const Marea := preload("res://scripts/game/session/marea.gd")

var checks := 0
var errors: Array[String] = []
var player := CharacterBody3D.new()
var contacts := Contacts.new()
var space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	var jobs := Jobs.new()
	var shop := jobs.place("records")
	var clock := jobs.place("clock")
	# Instantiate the actual aprons, buildings and adjacent sidewalks only.
	var doc := Marea.Document.new()
	Marea.build(doc)
	for kind: String in ["road", "object", "surface"]:
		var rows := doc._rows(kind)
		for i in rows.size():
			var box := doc.bounds_for(kind, i).grow(4.0)
			if box.has_point(shop) or box.has_point(clock):
				root.add_child(doc._instantiate(kind, i, rows[i]))
	root.add_child(player)
	root.add_child(contacts)
	contacts.configure(player, shop, clock)
	space = player.get_world_3d().direct_space_state
	await physics_frame
	await physics_frame
	_check(not contacts._lea.visible and not contacts._niko.visible, "No contacts before accepting a job")
	_check(contacts._lea._people[0].look != contacts._niko._people[0].look and
			contacts._lea._people[0].haircut != contacts._niko._people[0].haircut, "Different Boardwalk silhouettes")
	await _meet(contacts._lea, shop, Vector3(10.32, .15, shop.z), true)
	await _meet(contacts._niko, clock, Vector3(-170.10, .15, clock.z), false)
	print("CONTACTS_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _meet(actor: Contacts.Contact, mark: Vector3, curb: Vector3, lea: bool) -> void:
	var title := str(actor.name)
	player.position = mark
	contacts.show_contacts(lea, not lea)
	await physics_frame
	await physics_frame
	_check(actor.visible and actor.near_count() == 1, title + " is present")
	_check(actor._focus.length() > actor._head.length(), title + " looks over before turning")
	var face := (mark - actor.position).normalized()
	_check(face.dot(-actor.basis.z) > .85, title + " faces the customer")
	var radius := mark.distance_to(actor.position)
	_check(radius > .8 and radius < 1.7, title + " leaves room to talk")
	var omit: Array[RID] = [actor._body.get_rid()]
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.80
	capsule.radius = .36
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = capsule
	test.collision_mask = 3
	test.transform = Transform3D(Basis.IDENTITY, actor.position + Vector3.UP * .93)
	test.exclude = omit
	_check(space.intersect_shape(test, 1).is_empty(), title + " stands clear of glass and pillars")
	test.exclude = []
	_check(not space.intersect_shape(test, 1).is_empty(), title + " has a physical body")
	for i in 12:
		test.transform = Transform3D(Basis.IDENTITY, curb.lerp(mark, i / 11.0) + Vector3.UP * .94)
		_check(space.intersect_shape(test, 1).is_empty(), title + " leaves the approach open")
	for i in 2:
		var shoe := actor.get_node("SoleContacts").multimesh.get_instance_transform(i) as Transform3D
		var sole := actor.to_global(shoe.origin)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sole + Vector3.UP * .3,
				sole - Vector3.UP * .4, 1, omit))
		_check(not hit.is_empty() and absf(sole.y - hit.position.y - .006) < .008, title + " planted sole")
	var idle := actor._batches._poses.get_pixel(12, 0)
	contacts.greet()
	contacts.show_contacts(false, false)
	var previous := idle
	var peak_turn := 0.
	var max_blink := 0.
	var max_jaw := 0.
	var max_smile := 0.
	var max_sway := 0.
	var max_round := 0.
	var max_press := 0.
	var max_squint := 0.
	var min_squint := 0.
	var max_angle := 0.
	var jaw_previous := 0.
	var peak_jaw_step := 0.
	var palm := Vector3.ZERO
	for tick in 120:
		actor._physics_process(1./60.)
		var pose := actor._batches._poses
		var frame := pose.get_pixel(12, 0)
		var rotation := Quaternion(frame.r,frame.g,frame.b,frame.a)
		var before := Quaternion(previous.r,previous.g,previous.b,previous.a)
		peak_turn = maxf(peak_turn, before.angle_to(rotation))
		previous = frame
		var features := pose.get_pixel(Contacts.Crowd.Cast.FACE, 0)
		var expression := pose.get_pixel(Contacts.Crowd.Cast.EXPRESSION, 0)
		max_jaw = maxf(max_jaw, features.a)
		peak_jaw_step = maxf(peak_jaw_step,absf(features.a-jaw_previous))
		jaw_previous = features.a
		max_smile = maxf(max_smile, features.b)
		max_round = maxf(max_round,expression.g)
		max_press = minf(max_press,expression.g)
		max_squint = maxf(max_squint,expression.a)
		min_squint = minf(min_squint,expression.a)
		max_angle = maxf(max_angle,absf(expression.r))
		var swing := Vector2(pose.get_pixel(3,0).a-1., pose.get_pixel(5,0).a-1.)
		max_sway = maxf(max_sway, swing.length())
		max_blink = maxf(max_blink, actor._people[0].blink)
		if tick == 32:
			palm = rotation * Vector3.LEFT
			_check(actor.visible and idle != frame, title + " responds after the task advances")
	_check(peak_turn < .25, title + " continuous wrist rotation, peak radians %f" % peak_turn)
	_check(palm.dot(Vector3.FORWARD if lea else Vector3.UP) > .52, title + " palm direction")
	_check(max_blink > .99 and max_jaw > .69 and max_smile > .70, title + " expressive greeting")
	_check(peak_jaw_step < .21, title + " continuous jaw motion")
	_check(max_round > .5 and max_press < -.6, title + " lip seal and rounding")
	_check(max_squint - min_squint > .45 and max_angle > .26, title + " cheek and lid response")
	_check(max_sway <= .01801 and (max_sway > .001) == lea, title + " loose curls react within limits")
	_check(actor._batches._poses.get_pixel(Contacts.Crowd.Cast.FACE, 0).a == 0., title + " closes mouth")
	_check(actor.visible and actor._gesture == actor.GREETING, title + " settles without vanishing")
	player.position = mark + Vector3.BACK * 40
	await physics_frame
	await physics_frame
	_check(not actor.visible and not actor.is_physics_processing() and actor._body.collision_layer == 0,
			title + " leaves and releases the pavement")
