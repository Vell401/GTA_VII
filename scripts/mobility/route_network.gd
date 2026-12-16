extends RefCounted

## Plan rows contain geographical anchors. AStar ids belong to one revision
## of the layout and never cross the document / runtime boundary.
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Section := preload("res://scripts/mobility/route_sections.gd")
const Graph := preload("res://scripts/mobility/route_graph.gd")
const MODES := ["walk", "car", "bus", "rail"]

var _graphs := {}
var _templates := {}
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
	for piece in layout.pieces:
		var section: Section
		if piece.id == "drawn":
			section = Section.new(piece)
		else:
			if not _templates.has(piece.id):
				_templates[piece.id] = Section.new(piece)
			section = _templates[piece.id]
		_sections.append({"pose": piece.pose, "tracks": section.tracks})
	for obj: Dictionary in objects:
		if obj.id == "juniper_stop_post":
			_posts.append(obj.pose.origin)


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
