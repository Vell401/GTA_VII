extends Node3D

## Side B, Marea. The session advances this controller only while playing.
const RouteNetwork := preload("res://scripts/mobility/route_network.gd")
const Cruiser := preload("res://scripts/game/jobs/patrol_car.gd")
const Witness := preload("res://scripts/game/jobs/patrol_witness.gd")
const WARNING := 6.0
const SEARCH := 5.5
const ARREST := 3.2
const CLOSE := 11.5
const BRAKE := 6.0

var _network: RouteNetwork
var _pickup: Vector3
var _witness := Witness.new()
var _car := Cruiser.new()
var _phase := "idle"
var _elapsed := 0.0
var _arrest := 0.0
var _lost := 0.0
var _gap := INF
var _last_seen: Vector3
var _speed := 0.0
var _ahead := PackedVector3Array()
var _remaining := 0.0


func _init() -> void:
	add_child(_witness)
	add_child(_car)


func configure(network: RouteNetwork, witness: Vector3, pickup: Vector3) -> void:
	stop()
	_network = network
	_pickup = pickup
	_witness.place(witness, pickup)


func standby(show_witness: bool) -> void:
	if _phase == "idle" and _witness.visible != show_witness:
		_witness.standby(show_witness)


func start() -> void:
	stop()
	_phase = "warning"
	_last_seen = _pickup
	_witness.call_patrol(0, _pickup)


func _exit_tree() -> void:
	stop()


func stop() -> void:
	_car.stop()
	_witness.standby(false)
	_phase = "idle"
	_elapsed = 0.0
	_arrest = 0.0
	_lost = 0.0
	_gap = INF
	_speed = 0.0
	_ahead.clear()
	_remaining = 0.0


func status() -> Dictionary:
	var title := ""
	var text := ""
	var progress := 0.0
	match _phase:
		"warning":
			title = "Тебя заметили  ·  %d с" % ceili(WARNING - _elapsed)
			text = "Свидетель вызывает патруль. Уходи от зала!"
			progress = _elapsed / WARNING
		"chase":
			title = "Погоня  ·  %d м" % roundi(_gap)
			text = "Оторвись или сверни за здание."
		"danger":
			title = "Задержание"
			text = "Патруль рядом. Уходи!"
			progress = _arrest / ARREST
		"search":
			title = "Тебя ищут"
			text = "Не попадайся на глаза ещё %d с." % ceili(SEARCH - _lost)
			progress = _lost / SEARCH
	return {"phase": _phase, "title": title, "text": text, "progress": clampf(progress, 0, 1),
			"at": _car.position if _car.visible else Vector3.INF}


func advance(delta: float, at: Vector3, vehicle: Node3D = null) -> String:
	if _phase == "idle" or not is_inside_tree() or not can_process():
		return ""
	if not is_finite(delta) or delta <= 0 or not at.is_finite():
		return ""
	if _phase == "warning":
		var wait := minf(delta, WARNING - _elapsed)
		_witness.call_patrol(wait, at)
		_elapsed += wait
		if _elapsed < WARNING - .00001:
			return ""
		delta -= wait
		_elapsed = 0.0
		_witness.set_physics_process(true)
		_dispatch(at)
		_phase = "search"
		_pursue(0.0, at, vehicle)
	while delta > 0.0:
		var dt := minf(delta, .1)
		delta -= dt
		_elapsed += dt
		_pursue(dt, at, vehicle)
		if _lost + .00001 >= SEARCH or _arrest + .00001 >= ARREST:
			var result := "caught" if _arrest + .00001 >= ARREST else "escaped"
			stop()
			return result
	return ""


func _dispatch(at: Vector3) -> void:
	if not _network:
		return
	# Approach on the westbound kerb lane outside the hall. A driver may
	# already be on the way east by the time the witness finishes the call.
	for offset in [56.0, 74.0]:
		var start := _network.snap("car", _pickup + Vector3.RIGHT * offset, 12.0)
		if start.is_empty() or at.distance_to(start.point) < 8.0:
			continue
		if _extend(start.point, Vector3.LEFT):
			_speed = 8.0
			_car.depart(start.point, start.point.direction_to(_ahead[0]))
			return


func _visible(at: Vector3, vehicle: Node3D) -> bool:
	if _gap > (78.0 if vehicle else 58.0):
		return false
	# A runner can double back past the car. It cannot spin around in place.
	if _gap > CLOSE and (at - _car.position).dot(-_car.basis.z) < -.3 * _gap:
		return false
	var omit: Array[RID] = [_car.get_rid()]
	if vehicle is CollisionObject3D:
		omit.append(vehicle.get_rid())
	var eye := _car.position + Vector3.UP * 1.24
	var aim := at + Vector3.UP * (1.05 if vehicle else 1.4)
	var query := PhysicsRayQueryParameters3D.create(to_global(eye), to_global(aim), 3, omit)
	var space := get_world_3d().direct_space_state
	if space.intersect_ray(query).is_empty():
		return true
	# Both seats have a view through the windscreen. A thin palm trunk
	# crossing the centre ray shouldn't look like a sudden escape.
	var seat := _car.basis.x * .39
	var shoulder := (aim - eye).cross(Vector3.UP).normalized() * .19
	for side in [-1, 1]:
		query.from = to_global(eye + seat * side)
		query.to = to_global(aim + shoulder * side)
		if space.intersect_ray(query).is_empty():
			return true
	return false


func _pursue(delta: float, at: Vector3, vehicle: Node3D) -> void:
	if not _car.visible:
		_lost += delta
		return
	_gap = _car.position.distance_to(at)
	var seen := _visible(at, vehicle)
	if seen:
		_last_seen = at
		_lost = 0.0
	else:
		_lost += delta
	var reach := 9.0 if vehicle else CLOSE
	var on_street := absf(_car.position.y - at.y) < 2.5
	if seen and on_street and _gap <= reach:
		_arrest += delta
		_phase = "danger"
	else:
		_arrest = maxf(0.0, _arrest - 2.0 * delta)
		# Don't flash a new HUD state for a passing palm trunk.
		_phase = "chase" if seen or (_phase != "search" and _lost < .35) else "search"
	var target_speed := 9.0
	if seen and on_street:
		# Pull up alongside the steps even when the target stands several
		# metres back from the kerb. Never leave the lane to close the gap.
		var lateral := absf(_car.basis.x.dot(at - _car.position))
		var stand_off := clampf(lateral + .5, 6.2, reach - .5)
		target_speed = minf(15.0 if vehicle else 10.5, sqrt(2 * BRAKE * maxf(0, _gap - stand_off)))
	_drive(delta, target_speed)


## Commit only the next stretch of directed street. Reconsider the last
## sighting at each extension, without snapping the moving car to a new lane.
## A lane change has no selectable anchors until it reaches its far end.
func _extend(origin: Vector3, heading: Vector3) -> bool:
	var goal := _network.snap("car", _last_seen, 22.0, true)
	if goal.is_empty() or origin.distance_to(goal.point) < 6.0 or (goal.point - origin).dot(heading) < -3.0:
		goal = _network.snap("car", origin + heading * 24.0, 18.0)
	if goal.is_empty():
		return false
	var route := _network.resolve({"mode": "car", "points": [[origin.x, origin.y, origin.z], goal.at]})
	if not route.ok or not origin.is_equal_approx(route.points[0]):
		return false
	for i in range(1, route.points.size()):
		var point: Vector3 = route.points[i]
		_remaining += origin.distance_to(point)
		_ahead.append(point)
		origin = point
		if _remaining >= 14.0 and not _network.snap("car", point, .01).is_empty():
			break
	return true


func _drive(delta: float, target_speed: float) -> void:
	if _remaining < 4.0:
		var tail := _ahead[-1] if not _ahead.is_empty() else _car.position
		if not _extend(tail, -_car.basis.z):
			target_speed = 0.0
	var braking := target_speed < _speed - .2 or target_speed < .5
	_speed = move_toward(_speed, target_speed, delta * (BRAKE if braking else 3.4))
	var travel := minf(_speed * delta, _remaining)
	var step := travel
	while step > 0 and not _ahead.is_empty():
		var distance := _car.position.distance_to(_ahead[0])
		_car.position = _car.position.move_toward(_ahead[0], step)
		if step < distance:
			break
		_ahead.remove_at(0)
		step -= distance
	_remaining = maxf(0.0, _remaining - travel)
	var steering := 0.0
	if travel > 0 and not _ahead.is_empty():
		var heading := _car.position.direction_to(_ahead[mini(1, _ahead.size() - 1)])
		var yaw := atan2(-heading.x, -heading.z)
		_car.rotation.y = rotate_toward(_car.rotation.y, yaw, travel * .22)
		var ahead := _car.position.direction_to(_ahead[mini(4, _ahead.size() - 1)])
		steering = clampf((-_car.basis.z).signed_angle_to(ahead, Vector3.UP), -.5, .5)
	var fade := smoothstep(.5, 1.0, maxf(_lost / SEARCH, _arrest / ARREST))
	_car.present(travel, steering, braking, _elapsed, fade)
