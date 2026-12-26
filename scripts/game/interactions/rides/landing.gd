extends RefCounted

## Metres from the Baylink model's two right-hand door centres. Find a
## raised, walkable kerb beside this particular lane, even under a bridge.
const Player := preload("res://scripts/game/player/player.gd")
const Stops := preload("res://scripts/game/interactions/rides/stops.gd")
const UP := Vector3.UP
const FRONT := 2.96
const MIDDLE := -.93
const REACH := 2.2
var _player: Player
var _motion: Stops.Motion
var _room := PhysicsShapeQueryParameters3D.new()


func _init(player: Player, motion: Stops.Motion) -> void:
	_player = player
	_motion = motion
	_room.shape = player._capsule.shape
	_room.collision_mask = 1 | 2 | 4
	_room.exclude = [player.get_rid()]


func find(stop: Stops.Stop, bus: Stops.Actor = null, boarding := false) -> Vector3:
	var at := stop.at
	var forward := stop.forward
	if bus:
		at = _motion.to_global(bus.at)
		forward = (_motion.global_basis * bus.forward).slide(UP).normalized()
		if forward.dot(stop.forward) < .96 or at.distance_squared_to(stop.at) > 1.0:
			return Vector3.INF
	var space := _player.get_world_3d().direct_space_state
	var front := boarding and (_player.global_position - at).dot(forward) > (FRONT + MIDDLE) * .5
	for shift: float in [0, -.62, .62]:
		for door: float in [FRONT, MIDDLE] if front else [MIDDLE, FRONT]:
			var centre := at + forward * door
			var street := _floor(space, centre)
			if not street.is_finite():
				continue
			var right := forward.cross(UP)
			for offset: float in [2.78, 3.38, 2.32]:
				var feet := _floor(space, centre + right * offset + forward * shift)
				var rise := feet.y - street.y
				if not feet.is_finite() or rise < .075 or rise > .26:
					continue
				if not _clear(space, feet, centre + right, forward, right):
					continue
				if bus and (_occupied(feet, bus) or (boarding and not can_board(feet))):
					continue
				return feet + UP * .018
	return Vector3.INF


static func _floor(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + UP * .39, at - UP * .29, 1)
	var hit := space.intersect_ray(ray)
	return hit.position if hit and hit.normal.y > .89 else Vector3.INF


func _clear(space: PhysicsDirectSpaceState3D, feet: Vector3, door: Vector3,
		forward: Vector3, right: Vector3) -> bool:
	_room.transform.origin = feet + UP * .918
	if not space.intersect_shape(_room, 1).is_empty():
		return false
	for side: Vector3 in [forward, -forward, right, -right]:
		var support := _floor(space, feet + side * .23)
		if absf(support.y - feet.y) > .055:
			return false
	var ray := PhysicsRayQueryParameters3D.create(door + UP, feet + UP, _room.collision_mask, _room.exclude)
	ray.hit_from_inside = true
	return space.intersect_ray(ray).is_empty()


func can_board(feet: Vector3) -> bool:
	var start := _player.global_position
	if not feet.is_finite() or start.distance_squared_to(feet) > REACH * REACH or absf(start.y - feet.y) > .22:
		return false
	var pose := _player.global_transform
	pose.origin.y = maxf(start.y, feet.y) + .035
	return not _player.test_move(pose, (feet - start).slide(UP))


func _occupied(feet: Vector3, bus: Stops.Actor) -> bool:
	# Traffic bodies are outside Godot's broad phase. Test both moving
	# pedestrians and nearby vehicles, including a parked queue in a bay.
	if _motion._contacts:
		for body in _motion._contacts._local:
			var actor: Stops.Actor = body.actor
			if actor == bus:
				continue
			var delta := _motion.to_local(feet) - actor.at
			if delta.y >= actor.height or delta.y <= -1.8:
				continue
			if absf(delta.dot(actor.forward)) < actor.half_length + .41 and \
					absf(delta.dot(actor.forward.cross(UP))) < actor.half_width + .41:
				return true
	return false
