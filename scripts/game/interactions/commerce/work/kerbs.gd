extends RefCounted

## Shared by dispatchers. Match a counter to a real car lane, then
## check room for this profile above the road and support under all tyres.
const Network := preload("res://scripts/mobility/route_network.gd")
const LOCAL_PIECES := 112
var graph: Network.Graph
var _room := PhysicsShapeQueryParameters3D.new()
var _size: Vector3


func _init(session: Node, center: Vector3, size: Vector3) -> void:
	_size = size
	var box := BoxShape3D.new()
	box.size = _size
	_room.shape = box
	# Traffic and the minimap may already have the directed car graph.
	# Its snap and resolve methods serialize native AStar queries.
	var nav = session.ui.minimap.navigation
	if nav._network and not nav.pending():
		graph = nav._network._graphs.get("car")
	if not graph and session.district.motion:
		graph = session.district.motion._plan.network._graphs.get("car")
	if not graph:
		graph = _local_graph(session.district.plan.layout, center)


## For a cold preview without traffic, bound the search to one neighbourhood.
## Reuse only actual Northspan joints, including their height and polarity.
static func _local_graph(layout: Network.Layout, center: Vector3) -> Network.Graph:
	var local := layout
	if layout.pieces.size() > LOCAL_PIECES:
		local = Network.Layout.new()
		var nearby := []
		for i in layout.pieces.size():
			var distance := center.distance_squared_to(layout.pieces[i].pose.origin)
			if distance < 320 * 320:
				nearby.append([distance, i])
		nearby.sort()
		var remap := {}
		for i in mini(nearby.size(), LOCAL_PIECES):
			var index: int = nearby[i][1]
			remap[index] = i
			local.pieces.append(layout.pieces[index])
		for joint in layout.joints:
			if remap.has(joint.x) and remap.has(joint.z):
				local.joints.append(Vector4i(remap[joint.x], joint.y, remap[joint.z], joint.w))
	var network := Network.new()
	network.build(local)
	return network._graph("car")


func find(shop: Dictionary, loading: bool, sidewalk := Callable(), driver: PhysicsBody3D = null,
		preferred := Vector3.INF) -> Dictionary:
	_room.exclude = [driver.get_rid()] if driver else []
	var feet: Vector3 = shop.approach
	var first := graph.snap(feet, 15, false)
	if first.is_empty():
		return {}
	var side := (feet - (first.point as Vector3)).slide(Vector3.UP).normalized()
	if side.is_zero_approx():
		return {}
	# A loading bay can face either way. For a cab the shop must be
	# to the right of a passenger looking down the street.
	var axis := Vector3.UP.cross(side) if sidewalk.is_valid() else side.cross(Vector3.UP)
	var space: PhysicsDirectSpaceState3D = shop.owner.get_world_3d().direct_space_state
	var shifts := [0, -5, 5, -10, 10]
	if preferred.distance_to(first.point) < 11.:
		shifts.push_front((preferred - first.point).dot(axis))
	for shift: float in shifts:
		var lane := graph.snap(first.point + axis * shift, 2.5, false)
		if lane.is_empty():
			continue
		var before := graph.snap(lane.point - axis * 4, 2, false)
		var after := graph.snap(lane.point + axis * 4, 2, false)
		if before.is_empty() or after.is_empty():
			continue
		var forward: Vector3 = (after.point - before.point).slide(Vector3.UP).normalized()
		if absf(forward.dot(axis)) < .92:
			continue
		# Match a Sunline's usual parked alignment on the outer lane.
		# The larger Suntrail needs room on both sides to unload.
		var offset := forward.cross(Vector3.UP) * .73 if sidewalk.is_valid() else side * .40
		var pose := Transform3D(Basis.looking_at(forward), lane.point + offset)
		if pose.origin.distance_to(feet) > 17.0 or not _fits(space, pose, loading):
			continue
		var ray := PhysicsRayQueryParameters3D.create(pose.origin + Vector3.UP * 1.12, feet + Vector3.UP * 1.12, 1)
		if not space.intersect_ray(ray).is_empty():
			continue
		var result := {"lane": lane.at, "at": pose.origin, "forward": forward}
		if sidewalk.is_valid():
			var feet_at: Vector3 = sidewalk.call(pose)
			if not feet_at.is_finite():
				continue
			result.feet = feet_at
		return result
	return {}


func _fits(space: PhysicsDirectSpaceState3D, pose: Transform3D, loading: bool) -> bool:
	# A car already at the issuing counter can carry this order. The receiver
	# needs an empty bay. Avoid bridges crossing the same plan coordinates.
	_room.collision_mask = 1 if loading else 3
	_room.transform = pose.translated_local(Vector3.UP * (_size.y * .5 + .18))
	if not space.intersect_shape(_room, 1).is_empty():
		return false
	for x in [-1, 1]:
		for z in [-1, 1]:
			var tyre := pose * Vector3(x * _size.x * .41, 0, z * _size.z * .39)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tyre + Vector3.UP * .32,
					tyre - Vector3.UP * .25, 1))
			if hit.is_empty() or hit.normal.y < .95 or absf(hit.position.y - tyre.y) > .10:
				return false
	return true
