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
	var keys := {}
	var departures := {}
	var cars := 0
	for id in fleet.entries:
		var profile := Sounds.Profiles.for_model(id)
		_check(not profile.is_empty(), id)
		profiles[profile] = true
		if fleet.entries[id].group == "vehicle":
			cars += 1
			var tune: Vector3 = Sounds.Profiles.TUNES.get(id, Vector3.ZERO)
			_check(tune.is_finite() and tune[tune.min_axis_index()] > 0, id + " has a vehicle tune")
		_loop("motor_" + profile)
		if fleet.entries[id].group != "vehicle":
			_loop(TransitAudio.detail_for(profile))
		elif profile not in ["arc", "kelp"]:
			_loop("load_" + profile)
			_loop("pull_" + profile)
			var engine: Dictionary = Sounds.Profiles.ENGINES[profile]
			_loop("exhaust_" + engine.pipe)
			_loop("intake_" + engine.pipe)
			_loop("coast_" + engine.coast)
			var key := Sounds.Profiles.startup(id)
			_check(not keys.has(key.clip), id + " has its own starter and idle")
			keys[key.clip] = true
			var starter := Sounds.clip(key.clip) as AudioStreamWAV
			var idle_at := float(starter.loop_begin) / starter.mix_rate
			var idle_end := float(starter.loop_end) / starter.mix_rate
			_check(starter.loop_mode == AudioStreamWAV.LOOP_FORWARD and idle_at > key.catch
					and idle_end > idle_at + .75, "%s idle loop after ignition (mode %d, %.3f–%.3f s)" %
					[id, starter.loop_mode, idle_at, idle_end])
			var launch := Sounds.clip("launch_" + engine.pipe) as AudioStreamWAV
			var gentle := Sounds.clip(key.depart) as AudioStreamWAV
			for take: AudioStreamWAV in [starter, gentle, launch]:
				_check(take.format == AudioStreamWAV.FORMAT_16_BITS, take.resource_path + " imported as PCM16")
			_check(not departures.has(key.depart), id + " has its own gentle start")
			departures[key.depart] = true
			_check(launch.loop_mode == AudioStreamWAV.LOOP_DISABLED, id + " throttle attack ends")
			_check(gentle.loop_mode == AudioStreamWAV.LOOP_DISABLED and gentle != launch
					and gentle.get_length() > 1.8, id + " independent gentle pull-away")
	_check(cars == Sounds.Profiles.TUNES.size(), "No orphan vehicle tunes")
	_check(keys.size() == Sounds.Profiles.STARTERS.size() + Sounds.Profiles.STARTER_OVERRIDES.size(),
			"No orphan startup pairs")
	_check(Sounds.Profiles.for_model("meridian_gt") == "super", "Meridian GT uses the V12 bank")
	for key in ["road", "road_car", "rubber", "wake", "track", "wind", "passby", "reverse",
			"fountain", "wheel", "waterline", "loose", "scrub", "air_car", "ev_approach", "hydraulic"]:
		_loop(key)
	for one in ["bite", "shift", "spill", "vent", "lift0", "lift1", "contactor",
			"gear_lock", "latch", "joint"]:
		var transient := Sounds.clip(one) as AudioStreamWAV
		_check(transient.loop_mode == AudioStreamWAV.LOOP_DISABLED, one + " stops")
	_check(Sounds.clip("rubber").get_length() >= 7.0, "Sustained tyre slip has no short repeat")
	_check_driving(fleet)
	_check_first_gear(fleet)
	_check_shared_bank(fleet)
	_check_limiter(fleet)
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
	scene._cabin_filter(true, .5)
	var halfway := scene._filter.cutoff_hz
	scene._cabin_filter(true, 1.0)
	_check(scene._filter.cutoff_hz < halfway and halfway < 20000, "Cabin transition")
	scene._cabin_filter(false, .5)
	_check(is_equal_approx(scene._filter.cutoff_hz, halfway), "Camera returns over the same octave range")
	scene._cabin_filter(true, 1.0, true)
	_check(scene._filter.cutoff_hz > halfway, "Open windshields retain air and water")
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
	var car_sound := scene._traffic[actor]
	_check(car_sound._gear == 1 and car_sound._tail.position.dot(actor.forward) < 0
			and car_sound._load.position.dot(actor.forward) > 0, "Traffic upshift and separated exhaust")
	_check(car_sound._shift_cut == 0.0, "No false gear cut when traffic enters earshot")
	scene._move_traffic(.25, false, actor.forward * 6.0)
	var approaching := car_sound._tail.volume_linear
	scene._move_traffic(.25, false, -actor.forward * 6.0)
	_check(car_sound._tail.volume_linear > approaching, "Rear of traffic carries more exhaust")
	_check(car_sound._engine.volume_linear < .002 and car_sound._load.volume_linear > .02,
			"Traffic leaves stationary idle behind")
	actor.speed = 7.3
	scene._move_traffic(.1, false, Vector3.ZERO)
	_check(car_sound._gear == 1, "Traffic holds gear near shift point")
	actor.speed = 2.5
	scene._move_traffic(.1, false, Vector3.ZERO)
	_check(car_sound._gear == 0, "Traffic downshift")
	actor.speed = 8.5
	scene._move_traffic(.1, false, Vector3.ZERO)
	_check(car_sound._shift_cut > 0.0, "Traffic momentarily unloads on upshift")
	var ev := Actor.new()
	ev.vehicle_size("arcflash")
	ev.mode = "car"
	ev.active = true
	ev.speed = 3.2
	motion.actors.append(ev)
	scene._select_traffic(motion, Vector3.ZERO)
	scene._move_traffic(.25, false, Vector3.ZERO)
	var alert := scene._traffic[ev]._load
	_check(alert.stream == Sounds.clip("ev_approach") and alert.volume_linear < .05
			and alert.volume_linear > .02, "Traffic uses the quiet EV approach at low speed")
	ev.speed = 12.0
	scene._move_traffic(.5, false, Vector3.ZERO)
	_check(alert.volume_linear < .001, "Moving traffic fades the EV approach")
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
	_check(tyres._road.stream == Sounds.clip("road_car"), "Road tyres are separate from aircraft gear")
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
	_check(not tyres._bite.playing, "Handbrake lock has no repeated breakaway chirp")
	var left := tyres._squeal.stream as AudioStreamWAV
	var right := tyres._right.stream as AudioStreamWAV
	_check(tyres._right.playing and left.stereo and right.stereo and left.loop_end < right.loop_begin,
			"Left and right tyres sustain on separate stereo takes")
	var offset := tyres._offset
	for wheel in car.wheels:
		wheel.lateral_speed = 12.0
		wheel.rolling_speed = 0.0
	for i in 65:
		tyres.update(1.0 / 60, car.wheels, 15, 0, false)
	_check(not tyres._released and tyres._offset == offset, "Slide sustains without triggering again")
	_check(not tyres._road.playing and tyres._scrub.playing, "Sideways skid loses rolling tread noise")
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
	_check(tyres._bite.playing and tyres._bite.volume_linear < .03,
			"Sudden lateral breakaway without a lock adds a quiet attack")
	var motor := car._audio
	_check(motor._motor.playing and motor._motor.stream == Sounds.clip("key")
			and motor._motor.bus == Sounds.CABIN, "One continuous key and engine recording")
	_check(motor._launch.bus == Sounds.CABIN and not motor._launch.playing, "No rev while parked")
	for i in 42:
		car.drive({"throttle": 1.0, "brake": true}, 1.0 / 60)
	_check(motor._rpm > .36 and motor._exhaust.playing, "Powered slide still opens the throttle")
	_check(motor._ignition == 0.0 and not motor._launch_ready, "First throttle takes up drive")
	_check(not motor._launch.playing, "Revving against the handbrake cannot play a moving launch")
	_check(car._thrust == 0.0, "Sound does not alter wheel torque")
	for i in 90:
		motor.update(1.0 / 60, car, .22, .97, .97, 0, false)
	_check(motor._intake.playing, "Intake audible under load")
	var before := motor._rpm
	for i in 15:
		motor.update(1.0 / 60, car, .27, .97, .97, 0, false)
	_check(motor._gear == 1 and motor._rpm < before, "Upshift drops RPM")
	for i in 40:
		motor.update(1.0 / 60, car, .27, 0, 0, 0, false)
	_check(motor._coast.volume_linear > .12 and not motor._intake.playing,
			"Lift-off closes intake and reveals overrun")
	var external := motor._exhaust.volume_linear
	car.set_first_person(true)
	for i in 30:
		motor.update(1.0 / 60, car, .27, 0, 0, 0, false)
	_check(motor._exhaust.volume_linear < .7 * external, "Cabin dampens exhaust")
	# Residual torque after lifting must not shift up. A fresh full pedal
	# must use its own shift point immediately, before torque catches up.
	motor.update(1.0 / 60, car, .39, 0.0, .95, 0, false)
	_check(motor._gear == 1, "No upshift on residual wheel torque")
	motor.update(1.0 / 60, car, .39, 1.0, 0.0, 0, false)
	_check(motor._gear == 1, "No immediate upshift on throttle reapplication")
	var burst := motor._intake.volume_linear
	for i in 45:
		motor.update(1.0 / 60, car, .39, 1.0, .9, 0, false)
		burst = maxf(burst, motor._intake.volume_linear)
	_check(burst > motor._intake.volume_linear * 1.12, "Intake settles under constant throttle")
	_check(not motor._motor.playing, "Idle stops under sustained power")
	for i in 65:
		motor.update(1.0 / 60, car, 0, 0, 0, 0, false)
	_check(motor._motor.playing and motor._ignition == 0.0 and motor._idle_at > motor._catch_time,
			"Stopping resumes the idle region after the starter")
	motor.update(.1, car, .05, 1, .95, 0, true)
	_check(not motor._launch.playing, "Reverse does not trigger a forward takeoff")
	for i in 40:
		motor.update(1.0 / 60, car, 0, 0, 0, 0, true)
	motor.update(.1, car, .05, 1, .95, 0, false)
	_check(motor._launch.playing and motor._ignition == 0.0, "Pulling away again skips the starter")
	car.set_driver(false)
	_check(not tyres._loose.playing and not tyres._squeal.playing and not tyres._right.playing
			and not motor._coast.playing and not motor._exhaust.playing and not motor._intake.playing
			and not motor._launch.playing and not motor._motor.playing,
			"Driver layers stop on exit")
	car.free()
	var ev := fleet.create("arcflash", Transform3D.IDENTITY) as Fleet.Car
	root.add_child(ev)
	ev.set_driver(true)
	_check(not ev._audio._launch and not ev._audio._motor.playing, "No combustion on EV entry")
	ev.drive({"throttle": 1.0, "brake": true}, .1)
	_check(not ev._audio._approach.playing and not ev._audio._motor.playing, "No EV hum at rest")
	ev.linear_velocity = Vector3.FORWARD * 3.5
	ev._audio.update(.1, ev, .08, .92, .92, 0, false)
	_check(ev._audio._approach.playing, "Quiet EV warning at low speed")
	ev.linear_velocity = Vector3.FORWARD * 22
	for i in 100:
		ev._audio.update(1.0 / 60, ev, .58, .92, .92, 0, false)
	_check(not ev._audio._approach.playing and ev._audio._motor.playing, "EV warning fades on the road")
	_check(ev._audio._gear == 0 and not ev._audio._pull and not ev._audio._exhaust,
			"Electric traction never changes gear or plays exhaust")
	ev.set_driver(false)
	ev.free()


func _check_first_gear(fleet: Fleet) -> void:
	var car := fleet.create("alta_rally", Transform3D.IDENTITY) as Fleet.Car
	root.add_child(car)
	for pedal: float in [.49, 1.0]:
		car.set_driver(true)
		var motor := car._audio
		for i in 140:
			motor.update(1.0 / 60, car, 0, 0, 0, 0, false)
		_check(not motor._launch.playing, "Idling never triggers departure")
		for i in 36:
			motor.update(1.0 / 60, car, .04, pedal, pedal, 0, false)
		var clip := "launch_boxer" if pedal > .73 else "depart_boxer"
		_check(motor._launch.playing and motor._launch.stream == Sounds.clip(clip),
				"First gear uses " + clip)
		car.linear_velocity = Vector3.FORWARD * (23.0 / 3.6)
		for i in 68:
			motor.update(1.0 / 60, car, car.linear_velocity.length() / car.handling.top_speed,
					pedal, pedal, 0, false)
		_check(motor._gear == 0 and motor._mid.pitch_scale > .8 and motor._exhaust.pitch_scale > .78,
				"Running takes stay near recorded speed at 23 km/h")
		if pedal < .73:
			_check(motor._launch.volume_linear > .12, "Real pull-away still audible at 23 km/h")
		for i in 45:
			motor.update(1.0 / 60, car, .12, 0, 0, 0, false)
		_check(not motor._launch.playing, "Lift silences the pull-away")
		car.set_driver(false)
	car.free()


func _check_shared_bank(fleet: Fleet) -> void:
	# Same speed as a fraction of each vehicle's range, different final drive.
	var family := fleet.create("juniper", Transform3D.IDENTITY) as Fleet.Car
	var taxi := fleet.create("sunline_taxi", Transform3D.IDENTITY) as Fleet.Car
	for car: Fleet.Car in [family, taxi]:
		root.add_child(car)
		car.set_driver(true)
		for i in 90:
			car._audio.update(1.0 / 60, car, .15, 1, 1, 0, false)
		var motor := car._audio
		_check(motor._mid.playing and motor._pull.playing and is_equal_approx(
				motor._mid.pitch_scale, motor._pull.pitch_scale * Sounds.Profiles.PULL_RATIO),
				"Both recorded ranges share one firing rate")
		for i in 90:
			car._audio.update(1.0 / 60, car, .24, 1, 1, 0, false)
	_check(family._audio._mid.stream == taxi._audio._mid.stream
			and family._audio._gear == 0 and taxi._audio._gear == 1,
			"Shared engine bank retains model-specific gearing")
	_check(taxi._audio._motor.stream == Sounds.clip("key_sunline_taxi")
			and taxi._audio._gentle == Sounds.clip("depart_sunline_taxi")
			and family._audio._gentle == Sounds.clip("depart_four")
			and family._audio._hard == taxi._audio._hard, "Model starts share only the hard launch")
	for car: Fleet.Car in [family, taxi]:
		car.set_driver(false)
		car.free()


func _check_limiter(fleet: Fleet) -> void:
	const DT := 1.0 / 60
	_loop("limiter_kestrel")
	var sibling := fleet.create("tamarack", Transform3D.IDENTITY) as Fleet.Car
	root.add_child(sibling)
	sibling.prepare_audio()
	_check(not sibling._audio._limiter, "Other sport models keep their own sound")
	sibling.free()
	var car := fleet.create("kestrel", Transform3D.IDENTITY) as Fleet.Car
	root.add_child(car)
	car.set_driver(true)
	var motor := car._audio
	var limiter := motor._limiter
	_check(motor._motor.stream == Sounds.clip("hot_key") and motor._hard == Sounds.clip("launch_turbo"),
			"Kestrel uses its own start and acceleration bank")
	for i in 90:
		car.drive({"throttle": .7, "brake": true}, DT)
	_check(not limiter.playing, "Partial pedal cannot trigger the limiter")
	for i in 150:
		car.drive({"throttle": 1.0, "brake": true}, DT)
	_check(limiter.playing and limiter.volume_linear > .35 and motor._gear == 0
			and car._thrust == 0.0, "Sustained stationary cut without driving the wheels")
	for i in 10:
		car.drive({"brake": true}, DT)
	_check(not limiter.playing, "Pedal release ends the cut")
	for i in 90:
		motor.update(DT, car, .26, 1, 1, 0, true)
	_check(not limiter.playing, "No forward limiter in reverse")
	for i in 75:
		motor.update(DT, car, .19, 1, 1, 0, false)
	_check(not limiter.playing, "No limiter before redline")
	var hits := 0
	for i in 65:
		motor.update(DT, car, .265, 1, 1, 0, false)
		if limiter.playing:
			hits += 1
	_check(hits >= 15 and hits < 36 and motor._gear == 1 and not limiter.playing,
			"Full throttle cuts briefly, then the next gear takes over")
	for i in 300:
		motor.update(DT, car, .96, 1, .2, 0, false)
	_check(motor._gear == 5 and limiter.playing, "Limiter reachable in top gear")
	car.set_driver(false)
	_check(not limiter.playing and motor._time_at_limit == 0.0, "Exit clears limiter")
	car.free()


func _loop(id: String) -> void:
	var sound := Sounds.clip(id) as AudioStreamWAV
	_check(sound and sound.loop_mode == AudioStreamWAV.LOOP_FORWARD and sound.loop_end > 0, id)
