extends RefCounted

## Plan rows contain geographical anchors. AStar ids belong to one revision
## of the layout and never cross the document / runtime boundary.
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Section := preload("res://scripts/mobility/route_sections.gd")
const Graph := preload("res://scripts/mobility/route_graph.gd")
const MODES := ["walk", "car", "bus", "rail"]
const VEHICLE_MODES := ["car", "bus"]
const PARALLEL_SECTIONS := 128

var _graphs := {}
var _templates := {}
var _curves: Dictionary[Layout.RoadCurve, Section] = {}
var _sections: Array[Dictionary] = []
var _pieces: Array[Dictionary] = []
var _joints := {}
var _posts := PackedVector3Array()


static func validate(row: Dictionary) -> bool:
	if not row.get("mode") in MODES or not row.get("points") is Array or row.points.size() < 2:
		return false
	if not row.get("loop", false) is bool or not row.get("name", "") is String or not row.get("id", "") is String:
		return false
	var count: Variant = row.get("count", 1)
	if not (count is float or count is int) or count < 1 or count > 64 or count != floorf(count):
		return false
	for anchor: Variant in row.points:
		if not anchor is Array or anchor.size() not in [2, 3]:
			return false
		for v: Variant in anchor:
			if not (v is float or v is int) or not is_finite(v):
				return false
	return true


## Fork the lookup tables for an editor tool on the same road revision.
## Tracks and completed graphs are immutable. Rebuild the small lists of
## poses, joints and stops so later edits can invalidate either side alone.
func preview(layout: Layout, objects: Array):
	var result := new()
	result._templates = _templates.duplicate()
	result._curves = _curves.duplicate()
	result.build(layout, objects)
	result._graphs = _graphs.duplicate()
	return result


func build(layout: Layout, objects: Array = []) -> void:
	_graphs.clear()
	_pieces = layout.pieces.duplicate()
	_sections.clear()
	_joints.clear()
	_posts.clear()
	# Only Layout can decide which sockets mate, including polarity, height
	# and the one-to-one pairing rule. A geometric crossing is never a joint.
	for j: Vector4i in layout.joints:
		var key := Vector2i(j.x, j.y)
		_joints[key] = key
		_joints[Vector2i(j.z, j.w)] = key
	# Alignment objects survive a move, but editing the curve replaces them.
	# Keep local tracks for exactly the curves still in this revision.
	var used: Dictionary[Layout.RoadCurve, Section] = {}
	for piece in layout.pieces:
		var section: Section
		if piece.id == "drawn":
			var curve := Layout.alignment(piece)
			section = _curves.get(curve)
			if not section:
				section = Section.new(piece)
			used[curve] = section
		else:
			if not _templates.has(piece.id):
				_templates[piece.id] = Section.new(piece)
			section = _templates[piece.id]
		_sections.append({"pose": piece.pose, "tracks": section.tracks})
	_curves = used
	for obj: Dictionary in objects:
		if obj.id == "juniper_stop_post":
			_posts.append(obj.pose.origin)


func prepare_routes(rows: Array) -> void:
	# Leave individual previews and small plans on the usual lazy path.
	if _sections.size() < PARALLEL_SECTIONS or _graphs.has("car") or _graphs.has("bus"):
		return
	if not Thread.is_main_thread() or OS.has_feature("web"):
		return
	var limit: int = ProjectSettings.get_setting("threading/worker_pool/max_threads", -1)
	var workers := OS.get_processor_count()
	if limit > 0:
		workers = mini(workers, limit)
	if workers < 4:
		return
	var needed := {}
	for row: Dictionary in rows:
		if not row.has("guideway") and not needed.has(row.get("mode")) and validate(row):
			needed[row.mode] = true
	if not needed.has("car") or not needed.has("bus"):
		return
	# Each worker owns a native A* and a fixed output slot. Only read the
	# local tracks and socket pairs. Publish both graphs after joining.
	var built: Array[Graph] = []
	built.resize(VEHICLE_MODES.size())
	var build_one := func(i: int) -> void:
		built[i] = Graph.new(VEHICLE_MODES[i], _sections, _joints, _posts)
	var group := WorkerThreadPool.add_group_task(build_one, VEHICLE_MODES.size(), 2)
	if needed.has("rail"):
		_graph("rail")
	# Walking needs the light survey, which can use its own workers.
	if workers >= 8 and needed.has("walk"):
		_graph("walk")
	WorkerThreadPool.wait_for_group_task_completion(group)
	for i in VEHICLE_MODES.size():
		if built[i]:
			_graphs[VEHICLE_MODES[i]] = built[i]


func _graph(mode: String) -> Graph:
	# A plan editor may only need one mode. Construct each native A* once,
	# reuse it for live previews, and discard it when the layout changes.
	if not _graphs.has(mode):
		var fixtures: Array[Dictionary] = []
		if mode == "walk":
			fixtures = Layout.RoadLights.placements(_pieces, Layout.routes_for)
		_graphs[mode] = Graph.new(mode, _sections, _joints, _posts, fixtures)
	return _graphs[mode]


func snap(mode: String, position: Vector3, radius := 10.0, flat := false) -> Dictionary:
	if mode not in MODES or not position.is_finite() or not is_finite(radius) or radius < 0:
		return {}
	return _graph(mode).snap(position, radius, flat)


func lines(mode: String) -> Array[PackedVector3Array]:
	if mode not in MODES:
		return []
	return _graph(mode).lines


func stations(mode: String) -> PackedVector3Array:
	if mode not in MODES:
		return PackedVector3Array()
	return _graph(mode).stations


func auto_routes(mode: String, count: int, seed_value := 1) -> Array[Dictionary]:
	if mode not in MODES or count <= 0:
		return []
	return _graph(mode).auto_routes(count, seed_value)


func circuits(mode: String, count: int, seed_value: int, parked: Array[AABB]) -> Array[Dictionary]:
	if mode not in ["car", "bus"] or count <= 0:
		return []
	return _graph(mode).circuits(count, seed_value, parked)


func resolve(row: Dictionary) -> Dictionary:
	if not validate(row):
		return Graph.failure(str(row.get("mode", "")), "Проверь вид движения и координаты маршрута.")
	return _graph(row.mode).resolve(row)
