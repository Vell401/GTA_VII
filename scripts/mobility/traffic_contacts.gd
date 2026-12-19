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
const NO_NEIGHBOURS := []
const MIN_BACKGROUND_WALKERS := 64


## Only independent pedestrians outside the spatial grid enter this list.
## The worker sees route data and step lengths, never a scene or physics node.
class FreeWalk:
	var actors: Array[Actor] = []
	var steps := PackedFloat64Array()

	func run() -> void:
		for i in actors.size():
			actors[i].advance(steps[i], 0, NO_NEIGHBOURS)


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
	var release := 0.0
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
var _free_walk := FreeWalk.new()
var _walk_task := -1
var _parallel := OS.get_processor_count() >= 4


func _init(crowd: Promenade = null) -> void:
	_query.collision_mask = 1
	_floor.collision_mask = 1
	promenade = crowd
	if promenade:
		promenade.set_physics_process(false)
		promenade._controlled = true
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
	if not actor.physical or distance > 90.0 * 90.0:
		return false
	return actor.reaction != null or actor.deflection.slide(UP).length_squared() > .01 * .01 \
			or (_bodies.has(actor) and absf(_bodies[actor].yaw) > .01)


func index(city, occupied: Node3D, delta := 0.0, prepared: MotionStep = null) -> void:
	_world = city.global_transform
	_space = city.get_world_3d().direct_space_state
	_center = city._observer.at
	_frame += 1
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
		if background:
			_free_walk.actors.clear()
			_free_walk.steps.resize(promenade.walkers.size())
		for actor in promenade.walkers:
			actor.physical = near(actor)
			if actor.physical:
				city._insert(actor)
				_local_walkers.append(actor)
			elif background and (not prepared or not prepared.publish_walker(actor)):
				var pace := promenade.pace_for(actor)
				if pace > 0.0:
					_free_walk.steps[_free_walk.actors.size()] = 2.0 * delta * pace
					_free_walk.actors.append(actor)
		if background and not _free_walk.actors.is_empty():
			if _parallel and _free_walk.actors.size() >= MIN_BACKGROUND_WALKERS:
				_walk_task = WorkerThreadPool.add_task(_free_walk.run)
			else:
				_free_walk.run()


func advance(actor: Actor, delta: float, msec: int, neighbours: Array[Actor], pace := 1.0) -> void:
	if not _bodies.has(actor):
		_bodies[actor] = Body.new(actor, null)
	var body := _bodies[actor]
	body.frame = _frame
	body.origin = actor.at
	_local.append(body)
	if actor.reaction:
		actor.reaction.advance(delta)
		if not actor.reaction.active:
			actor.reaction = null
	var down := actor.reaction and actor.reaction.locked
	var odometer := actor.metres
	if not down and pace > 0.0:
		actor.advance(delta * pace, msec, neighbours)
	body.guide = actor.at
	body.release = maxf(0.0, body.release - delta)
	var step := body.drift * delta
	body.drift *= exp(-delta * (3.4 if body.pedestrian else 2.2))
	if body.release == 0.0 and not down:
		var recovery := actor.deflection.slide(UP)
		if recovery.length_squared() > .004 * .004:
			recovery *= 1.0 - exp(-delta * 2.6)
		step -= recovery.limit_length(delta * (1.1 if body.pedestrian else 1.9))
	if not body.pedestrian:
		body.yaw = clampf(body.yaw + body.spin * delta, -1.1, 1.1)
		body.spin *= exp(-delta * 3.2)
		if body.release == 0.0:
			body.yaw *= exp(-delta * 2.2)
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
		if actor.at.distance_squared_to(other.at) > radius * radius:
			continue
		if other.id == Actor.TRAIN:
			continue
		if other.active and (not _bodies.has(other) or _bodies[other].frame != _frame):
			continue
		_pairs.append(actor)
		_pairs.append(other)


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
		# Join in the same tick, before impact callbacks or pose uploads.
		if _walk_task != -1:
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
	# A second impact can compress the first contact in a queue. Only
	# relax the positions here. Never apply the same impulse twice.
	if collisions > 1:
		for i in range(_pairs.size() - 2, -1, -2):
			var a := _bodies[_pairs[i]]
			var b := _bodies[_pairs[i + 1]]
			if _contact.find(a.actor, b.actor, Vector3.ZERO):
				_separate(a, b, _contact.normal)
	for body in _local:
		var actor := body.actor
		if actor.at != body.guide or not actor.deflection.is_zero_approx():
			actor.displace(actor.at - body.guide)
			if not body.pedestrian:
				actor.forward = actor._axis.rotated(UP, body.yaw)
			_support(actor)


func _resolve(a: Body, b: Body) -> void:
	var point := _contact.point
	var n := _contact.normal
	var closing := (b.velocity_at(point) - a.velocity_at(point)).dot(n)
	var fresh: bool = _time - a.impacts.get(b.actor.get_instance_id(), -INF) > .18
	a.impacts[b.actor.get_instance_id()] = _time
	if closing > .02:
		var inverse := a.inverse_at(point, n) + b.inverse_at(point, n)
		var impulse := n * (closing * (1.10 if fresh else 1.0) / inverse)
		# A person struck by the front corner rolls aside, clearing the
		# bumper rather than being carried indefinitely in front of it.
		if fresh and a.pedestrian != b.pedestrian and closing > 1.0:
			var car := b.actor if a.pedestrian else a.actor
			if absf(n.dot(car.forward)) > .8:
				var side := n.cross(UP)
				var hand := 1.0 if side.dot(a.actor.at - b.actor.at) >= 0.0 else -1.0
				impulse += side * (hand * PERSON_MASS * minf(3.0, closing * .34))
		_impulse(a, impulse, point, fresh)
		_impulse(b, -impulse, point, fresh)
	_separate(a, b, n)


func _separate(a: Body, b: Body, n: Vector3) -> void:
	# Only NPCs and the character can be translated. The rigid chassis is
	# advanced by Godot, including its angular response to the same impulse.
	var depth := _contact.depth + .004
	var share := b.inv_mass / (a.inv_mass + b.inv_mass)
	var moved := _shift(b, -n * depth * share)
	var resolved := _shift(a, n * (depth + moved.dot(n)))
	var left := depth - (resolved - moved).dot(n)
	if left > .001:
		_shift(b, -n * left)


func _impulse(body: Body, impulse: Vector3, point: Vector3, fresh: bool) -> void:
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
			body.drift = body.velocity.limit_length(9.0)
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
