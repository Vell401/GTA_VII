extends RefCounted

## Live directions on one immutable play copy. Keep the 3D polyline for
## progress so reaching a bridge from below never skips to the upper deck.
const Network := preload("res://scripts/mobility/route_network.gd")
const Layout := Network.Layout
const RETRY_SECONDS := .45

var points := PackedVector3Array()
var metres := 0.0
var mode := "walk"
var origin := Vector3.ZERO
var waypoint := Vector2.INF
var objective := Vector3.INF
var caption := ""
var in_port := false
var mission: bool:
	get: return not in_port and objective.is_finite()
var destination: Vector2:
	get: return _xz(objective) if mission else manual()

var _network: Network
var _layout: Layout
var _port_pin := Vector2.INF
var _last_search := Vector3.INF
var _retry := 0.0
var _chain := PackedFloat32Array()
var _index := 0
var _projected := Vector3.ZERO
var _end_gap := 0.0


func _init(layout: Layout, start: Vector3, network: Network = null) -> void:
	_layout = layout
	origin = start
	_network = network


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func manual() -> Vector2:
	return _port_pin if in_port else waypoint


func set_waypoint(at: Vector2) -> void:
	if in_port:
		_port_pin = at
	else:
		waypoint = at
	if not mission:
		_replan()


func set_objective(at: Vector3, text: String) -> void:
	caption = text
	if at == objective:
		return
	objective = at
	if not in_port:
		_replan()


func track(at: Vector3, kind: String, port: bool, delta: float) -> bool:
	var changed := kind != mode or port != in_port
	if port != in_port:
		_port_pin = Vector2.INF
	mode = kind
	in_port = port
	var previous := origin
	origin = at
	if not destination.is_finite():
		points.clear()
		metres = 0.0
		return changed
	if changed:
		_replan()
		return true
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
	if travel >= 24.0 or (_retry <= 0.0 and travel >= 1.0):
		_replan()
	return true


func _direct() -> float:
	return origin.distance_to(objective) if mission else _xz(origin).distance_to(destination)


func _replan() -> void:
	points.clear()
	_chain.clear()
	_retry = RETRY_SECONDS
	_last_search = origin
	metres = _direct() if destination.is_finite() else 0.0
	if in_port or mode.is_empty() or not destination.is_finite() or _layout.pieces.is_empty():
		return
	# Plans without background traffic may not own a graph. Defer creating
	# it until the player actually asks for a route; keep both modes cached.
	if not _network:
		_network = Network.new()
		_network.build(_layout)
	var begin := _network.snap(mode, origin, 12.0 if mode == "walk" else 8.0)
	if begin.is_empty():
		return
	var end := objective if mission else Vector3(destination.x, origin.y, destination.y)
	# A map click has no altitude. Keep a mission's explicit level, including
	# entrances at street height beneath an elevated road.
	var finish := _network.snap(mode, end, 18.0, not mission)
	if finish.is_empty():
		return
	var route := _network.resolve({"mode": mode, "points": [begin.at, finish.at]})
	if not route.ok:
		return
	points = route.points
	_chain.resize(points.size())
	for i in range(1, points.size()):
		_chain[i] = _chain[i - 1] + points[i - 1].distance_to(points[i])
	_end_gap = finish.distance
	_index = 0
	_projected = points[0]
	metres = begin.distance + route.length + _end_gap
	_advance()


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
