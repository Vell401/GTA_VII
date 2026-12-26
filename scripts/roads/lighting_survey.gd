extends RefCounted

## Geometry queries for lamp supports on drawn roads. The local geometry
## is immutable for the lifetime of an alignment, including across undo.
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const CACHE := &"lighting_survey"


## Godot keeps the acceleration tree on the mesh that generated it.
## Read the deck on the calling thread, then build the same triangle mesh
## from a temporary copy of just the positions and indices. This preserves
## the face order and the native hit selection at road seams.
class Snapshot extends Mesh:
	var surfaces: Array[Array] = []
	var primitives := PackedInt32Array()
	var formats := PackedInt64Array()
	var bounds: AABB

	func _init(source: Mesh) -> void:
		bounds = source.get_aabb()
		for i in source.get_surface_count():
			var arrays := source.surface_get_arrays(i)
			var geometry := []
			geometry.resize(Mesh.ARRAY_MAX)
			geometry[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
			geometry[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
			surfaces.append(geometry)
			primitives.append(source.surface_get_primitive_type(i))
			formats.append(source.surface_get_format(i))

	func _get_surface_count() -> int:
		return surfaces.size()

	func _surface_get_arrays(i: int) -> Array:
		return surfaces[i]

	func _surface_get_format(i: int) -> int:
		return formats[i]

	func _surface_get_array_len(i: int) -> int:
		return surfaces[i][Mesh.ARRAY_VERTEX].size()

	func _surface_get_array_index_len(i: int) -> int:
		var indices: Variant = surfaces[i][Mesh.ARRAY_INDEX]
		return indices.size() if indices != null else 0

	func _surface_get_primitive_type(i: int) -> int:
		return primitives[i]

	func _get_aabb() -> AABB:
		return bounds


## Keep large trees for one placement pass and a few smaller ones for
## consecutive checks around a junction. Curves hold only a weak reference.
class WorkingSet:
	const TRIANGLE_BUDGET := 6 * 1024 * 1024
	const RECENT := 12
	var large: Dictionary[Mesh, TriangleMesh] = {}
	var _recent: Dictionary[Mesh, TriangleMesh] = {}

	func for_mesh(deck: Mesh) -> TriangleMesh:
		if large.has(deck):
			return large[deck]
		if not _recent.has(deck):
			if _recent.size() >= RECENT:
				_recent.erase(_recent.keys()[0])
			_recent[deck] = Snapshot.new(deck).generate_triangle_mesh()
		return _recent[deck]


class MeshPair:
	const MAX_SEGMENTS := 4096
	const MAX_FRAMES := 512
	const MAX_BOXES_PER_FRAME := 8
	const MISS := {}
	var _deck: Mesh
	var _awaiting_deck := false
	var _batch: WeakRef
	var _answers: Dictionary[AABB, Dictionary] = {}
	var _checks: Dictionary[Transform3D, Dictionary] = {}
	var _clearances: Dictionary[Transform3D, Dictionary] = {}
	var solid: TriangleMesh:
		get:
			if not _deck:
				return solid
			var active := _batch.get_ref() as WorkingSet
			return active.for_mesh(_deck) if active else Snapshot.new(_deck).generate_triangle_mesh()
	var traffic: TriangleMesh
	var _shell: SectionFaces
	var _lanes: SectionFaces

	# The same local frame and envelope repeat on unaffected roads. Keep
	# the two surfaces separate. Each test checks up to sixteen segments.
	func sweep(frame: Transform3D, box: AABB, test: Callable, lane := false) -> bool:
		if not _deck:
			return test.call(traffic if lane else solid, frame, box)
		var frames := _clearances if lane else _checks
		if not frames.has(frame):
			if frames.size() >= MAX_FRAMES:
				frames.clear()
			frames[frame] = {}
		var shapes: Dictionary = frames[frame]
		if not shapes.has(box):
			if shapes.size() >= MAX_BOXES_PER_FRAME:
				shapes.clear()
			shapes[box] = test.call(traffic if lane else solid, frame, box)
		return shapes[box]

	func intersect_segment(a: Vector3, b: Vector3) -> Dictionary:
		if not _deck:
			return solid.intersect_segment(a, b)
		# AABB holds two vectors. As a key its second field stores the exact
		# endpoint, avoiding rounding a segment onto a neighbouring seam.
		var key := AABB(a, b)
		if _answers.has(key):
			return _answers[key]
		var hit := solid.intersect_segment(a, b)
		if _answers.size() >= MAX_SEGMENTS:
			_answers.clear()
		_answers[key] = MISS if hit.is_empty() else hit
		return hit


## The template's triangle order is significant for ray tests at lane seams.
## Bend each distinct point once per tile, then restore that exact order.
class SectionFaces:
	var points := PackedVector3Array()
	var columns := PackedInt32Array()
	var stations := PackedFloat64Array()
	var indices := PackedInt32Array()

	func _init(source: TriangleMesh) -> void:
		var positions: Dictionary[Vector3, int] = {}
		var slices: Dictionary[float, int] = {}
		var original := source.get_faces()
		indices.resize(original.size())
		for i in original.size():
			indices[i] = positions.get_or_add(original[i], positions.size())
		points = PackedVector3Array(positions.keys())
		columns.resize(points.size())
		for i in points.size():
			columns[i] = slices.get_or_add(points[i].x, slices.size())
		stations = PackedFloat64Array(slices.keys())

	func bend(curve: RoadCurve, extra := PackedVector3Array()) -> TriangleMesh:
		var repeats := curve.repetitions()
		var frames: Array[Transform3D] = []
		var world := PackedVector3Array()
		var faces := PackedVector3Array()
		frames.resize(stations.size())
		world.resize(points.size())
		faces.resize(indices.size() * repeats)
		for tile in repeats:
			for i in stations.size():
				frames[i] = curve.tile_frame(tile, stations[i])
			for i in points.size():
				world[i] = curve.vertex_at(frames[columns[i]], points[i])
			var base := tile * indices.size()
			for i in indices.size():
				faces[base + i] = world[indices[i]]
		faces.append_array(extra)
		var mesh := TriangleMesh.new()
		mesh.create_from_faces(faces)
		return mesh


class Bend:
	var curve: RoadCurve
	var shell: SectionFaces
	var lanes: SectionFaces
	var result: MeshPair
	var walls: PackedVector3Array
	var triangles := 0
	var snapshot: Snapshot
	var built: TriangleMesh

	func _init(path: RoadCurve, source: MeshPair, output: MeshPair, extra: PackedVector3Array) -> void:
		curve = path
		result = output
		walls = extra
		# A live deck supplies the solid survey unless the road needs
		# additional retaining walls. Always keep the authored driving strip.
		if path.has_meta(&"drawn_geometry") and walls.is_empty():
			var deck: Mesh = path.get_meta(&"drawn_geometry").mesh
			if deck is ArrayMesh:
				result._deck = deck
				for i in deck.get_surface_count():
					var n: int = deck.surface_get_array_index_len(i)
					triangles += (n if n > 0 else deck.surface_get_array_len(i)) / 3
			else:
				result.solid = deck.generate_triangle_mesh()
		else:
			# Route planning may run before the actual deck is generated.
			# Retaining walls always require the bent shell, even in a live scene.
			result._awaiting_deck = walls.is_empty()
			if not source._shell:
				source._shell = SectionFaces.new(source.solid)
			shell = source._shell
		if source.traffic:
			if not source._lanes:
				source._lanes = SectionFaces.new(source.traffic)
			lanes = source._lanes

	func run() -> void:
		if snapshot:
			built = snapshot.generate_triangle_mesh()
			snapshot = null
		if shell:
			result.solid = shell.bend(curve, walls)
		if lanes:
			result.traffic = lanes.bend(curve)


var _active := WorkingSet.new()
var _batch: WeakRef = weakref(_active)
var _pending: Dictionary[RoadCurve, MeshPair] = {}
var _jobs: Array[Bend] = []


func lookup(curve: RoadCurve) -> MeshPair:
	if _pending.has(curve):
		return _pending[curve]
	if curve.has_meta(CACHE):
		var data: MeshPair = curve.get_meta(CACHE)
		# Keep the old result intact for readers until its replacement is ready.
		if data._awaiting_deck and curve.has_meta(&"drawn_geometry"):
			return null
		data._batch = _batch
		return data
	return null


func queue(curve: RoadCurve, source: MeshPair, output: MeshPair, walls := PackedVector3Array()) -> void:
	output._batch = _batch
	_pending[curve] = output
	_jobs.append(Bend.new(curve, source, output, walls))


static func _workers() -> int:
	# A route builder on a worker must never join a nested group.
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or OS.get_processor_count() < 4:
		return 1
	var limit := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	if limit >= 0 and limit < 3:
		return 1
	return mini(4, limit) if limit > 0 else 4


func finish() -> void:
	if _jobs.is_empty():
		return
	# Build the expensive decks in parallel. Other surveys are built only
	# while lamps on that section or a crossing are being checked.
	_jobs.sort_custom(func(a: Bend, b: Bend) -> bool: return a.triangles > b.triangles)
	var budget := WorkingSet.TRIANGLE_BUDGET
	for job in _jobs:
		if job.triangles > 0 and job.triangles <= budget:
			job.snapshot = Snapshot.new(job.result._deck)
			budget -= job.triangles
	var count := mini(_jobs.size(), _workers())
	if count <= 1:
		for job in _jobs:
			job.run()
	else:
		# Jobs use only local vertex arrays and immutable alignments.
		# Each job writes its own CPU triangle meshes.
		var work := func(i: int) -> void: _jobs[i].run()
		var group := WorkerThreadPool.add_group_task(work, _jobs.size(), count)
		WorkerThreadPool.wait_for_group_task_completion(group)
	for job in _jobs:
		if job.built:
			_active.large[job.result._deck] = job.built
		# A delayed template job must not replace a completed live survey.
		if not job.result._awaiting_deck or not job.curve.has_meta(&"drawn_geometry"):
			job.curve.set_meta(CACHE, job.result)
	_jobs.clear()
	_pending.clear()
