extends SceneTree

## godot --path . --script res://tools/game/player/capture_cast.gd
## Default: studio line-up. -- --neighbors photographs the six new faces
## and Lea on location. -- --reel [--proof] records the Marea street passes.
const Crowd := preload("res://scripts/life/pedestrians.gd")
const Look := Crowd.Cast.Look
const ROLES := [Look.BAY, Look.LEA, Look.NIKO, Look.CREW, Look.COURIER, Look.MARKET]
const HEIGHTS := [1.02, .95, 1.05, .97, 1.04, .92]
const NEIGHBORS := [Look.BARISTA,Look.SKATER,Look.MARINER,Look.RUNNER,Look.PHOTOGRAPHER,Look.VISITOR]
const SCALES := [.945,1.01,1.044,.974,.956,1.016]
const SIZE := Vector2i(2000, 900)
const WARM := 8
var screen := SubViewport.new()
var camera: Camera3D
var stage: Node3D
var directory: String


func _initialize() -> void:
	_run.call_deferred()


func _light(direction: Vector3, color: Color, power: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = power * (.52 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.)
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 15
	light.shadow_normal_bias = .5
	light.light_angular_distance = 0.0
	screen.add_child(light)
	light.look_at(direction)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var renderer := RenderingServer.get_current_rendering_method()
	directory = "res://.godot/cast/" + renderer + "/"
	DirAccess.make_dir_recursive_absolute(directory)
	screen.size = SIZE
	screen.msaa_3d = Viewport.MSAA_4X
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var options := OS.get_cmdline_user_args()
	if "--street" in options or "--reel" in options or "--portraits" in options \
			or "--acting" in options or "--neighbors" in options:
		await _street()
		return
	stage = Node3D.new()
	camera = Camera3D.new()
	screen.add_child(stage)
	screen.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#b6c1c4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#eff3ff")
	env.ambient_light_energy = .45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .79
	env.ssao_enabled = renderer == "forward_plus"
	env.ssao_radius = .38
	env.ssao_intensity = 2.
	camera.environment = env
	_light(Vector3(-1,-.82,.77), Color("#ffe8cd"), 1.55, true)
	_light(Vector3(.54,-.22,-1), Color("#ffdfb2"), 1.9, false)
	var floor_mesh := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#859197")
	mat.roughness = 1.
	var plane := PlaneMesh.new()
	plane.size = Vector2(180, 180)
	plane.material = mat
	floor_mesh.mesh = plane
	screen.add_child(floor_mesh)
	var ground := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = WorldBoundaryShape3D.new()
	ground.add_child(collision)
	screen.add_child(ground)
	await physics_frame
	await physics_frame
	for i in ROLES.size():
		_actor(ROLES[i], (2.5-i)*.81, HEIGHTS[i], [2.67,.26,-.36,.22,-.76,.41][i], 1., true)
	await _shoot("cast", 5.12, .95)
	_clear()
	for view in [0.,PI*.5,PI,-PI*.5]:
		for i in ROLES.size():
			_actor(ROLES[i], (2.5-i)*.81, HEIGHTS[i], view)
		await _shoot("turn-%03d" % posmod(roundi(rad_to_deg(view)),360),5.12,.95)
		_clear()
	for i in 3:
		_actor(ROLES[i], (1-i)*.47, 1., .42 if i==1 else -.25)
	await _shoot("portraits", 1.47, 1.533)
	_clear()
	for i in 3:
		_actor(ROLES[i+3], (1-i)*.46, 1., -.18 if i==1 else .26)
	await _shoot("neighbors", 1.42, 1.54)
	_clear()
	for i in 6:
		_actor(Look.BAY + i/2, (2.5-i)*.758, 1., .07 if i%2==0 else PI-.12)
	await _shoot("wardrobe", 4.66, .90)
	_clear()
	for i in 6:
		_actor(i, (2.5-i)*.81, 1., .14, 14.)
	await _shoot("mid", 5.12, .91)
	_clear()
	for i in 6:
		_actor(i, (2.5-i)*.81, 1., .14, 48.)
	await _shoot("far", 5.12, .91)
	_clear()
	for view in [0.,PI*.5,PI,-PI*.5]:
		for i in NEIGHBORS.size():
			_actor(NEIGHBORS[i],(2.5-i)*.83,SCALES[i],view)
		await _shoot("street-%03d" % posmod(roundi(rad_to_deg(view)),360),5.24,.928)
		_clear()
	for distance in [1.,14.,48.]:
		for i in NEIGHBORS.size():
			_actor(NEIGHBORS[i],(2.5-i)*.83,SCALES[i],[.37,2.38,-.37,.59,-.34,.32][i],distance,true)
		await _shoot("street-%02d" % int(distance),5.24,.928)
		_clear()
	for row in 2:
		for i in 3:
			_actor(NEIGHBORS[3*row+i], (1-i)*.50, 1., .42 if i==1 else -.25)
		await _shoot("street-heads-%d"%row,1.51,1.525)
		_clear()
	print("CAST_CAPTURE ", renderer, " ", SIZE, " ", RenderingServer.get_video_adapter_name(), " warmup=", WARM)
	quit()


func _street() -> void:
	const District := preload("res://scripts/game/session/district.gd")
	const Contacts := preload("res://scripts/game/jobs/contacts.gd")
	var lighting := preload("res://scripts/world/coastal_lighting.gd").new()
	var player := District.Player.new()
	var district := District.new()
	var contacts := Contacts.new()
	var jobs := preload("res://scripts/game/jobs/jobs.gd").new()
	var reel := "--reel" in OS.get_cmdline_user_args()
	screen.size = Vector2i(1920, 1080)
	screen.msaa_3d = Viewport.MSAA_2X
	screen.add_child(lighting)
	screen.add_child(player)
	screen.add_child(district)
	if district.build(null, District.Fleet.new(), player) != OK:
		quit(1)
		return
	player.set_process_unhandled_input(false)
	camera = player.camera
	lighting.follow(camera, [], district, district.fixtures)
	var home := district.home
	player.spawn_at(home.origin, home.origin + Vector3.UP*1.65 - home.basis.z*12.)
	district.add_child(contacts)
	contacts.configure(player, jobs.place("records"), jobs.place("clock"))
	if "--acting" in OS.get_cmdline_user_args():
		await _acting(player, lighting, contacts, jobs)
		return
	var neighbors := "--neighbors" in OS.get_cmdline_user_args()
	if neighbors or "--portraits" in OS.get_cmdline_user_args():
		player.set_physics_process(false)
		player._avatar.hide()
		if neighbors and await _lea_sunset(player, lighting, contacts, jobs) != OK:
			quit(1)
			return
		var error := await _quay_portraits(player, lighting, neighbors)
		quit(0 if error == OK else 1)
		return
	if reel:
		await _reel(player, lighting, contacts, jobs)
		return
	await _save("home")
	player.set_physics_process(false)
	for i in 30:
		player._avatar.animate(-home.basis.z * 1.75, true, 1./60.)
	camera.fov = 35
	camera.look_at_from_position(home.origin-home.basis.z*2.7+home.basis.x*.85+Vector3.UP*1.48,
			home.origin+Vector3.UP*1.12)
	await _save("player")
	for lea in [true, false]:
		var mark := jobs.place("records" if lea else "clock")
		player.global_position = mark
		player._avatar.hide()
		var target := contacts._lea if lea else contacts._niko
		contacts.show_contacts(lea, not lea)
		camera.fov = 39.
		camera.look_at_from_position(mark+Vector3.UP*1.65, target.global_position+Vector3.UP*(1.39 if lea else 1.52))
		lighting.set_evening(false)
		for i in 50:
			await physics_frame
		await _save("lea" if lea else "niko")
		if lea:
			# Inspect eyelids, hairline and lip seam at the scale of sheet B.
			var standing := camera.global_transform
			player.global_position = mark + target.basis.x*.25
			camera.fov = 21.
			camera.look_at_from_position(player.global_position+target.basis.x*.22+Vector3.UP*1.516,
					target.global_position+Vector3.UP*1.479)
			for i in 111:
				await physics_frame
			await _save("lea-detail")
			# Additional lens study. Preserve the normal gameplay lens for
			# the control shot above and all other street comparisons.
			var eye := mark + target.basis.x*.71 + Vector3.UP*1.516
			var face := target.global_position+Vector3.UP*1.48
			camera.look_at_from_position(eye,face)
			camera.fov = 18.5
			_portrait_lens(eye.distance_to(face))
			lighting.set_time_minutes(17*60+15)
			await _save("lea-portrait")
			camera.attributes = null
			player.global_position = mark
			camera.global_transform = standing
			camera.fov = 39.
		lighting.set_evening(true)
		await _save("lea-evening" if lea else "niko-evening")
	print("STREET_CAPTURE ", RenderingServer.get_current_rendering_method(), " ", screen.size, " ",
			RenderingServer.get_video_adapter_name(), " warmup=", WARM)
	quit()


## Catch the end of the greeting when the shop visitor steps across to
## the lens. The eyes follow first, with the shoulders still turned away.
func _lea_sunset(player, lighting, contacts, jobs) -> Error:
	screen.size = Vector2i(1040,1440)
	lighting.set_time_minutes(17*60+17)
	var lea: Node3D = contacts._lea
	var mark: Vector3 = jobs.place("records")
	var axis := lea.basis.x
	var eye := mark + axis*.75 + Vector3.UP*1.463
	var target := lea.global_position + Vector3.UP*1.422 + axis*.034
	camera.look_at_from_position(eye,target)
	camera.fov = 21.1
	_portrait_lens(eye.distance_to(target)-.09,.34)
	player.global_position = mark
	contacts.show_contacts(true,false)
	for tick in range(-42,86):
		if tick == 0:
			contacts.greet()
		player.global_position = mark+axis*(-.08+.83*smoothstep(77.,83.,tick))
		await physics_frame
		await RenderingServer.frame_post_draw
	# Hold the sampled pose briefly while the temporal history settles.
	lea.set_physics_process(false)
	for i in WARM:
		await RenderingServer.frame_post_draw
	var result := screen.get_texture().get_image().save_jpg(directory+"lea-sunset.jpg",.97)
	print("LEA_SUNSET ",screen.size," ",error_string(result))
	contacts.show_contacts(false,false)
	lea.set_physics_process(true)
	return result


## Same camera height, lens and scale for a side-by-side comparison.
## Use the district sky and sun alone. No extra light or colour pass.
func _quay_portraits(player, lighting, neighbors: bool) -> Error:
	stage = Node3D.new()
	screen.add_child(stage)
	screen.size = Vector2i(800,960)
	var sheet := Image.create_empty(2400,1920,false,Image.FORMAT_RGB8)
	var cast := NEIGHBORS if neighbors else ROLES
	var marks := [8.7,-7.,17.8,-9.6,5.6,-4.5] if neighbors else [17.,12.2,15.7,2.6,-2.2,-7.]
	var bearings := [.88,.49,.83,1.22,-2.78,.42] if neighbors else [-2.57,.71,3.10,.42,-2.95,.26]
	var turns := [.32,-.28,.24,-.22,.32,-.14] if neighbors else [-.48,.38,-.27,.28,-.46,.35]
	lighting.set_time_minutes(16*60+33 if neighbors else 16*60+32)
	camera.fov = 30.
	_portrait_lens(1.28)
	for i in cast.size():
		# Keep the six marks clear of the moving crown shadows.
		var mark := Vector3(marks[i],.14,228.44)
		player.global_position = mark+Vector3.BACK*3.
		stage.position = mark
		_actor(cast[i],0.,1.,bearings[i]+turns[i])
		var eye := mark+Vector3.FORWARD.rotated(Vector3.UP,bearings[i])*1.28+Vector3.UP*1.55
		camera.look_at_from_position(eye,mark+Vector3.UP*1.493)
		for j in WARM*2:
			await RenderingServer.frame_post_draw
		var picture := screen.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(picture,Rect2i(Vector2i.ZERO,screen.size),Vector2i(i%3,i/3)*screen.size)
		_clear()
	var file := "newcomers.jpg" if neighbors else "quay-portraits.jpg"
	var result := sheet.save_jpg(directory+file,.97)
	print("QUAY_CAPTURE ",sheet.get_size()," ",error_string(result)," ",file)
	return result


## Sample a greeting at the actual quest doors. No pose overrides. Keep the
## camera fixed for the duration of a row to expose discontinuities.
func _acting(player, lighting, contacts, jobs) -> void:
	player.set_physics_process(false)
	player._avatar.hide()
	screen.size = Vector2i(640, 800)
	camera.fov = 18.5
	var sheet := Image.create_empty(2560, 1600, false, Image.FORMAT_RGB8)
	for row in 2:
		var lead := row == 0
		var subject: Node3D = contacts._lea if lead else contacts._niko
		var mark: Vector3 = jobs.place("records" if lead else "clock")
		lighting.set_time_minutes((17 * 60 + 15) if lead else (16 * 60 + 40))
		var axis := subject.basis.x * (1. if lead else -1.)
		player.global_position = mark + axis * .28
		contacts.show_contacts(lead, not lead)
		var eye := mark + axis * .69 + Vector3.UP * (1.531 if lead else 1.65)
		var target := subject.global_position + Vector3.UP * (1.488 if lead else 1.635)
		camera.look_at_from_position(eye, target)
		_portrait_lens(eye.distance_to(target) - .075)
		var ticks := [-5, 17, 30, 55] if lead else [-5, 14, 38, 63]
		for i in range(-52, 70):
			if i == 0:
				contacts.greet()
			await physics_frame
			await RenderingServer.frame_post_draw
			if i not in ticks:
				continue
			var still := screen.get_texture().get_image()
			still.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(still, Rect2i(Vector2i.ZERO, screen.size), Vector2i(ticks.find(i),row)*screen.size)
	var result := sheet.save_jpg(directory+"acting.jpg",.97)
	print("ACTING_CAPTURE ",sheet.get_size()," ",error_string(result))
	quit(0 if result == OK else 1)


func _portrait_lens(distance: float, amount := .22) -> void:
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		var lens := CameraAttributesPractical.new()
		lens.dof_blur_far_enabled = true
		lens.dof_blur_far_distance = distance+.21
		lens.dof_blur_far_transition = 2.
		lens.dof_blur_amount = amount
		camera.attributes = lens


## Stage a street pass using the same controller, poses, ground rays and
## LOD selection as the route simulation. Only the three paths are scripted.
func _passers(player: CharacterBody3D, shot: int) -> Crowd:
	var group := Crowd.new()
	screen.add_child(group)
	group.set_physics_process(false)
	group.explorer = player
	group._controlled = true
	for i in 3:
		var slot := i+3 if shot == 3 else i+3*(shot-4)
		var person := Crowd.Walker.new()
		person.wear(ROLES[slot] if shot == 3 else NEIGHBORS[slot])
		person.index = i
		person.width = 1.
		person.scale = HEIGHTS[slot] if shot == 3 else SCALES[slot]
		person.phase = [.88, 3.6, 1.65][i]
		group._people.append(person)
	group._batches.setup(group,group._people)
	return group


func _track_passers(group: Crowd, t: float) -> void:
	var origin := Vector3(19.75, .14, 228.22)
	var centre := origin + Vector3.LEFT*t*1.25
	var sweep := smoothstep(.08,3.98,t)
	var eye := centre + Vector3(-4.18+.31*sweep, 1.12+.25*sweep, .42+1.35*sweep)
	camera.fov = 35.5+1.5*sweep
	camera.look_at_from_position(eye,centre+Vector3.UP*.94)
	group.begin_walkers(1./60.)
	for i in 3:
		var speed: float = [1.18,1.45,1.07][i]
		var advance: float = [-.02,-.31,.29][i] + t*speed
		var at := origin+Vector3(-advance,0,(i-1)*.94)
		group.draw_walker(i,at,Vector3.LEFT,t*speed,speed,at.distance_squared_to(eye))
	group.finish_walkers(eye,1./60.)


## Keep to the quiet inner promenade, south of the workshops and clear
## of the palms at z=230.5 and the through walkers at z=233 and z=235.
func _track_neighbors(group: Crowd, t: float, side_view: bool) -> void:
	var sweep := smoothstep(.05,3.98,t)
	var origin: Vector3
	var eye: Vector3
	var target: Vector3
	if side_view:
		# Ease away from the head-on view towards the bay, spacing the
		# three silhouettes along the diagonal as the runner draws ahead.
		origin = Vector3(14.1,.14,228.04)
		target = origin + Vector3(-1.35*t,.945,0)
		var yaw := lerpf(.928,.74,sweep)
		eye = target+Vector3(-4.18*sin(yaw),.36-.21*sweep,-4.18*cos(yaw))
		camera.fov = 33.6
	else:
		# The board travels away from us through a clear centre lane.
		# Hold the lens on the two walkers approaching on either side.
		origin = Vector3(-6.6,.14,228.1)
		target = origin + Vector3(-1.17*t,.946,0)
		eye = target + Vector3(-5.96+1.79*sweep,.23+.24*sweep,.05-.25*sweep)
		camera.fov = 34.8
	camera.look_at_from_position(eye,target)
	group.begin_walkers(1./60.)
	for i in 3:
		var speed: float = [1.46,1.31,1.18][i] if side_view else [1.23,1.37,1.14][i]
		var heading := Vector3.RIGHT if not side_view and i == 1 else Vector3.LEFT
		var start := Vector3((i-1)*.56,0,(1-i)*.94) if side_view else \
				Vector3(-1.94 if i == 1 else 0.,0,(i-1)*1.17)
		var metres := t*speed
		var at := origin + start + heading*metres
		group.draw_walker(i,at,heading,metres,speed,at.distance_squared_to(eye))
	group.finish_walkers(eye,1./60.)


## Run at --fixed-fps 60. Save alternate frames for a 30 fps sequence.
## With --proof, sample only the critical phases of the same gestures.
func _reel(player, lighting, contacts, jobs) -> void:
	const TICKS := [216,216,336,240,240,240]
	var proof := "--proof" in OS.get_cmdline_user_args()
	directory += "proof/" if proof else "motion/"
	DirAccess.make_dir_recursive_absolute(directory)
	player.set_physics_process(false)
	player._avatar.hide()
	var frame := 0
	for shot in TICKS.size():
		var lead := shot == 0
		var walking := shot == 2
		var passers: Crowd
		var mark: Vector3 = jobs.place("records" if lead else "clock")
		lighting.set_evening(shot == 1)
		if shot >= 3:
			lighting.set_time_minutes([15*60+38,15*60+16,16*60+20][shot-3])
			player._avatar.hide()
			player.global_position = [Vector3(14.55,.14,226.28),Vector3(-13.1,.14,228.2),
					Vector3(8.7,.14,226.71)][shot-3]
			passers = _passers(player,shot)
		elif walking:
			camera.attributes = null
			mark = Vector3(-50.7,.15,12.98)
			player.spawn_at(mark, mark + Vector3(3.,1.65,0))
		else:
			player.global_position = mark
			contacts.show_contacts(lead, not lead)
		var subject: Node3D = contacts._lea if lead else contacts._niko
		if not walking and not passers:
			_portrait_lens(subject.global_position.distance_to(mark)+.15)
		# Let dynamic lighting and the temporal antialiasing history settle.
		for i in range(-18,TICKS[shot]):
			var t := maxf(i,0)/60.
			await physics_frame
			if shot >= 4:
				_track_neighbors(passers,t,shot == 5)
			elif passers:
				_track_passers(passers,t)
			elif walking:
				if i == 206:
					player._jump = .13
				var stride := 1. if i > 24 and i < 288 else 0.
				player._move(Vector3.RIGHT * stride, i >= 145 and i < 268, 1./60.)
				var feet: Vector3 = player.global_position
				feet.y = mark.y
				var yaw := lerpf(.84,-.64, smoothstep(.18,5.,t))
				camera.fov = 59.
				var arc := smoothstep(3.23,3.8,t)*(1.-smoothstep(3.88,4.52,t))
				camera.look_at_from_position(feet+Vector3(2.6*sin(yaw),1.27,-2.6*cos(yaw)),feet+Vector3(.1,1.14+.32*arc,0))
			else:
				if i == 63:
					contacts.greet()
				var widen := smoothstep(.49,1.58,t)
				var settle := smoothstep(2.14,3.53,t)
				var focus_y := lerpf(1.48,1.403,widen) if lead else lerpf(1.635,1.47,widen)
				focus_y = lerpf(focus_y,1.462 if lead else 1.596,settle)
				var focus: Vector3 = subject.global_position+Vector3.UP*focus_y
				var side := (mark-subject.global_position).normalized().cross(Vector3.UP)
				var offset := side*lerpf(.31,-.27,smoothstep(.04,3.54,t))
				player.global_position = mark+offset
				camera.fov = 22.+26.*widen-19.*settle
				var height := lerpf(1.52 if lead else 1.65,1.65,widen)
				var eye := mark+offset+Vector3.UP*height+side*.31*(1.-widen)
				camera.look_at_from_position(eye,focus+side*(.014+.038*widen))
			await RenderingServer.frame_post_draw
			if i < 0 or i%2:
				continue
			if not proof or i in [0,48,72,82,88,96,108,136,172,212,226,240,254,296] or (shot >= 4 and i == 238):
				var file := directory + "%04d.jpg" % frame
				if screen.get_texture().get_image().save_jpg(file,.96) != OK:
					push_error("Cannot save " + file)
					quit(1)
					return
			frame += 1
		if passers:
			passers.free()
	print("PEOPLE_MOTION ", frame, " ", screen.size, " ", RenderingServer.get_video_adapter_name())
	quit()


func _actor(cut: int, x: float, height: float, yaw: float, distance := 1., moving := false) -> void:
	var crowd := Crowd.new()
	stage.add_child(crowd)
	crowd.set_physics_process(false)
	var person := Crowd.Walker.new()
	if cut >= Look.CREW:
		person.wear(cut)
	else:
		person.look = cut
		person.outfit = cut
		person.haircut = cut
		person.top = Crowd.COLORS[cut]
		person.lower = Crowd.PANTS[cut]
		person.skin = Crowd.SKINS[cut]
		person.hair = Crowd.HAIR[cut]
	person.scale = height
	person.width = 1.
	person.phase = cut*.35
	if moving and cut == Look.LEA:
		person.idle = true
		person.activity = 1
	person.index = 0
	crowd._people.append(person)
	crowd._batches.setup(crowd, crowd._people)
	crowd.begin_walkers(.15)
	var pace := 1.2 if moving and (cut in [Look.BAY, Look.COURIER, Look.MARKET] or cut in NEIGHBORS) else 0.
	crowd.draw_walker(0, Vector3(x,0,0), Vector3.FORWARD.rotated(Vector3.UP, yaw), .57 if moving else 0., pace, distance*distance)
	crowd.finish_walkers(Vector3(0,1.65,-4), .016)


func _clear() -> void:
	for child in stage.get_children():
		child.free()


func _shoot(id: String, width: float, height: float) -> void:
	camera.fov = 16
	var distance := width*.5*SIZE.y/SIZE.x / tan(deg_to_rad(camera.fov*.5))
	camera.look_at_from_position(Vector3(0, height+.07, -distance), Vector3(0, height, 0))
	await _save(id)


func _save(id: String) -> void:
	for _frame in WARM:
		await RenderingServer.frame_post_draw
	var result := screen.get_texture().get_image().save_jpg(directory + id + ".jpg", .97)
	if result != OK:
		push_error("Cannot save " + id)
