extends Node3D
## Static recipes retain shared model meshes. Each loaded cell owns its local
## instance buffers and sign nodes; eviction destroys those allocations.

const CELL := 192.0
const LOAD_RADIUS := 660.0
const LEAD := 225.0
const KEEP_RADIUS := 995.0
const STEP_MOTION := 20.0
const FRAME_USEC := 2200
const MAX_BATCHES_PER_FRAME := 8
const MAX_POSES := 40

class Batch:
	var mesh: Mesh
	var distance: float
	var begin_distance := 0.0
	var common_bounds := AABB()
	var house_facade := false
	var poses: Array[Transform3D] = []
	var captions: Array[Callable] = []

class Cell:
	var batches: Array[Batch] = []
	var open: Dictionary = {}
	var root: Node3D
	var built := 0
	var instances := 0
	var facades := 0

var _cells: Dictionary[Vector2i, Cell] = {}
var _live: Dictionary[Vector2i, Cell] = {}
var _pending: Array[Vector2i] = []
var _target: Node3D
var _previous := Vector2.INF
var _center := Vector2.INF
var _lead := Vector2.ZERO
var _active_instances := 0
var _total_instances := 0
var _peak_instances := 0
var _peak_cells := 0
var _peak_queue := 0
var _evictions := 0
var _built_batches := 0
var _peak_step_usec := 0
var _peak_advance_usec := 0
var _peak_plan_usec := 0

var _total_facades := 0
var _active_facades := 0
var _peak_facades := 0

func register_house_facade(mesh: Mesh, pose: Transform3D) -> void:
	var batch := register_instance("house_%d" % mesh.get_instance_id(), mesh, pose, 0.0)
	batch.house_facade = true
	_total_facades += 1

func register_instance(key: String, mesh: Mesh, pose: Transform3D, distance: float, caption := Callable(),
		begin_distance := 0.0, common_bounds := AABB()) -> Batch:
	# All parts of a range-switched vehicle must use the same cell and range origin.
	var center := common_bounds.get_center() if common_bounds.has_volume() else pose.origin
	var id := Vector2i(floori(center.x / CELL), floori(center.z / CELL))
	if not _cells.has(id):
		_cells[id] = Cell.new()
	var cell := _cells[id]
	var batch: Batch = cell.open.get(key)
	if batch == null or batch.poses.size() >= MAX_POSES:
		batch = Batch.new()
		batch.mesh = mesh
		batch.distance = distance
		batch.begin_distance = begin_distance
		cell.batches.append(batch)
		cell.open[key] = batch
	batch.poses.append(pose)
	if common_bounds.has_volume():
		batch.common_bounds = batch.common_bounds.merge(common_bounds) if batch.common_bounds.has_volume() else common_bounds
	if caption.is_valid():
		batch.captions.append(caption)
	_total_instances += 1
	return batch

func follow(target: Node3D) -> void:
	_target = target
	name = "CityDetailStreaming"
	for cell: Cell in _cells.values():
		cell.open.clear()
	_process(0.0)

func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else _target.global_position
	advance(eye, delta)

func advance(eye: Vector3, delta: float) -> void:
	var frame_start := Time.get_ticks_usec()
	var at := Vector2(eye.x, eye.z)
	var lead := _lead
	if _previous.is_finite() and delta > 0.00001:
		var step := at - _previous
		if step.length() > 150.0:
			lead = Vector2.ZERO
		else:
			lead = (step / delta * 1.15).limit_length(LEAD)
	if not _center.is_finite() or _center.distance_to(at) >= STEP_MOTION or _lead.distance_to(lead) >= 45.0:
		_plan(at, lead)
		_peak_plan_usec = maxi(_peak_plan_usec, Time.get_ticks_usec() - frame_start)
	_previous = at
	var start := Time.get_ticks_usec()
	for i in MAX_BATCHES_PER_FRAME:
		if _pending.is_empty():
			break
		_build_next()
		if Time.get_ticks_usec() - start >= FRAME_USEC:
			break
	_peak_step_usec = maxi(_peak_step_usec, Time.get_ticks_usec() - start)
	_peak_advance_usec = maxi(_peak_advance_usec, Time.get_ticks_usec() - frame_start)

func warm_at(eye: Vector3) -> void:
	var at := Vector2(eye.x, eye.z)
	_previous = at
	_plan(at, Vector2.ZERO)
	while not _pending.is_empty():
		_build_next()

func _distance(id: Vector2i, at: Vector2) -> float:
	var corner := Vector2(id) * CELL
	return at.distance_squared_to(at.clamp(corner, corner + Vector2.ONE * CELL))

func _plan(at: Vector2, lead: Vector2) -> void:
	_center = at
	_lead = lead
	_pending.clear()
	for id: Vector2i in _live.keys():
		if _distance(id, at) > KEEP_RADIUS * KEEP_RADIUS:
			var old := _live[id]
			_active_instances -= old.instances
			_active_facades -= old.facades
			old.facades = 0
			old.root.free()
			old.root = null
			old.built = 0
			old.instances = 0
			_live.erase(id)
			_evictions += 1
	var ahead := at + lead
	var priorities := {}
	var lo := Vector2i(((at.min(ahead) - Vector2.ONE * LOAD_RADIUS) / CELL).floor())
	var hi := Vector2i(((at.max(ahead) + Vector2.ONE * LOAD_RADIUS) / CELL).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var id := Vector2i(x, z)
			if not _cells.has(id) or _cells[id].built >= _cells[id].batches.size():
				continue
			var near := _distance(id, at)
			var forward := _distance(id, ahead)
			if minf(near, forward) <= LOAD_RADIUS * LOAD_RADIUS:
				priorities[id] = minf(near, forward + 160.0 * 160.0)
				_pending.append(id)
	_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return priorities[a] > priorities[b])
	_peak_queue = maxi(_peak_queue, _pending.size())

func _build_next() -> void:
	var id := _pending.back() as Vector2i
	var cell := _cells[id]
	if cell.root == null:
		cell.root = Node3D.new()
		cell.root.name = "Detail_%d_%d" % [id.x, id.y]
		add_child(cell.root)
		_live[id] = cell
	var batch := cell.batches[cell.built]
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = batch.mesh
	many.instance_count = batch.poses.size()
	for i in batch.poses.size():
		many.set_instance_transform(i, batch.poses[i])
	if batch.common_bounds.has_volume():
		many.custom_aabb = batch.common_bounds
	var display := MultiMeshInstance3D.new()
	display.multimesh = many
	display.visibility_range_begin = batch.begin_distance
	display.visibility_range_end = batch.distance
	display.visibility_range_end_margin = 0.0 if batch.common_bounds.has_volume() else 24.0
	cell.root.add_child(display)
	for caption: Callable in batch.captions:
		caption.call(cell.root)
	cell.built += 1
	cell.instances += batch.poses.size()
	if batch.house_facade:
		cell.facades += batch.poses.size()
		_active_facades += batch.poses.size()
		_peak_facades = maxi(_peak_facades, _active_facades)
	_active_instances += batch.poses.size()
	_peak_instances = maxi(_peak_instances, _active_instances)
	_peak_cells = maxi(_peak_cells, _live.size())
	_built_batches += 1
	if cell.built == cell.batches.size():
		_pending.pop_back()

func report() -> Dictionary:
	return {"active_house_facades": _active_facades, "peak_house_facades": _peak_facades, "total_house_facades": _total_facades,
		"active_cells": _live.size(), "peak_cells": _peak_cells, "total_cells": _cells.size(),
		"active_instances": _active_instances, "peak_instances": _peak_instances, "total_instances": _total_instances,
		"queue_cells": _pending.size(), "peak_queue": _peak_queue,
		"queue_bound": ceili((2.0 * LOAD_RADIUS + LEAD) / CELL + 1.0) ** 2,
		"evictions": _evictions, "built_batches": _built_batches, "peak_build_step_usec": _peak_step_usec,
		"peak_plan_and_eviction_usec": _peak_plan_usec, "peak_advance_usec": _peak_advance_usec,
		"batch_budget": MAX_BATCHES_PER_FRAME, "time_target_usec": FRAME_USEC}
