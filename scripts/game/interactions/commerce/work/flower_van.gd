extends RefCounted

## A vehicle reference and its driven distance belong to this particular
## play copy. An old loading receipt alone cannot recreate a vehicle.
const Car := preload("res://scripts/game/cars/car.gd")
const Shifts := preload("res://scripts/game/campaign/shifts.gd")
const Box := preload("res://scripts/game/interactions/commerce/work/flower_box.gd")
const STRONG_IMPACT := .94
var _host: Node
var _carrier: Car
var _box: Box
var _last_at := Vector3.INF
var _last_speed := 0.0
var _metres := 0.0
# A failed impact receipt belongs to the order, even after losing its car.
var impact_receipt := {}
var impact_pending: bool:
	get: return not impact_receipt.is_empty()


func _init(session: Node) -> void:
	_host = session


func attached() -> bool:
	return is_instance_valid(_carrier) and _carrier.is_inside_tree() and not _carrier.is_queued_for_deletion() \
			and _carrier.get_world_3d() == _host.player.get_world_3d()


func box_top(car: Car) -> Vector3:
	if not attached() or _carrier != car or not is_instance_valid(_box):
		return Vector3.INF
	return _box.to_global(Vector3.UP * .64)


func release() -> void:
	if is_instance_valid(_box):
		_box.hide()
		_box.queue_free()
	_box = null
	_carrier = null
	_metres = 0.0
	_last_speed = 0.0


func load_vehicle(vehicle: Car, order: Dictionary) -> void:
	release()
	_carrier = vehicle
	_last_at = vehicle.global_position
	_box = Box.new()
	_carrier._rig._sprung.add_child(_box)
	_box.set_meta(&"delivery_order", order.id)
	_box.mount(_carrier, order.number)


func advance(delta: float, order: Dictionary) -> String:
	if not attached():
		# A resumed slot starts in recovery already. Announce a lost car
		# just once if this play copy actually had one.
		if _last_at != Vector3.INF:
			release()
			_last_at = Vector3.INF
			return "lost"
		return ""
	var at := _carrier.global_position
	var moved := at.distance_to(_last_at)
	var speed := _carrier.linear_velocity.length()
	var travel := (_last_speed + speed) * .5 * delta
	_last_at = at
	_last_speed = speed
	# R, garage replacement and parking restoration can reposition the same
	# instance. Never count that jump, nor somebody else pushing a parked car.
	if not at.is_finite() or moved > maxf(2.5, 1.5 * travel + .50):
		release()
		_last_at = Vector3.INF
		return "lost"
	if _host.player.vehicle == _carrier and _carrier._occupied:
		_metres = minf(1_000_000, _metres + minf(moved, travel * 1.2))
		# HullContact reports solver contact and traffic impulses. Braking,
		# high speed and suspension movement do not by themselves affect tips.
		if order.tip > 0 and not impact_pending and _carrier.impact_recovery > STRONG_IMPACT:
			return Shifts.IMPACT
	return ""


func _near_bay(car: Car, order: Dictionary) -> bool:
	var at := Shifts.point(order.stops[order.step])
	var gap := car.global_position - at
	var reach := Shifts.LOAD_RADIUS if order.step == 1 else Shifts.UNLOAD_RADIUS
	return absf(gap.y) <= 1.48 and Vector2(gap.x, gap.z).length() < reach - .02


func _panel(car: Car) -> bool:
	if not is_instance_valid(car) or not car.is_inside_tree() or car.is_queued_for_deletion() or _host.ports \
			or car._occupied or car.speed_kmh() > .5 or not car.can_exit() or not _host.player.can_interact():
		return false
	var local := car.to_local(_host.player.global_position)
	var half: Vector3 = _host.fleet.entries[car.get_meta(&"model_id")].bounds.size * .5
	# Back half of either side, or directly behind the boot. This excludes
	# the driver's door, the camper landing and all interior surfaces.
	if absf(local.y) > .47 or local.z < 0 or (absf(local.x) < half.x and local.z < half.z):
		return false
	var surface := local.clamp(-half, half)
	surface.y = local.y
	return local.distance_to(surface) <= 2.10


func _ready_to_unload(car: Car, order: Dictionary) -> bool:
	var at := Shifts.address("car", car.global_position)
	return _metres >= Shifts.required_metres(order.origin, at) and car.global_position.distance_to(_last_at) <= 2.5


func quick(car: Car, order: Dictionary) -> String:
	if order.step == 1 and _panel(car) and _near_bay(car, order):
		return "cargo.load"
	if order.step == 2 and attached() and car == _carrier and _panel(car) and _near_bay(car, order) \
			and _ready_to_unload(car, order):
		return "cargo.unload"
	return ""


func action(target: Dictionary, order: Dictionary) -> Dictionary:
	var car := target.get("owner") as Car
	if target.get("driving", false) or not _panel(car):
		return {}
	var id := quick(car, order)
	if id.is_empty():
		if order.step != 2 or not attached() or car != _carrier:
			return {}
		return {"id": "cargo.transit", "label": "Коробка Bayglass №%d" % order.number,
				"disabled": "Сначала довезите её до места выгрузки"}
	var label := "Погрузить коробку" if id == "cargo.load" else "Выгрузить коробку"
	return {"id": id, "label": label, "detail": "Цветы Bayglass · Заказ №%d" % order.number,
			"order": order.id, "load": order.load, "car_id": car.get_instance_id()}


func receipt(target: Dictionary, selected: Dictionary, order: Dictionary, id: String) -> Dictionary:
	var car := target.get("owner") as Car
	if target.get("driving", false) or not _panel(car) or selected.get("car_id") != car.get_instance_id() \
			or selected.get("order") != order.id or selected.get("load") != order.load:
		return {}
	var expected := quick(car, order)
	if expected.is_empty() or selected.id != expected or not _host.interactions.can_see(target.point, car):
		return {}
	var kind := Shifts.LOAD if expected == "cargo.load" else Shifts.UNLOAD
	return Shifts.cargo(kind, id, order, car.get_meta(&"model_id"),
			Shifts.address("car", car.global_position), floori(_metres))
