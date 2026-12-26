extends RefCounted

## Scheduling for large live plans. Nearby actors use their normal step.
## Hidden actors keep their places in the traffic grid and take turns
## consuming accumulated simulation time. Never slow the player or trains.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Lamps := Actor.Course.Lamps
const MIN_ROUTES := 384
const MIN_WALKERS := 512
const PERIOD := 5
const ROUTE_PAD := 170.0
# On island-scale plans step the outer band at 6 Hz, the middle at
# 12 Hz and all visible or interactive routes at 60 Hz. Shorter plans
# and slow ticks keep the original two bands.
const DENSE_ROUTES := 896
const FAR_PERIOD := PERIOD * 2
const FAR_PAD := 480.0
const FAR_LIMIT := .18
# Stop deferring *before* another tick at the current rate would exceed
# this interval. A rate change can still flush a longer, already owed step.
const DEFER_LIMIT := .10
const WATCH_MS := int(1000.0 * DEFER_LIMIT)

var _phase := 0
var _carry := PackedFloat64Array()
var steps := PackedFloat64Array()
## The local solver and route workers only need the slots due this tick.
## Deferred actors stay in the shared grid, with their current poses.
var due := PackedInt32Array()
var walkers := PackedInt32Array()
var _eye := Vector3.INF
var _radius := 0.0


## A skipped slot was hidden by at least ROUTE_PAD at the last tick.
## Keep space for its body. A cut can expose it between physics ticks,
## so use the full list until prepare() catches up, even on a cut back.
func can_filter_view(eye: Vector3, radius: float, count: int) -> bool:
	if steps.size() == count and _eye.distance_to(eye) + maxf(radius - _radius, 0.0) < ROUTE_PAD - 32.0:
		return true
	invalidate_view()
	return false


func invalidate_view() -> void:
	_eye = Vector3.INF


func prepare(routes: Array[Actor], eye: Vector3, radius: float, observer: Vector3,
		delta: float, msec: int = -1) -> void:
	due.clear()
	_eye = eye
	_radius = radius
	if _carry.size() != routes.size():
		# The walker batches use permanent slots, including absent walkers.
		walkers.resize(routes.size())
		var index := -1
		for i in routes.size():
			if routes[i].mode == "walk":
				index += 1
			walkers[i] = index
		_carry.clear()
		_carry.resize(routes.size())
		steps.resize(routes.size())
	var dense := routes.size() >= DENSE_ROUTES and delta * FAR_PERIOD <= FAR_LIMIT
	_phase = (_phase + 1) % FAR_PERIOD
	# A deferred step must not turn a green crossing into a full wait.
	# Check the closed side of the change when a hidden interval starts.
	var phase := msec % Lamps.HALF_CYCLE_MS
	var watch := int(1000.0 * FAR_LIMIT) if dense else WATCH_MS
	var check_time := -1
	if phase >= Lamps.GREEN_MS - watch and phase < Lamps.GREEN_MS:
		check_time = msec + watch
	elif phase >= Lamps.HALF_CYCLE_MS - watch:
		check_time = msec
	var full := (radius + ROUTE_PAD) * (radius + ROUTE_PAD)
	var middle := (radius + FAR_PAD) * (radius + FAR_PAD)
	for i in routes.size():
		var actor := routes[i]
		if actor.number != i:
			# Hand-built previews sometimes remove individual slots.
			steps.clear()
			due.clear()
			_carry.clear()
			return
		var step := delta
		# A camera cut between physics ticks can already have drawn the
		# old pose. Never apply the hidden interval to a visible car.
		if actor.active and not actor.physical and not actor.presented and actor.mode != "rail":
			step += _carry[i]
			var distance := actor.at.distance_squared_to(eye)
			if not actor.finished and actor.dwell <= 0.0 and distance > full:
				var player_sq := actor.at.distance_squared_to(observer)
				var far := dense and distance > middle and player_sq > FAR_PAD * FAR_PAD
				var period := FAR_PERIOD if far else PERIOD
				if player_sq > 100.0 * 100.0 and (i - _phase) % period != 0 \
						and step + delta <= (FAR_LIMIT if far else DEFER_LIMIT) \
						and (check_time < 0 or not _at_signal(actor, check_time)):
					_carry[i] = step
					steps[i] = 0.0
					continue
		# A teleport must not turn a remote interval into a long local
		# collision sweep or transfer time to a newly admitted actor.
		_carry[i] = 0.0
		steps[i] = step
		due.append(i)


func _at_signal(actor: Actor, msec: int) -> bool:
	# Flush stopped queues before green and let walkers use the last
	# green ticks of their crossing. Both read the same route signals.
	if not actor.path:
		return false
	var lines := actor.path.signals if actor.direction > 0 else actor.path.reverse_signals
	var approach := maxf(2.0, (actor.speed + 1.0) * FAR_LIMIT)
	return not lines.is_empty() and actor.path.red_light(actor.along, actor.direction, actor.half_length, msec) < approach


## Pavement walks are independent outside physical contact. Select whole
## routes so a person can enter the frame from either end. The contact
## area follows the observer even if the camera is far from the player.
class Walks:
	# Unlike road traffic, free walkers have no signals or neighbours
	# outside the contact area. Consume their travel at most .5 s apart.
	const INTERVAL := 12
	const MAX_WAIT := .5
	const PAD := 100.0
	const SHIFT := 40.0
	var _eye := Vector2.INF
	var _center := Vector2.INF
	var _radius := 0.0
	var _phase := 0
	var _clock := 0.0
	var _last := PackedFloat64Array()
	var _local: Array[Actor] = []
	var _slots: Array[Array] = []

	func _rebuild(crowd, eye: Vector2, center: Vector2, radius: float) -> void:
		_eye = eye
		_center = center
		_radius = radius
		# Camera motion and radius growth each get SHIFT. The local
		# solver admits at 32 m and retains to 40 m. Include a spare 8 m
		# beyond that and always keep displaced actors explicitly below.
		var reach := minf(radius + SHIFT, crowd.MAX_DRAW_RADIUS) + SHIFT
		var reach_sq := reach * reach
		var contact := Rect2(center, Vector2.ZERO).grow(SHIFT + 48.0)
		_slots.clear()
		_local.clear()
		var walkers: Array[Actor] = crowd.walkers
		var bounds: Array[Rect2] = crowd.route_bounds
		var ends: PackedInt32Array = crowd.route_ends
		if _last.size() != walkers.size():
			_last.resize(walkers.size())
			_last.fill(_clock)
		for i in INTERVAL:
			var list: Array[Actor] = []
			_slots.append(list)
		var first := 0
		for j in bounds.size():
			var area := bounds[j]
			var seen := eye.distance_squared_to(eye.clamp(area.position, area.end)) <= reach_sq
			var close := bounds[j].intersects(contact, true)
			for index in range(first, ends[j]):
				var actor := walkers[index]
				# A collision may have displaced a walker off the pavement.
				if actor.physical or close:
					_local.append(actor)
				if seen or actor.physical or close:
					# A live camera can arrive on a contact-only tick. Finish
					# missed free movement before entering the local solver.
					if crowd._controlled and _clock > _last[index]:
						crowd._step.move(actor, _clock - _last[index])
						_last[index] = _clock
					for slot in _slots:
						slot.append(actor)
				else:
					_slots[index % INTERVAL].append(actor)
			first = ends[j]

	func roster(crowd, eye: Vector3, observer: Vector3, radius: float, step: float) -> Array[Actor]:
		var pos := Vector2(eye.x, eye.z)
		var center := Vector2(observer.x, observer.z)
		radius = minf(radius, crowd.MAX_DRAW_RADIUS)
		if pos.distance_squared_to(_eye) > SHIFT * SHIFT or center.distance_squared_to(_center) > SHIFT * SHIFT \
				or radius > _radius + SHIFT or radius < _radius - PAD or _last.size() != crowd.walkers.size():
			_rebuild(crowd, pos, center, radius)
		if step <= 0.0:
			return _local
		_clock += step
		_phase = (_phase + 1) % INTERVAL
		return _slots[_phase] if step * INTERVAL <= MAX_WAIT else crowd.walkers

	func interval(index: int, step: float) -> float:
		var passed := _clock - _last[index]
		_last[index] = _clock
		return step if absf(passed - step) < 1e-8 else passed
