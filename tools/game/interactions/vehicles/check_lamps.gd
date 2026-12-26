extends "res://tools/game/interactions/vehicles/check_actions.gd"

const Lamps := Vehicles.Lamps
var lamps: Lamps


class PassingCar extends RefCounted:
	func headlight_pose() -> Transform3D:
		return Transform3D.IDENTITY


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	var plan := Session.Document.new()
	for id: String in ["juniper", "juniper", "kelp", "mesa_suntrail", "glider", "arcflash"]:
		plan.add_object(id, Vector3(plan.objects.size() * 8, 0, 0))
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	if game.start(plan, false) != OK:
		push_error("Build the headlight test")
		quit(1)
		return
	hub = game.interactions
	lamps = hub._focus.driver._lamps
	await _ticks()
	await _switches(game.district.parked[0], game.district.parked[1])
	_pool()
	await _temporary()
	game.free()
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("VEHICLE_LAMPS_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _active() -> int:
	# In headless mode the renderer does not schedule light pool updates.
	game.lighting._refresh_lamps()
	game.lighting._physics_process(0.0)
	game.lighting._update_headlights()
	var count := 0
	for light in game.lighting._headlights:
		if light.visible and light.light_energy > 0:
			count += 1
	return count


func _trim(car: Car) -> ShaderMaterial:
	return car._rig._body.get_surface_override_material(car._rig._trim)


func _switches(car: Car, twin: Car) -> void:
	await _approach(car)
	_check(not _trim(car) and not _trim(twin) and _active() == 0, "Daytime starts with shared parked trim")
	_tap(KEY_E)
	_select("lights")
	var trim := _trim(car)
	_check(trim and not _trim(twin) and trim.get_shader_parameter("manual_lamps") == Lamps.ON,
			"Only the chosen Juniper gets a private lamp switch")
	_check(_active() == 2, "Two actual beams during the day")
	if not trim:
		return
	var sources := game.lighting._headlights
	_check(sources.size() == 2 and sources[0].position.x < 0 and sources[1].position.x > 0
			and sources[0].position.z < -2 and sources[0].global_basis.z.y > 0,
			"Headlight mounts straddle the front bumper and face down the road")
	var first := sources[0]
	_check(first.light_energy > 2.45 and first.spot_range > 34 and first.spot_attenuation < .92,
			"Maintain illumination beyond the hood")
	_check(is_equal_approx(first.spot_angle, 20 if game.lighting._forward_plus else 26) and
			is_equal_approx(first.spot_angle_attenuation, .85 if game.lighting._forward_plus else 3.4),
			"Blend the beam edges on the active renderer")
	game.lighting._headlight_cars = [PassingCar.new()]
	game.lighting._update_headlights()
	_check(first == game.lighting._headlights[0] and first.shadow_enabled and is_equal_approx(first.light_energy, 2.45)
			and is_equal_approx(first.spot_range, 34) and is_equal_approx(first.spot_attenuation, .92)
			and is_equal_approx(first.spot_angle, 20) and is_equal_approx(first.spot_angle_attenuation, .85),
			"Reuse a pooled slot without changing traffic lighting")
	_check(_active() == 2 and first.light_energy > 2.45 and sources.size() == 2,
			"Return to the paired beam profile without extra lights")
	await _obstructions(car)
	_tap(KEY_E)
	_select("hazards")
	var state: Lamps.Switches = lamps._states[car.get_instance_id()]
	var lens: Vector4 = trim.get_shader_parameter("flash_lenses")
	_check(state.flash and lens.z == 9 and lens.w == 8, "Juniper uses amber fronts and red rear signals")
	game.pause_game()
	var phase := state.phase
	await _ticks(60)
	_check(state.phase == phase and state.flash, "Pausing freezes the flasher")
	game.resume()
	await _ticks(26)
	_check(not state.flash and trim.get_shader_parameter("flash_lenses") == Vector4.ZERO,
			"The dark part of a pulse uses base lens materials")
	await _ticks(20)
	_check(state.flash and trim.get_shader_parameter("flash_lenses") == lens, "Next pulse lights the same corners")
	_tap(KEY_F)
	await _ticks()
	_check(game.player.vehicle == car and _trim(car) == car._rig._moving and lamps._indicators.is_visible_in_tree(),
			"Preserve both switches and dashboard feedback when taking the wheel")
	car._rig.instruments(0, true, true)
	state.tick(0, true)
	_check(_trim(car).get_shader_parameter("braking") and _trim(car).get_shader_parameter("reversing"),
			"The flash leaves independent braking and reverse controls intact")
	await _hold()
	_select("lights")
	_check(_active() == 0 and state.mode == Lamps.OFF and state.hazards, "Turn off beams without disabling hazards")
	game.toggle_evening()
	_check(_active() == 0, "Manual off survives dusk")
	await _hold()
	_select("lights_auto")
	_check(state.mode == Lamps.AUTO and _active() == 2, "Automatic lights follow the evening sky")
	_tap(KEY_F)
	await _ticks()
	_check(not game.player.vehicle and _active() == 0 and _trim(car) == trim,
			"Parked automatic lamps turn off while hazards continue")
	await _approach(car)
	_tap(KEY_E)
	_select("hazards")
	_check(not _trim(car) and lamps._states.is_empty(), "Restore shared trim on the last switch")
	_tap(KEY_I)
	_select("vehicle.find")
	_check(_trim(car) != null and not paused, "Flash a nearby remembered car")
	await _ticks(97)
	_check(not _trim(car) and lamps._states.is_empty(), "Locator expires after two pulses")


func _obstructions(car: Car) -> void:
	var light := game.lighting._headlights[0]
	var full_power := light.light_energy
	var barrier := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 2, .4)
	shape.shape = box
	barrier.add_child(shape)
	barrier.transform = car.global_transform.translated_local(Vector3(0, 1, -10.7))
	game._world.add_child(barrier)
	await _ticks(4)
	_active()
	var stopped := light.spot_range
	_check(light.shadow_enabled == game.lighting._forward_plus and stopped > 8 and stopped < 9.5 and
			is_equal_approx(stopped, game.lighting._headlights[1].spot_range),
			"A wall limits both beams without changing the renderer's shadow budget")
	_check(is_equal_approx(light.light_energy, full_power) and light.light_specular < .1,
			"Keep the road lit while reducing reflections on an obstacle")
	barrier.position.z = -4.55
	await _ticks(3)
	_active()
	var close := light.spot_range
	_check(close > 2 and close < 2.5 and light.light_energy < full_power * .25,
			"Reduce power at parking distances")
	box.size = Vector3(.16, 2, .16)
	await _ticks(4)
	_active()
	_check(light.spot_range > close and light.spot_range < stopped, "Reopen gradually after the wall")
	await _ticks(42)
	_active()
	_check(is_equal_approx(light.spot_range, 40) and is_equal_approx(light.light_energy, full_power)
			and is_equal_approx(light.light_specular, .30), "Restore the open road profile past a thin post")
	var mesa := game.district.parked[3] as Car
	var origin := mesa.global_transform
	mesa.reset_at(car.global_transform.translated_local(Vector3(0, 0, -13.2)))
	await _ticks(4)
	_active()
	var behind := light.spot_range
	_check(behind > 7 and behind < 8 and is_equal_approx(light.light_energy, full_power),
			"A signpost in front of the white Mesa does not trigger a glare flash")
	barrier.position.x = 8
	mesa.reset_at(car.global_transform.translated_local(Vector3(.9, 0, -13.2)))
	await _ticks(3)
	_active()
	_check(absf(light.spot_range - behind) < .02, "Keep a steady range across the rear ladder and coachwork")
	mesa.reset_at(car.global_transform.translated_local(Vector3(1.7, 0, -13.2)))
	await _ticks(10)
	_active()
	_check(light.spot_range > 7 and light.spot_range < 8, "Catch a parked vehicle as it leaves the centre")
	mesa.reset_at(origin)
	var coupe := game.district.parked[5] as Car
	origin = coupe.global_transform
	var crossing := car.global_transform * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, -10.04))
	coupe.reset_at(crossing)
	await _ticks(4)
	_active()
	var broadside := light.spot_range
	coupe.reset_at(crossing.translated_local(Vector3(0, 0, .9)))
	await _ticks(4)
	_active()
	_check(broadside > 7 and broadside < 8 and absf(light.spot_range - broadside) < .02,
			"Use the width of a transverse Arcflash without pulsing across the doors")
	coupe.reset_at(origin)
	box.size = Vector3(7, .12, 6)
	barrier.position = Vector3(0, .65, -10.7)
	barrier.rotation.x = .18
	await _ticks(42)
	_active()
	_check(is_equal_approx(light.spot_range, 40), "Ignore the surface of an uphill ramp")
	barrier.free()
	_passing_traffic(car, light)


func _passing_traffic(car: Car, light: SpotLight3D) -> void:
	const Motion := Session.District.CityMotion
	var contacts := Motion.Contacts.new()
	contacts._world = car.global_transform
	var van := Motion.Actor.new()
	van.vehicle_size("mesa_suntrail")
	van.active = true
	van.mode = "car"
	van.at = Vector3(0, 0, -13.2)
	contacts._local.append(Motion.Contacts.Body.new(van, null))
	var lighting := game.lighting
	var emitter := lighting._headlight_cars[0] as Session.District.Beam
	emitter._traffic = contacts
	lighting._physics_process(1.0 / 60)
	var following := lighting._beam_reach
	_check(following > 7 and following < 8, "Use a nearby route car even without a physics body")
	van.at.z -= .35
	lighting._physics_process(1.0 / 60)
	_check(lighting._beam_reach > following and lighting._beam_reach < following + .5,
			"Track a car driving away without lag")
	following = lighting._beam_reach
	van.at.x = 3.5
	lighting._physics_process(1.0 / 60)
	_check(is_equal_approx(lighting._beam_reach, following), "Ignore a single missed contact")
	for i in 40:
		lighting._physics_process(1.0 / 60)
	_check(is_equal_approx(lighting._beam_reach, 40), "Restore full range when overtaking")
	van.at = Vector3(0, 5, -12)
	lighting._physics_process(1.0 / 60)
	_check(is_equal_approx(lighting._beam_reach, 40), "Ignore traffic on an elevated road")
	van.at.y = 0
	lighting._physics_process(1.0 / 60)
	lighting._update_headlights()
	lighting._headlight_cars = [PassingCar.new()]
	lighting._physics_process(1.0 / 60)
	lighting._update_headlights()
	_check(is_equal_approx(light.spot_range, 34) and is_equal_approx(light.light_specular, .30),
			"Restore the traffic spot even after a close obstruction")
	_active()


func _pool() -> void:
	for car: Car in game.district.parked:
		lamps.operate(car, {"id": "lights", "mode": Lamps.ON})
		lamps.operate(car, {"id": "hazards"})
		var lens: Vector4 = _trim(car).get_shader_parameter("flash_lenses")
		match car.get_meta(&"model_id"):
			"glider": _check(lens.z == 7 and lens.w == 8, "Combined lamps without separate amber lenses")
			"kelp", "mesa_suntrail": _check(lens.z == 9 and lens.w == 9, "Amber lenses at both ends")
	for limit in [0, 1, 2, 3, 6]:
		var beams := game.district.headlight_candidates(Vector3.ZERO, Vector3.ZERO, 80, limit)
		_check(beams.size() == limit, "Respect pool cap %d" % limit)
		if limit:
			_check(beams[0].target == game.district.parked[0], "Prefer nearest illuminated car")
	_check(game.district.headlight_candidates(Vector3.ZERO, Vector3.ZERO, 4, 6).size() == 2,
			"Cull distant beams independently of lens glow")


func _temporary() -> void:
	_check(game.select_vehicle("meridian_gt"), "Issue a temporary car")
	await _ticks()
	var car := game.player.vehicle as Car
	lamps.operate(car, {"id": "lights", "mode": Lamps.ON})
	lamps.operate(car, {"id": "hazards"})
	var key := car.get_instance_id()
	var beams := game.district.headlight_candidates(Vector3.ZERO, Vector3.ZERO, 80, 2)
	_check(beams.size() == 2 and beams[0].target == car, "Driver gets priority over parked cars")
	_check(game.select_vehicle("belltower"), "Replace the lit loan")
	await _ticks()
	_check(not lamps._states.has(key) and not lamps._indicators.visible, "Release removed loan and dashboard icons")
