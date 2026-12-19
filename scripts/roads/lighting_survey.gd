extends RefCounted

## Geometry queries for lamp supports on drawn roads. The template owns
## the index, while each alignment keeps its finished pair of query meshes.
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const CACHE := &"lighting_survey"


class MeshPair:
	var solid: TriangleMesh
	var traffic: TriangleMesh
	var _shell: SectionFaces
	var _lanes: SectionFaces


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

	func _init(path: RoadCurve, source: MeshPair, output: MeshPair, extra: PackedVector3Array) -> void:
		curve = path
		result = output
		walls = extra
		# A live deck supplies the solid survey unless the road needs
		# additional retaining walls. Always keep the authored driving strip.
		if path.has_meta(&"drawn_geometry") and walls.is_empty():
			var deck: Mesh = path.get_meta(&"drawn_geometry").mesh
			result.solid = deck.generate_triangle_mesh()
		else:
			if not source._shell:
				source._shell = SectionFaces.new(source.solid)
			shell = source._shell
		if source.traffic:
			if not source._lanes:
				source._lanes = SectionFaces.new(source.traffic)
			lanes = source._lanes

	func run() -> void:
		if shell:
			result.solid = shell.bend(curve, walls)
		if lanes:
			result.traffic = lanes.bend(curve)


var _pending: Dictionary[RoadCurve, MeshPair] = {}
var _jobs: Array[Bend] = []


func lookup(curve: RoadCurve) -> MeshPair:
	if curve.has_meta(CACHE):
		return curve.get_meta(CACHE)
	return _pending.get(curve)


func queue(curve: RoadCurve, source: MeshPair, output: MeshPair, walls := PackedVector3Array()) -> void:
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
	var count := mini(_jobs.size(), _workers())
	if count <= 1:
		for job in _jobs:
			job.run()
	else:
		# No scene or rendering calls. A job reads the fixed template and
		# immutable alignment and writes only its own CPU triangle meshes.
		var work := func(i: int) -> void: _jobs[i].run()
		var group := WorkerThreadPool.add_group_task(work, _jobs.size(), count)
		WorkerThreadPool.wait_for_group_task_completion(group)
	for job in _jobs:
		job.curve.set_meta(CACHE, job.result)
	_jobs.clear()
	_pending.clear()
