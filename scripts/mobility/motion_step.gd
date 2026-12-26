extends RefCounted

## Prepare one tick while the current poses are rendered.
## The worker owns its actors and grid. Only immutable courses are shared.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Lamps := Actor.Course.Lamps
const Promenade := preload("res://tools/city_editor/preview_walkers.gd").Promenade
const NO_NEIGHBOURS := []
const CANCEL_INTERVAL := 16


## Both live and prepared steps query the same cells in the same order.
## The positions of earlier actors may change after the grid is built.
class Grid:
	const CELL := 30.0
	var cells: Dictionary[Vector2i, Array] = {}
	var near: Array[Actor] = []
	var readers: Dictionary[Vector2i, Array] = {}
	var queries: Array[Rect2i] = []

	# The live worker owns a fixed, numbered fleet. Keep the ordered
	# occupants of its cells and the candidates for each recorded query.
	var _keys: Array[Vector2i] = []
	var _present := PackedByteArray()
	var _candidates: Array[Array] = []

	func prepare_routes(count: int) -> void:
		queries.resize(count)
		_keys.resize(count)
		_present.resize(count)
		_candidates.resize(count)

	func _invalidate(key: Vector2i) -> void:
		for i: int in readers.get(key, NO_NEIGHBOURS):
			_candidates[i].clear()

	func refresh_routes(routes: Array[Actor]) -> void:
		for actor in routes:
			var i := actor.number
			var key := cell(actor.at)
			if _present[i]:
				if actor.active and _keys[i] == key:
					continue
				var old := _keys[i]
				cells[old].erase(actor)
				if cells[old].is_empty():
					cells.erase(old)
				_invalidate(old)
			elif not actor.active:
				continue
			_present[i] = int(actor.active)
			if actor.active:
				_keys[i] = key
				if cells.has(key):
					var row := cells[key]
					# Match a full rebuild in route order, even after a lane change.
					var slot := row.size()
					while slot > 0 and row[slot - 1].number > i:
						slot -= 1
					row.insert(slot, actor)
				else:
					cells[key] = [actor]
				_invalidate(key)

	static func cell(at: Vector3) -> Vector2i:
		return Vector2i(floori(at.x / CELL), floori(at.z / CELL))

	func insert(actor: Actor) -> void:
		var key := cell(actor.at)
		if cells.has(key):
			cells[key].append(actor)
		else:
			cells[key] = [actor]

	static func reach(actor: Actor, include_crossings := false) -> float:
		if actor.mode == "walk" and not include_crossings and actor.approach.is_empty() and actor.crossing.is_empty():
			return 7.0
		return 110.0 if actor.mode == "rail" else 29.0

	# Most routes read the same cells on consecutive ticks. Keep those
	# memberships, even for empty cells the player could enter. A worker
	# only checks for cancellation between complete actor queries.
	func set_query(index: int, area: Rect2i) -> void:
		var old := queries[index]
		if old == area:
			return
		for x in range(old.position.x, old.end.x):
			for z in range(old.position.y, old.end.y):
				var key := Vector2i(x, z)
				var members := readers[key]
				members.erase(index)
				if members.is_empty():
					readers.erase(key)
		queries[index] = area
		_candidates[index].clear()
		for x in range(area.position.x, area.end.x):
			for z in range(area.position.y, area.end.y):
				var key := Vector2i(x, z)
				if readers.has(key):
					readers[key].append(index)
				else:
					readers[key] = [index]

	func nearby(actor: Actor, record := false) -> void:
		near.clear()
		var radius := reach(actor)
		var center := actor.at
		var low := cell(center - Vector3.ONE * radius)
		var high := cell(center + Vector3.ONE * radius)
		var radius_sq := radius * radius
		if record:
			var i := actor.number
			var area := Rect2i(low, high - low + Vector2i.ONE)
			if area != queries[i]:
				set_query(i, area)
			var members := _candidates[i]
			if members.is_empty():
				for x in range(low.x, high.x + 1):
					for z in range(low.y, high.y + 1):
						var key := Vector2i(x, z)
						if cells.has(key):
							members.append_array(cells[key])
			# Only membership is cached. Earlier participants can move
			# inside the same cell before this route is evaluated.
			for other: Actor in members:
				if other != actor and other.at.distance_squared_to(center) <= radius_sq:
					near.append(other)
			return
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				var key := Vector2i(x, z)
				if not cells.has(key):
					continue
				for other: Actor in cells[key]:
					if other != actor and other.at.distance_squared_to(center) <= radius_sq:
						near.append(other)


var _grid := Grid.new()
var _routes: Array[Actor] = []
var _parked: Array[Actor] = []
var _walkers: Array[Actor] = []
var _steps := PackedFloat64Array()
var _crowd_id := 0
var _walk_frame := 0
var _walk_time := 0.0
var _delta := 0.0
var _clock := 0
var _task := -1
var _cancel := Semaphore.new()
var _synced := false
var _complete := false
var _live := false
var _replay := PackedByteArray()
var _origins := PackedVector3Array()
var _route_ids := PackedInt64Array()
var _walker_ids := PackedInt64Array()
var _trains: Array[Actor] = []


## Copy the route configuration once, without the model, physical contacts
## or rendering flags. Rebuilding the document retires this whole batch.
static func _clone(a: Actor) -> Actor:
	var b := Actor.new()
	b.mode = a.mode
	b.id = a.id
	b.path = a.path
	b.half_width = a.half_width
	b.half_length = a.half_length
	b.height = a.height
	b.number = a.number
	b.first = a.first
	b.last = a.last
	b.cruise = a.cruise
	b._power = a._power
	b._brake = a._brake
	b._separation = a._separation
	b._headway = a._headway
	b._variation = a._variation
	b._bias = a._bias
	b._phase = a._phase
	b._frequency = a._frequency
	b._wander_seed = a._wander_seed
	b._casual_walk = a._casual_walk
	b._span = a._span
	a.copy_motion_to(b)
	return b


func _init(routes: Array[Actor], parked: Array[Actor], live := false) -> void:
	_live = live
	if live:
		_grid.prepare_routes(routes.size())
	_replay.resize(routes.size())
	_origins.resize(routes.size())
	for actor in routes:
		_routes.append(_clone(actor))
		_route_ids.append(actor.get_instance_id())
		if live and actor.mode == "rail":
			_trains.append(_clone(actor))
	if not live:
		for actor in parked:
			_parked.append(_clone(actor))
	_synced = true


func invalidate() -> void:
	# A live fallback owns this tick. Signal its superseded job only once.
	if _synced and _task != -1:
		_cancel.post()
	_synced = false


func close() -> void:
	invalidate()
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		# A worker past its last checkpoint may not have taken the signal.
		# Drain it only after joining, before reusing the private buffers.
		_cancel.try_wait()
	_complete = false


func schedule(routes: Array[Actor], crowd: Promenade, delta: float, msec: int, frame := -1) -> void:
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		close()
	if routes.size() != _routes.size():
		return
	for i in routes.size():
		var actor := routes[i]
		# The editor publishes its whole step. A game can still admit and
		# retire individual actors in the live contact pass.
		if actor.get_instance_id() != _route_ids[i] or (not _live and (not actor.active or actor.physical \
				or (actor.finished and actor.mode != "walk" and actor.dwell <= 0.0))):
			invalidate()
			return
		if not _synced or _replay[i] or actor.physical or actor.active != _routes[i].active:
			actor.copy_motion_to(_routes[i])
		_routes[i].physical = actor.physical
		_origins[i] = actor.at
	for train in _trains:
		routes[train.number].copy_motion_to(train)
	var id := crowd.get_instance_id() if crowd else 0
	if id != _crowd_id or (crowd and crowd.walkers.size() != _walkers.size()):
		_crowd_id = id
		_walkers.clear()
		_walker_ids.clear()
		if crowd:
			for actor in crowd.walkers:
				_walkers.append(_clone(actor))
				_walker_ids.append(actor.get_instance_id())
	_steps.clear()
	if crowd:
		_walk_time = crowd._time
		_walk_frame = (frame if _live else crowd._frame) + 1
		var step := _walk_frame % 2 == 0
		if step:
			_steps.resize(_walkers.size())
		# Local walkers move on the main thread. Copy a pose only when it
		# returns to the background, or a previous prediction was lost.
		if step or not _synced:
			for i in _walkers.size():
				var actor := crowd.walkers[i]
				var copy := _walkers[i]
				var local := _live and actor.physical
				if not local and (not _synced or actor.physical or copy.physical):
					actor.copy_motion_to(copy)
				copy.physical = actor.physical
				if step:
					_steps[i] = 0.0 if actor.physical else 2.0 * delta * crowd.pace_at(actor, _walk_time + delta)
	_delta = delta
	_clock = msec
	_complete = false
	_synced = true
	_task = WorkerThreadPool.add_task(_run)


## The only worker entry point. No scene nodes, physics queries, current
## clock reads or mutations of the published actors are allowed here.
func _run() -> void:
	if _cancel.try_wait():
		return
	_replay.fill(0)
	if _live:
		_grid.refresh_routes(_routes)
	else:
		_grid.cells.clear()
		for obstacle in _parked:
			_grid.insert(obstacle)
		for actor in _routes:
			if actor.active:
				_grid.insert(actor)
	for actor in _routes:
		if actor.number % CANCEL_INTERVAL == 0 and _cancel.try_wait():
			return
		if actor.physical or not actor.active:
			# Their cells and all readers will be simulated live.
			if _live:
				_grid.set_query(actor.number, Rect2i())
			continue
		_grid.nearby(actor, _live)
		actor.advance(_delta, _clock, _grid.near)
	for i in _steps.size():
		if i % CANCEL_INTERVAL == 0 and _cancel.try_wait():
			return
		if _steps[i] > 0.0:
			_walkers[i].advance(_steps[i], 0, NO_NEIGHBOURS)
	_complete = true


func accept(routes: Array[Actor], crowd: Promenade, delta: float, msec: int, frame := -1) -> bool:
	# Never wait for a late result on a catch-up tick. The caller advances
	# synchronously and the next submission resynchronises the private copy.
	if _task == -1 or not _synced or not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if not _complete or delta != _delta or _crowd_id != (crowd.get_instance_id() if crowd else 0):
		return false
	if crowd:
		if (frame if _live else crowd._frame) + 1 != _walk_frame or crowd._time != _walk_time \
				or crowd.walkers.size() != _walkers.size():
			return false
		for i in _walkers.size():
			var actor := crowd.walkers[i]
			if actor.get_instance_id() != _walker_ids[i]:
				_crowd_id = -1
				return false
			# A walker can enter and leave contact range between two
			# background steps. Remember the intervening live step.
			if _live and actor.physical:
				_walkers[i].physical = true
	if Lamps.allows(0, _clock) != Lamps.allows(0, msec) or Lamps.allows(1, _clock) != Lamps.allows(1, msec):
		return false
	# Taking control of a train, for example, removes a live actor.
	if routes.size() != _routes.size():
		return false
	for i in routes.size():
		var actor := routes[i]
		if actor.active != _routes[i].active or (actor.physical and not _live) \
				or actor.get_instance_id() != _route_ids[i] or actor.at != _origins[i]:
			return false
	for train in _trains:
		var actor := routes[train.number]
		if actor.along != train.along or actor.direction != train.direction or actor.speed != train.speed \
				or actor.finished != train.finished or actor.dwell != train.dwell:
			return false
	return true


func publish(routes: Array[Actor], crowd: Promenade, delta: float, msec: int) -> bool:
	if not accept(routes, crowd, delta, msec):
		return false
	for i in _routes.size():
		_routes[i].copy_motion_to(routes[i])
	if not _steps.is_empty():
		for i in _walkers.size():
			_walkers[i].copy_motion_to(crowd.walkers[i])
		crowd.prepared_frame = _walk_frame
	return true


## Parked and occupied vehicles, a loan car, the observer and local
## strollers are inserted before any route. None move during the route pass.
func check_obstacles(grid: Grid, routes: Array[Actor]) -> void:
	for key in grid.cells:
		if not _grid.readers.has(key):
			continue
		for i: int in _grid.readers[key]:
			var actor := routes[i]
			var radius := Grid.reach(actor)
			for obstacle: Actor in grid.cells[key]:
				if actor.at.distance_squared_to(obstacle.at) <= radius * radius:
					_replay[i] = 1
					break


## Earlier readers see the pre-step position. Entering or leaving contact
## range can also change the actor's status or remove its deflection.
func check_contacts(routes: Array[Actor]) -> void:
	for i in routes.size():
		var actor := routes[i]
		var copy := _routes[i]
		if actor.physical or copy.physical:
			_replay[i] = 1
			if actor.physical != copy.physical or actor.at != _origins[i]:
				_mark_readers(routes, actor, actor.at, _origins[i], 0, i)
		if not actor.active or (actor.finished and actor.mode != "walk" and actor.dwell <= 0.0):
			# The live camera decides whether the route enters or retires.
			# Only an actual change affects subsequent readers of the cell.
			_replay[i] = 1


func publish_route(actor: Actor) -> bool:
	var index := actor.number
	if _replay[index]:
		return false
	_routes[index].copy_motion_to(actor)
	return true


## The grid keeps the pre-step cell, but later readers see the new
## position. A neighbour can enter or leave their radius on this step.
func mark_after(routes: Array[Actor], actor: Actor, indexed_at: Vector3) -> void:
	var i := actor.number
	var copy := _routes[i]
	# A fresh stop decision can leave the car exactly where predicted.
	# Readers also see its heading, speed and sampled merge trajectory.
	if actor.speed == 0.0 and copy.speed == 0.0 and actor.mode in Actor.ROAD_VEHICLES \
			and actor.active and copy.active and not actor.physical and not copy.physical \
			and indexed_at == _origins[i] and actor.at == indexed_at and actor.at == copy.at \
			and actor.forward == copy.forward and actor.direction == copy.direction \
			and actor.along == copy.along and actor.metres == copy.metres and actor._forecast == copy._forecast:
		return
	_mark_readers(routes, actor, indexed_at, copy.at, i + 1, routes.size())


func _mark_readers(routes: Array[Actor], actor: Actor, indexed_at: Vector3, expected: Vector3,
		begin: int, end: int) -> void:
	var old := Grid.cell(_origins[actor.number])
	var current := Grid.cell(indexed_at)
	_mark_nearby(routes, old, expected, actor.at, begin, end)
	if current != old:
		_mark_nearby(routes, current, expected, actor.at, begin, end)


func _mark_nearby(routes: Array[Actor], key: Vector2i, expected: Vector3, actual: Vector3,
		begin: int, end: int) -> void:
	if not _grid.readers.has(key):
		return
	for i: int in _grid.readers[key]:
		if i < begin or i >= end or _replay[i]:
			continue
		var other := routes[i]
		var radius := Grid.reach(other)
		if other.at.distance_squared_to(expected) <= radius * radius \
				or other.at.distance_squared_to(actual) <= radius * radius:
			_replay[i] = 1


## The current contact test already excluded nearby walkers. A
## pedestrian just leaving the local group still needs a fresh step.
func publish_walker(actor: Actor) -> bool:
	var copy := _walkers[actor.number]
	if copy.physical:
		return false
	copy.copy_motion_to(actor)
	return true
