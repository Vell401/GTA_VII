extends RefCounted

## Shared by the editor, a private play session and scene export.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Network := preload("res://scripts/mobility/route_network.gd")
const SEED := 517
const MAX_SEED := 2147483647
const VARIATION := 1.0

var routes: Array[Dictionary] = []
var parked: Array[Dictionary] = []
var traffic_seed := SEED
var traffic_variation := VARIATION
var network := Network.new()
var _road_key: Array = []
var _service_key: Array = []
var _traffic_ids := {Actor.TRAIN: true, "juniper_stop_post": true}


func _init() -> void:
	for car: Dictionary in Actor.Cars.Library.MODELS:
		_traffic_ids[car.id] = true


func preview_network(doc, stops: PackedVector3Array) -> Network:
	# A document signal can reach the route tool before motion.refresh().
	# Reuse only the graph for this document, road revision and stop layout.
	if _road_key != [doc.get_instance_id(), doc.road_revision, doc.layout.pieces.size(), stops]:
		return null
	return network.preview(doc.layout, doc.objects)


func update(doc, resolved: Array[Dictionary] = []) -> bool:
	# Camera movement and changes to buildings, lighting or ground need no
	# new paths. Only road joins and bus stop signs change the graph.
	var stops := PackedVector3Array()
	var placements: Array[Dictionary] = []
	var seen := {}
	var indices: Array[int] = doc.matching_indices(_traffic_ids)
	var built_in: Array[Dictionary] = doc.layout.roadside_objects()
	for i in indices.size() + built_in.size():
		var index := indices[i] if i < indices.size() else -1
		var row: Dictionary = doc.objects[index] if index >= 0 else built_in[i - indices.size()]
		# Section stops already belong to their tracks. Placed cars win
		# over built-ins at the same pose and keep the original object index.
		if row.id == "juniper_stop_post":
			if index >= 0:
				stops.append(row.pose.origin)
		elif _traffic_ids.has(row.id) and not seen.has(row.pose):
			seen[row.pose] = true
			placements.append({"id": row.id, "pose": row.pose, "scale": row.get("scale", 1.0), "index": index})
	var automatic: bool = doc.presentation.get("traffic", false)
	var restart: bool = traffic_seed != doc.traffic_seed or traffic_variation != doc.traffic_variation
	traffic_seed = doc.traffic_seed
	traffic_variation = doc.traffic_variation
	var roads := []
	if automatic or not doc.routes.is_empty():
		roads = [doc.get_instance_id(), doc.road_revision, doc.layout.pieces.size(), stops]
	# Only automatic path selection consumes the seed. A change to behaviour
	# alone restarts the cast on exactly the same resolved itineraries.
	var service := [automatic, hash(doc.routes), placements, doc.presentation.has("walkers"),
			traffic_seed if automatic else 0]
	if roads == _road_key and service == _service_key:
		return restart
	parked = placements
	# The suspended editor has already resolved this exact plan. Recompute
	# parking indices for playable roadside cars, but don't build a second
	# graph. Leave the keys empty so a later edit builds its own network.
	if _service_key.is_empty() and not resolved.is_empty():
		routes = resolved.duplicate(true)
		return true
	_service_key = service
	routes = []
	if doc.layout.pieces.is_empty() or roads.is_empty():
		_road_key = roads
		network = Network.new()
		return true
	if roads != _road_key:
		_road_key = roads
		network.build(doc.layout, doc.objects)
	network.prepare_routes(doc.routes)
	for row: Dictionary in doc.routes:
		var route := network.resolve(row)
		if route.ok:
			routes.append(route)
	if automatic:
		_background(doc.layout.pieces.size(), doc.presentation.has("walkers"))
	# Save the key with the resolved path. The textual scene may round its
	# coordinates, but must still produce the same participants on playback.
	for route in routes:
		route.variant_key = route_key(route)
	return true


static func route_key(route: Dictionary) -> int:
	# Use centimetres to tolerate pose roundoff on JSON reload. Names and
	# counts are editable without changing an existing participant's identity.
	var line := PackedVector3Array()
	for point: Vector3 in route.points:
		line.append((point * 100.0).round())
	return hash([route.mode, route.get("id", ""), route.loop, route.get("automatic", false), line])


func _background(size: int, has_walkers: bool) -> void:
	# Don't send extra one-way traffic through an authored service and
	# leave it parked at short dead ends, obstructing a scheduled line.
	var services_in_use := {}
	var car_lanes := {}
	for route in routes:
		if route.mode in ["car", "bus"]:
			for point: Vector3 in route.points:
				services_in_use[point] = true
				if route.mode == "car" and route.loop:
					car_lanes[point] = true
	# Give existing neighbourhood foot traffic priority over random walks.
	var walks := network.auto_routes("walk", clampi(size / 2, 1, 24), traffic_seed)
	for route in walks:
		_add(route, mini(2 if has_walkers else 6, ceili(route.length / 15.0)))
	var avoid: Array[AABB] = []
	var car := Actor.new()
	for row in parked:
		car.vehicle_size(row.id, row.scale)
		var extent := Vector3(car.half_width + 1.1, 2.0, car.half_length + 1.5)
		avoid.append(row.pose * AABB(-extent, extent * 2.0))
	var services := mini(4, network.stations("bus").size())
	var bus := network.circuits("bus", services, traffic_seed, avoid)
	if bus.size() < services:
		bus.append_array(network.auto_routes("bus", services - bus.size(), traffic_seed))
	for route in bus:
		_add(route, 1)
	var circuits := network.circuits("car", clampi(size / 3, 3, 12), traffic_seed, avoid)
	for route in circuits:
		if not _uses_service(route.points, car_lanes):
			_add(route, clampi(roundi(route.length / 175.0), 1, 3))
	# Even if one area closes a loop, leave some through traffic on open arms.
	var through := clampi(size / (2 if circuits.is_empty() else 4), 2, 20)
	for route in network.auto_routes("car", through, traffic_seed):
		# A traversal cut short at the search budget or a visited turn
		# does not make a safe place to stop and retire a vehicle.
		if route.open_start and route.open_end and not _uses_service(route.points, services_in_use):
			_add(route, 1)
	# Do not dispatch a second, opposing shuttle on a beam already
	# allocated to an authored service.
	var beams := {}
	for route in routes:
		if route.mode == "rail":
			beams[route.points[0]] = true
	for route in network.auto_routes("rail", 8, traffic_seed):
		var origin: Vector3 = route.points[0]
		var free := true
		for at: Vector3 in beams:
			if route.points.has(at):
				free = false
				break
		if free:
			_add(route, 1)
			beams[origin] = true


func _add(route: Dictionary, count: int) -> void:
	route.automatic = true
	route.count = count
	routes.append(route)


func _uses_service(points: PackedVector3Array, occupied: Dictionary) -> bool:
	for p in points:
		if occupied.has(p):
			return true
	return false
