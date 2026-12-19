extends RefCounted

## The editor can prepare one tick while the current poses are rendered.
## The worker owns its actors and grid. Only immutable courses are shared.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Lamps := Actor.Course.Lamps
const Promenade := preload("res://tools/city_editor/preview_walkers.gd").Promenade
const NO_NEIGHBOURS := []


## Both live and prepared steps query the same cells in the same order.
## The positions of earlier actors may change after the grid is built.
class Grid:
	const CELL := 30.0
	var cells: Dictionary[Vector2i, Array] = {}
	var near: Array[Actor] = []

	static func cell(at: Vector3) -> Vector2i:
		return Vector2i(floori(at.x / CELL), floori(at.z / CELL))

	func insert(actor: Actor) -> void:
		var key := cell(actor.at)
		if cells.has(key):
			cells[key].append(actor)
		else:
			cells[key] = [actor]

	func nearby(actor: Actor) -> void:
		near.clear()
		var radius := 110.0 if actor.mode == "rail" else 29.0
		if actor.mode == "walk" and actor.approach.is_empty() and actor.crossing.is_empty():
			radius = 7.0
		var center := actor.at
		var low := cell(center - Vector3.ONE * radius)
		var high := cell(center + Vector3.ONE * radius)
		var radius_sq := radius * radius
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
var _delta := 0.0
var _clock := 0
var _task := -1
var _synced := false
var _complete := false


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
	_transfer(a, b)
	return b


## Publish into the original objects: headlight mounts, trains and the
## editor can hold references to an actor for the life of the route.
static func _transfer(a: Actor, b: Actor) -> void:
	b.active = a.active
	b.at = a.at
	b.forward = a.forward
	b.along = a.along
	b.metres = a.metres
	b.direction = a.direction
	b.speed = a.speed
	b.dwell = a.dwell
	b.braking = a.braking
	b.finished = a.finished
	b._lane = a._lane
	b._axis = a._axis
	b._blocked_time = a._blocked_time
	if a.mode == "walk":
		b._shoulders = a._shoulders
		b._waiting = a._waiting
		b._last_turn = a._last_turn
		b._kerb = a._kerb
		b._zebra = a._zebra
		b.crossing = a.crossing
		b.approach = a.approach
		b._wander_interval = a._wander_interval
		b._wander_from = a._wander_from
		b._wander_to = a._wander_to
	else:
		# A catch-up tick may run the live solver while a missed preview
		# is still finishing. Its mutable merge cache must never alias.
		if not a._forecast.is_empty():
			b._forecast = a._forecast.duplicate()
		elif not b._forecast.is_empty():
			b._forecast.clear()


func _init(routes: Array[Actor], parked: Array[Actor]) -> void:
	for actor in routes:
		_routes.append(_clone(actor))
	for actor in parked:
		_parked.append(_clone(actor))
	_synced = true


func invalidate() -> void:
	_synced = false


func close() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	invalidate()


func schedule(routes: Array[Actor], crowd: Promenade, delta: float, msec: int) -> void:
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		close()
	for i in routes.size():
		var actor := routes[i]
		# Admission and retirement need the live camera frustum.
		if not actor.active or actor.physical or (actor.finished and actor.mode != "walk"):
			invalidate()
			return
		if not _synced:
			_transfer(actor, _routes[i])
	var id := crowd.get_instance_id() if crowd else 0
	if id != _crowd_id:
		_crowd_id = id
		_walkers.clear()
		if crowd:
			for actor in crowd.walkers:
				_walkers.append(_clone(actor))
	elif crowd and not _synced:
		for i in _walkers.size():
			_transfer(crowd.walkers[i], _walkers[i])
	_walk_frame = crowd._frame + 1 if crowd else 0
	_steps.clear()
	if crowd and _walk_frame % 2 == 0:
		_steps.resize(_walkers.size())
		for i in _walkers.size():
			_steps[i] = 2.0 * delta * crowd.pace_at(crowd.walkers[i], crowd._time + delta)
	_delta = delta
	_clock = msec
	_complete = false
	_synced = true
	_task = WorkerThreadPool.add_task(_run)


## The only worker entry point. No scene nodes, physics queries, current
## clock reads or mutations of the published actors are allowed here.
func _run() -> void:
	_grid.cells.clear()
	for obstacle in _parked:
		_grid.insert(obstacle)
	for actor in _routes:
		_grid.insert(actor)
	for actor in _routes:
		_grid.nearby(actor)
		actor.advance(_delta, _clock, _grid.near)
	for i in _steps.size():
		if _steps[i] > 0.0:
			_walkers[i].advance(_steps[i], 0, NO_NEIGHBOURS)
	_complete = true


func publish(routes: Array[Actor], crowd: Promenade, delta: float, msec: int) -> bool:
	# Never wait for a late result on a catch-up tick. The caller advances
	# synchronously and the next submission resynchronises the private copy.
	if _task == -1 or not _synced or not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if not _complete or delta != _delta or _crowd_id != (crowd.get_instance_id() if crowd else 0):
		return false
	if crowd and crowd._frame + 1 != _walk_frame:
		return false
	if Lamps.allows(0, _clock) != Lamps.allows(0, msec) or Lamps.allows(1, _clock) != Lamps.allows(1, msec):
		return false
	# Taking control of a train, for example, removes a live actor.
	for actor in routes:
		if not actor.active or actor.physical:
			return false
	for i in _routes.size():
		_transfer(_routes[i], routes[i])
	if not _steps.is_empty():
		for i in _walkers.size():
			_transfer(_walkers[i], crowd.walkers[i])
		crowd.prepared_frame = _walk_frame
	return true
