extends RefCounted

## Sunline's right rear door, in metres relative to the chassis. A stop
## belongs on the adjacent raised pavement, including on an upper deck.
const Car := preload("res://scripts/game/cars/car.gd")
const UP := Vector3.UP
const DOOR_X := 1.42
const DOOR_Z := .98
const WIDTH := .36
const HEIGHT := 1.80
var _host: Node
var _space: PhysicsDirectSpaceState3D
var _room := PhysicsShapeQueryParameters3D.new()
var _ground := PhysicsRayQueryParameters3D.new()
var _live := false


func _init(session: Node) -> void:
	_host = session
	var capsule := CapsuleShape3D.new()
	capsule.radius = WIDTH
	capsule.height = HEIGHT
	_room.shape = capsule
	_ground.collision_mask = 1


## At planning time ignore passing traffic. Test the actual car, walkers
## and moving obstacles again immediately before either transfer.
func sample(pose: Transform3D, exclude: Car = null) -> Vector3:
	return _place(pose, exclude, Vector3.INF).get("feet", Vector3.INF)


func access(car: Car, waiting := Vector3.INF) -> Dictionary:
	if not is_instance_valid(car) or not car.is_inside_tree() or car.is_queued_for_deletion() \
			or car.get_meta(&"model_id", "") != "sunline_taxi" or car.get_world_3d() != _host.player.get_world_3d():
		return {}
	return _place(car.global_transform, car, waiting)


func _place(pose: Transform3D, exclude: Car, waiting: Vector3) -> Dictionary:
	if not pose.is_finite() or pose.basis.y.y < .88:
		return {}
	_space = _host.player.get_world_3d().direct_space_state
	_live = exclude != null
	_room.collision_mask = 1 | 2 | 4 if _live else 1
	_room.exclude = [exclude.get_rid()] if exclude else []
	var forward := -pose.basis.z.slide(UP).normalized()
	var right := forward.cross(UP)
	var panel := pose.origin - forward * DOOR_Z
	var street := _floor(panel)
	if not street.is_finite():
		return {}
	var door := _door(panel + right * DOOR_X, right, street)
	if not door.is_finite():
		return {}
	if waiting.is_finite():
		var gap := waiting - panel
		if gap.dot(right) < 1.30 or gap.dot(right) > 5.2 or waiting.distance_to(door) > 7.5 \
				or absf(_floor(waiting).y - waiting.y) > .055 \
				or not _kerb(waiting, street, forward, right) or not _passage(waiting, door):
			return {}
		return {"feet": waiting, "door": door, "away": Vector3.ZERO, "side": 1}
	# Stop at the first deep enough section of sidewalk. Do not send a
	# passenger across a second lane to make a distant pavement work.
	for reach: float in [2.16, 2.60, 3.04, 3.48, 3.92, 4.36]:
		var feet := _floor(panel + right * reach)
		if not _kerb(feet, street, forward, right) or not _passage(door, feet):
			continue
		for distance: float in [1.50, -1.50, .88, -.88]:
			var end := _floor(feet + forward * distance)
			if _kerb(end, street, forward, right) and _passage(feet, end):
				return {"feet": feet, "door": door, "away": end - feet, "side": 1}
	return {}


func _door(at: Vector3, right: Vector3, street: Vector3) -> Vector3:
	var door := _floor(at)
	if door.is_finite() and absf(door.y - street.y) <= .26 and _free(door):
		return door
	# A boot on the road can overlap the kerb, or the ray hit its bevel.
	# Move the last step a little, but never around an occupied doorway.
	var edge := _floor(at + right * .32)
	if not edge.is_finite() or edge.y - street.y < .075 or edge.y - street.y > .26:
		return Vector3.INF
	var over := Vector3(at.x, edge.y, at.z)
	if not _free(over):
		return Vector3.INF
	for shift: float in [-.08, .075, .15, .22]:
		var step := _floor(at + right * shift)
		var level := street.y if shift < 0. else edge.y
		if step.is_finite() and absf(step.y - level) < .055 and _free(step) and _passage(over, step):
			return step
	return Vector3.INF


func _floor(point: Vector3) -> Vector3:
	_ground.from = point + UP * .38
	_ground.to = point - UP * .35
	var hit := _space.intersect_ray(_ground)
	return hit.position if hit and hit.normal.y > .89 else Vector3.INF


func _kerb(feet: Vector3, street: Vector3, forward: Vector3, right: Vector3) -> bool:
	var rise := feet.y - street.y
	if not feet.is_finite() or rise < .075 or rise > .26:
		return false
	for direction in [forward, -forward, right, -right]:
		if absf(_floor(feet + direction * .27).y - feet.y) > .055:
			return false
	return _free(feet)


func _free(feet: Vector3) -> bool:
	_room.motion = Vector3.ZERO
	_room.transform.origin = feet + UP * .92
	return _space.intersect_shape(_room, 1).is_empty()


func _passage(start: Vector3, finish: Vector3) -> bool:
	var span := finish - start
	var steps := ceili(span.length() / .42)
	for i in range(1, steps):
		var floor_at := _floor(start.lerp(finish, float(i) / steps))
		if not floor_at.is_finite() or floor_at.y > maxf(start.y, finish.y) + .065 \
				or floor_at.y < minf(start.y, finish.y) - .065:
			return false
	# Sweep at the higher end of the step so a legal kerb is not a wall.
	_room.transform.origin = Vector3(start.x, maxf(start.y, finish.y) + .92, start.z)
	_room.motion = span.slide(UP)
	var travel := _space.cast_motion(_room)
	if travel.is_empty() or travel[0] < .999:
		return false
	if not _live:
		return true
	var motion = _host.district.motion
	if motion and motion._contacts:
		for body in motion._contacts._local:
			var actor = body.actor
			var at: Vector3 = motion.to_global(actor.at)
			if minf(start.y, finish.y) >= at.y + actor.height or maxf(start.y, finish.y) + HEIGHT <= at.y:
				continue
			var axis: Vector3 = (motion.global_basis * actor.forward).slide(UP).normalized()
			var local := Basis.IDENTITY if axis.is_zero_approx() else Basis.looking_at(axis).transposed()
			var edge := Vector3(actor.half_width + WIDTH, HEIGHT, actor.half_length + WIDTH)
			var occupied := AABB(-edge, Vector3(2. * edge.x, HEIGHT + actor.height, 2. * edge.z))
			if occupied.intersects_segment(local * (start - at), local * (finish - at)) != null:
				return false
	return true
