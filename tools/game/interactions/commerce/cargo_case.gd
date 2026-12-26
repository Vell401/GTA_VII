extends "res://tools/game/interactions/commerce/play_case.gd"

const Car := Session.Fleet.Car
const Shifts := Provider.Store.Shifts
const Flow := Provider.Board

var vertical_speed := 0.


func _ticks(count := 12) -> void:
	for i in count:
		await physics_frame


func _down(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = down
	Input.parse_input_event(key)


func _marker() -> Dictionary:
	for row in commerce.work_places():
		if row.work == Shifts.FLOWERS:
			return row
	return {}


func _order() -> Dictionary:
	return game.outing.store.shift_state().active if game.outing else commerce._work._state.active


func _shop_at(marker: Dictionary) -> Dictionary:
	for shop: Dictionary in game.interactions.targets("Магазин"):
		if shop.point.is_equal_approx(marker.point):
			return shop
	return {}


func _take_order(shot := "") -> bool:
	var entry := _marker()
	if not _check(not entry.is_empty() and not entry.active, "Flower dispatch available"):
		return false
	var shop := _shop_at(entry)
	if not _check(not shop.is_empty(), "Resolve the issuing store") or not await _visit(shop.model, shop):
		return false
	var offer := _choose("work.start")
	_tap(KEY_ENTER)
	if not _check(menu.page == Menu.Page.CONFIRM and _order().is_empty(), "No deposit or assignment before confirmation"):
		return false
	if game.outing:
		_check(menu._details.text.contains("%d $" % entry.reward) and menu._details.text.contains("5 $")
				and entry.tip == 5, "Disclose the fare and gratuity before acceptance")
	else:
		_check(not menu._details.text.contains("$") and entry.reward == 0 and entry.tip == 0, "Unpaid rehearsal")
	if not shot.is_empty():
		await _shot(shot)
	_tap(KEY_ENTER)
	return _check(_order().get("id") == offer.order and _order().step == 1
			and game.ui.minimap.navigation.shift == Shifts.point(offer.stops[1]), "Reserved loading bay")


func _at_panel(car: Car, offset: Vector3, focus: Vector3) -> bool:
	if not game.player.first_person:
		game.player.toggle_view()
	game.player.spawn_at(car.to_global(offset + Vector3.UP * .045), car.to_global(focus))
	await _ticks()
	for i in 65:
		if game.interactions.current.get("owner") == car:
			return true
		await physics_frame
	return _check(false, "Reach %s at %s from %s" % [car.name, offset, game.player.global_position])


func _approach(car: Car, side := 0) -> bool:
	var half: Vector3 = game.fleet.entries[car.get_meta(&"model_id")].bounds.size * .5
	var panel := Vector3(0, minf(1.11, half.y * 1.34), half.z)
	var where := Vector3(0, 0, half.z + 1.3)
	if side:
		panel.x = side * half.x
		panel.z = half.z * .72
		where = Vector3(panel.x + side * 1.2, 0, panel.z)
	return await _at_panel(car, where, panel)


func _load_box(car: Car, side := 0, shot := "") -> bool:
	if not await _approach(car, side):
		return false
	var target := game.interactions.current
	if not _check(target.get("quick") == "cargo.load" and target.hint.contains("Погрузить"),
			"Cargo prompt at an actual parked vehicle"):
		return false
	if not shot.is_empty():
		await _shot(shot)
	_down(KEY_E, true)
	await _ticks(25)
	_down(KEY_E, false)
	if not _check(menu.visible and _order().step == 1 and menu._actions[0].id == "cargo.load",
			"Holding E preserves the car menu without loading"):
		return false
	_check(menu._actions.any(func(item): return item.id == "specs"), "Normal vehicle commands are still present")
	var retry: Dictionary = menu._actions[0]
	_tap(KEY_ESCAPE)
	_tap(KEY_E)
	_check(not commerce.cargo_perform(target, retry).ok, "No repeat from a stale button")
	return _check(_order().step == 2 and _order().vehicle == car.get_meta(&"model_id")
			and commerce._work._van.attached() and game.ui.minimap.navigation.shift == Shifts.point(_order().stops[2]),
			"Tap E puts the dispatch in this vehicle and leads to the destination bay")


func _enter(car: Car) -> bool:
	var entry: Vector3 = car.access_points()[0]
	if not await _at_panel(car, entry, Vector3(0, 1.18, entry.z)):
		return false
	if car.has_door():
		_check(game.interactions.current.get("quick") == "door", "Mesa door keeps E")
		_tap(KEY_E)
		await _ticks(65)
		_check(car._rig.door.target == 0 and _order().step == 2, "Door control leaves cargo loaded")
		_tap(KEY_E)
		await _ticks(65)
	_tap(KEY_F)
	await _ticks(65 if car.has_door() else 12)
	return _check(game.player.vehicle == car and game.interactions.current.get("driving", false),
			"Board the loaded vehicle with F")


func _handover() -> bool:
	var shop := _shop_at(_marker())
	if not _check(not shop.is_empty(), "Recipient at the last approach") or not await _visit(shop.model, shop):
		return false
	var action := _choose("work.finish")
	_tap(KEY_ENTER)
	_check(not commerce.perform(shop, action, 0).ok, "Single handover")
	return _check(_order().is_empty() and not game.ui.minimap.navigation.on_shift, "Route closes after delivery")


func _position_empty_car(car: Car) -> void:
	var start := Shifts.point(_order().stops[1])
	var end := Shifts.point(_order().stops[2])
	var axis := start.direction_to(end).slide(Vector3.UP).normalized()
	# Keep the driving lane free of the taxi, the parked Juniper and the
	# Suntrail's original bay. The vehicle remains in the loading zone.
	var at := start - axis.cross(Vector3.UP) * 3.78 + Vector3.UP * .018
	car.reset_at(Transform3D(Basis.looking_at(axis), at))
	car.force_update_transform()


func _pace(car: Car, axis: Vector3) -> float:
	# Traffic is live throughout the drive. Leave the car in front room
	# to brake and wait for it if its signal changes during a shop visit.
	var pace := 13.5
	var traffic := game.district.motion
	if traffic:
		for actor in traffic.actors:
			if not actor.active or actor.mode != "car":
				continue
			var gap: Vector3 = traffic.to_global(actor.at) - car.global_position
			var ahead: float = gap.dot(axis)
			if ahead > 0 and absf(gap.dot(axis.cross(Vector3.UP))) < 2.5:
				pace = minf(pace, actor.speed + (ahead - 13.) * .45)
	return maxf(0., pace)


func _drive(car: Car) -> bool:
	var start := car.global_position
	var finish := Shifts.point(_order().stops[2])
	var axis := -car.global_basis.z
	var right := axis.cross(Vector3.UP)
	var braking := false
	var peak := 0.0
	var steering := 0
	var throttle := true
	var slowing := false
	var waiting := 0
	vertical_speed = 0.
	_down(KEY_W, true)
	for tick in 2600:
		await physics_frame
		var left := (finish - car.global_position).dot(axis)
		var speed := car.speed_kmh() / 3.6
		peak = maxf(peak, speed)
		if left > 30 and start.distance_to(car.global_position) > 30:
			vertical_speed = maxf(vertical_speed, absf(car.linear_velocity.y))
		# After clearing the parallel-parked sedan, ease over to the kerb.
		if left < 26:
			var offset := (finish - car.global_position).dot(right)
			var target := clampf(offset * .17, -.285, .285) * smoothstep(2., 7., left)
			var turn := target + car.global_basis.z.dot(right) + .28 * car.angular_velocity.y
			var request := int(signf(turn)) if absf(turn) > .035 else 0
			if request != steering:
				if steering:
					_down(KEY_D if steering > 0 else KEY_A, false)
				if request:
					_down(KEY_D if request > 0 else KEY_A, true)
				steering = request
		if not braking and left < speed * speed / 17.5 + .8:
			_down(KEY_W, false)
			_down(KEY_S, true)
			braking = true
		if not braking:
			var pace := _pace(car, axis)
			if speed < .1 and pace < .3:
				# The signal cycle uses elapsed wall time even with --fixed-fps.
				waiting += 1
				if waiting > 480:
					break
				OS.delay_msec(80)
			var accelerate := speed < pace - .3
			var slow := speed > pace + 1.5
			if accelerate != throttle:
				_down(KEY_W, accelerate)
				throttle = accelerate
			if slow != slowing:
				_down(KEY_S, slow)
				slowing = slow
		if braking and speed < .7:
			break
	_down(KEY_W, false)
	_down(KEY_S, false)
	_down(KEY_A, false)
	_down(KEY_D, false)
	_down(KEY_SPACE, true)
	await _ticks(30)
	_down(KEY_SPACE, false)
	print("CARGO_DRIVE ", car.name, " start=", start, " parked=", car.global_position,
			" goal=", finish, " driven=", commerce._work._van._metres, " peak_kmh=", 3.6 * peak,
			" vertical_speed=", vertical_speed)
	return _check(car.global_position.distance_to(finish) <= minf(1.5, Shifts.UNLOAD_RADIUS) and peak > 10
			and car.can_exit() and game.player._access.exit_point(car, 0).is_finite(),
			"Real drive from one kerb to the other with a clear landing")


func _unload(car: Car, shot := "") -> bool:
	_tap(KEY_F)
	await _ticks(68 if car.has_door() else 15)
	if not _check(not game.player.vehicle, "Disembark with F") or not await _approach(car):
		return false
	if not _check(game.interactions.current.get("quick") == "cargo.unload", "Unloading prompt on this vehicle"):
		return false
	if not shot.is_empty():
		await _shot(shot)
	_tap(KEY_E)
	await _ticks(2)
	return _check(_order().step == 3 and not commerce._work._van.attached()
			and not is_instance_valid(commerce._work._van._box), "E returns the cargo to the player")
