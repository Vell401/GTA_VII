extends SceneTree

## The regression checks decoded imports, not the presence of files on disk.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Steps := preload("res://scripts/game/player/footsteps.gd")
const Fleet := preload("res://scripts/game/session/fleet.gd")
const Menu := preload("res://scripts/audio/menu_sounds.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")
const SceneAudio := preload("res://scripts/audio/soundscape.gd")
const TransitAudio := preload("res://scripts/game/transit/transit_audio.gd")
const Actor := preload("res://scripts/mobility/motion_actor.gd")
var _errors: Array[String] = []
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(label)
		push_error(label)


func _run() -> void:
	var fleet := Fleet.new()
	var profiles := {}
	for id in fleet.entries:
		var profile := Sounds.Profiles.for_model(id)
		_check(not profile.is_empty(), id)
		profiles[profile] = true
		_loop("motor_" + profile)
		if fleet.entries[id].group != "vehicle":
			_loop(TransitAudio.detail_for(profile))
		elif profile not in ["arc", "kelp"]:
			_loop("load_" + profile)
			_loop("pull_" + profile)
	for key in ["road", "rubber", "wake", "track", "wind", "passby", "reverse",
			"fountain", "wheel", "waterline", "loose", "scrub", "air_car", "coast_light",
			"coast_deep", "coast_heavy", "hydraulic"]:
		_loop(key)
	for one in ["bite", "shift", "spill", "lift0", "lift1", "sport_key", "truck_key", "gear_lock", "latch"]:
		var transient := Sounds.clip(one) as AudioStreamWAV
		_check(transient.loop_mode == AudioStreamWAV.LOOP_DISABLED, one + " stops")
	_check(Sounds.clip("rubber").get_length() >= 7.0, "Sustained tyre slip has no short repeat")
	_check_driving(fleet)
	for id in Sounds.STEREO:
		var bed := Sounds.clip(id) as AudioStreamOggVorbis
		_check(bed.loop and bed.get_length() > 10, id)
	for style in ["concrete", "brick", "stone", "lawn", "gravel", "path", "wood", "run", "sandal", "business"]:
		var stamps := {}
		for i in 4:
			var step := Sounds.clip("step_" + style + str(i)) as AudioStreamWAV
			_check(step.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Non-looping " + style)
			stamps[hash(step.data)] = true
		_check(stamps.size() == 4, "Varied " + style)
	_check(Steps.PASSER_DB < Steps.WALK_DB and Steps.WALK_DB < Steps.RUN_DB and
			Steps.RUN_DB <= -22 and Steps.RUN_DB < Steps.LAND_DB, "Quiet footsteps")
	for id in Menu.LEVELS:
		var clip := Sounds.clip("ui_" + id)
		_check(clip.get_length() < .25 and Menu.LEVELS[id] <= -16, id)
	_check(Menu.LEVELS.browse < Menu.LEVELS.accept, "Quiet selection")
	_check_sprint()
	var ui := Menu.new()
	root.add_child(ui)
	paused = true
	ui.cue("open")
	ui.cue("browse")
	_check(ui.can_process() and ui.get_child_count() == 1 and ui.get_child(0).playing,
			"Audible pause menu and browse debounce")
	paused = false
	ui.free()
	var scene := SceneAudio.new()
	root.add_child(scene)
	scene.configure(preload("res://tools/city_editor/document.gd").new())
	_check(scene._reverb != null and scene._filter != null, "Acoustic buses")
	var patch := Paving.make("gravel", "rect", PackedVector3Array([Vector3(-3,0,-3), Vector3(3,0,3)]))
	var surface := Paving.build(patch)
	scene.add_child(surface)
	surface.transform = patch.pose
	await physics_frame
	await physics_frame
	_check(Steps.surface(scene, Vector3.ZERO) == "gravel", "Read the actual foot contact")
	var actor := Actor.new()
	actor.vehicle_size("juniper")
	actor.active = true
	actor.mode = "car"
	actor.speed = 8.5
	var motion := preload("res://scripts/mobility/city_motion.gd").new()
	scene.add_child(motion)
	motion.actors.append(actor)
	scene._select_traffic(motion, Vector3.ZERO)
	scene._move_traffic(.1, false, Vector3.ZERO)
	_check(scene._traffic.size() == 1, "Nearby traffic")
	scene._select_traffic(motion, Vector3.RIGHT * 120)
	_check(scene._traffic.is_empty(), "Distant traffic released")
	scene.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("SOUNDSCAPE_CHECK ", JSON.stringify({"checks": _checks, "errors": _errors,
			"models": fleet.entries.size(), "profiles": profiles.size()}))
	quit(0 if _errors.is_empty() else 1)


func _check_sprint() -> void:
	var runner := preload("res://scripts/game/player/avatar.gd").new()
	root.add_child(runner)
	# Exercise the sustained run and the transition back to rest. A footfall
	# uses the main player. The only secondary sound allowed here is clothing.
	for frame in 540:
		var speed := 6.0 if frame < 390 else 0.0
		runner.animate(Vector3.FORWARD * speed, true, 1.0 / 60)
	var feet := runner._steps
	_check(feet.stream != null and feet.stream.resource_path.get_file().begins_with("step_run"),
			"Sprint retains running footsteps")
	var quiet := true
	for child: AudioStreamPlayer in feet.get_children():
		quiet = quiet and child.stream == Sounds.clip("cloth")
	_check(quiet, "No extra voice during sprint or recovery")
	runner.free()


func _check_driving(fleet: Fleet) -> void:
	var car := fleet.create("juniper", Transform3D.IDENTITY) as Fleet.Car
	root.add_child(car)
	car.set_driver(true)
	var tyres := car._audio._tyres
	for wheel in car.wheels:
		wheel.grounded = true
		wheel.rolling_speed = 15.0
		wheel.normal_load = 1.0
		wheel.lateral_speed = .72
	for i in 12:
		tyres.update(1.0 / 60, car.wheels, 15, 0, false)
	_check(tyres._road.playing and not tyres._squeal.playing, "No squeal on a gentle turn")
	for wheel in car.wheels:
		wheel.lateral_speed = 2.8
	for i in 12:
		tyres.update(1.0 / 60, car.wheels, 15, 0, false)
	_check(tyres._scrub.playing and not tyres._squeal.playing and not tyres._right.playing,
			"Tread scuffs before a slide develops")
	tyres.update(.1, car.wheels, 2.8, 1, false)
	_check(not tyres._squeal.playing, "No squeal at parking speed")
	tyres.update(.1, car.wheels, 15, 1, false)
	_check(tyres._squeal.playing and tyres._scrub.playing, "Rear wheels locked on asphalt")
	var left := tyres._squeal.stream as AudioStreamWAV
	var right := tyres._right.stream as AudioStreamWAV
	_check(tyres._right.playing and left.stereo and right.stereo and left.loop_end < right.loop_begin,
			"Left and right tyres sustain on separate stereo takes")
	var offset := tyres._offset
	for wheel in car.wheels:
		wheel.lateral_speed = 12.0
	for i in 65:
		tyres.update(1.0 / 60, car.wheels, 15, 0, false)
	_check(not tyres._released and tyres._offset == offset, "Slide sustains without triggering again")
	var tone := Vector2(tyres._squeal.volume_linear, tyres._right.volume_linear).length()
	_check(tone > .03 and tone < .65 * tyres._scrub.volume_linear,
			"Friction outlasts the sharper tone during a sustained skid")
	for wheel in car.wheels:
		wheel.grounded = false
	for i in 48:
		tyres.update(1.0 / 60, car.wheels, 15, 0, false)
	_check(tyres._released and not tyres._squeal.playing and not tyres._scrub.playing, "No contact in air")
	for wheel in car.wheels:
		wheel.grounded = true
		wheel.loose_surface = true
	tyres.update(.1, car.wheels, 15, 1, false)
	_check(tyres._loose.playing and not tyres._squeal.playing, "Gravel substitutes for rubber")
	for wheel in car.wheels:
		wheel.loose_surface = false
	tyres.update(.1, car.wheels, 15, 0, false)
	_check(tyres._offset != offset, "New turn starts elsewhere in the recording")
	var motor := car._audio
	for i in 90:
		motor.update(1.0 / 60, car, .22, .97, 0, false)
	var before := motor._rpm
	for i in 15:
		motor.update(1.0 / 60, car, .27, .97, 0, false)
	_check(motor._gear == 1 and motor._rpm < before, "Upshift drops RPM")
	for i in 40:
		motor.update(1.0 / 60, car, .27, 0, 0, false)
	_check(motor._coast.volume_linear > .12, "Lift-off reveals overrun")
	car.set_driver(false)
	_check(not tyres._loose.playing and not tyres._squeal.playing and not motor._coast.playing,
			"Driver layers stop on exit")
	car.free()
	var ev := fleet.create("arcflash", Transform3D.IDENTITY) as Fleet.Car
	root.add_child(ev)
	ev.set_driver(true)
	ev._audio.update(.1, ev, .58, .92, 0, false)
	_check(ev._audio._gear == 0 and not ev._audio._pull, "Electric traction never changes gear")
	ev.set_driver(false)
	ev.free()


func _loop(id: String) -> void:
	var sound := Sounds.clip(id) as AudioStreamWAV
	_check(sound and sound.loop_mode == AudioStreamWAV.LOOP_FORWARD and sound.loop_end > 0, id)
