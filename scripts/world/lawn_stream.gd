extends Node

## Large city plans can contain square kilometres of grass. Keep surfaces,
## footpath masks and collision permanent. Only the individual shoots in the
## last 20–22 metres of the turf shader need live MultiMesh buffers.
const Lawn := preload("res://scripts/world/lawn_surface.gd")
const Scatter := Lawn.Scatter
const MIN_PLOTS := 96
const LOAD := 64.0
const RELEASE := 88.0
const WORKERS := 3

class Plot:
	var lawn: Lawn
	var bounds: AABB
	var distance_sq: float
	var resident := false
	var task := -1
	var covers: Array[Scatter.Cover] = []

	func _init(patch: Lawn) -> void:
		lawn = patch
		bounds = patch.planting.pose * patch.planting.bounds
		patch.streamed = true

	func valid() -> bool:
		return is_instance_valid(lawn) and lawn.streamed and lawn.is_inside_tree()

	func distance_to_eye(eye: Vector3) -> float:
		var delta := eye - eye.clamp(bounds.position, bounds.end)
		# No prefetch under a distant overhead camera.
		delta.y *= 1.4
		return delta.length_squared()

	func start() -> void:
		var style := Lawn.Styles.Park if lawn.planting.id == "lawn" else Lawn.Styles.Clover
		covers = style.prepare(lawn, lawn.planting)
		task = WorkerThreadPool.add_task(_sample)

	func _sample() -> void:
		for cover in covers:
			Scatter.sample(cover)

	func join() -> void:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


var _cells: Dictionary[Vector2i, Array] = {}
var _working: Array[Plot] = []
var _near: Array[Plot] = []
var _pending: Array[Plot] = []
var _eye := Vector3.INF


static func install(host: Node3D, patches: Array, owner_root: Node = null) -> void:
	if patches.size() < MIN_PLOTS:
		return
	var grass: Array[Lawn] = []
	for patch in patches:
		if patch is Lawn and patch.can_stream():
			grass.append(patch)
	if grass.size() < MIN_PLOTS:
		return
	var stream := new()
	stream.name = "NearbyGrass"
	for patch in grass:
		stream._index(patch)
	host.add_child(stream)
	if owner_root:
		stream.owner = owner_root


func _index(patch: Lawn) -> void:
	var plot := Plot.new(patch)
	var extent := plot.bounds.grow(LOAD)
	var start := _cell(extent.position)
	var end := _cell(extent.end)
	for z in range(start.y, end.y + 1):
		for x in range(start.x, end.x + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(plot)


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / LOAD), floori(point.z / LOAD))


func _enter_tree() -> void:
	# A packed district stores only the recipes. All siblings enter the tree
	# before their _ready callbacks, including on the very first load.
	if _cells.is_empty():
		for patch in get_parent().get_children():
			if patch is Lawn and patch.can_stream():
				_index(patch)


func _exit_tree() -> void:
	for plot in _working:
		plot.join()
		plot.covers.clear()
	_working.clear()
	_pending.clear()
	_eye = Vector3.INF


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var stage := get_parent() as Node3D
		focus(stage.to_local(camera.global_position))


func focus(eye: Vector3) -> void:
	if _eye.distance_squared_to(eye) > 4.0:
		_eye = eye
		_select()
	for i in range(_working.size() - 1, -1, -1):
		var plot := _working[i]
		if not WorkerThreadPool.is_task_completed(plot.task):
			continue
		plot.join()
		_working.remove_at(i)
		if plot.valid() and plot.distance_to_eye(_eye) < RELEASE * RELEASE:
			Scatter.attach(plot.covers)
			plot.resident = true
			_near.append(plot)
		plot.covers.clear()
	while not _pending.is_empty() and _working.size() < WORKERS:
		var plot: Plot = _pending.pop_back()
		if plot.valid():
			plot.start()
			_working.append(plot)


func _select() -> void:
	for i in range(_near.size() - 1, -1, -1):
		var plot := _near[i]
		if plot.valid():
			if plot.distance_to_eye(_eye) < RELEASE * RELEASE:
				continue
			plot.lawn.release_cover()
		plot.resident = false
		_near.remove_at(i)
	_pending.clear()
	for plot: Plot in _cells.get(_cell(_eye), []):
		if plot.resident or plot.task >= 0 or not plot.valid():
			continue
		plot.distance_sq = plot.distance_to_eye(_eye)
		if plot.distance_sq < LOAD * LOAD:
			_pending.append(plot)
	_pending.sort_custom(func(a: Plot, b: Plot) -> bool: return a.distance_sq > b.distance_sq)
