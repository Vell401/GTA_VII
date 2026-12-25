extends RefCounted

## One directed network, in world metres. Only link ends can meet. Samples
## inside a turn, a crossing or a change of lane have no implicit neighbours.
const Section := preload("res://scripts/mobility/route_sections.gd")
const CELL := 12.0
const HEIGHT_TOLERANCE := 1.5
const SNAP_RADIUS := 10.0
const MAST_RANGE := 5.5
const MAST_CLEARANCE := Section.WALK_RADIUS + .20

var mode: String
var lines: Array[PackedVector3Array] = []
var stations := PackedVector3Array()
var _star := AStar3D.new()
# Editor previews and the playable minimap can share this graph. Even a
# read-only path search mutates AStar's internal search state. Serialize
# queries per graph, including temporary parking exclusions in circuits().
var _query_lock := Mutex.new()
var _point_count := 0
var _grid := {}
var _last_cell: Vector2i
var _last_bucket: Array
var _lane_changes := PackedByteArray()
var _ports: Array[int] = []
var _stops := {}
var _signals := {}
var _crossings := {}
var _crossing_count := 0
var _incoming: Array[PackedInt32Array] = []
var _outgoing: Array[PackedInt32Array] = []
# Vehicle lanes have one neighbour in each direction between junctions.
# Allocate full lists only at branches, retaining insertion order and repeated edges.
var _vehicle_lanes := false
var _prev := PackedInt32Array()
var _next := PackedInt32Array()
var _incoming_many: Dictionary[int, PackedInt32Array] = {}
var _outgoing_many: Dictionary[int, PackedInt32Array] = {}
var _secondary := {}
var _margins := PackedFloat32Array()
var _masts := {}


func _init(kind: String, sections: Array[Dictionary], joints: Dictionary, posts: PackedVector3Array,
		fixtures: Array[Dictionary] = []) -> void:
	mode = kind
	for light in fixtures:
		if light.kind == "tunnel":
			continue
		var low := _cell(light.base - Vector3.ONE * MAST_RANGE)
		var high := _cell(light.base + Vector3.ONE * MAST_RANGE)
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				_masts.get_or_add(Vector2i(x, z), []).append(light)
	var mask: int = Section.MASK[kind]
	# Joined terminals may share an id, so the sample count is an upper bound.
	var capacity := 0
	for section in sections:
		for track: Dictionary in section.tracks:
			if track.mask & mask:
				capacity += track.points.size()
	if capacity > _star.get_point_capacity():
		_star.reserve_space(capacity)
	_margins.resize(capacity)
	_margins.fill(INF)
	_lane_changes.resize(capacity)
	_vehicle_lanes = kind == "car" or kind == "bus"
	if _vehicle_lanes:
		_prev.resize(capacity)
		_next.resize(capacity)
		_prev.fill(-1)
		_next.fill(-1)
	else:
		_outgoing.resize(capacity)
		_incoming.resize(capacity)
	var sockets := {}
	for index in sections.size():
		var ends := {}
		var pose: Transform3D = sections[index].pose
		for track: Dictionary in sections[index].tracks:
			if track.mask & mask:
				_add_track(track, pose, index, ends, joints, sockets)
	_masts.clear()
	if kind == "bus":
		for post in posts:
			var nearby := snap(post, 5.0, false)
			if not nearby.is_empty():
				_add_stop(nearby.id)


func _add_stop(id: int) -> void:
	if not _stops.has(id):
		_stops[id] = true
		stations.append(_star.get_point_position(id))


func _pass_mast(world: PackedVector3Array, i: int, room: float) -> float:
	# Work in the pole's frame, independent of travel direction and section
	# orientation. Include neighbouring pieces but ignore other decks.
	var p := world[i]
	for light: Dictionary in _masts.get(_cell(p), []):
		var delta: Vector3 = light.base - p
		if absf(delta.y) > .70 or delta.length_squared() >= MAST_RANGE * MAST_RANGE:
			continue
		var normal: Vector3 = light.outward
		var gap := delta.dot(normal)
		if gap < -.25 or gap > 2.0:
			continue
		var influence := 1.0 - smoothstep(1.85, MAST_RANGE, delta.length())
		var stand := gap
		if light.kind not in ["path", "park"]:
			# Pass on the kerb side of a street light. A park light already
			# stands outside the walking line and only needs the width cap.
			var target := 1.25 if light.width > 9.1 else .91
			if light.scale < 1:
				target = .47
			stand = maxf(gap, target)
			world[i] -= normal * ((stand - gap) * influence)
		room = lerpf(room, clampf(stand - MAST_CLEARANCE, 0.0, room), influence)
	return room


func _add_track(track: Dictionary, pose: Transform3D, piece: int, ends: Dictionary,
		joints: Dictionary, sockets: Dictionary) -> void:
	var points: PackedVector3Array = track.points
	var world := pose * points
	var rooms: PackedFloat32Array = track.get("margins", PackedFloat32Array())
	var zebra: bool = track.get("crossing", false)
	if zebra:
		_crossing_count += 1
	var walking := mode == "walk"
	var for_bus := mode == "bus"
	var changing: bool = track.change
	var phase: int = track.phase
	var secondary: bool = track.secondary
	var first_slot: int = track.first
	var last_slot: int = track.last
	var start_stop: bool = track.start_stop
	var end_stop: bool = track.end_stop
	var margin: float = track.margin
	var previous := -1
	for i in points.size():
		var terminal := i == 0 or i == points.size() - 1
		var slot: int = first_slot if i == 0 else last_slot
		var room: float = margin if rooms.is_empty() else rooms[i]
		if walking:
			if terminal:
				room = track.get("start_margin" if i == 0 else "end_margin", room)
			if not zebra and (not terminal or slot >= 0):
				room = _pass_mast(world, i, room)
				if track.has("alley"):
					world[i].y = pose.origin.y + Section.alley_height(pose.inverse() * world[i])
		elif for_bus:
			room *= .35
		var id: int
		if terminal:
			var key := Vector3i((points[i] * 1000).round())
			if not ends.has(key):
				var port := Vector2i(piece, slot)
				if slot != -1 and joints.has(port):
					ends[key] = _join(world[i], sockets, joints[port])
				else:
					ends[key] = _add_node(world[i], false)
				if slot != -1 and not secondary:
					_ports.append(ends[key])
			id = ends[key]
			world[i] = _star.get_point_position(id)
		else:
			id = _add_node(world[i], changing)
		# A joint uses the tighter of the two sections in either direction.
		# A lane-change shortcut should not pinch every through lane.
		if not terminal:
			_margins[id] = room
		elif not changing:
			_margins[id] = minf(_margins[id], room)
		if previous != -1 and id != previous:
			_star.connect_points(previous, id, walking)
			if _vehicle_lanes:
				if _next[previous] == -1:
					_next[previous] = id
				else:
					_branch(_outgoing_many, previous, _next[previous], id)
				if _prev[id] == -1:
					_prev[id] = previous
				else:
					_branch(_incoming_many, id, _prev[id], previous)
			else:
				_outgoing[previous].append(id)
				_incoming[id].append(previous)
			if walking:
				_outgoing[id].append(previous)
				_incoming[previous].append(id)
				if zebra:
					_crossings[Vector2i(previous, id)] = _crossing_count
					_crossings[Vector2i(id, previous)] = _crossing_count
			if phase >= 0:
				if i == 1:
					_signals[Vector2i(previous, id)] = phase
				if walking and i == points.size() - 1:
					_signals[Vector2i(id, previous)] = phase
			if secondary and (i == 1 or i == points.size() - 1):
				_secondary[Vector2i(previous, id)] = 2 if changing else 1
		if (i == 0 and start_stop) or (i == points.size() - 1 and end_stop):
			_add_stop(id)
		previous = id
	if not changing:
		lines.append(world)


static func _branch(groups: Dictionary[int, PackedInt32Array], id: int, first: int, other: int) -> void:
	if not groups.has(id):
		groups[id] = PackedInt32Array([first])
	groups[id].append(other)


func _out_edges(id: int) -> PackedInt32Array:
	if not _vehicle_lanes:
		return _outgoing[id]
	if _outgoing_many.has(id):
		return _outgoing_many[id]
	return PackedInt32Array([_next[id]]) if _next[id] != -1 else PackedInt32Array()


func _in_edges(id: int) -> PackedInt32Array:
	if not _vehicle_lanes:
		return _incoming[id]
	if _incoming_many.has(id):
		return _incoming_many[id]
	return PackedInt32Array([_prev[id]]) if _prev[id] != -1 else PackedInt32Array()


func _join(point: Vector3, sockets: Dictionary, key: Vector2i) -> int:
	# Layout has already paired the sockets. Match the same lateral position
	# within that one joint (the tolerance includes small angular errors).
	if not sockets.has(key):
		sockets[key] = []
	for id: int in sockets[key]:
		if point.distance_squared_to(_star.get_point_position(id)) < .01:
			return id
	var id := _add_node(point, false)
	sockets[key].append(id)
	return id


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func _add_node(point: Vector3, changing_lane: bool) -> int:
	var id := _point_count
	_point_count += 1
	_star.add_point(id, point, 1.22 if changing_lane else 1.0)
	if changing_lane:
		_lane_changes[id] = 1
	var cell := _cell(point)
	if cell != _last_cell or id == 0:
		_last_cell = cell
		_last_bucket = _grid.get_or_add(cell, [])
	_last_bucket.append(id)
	return id


func snap(point: Vector3, radius: float, flat: bool, heading := Vector3.ZERO) -> Dictionary:
	_query_lock.lock()
	var result := _snap(point, radius, flat, heading)
	_query_lock.unlock()
	return result


func _snap(point: Vector3, radius: float, flat: bool, heading: Vector3) -> Dictionary:
	var id := -1
	var best := INF
	var distance := 0.0
	var low := _cell(point - Vector3.ONE * radius)
	var high := _cell(point + Vector3.ONE * radius)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			for candidate: int in _grid.get(Vector2i(x, z), []):
				if _lane_changes[candidate] != 0:
					continue
				var pos := _star.get_point_position(candidate)
				var delta := pos - point
				if flat:
					delta.y = 0.0
				elif absf(delta.y) > HEIGHT_TOLERANCE:
					continue
				var d := delta.length_squared()
				if d > radius * radius:
					continue
				# Rank by distance to the incident pavement, then to the
				# sample itself. Otherwise a denser turn can steal a point
				# lying exactly on the adjacent straight lane.
				var incoming := _in_edges(candidate)
				var outgoing := _out_edges(candidate)
				var cost := d
				if d > .000001:
					for adjacent: PackedInt32Array in [incoming, outgoing]:
						for other in adjacent:
							var relative := _star.get_point_position(other) - point
							if flat:
								relative.y = 0.0
							var nearest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, delta, relative)
							cost = minf(cost, nearest.length_squared())
					cost += d * .001
				# A compact [x,z] anchor on the centreline is ambiguous.
				# Break near ties in favour of the requested direction.
				if heading != Vector3.ZERO and mode != "walk":
					var direction := Vector3.ZERO
					if not outgoing.is_empty():
						direction = _star.get_point_position(outgoing[0]) - pos
					elif not incoming.is_empty():
						direction = pos - _star.get_point_position(incoming[0])
					cost -= .5 * heading.dot(direction.normalized())
				if cost < best:
					id = candidate
					best = cost
					distance = d
	if id < 0:
		return {}
	var at := _star.get_point_position(id)
	return {"point": at, "at": [at.x, at.y, at.z], "distance": sqrt(distance),
			"id": id, "stop": _stops.has(id)}


static func failure(kind: String, reason: String, index := -1) -> Dictionary:
	return {"ok": false, "mode": kind, "error": reason, "error_index": index, "points": PackedVector3Array(),
			"length": 0.0, "stops": PackedFloat32Array(), "signals": [], "loop": false}


static func _position(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2]) if at.size() == 3 else Vector3(at[0], 0, at[1])


func resolve(row: Dictionary) -> Dictionary:
	_query_lock.lock()
	var result := _resolve(row)
	_query_lock.unlock()
	return result


func _resolve(row: Dictionary) -> Dictionary:
	var path := PackedInt64Array()
	var anchors: Array = row.points
	var requested := {}
	var loop: bool = row.get("loop", false)
	for i in range(anchors.size() + int(loop)):
		var target: int
		if i == anchors.size():
			target = path[0]
		else:
			var pos := _position(anchors[i])
			var flat: bool = anchors[i].size() == 2
			var heading := Vector3.ZERO
			if flat:
				heading = _position(anchors[min(i + 1, anchors.size() - 1)]) - _position(anchors[maxi(i - 1, 0)])
				heading.y = 0.0
				heading = heading.normalized()
			var hit := _snap(pos, SNAP_RADIUS if flat else 2.25, flat, heading)
			if hit.is_empty():
				return failure(mode, "Точка %d вне сети. Проверь секцию и высоту." % (i + 1), i)
			target = hit.id
		if i == 0:
			path.append(target)
		elif path[-1] != target:
			var leg := _star.get_id_path(path[-1], target)
			if leg.is_empty():
				return failure(mode, "Нет пути от точки %d к точке %d. Проверь стыки и направление." % [i, i % anchors.size() + 1], i % anchors.size())
			path.append_array(leg.slice(1))
		if mode in ["bus", "rail"]:
			requested[path.size() - 1] = true
	if path.size() < 2:
		return failure(mode, "Разнеси точки маршрута.")
	var result := _result(path, loop, requested)
	for field in ["count", "id", "name"]:
		if row.has(field):
			result[field] = row[field]
	return result


func _result(path: PackedInt64Array, loop: bool, requested := {}) -> Dictionary:
	var points := PackedVector3Array()
	var margins := PackedFloat32Array()
	var stops := PackedFloat32Array()
	var signals: Array[Dictionary] = []
	var reverse_signals: Array[Dictionary] = []
	var crossings: Array[Dictionary] = []
	var crossing: Variant
	var length := 0.0
	for i in path.size():
		var point := _star.get_point_position(path[i])
		if i > 0:
			var edge := Vector2i(path[i - 1], path[i])
			if _signals.has(edge):
				signals.append({"distance": length, "phase": _signals[edge]})
			if mode == "walk":
				var key: Variant = _crossings.get(edge)
				if key != null and key != crossing:
					crossings.append({"first": length})
				crossing = key
			length += points[-1].distance_to(point)
			# The far kerb is the stop line on the way back. Its position along
			# this itinerary is independent of the width of the carriageway.
			if mode == "walk":
				if crossing != null:
					crossings[-1].last = length
				var back := Vector2i(edge.y, edge.x)
				if _signals.has(back):
					reverse_signals.append({"distance": length, "phase": _signals[back]})
		points.append(point)
		margins.append(_margins[path[i]])
		if _stops.has(path[i]) or requested.has(i):
			stops.append(length)
	return {"ok": true, "error": "", "mode": mode, "points": points, "length": length,
			"stops": stops, "signals": signals, "reverse_signals": reverse_signals, "loop": loop,
			"crossings": crossings, "margins": margins,
			"open_start": _in_edges(path[0]).is_empty(), "open_end": _out_edges(path[-1]).is_empty(),
			"start_buffer": mode == "rail" and _stops.has(path[0]),
			"end_buffer": mode == "rail" and _stops.has(path[-1])}


func _extend(seed_id: int, rng: RandomNumberGenerator, reverse: bool, seen: Dictionary) -> PackedInt64Array:
	var path := PackedInt64Array()
	var id := seed_id
	# Walk existing edges in sequence, excluding backtracking at a sidewalk
	# sample and preferring through lanes. Limit the cost on very long plans.
	var budget := 500.0 if mode == "walk" else 1400.0
	while budget > 0:
		var candidates := _in_edges(id) if reverse else _out_edges(id)
		var next := -1
		var options := 0
		var priority := 3
		for other in candidates:
			if seen.has(other):
				continue
			var edge := Vector2i(other, id) if reverse else Vector2i(id, other)
			var cost: int = _secondary.get(edge, 0)
			if cost > priority:
				continue
			if cost < priority:
				priority = cost
				options = 0
			options += 1
			if options == 1 or rng.randi_range(1, options) == 1:
				next = other
		if next < 0:
			break
		budget -= _star.get_point_position(id).distance_to(_star.get_point_position(next))
		id = next
		seen[id] = true
		path.append(id)
	return path


func auto_routes(count: int, seed_value: int) -> Array[Dictionary]:
	_query_lock.lock()
	var result := _auto_routes(count, seed_value)
	_query_lock.unlock()
	return result


func _auto_routes(count: int, seed_value: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _star.get_point_count() < 2:
		return result
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var origins: Array = _stops.keys() if not _stops.is_empty() else _ports
	for i in count:
		var origin: int = origins[rng.randi_range(0, origins.size() - 1)] if not origins.is_empty() else rng.randi_range(0, _star.get_point_count() - 1)
		var seen := {origin: true}
		var path := _extend(origin, rng, true, seen)
		path.reverse()
		path.append(origin)
		path.append_array(_extend(origin, rng, false, seen))
		if path.size() < 2:
			continue
		var loop := path.size() > 3 and _out_edges(path[-1]).has(path[0])
		if loop:
			path.append(path[0])
		result.append(_result(path, loop))
	return result


## Find repeatable services, including a return via a turnaround or an
## interchange. An open socket alone cannot authorise driving into the map.
func circuits(count: int, seed_value: int, parked: Array[AABB]) -> Array[Dictionary]:
	_query_lock.lock()
	var result := _circuits(count, seed_value, parked)
	_query_lock.unlock()
	return result


func _circuits(count: int, seed_value: int, parked: Array[AABB]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var origins: Array = _stops.keys() if mode == "bus" else _ports.duplicate()
	if origins.is_empty():
		return result
	var blocked := PackedInt64Array()
	for box in parked:
		var low := _cell(box.position)
		var high := _cell(box.end)
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				for id: int in _grid.get(Vector2i(x, z), []):
					if box.has_point(_star.get_point_position(id)) and not _star.is_point_disabled(id):
						_star.set_point_disabled(id)
						blocked.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Force one directed edge, then ask for the shortest legal way home.
	# Bound the failed searches too, especially for long one-way corridors.
	for i in mini(origins.size(), 3 * count + 6):
		var index := rng.randi_range(i, origins.size() - 1)
		var start: int = origins[index]
		origins[index] = origins[i]
		if _star.is_point_disabled(start):
			continue
		for next in _out_edges(start):
			if _star.is_point_disabled(next) or _secondary.get(Vector2i(start, next)) == 2:
				continue
			var path := _star.get_id_path(next, start)
			if path.size() < 3:
				continue
			path.insert(0, start)
			result.append(_result(path, true))
			break
		if result.size() == count:
			break
	# Authoring and snapping still see the complete drivable network.
	for id in blocked:
		_star.set_point_disabled(id, false)
	return result
