extends "res://tools/game/interactions/rides/ride_case.gd"

## -- --marea rides the school loop in city traffic. Add --live-clock to
## keep real-time signals even headless. The short trip uses a moved plan.
const Service := Session.Interactions.Rides
const Passenger := Service.Passenger
var _capture := ""


## --fixed-fps accelerates the entire city but leaves Time.get_ticks_msec()
## on the host's clock. Use CityMotion's existing deterministic step, as in
## check_natural_motion.gd. Advance only when the district itself is awake.
class SignalClock extends Node:
	var motion: Stops.Motion
	var elapsed := 0.0

	func _physics_process(delta: float) -> void:
		elapsed += delta
		motion._step(delta, roundi(elapsed * 1000.0) + 8000)
		motion._draw(delta)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	elif "--capture" in args:
		_capture = "res://.godot/interactions-26/ride-capture"
		DirAccess.make_dir_recursive_absolute(_capture)
		print("BUS_CAMERA ", RenderingServer.get_current_rendering_method(), " ", root.size, " ",
				RenderingServer.get_video_adapter_name(), " warmup_frames=12")
	if _start(null):
		await _campaign("--marea" in args)
		game.free()
	if _start(_custom()):
		await _one_way()
	await _finish("BUS_RIDE_CHECK")


func _shot(id: String) -> void:
	if _capture.is_empty():
		return
	for tick in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame and frame.save_png(_capture.path_join(id + ".png")) == OK, "Save " + id)
	print("BUS_SHOT ", id, " eye=", game.player.camera.global_position)


func _ticks(frames: int) -> void:
	for i in frames:
		await physics_frame


func _key(code: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = pressed
	root.push_input(key, true)


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _choose(target: Dictionary, capture := false, on_site := false) -> bool:
	var hub := game.interactions
	if not game.player.first_person:
		_tap(KEY_V)
	if not on_site:
		game.player.spawn_at(target.approach + UP * .02, target.point)
	await _ticks(9)
	if not _check(hub.current.get("id") == target.id, "Aim at " + target.title):
		return false
	_tap(KEY_E)
	_check(not paused and hub.prompt.reply.visible and hub.prompt._message.text == target.text
			and "Зажмите E" in hub.prompt._name.text, "Keep the printed timetable on a tap")
	if capture:
		await _shot("01-timetable")
	_key(KEY_E, true)
	await _ticks(26)
	_key(KEY_E, false)
	if not _check(paused and hub.menu.visible, "Hold E to choose at the sign"):
		return false
	var options := hub.menu._actions.filter(func(row): return row.has("trip"))
	if not _check(options.size() == 1 and "Бесплатно" in options[0].detail,
			"One free destination for all matching departures"):
		return false
	_tap(KEY_DOWN)
	if capture:
		await _shot("02-departures")
	_tap(KEY_ENTER)
	return _check(not paused and hub.rides.waiting and not game.player.vehicle,
			"Leave the menu on foot, pending a real boarding check")


func _pause(code: Key, map_frame := "") -> void:
	var ride := game.interactions.rides
	var bus := ride.trip.bus
	var at := bus.at
	var dwell := bus.dwell
	_tap(code)
	await _ticks(5)
	_check(paused and bus.at == at and bus.dwell == dwell and not ride._hud.visible,
			"Pause the same service with " + OS.get_keycode_string(code))
	if code == KEY_M:
		await _map(ride, map_frame)
	_tap(KEY_ESCAPE)
	await _ticks(2)
	_check(not paused and ride.trip and ride.trip.bus == bus and ride._hud.visible,
			"Return to the service with Esc")


func _map(ride: Service, frame_name: String) -> void:
	var map := game.ui.minimap
	var route := map._bus
	var trip := ride.trip
	var frame := Rect2(Vector2.ZERO, map._clip.size).grow(-15)
	_check(map.expanded and route.leg == trip.leg and trip.leg.destination.title in map._title.text
			and route.landing == map.Data.xz(trip.landing) and frame.has_point(map.project(route.landing)),
			"M shows the verified landing and the selected destination")
	var length := 0.0
	var visible := true
	for i in range(1, route.points.size()):
		length += route.points[i - 1].distance_to(route.points[i])
		visible = visible and frame.has_point(map.project(route.points[i]))
	_check(visible and absf(length - trip.leg.metres) < .75 and absf(route.remaining - trip.leg.metres) < .1,
			"Fit the actual directed route, including curves and the loop join")
	await _shot(frame_name)
	var zoom := map._zoom
	var wheel := InputEventMouseButton.new()
	wheel.position = map._clip.get_global_transform_with_canvas() * (map._clip.size * .5)
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel, true)
	_tap(KEY_SPACE)
	await _ticks(2)
	_check(map._zoom > zoom and map.project(map.location).is_equal_approx(map._clip.size * .5),
			"After fitting, keep manual zoom and centering")


func _window() -> void:
	var seat := game.player.vehicle
	var camera := game.player.camera
	var eye := seat.to_local(camera.global_position)
	var clear := true
	# Intersect the central half of the viewport with the real glass
	# opening from baylink_shuttle.py. Keep the solid pillars outside it.
	for x: float in [.26, .5, .74]:
		var ray := camera.project_ray_normal(camera.get_viewport().get_visible_rect().size * Vector2(x, .5))
		var local := seat.global_basis.inverse() * ray
		var hit := eye + local * ((.997 - eye.x) / local.x)
		clear = clear and local.x > 0 and hit.z > -2.356 and hit.z < -1.338 and hit.y > 1.12 and hit.y < 2.15
	_check(game.player.first_person and clear, "Frame the street in the forward side window")


func _barrier(at: Vector3, heading: Vector3, width: float) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.82, 2.0, width)
	wall.add_child(shape)
	wall.transform = Transform3D(Basis.looking_at(heading), at + UP)
	game.district.add_child(wall)
	wall.force_update_transform()
	return wall


func _one_way() -> void:
	var hub := game.interactions
	var rides := hub.rides
	var target := hub.targets("Остановка")[0]
	var legs := signs.stops.departures(target)
	var options := rides.options(legs)
	if not _check(options.size() == 1, "Open route with a live vehicle"):
		return
	var ticket: Service.Trip = options[0].trip
	var direction := ticket.leg.destination.forward
	var blocked := _barrier(ticket.landing + direction * 2, direction, 7.0)
	_check(rides.options(legs).is_empty(), "Do not offer a completely blocked destination")
	blocked.free()
	if not await _choose(target):
		return
	await _ticks(3)
	var map := game.ui.minimap
	var goal := rides.trip.landing
	map.set_objective(goal, "Дело у остановки")
	map.navigation.set_shift(target.approach, "Получить заказ")
	map.set_waypoint(Vector2(-35, 44))
	await _pause(KEY_M, "08-wait-map")
	_tap(KEY_E)
	_check(not rides.trip and game.player.can_interact(), "E cancels waiting without boarding")
	if not await _choose(target):
		return
	var trip := rides.trip
	var bus := trip.bus
	var start := bus.at
	var feet := game.player.global_position
	await _shot("05-wait")
	for tick in 600:
		await physics_frame
		if not rides.waiting:
			break
	if not _check(game.player.vehicle is Passenger and bus.at.distance_to(start) > 10
			and bus.at.distance_to(feet) < 4 and bus.dwell > 0 and bus.speed < .01,
			"Wait for the approaching vehicle to stop here"):
		return
	_check(bus.active and bus.physical and bus.presented and bus.detailed
			and game.player._capsule.disabled and not game.player._avatar.visible,
			"Take a seat in the existing detailed traffic body")
	_check(map.navigation.mode == "" and map.navigation.goal == goal and map.navigation.shift == target.approach
			and map.navigation.manual() == Vector2(-35, 44), "Keep priorities and suspend personal road directions")
	var motion := game.district.motion
	_check(motion._grid.cells.values().all(func(cell): return motion._observer not in cell),
			"Keep only one chassis in the traffic grid")
	var seat := game.player.vehicle
	await _pause(KEY_ESCAPE)
	_check(game.player.vehicle == seat, "Pause retains the seat")
	# The middle door is obstructed after departure. The front door must
	# still give a real, clear landing on this same side of the street.
	blocked = _barrier(trip.landing, direction, 2.0)
	var travelled := 0.0
	var last := game.player.global_position
	var continuous := true
	var tested := false
	for tick in 750:
		await physics_frame
		if not rides.trip:
			break
		var gap := last.distance_to(game.player.global_position)
		travelled += gap
		continuous = continuous and gap < .25 and game.player.vehicle == seat \
				and game.player.global_position.distance_to(bus.at) < .02
		last = game.player.global_position
		if bus.speed > 2 and not tested:
			tested = true
			_tap(KEY_F)
			_tap(KEY_E)
			await _ticks(1)
			_check(not hub.menu.visible and game.player.vehicle == seat and game.player.first_person,
					"No driver controls or accidental exit while moving")
			var eye := seat.to_local(game.player.camera.global_position)
			_check(eye.distance_to(Passenger.WINDOW.eye) < .18
					and seat.global_basis.x.dot(-game.player.camera.global_basis.z) > .6, "Look out the right window")
			_tap(KEY_V)
			await _ticks(1)
			_check(not game.player.first_person and game.player.camera.global_position.distance_to(bus.at) > 5,
					"See this bus from outside")
			await _pause(KEY_TAB)
			_tap(KEY_V)
			travelled += last.distance_to(game.player.global_position)
			last = game.player.global_position
	_check(continuous and tested and absf(travelled - 24) < .3, "Carry the player continuously over the full leg")
	_check(not rides.trip and not game.player.vehicle and not game.player._capsule.disabled
			and game.player.can_interact() and bus.dwell > 0, "Resume walking during the stop")
	_check(not map._bus.leg and map.navigation.mode == "walk" and map.navigation.goal == goal
			and map.navigation.manual() == Vector2(-35, 44), "Restore the walking route without changing the map goals")
	var arrival := game.player.global_position
	_check(absf((arrival - bus.at).dot(direction) - Service.Landing.FRONT) < .3
			and arrival.y > bus.at.y + .08, "Use a free front door and land on the raised sidewalk")
	blocked.free()
	_check(not DirAccess.dir_exists_absolute(game.campaign_directory), "Free play does not open a campaign")
	_check(rides.options(legs).is_empty(), "A departed one-way bus cannot be booked from behind")


func _receipt() -> PackedByteArray:
	var path := game.campaign_directory.path_join("slot-marea.json")
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _campaign(full: bool) -> void:
	var hub := game.interactions
	var player := game.player
	var motion := game.district.motion
	if full and DisplayServer.get_name() == "headless" and "--live-clock" not in OS.get_cmdline_user_args():
		var clock := SignalClock.new()
		clock.motion = motion
		motion.set_physics_process(false)
		motion.add_child(clock)
	var stops := hub.targets("Остановка")
	var pin := Vector2(26, 34)
	game.ui.minimap.set_waypoint(pin)
	var receipt := _receipt()
	if not await _choose(stops[0], true):
		return
	await _ticks(6)
	if not _check(player.vehicle is Passenger, "Board the waiting Marea bus from the shelter"):
		return
	_window()
	await _shot("03-window")
	var line := game.ui.minimap._bus.points
	_tap(KEY_V)
	await _ticks(2)
	_check(is_same(line, game.ui.minimap._bus.points), "Turning the camera does not rebuild the bus path")
	await _shot("04-outside")
	await _pause(KEY_M, "07-map")
	if full:
		_tap(KEY_V)
		if not await _arrive(hub.rides.trip):
			return
		await _shot("06-school")
		if not await _choose(stops[2], false, true):
			return
		await _ticks(5)
		if not _check(player.vehicle is Passenger, "Board the return service"):
			return
		_window()
		await _shot("09-return")
		await _pause(KEY_M, "10-return-map")
		if not await _arrive(hub.rides.trip):
			return
	_check(_receipt() == receipt and game.ui.minimap.navigation.manual() == pin, "Preserve the slot and the personal pin")
	_tap(KEY_R)
	await _ticks(4)
	_check(not hub.rides.trip and not player.vehicle and player.can_interact()
			and player.global_position.distance_to(game.district.home.origin) < .3, "R restores the usual walking start")
	if not full and await _choose(stops[0]):
		await _ticks(3)
		_tap(KEY_TAB)
		_check(paused and game.select_vehicle("baylink_shuttle") and player.vehicle is Session.Fleet.Car
				and not hub.rides.trip, "Tab still offers a drivable Baylink unrelated to the live service")
		await _ticks(8)
		_tap(KEY_F)
		await _ticks(3)
		_check(not player.vehicle and player.can_interact(), "F leaves the player's parked Baylink")


func _arrive(trip: Service.Trip) -> bool:
	var player := game.player
	var before := trip.bus.metres
	var previous := trip.bus.at
	var largest := 0.0
	var trace := "--trace" in OS.get_cmdline_user_args()
	var stationary := 0
	var longest := 0
	var frames := 0
	for tick in 18000:
		await physics_frame
		frames += 1
		largest = maxf(largest, trip.bus.at.distance_to(previous))
		previous = trip.bus.at
		stationary = stationary + 1 if trip.bus.speed < .05 else 0
		longest = maxi(longest, stationary)
		if trace and tick % 600 == 0:
			print("BUS_STEP ", tick, " clock=", Time.get_ticks_msec(), " at=", trip.bus.at,
					" speed=", trip.bus.speed, " dwell=", trip.bus.dwell, " blocked=", trip.bus._blocked_time)
		if not game.interactions.rides.trip:
			break
	var travelled := trip.bus.metres - before
	print("BUS_LEG ", trip.leg.destination.title, " ticks=", frames, " idle=", longest,
			" route=", trip.leg.metres, " travel=", travelled, " max_step=", largest, " dwell=", trip.bus.dwell)
	_check(travelled > trip.leg.metres * .95 and largest < .4, "Follow the actual corner radii without a jump")
	if _check(not player.vehicle and player.can_interact() and player.global_position.distance_to(trip.landing) < 5
			and trip.bus.at.distance_to(trip.leg.destination.at) < 1 and trip.bus.dwell > 0,
			"Finish at " + trip.leg.destination.title):
		return true
	var motion := game.district.motion
	motion._nearby(trip.bus)
	for other in motion._near:
		if other.at.distance_to(trip.bus.at) < 12:
			print("BUS_NEAR ", other.mode, " ", other.id, " at=", other.at, " speed=", other.speed)
	return false
