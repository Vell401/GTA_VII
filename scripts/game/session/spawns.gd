extends RefCounted

## Candidate poses come from authored route centrelines, including rotated
## sections, drawn roads and elevated decks. Actual support is sampled in the
## live physics world, including the tyres at all four corners of a car.
const Document := preload("res://tools/city_editor/document.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const FLOOR := 1
const OBSTACLES := 1 | 2
const MAREA_WALK := Vector3(-38.0, 0.15, -9.14)
const MAREA_DRIVE := Vector3(-39, 0, 1.82)

var _walk: Array[Transform3D] = []
var _lanes: Array[Transform3D] = []
var _viewpoints: Array[Transform3D] = []
var _world: World3D
var _center := Vector3.ZERO
var _limit := AABB()
var _minimum := 0.0
var _water: Array[Transform3D]
var _ground: Ground


func _init(world: World3D, plan: Document, starter: bool, ground: Ground) -> void:
	_world = world
	_ground = ground
	_water = plan.harbor_poses()
	if starter:
		_walk.append(_pose(MAREA_WALK, Vector3(1, 0, 0.33)))
		_lanes.append(_pose(MAREA_DRIVE, Vector3.RIGHT))
	for piece in plan.layout.pieces:
		_minimum = minf(_minimum, piece.pose.origin.y)
		for route: Dictionary in Layout.routes_for(piece):
			_add_route(piece.pose, route)
	if not starter:
		_read_start(plan.presentation.get("pedestrian_start"))
	for surface in plan.surfaces:
		_walk.append(surface.pose)
		_lanes.append(surface.pose)
		_minimum = minf(_minimum, surface.pose.origin.y)
	for row in plan.objects:
		if row.id in [Document.Catalog.FOOTHILLS_ID, Document.Catalog.WATER_ID]:
			continue
		var placement: Transform3D = row.pose
		_minimum = minf(_minimum, placement.origin.y)
		if _walk.is_empty():
			var front := placement.translated_local(Vector3.FORWARD * 8.0)
			_walk.append(_pose(front.origin, placement.basis.z))
		_limit = _limit.expand(placement.origin)
	_center = _walk[0].origin if not _walk.is_empty() else Vector3.ZERO
	_center.y = 0.0
	if _walk.is_empty() and not _water.is_empty():
		_center = _water[0] * Vector3(0, 0, -160)
		_center.y = 0.0
	elif _walk.is_empty():
		# A landscape may be the only authored feature, far from the world origin.
		for row in plan.terrain:
			if row.op == "roads":
				continue
			var anchor: Array = row.center if row.op == "flatten" else row.points[0]
			_center = Vector3(anchor[0], 0, anchor[1])
			break
	for tile in ground.get_children():
		if tile is MeshInstance3D and tile.has_node("GroundCollision"):
			_limit = _limit.merge(tile.global_transform * tile.get_aabb())
			_minimum = minf(_minimum, _limit.position.y)
	for candidate in _walk:
		_limit = _limit.expand(candidate.origin)
	_limit = _limit.expand(_center).grow(400.0)


## An authored starting view still goes through the normal ground, water
## and capsule tests. If the lot changes, fall back to the parked cars.
func _read_start(view: Variant) -> void:
	if not view is Dictionary:
		return
	for xyz in [view.get("at"), view.get("look_at")]:
		if not xyz is Array or xyz.size() != 3:
			return
		for v in xyz:
			if not (v is float or v is int) or not is_finite(v) or absf(v) > 13000:
				return
	var origin := Layout.point(view.at)
	var heading := (Layout.point(view.look_at) - origin).slide(Vector3.UP)
	if heading.is_zero_approx():
		return
	_viewpoints.append(_pose(origin, heading))
	# Prefer a nearby lane before considering building forecourts.
	_lanes.sort_custom(func(a: Transform3D, b: Transform3D):
		return a.origin.distance_squared_to(origin) < b.origin.distance_squared_to(origin))


func _add_route(pose: Transform3D, route: Dictionary) -> void:
	var points: Array = route.points
	if points.size() < 2:
		return
	var mid := floori(points.size() * 0.5)
	var a: Vector3 = pose * Layout.point(points[mid - 1])
	var b: Vector3 = pose * Layout.point(points[mid])
	var forward := (b - a).slide(Vector3.UP).normalized()
	if forward.is_zero_approx():
		return
	var center := a.lerp(b, 0.5)
	_minimum = minf(_minimum, center.y)
	if route.kind in ["path", "park"]:
		_walk.append(_pose(center, forward))
		return
	var right := forward.cross(Vector3.UP)
	for side: int in [1, -1]:
		var curb := float(route.half_width) - 1.2
		_walk.append(_pose(center + right * curb * side, forward * side))
		_lanes.append(_pose(center + right * 1.8 * side, forward * side))


static func _pose(at: Vector3, heading: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(heading.normalized()), at)


func out_of_bounds(at: Vector3) -> bool:
	return at.y < _minimum - 14.0 or at.y > _limit.end.y + 600.0 or not _limit.has_point(
		Vector3(at.x, 0, at.z)) or _submerged(at)


func _submerged(at: Vector3) -> bool:
	for water in _water:
		var local := water.affine_inverse() * at
		if local.y < -0.15 and Geometry2D.is_point_in_polygon(Vector2(local.x, local.z),
				Document.Catalog.HarborProfile.ring()):
			return true
	return false


func pedestrian(parked: Array[Node3D], transfers: Array[Dictionary], starter: bool) -> Transform3D:
	var options := _viewpoints.duplicate()
	if not starter:
		for vehicle in parked:
			for door: Vector3 in vehicle.access_points():
				options.append(_pose(vehicle.to_global(door), -vehicle.global_basis.z))
		for transfer in transfers:
			var bounds: AABB = transfer.box
			var pose: Transform3D = transfer.pose
			for side: int in [-1, 1]:
				var local := Vector3(bounds.get_center().x + (bounds.size.x * 0.5 + 1.0) * side,
					0, bounds.get_center().z)
				options.append(_pose(pose * local, -pose.basis.z))
	options.append_array(_walk)
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.36
	return _choose(options, capsule, [])


func car(size: Vector3, ignore: Node3D) -> Transform3D:
	var omit: Array[RID] = []
	if ignore is CollisionObject3D:
		omit.append(ignore.get_rid())
	var box := BoxShape3D.new()
	box.size = size + Vector3(0.35, 0.06, 0.8)
	return _choose(_lanes, box, omit)


func _choose(options: Array[Transform3D], shape: Shape3D, omit: Array[RID]) -> Transform3D:
	var room := PhysicsShapeQueryParameters3D.new()
	room.collision_mask = OBSTACLES
	room.exclude = omit
	room.shape = shape
	for pose in options:
		var site := _test(pose, room)
		if site.origin.is_finite():
			return site
	# Handles an empty plan, an isolated prop or a blocked first street.
	for radius: float in [0, 5, 12, 24, 50, 100, 200]:
		for i in (1 if radius == 0 else 12):
			var outward := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
			var point := _center + outward * radius
			point.y = _ground.height_at(point.x, point.z)
			var site := _test(_pose(point, -outward), room)
			if site.origin.is_finite():
				return site
	return Transform3D(Basis.IDENTITY, Vector3.INF)


func _test(pose: Transform3D, room: PhysicsShapeQueryParameters3D) -> Transform3D:
	var failed := Transform3D(Basis.IDENTITY, Vector3.INF)
	var hit := _support(pose.origin)
	if hit.is_empty() or hit.normal.y < 0.9 or _submerged(hit.position):
		return failed
	pose.origin = hit.position + Vector3.UP * 0.025
	var height := 1.8
	if room.shape is BoxShape3D:
		var size: Vector3 = room.shape.size
		height = size.y
		var forward := (-pose.basis.z).slide(hit.normal).normalized()
		pose.basis = Basis.looking_at(forward, hit.normal)
		for side in [-1, 1]:
			for end in [-1, 1]:
				var tyre := pose * Vector3(side * size.x * 0.38, 0, end * size.z * 0.34)
				var road := _support(tyre)
				if road.is_empty() or absf(road.position.y - tyre.y) > 0.11:
					return failed
	room.transform = pose.translated_local(Vector3.UP * (height * 0.5 + 0.015))
	if not _world.direct_space_state.intersect_shape(room, 1).is_empty():
		return failed
	return pose


func _support(at: Vector3) -> Dictionary:
	return _world.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.65, at - Vector3.UP, FLOOR))
