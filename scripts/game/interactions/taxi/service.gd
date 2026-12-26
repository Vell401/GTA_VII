extends RefCounted

## The journal knows a passenger has boarded. Only this play copy knows
## which physical cab they took and how far its driver has gone.
const Routes := preload("res://scripts/game/interactions/taxi/routes.gd")
const Passenger := preload("res://scripts/game/interactions/taxi/passenger.gd")
const Shifts := Routes.Shifts
const Car := Routes.Landing.Car
const START := "taxi.start"
const BOARD := "taxi.board"
const LEAVE := "taxi.leave"
const STOP_TIME := .65
var rider := Passenger.new()
var _host: Node
var _shops: Routes.Addresses
var _routes: Routes
var _route := {}
var _offer := {}
var _arrival := {}
var _cab: Car
var _last := Vector3.INF
var _speed := 0.
var _metres := 0.
var _stopped := 0.


func _init(session: Node, shops: Routes.Addresses) -> void:
	_host = session
	_shops = shops
	_routes = Routes.new(session, shops)


func _driver(car: Car) -> bool:
	return is_instance_valid(car) and car.is_inside_tree() and not car.is_queued_for_deletion() \
			and car.get_meta(&"model_id") == Shifts.TAXI_MODEL and car._occupied \
			and _host.player.vehicle == car and car.get_world_3d() == _host.player.get_world_3d() \
			and not _host.ports and car.can_exit() and car.speed_kmh() <= .5


func _near(car: Car, bay: Dictionary) -> bool:
	var gap: Vector3 = car.global_position - bay.at
	return absf(gap.y) <= 1.48 and gap.slide(Vector3.UP).length() < Shifts.TAXI_RADIUS - .02 \
			and -car.global_basis.z.dot(bay.forward) > .85


func _access(car: Car, order: Dictionary) -> Dictionary:
	if _route.is_empty() or not _driver(car):
		return {}
	if _last == Vector3.INF:
		if _near(car, _route.pickup) and not rider.finished:
			return _routes.landing.access(car, _route.pickup.feet)
	elif car == _cab and rider.seated and car.global_position.distance_to(_last) <= 2.5 and _near(car, _route.drop):
		var at := Shifts.address("car", car.global_position)
		if floori(_metres) >= Shifts.required_metres(order.origin, at):
			return _routes.landing.access(car)
	return {}


func quick(car: Car, order: Dictionary) -> String:
	if order.get("work") != Shifts.TAXI or _access(car, order).is_empty():
		return ""
	return BOARD if _last == Vector3.INF else LEAVE


func prompt(target: Dictionary, order: Dictionary) -> void:
	var car: Car = target.owner
	if order.get("work") != Shifts.TAXI or _route.is_empty() or not _driver(car):
		return
	var pickup := _last == Vector3.INF
	if not pickup and (car != _cab or not rider.seated):
		return
	var bay: Dictionary = _route.pickup if pickup else _route.drop
	var gap: Vector3 = car.global_position - bay.at
	if absf(gap.y) > 1.48 or gap.slide(Vector3.UP).length() > Shifts.TAXI_RADIUS + 2.:
		return
	target.brief = true
	var id := quick(car, order)
	if not id.is_empty():
		target.quick = id
		target.hint = "Пригласить пассажира" if pickup else "Высадить пассажира"
	elif -car.global_basis.z.dot(bay.forward) <= .85:
		target.driver_help = "Тротуар должен быть справа"
	elif not _near(car, bay):
		target.driver_help = "Подъедьте ближе к метке"
	else:
		target.driver_help = "Нужен свободный выход справа"


func description(stops: Array) -> String:
	var from := _shops.resolve(stops[0])
	var to := _shops.resolve(stops[3])
	if from.is_empty() or to.is_empty():
		return "Адрес недоступен. Отказаться от заказа можно в рюкзаке."
	var text := "%s → %s. " % [from.title, to.title]
	if _last != Vector3.INF:
		return text + "Остановите это такси у метки правым бортом к тротуару. Пассажир выйдет сам."
	return text + "Подъедьте правым бортом к тротуару. Нажмите E для посадки и остановитесь у второй метки."


func action(car: Car, state: Dictionary, id: String, paid: bool) -> Dictionary:
	var order: Dictionary = state.active
	var row := {"id": START, "label": Shifts.TITLES[Shifts.TAXI], "car_id": car.get_instance_id()}
	if not _driver(car):
		row.disabled = "Сначала остановитесь"
	elif not order.is_empty():
		if order.work != Shifts.TAXI:
			row.disabled = "Завершите текущий заказ"
			return row
		var shortcut := quick(car, order)
		if shortcut.is_empty():
			row.disabled = "У метки нужен свободный выход справа"
		else:
			row.id = shortcut
			row.label = "Пригласить пассажира" if shortcut == BOARD else "Высадить пассажира"
			row.detail = "Заказ №%d · Sunline" % order.number
			row.order = order.id
			row.ride = order.ride
	elif not rider.finished:
		row.disabled = "Пассажир выходит"
	else:
		_offer = _routes.offer(car, state)
		if _offer.is_empty():
			row.disabled = "Поблизости нет доступного маршрута"
		else:
			row.order = id
			row.stops = _offer.stops.duplicate()
			row.detail = "Оплата %d $" % _offer.reward if paid else "Репетиция без оплаты"
			row.confirm = "%s\n%s. Взять заказ №%d?" % [description(row.stops), row.detail, state.number + 1]
	return row


func receipt(car: Car, action_row: Dictionary, order: Dictionary, id: String) -> Dictionary:
	if not _driver(car) or action_row.get("car_id") != car.get_instance_id():
		return {}
	if order.is_empty():
		if action_row.id != START or action_row.get("order") != id or not rider.finished \
				or _offer.is_empty() or action_row.get("stops") != _offer.stops \
				or _shops.resolve(_offer.stops[0]).is_empty() or _shops.resolve(_offer.stops[3]).is_empty():
			return {}
		return Shifts.start(id, Shifts.TAXI, _offer.stops)
	if order.work != Shifts.TAXI or action_row.get("order") != order.id or action_row.get("ride") != order.ride \
			or _shops.resolve(order.stops[0]).is_empty() or _shops.resolve(order.stops[3]).is_empty():
		return {}
	_arrival = _access(car, order)
	if _arrival.is_empty():
		return {}
	var at := Shifts.address("car", car.global_position)
	if action_row.id == BOARD and _last == Vector3.INF:
		return Shifts.board_taxi(id, order, Shifts.TAXI_MODEL, at)
	if action_row.id == LEAVE and car == _cab:
		return Shifts.taxi_payment(order, Shifts.TAXI_MODEL, at, floori(_metres))
	return {}


## Change the passenger only after a successful transaction. On a failed
## write they remain in their seat and E can retry the same drop-off.
func accepted(event: Dictionary, car: Car) -> void:
	match event.kind:
		Shifts.OPEN:
			_route = _offer
			_offer = {}
		Shifts.BOARD:
			_cab = car
			_last = car.global_position
			rider.board(car, _arrival.door, _arrival.side)
		Shifts.CANCEL:
			rider.clear()
			_route = {}
			_reset()
		"shift":
			rider.leave(_host.district, _arrival.feet, _arrival.away, _arrival.door)
			_route = {}
			_reset()


func _reset() -> void:
	_cab = null
	_last = Vector3.INF
	_metres = 0.
	_speed = 0.
	_stopped = 0.


## An old boarding receipt, or a replaced cab, sends the driver back to
## the original customer. Neither situation can recreate a paid ride.
func destination(order: Dictionary) -> Dictionary:
	if _route.is_empty():
		_route = _routes.restore(order.stops)
	if _route.is_empty():
		return {}
	var pickup := _last == Vector3.INF
	var shop := _shops.resolve(order.stops[0 if pickup else 3])
	if shop.is_empty():
		return {}
	if pickup and rider.finished:
		var bay: Dictionary = _route.pickup
		rider.wait_at(_host.district, bay.feet, bay.at - bay.feet, order.id)
	var caption := "Высадить пассажира"
	if pickup:
		caption = "Забрать повторно" if order.step == 2 else "Забрать пассажира"
	return {"title": shop.title, "approach": Shifts.point(order.stops[1 if pickup else 2]), "caption": caption}


func advance(delta: float, order: Dictionary) -> Dictionary:
	rider.advance(delta)
	if _last == Vector3.INF:
		return {}
	if not _measure(delta):
		rider.clear()
		_reset()
		return {"lost": true}
	if not _driver(_cab) or not _near(_cab, _route.drop):
		_stopped = 0.
		return {}
	_stopped += delta
	if _stopped < STOP_TIME:
		return {}
	var row := {"id": LEAVE, "order": order.id, "ride": order.ride, "car_id": _cab.get_instance_id()}
	var event := receipt(_cab, row, order, "")
	_stopped = 0. if event.is_empty() else -INF
	return event


func _measure(delta: float) -> bool:
	if not is_instance_valid(_cab) or not _cab.is_inside_tree() or _cab.is_queued_for_deletion() \
			or _cab.get_world_3d() != _host.player.get_world_3d() or rider.finished:
		return false
	var at := _cab.global_position
	var moved := at.distance_to(_last)
	var speed := _cab.linear_velocity.length()
	var travel := (_speed + speed) * .5 * delta
	if not at.is_finite() or moved > maxf(2.5, 1.5 * travel + .50):
		return false
	if _host.player.vehicle == _cab and _cab._occupied:
		_metres = minf(1_000_000., _metres + minf(moved, travel * 1.2))
	_last = at
	_speed = speed
	return true
