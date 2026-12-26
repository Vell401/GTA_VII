extends RefCounted

## Live directions on one immutable play copy. Keep the 3D polyline for
## progress so reaching a bridge from below never skips to the upper deck.
const Network := preload("res://scripts/mobility/route_network.gd")
const Layout := Network.Layout
const RETRY_SECONDS := .45
const RESET_DISTANCE := 24.0

## Only the minimap writes these lookup tables. A play copy with no
## traffic can also defer building its lane network until the first pin.
## The light survey reads meshes and must run on the main thread.
class PlayRoutes extends Network:
	var _snapshot: Layout
	var _lights: Array[Dictionary] = []

	func _init(layout: Layout, prepared: Network, fixtures: Array[Dictionary]) -> void:
		if prepared:
			_graphs = prepared._graphs.duplicate()
			if _graphs.has("walk") and _graphs.has("car"):
				return
			_sections = prepared._sections.duplicate()
			_joints = prepared._joints.duplicate()
		if not _graphs.has("walk"):
			_lights = fixtures if not fixtures.is_empty() else Layout.RoadLights.placements(layout.pieces, Layout.routes_for)
		if not prepared:
			_snapshot = Layout.new()
			_snapshot.joints = layout.joints.duplicate()
			# Alignment may be added lazily to a piece. The worker must
			# never add a key to the original document's dictionary.
			for piece in layout.pieces:
				_snapshot.pieces.append(piece.duplicate())

	func _graph(mode: String) -> Graph:
		if _snapshot:
			build(_snapshot)
			_snapshot = null
			_pieces.clear()
			_templates.clear()
			_curves.clear()
		if mode == "walk" and not _graphs.has(mode):
			_graphs[mode] = Graph.new(mode, _sections, _joints, _posts, _lights)
			_lights = []
		var result := super(mode)
		if not _sections.is_empty() and _graphs.has("walk") and _graphs.has("car"):
			_sections.clear()
			_joints.clear()
		return result


## Read the result only after joining the worker. A second request can
## reuse even a newly built graph from a now obsolete destination.
class Search:
	var points := PackedVector3Array()
	var chain := PackedFloat32Array()
	var end_gap := 0.0

	func run(network: Network, mode: String, start: Vector3, end: Vector3, flat: bool) -> void:
		var graph := network._graph(mode)
		var begin := graph.snap(start, 12.0 if graph.mode == "walk" else 8.0, false)
		if begin.is_empty():
			return
		# Only a free click has no height. An entrance can be below a bridge.
		var finish := graph.snap(end, 18.0, flat)
		if finish.is_empty():
			return
		var route := graph.resolve({"mode": graph.mode, "points": [begin.at, finish.at]})
		if not route.ok:
			return
		points = route.points
		chain.resize(points.size())
		for i in range(1, points.size()):
			chain[i] = chain[i - 1] + points[i - 1].distance_to(points[i])
		end_gap = finish.distance


var points := PackedVector3Array()
var metres := 0.0
var mode := "walk"
var origin := Vector3.ZERO
var waypoint := Vector2.INF
var waypoint_title := ""
var objective := Vector3.INF
var caption := ""
var shift := Vector3.INF
var shift_caption := ""
var in_port := false
var mission: bool:
	get: return not in_port and objective.is_finite()
var on_shift: bool:
	get: return not in_port and shift.is_finite()
## Compare the resolved position, including its floor, before searching.
## Changing a label or updating a lower-priority pin costs no graph work.
var goal: Vector3:
	get:
		if mission:
			return objective
		if on_shift:
			return shift
		var pin := manual()
		return Vector3(pin.x, INF if in_port else _waypoint_y, pin.y)
var destination: Vector2:
	get: return _xz(goal)

var _network: Network
var _layout: Layout
var _port_pin := Vector2.INF
var _waypoint_y := INF
var _last_search := Vector3.INF
var _retry := 0.0
var _chain := PackedFloat32Array()
var _index := 0
var _projected := Vector3.ZERO
var _end_gap := 0.0
var _background := false
var _task := -1
var _search: Search
var _superseded := false


func _init(layout: Layout, start: Vector3, network: Network = null, background := false,
		fixtures: Array[Dictionary] = []) -> void:
	_layout = layout
	origin = start
	_background = background and layout.pieces.size() >= Network.PARALLEL_SECTIONS and not OS.has_feature("web")
	_network = PlayRoutes.new(layout, network, fixtures) if _background else network


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func manual() -> Vector2:
	return _port_pin if in_port else waypoint


func replaces_pin(at: Vector3) -> bool:
	var pin := manual()
	return pin.is_finite() and (pin.distance_squared_to(_xz(at)) > .01 or (
			not in_port and is_finite(_waypoint_y) and absf(_waypoint_y - at.y) > .1))


func set_waypoint(at: Vector2, height := INF, title := "") -> void:
	var previous := goal
	if in_port:
		_port_pin = at
	else:
		waypoint = at
		_waypoint_y = height
		waypoint_title = title
	if previous != goal:
		_replan()


func set_objective(at: Vector3, text: String) -> void:
	var previous := goal
	caption = text
	objective = at
	if previous != goal:
		_replan()


func set_shift(at: Vector3, text: String) -> void:
	var previous := goal
	shift_caption = text
	shift = at
	if previous != goal:
		_replan()


func track(at: Vector3, kind: String, port: bool, delta: float) -> bool:
	var changed := kind != mode or port != in_port
	if port != in_port:
		_port_pin = Vector2.INF
	mode = kind
	in_port = port
	var previous := origin
	origin = at
	if changed:
		_replan()
		return true
	if not destination.is_finite():
		return false
	if pending():
		if at.distance_squared_to(previous) >= RESET_DISTANCE * RESET_DISTANCE:
			_superseded = true
		metres = _direct()
		return at != previous
	_retry = maxf(0.0, _retry - delta)
	var travel := origin.distance_to(_last_search)
	if at == previous and (not points.is_empty() or _retry > 0.0 or travel < 1.0):
		return false
	if not points.is_empty() and _advance():
		return true
	# Do not display a stale line across the landscape while looking for
	# the next access point. Teleports and vehicle resets bypass the timer.
	points.clear()
	metres = _direct()
	if travel >= RESET_DISTANCE or (_retry <= 0.0 and travel >= 1.0):
		_replan()
	return true


func _direct() -> float:
	var end := goal
	return origin.distance_to(end) if end.is_finite() else _xz(origin).distance_to(_xz(end))


func _replan() -> void:
	points.clear()
	_chain.clear()
	_retry = RETRY_SECONDS
	_last_search = origin
	metres = _direct() if destination.is_finite() else 0.0
	# Don't queue every click or block on an obsolete path. Once it
	# finishes, only the most recent destination and mode will be used.
	if pending():
		_superseded = true
		return
	if in_port or mode not in ["car", "walk"] or not destination.is_finite() or _layout.pieces.is_empty():
		return
	if not _network:
		_network = Network.new()
		_network.build(_layout)
	var end := goal
	var flat := not is_finite(end.y)
	if flat:
		end.y = origin.y
	_search = Search.new()
	if _background:
		_task = WorkerThreadPool.add_task(_search.run.bind(_network, mode, origin, end, flat))
		if pending():
			return
	_search.run(_network, mode, origin, end, flat)
	_apply()


func pending() -> bool:
	return _task >= 0


func poll() -> bool:
	if not pending() or not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _superseded:
		_superseded = false
		_search = null
		_replan()
	else:
		_apply()
	return true


## Finish borrowing the editor's graph before returning to authoring.
func close() -> void:
	if pending():
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_superseded = false
		_search = null
		_last_search = Vector3.INF
		_retry = 0.0


func _apply() -> void:
	var result := _search
	_search = null
	if result.points.is_empty():
		return
	points = result.points
	_chain = result.chain
	_end_gap = result.end_gap
	_index = 0
	_projected = points[0]
	# While searching the player may have changed lanes or teleported.
	# Never publish a stale starting segment in the wrong street.
	if not _advance():
		points.clear()
		metres = _direct()
		_retry = 0.0


func _advance() -> bool:
	# Bounded projection window around the current segment. A kilometre
	# route costs as little per update as a stroll around the block.
	var best := INF
	var segment := _index
	var projected := _projected
	for i in range(maxi(0, _index - 5), mini(points.size() - 1, _index + 16)):
		var p := Geometry3D.get_closest_point_to_segment(origin, points[i], points[i + 1])
		var d := p.distance_squared_to(origin)
		if d < best and absf(p.y - origin.y) < 1.85:
			best = d
			segment = i
			projected = p
	# Detect an actual lane change, but allow a driver to drift within a lane.
	var tolerance := 3.2 if mode == "walk" else 2.4
	if segment == 0:
		tolerance = maxf(tolerance, _last_search.distance_to(points[0]) + .5)
	if best > tolerance * tolerance:
		return false
	_index = segment
	_projected = projected
	var left := _chain[-1] - _chain[segment] - points[segment].distance_to(projected)
	metres = sqrt(best) + left + _end_gap
	if left < 1.0 and _direct() <= _end_gap + 1.0:
		points.clear()
		metres = _direct()
	return true


## Project only the remaining, nearby part for the HUD. The expanded map
## keeps the complete remainder, even while the player pans ahead.
func trail(far: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	if points.is_empty():
		return line
	line.append(_xz(_projected))
	for i in range(_index + 1, points.size()):
		var p := _xz(points[i])
		if p.distance_squared_to(line[-1]) > .0001:
			line.append(p)
		if _chain[i] - _chain[_index] > far:
			break
	return line
