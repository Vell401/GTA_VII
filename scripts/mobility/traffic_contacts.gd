extends RefCounted

## Session-only contact pass. The route controller supplies intended travel,
## the existing spatial grid supplies neighbours. No per-actor physics nodes.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const MotionStep := preload("res://scripts/mobility/motion_step.gd")
const Contact := preload("res://scripts/mobility/traffic_contact.gd")
const Handling := preload("res://scripts/game/cars/handling.gd")
const Promenade := preload("res://tools/city_editor/preview_walkers.gd").Promenade
const UP := Vector3.UP
const RADIUS := 32.0
const PERSON_MASS := 78.0
const MIN_BACKGROUND_WALKERS := Promenade.GROUP_SIZE
const MIN_GROUP_WALKERS := 3 * MIN_BACKGROUND_WALKERS


class Body:
	var actor: Actor
	var live: PhysicsBody3D
	var pedestrian: bool
	var inv_mass := 0.0
	var inv_yaw := 0.0
	var velocity := Vector3.ZERO
	var drift := Vector3.ZERO
	var spin := 0.0
	var yaw := 0.0
	var guide: Vector3
	var origin: Vector3
	var constraint := Vector3.ZERO
	var touched := -1
	var release := 0.0
	var last_impact := -INF
	var frame := -1
	var impacts := {}

	func _init(participant: Actor, target: PhysicsBody3D) -> void:
		actor = participant
		live = target
		pedestrian = actor.mode == "walk" or actor.mode == "player"
		if pedestrian:
			inv_mass = 1.0 / PERSON_MASS
		elif live is RigidBody3D:
			inv_mass = 1.0 / live.mass
			if live.inertia.y > 0.0:
				inv_yaw = 1.0 / live.inertia.y
		elif actor.active:
			var tuning := Handling.new(actor.model)
			inv_mass = 1.0 / tuning.mass
			inv_yaw = 1.0 / tuning.inertia.y

	func velocity_at(point: Vector3) -> Vector3:
		return velocity + UP.cross(point - actor.at) * spin

	func inverse_at(point: Vector3, normal: Vector3) -> float:
		var arm := (point - actor.at).cross(normal).y
		return inv_mass + inv_yaw * arm * arm


var promenade: Promenade
var driver: Node3D
var _center: Vector3
var _world: Transform3D
var _space: PhysicsDirectSpaceState3D
var _frame := 0
var _time := 0.0
var _bodies: Dictionary[Actor, Body] = {}
var _local: Array[Body] = []
var _pairs: Array[Actor] = []
var _contact := Contact.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _floor := PhysicsRayQueryParameters3D.new()
var _shapes: Dictionary[String, Shape3D] = {}
var _loan: Actor
var _loan_car: RigidBody3D
var _local_walkers: Array[Actor] = []
var _free_walk: Promenade.Advance
var _walk_task := -1
# Free walks are updated in pairs of ticks. Record the first tick's
# actual duration and which walkers already spent it in contact.
var _pending_walk := 0.0
var _local_tick := PackedInt64Array()
var _parallel := OS.get_processor_count() >= 4
var _walk_workers := clampi(OS.get_processor_count() - 1, 2, 4)
var _listener: Actor
var _listen_until := 0.0


func _init(crowd: Promenade = null) -> void:
	_query.collision_mask = 1
	_floor.collision_mask = 1
	promenade = crowd
	if promenade:
		promenade.set_physics_process(false)
		promenade._controlled = true
		_free_walk = promenade._step
		_free_walk.actors = []
		_free_walk.pace.clear()
		_local_tick.resize(promenade.walkers.size())
		for actor in promenade.walkers:
			actor.active = true


func near(actor: Actor) -> bool:
	if actor.mode == "rail":
		return false
	# Keep a struck actor until the recovery is over, including when a
	# fast driver goes out of range while the pedestrian is still down.
	var radius := RADIUS + (8.0 if actor.physical else 0.0)
	var distance := actor.at.distance_squared_to(_center)
	if distance <= radius * radius:
		return true
	if not actor.physical:
		return false
	# A fast driver can cover 90 m before the walker is back on their
	# feet. Give the struck body time to rejoin without holding distant
	# actors indefinitely if their authored route runs into a wall.
	if distance > 90.0 * 90.0 and (not _bodies.has(actor) or _time - _bodies[actor].last_impact > 10.0):
		return false
	return actor.reaction != null or actor.deflection.slide(UP).length_squared() > .01 * .01 \
			or (_bodies.has(actor) and absf(_bodies[actor].yaw) > .01)


## A brief conversation holds the next voluntary step only. Never alter
## route dwell, turn-around, traffic lights or contact/impact handling.
func listen(actor: Actor, seconds: float) -> void:
	_listener = actor
	_listen_until = _time + clampf(seconds, 0.0, 4.0)


func index(city, occupied: Node3D, delta := 0.0, prepared: MotionStep = null) -> void:
	_world = city.global_transform
	_space = city.get_world_3d().direct_space_state
	_center = city._observer.at
	_frame += 1
	if _listener and (_time >= _listen_until or _listener.reaction or not near(_listener)):
		_listener = null
	_local.clear()
	_pairs.clear()
	for actor in _bodies.keys():
		if not near(actor) or _bodies[actor].frame < _frame - 1:
			actor.physical = false
			actor.at -= actor.deflection
			actor.deflection = Vector3.ZERO
			actor.reaction = null
			_bodies.erase(actor)
	# A car borrowed from the menu survives leaving its seat. Reuse its
	# footprint, but never index an occupied or plan-owned car twice.
	if occupied is RigidBody3D and occupied != driver and city._drivers.find_key(occupied) == null:
		_loan_car = occupied
		_loan = Actor.new()
		_loan.vehicle_size(city._observer.id)
	driver = occupied
	if is_instance_valid(_loan_car) and _loan_car != occupied and _loan_car.is_inside_tree():
		_loan.at = city.to_local(_loan_car.global_position)
		_loan.forward = -_loan_car.global_basis.z
		city._insert(_loan)
	if promenade:
		promenade._time += delta
		_local_walkers.clear()
		var background := delta > 0.0 and _frame % 2 == 0
		var elapsed := _pending_walk + delta
		var roster := promenade.walkers
		var schedule := promenade.distance_steps
		if schedule:
			# Flush the old intervals on a camera cut before prepare()
			# replaces the last recorded step with this tick.
			roster = schedule.roster(promenade, city._eye, _center, city._radius, elapsed if background else 0.0)
		if background:
			_free_walk.actors.clear()
			_free_walk.prepare(promenade, elapsed)
			if schedule:
				# Use the same contact candidates on both halves of a
				# walking step. All recovering actors are in this list.
				for candidate in schedule._local:
					candidate.physical = near(candidate)
		for actor in roster:
			var step := elapsed
			if schedule and background:
				step = schedule.interval(actor.number, step)
			else:
				actor.physical = near(actor)
			if actor.physical:
				# Finish the missed free tick before taking a single local step.
				if background and _pending_walk > 0.0 and _local_tick[actor.number] != _frame - 1:
					var pace := promenade.pace_at(actor, promenade._time - delta)
					if pace > 0.0:
						actor.advance(_pending_walk * pace, 0, MotionStep.NO_NEIGHBOURS)
				city._insert(actor)
				_local_walkers.append(actor)
			elif background and (not prepared or not prepared.publish_walker(actor)):
				# Leaving contact on the second tick must not repeat the first.
				_free_walk.intervals[actor.number] = delta if _local_tick[actor.number] == _frame - 1 else step
				_free_walk.actors.append(actor)
		_pending_walk = 0.0 if background else delta
		if background and not _free_walk.actors.is_empty():
			var pending := _free_walk.actors.size()
			if _parallel and pending >= MIN_GROUP_WALKERS:
				# Keep both lists fixed until solve joins the group. Each
				# range owns different walkers outside the local contact grid.
				var batches := ceili(float(pending) / MIN_BACKGROUND_WALKERS)
				_walk_task = WorkerThreadPool.add_group_task(_free_walk.run, batches, mini(batches, _walk_workers))
			elif _parallel and pending >= MIN_BACKGROUND_WALKERS:
				_walk_task = WorkerThreadPool.add_task(_free_walk.run)
			else:
				_free_walk.run()


func advance(actor: Actor, delta: float, msec: int, neighbours: Array[Actor], pace := 1.0) -> void:
	if not _bodies.has(actor):
		_bodies[actor] = Body.new(actor, null)
	var body := _bodies[actor]
	body.frame = _frame
	body.origin = actor.at
	body.constraint = Vector3.ZERO
	_local.append(body)
	if actor.reaction:
		actor.reaction.advance(delta)
		if not actor.reaction.active:
			actor.reaction = null
	var down := actor.reaction and actor.reaction.locked
	var odometer := actor.metres
	if actor == _listener:
		actor.speed = 0.0
	elif not down and pace > 0.0:
		actor.advance(delta * pace, msec, neighbours)
	body.guide = actor.at
	body.release = maxf(0.0, body.release - delta)
	var step := body.drift * delta
	var steer := 0.0
	body.drift *= exp(-delta * (3.4 if body.pedestrian else 2.2))
	if body.release == 0.0 and not down:
		var recovery := actor.deflection.slide(UP)
		if recovery.length_squared() > .004 * .004:
			recovery = _return_room(actor, neighbours, recovery)
			recovery *= 1.0 - exp(-delta * 2.6)
		recovery = recovery.limit_length(delta * (1.1 if body.pedestrian else 1.9))
		step -= recovery
		if not body.pedestrian and actor.speed > 1.0 and not recovery.is_zero_approx():
			steer = atan2(recovery.dot(actor._axis.cross(UP)), delta * maxf(5.0, actor.speed))
	if not body.pedestrian:
		body.yaw = clampf(body.yaw + body.spin * delta, -1.1, 1.1)
		body.spin *= exp(-delta * 3.2)
		if body.release == 0.0:
			body.yaw = lerpf(steer, body.yaw, exp(-delta * 2.2))
		actor.forward = actor._axis.rotated(UP, body.yaw)
	actor.at += step
	body.velocity = (actor.at - body.origin).slide(UP) / delta
	_clip(body, body.origin)
	if not down:
		actor.metres = odometer + actor.at.distance_to(body.origin)
	# A cheap enclosing radius first. For two NPCs only the second
	# participant to advance owns this pair, independent of route order.
	var reach := actor.half_length + .8
	for other in neighbours:
		var radius := reach + other.half_length
		if other.mode == "driver" or other == _loan:
			# Allow the fast chassis to have cleared a corner this tick.
			radius += 80.0 * delta
		if actor.at.distance_squared_to(other.at) > radius * radius:
			continue
		if other.id == Actor.TRAIN:
			continue
		if other.active and (not _bodies.has(other) or _bodies[other].frame != _frame):
			continue
		_pairs.append(actor)
		_pairs.append(other)


## A displaced car can continue past a blocked lane. Only use the strip
## which is already open between it and the route. If a car is still in
## front, the ordinary following and braking rules remain in charge.
static func _return_room(actor: Actor, neighbours: Array[Actor], recovery: Vector3) -> Vector3:
	var axis := actor._axis.slide(UP).normalized()
	var side := axis.cross(UP)
	var offset := recovery.dot(side)
	if absf(offset) < .01:
		return recovery
	side *= signf(offset)
	var free := absf(offset)
	var lookahead := minf(16.0, 1.0 + actor.speed * actor.speed / (2.0 * actor._brake))
	for other in neighbours:
		var relative := actor.at - other.at
		if relative.y >= other.height or relative.y <= -actor.height:
			continue
		var lateral := relative.dot(side)
		if lateral <= 0.0:
			continue
		var forward := other.forward.slide(UP).normalized()
		var ahead := -relative.dot(axis)
		var length := actor.half_length + Contact._extent(other, axis, forward) + .25
		if ahead < -length or ahead > length + lookahead:
			continue
		var width := actor.half_width + Contact._extent(other, side, forward)
		free = minf(free, maxf(0.0, lateral - width - .18))
		if free == 0.0:
			break
	return recovery + side * (free - absf(offset))


func _obstacle(city, actor: Actor, delta: float) -> Body:
	if not _bodies.has(actor):
		var target: PhysicsBody3D
		if actor == city._observer:
			target = city._player if actor.mode == "player" else city._player.vehicle
		elif actor == _loan:
			target = _loan_car
		else:
			target = city._drivers.get(actor)
		_bodies[actor] = Body.new(actor, target)
	var body := _bodies[actor]
	if body.frame != _frame:
		body.frame = _frame
		body.constraint = Vector3.ZERO
		if body.live is RigidBody3D:
			body.velocity = _world.basis.transposed() * body.live.linear_velocity
			body.spin = body.live.angular_velocity.y
		elif body.live is CharacterBody3D:
			body.velocity = _world.basis.transposed() * body.live.velocity
		body.velocity.y = 0.0
		body.origin = actor.at - body.velocity * delta
	return body


func solve(city, delta: float) -> void:
	_time += delta
	if promenade:
		for actor in _local_walkers:
			city._nearby(actor)
			advance(actor, delta, 0, city._near, promenade.pace_for(actor))
			_local_tick[actor.number] = _frame
		# Join in the same tick, before impact callbacks or pose uploads.
		if _walk_task != -1:
			if _free_walk.actors.size() >= MIN_GROUP_WALKERS:
				WorkerThreadPool.wait_for_group_task_completion(_walk_task)
			else:
				WorkerThreadPool.wait_for_task_completion(_walk_task)
			_walk_task = -1
	var collisions := 0
	for i in range(0, _pairs.size(), 2):
		var a := _bodies[_pairs[i]]
		var b := _obstacle(city, _pairs[i + 1], delta)
		var travel := ((a.actor.at - a.origin) - (b.actor.at - b.origin)).slide(UP)
		if _contact.find(a.actor, b.actor, travel):
			_resolve(a, b)
			collisions += 1
	# Even one hit can close the gap to a previously clear bumper. Visit
	# only contacts connected to the hit, in both possible route orders.
	if collisions > 0 and _pairs.size() > 2:
		for pass_index in 6:
			if not _relax(-2 if pass_index % 2 == 0 else 2):
				break
	for body in _local:
		var actor := body.actor
		if actor.at != body.guide or not actor.deflection.is_zero_approx():
			actor.displace(actor.at - body.guide)
			if not body.pedestrian:
				actor.forward = actor._axis.rotated(UP, body.yaw)
			_support(actor)


func _relax(stride: int) -> bool:
	var first := _pairs.size() - 2 if stride < 0 else 0
	var last := -1 if stride < 0 else _pairs.size()
	var compressed := false
	for i in range(first, last, stride):
		var a := _bodies[_pairs[i]]
		var b := _bodies[_pairs[i + 1]]
		if a.touched != _frame and b.touched != _frame:
			continue
		if _contact.find(a.actor, b.actor, Vector3.ZERO):
			compressed = compressed or _contact.depth > .003
			if a.impacts.get(b.actor.get_instance_id()) == _time:
				_separate(a, b, _contact.normal)
			else:
				_resolve(a, b)
	return compressed


func _resolve(a: Body, b: Body) -> void:
	var point := _contact.point
	var point_a := point + _contact.remaining
	var n := _contact.normal
	var closing := (b.velocity_at(point) - a.velocity_at(point_a)).dot(n)
	a.touched = _frame
	b.touched = _frame
	var fresh: bool = _time - a.impacts.get(b.actor.get_instance_id(), -INF) > .18
	a.impacts[b.actor.get_instance_id()] = _time
	if closing > .02:
		var inverse := a.inverse_at(point_a, n) + b.inverse_at(point, n)
		var impulse := n * (closing * (1.10 if fresh else 1.0) / inverse)
		# A person struck by the front corner rolls aside, clearing the
		# bumper rather than being carried indefinitely in front of it.
		if fresh and a.pedestrian != b.pedestrian and closing > 1.0:
			var car := b.actor if a.pedestrian else a.actor
			if absf(n.dot(car.forward)) > .8:
				var side := n.cross(UP)
				var hand := 1.0 if side.dot(a.actor.at - b.actor.at) >= 0.0 else -1.0
				impulse += side * (hand * PERSON_MASS * minf(6.5, closing * .50))
		_impulse(a, impulse, point_a, fresh, n)
		_impulse(b, -impulse, point, fresh, n)
	if _contact.depth > 0.0:
		_separate(a, b, n)


func _separate(a: Body, b: Body, n: Vector3) -> void:
	# Only NPCs and the character can be translated. The rigid chassis is
	# advanced by Godot, including its angular response to the same impulse.
	var depth := _contact.depth + .004
	# Propagate a fixed boundary down a straight queue. Splitting every
	# correction in half would push the preceding car back into the player.
	if b.live is RigidBody3D or b.inv_mass == 0.0 or b.constraint.dot(n) > .95:
		_push_against(a, b, n, depth)
		return
	if a.constraint.dot(n) < -.95:
		_push_against(b, a, -n, depth)
		return
	var share := b.inv_mass / (a.inv_mass + b.inv_mass)
	var moved := _shift(b, -n * depth * share)
	var resolved := _shift(a, n * (depth + moved.dot(n)))
	var left := depth - (resolved - moved).dot(n)
	if left > .001:
		_shift(b, -n * left)


func _push_against(body: Body, barrier: Body, n: Vector3, depth: float) -> void:
	body.constraint = n
	var left := depth - _shift(body, n * depth).dot(n)
	var actor := body.actor
	if left < .001 or body.pedestrian or is_zero_approx(body.yaw) or absf(actor._axis.dot(n)) > .25:
		return
	# Caught between the driver's flank and a wall. The body can still
	# straighten into the available slot even when it cannot translate.
	body.spin = 0.0
	body.yaw = move_toward(body.yaw, 0.0, left / actor.half_length)
	actor.forward = actor._axis.rotated(UP, body.yaw)
	if _contact.find(actor, barrier.actor, Vector3.ZERO):
		_shift(body, _contact.normal * (_contact.depth + .004))


func _impulse(body: Body, impulse: Vector3, point: Vector3, fresh: bool, normal: Vector3) -> void:
	var change := impulse * body.inv_mass
	body.velocity += change
	body.spin = clampf(body.spin + (point - body.actor.at).cross(impulse).y * body.inv_yaw, -3.2, 3.2)
	if body.live is RigidBody3D:
		if fresh and body.live.has_method(&"receive_traffic_impulse"):
			body.live.receive_traffic_impulse(_world.basis * impulse, _world * point)
		return
	if body.live is CharacterBody3D:
		if fresh and body.live.has_method(&"receive_traffic_impulse"):
			body.live.receive_traffic_impulse(_world.basis * change)
		return
	var actor := body.actor
	if not actor.active:
		return
	if body.pedestrian:
		if fresh and change.length_squared() >= .36:
			if not actor.reaction:
				actor.reaction = Actor.Reaction.new()
			actor.reaction.hit(change)
		if actor.reaction and actor.reaction.locked:
			actor.speed = 0.0
			# Limit the slide without squeezing out the sideways roll on
			# every tick that the bumper catches the falling walker.
			var roll := body.velocity.slide(normal).limit_length(7.0)
			var limit := sqrt(9.0 * 9.0 - roll.length_squared())
			body.drift = roll + normal * clampf(body.velocity.dot(normal), -limit, limit)
		else:
			body.drift = (body.drift + change).limit_length(5.0)
	else:
		var retained := clampf(change.dot(actor._axis), -actor.speed, maxf(0.0, actor.cruise - actor.speed))
		if actor.finished or actor.dwell > 0.0:
			retained = 0.0
		actor.speed += retained
		actor.braking = retained < 0.0
		body.drift = (body.drift + change - actor._axis * retained).slide(UP).limit_length(18.0)
	if fresh:
		body.release = .32
		body.last_impact = _time


func _shift(body: Body, move: Vector3) -> Vector3:
	var actor := body.actor
	var start := actor.at
	if body.live is CharacterBody3D and body.live.has_method(&"push_pedestrian"):
		actor.at += _world.basis.transposed() * body.live.push_pedestrian(_world.basis * move)
	elif actor.active:
		actor.at += move
		_clip(body, start)
	return actor.at - start


func _shape(actor: Actor) -> Shape3D:
	if not _shapes.has(actor.id):
		if actor.mode == "walk":
			var shape := CapsuleShape3D.new()
			shape.radius = actor.half_width
			shape.height = actor.height - .25
			_shapes[actor.id] = shape
		else:
			var shape := BoxShape3D.new()
			shape.size = Vector3(actor.half_width * 2.0, actor.height - .3, actor.half_length * 2.0)
			_shapes[actor.id] = shape
	return _shapes[actor.id]


## Short substeps keep a fast correction from hopping through a thin wall.
## Project penetration along the wall normal only. The lower clearance lets
## a foot or a bumper pass kerbs and shallow pavement seams.
func _clip(body: Body, start: Vector3) -> void:
	var actor := body.actor
	var motion := actor.at - start
	var steps := clampi(ceili(motion.length() / .24), 1, 24)
	var step := motion / steps
	var basis := Basis.IDENTITY if body.pedestrian else Basis.looking_at(actor.forward)
	var center := UP * ((actor.height + (.25 if body.pedestrian else .3)) * .5)
	_query.shape = _shape(actor)
	actor.at = start
	for i in steps:
		actor.at += step
		for pass_index in 3:
			_query.transform = _world * Transform3D(basis, actor.at + center)
			var hits := _space.collide_shape(_query, 8)
			if hits.is_empty():
				break
			var push := Vector3.ZERO
			for j in range(0, hits.size(), 2):
				var gap := hits[j + 1] - hits[j]
				if gap.y * gap.y < gap.length_squared() * .5 and gap.length_squared() > push.length_squared():
					push = gap
			if push.is_zero_approx():
				break
			var n := (_world.basis.transposed() * push.slide(UP)).normalized()
			actor.at += n * (push.length() + .002)
			if body.drift.dot(n) < 0.0:
				body.drift = body.drift.slide(n)
			if body.velocity.dot(n) < 0.0:
				body.velocity = body.velocity.slide(n)
			# Projecting the commanded speed anew on every tick would
			# brake an oblique slide to rest. Let the hull align with the
			# tangent and only arrest a genuinely head-on approach.
			var incidence := actor._axis.slide(UP).normalized().dot(n)
			if incidence < -.997:
				actor.speed = 0.0
				actor.braking = true
			elif not body.pedestrian and absf(incidence) <= .01:
				# A side blow into a parallel wall checks the yaw as well
				# as the lateral drift. Keep the wheels rolling along it.
				body.spin = -3.0 * body.yaw
			elif not body.pedestrian and incidence < -.01:
				var tangent := actor._axis.slide(UP).slide(n).normalized()
				var turn := actor.forward.signed_angle_to(tangent, UP)
				body.spin = move_toward(body.spin, clampf(3.0 * turn, -1.2, 1.2), .10)
				body.release = .12


func _support(actor: Actor) -> void:
	_floor.from = _world * (actor.at + UP * .31)
	_floor.to = _world * (actor.at - UP * .45)
	var hit := _space.intersect_ray(_floor)
	if not hit.is_empty() and hit.normal.y > .7:
		var y: float = (_world.affine_inverse() * hit.position).y
		actor.deflection.y += y - actor.at.y
		actor.at.y = y
