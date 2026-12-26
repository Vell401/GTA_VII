extends RefCounted

## Repeatable orders are independent of the episode checkpoint. Accepting,
## visiting the intermediate address and getting paid are distinct receipts.
const BREAKFAST := "breakfast"
const PRESS := "press"
const FLOWERS := "bayglass_delivery"
const TITLES := {BREAKFAST: "Завтрак для смены", PRESS: "Свежий номер", FLOWERS: "Бережная доставка"}
const OPEN := "shift_start"
const VISIT := "shift_visit"
const CANCEL := "shift_cancel"
const LOAD := "cargo_load"
const IMPACT := "cargo_impact"
const RETURN := "cargo_return"
const UNLOAD := "cargo_unload"
const CARGO := [LOAD, IMPACT, RETURN, UNLOAD]
const TIP := 5
const LOAD_RADIUS := 22.0
const UNLOAD_RADIUS := 14.0
const FLORISTS := ["bayglass_florist", "bayglass_flower_stand"]
const RECIPIENTS := ["sunset_laundrette", "citrus_market", "paper_nautilus", "manta_diner",
		"solstice_cinema", "redwood_corner", "sienna_tailor", "poppy_surf", "side_b_records", "seafoam_cycles"]
const RECEIPTS := {"visit_": VISIT, "cancel_": CANCEL, "pay_": "shift"}
const PUBLISHERS := ["paper_nautilus", "nautilus_book_cart"]
const BAKERIES := ["redwood_corner", "manta_diner", "paloma_coffee_cart"]
const CUSTOMERS := ["sienna_tailor", "seafoam_cycles", "side_b_records", "paper_nautilus",
		"poppy_surf", "bayglass_florist", "sunset_laundrette", "solstice_cinema", "dawn_petrol"]
const SIGNS := ["bayglass_florist", "sienna_tailor", "seafoam_cycles", "poppy_surf",
		"sunset_laundrette", "tidal_fishmarket"]


static func fresh() -> Dictionary:
	return {"number": 0, "active": {}, "completed": {}, "last": {}}


## Document indices may change when another object is inserted. Identify a
## branch by its model and placement in the plan, rounded to the centimetre.
## The last component distinguishes shops on stacked decks.
static func address(model: String, origin: Vector3) -> String:
	return "%s_%d_%d_%d" % [model, roundi(origin.x * 100), roundi(origin.z * 100), roundi(origin.y * 100)]


static func _decode(address_id: Variant) -> Dictionary:
	if not address_id is String or address_id.length() > 64:
		return {}
	var fields: PackedStringArray = address_id.rsplit("_", true, 3)
	if fields.size() == 4 and not fields[1].is_valid_int():
		fields = address_id.rsplit("_", true, 2) # Original one-level address.
	if fields.size() not in [3, 4]:
		return {}
	for field in fields.slice(1):
		if not field.is_valid_int() or field.length() > 10 or str(int(field)) != field:
			return {}
	return {"model": fields[0], "at": Vector2(int(fields[1]), int(fields[2])) * .01,
			"level": int(fields[3]) * .01 if fields.size() == 4 else INF}


static func point(address_id: String) -> Vector3:
	var place := _decode(address_id)
	if place.is_empty():
		return Vector3.INF
	return Vector3(place.at.x, place.level, place.at.y)


static func _beside(a: Dictionary, b: Dictionary, radius: float) -> bool:
	return absf(a.level - b.level) <= 1.5 and a.at.distance_to(b.at) <= radius


## The four stops are the florist, the two kerbside bays and the recipient.
## Reconstruct the agreed price from fixed locations, never the odometer.
static func _freight_quote(stops: Array) -> int:
	if stops.size() != 4:
		return 0
	var source := _decode(stops[0])
	var pickup := _decode(stops[1])
	var parking := _decode(stops[2])
	var destination := _decode(stops[3])
	if source.get("model") not in FLORISTS or destination.get("model") not in RECIPIENTS \
			or pickup.get("model") != "bay" or parking.get("model") != "bay":
		return 0
	if not _beside(source, pickup, 32) or not _beside(parking, destination, 32):
		return 0
	var gap: float = pickup.at.distance_to(parking.at)
	return clampi(18 + roundi(gap * .07), 24, 40) if gap >= 65 else 0


static func quote(work: String, stops: Array) -> int:
	if work == FLOWERS:
		return _freight_quote(stops)
	if stops.size() != 3:
		return 0
	var a := _decode(stops[0])
	var b := _decode(stops[1])
	var c := _decode(stops[2])
	if a.is_empty() or b.is_empty() or c.is_empty():
		return 0
	match work:
		BREAKFAST:
			if a.model != "citrus_market" or b.model not in BAKERIES or c.model not in CUSTOMERS:
				return 0
		PRESS:
			if a.model not in PUBLISHERS or b.model not in SIGNS or stops[0] != stops[2]:
				return 0
		_:
			return 0
	var first: float = a.at.distance_to(b.at)
	var second: float = b.at.distance_to(c.at)
	if first < 3 or second < 3:
		return 0
	# The offer is fixed by the two legs. Detours never increase it.
	var base := 12 if work == BREAKFAST else 14
	return mini(32, base + roundi((first + second) / 14.0))


static func start(order: String, work: String, stops: Array) -> Dictionary:
	return {"kind": OPEN, "id": order, "work": work, "stops": stops.duplicate(), "amount": 0}


static func visit(order: String, address_id: String) -> Dictionary:
	return {"kind": VISIT, "id": "visit_" + order, "at": address_id, "amount": 0}


static func cancel(order: String) -> Dictionary:
	return {"kind": CANCEL, "id": "cancel_" + order, "amount": 0}


static func payment(active: Dictionary) -> Dictionary:
	var result := {"kind": "shift", "id": "pay_" + active.id, "work": active.work, "amount": active.reward}
	if active.work == FLOWERS:
		result.tip = active.tip
		result.amount += active.tip
	return result


static func cargo(kind: String, id: String, order: Dictionary, vehicle: String, at := "", metres := 0) -> Dictionary:
	return {"kind": kind, "id": id, "order": order.id, "load": order.load, "vehicle": vehicle,
			"at": at, "metres": metres, "amount": 0}


static func _cargo(order: Dictionary, event: Dictionary) -> bool:
	if order.get("work") != FLOWERS or event.get("order") != order.id or event.get("load") != order.load:
		return false
	var metres: Variant = event.get("metres")
	if not (metres is int or metres is float) or not is_finite(metres) or metres < 0 \
			or metres > 1_000_000 or floorf(metres) != metres:
		return false
	event.metres = int(metres)
	if event.kind == LOAD:
		var start := _decode(event.get("at"))
		if order.step != 1 or start.get("model") != "car" or not _beside(start, _decode(order.stops[1]), LOAD_RADIUS):
			return false
		order.vehicle = event.vehicle
		order.load = event.id
		order.origin = event.at
		order.step = 2
		return true
	if order.step != 2 or event.vehicle != order.vehicle:
		return false
	match event.kind:
		IMPACT:
			if order.tip == 0:
				return false
			order.tip = 0
		RETURN:
			order.step = 1
			order.load = ""
			order.vehicle = ""
			order.origin = ""
		UNLOAD:
			var end := _decode(event.get("at"))
			if end.get("model") != "car" or not _beside(end, _decode(order.stops[2]), UNLOAD_RADIUS):
				return false
			if metres < required_metres(order.origin, event.at):
				return false
			order.step = 3
		_:
			return false
	return true


static func required_metres(start: String, end: String) -> int:
	return maxi(20, floori(point(start).distance_to(point(end)) * .90))


static func apply(state: Dictionary, event: Dictionary) -> bool:
	var order: Dictionary = state.active
	match event.kind:
		OPEN:
			if not order.is_empty() or event.id.length() > 56 or not event.get("work") is String \
					or not event.get("stops") is Array:
				return false
			var reward := quote(event.work, event.stops)
			if reward <= 0:
				return false
			state.number += 1
			state.active = {"id": event.id, "number": state.number, "work": event.work,
					"stops": event.stops, "step": 1, "reward": reward}
			if event.work == FLOWERS:
				state.active.merge({"load": "", "vehicle": "", "origin": "", "tip": TIP})
		LOAD, IMPACT, RETURN, UNLOAD:
			return _cargo(order, event)
		VISIT:
			if order.is_empty() or order.work == FLOWERS or order.step != 1 or event.id != "visit_" + order.id \
					or not event.get("at") is String or event.at != order.stops[1]:
				return false
			order.step = 2
		CANCEL:
			if order.is_empty() or event.id != "cancel_" + order.id:
				return false
			state.active = {}
		"shift":
			if order.is_empty() or event.id != "pay_" + order.id or event.work != order.work:
				return false
			if order.work == FLOWERS:
				if order.step != 3 or event.get("tip") != order.tip or event.amount != order.reward + order.tip:
					return false
				event.tip = int(event.tip)
			elif order.step != 2 or event.amount != order.reward:
				return false
			state.completed[order.work] = state.completed.get(order.work, 0) + 1
			state.last[order.work] = order.stops
			state.active = {}
		_:
			return false
	return true
