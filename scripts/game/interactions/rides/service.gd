extends RefCounted

const Stops := preload("res://scripts/game/interactions/rides/stops.gd")
const Landing := preload("res://scripts/game/interactions/rides/landing.gd")
const Passenger := preload("res://scripts/game/interactions/rides/passenger.gd")
const Hud := preload("res://scripts/game/interactions/rides/hud.gd")
const UP := Vector3.UP


class Trip:
	var services: Array[Stops.Leg] = []
	var leg: Stops.Leg
	var bus: Stops.Actor
	var gap := INF
	var boarding: Vector3
	var landing: Vector3

	func _init(route: Stops.Leg, from: Vector3, to: Vector3) -> void:
		services.append(route)
		boarding = from
		landing = to

	static func distance(actor: Stops.Actor, stop: Stops.Stop) -> float:
		var left := stop.along - actor.along
		# Station offsets are floats. At a loop join the bus may be a
		# fraction of a millimetre short of wrapping to zero.
		if actor.path.loop and left < -.02:
			left += actor.path.length
		if absf(left) < .02 and actor.dwell > 0 and actor.speed < .01:
			return 0.0
		if left > .0005:
			return left
		return left + actor.path.length if actor.path.loop else INF

	func nearest() -> bool:
		# Several automatic loops can serve the same pair of stops but
		# start at different chainages. Compare remaining route metres.
		gap = INF
		for route in services:
			for actor in route.buses:
				if not actor.active or actor.finished:
					continue
				var left := distance(actor, route.origin)
				if left < gap:
					gap = left
					bus = actor
					leg = route
		return is_finite(gap)


var trip: Trip
var waiting := false
var _host: Node
var _player: Passenger.Player
var _motion: Stops.Motion
var _landing: Landing
var _sign: Dictionary
var _hud: Hud
var _blocked := false
var _stationary := 0.0
var _retry := 0.0


func setup(session, _hub) -> void:
	_host = session
	_player = session.player
	_motion = session.district.motion
	_landing = Landing.new(_player, _motion)


static func _present(sign: Dictionary) -> bool:
	return is_instance_valid(sign.owner) and sign.owner.is_inside_tree() and not sign.owner.is_queued_for_deletion()


func options(routes: Array) -> Array:
	if routes.is_empty() or not is_instance_valid(_motion) or not _motion.is_inside_tree():
		return []
	var groups := {}
	for leg: Stops.Leg in routes:
		if not leg.destination.signs.any(_present):
			continue
		var key := [leg.destination.at.snappedf(.05), roundi(leg.metres)]
		if groups.has(key):
			groups[key].services.append(leg)
			continue
		var from := _landing.find(leg.origin, null, true)
		var to := _landing.find(leg.destination)
		if from.is_finite() and to.is_finite():
			groups[key] = Trip.new(leg, from, to)
	var result := []
	for route: Trip in groups.values():
		if route.nearest():
			var label := "Сесть в автобус" if route.gap == 0 else "Ждать автобус"
			result.append({"id": "bus.%d" % result.size(), "label": "%s → %s" % [label, route.leg.destination.title],
					"detail": "Бесплатно · %d м · %s" % [roundi(route.leg.metres), route.leg.line],
					"trip": route, "_source": self})
	return result


func perform(target: Dictionary, action: Dictionary, _amount: int) -> Dictionary:
	var choice: Trip = action.trip
	if trip or not _player.can_interact() or _player.street_action or _player._reaction.active \
			or not _present(target) or not choice.nearest() or not choice.leg.destination.signs.any(_present):
		return {"ok": false, "message": "Посадка недоступна."}
	trip = choice
	_sign = target
	waiting = true
	if not _hud:
		_hud = Hud.new(_host)
		_host.ui._root.add_child(_hud)
		_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var focus := trip.boarding + UP * .6
	if _nearby():
		var along := trip.leg.origin.along - minf(trip.gap, 12)
		focus = _motion.to_global(trip.bus.path.sample(along)) + UP * 1.5
	_player.camera.on_foot(_player.global_position, focus, _player.first_person)
	return {}


func clear() -> void:
	if _hud:
		_hud.clear()
	waiting = false
	trip = null
	_sign = {}
	_blocked = false
	_stationary = 0.0
	_retry = 0.0


func _nearby() -> bool:
	return _player.global_position.distance_squared_to(trip.boarding) <= Landing.REACH * Landing.REACH


func advance(delta: float) -> void:
	if not trip:
		return
	_retry -= delta
	if waiting:
		_wait()
	elif _player.vehicle is Passenger:
		_ride(delta)
	else:
		clear()


func _wait() -> void:
	var feet := _player.global_position
	if not _player.can_interact() or _player.street_action or _player._reaction.active or not _present(_sign) \
			or absf(feet.y - trip.boarding.y) > .42 or feet.distance_to(trip.boarding) > 11.0:
		clear()
		return
	if not trip.nearest() or not trip.leg.destination.signs.any(_present):
		_host.interactions.prompt.answer({"title": "Baylink", "message": "Посадка закончилась."}, _sign)
		clear()
		return
	var status := "Автобус в %d м" % ceili(trip.gap)
	_hud.waiting_at = Vector3.INF
	if not _nearby():
		_hud.waiting_at = trip.boarding
		if trip.gap == 0:
			status = "Идёт посадка"
		status += " · К месту посадки ещё %d м" % ceili(feet.distance_to(trip.boarding))
	elif trip.gap == 0:
		status = "Освободите проход к дверям"
		if trip.bus.presented and trip.bus.detailed and _retry <= 0:
			_retry = .08
			if _board():
				return
	else:
		status += " · Оставайтесь у остановки"
	_hud.present(trip.leg.destination.title, status, true)


func _board() -> bool:
	var landing := _landing.find(trip.leg.destination)
	if not landing.is_finite() or not _landing.find(trip.leg.origin, trip.bus, true).is_finite():
		return false
	var seat := Passenger.new(_player, _motion, trip.bus)
	_motion.add_child(seat)
	if not _player.board(seat):
		seat.queue_free()
		clear()
		return true
	trip.landing = landing
	waiting = false
	_retry = 0
	_hud.waiting_at = Vector3.INF
	_ride(0.0)
	return true


func _ride(delta: float) -> void:
	var bus := trip.bus
	var destination := trip.leg.destination
	var left := Trip.distance(bus, destination)
	_stationary = _stationary + delta if bus.speed < .1 else 0.0
	var status := "Ещё %d м · Выход на остановке" % roundi(minf(left, trip.leg.metres))
	if left == 0 and _retry <= 0:
		_retry = .08
		var feet := _landing.find(destination, bus)
		if feet.is_finite():
			var focus := destination.signs[0].point as Vector3
			_player.spawn_at(feet, focus)
			_host.interactions.prompt.answer({"title": destination.title, "message": "Вы приехали."}, _sign)
			clear()
			return
		_blocked = true
	if _blocked:
		status = "Выход занят · R   Вернуться на старт"
	elif not bus.active or _stationary > 24:
		status = "Рейс задержан · R   Вернуться на старт"
	_hud.present(destination.title, status, false)
