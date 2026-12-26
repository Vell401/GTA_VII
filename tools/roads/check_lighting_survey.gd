extends SceneTree

const LightingSurvey := preload("res://scripts/roads/lighting_survey.gd")
const RoadCurve := LightingSurvey.RoadCurve
const POOL := "threading/worker_pool/max_threads"

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _strip(width: float, y: float) -> TriangleMesh:
	# Two neighbouring slabs share positions, lateral edges and station X.
	var faces := PackedVector3Array()
	for x in [0.0, 16.0]:
		var a := Vector3(x, y, -width)
		var b := Vector3(x, y, width)
		var c := Vector3(x + 16, y, width)
		var d := Vector3(x + 16, y, -width)
		faces.append_array(PackedVector3Array([a, b, d, b, c, d]))
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(faces)
	return mesh


func _reference(curve: RoadCurve, section: TriangleMesh, extra := PackedVector3Array()) -> PackedVector3Array:
	# Deform every triangle corner independently, including shared vertices.
	var corners := section.get_faces()
	var faces := PackedVector3Array()
	for tile in curve.repetitions():
		for point in corners:
			faces.append(curve.vertex_at(curve.tile_frame(tile, point.x), point))
	faces.append_array(extra)
	var reference := TriangleMesh.new()
	reference.create_from_faces(faces)
	return reference.get_faces()


func _sample() -> Array[PackedByteArray]:
	var batch := LightingSurvey.new()
	var template := LightingSurvey.MeshPair.new()
	template.solid = _strip(5.5, -.35)
	template.traffic = _strip(2.4, .04)
	var paths: Array[RoadCurve] = []
	var deck := BoxMesh.new()
	var wall := PackedVector3Array([Vector3.ZERO, Vector3.UP, Vector3.FORWARD])
	for i in 5:
		var profile := "mountain" if i == 2 else "avenue"
		var path := RoadCurve.new({"profile": profile, "a": [24, 0], "b": [48, 9],
				"end": [72, -2.0 if i == 3 else 2.0, 12], "reverse": i == 1})
		_check(path.error.is_empty(), "Valid test alignment")
		if i >= 3:
			path.set_meta(&"drawn_geometry", {"mesh": deck})
		paths.append(path)
		var output := LightingSurvey.MeshPair.new()
		batch.queue(path, template, output, wall if i == 3 else PackedVector3Array())
		_check(batch.lookup(path) == output and not path.has_meta(LightingSurvey.CACHE),
				"Deduplicate pending work without publishing unfinished queries")
	batch.finish()
	var result: Array[PackedByteArray] = []
	for i in paths.size():
		var path := paths[i]
		var pair := batch.lookup(path)
		_check(pair == LightingSurvey.new().lookup(path), "Repeated queries share the completed survey")
		var lane := pair.traffic.get_faces().to_byte_array()
		var shell := pair.solid.get_faces()
		_check(lane == _reference(path, template.traffic).to_byte_array(), "Driving strip preserves every triangle")
		if i == 4:
			_check(pair.solid == deck.generate_triangle_mesh(), "A finished deck supplies the solid query")
		else:
			var base := _reference(path, template.solid, wall if i == 3 else PackedVector3Array())
			_check(shell.to_byte_array() == base.to_byte_array(), "Solid corners and extra walls retain their order")
		result.append(shell.to_byte_array())
		result.append(lane)
	return result


func _live_span() -> void:
	# A rail span can lose the avenue below the beams when the live
	# geometry replaces its template. Give the deck a narrower footprint.
	var path := RoadCurve.new({"profile": "rail", "a": [24, 0], "b": [48, 0],
			"end": [72, 0, 0], "piers": [], "ground": -8.0})
	var template := LightingSurvey.MeshPair.new()
	template.solid = _strip(5.5, 0.0)
	var early := LightingSurvey.new()
	var delayed := LightingSurvey.new()
	var cold := LightingSurvey.MeshPair.new()
	var pending := LightingSurvey.MeshPair.new()
	early.queue(path, template, cold)
	delayed.queue(path, template, pending)
	early.finish()
	var tree: WeakRef = weakref(cold.solid)
	_check(early.lookup(path) == cold, "Cache a template before the drawn span exists")
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _strip(1.45, .05).get_faces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	path.set_meta(&"drawn_geometry", {"mesh": mesh})
	var faces := mesh.generate_triangle_mesh().get_faces()
	var lane := path.vertex_at(path.tile_frame(0, 10.0), Vector3(10, 0, -3))
	var above := lane + Vector3.UP * 4.0
	var below := lane - Vector3.UP * 4.0
	_check(not cold.solid.intersect_segment(above, below).is_empty()
			and mesh.generate_triangle_mesh().intersect_segment(above, below).is_empty(),
			"The deck no longer covers the side lane")
	var scene_pass := LightingSurvey.new()
	_check(scene_pass.lookup(path) == null, "Rebuild once on the final road deck")
	var ready := LightingSurvey.MeshPair.new()
	scene_pass.queue(path, template, ready)
	_check(scene_pass.lookup(path) == ready and path.get_meta(LightingSurvey.CACHE) == cold,
			"Share pending work without invalidating the earlier reader")
	scene_pass.finish()
	delayed.finish()
	_check(scene_pass.lookup(path) == ready and ready.solid.get_faces().to_byte_array() == faces.to_byte_array(),
			"A late template cannot replace the exact live span")
	_check(cold.solid == tree.get_ref() and pending.solid != null, "Old readers keep their own completed result")
	cold = null
	_check(tree.get_ref() == null, "Release the old shell with its last reader")


func _deck_cache() -> void:
	var deck := ArrayMesh.new()
	deck.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().surface_get_arrays(0))
	var path := RoadCurve.new({"profile": "street", "a": [10, 0], "b": [20, 0], "end": [32, 0, 0]})
	path.set_meta(&"drawn_geometry", {"mesh": deck})
	var template := LightingSurvey.MeshPair.new()
	template.traffic = _strip(2.4, .04)
	var batch := LightingSurvey.new()
	var pair := LightingSurvey.MeshPair.new()
	batch.queue(path, template, pair)
	batch.finish()
	var reference := deck.generate_triangle_mesh()
	var tree: WeakRef = weakref(pair.solid)
	_check(pair.solid.get_faces().to_byte_array() == reference.get_faces().to_byte_array(), "Retain exact deck face order")
	for x: float in [-.50001, -.5, -.49999, .0, .5]:
		for direction: float in [-1., 1.]:
			var a := Vector3(x, direction, 0)
			var b := Vector3(x, -direction, 0)
			_check(pair.intersect_segment(a, b) == reference.intersect_segment(a, b), "Distinct edges and reversed rays")
	var calls := PackedInt32Array([0])
	var test := func(mesh: TriangleMesh, frame: Transform3D, box: AABB) -> bool:
		calls[0] += 1
		return not mesh.intersect_segment(frame * box.position, frame * box.end).is_empty()
	var shape := AABB(Vector3(-.25, -1, 0), Vector3.UP * 2)
	_check(pair.sweep(Transform3D.IDENTITY, shape, test) and not pair.sweep(Transform3D.IDENTITY, shape, test, true),
			"Road surface and vehicle clearances are independent")
	batch = null
	_check(tree.get_ref() == null, "Releasing the survey also releases its temporary tree")
	batch = LightingSurvey.new()
	_check(batch.lookup(path) == pair and pair.sweep(Transform3D.IDENTITY, shape, test) and calls[0] == 2,
			"An unchanged placement reuses the saved answer")
	_check(not pair.sweep(Transform3D(Basis.IDENTITY, Vector3.RIGHT), shape, test)
			and not pair.sweep(Transform3D.IDENTITY, AABB(shape.position + Vector3.BACK, shape.size), test)
			and calls[0] == 4, "A new frame or envelope triggers a new test")
	for i in LightingSurvey.MeshPair.MAX_BOXES_PER_FRAME * 2:
		var variant := AABB(shape.position + Vector3.BACK * (i + 2), shape.size)
		pair.sweep(Transform3D.IDENTITY, variant, test)
	_check(pair._checks[Transform3D.IDENTITY].size() <= LightingSurvey.MeshPair.MAX_BOXES_PER_FRAME
			and pair.sweep(Transform3D.IDENTITY, shape, test), "Bound envelope history at one placement")


func _run() -> void:
	_live_span()
	_deck_cache()
	var actual := _sample()
	var limit: Variant = ProjectSettings.get_setting(POOL, -1)
	ProjectSettings.set_setting(POOL, 1)
	_check(LightingSurvey._workers() == 1, "A limited pool runs the survey directly")
	var serial := _sample()
	ProjectSettings.set_setting(POOL, limit)
	_check(actual == serial, "Serial and grouped samples are byte-identical")
	var nested := PackedInt32Array([0])
	var job := WorkerThreadPool.add_task(func() -> void: nested[0] = LightingSurvey._workers())
	WorkerThreadPool.wait_for_task_completion(job)
	_check(nested[0] == 1, "Do not launch a nested worker group")
	print("LIGHTING_SURVEY ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)
