extends RefCounted

## Independent groups for a physics tick without a usable prediction.
## Only plain route data enters a worker. Main-thread contact work can
## overlap independent groups. Admissions and the final contact solver
## always see a fully joined grid.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Grid := preload("res://scripts/mobility/motion_step.gd").Grid
const MIN_ROUTES := 192
const WORKERS := 4
const BATCHES := WORKERS * 4
const REFINE_AT := 128
const MARGIN := 4.0
const REFIT := MARGIN - .1


class Batch:
	var routes: Array[Actor] = []
	var grid := Grid.new()

	func advance(delta: float, msec: int, steps: PackedFloat64Array) -> void:
		for actor in routes:
			grid.nearby(actor)
			actor.advance(delta if steps.is_empty() else steps[actor.number], msec, grid.near)


## Original route order for all participants that need the main thread.
## Valid only if run() returns true.
var main_routes := PackedInt32Array()
var _owners: Array[Actor] = []
var _origins := PackedVector3Array()
var _roots := PackedInt32Array()
var _part := PackedInt32Array()
var _slots := PackedInt32Array()
var _local := PackedByteArray()
var _batches: Array[Batch] = []
var _task := -1


func _init() -> void:
	for i in BATCHES:
		_batches.append(Batch.new())


func _root(i: int) -> int:
	while _roots[i] != i:
		_roots[i] = _roots[_roots[i]]
		i = _roots[i]
	return i


func _join(a: int, b: int) -> void:
	_roots[_root(a)] = _root(b)


func _valid(routes: Array[Actor]) -> bool:
	if routes.size() != _owners.size():
		return false
	for i in routes.size():
		var actor := routes[i]
		if actor != _owners[i] or _origins[i].distance_squared_to(actor.at) >= REFIT * REFIT:
			return false
	return true


## A reader must share a worker with every route whose cell it can
## inspect, even if the exact distance test usually rejects that actor.
## Pad BOTH the occupied cells and the read area for movement between
## rebuilds. Include inactive routes, which may enter during this step.
func _rebuild(routes: Array[Actor]) -> void:
	_owners.assign(routes)
	_origins.resize(routes.size())
	_roots.resize(routes.size())
	_slots.resize(routes.size())
	_local.resize(routes.size())
	var cells: Dictionary[Vector2i, int] = {}
	for i in routes.size():
		var actor := routes[i]
		var p := actor.at
		# Bias the envelope towards the next positions, keeping the
		# current one strictly inside. _valid still checks every tick.
		if actor.speed > .5:
			p += actor.forward.limit_length() * minf(MARGIN * .8, actor.speed * .4)
		_origins[i] = p
		_roots[i] = i
		var lo := Grid.cell(p - Vector3.ONE * MARGIN)
		var hi := Grid.cell(p + Vector3.ONE * MARGIN)
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				var key := Vector2i(x, z)
				var other: int = cells.get(key, -1)
				if other < 0:
					cells[key] = i
				elif _roots[i] != _roots[other]:
					_join(i, other)
	for i in routes.size():
		var extent := Vector3.ONE * (Grid.reach(routes[i], true) + MARGIN)
		var lo := Grid.cell(_origins[i] - extent)
		var hi := Grid.cell(_origins[i] + extent)
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				var other: int = cells.get(Vector2i(x, z), -1)
				if other >= 0 and _roots[i] != _roots[other]:
					_join(i, other)

	# Pack largest components first. A component is never split.
	var counts: Dictionary[int, int] = {}
	for i in routes.size():
		var root := _root(i)
		_roots[i] = root
		counts[root] = counts.get(root, 0) + 1
	var ordered := counts.keys()
	ordered.sort_custom(func(a: int, b: int) -> bool: return counts[a] > counts[b])
	var sizes := PackedInt32Array()
	sizes.resize(BATCHES)
	for root: int in ordered:
		var slot := 0
		for j in range(1, BATCHES):
			if sizes[j] < sizes[slot]:
				slot = j
		_slots[root] = slot
		sizes[slot] += counts[root]


func _find(i: int) -> int:
	while _part[i] != i:
		_part[i] = _part[_part[i]]
		i = _part[i]
	return i


func _refine(grid: Grid, routes: Array[Actor], items: PackedInt32Array) -> int:
	# A broad component can encompass an entire neighbourhood. Among
	# actors due this tick, link only those whose actual grid cells are
	# queried. Two readers of a deferred car also have to share one
	# worker, since even a deferred car can build its lane forecast.
	var cells: Dictionary[Vector2i, int] = {}
	_part.resize(routes.size())
	for i in items:
		_part[i] = i
		var actor := routes[i]
		var extent := Vector3.ONE * Grid.reach(actor, true)
		var lo := Grid.cell(actor.at - extent)
		var hi := Grid.cell(actor.at + extent)
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				var key := Vector2i(x, z)
				if not grid.cells.has(key):
					continue
				var other: int = cells.get(key, -1)
				if other < 0:
					cells[key] = i
				elif _part[i] != _part[other]:
					_part[_find(i)] = _find(other)
	_local.fill(0)
	for i in items:
		_part[i] = _find(i)
		var actor := routes[i]
		if actor.physical or (actor.finished and actor.mode != "walk" and actor.dwell <= 0.0):
			_local[_part[i]] = 1
	var offset := 0
	for i in items:
		var root := _part[i]
		if _local[root]:
			main_routes[offset] = i
			offset += 1
		else:
			_batches[root % BATCHES].routes.append(routes[i])
	main_routes.resize(offset)
	return items.size() - offset


func run(grid: Grid, routes: Array[Actor], delta: float, msec: int,
		steps := PackedFloat64Array(), overlap := false, due := PackedInt32Array()) -> bool:
	if not _valid(routes):
		_rebuild(routes)
	for batch in _batches:
		batch.routes.clear()
		# Shared cell contents stay read-only. Each batch owns its near list.
		batch.grid.cells = grid.cells
	main_routes.clear()
	_local.fill(0)
	var scheduled := not due.is_empty()
	var size := due.size() if scheduled else routes.size()
	if overlap:
		# Let the main thread resolve contacts while other components move.
		# Reserve the whole component, even the routes before its first
		# contact. An admission can mutate the shared grid, so keep the
		# synchronous path whenever a slot is vacant.
		# Physical, finished and inactive routes are never deferred.
		for slot in size:
			var i := due[slot] if scheduled else slot
			var actor := routes[i]
			if not actor.active:
				_local.fill(0)
				overlap = false
				break
			if actor.physical or (actor.finished and actor.mode != "walk" and actor.dwell <= 0.0):
				_local[_roots[i]] = 1
	var count := 0
	# Within each component only the leading uninterrupted sequence of
	# ordinary steps can precede the live pass. Preserve original order.
	for slot in size:
		var i := due[slot] if scheduled else slot
		var actor := routes[i]
		if not scheduled:
			# The distance schedule already verified each slot and skipped
			# zero steps. Hand-built previews may contain holes.
			if actor.number != i:
				return false
			if not steps.is_empty() and steps[i] <= 0.0:
				continue
		var root := _roots[i]
		if not overlap and (actor.physical or not actor.active or (
				actor.finished and actor.mode != "walk" and actor.dwell <= 0.0)):
			_local[root] = 1
		if _local[root]:
			main_routes.append(i)
		else:
			_batches[_slots[root]].routes.append(actor)
			count += 1
	# Admissions can change cell membership. Only refine a fixed grid.
	if overlap and main_routes.size() >= REFINE_AT:
		count += _refine(grid, routes, main_routes.duplicate())
	if count < MIN_ROUTES / 2:
		return false
	for batch in _batches:
		if batch.routes.size() * 4 > count * 3:
			return false
	var solve := func(i: int) -> void: _batches[i].advance(delta, msec, steps)
	_task = WorkerThreadPool.add_group_task(solve, BATCHES, WORKERS, true)
	if not overlap:
		finish()
	return true


func finish() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
