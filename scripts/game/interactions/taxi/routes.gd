extends RefCounted

## Survey only on request, from the driver's actual neighbourhood.
## Do not keep another city network between fares.
const Shifts := preload("res://scripts/game/campaign/shifts.gd")
const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Kerbs := preload("res://scripts/game/interactions/commerce/work/kerbs.gd")
const Landing := preload("res://scripts/game/interactions/taxi/landing.gd")
const MAX_SOURCES := 8
const MAX_DROPS := 14
var _host: Node
var _shops: Addresses
var landing: Landing


func _init(session: Node, shops: Addresses) -> void:
	_host = session
	_shops = shops
	landing = Landing.new(session)


func _survey(center: Vector3) -> Kerbs:
	var size: Vector3 = _host.fleet.entries[Shifts.TAXI_MODEL].bounds.size
	return Kerbs.new(_host, center, size + Vector3(.20, .09, 1.2))


func offer(car: Landing.Car, state: Dictionary) -> Dictionary:
	if not state.active.is_empty() or _host.district.plan.layout.pieces.is_empty():
		return {}
	var shops: Array[Dictionary] = _host.interactions.targets("Магазин")
	if shops.size() < 2:
		return {}
	var kerbs := _survey(car.global_position)
	var lane := kerbs.graph.snap(car.global_position, 16., false, -car.global_basis.z)
	if lane.is_empty():
		return {}
	# A customer just behind the cab can already be in reach. Farther
	# back, prefer the block ahead over a U-turn through a junction.
	var queue := []
	for shop in shops:
		var gap: Vector3 = shop.approach - car.global_position
		var turn: float = 1. + car.global_basis.x.dot(shop.front)
		var reverse := 80. if gap.dot(car.global_basis.z) > 11. else 0.
		queue.append([gap.length() + 35. * turn + reverse, shop.id])
	queue.sort()
	var last: Array = state.last.get(Shifts.TAXI, [])
	var previous: String = "" if last.is_empty() else _shops.resolve(last[3]).get("id", "")
	var detours := []
	for i in mini(queue.size(), MAX_SOURCES):
		var source := _shops.at_target(queue[i][1])
		if source.is_empty():
			continue
		var pickup := kerbs.find(source, false, landing.sample, car, car.global_position)
		if pickup.is_empty():
			continue
		var distance := _distance(kerbs, lane.at, pickup.lane)
		if not is_finite(distance):
			continue
		# A nearby point in the opposite lane can require driving around
		# several blocks. Use such an approach only as a last resort.
		if distance > maxf(24., 1.8 * car.global_position.distance_to(pickup.at)):
			detours.append([distance, source.id, source, pickup])
			continue
		var ride := _next(kerbs, shops, source, pickup, previous)
		if not ride.is_empty():
			return ride
	detours.sort()
	for item in detours:
		var ride := _next(kerbs, shops, item[2], item[3], previous)
		if not ride.is_empty():
			return ride
	return {}


func _next(kerbs: Kerbs, shops: Array[Dictionary], source: Dictionary, pickup: Dictionary,
		previous: String) -> Dictionary:
	var queue := []
	var start: Vector3 = pickup.at
	var forward: Vector3 = pickup.forward
	for shop in shops:
		var gap: Vector3 = shop.approach - start
		if shop.id == source.id or gap.length() < Shifts.TAXI_MIN_DISTANCE - 17.:
			continue
		# Prefer another block straight ahead and avoid the last recipient.
		var turn: float = 2. - forward.dot(gap.normalized()) - source.front.dot(shop.front)
		var score := absf(gap.length() - 145.) + 55. * turn
		if shop.id == previous:
			score += 240.
		queue.append([score, shop.id])
	queue.sort()
	var fallback := {}
	var best := INF
	for i in mini(queue.size(), MAX_DROPS):
		var shop := _shops.at_target(queue[i][1])
		if shop.is_empty():
			continue
		var drop := kerbs.find(shop, false, landing.sample)
		if drop.is_empty():
			continue
		var stops := [source.address, Shifts.address("bay", start), Shifts.address("bay", drop.at), shop.address]
		var reward := Shifts.quote(Shifts.TAXI, stops)
		if reward <= 0:
			continue
		var distance := _distance(kerbs, pickup.lane, drop.lane)
		if distance < best:
			best = distance
			fallback = {"stops": stops, "pickup": pickup, "drop": drop, "reward": reward}
			if distance < 2. * start.distance_to(drop.at):
				break
	return fallback


static func _distance(kerbs: Kerbs, start: Array, end: Array) -> float:
	if start == end:
		return 0.
	var path := kerbs.graph.resolve({"mode": "car", "points": [start, end]})
	return path.length if path.ok else INF


## On restart keep the agreed bays, including their deck. A parked
## vehicle can wait there already. Recheck live obstacles at the door.
func restore(stops: Array) -> Dictionary:
	var source := _shops.resolve(stops[0])
	var target := _shops.resolve(stops[3])
	if source.is_empty() or target.is_empty() or _host.district.plan.layout.pieces.is_empty():
		return {}
	var start := Shifts.point(stops[1])
	var end := Shifts.point(stops[2])
	var kerbs := _survey(start)
	var pickup := kerbs.find(source, true, landing.sample, null, start)
	var drop := kerbs.find(target, true, landing.sample, null, end)
	if pickup.is_empty() or drop.is_empty() or start.distance_to(pickup.at) > .10 \
			or end.distance_to(drop.at) > .10 or not is_finite(_distance(kerbs, pickup.lane, drop.lane)):
		return {}
	return {"stops": stops, "pickup": pickup, "drop": drop}
