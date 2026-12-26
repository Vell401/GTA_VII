extends RefCounted

## Repeatable orders are independent of the episode checkpoint. Accepting,
## visiting the intermediate address and getting paid are distinct receipts.
const BREAKFAST := "breakfast"
const PRESS := "press"
const TITLES := {BREAKFAST: "Завтрак для смены", PRESS: "Свежий номер"}
const OPEN := "shift_start"
const VISIT := "shift_visit"
const CANCEL := "shift_cancel"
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
	return {"model": fields[0], "at": Vector2(int(fields[1]), int(fields[2])) * .01}


static func quote(work: String, stops: Array) -> int:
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
	return {"kind": "shift", "id": "pay_" + active.id, "work": active.work, "amount": active.reward}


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
		VISIT:
			if order.is_empty() or order.step != 1 or event.id != "visit_" + order.id \
					or not event.get("at") is String or event.at != order.stops[1]:
				return false
			order.step = 2
		CANCEL:
			if order.is_empty() or event.id != "cancel_" + order.id:
				return false
			state.active = {}
		"shift":
			if order.is_empty() or order.step != 2 or event.id != "pay_" + order.id \
					or event.work != order.work or event.amount != order.reward:
				return false
			state.completed[order.work] = state.completed.get(order.work, 0) + 1
			state.last[order.work] = order.stops
			state.active = {}
		_:
			return false
	return true
