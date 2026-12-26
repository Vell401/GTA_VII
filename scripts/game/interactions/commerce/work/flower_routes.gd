extends RefCounted

## Find a real car lane at each counter and enough space along its edge for
## the Suntrail. A plan with two shops but no connected street has no offer.
const Shifts := preload("res://scripts/game/campaign/shifts.gd")
const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Network := preload("res://scripts/mobility/route_network.gd")
const CELL := 100.0
const MAX_SOURCES := 5
const MAX_CANDIDATES := 14
const MAX_PATHS := 6
const LOCAL_PIECES := 112
var _host: Node
var _routes: Addresses
var _graph: Network.Graph
var _sources := []
var _receivers := {}
var _plans := {}
var _room := PhysicsShapeQueryParameters3D.new()
var _size: Vector3


func _init(session: Node, routes: Addresses, shops: Array[Dictionary]) -> void:
	_host = session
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
	_size = session.fleet.entries["mesa_suntrail"].bounds.size + Vector3(.20, .09, 2.4)
	var box := BoxShape3D.new()
	box.size = _size
	_room.shape = box
	# Traffic and the minimap may already have the directed car graph.
	# Its snap and resolve methods serialize native AStar queries.
	var nav = session.ui.minimap.navigation
	if nav._network and not nav.pending():
		_graph = nav._network._graphs.get("car")
	if not _graph and session.district.motion:
		_graph = session.district.motion._plan.network._graphs.get("car")
	if not _graph:
		_graph = _local_graph(session.district.plan.layout, _sources[0].approach)


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


## For a cold preview without traffic, bound the search to one neighbourhood.
## Reuse only actual Northspan joints, including their height and polarity.
static func _local_graph(layout: Network.Layout, center: Vector3) -> Network.Graph:
	var local := layout
	if layout.pieces.size() > LOCAL_PIECES:
		local = Network.Layout.new()
		var nearby := []
		for i in layout.pieces.size():
			var distance := center.distance_squared_to(layout.pieces[i].pose.origin)
			if distance < 320 * 320:
				nearby.append([distance, i])
		nearby.sort()
		var remap := {}
		for i in mini(nearby.size(), LOCAL_PIECES):
			var index: int = nearby[i][1]
			remap[index] = i
			local.pieces.append(layout.pieces[index])
		for joint in layout.joints:
			if remap.has(joint.x) and remap.has(joint.z):
				local.joints.append(Vector4i(remap[joint.x], joint.y, remap[joint.z], joint.w))
	var network := Network.new()
	network.build(local)
	return network._graph("car")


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
	if not _graph or source.get("model") not in Shifts.FLORISTS or not state.active.is_empty():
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
	var pickup := _bay(source, true)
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
		var drop := _bay(shop, false)
		if drop.is_empty():
			continue
		var stops := [source.address, Shifts.address("bay", pickup.at),
				Shifts.address("bay", drop.at), shop.address]
		if Shifts.quote(Shifts.FLOWERS, stops) <= 0:
			continue
		var path := _graph.resolve({"mode": "car", "points": [pickup.lane, drop.lane]})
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


func _bay(shop: Dictionary, loading: bool) -> Dictionary:
	var feet: Vector3 = shop.approach
	var first := _graph.snap(feet, 15, false)
	if first.is_empty():
		return {}
	var side := (feet - (first.point as Vector3)).slide(Vector3.UP).normalized()
	if side.is_zero_approx():
		return {}
	var axis := side.cross(Vector3.UP)
	var space: PhysicsDirectSpaceState3D = shop.owner.get_world_3d().direct_space_state
	for shift: float in [0, -5, 5, -10, 10]:
		var lane := _graph.snap(first.point + axis * shift, 2.5, false)
		if lane.is_empty():
			continue
		var before := _graph.snap(lane.point - axis * 4, 2, false)
		var after := _graph.snap(lane.point + axis * 4, 2, false)
		if before.is_empty() or after.is_empty():
			continue
		var forward: Vector3 = (after.point - before.point).slide(Vector3.UP).normalized()
		if absf(forward.dot(axis)) < .92:
			continue
		var pose := Transform3D(Basis.looking_at(forward), lane.point + side * .40)
		if pose.origin.distance_to(feet) > 17.0 or not _fits(space, pose, loading):
			continue
		var ray := PhysicsRayQueryParameters3D.create(pose.origin + Vector3.UP * 1.12, feet + Vector3.UP * 1.12, 1)
		if not space.intersect_ray(ray).is_empty():
			continue
		return {"lane": lane.at, "at": pose.origin}
	return {}


func _fits(space: PhysicsDirectSpaceState3D, pose: Transform3D, loading: bool) -> bool:
	# A car already at the issuing counter can carry this order. The receiver
	# needs an empty bay. Avoid bridges crossing the same plan coordinates.
	_room.collision_mask = 1 if loading else 3
	_room.transform = pose.translated_local(Vector3.UP * (_size.y * .5 + .18))
	if not space.intersect_shape(_room, 1).is_empty():
		return false
	for x in [-1, 1]:
		for z in [-1, 1]:
			var tyre := pose * Vector3(x * _size.x * .41, 0, z * _size.z * .39)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tyre + Vector3.UP * .32,
					tyre - Vector3.UP * .25, 1))
			if hit.is_empty() or hit.normal.y < .95 or absf(hit.position.y - tyre.y) > .10:
				return false
	return true
