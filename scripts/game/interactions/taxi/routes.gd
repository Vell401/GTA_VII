extends RefCounted

## Survey only on request, from the driver's actual neighbourhood.
## Do not keep another city network between fares.
const Shifts := preload("res://scripts/game/campaign/shifts.gd")
const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Kerbs := preload("res://scripts/game/interactions/commerce/work/kerbs.gd")
const Landing := preload("res://scripts/game/interactions/taxi/landing.gd")
const StaticTargets := preload("res://scripts/game/interactions/focus.gd").StaticTargets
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


## Only the first few stops can be surveyed. Match a full sort, including
## ties at the cutoff, without allocating a row for every shop on the island.
static func _rank(queue: Array, limit: int, score: float, id: String) -> float:
	var row := [score, id]
	queue.insert(queue.bsearch(row), row)
	if queue.size() > limit:
		queue.pop_back()
	return queue[-1][0] if queue.size() == limit else INF


static func _sources(shops: StaticTargets, car: Transform3D) -> Array:
	# A customer just behind the cab can already be in reach. Farther
	# back, prefer the block ahead over a U-turn through a junction.
	var queue := []
	var cutoff := INF
	for i in shops.points.size():
		var gap := shops.points[i] - car.origin
		var turn := 1. + car.basis.x.dot(shops.fronts[i])
		var reverse := 80. if gap.dot(car.basis.z) > 11. else 0.
		var score := gap.length() + 35. * turn + reverse
		if score <= cutoff and shops.available(i):
			cutoff = _rank(queue, MAX_SOURCES, score, shops.rows[i].id)
	return queue


func offer(car: Landing.Car, state: Dictionary) -> Dictionary:
	if not state.active.is_empty() or _host.district.plan.layout.pieces.is_empty():
		return {}
	var shops: StaticTargets = _host.interactions.static_targets("Магазин")
	if not shops or shops.rows.size() < 2:
		return {}
	var kerbs := _survey(car.global_position)
	var lane := kerbs.graph.snap(car.global_position, 16., false, -car.global_basis.z)
	if lane.is_empty():
		return {}
	var last: Array = state.last.get(Shifts.TAXI, [])
	var previous: String = "" if last.is_empty() else _shops.resolve(last[3]).get("id", "")
	var detours := []
	for row in _sources(shops, car.global_transform):
		var source := _shops.at_target(row[1])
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


static func _drops(shops: StaticTargets, source: Dictionary, pickup: Dictionary, previous: String) -> Array:
	var queue := []
	var cutoff := INF
	var start: Vector3 = pickup.at
	var forward: Vector3 = pickup.forward
	var front: Vector3 = source.front
	for i in shops.points.size():
		var gap := shops.points[i] - start
		var distance := gap.length()
		if distance < Shifts.TAXI_MIN_DISTANCE - 17. or not is_finite(distance):
			continue
		# Prefer another block straight ahead and avoid the last recipient.
		var turn := 2. - forward.dot(gap.normalized()) - front.dot(shops.fronts[i])
		var score := absf(distance - 145.) + 55. * turn
		if score > cutoff:
			continue
		var id: String = shops.rows[i].id
		if id == previous:
			score += 240.
		if id != source.id and score <= cutoff and shops.available(i):
			cutoff = _rank(queue, MAX_DROPS, score, id)
	return queue


func _next(kerbs: Kerbs, shops: StaticTargets, source: Dictionary, pickup: Dictionary,
		previous: String) -> Dictionary:
	var start: Vector3 = pickup.at
	var fallback := {}
	var best := INF
	for row in _drops(shops, source, pickup, previous):
		var shop := _shops.at_target(row[1])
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
