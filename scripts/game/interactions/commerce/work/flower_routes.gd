extends RefCounted

## Find a real car lane at each counter and enough space along its edge for
## the Suntrail. A plan with two shops but no connected street has no offer.
const Shifts := preload("res://scripts/game/campaign/shifts.gd")
const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Kerbs := preload("res://scripts/game/interactions/commerce/work/kerbs.gd")
const CELL := 100.0
const MAX_SOURCES := 5
const MAX_CANDIDATES := 14
const MAX_PATHS := 6
var _routes: Addresses
var _kerbs: Kerbs
var _sources := []
var _receivers := {}
var _plans := {}


func _init(session: Node, routes: Addresses, shops: Array[Dictionary]) -> void:
	_routes = routes
	var origin: Vector3 = session.district.home.origin
	for shop in shops:
		if shop.get("model") in Shifts.FLORISTS:
			_sources.append(shop)
		elif shop.get("model") in Shifts.RECIPIENTS:
			_receivers.get_or_add(_cell(shop.approach), []).append(shop)
	if _sources.is_empty() or _receivers.is_empty() or session.district.plan.layout.pieces.is_empty():
		_sources.clear()
		return
	_sources.sort_custom(func(a, b): return origin.distance_squared_to(a.approach) < origin.distance_squared_to(b.approach))
	var size: Vector3 = session.fleet.entries["mesa_suntrail"].bounds.size + Vector3(.20, .09, 2.4)
	_kerbs = Kerbs.new(session, _sources[0].approach, size)


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func offer(state: Dictionary) -> Dictionary:
	if not state.active.is_empty():
		return {}
	for index in mini(MAX_SOURCES, _sources.size()):
		var source := _routes.at_target(_sources[index].id)
		var order := proposal(source, state)
		if not order.is_empty():
			return order
	return {}


func proposal(source: Dictionary, state: Dictionary) -> Dictionary:
	if not _kerbs or source.get("model") not in Shifts.FLORISTS or not state.active.is_empty():
		return {}
	if not _plans.has(source.address):
		_plans[source.address] = _options(source)
	var options: Array = _plans[source.address]
	if options.is_empty():
		return {}
	var index: int = state.completed.get(Shifts.FLOWERS, 0) % options.size()
	var previous: Array = state.last.get(Shifts.FLOWERS, [])
	for i in options.size():
		var stops: Array = options[(index + i) % options.size()]
		if options.size() > 1 and not previous.is_empty() and stops[3] == previous[3] and i == 0:
			continue
		if not _routes.resolve(stops[3]).is_empty():
			return {"work": Shifts.FLOWERS, "stops": stops, "reward": Shifts.quote(Shifts.FLOWERS, stops),
					"tip": Shifts.TIP, "number": state.number + 1}
	return {}


func _options(source: Dictionary) -> Array:
	var pickup := _kerbs.find(source, true)
	if pickup.is_empty():
		return []
	var cell := _cell(source.approach)
	var candidates := []
	for x in range(cell.x - 3, cell.x + 4):
		for z in range(cell.y - 3, cell.y + 4):
			for shop: Dictionary in _receivers.get(Vector2i(x, z), []):
				var distance: float = source.approach.distance_to(shop.approach)
				if distance < 54 or distance > 310:
					continue
				# Prefer a different block on the same side of the avenue.
				var turn: float = 1.0 - source.front.dot(shop.front)
				candidates.append([absf(distance - 120.0) + 32 * turn, shop.id])
	candidates.sort()
	var options := []
	var detours := []
	var paths := 0
	for i in mini(MAX_CANDIDATES, candidates.size()):
		var shop := _routes.at_target(candidates[i][1])
		if shop.is_empty():
			continue
		var drop := _kerbs.find(shop, false)
		if drop.is_empty():
			continue
		var stops := [source.address, Shifts.address("bay", pickup.at),
				Shifts.address("bay", drop.at), shop.address]
		if Shifts.quote(Shifts.FLOWERS, stops) <= 0:
			continue
		var path := _kerbs.graph.resolve({"mode": "car", "points": [pickup.lane, drop.lane]})
		paths += 1
		if path.ok:
			if path.length > pickup.at.distance_to(drop.at) * 2.5:
				detours.append(stops)
			else:
				options.append(stops)
		if options.size() == 3 or paths == MAX_PATHS:
			break
	if options.size() < 2:
		options.append_array(detours.slice(0, 2 - options.size()))
	return options
