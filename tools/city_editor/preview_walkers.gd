extends Node3D

const Crowd := preload("res://scripts/life/pedestrians.gd")
const Plan := preload("res://scripts/mobility/traffic_plan.gd")
const Actor := Plan.Actor
const DistanceSteps := preload("res://scripts/mobility/distance_steps.gd")


## Marea and Juniper supply their own pavement centrelines. Reuse the
## route walkers' pace, path smoothing and drift without adding graph links.
class Promenade extends Crowd:
	const NO_NEIGHBOURS := []
	const GROUP_SIZE := 64

	# A missed editor prediction leaves the full crowd to update on this
	# tick. Each worker owns a disjoint range, with read-only path data.
	class Advance:
		var walkers: Array[Actor] = []
		var pace := PackedFloat64Array()
		var intervals := PackedFloat64Array()

		func run(batch: int) -> void:
			var first := batch * GROUP_SIZE
			for i in range(first, mini(walkers.size(), first + GROUP_SIZE)):
				var id := walkers[i].number
				if pace[id] > 0.0:
					walkers[i].advance(intervals[id] * pace[id], 0, NO_NEIGHBOURS)

	var walkers: Array[Actor] = []
	var variation: float
	var offsets := PackedVector3Array()
	var prepared_frame := -1
	var local_walkers: Array[Actor] = []
	var route_bounds: Array[Rect2] = []
	var route_ends := PackedInt32Array()
	var _window := Rect2()
	var _candidates := PackedInt32Array()
	var _step := Advance.new()
	var distance_steps: DistanceSteps.Walks
	var _workers := 0 if OS.has_feature("web") or OS.get_processor_count() < 4 else mini(4, OS.get_processor_count() - 1)

	func _advance_group(eye: Vector3, radius: float, step_time: float) -> void:
		_step.walkers = distance_steps.roster(self, eye, eye, radius, step_time) if distance_steps else walkers
		# Store by actor ID. The visible list can differ from this step's roster.
		_step.pace.resize(walkers.size())
		_step.intervals.resize(walkers.size())
		for actor in _step.walkers:
			var id := actor.number
			_step.pace[id] = pace_at(actor, _time)
			_step.intervals[id] = distance_steps.interval(id, step_time) if distance_steps else step_time
		var count := ceili(float(_step.walkers.size()) / GROUP_SIZE)
		if _workers > 0 and count > 1:
			var task := WorkerThreadPool.add_group_task(_step.run, count, mini(_workers, count))
			WorkerThreadPool.wait_for_group_task_completion(task)
		else:
			for i in count:
				_step.run(i)

	func pace_for(actor: Actor) -> float:
		return pace_at(actor, _time)

	func pace_at(actor: Actor, clock: float) -> float:
		var person := _people[actor.number]
		if actor.finished:
			return 1.0 - variation * .28 * person.pause / 25.0
		if person.pause < 6.0 * variation:
			# A few strollers linger, each on a different schedule.
			var cycle := fposmod(clock + person.phase * 4.0, 25.0 + person.pause)
			return 1.0 - smoothstep(9.55, 10.0, cycle) * (1.0 - smoothstep(12.0, 12.55, cycle))
		return 1.0

	func _select_routes(center: Vector2, radius: float) -> void:
		var view := Rect2(center, Vector2.ZERO).grow(radius)
		if not _window.encloses(view):
			# Reuse this superset for small camera movements. Every submitted
			# walker still gets the exact radius and LOD tests below.
			_window = view.grow(18.)
			_candidates.clear()
			var first := 0
			for i in route_bounds.size():
				if route_bounds[i].intersects(_window, true):
					for j in range(first, route_ends[i]):
						_candidates.append(j)
				first = route_ends[i]
		# A collision can carry someone outside the authored path. Include
		# even recovering walkers, in the original order for the pose budget.
		for actor in local_walkers:
			var slot := _candidates.bsearch(actor.number)
			if slot == _candidates.size() or _candidates[slot] != actor.number:
				_candidates.insert(slot, actor.number)

	func _draw_routes(eye: Vector3, radius: float, step_time: float) -> void:
		var radius_sq := radius * radius
		var center := Vector2(eye.x, eye.z)
		var distant := _batches.distant
		# After a prepared step, only visible walkers still need a pace for the animation.
		var advance_here := not _controlled and prepared_frame != _frame and step_time > 0.0
		var grouped := advance_here and (distance_steps != null or (walkers.size() >= GROUP_SIZE * 3 and _workers > 0))
		if grouped:
			_advance_group(eye, radius, step_time)
		# Cull only presentation work. A serial fallback also advances walkers
		# outside the camera, so it must visit every route.
		var filter := (not advance_here or grouped) and walkers.size() >= 128 and not route_bounds.is_empty()
		if filter:
			_select_routes(center, radius)
		for i in (_candidates.size() if filter else walkers.size()):
			var actor := walkers[_candidates[i] if filter else i]
			var pace := 1.0
			if advance_here and not grouped:
				pace = pace_at(actor, _time)
				if pace > 0.0:
					actor.advance(step_time * pace, 0, NO_NEIGHBOURS)
			var at := actor.at
			if Vector2(at.x, at.z).distance_squared_to(center) > radius_sq:
				continue
			if grouped:
				pace = _step.pace[actor.number]
			elif not advance_here:
				pace = pace_at(actor, _time)
			var heading := actor.walk_heading() if _controlled else actor.forward
			if actor.finished:
				heading = heading.rotated(Vector3.UP, PI * (1.0 - smoothstep(0.0, .5, actor.dwell)))
			_people[actor.number].submit(at, heading, actor.metres, actor.speed * pace,
					at.distance_squared_to(eye), _nearby, distant, actor.reaction)

	func _make_room(person: Walker, at: Vector3, right: Vector3, player: Vector3,
			space: PhysicsDirectSpaceState3D, step_time: float) -> Vector3:
		# Keep the existing floor and obstacle tests on these narrow paths.
		# A stop or about-turn must not rotate a sidestep around the walker.
		if person.detour == 0.0:
			offsets[person.index] = Vector3.ZERO
		if person.gait == 0.0:
			return at + offsets[person.index]
		person.detour = offsets[person.index].dot(right)
		var adjusted := super._make_room(person, at, right, player, space, step_time * person.gait)
		offsets[person.index] = adjusted - at
		return adjusted


var _specification: Array = []
var _seed := Plan.SEED
var _variation := Plan.VARIATION
var _crowd: Promenade


func refresh(specification: Array, walker: CharacterBody3D, camera: Camera3D,
		seed_value := Plan.SEED, variation := Plan.VARIATION) -> void:
	if _specification == specification and _seed == seed_value and _variation == variation:
		if is_instance_valid(_crowd):
			_crowd.explorer = walker
			_crowd._viewer = camera
		return
	_specification = specification.duplicate(true)
	_seed = seed_value
	_variation = variation
	if is_instance_valid(_crowd):
		_crowd.free()
		_crowd = null
	if specification.is_empty():
		return
	_crowd = Promenade.new()
	_crowd.variation = variation
	var routes: Array[Dictionary] = []
	var keys := PackedInt64Array()
	var duplicates := {}
	var rng := RandomNumberGenerator.new()
	for item: Dictionary in specification:
		var points := PackedVector3Array()
		for point: Array in item.points:
			points.append(Vector3(point[0], point[1], point[2]))
		var lane := float(item.get("lane", .35))
		var widths := PackedFloat32Array()
		widths.resize(points.size())
		widths.fill(lane)
		var line := {"mode": "walk", "loop": false, "points": points, "margins": widths,
				"signals": [], "stops": PackedFloat32Array()}
		var path := Actor.Course.new(line)
		var key := Plan.route_key(line)
		var copy: int = duplicates.get(key, 0)
		duplicates[key] = copy + 1
		var count := int(item.count)
		for i in count:
			var actor := Actor.new()
			actor.number = keys.size()
			actor.variant_key = hash([seed_value, "walkers", key, copy, i])
			rng.seed = hash([actor.variant_key, "motion"])
			actor.configure(path, rng, i, count, true, variation)
			_crowd.walkers.append(actor)
			keys.append(actor.variant_key)
		# The path can round corners and walkers can use the whole lane.
		var area := Rect2(Vector2(points[0].x, points[0].z), Vector2.ZERO)
		for point in points:
			area = area.expand(Vector2(point.x, point.z))
		_crowd.route_bounds.append(area.grow(absf(lane) + Actor.Course.BEND_REACH))
		_crowd.route_ends.append(_crowd.walkers.size())
		routes.append({"curve": null, "length": path.length, "count": count,
				"lane": lane, "workwear": item.get("workwear", false)})
	if keys.size() >= DistanceSteps.MIN_WALKERS:
		_crowd.distance_steps = DistanceSteps.Walks.new()
	_crowd.offsets.resize(keys.size())
	add_child(_crowd)
	_crowd.setup(routes, walker, Callable(), camera, seed_value, keys)
