extends SceneTree

## Bake the game's in-place poses for the portable Boardwalk characters.
## Run with --headless --path . --fixed-fps 60 --script res://tools/people/sample_poses.gd
## Append -- --code=LB1-XXXX-XXXX-XXXX to bake one outfit from the wardrobe.
const Avatar := preload("res://scripts/game/player/avatar.gd")
const Studio := preload("res://scripts/life/fitting_room.gd")
const Crowd := Avatar.Crowd
const Cast := Avatar.Cast
const Styles := Avatar.Styles
const DESTINATION := "res://.godot/boardwalk/"
const FPS := 30
const MIRROR := Vector3(-1.,1.,1.)
# The last joint in the in-game texture is for a removable cup, phone or
# camera. The courier strap and market basket are part of the outfit.
const REST := [Cast.HIP_REST, Cast.CHEST_REST, Cast.HEAD_REST,
		Crowd.SHOULDER*MIRROR, Crowd.ELBOW*MIRROR, Crowd.SHOULDER, Crowd.ELBOW,
		Crowd.HIP*MIRROR, Crowd.KNEE*MIRROR, Crowd.ANKLE*MIRROR, Crowd.HIP, Crowd.KNEE, Crowd.ANKLE]

class SilentSteps extends Avatar.Footsteps:
	func takeoff() -> void:
		pass


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var outfit := {}
	var code := ""
	var presets := args.size() == 1 and args[0] == "--residents"
	if not args.is_empty() and not presets:
		if args.size() == 1 and args[0].begins_with("--code="):
			outfit = Styles.parse_code(args[0].trim_prefix("--code="))
		if outfit.is_empty():
			printerr("Invalid Boardwalk outfit. Expected -- --code=LB1-XXXX-XXXX-XXXX or -- --residents")
			quit(1)
			return
		code = Styles.code(outfit)
	var target := "residents" if presets else ("poses" if code.is_empty() else code)
	var output := DESTINATION + target + ".json"
	var avatar := Avatar.new()
	avatar._steps.free()
	avatar._steps = SilentSteps.new()
	avatar.hide() # Suppress contact sounds while exercising the landing controller.
	root.add_child(avatar)
	var looks := []
	var count := Styles.RESIDENTS.size() if presets else (Cast.Look.size() if outfit.is_empty() else 1)
	for slot in count:
		var data := Styles.resident(slot) if presets else (Styles.fresh(slot) if outfit.is_empty() else outfit)
		var id: int = data.look
		var actor := Studio.Performer.new()
		root.add_child(actor)
		actor.fit(data)
		var palette := []
		for color: Color in Cast._palette(actor.person):
			palette.append([color.r, color.g, color.b])
		var street := Crowd.new()
		root.add_child(street)
		street._controlled = true
		street._people.append(actor.person)
		street._batches = actor._batches
		avatar.apply_style(data)
		var clips := {}
		actor.person.phase = fposmod(.7 + id*2.39996, TAU)
		var blink := _blink_time(actor.person)
		if blink == 0.:
			push_error("No complete blink for look %d" % id)
			quit(1)
			return
		var offset := roundi(5.*sin(actor.person.phase))
		clips.Idle = _street(street, false, blink - (13.+offset)/FPS)
		clips.Walk = _street(street, true, blink - (39.+offset)/FPS)
		clips.Run = _run(avatar, blink - (46.-offset)/FPS)
		clips.Greet = _greet(actor, blink - 2.4)
		clips.Jump = _jump(avatar, blink - 2., actor.person.phase)
		var look := {"id":id, "name":Styles.TITLES[id], "cut":actor.person.haircut,
				"palette":palette, "clips":clips}
		if presets:
			code = Styles.code(data)
			look.name = Styles.RESIDENTS[slot][0]
			look.slug = Styles.RESIDENTS[slot][1]
		if not code.is_empty():
			look.merge({"code":code, "shape":actor.person.head_shape,
					"detail":actor.person.skin_detail, "width":actor.person.width})
		looks.append(look)
		street.free()
		actor.free()
	avatar.free()
	DirAccess.make_dir_recursive_absolute(DESTINATION)
	var file := FileAccess.open(output, FileAccess.WRITE)
	if not file:
		push_error("Cannot open %s (%s)" % [output, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	file.store_string(JSON.stringify({"fps":FPS, "looks":looks}, "", false))
	file.flush()
	var error := file.get_error()
	file.close()
	print("BOARDWALK_POSES ", looks.size(), " look" if looks.size() == 1 else " looks",
			", ", FPS, " fps, ", output, " ", error_string(error))
	quit(0 if error == OK else 1)


func _blink_time(person: Cast.Appearance) -> float:
	# Find a closed-lid sample in the real expression track. Align it with
	# a keyframe in each loop. The quiet interval before this blink leaves
	# room for the contact's nod and the player's landing to drive the lids.
	var previous := 0.
	var candidate := 0.
	for i in 20*FPS*4:
		var time := float(i)/(FPS*4)
		person.express(time, 0.)
		if person.blink != 1. or time-previous < .1:
			continue
		# Use an isolated blink in the short cycles. Keep the second blink
		# of the longer idle clear of the last second's transition.
		if candidate > 0. and time-candidate > 3. and time-candidate < 4.4:
			return candidate
		candidate = time if time-previous > 3. else 0.
		previous = time
	return 0.


func _street(street: Crowd, walking: bool, start: float) -> Array:
	var person := street._people[0]
	var stride := Crowd.WALK_STRIDES[person.look]
	var pace := 1.26 + .09*sin(person.phase)
	if person.look in [Cast.Look.COURIER, Cast.Look.RUNNER]:
		pace += .18
	elif person.look == Cast.Look.MARKET:
		pace -= .22
	var ticks := roundi(FPS*stride/pace)
	var length := ticks*4 if walking else FPS*6
	var frames := []
	# Record a second of lead-in at the same gait. A zero delta makes
	# the route solver take its exact requested pace without acceleration.
	for i in range(-FPS, length):
		var distance := stride*(float(posmod(i,ticks))/ticks-person.phase/TAU) if walking else 0.
		street._time = start + float(i)/FPS
		street.begin_walkers(0.)
		street.draw_walker(0, Vector3.ZERO, Vector3.FORWARD, distance, FPS*stride/ticks if walking else 0., 1.)
		street.finish_walkers(Vector3.ZERO, 0.)
		frames.append(_frame(street._batches, person))
	return _loop(frames)


func _run(avatar: Avatar, start: float) -> Array:
	avatar.reset(0.)
	avatar._gait = 1.
	avatar._run = 1.
	var frames := []
	# Six complete strides. Drive the player's steady sprint directly
	# by phase so the two heel strikes fall exactly eight samples apart.
	for i in range(-FPS, 16*6):
		avatar._phase = TAU*posmod(i,16)/16.
		avatar._clock = start + float(i)/FPS
		avatar._pose(Avatar.RUN_STRIDE, true)
		frames.append(_frame(avatar._rig, avatar._wardrobe[avatar._outfit]))
	return _loop(frames)


func _greet(actor: Studio.Performer, start: float) -> Array:
	actor._time = start - .6
	actor.sample(.6, false)
	var frames := []
	for i in range(FPS*2+1):
		actor.sample(0. if i == 0 else 1./FPS, false)
		frames.append(_frame(actor._batches, actor.person))
		if i == 6:
			actor._gesture = 0.
	return frames


func _jump(avatar: Avatar, start: float, phase: float) -> Array:
	avatar.reset(0.)
	avatar._clock = start
	avatar._phase = phase
	avatar._rest_lead = 1. if cos(phase-.28) >= 0. else -1.
	var frames := []
	var speed := 0.
	var height := 0.
	# Same semi-implicit step as Player._move. The controller handles
	# take-off, lead leg, tuck, first contact, compression and recovery.
	var dt := .5/FPS
	for tick in 79:
		if tick == 12:
			speed = 6.1
		elif height > 0.:
			speed -= 21.*dt
		else:
			speed = 0.
		height = maxf(0., height + speed*dt)
		avatar.animate(Vector3.UP*speed, height == 0., dt)
		if tick%2 == 0:
			frames.append(_frame(avatar._rig, avatar._wardrobe[avatar._outfit], height))
	return frames


func _frame(rig: Cast, person: Cast.Appearance, height := 0.) -> Array:
	var frame := []
	for joint in REST.size():
		var q := rig._poses.get_pixel(joint*2, 0)
		var t := rig._poses.get_pixel(joint*2+1, 0)
		frame.append_array([q.r, q.g, q.b, q.a, t.r, t.g+height, t.b])
	frame.append_array([person.blink, person.brow, person.eyes.x, person.eyes.y, person.smile,
			person.jaw, person.corner, person.purse, person.inner_brow, person.squint])
	return frame


func _loop(frames: Array) -> Array:
	# The gait is periodic, breathing and glances are not. Overlap frames
	# one period apart and blend around each rest pivot, not the world origin.
	var output := frames.slice(FPS)
	for i in FPS:
		var weight := smoothstep(0., FPS, i)
		var a: Array = output[output.size()-FPS+i]
		var b: Array = frames[i]
		for j in REST.size():
			var k := j*7
			var pivot: Vector3 = REST[j]
			var qa := Quaternion(a[k], a[k+1], a[k+2], a[k+3])
			var qb := Quaternion(b[k], b[k+1], b[k+2], b[k+3])
			var pa := qa*pivot + Vector3(a[k+4], a[k+5], a[k+6])
			var pb := qb*pivot + Vector3(b[k+4], b[k+5], b[k+6])
			var q := qa.slerp(qb, weight).normalized()
			var t := pa.lerp(pb, weight) - q*pivot
			a[k] = q.x
			a[k+1] = q.y
			a[k+2] = q.z
			a[k+3] = q.w
			a[k+4] = t.x
			a[k+5] = t.y
			a[k+6] = t.z
		for k in range(REST.size()*7, a.size()):
			a[k] = lerpf(a[k], b[k], weight)
	output.append(output.front())
	return output
