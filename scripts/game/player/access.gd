extends RefCounted

const REACH := 1.8
# All drivable road vehicles use unit scale. Include the Suntrail stairs,
# interior aisle and both Baylink doors in the coarse distance test.
const CAR_DOOR_RADIUS := 4.0
const CAR_RANGE_SQ := (CAR_DOOR_RADIUS + REACH) * (CAR_DOOR_RADIUS + REACH)
const WORLD := 1
const SOLIDS := WORLD | 2 | 4
const UP := Vector3.UP
const KERB_STEP := .45

var _body: CharacterBody3D
var _room := PhysicsShapeQueryParameters3D.new()
var _coach: PhysicsShapeQueryParameters3D


func _init(body: CharacterBody3D, capsule: CapsuleShape3D) -> void:
	_body = body
	_room.shape = capsule
	_room.collision_mask = SOLIDS
	_room.exclude = [body.get_rid()]


static func stopped(target: Node3D) -> bool:
	# Individual vehicles also check their landing gear, doors or mooring.
	return target.speed_kmh() <= 4.0 and target.can_exit()


func nearest() -> Dictionary:
	var best := {}
	var limit := REACH * REACH
	var origin := _body.global_position
	var world := _body.get_world_3d()
	for target: Node3D in _body.get_tree().get_nodes_in_group(&"game_transport"):
		# Read the current pose even if a parked car has been moved since
		# the last physics tick. Ships, trains and aircraft have longer hulls.
		if target is RigidBody3D and origin.distance_squared_to(target.global_position) > CAR_RANGE_SQ:
			continue
		if target.is_queued_for_deletion() or target.get_world_3d() != world:
			continue
		# Interior boarding is one-way. Exits and pedestrian spawns always use
		# an outside landing on a real road or pavement, never the cabin floor.
		if target.has_method(&"interior_access_points"):
			for point: Vector3 in target.interior_access_points():
				var inside := target.to_global(point)
				var gap := origin.distance_squared_to(inside)
				if gap < limit and stopped(target) and _in_aisle(target, inside):
					best = {"vehicle": target, "door": 0}
					limit = gap
		var doors: Array = target.access_points()
		for i in doors.size():
			var point := target.to_global(doors[i])
			if origin.distance_squared_to(point) > limit or not stopped(target):
				continue
			var feet := _landing(target, doors[i])
			if not feet.is_finite() or absf(feet.y - origin.y) > 0.6:
				continue
			var distance := origin.distance_squared_to(feet)
			if distance > limit:
				continue
			var start := origin + UP * 0.9
			var end := feet + UP * 0.9
			if distance > 0.001 and not _ray(start, end, SOLIDS).is_empty():
				continue
			best = {"vehicle": target, "door": i}
			limit = distance
	return best


func _in_aisle(target: Node3D, inside: Vector3) -> bool:
	var feet := _body.global_position
	var floor_hit := _ray(feet + UP * .2, feet - UP * .2, SOLIDS)
	if floor_hit.get("collider") != target or floor_hit.normal.y < .72:
		return false
	var chest := UP * .9
	return feet.distance_squared_to(inside) < .001 or _ray(feet + chest, inside + chest, SOLIDS).is_empty()


func exit_point(target: Node3D, preferred: int) -> Vector3:
	var doors: Array = target.access_points()
	for i in doors.size():
		var feet := _landing(target, doors[(i + preferred) % doors.size()])
		if feet.is_finite():
			return feet
	return Vector3.INF


func _landing(target: Node3D, door: Vector3, step_out := true) -> Vector3:
	# Only solid world geometry can support the player. A nearby vehicle
	# can obstruct an exit, but its roof can never act as a sidewalk.
	var point := target.to_global(door)
	var floor_hit := _ray(point + UP, point - UP, WORLD)
	if floor_hit.is_empty():
		return Vector3.INF
	var feet: Vector3 = floor_hit.position
	var steepest: Vector3 = floor_hit.normal
	# Avoid balancing on the very edge of a quay or on top of a railing.
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var sole := feet + side * 0.21
		var support := _ray(sole + UP * 0.23, sole - UP * 0.23, WORLD)
		if support.is_empty():
			return Vector3.INF
		if support.normal.y < steepest.y:
			steepest = support.normal
	if steepest.y < .72:
		return _past_kerb(target, door, feet, steepest) if step_out else Vector3.INF
	if not step_out and steepest.y < .96:
		return Vector3.INF
	var shape := _room.shape as CapsuleShape3D
	feet.y += shape.radius * (1.0 / floor_hit.normal.y - 1.0) + 0.018
	_room.transform.origin = feet + UP * (shape.height * 0.5)
	if not _body.get_world_3d().direct_space_state.intersect_shape(_room, 1).is_empty():
		return Vector3.INF
	# A narrow wall can fit between a free patch and the door itself.
	var inside := target.to_global(Vector3(0, door.y, door.z))
	inside.y = feet.y
	var barrier := _ray(feet + UP * 0.9, inside + UP * 0.9, SOLIDS)
	if not barrier.is_empty() and barrier.collider != target and not target.is_ancestor_of(barrier.collider):
		return Vector3.INF
	return feet


func _past_kerb(target: Node3D, door: Vector3, feet: Vector3, normal: Vector3) -> Vector3:
	# The Suntrail has just one door. A foot on the bevel can still reach
	# the level pavement one short step out, across a continuous low kerb.
	if normal.y < .64 or not target is RigidBody3D or target.get_meta(&"model_id", "") != "mesa_suntrail":
		return Vector3.INF
	var outside := (target.global_basis.x * signf(door.x)).slide(UP).normalized()
	if normal.dot(outside) > -.35:
		return Vector3.INF
	var landing := _landing(target, door + Vector3.RIGHT * signf(door.x) * KERB_STEP, false)
	if not landing.is_finite() or landing.y < feet.y or landing.y - feet.y > .20:
		return Vector3.INF
	for i in range(1, 5):
		var point := feet + outside * (KERB_STEP * i / 5.)
		var hit := _ray(point + UP * .2, point - UP * .04, WORLD)
		if hit.is_empty() or hit.normal.y < .64 or hit.position.y > landing.y:
			return Vector3.INF
	# Check the complete swept space of the door, steps and passenger.
	# A clear endpoint alone would allow crossing a low rail or thin wall.
	var span := absf(door.x) + KERB_STEP + (_room.shape as CapsuleShape3D).radius
	if not _coach:
		# The open Suntrail leaf sweeps past the forward jamb. Extend the
		# passenger clearance up to the header and towards that hinge.
		var shape := BoxShape3D.new()
		shape.size = Vector3(span, 2.64, 1.56)
		_coach = PhysicsShapeQueryParameters3D.new()
		_coach.shape = shape
		_coach.collision_mask = SOLIDS
	_coach.exclude = [_body.get_rid(), target.get_rid()]
	var frame := Basis(outside, UP, outside.cross(UP))
	var center := target.to_global(Vector3(0, door.y, door.z))
	center.y = landing.y + 1.32
	_coach.transform = Transform3D(frame, center + outside * (span * .5) - frame.z * .16)
	if not _body.get_world_3d().direct_space_state.intersect_shape(_coach, 1).is_empty():
		return Vector3.INF
	return landing


func _ray(start: Vector3, end: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, end, mask, _room.exclude)
	query.hit_from_inside = true
	return _body.get_world_3d().direct_space_state.intersect_ray(query)
