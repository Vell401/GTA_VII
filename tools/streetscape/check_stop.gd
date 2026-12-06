extends SceneTree

const City := preload("res://scenes/luma_bay.tscn")
const Terrain := preload("res://scripts/world/terrain.gd")
const Furniture := preload("res://scripts/streetscape/street_furniture.gd")
const Streaming := preload("res://scripts/world/city_streamer.gd")
const Waterfront := preload("res://scripts/districts/waterfront.gd")
const Streetscape := preload("res://scripts/streetscape/streetscape_builder.gd")

var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var city := City.instantiate()
	root.add_child(city)
	await physics_frame
	await physics_frame
	var streamer: Streaming = city._streamer
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var stop := Furniture.ASTER_STOP
	var at := Vector3(stop.x, Terrain.surface_at(stop.x, stop.y), stop.y)
	streamer.warm_at(at)
	var cell_id := Vector2i(floori(at.x / Streaming.CELL), floori(at.z / Streaming.CELL))
	var cell: Streaming.Cell = streamer._live[cell_id]
	var model_mesh: Mesh = null
	for batch: Streaming.Batch in cell.batches:
		for pose in batch.poses:
			if Vector2(pose.origin.x, pose.origin.z).distance_to(stop) < .02:
				model_mesh = batch.mesh
	var found := false
	for node in cell.root.get_children():
		if node is MultiMeshInstance3D and node.multimesh.mesh == model_mesh:
			found = true
	if not found:
		failures.append("Shelter was not streamed in")
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.80
	capsule.radius = .36
	var standing := PhysicsShapeQueryParameters3D.new()
	standing.shape = capsule
	var samples := PackedVector2Array()
	for z in range(-574, -546):
		samples.append(Vector2(111.0, z))
	# Approach the schedule through the open bay.
	for i in 12:
		samples.append(Vector2(lerpf(111.75, stop.x - .05, i / 11.0), stop.y - .9))
	var last_floor := INF
	for point in samples:
		var floor_y: float = city._surface_y(point, Terrain.surface_at(point.x, point.y) + .65)
		if not is_finite(floor_y) or absf(floor_y - Terrain.surface_at(point.x, point.y) - Furniture.WALK_LEVEL) > .09:
			failures.append("Pavement height at %s" % point)
			continue
		if absf(point.y - (stop.y - .9)) < .02 and point.x > 111.75 and absf(floor_y - last_floor) > .09:
			failures.append("Discontinuous boarding pad at %s" % point)
		standing.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, floor_y + .96, point.y))
		if not space.intersect_shape(standing, 1).is_empty():
			failures.append("Blocked capsule at %s" % point)
		last_floor = floor_y
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(.20, 1.6, .9), at + Vector3(1.15, 1.6, .9))
	var approach := Vector3(111.75, Terrain.surface_at(111.75, -565) + .28 + 1.65, -565)
	var shelter_pose := Transform3D(Basis(Vector3.UP, PI * .5), at + Vector3.UP * Furniture.WALK_LEVEL)
	for x: float in [.75, 1.14, 1.53]:
		var line := shelter_pose * Vector3(x, 1.63, .645)
		var view := space.intersect_ray(PhysicsRayQueryParameters3D.create(approach, line))
		if view.is_empty() or view.collider.get_meta("street_id", "") != "ocean_bus_shelter" or view.position.distance_to(line) > .20:
			failures.append("Street furniture blocks the timetable from the northern approach")
	for distant in [true, false]:
		streamer.warm_at(Vector3(1850, 60, 1370) if distant else at)
		if streamer._live.has(cell_id) == distant:
			failures.append("Incorrect cell residency after teleport")
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.collider.get_meta("street_id", "") != "ocean_bus_shelter":
			failures.append("Shelter back glass has no solid collision")
	var placed := {}
	for prop: Dictionary in city._layout.props:
		if Furniture.Library.MODELS.has(prop.kind):
			placed[prop.kind] = int(placed.get(prop.kind, 0)) + 1
	var other_stops := _check_other_stops(city, space, standing)
	var quay_samples := _check_quay(city, space, standing)
	var gate_samples := _check_house_gate(city, space, standing)
	var fixture_samples := _check_fixture_approaches(city, space, standing)
	var sources := Streetscape.street_lights(city._layout.props)
	var emitters := 0
	for light: Dictionary in sources:
		if light.has("range"):
			emitters += 1
	var expected_emitters := 0
	for id: String in Furniture.LOCAL_LIGHTS:
		expected_emitters += int(placed.get(id, 0))
	if emitters != expected_emitters:
		failures.append("Street emitter count differs from installed fixtures")
	print("STREET_STOP_CHECK ", JSON.stringify({"placed": placed,
			"capsule_samples": samples.size() + other_stops + quay_samples + gate_samples + fixture_samples,
			"new_light_sources": emitters, "errors": failures}))
	city.free()
	quit(0 if failures.is_empty() else 1)


func _check_fixture_approaches(city: Node, space: PhysicsDirectSpaceState3D, standing: PhysicsShapeQueryParameters3D) -> int:
	var count := 0
	for prop: Dictionary in city._layout.props:
		var id: String = prop.kind
		if id not in ["mission_signal_cabinet", "seacliff_storm_drain", "bayview_mailbox", "breakwater_lifebuoy",
				"linden_picnic_table", "seabright_charging_post"]:
			continue
		var at: Vector3 = prop.position
		var axes := Basis(Vector3.UP, float(prop.get("rotation", 0.0)))
		var facing := axes * Vector3.FORWARD
		if id == "seacliff_storm_drain":
			var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * .32, at - Vector3.UP * .18))
			var outside := at - facing * .74
			var asphalt: float = city._surface_y(Vector2(outside.x, outside.z), outside.y + .28)
			if top.is_empty() or top.collider.get_meta("street_id", "") != id:
				failures.append("Missing gutter grate at %s" % at)
			elif not is_finite(asphalt) or absf(top.position.y - asphalt) > .085:
				failures.append("Gutter grate is raised above traffic at %s" % at)
			continue
		var point := at + facing * 1.08
		if id == "linden_picnic_table":
			point = at + axes.x * 1.85
		var floor_y: float = city._surface_y(Vector2(point.x, point.z), at.y + .66)
		standing.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, floor_y + .96, point.z))
		if not is_finite(floor_y) or absf(floor_y - at.y) > .12 or not space.intersect_shape(standing, 1).is_empty():
			failures.append("Blocked approach in front of %s at %s" % [id, point])
		count += 1
	return count


func _check_other_stops(city: Node, space: PhysicsDirectSpaceState3D, standing: PhysicsShapeQueryParameters3D) -> int:
	var count := 0
	for prop: Dictionary in city._layout.props:
		if prop.kind != "ocean_bus_shelter" or absf(prop.position.x - Furniture.ASTER_STOP.x) < .02:
			continue
		var axes := Basis(Vector3.UP, prop.rotation)
		for i in 12:
			var point: Vector3 = prop.position + axes * Vector3(.9, 0, -3.70 + i * .35)
			var floor_y: float = city._surface_y(Vector2(point.x, point.z), point.y + .65)
			standing.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, floor_y + .96, point.z))
			if not is_finite(floor_y) or absf(floor_y - point.y) > .10 or not space.intersect_shape(standing, 1).is_empty():
				failures.append("Other shelter has a blocked entry at %s" % point)
			count += 1
	return count


func _check_house_gate(city: Node, space: PhysicsDirectSpaceState3D, standing: PhysicsShapeQueryParameters3D) -> int:
	if not Furniture.Library.MODELS.has("montara_picket_fence"):
		return 0
	var sides := [false, false]
	var center_x := -276.0
	for prop: Dictionary in city._layout.props:
		var at: Vector3 = prop.position
		if prop.kind != "montara_picket_fence" or absf(at.x - center_x) > 10 or absf(at.z - 49.0) > 2.5:
			continue
		var eye := at + Vector3.UP * .65
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye + Vector3.FORWARD, eye + Vector3.BACK))
		if not hit.is_empty() and hit.collider.get_meta("street_id", "") == prop.kind:
			sides[0 if at.x < center_x else 1] = true
	if not sides.all(func(flag: bool) -> bool: return flag):
		failures.append("Missing fence beside the residential gate")
	for i in 19:
		var point := Vector2(center_x, 46.5 + i * .61)
		var floor_y: float = city._surface_y(point, Terrain.surface_at(point.x, point.y) + .70)
		standing.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, floor_y + .96, point.y))
		var contacts := space.intersect_shape(standing, 1)
		if not is_finite(floor_y) or not contacts.is_empty():
			failures.append("Cottage approach at %s floor %s obstacle %s" %
					[point, floor_y, contacts[0].collider.name if not contacts.is_empty() else "missing ground"])
	return 19


func _check_quay(city: Node, space: PhysicsDirectSpaceState3D, standing: PhysicsShapeQueryParameters3D) -> int:
	var floor_y := Waterfront.quay_floor() + .045
	var streamer: Streaming = city._streamer
	streamer.warm_at(Vector3(1544, floor_y, -881.3))
	var count := 0
	for x in range(1527, 1579):
		var point := Vector2(x, -881.3)
		var height: float = city._surface_y(point, floor_y + .48)
		standing.transform = Transform3D(Basis.IDENTITY, Vector3(x, floor_y + .96, point.y))
		if absf(height - floor_y) > .09 or not space.intersect_shape(standing, 1).is_empty():
			failures.append("Blocked quay footpath at %d" % x)
		count += 1
	if Furniture.Library.MODELS.has("embarcadero_railing"):
		var step := float(Furniture.Library.MODELS.get("embarcadero_railing").snap_x)
		for i in 8:
			var start := Vector3(1530 + i * step, floor_y + .72, -880.6)
			var ray := PhysicsRayQueryParameters3D.create(start, start + Vector3.BACK * 1.30)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.collider.get_meta("street_id", "") != "embarcadero_railing":
				failures.append("Quay rail missing at %s" % start)
	if Furniture.Library.MODELS.has("harbor_removable_bollard"):
		for gate: Array in [[Vector2(1516.5, -849.5), Vector2.DOWN], [Vector2(1551.2, -830), Vector2.RIGHT]]:
			for i in range(-4, 5):
				var point: Vector2 = gate[0] + gate[1] * (.6 * i)
				var ground: float = city._surface_y(point, floor_y + .48)
				standing.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, ground + .96, point.y))
				if not is_finite(ground) or absf(ground - floor_y) > .09 or not space.intersect_shape(standing, 1).is_empty():
					failures.append("Blocked crossing between quay bollards at %s" % point)
				count += 1
	if Furniture.Library.MODELS.has("bayline_chainlink_fence"):
		for prop: Dictionary in city._layout.props:
			if prop.kind != "bayline_chainlink_fence":
				continue
			var eye: Vector3 = prop.position + Vector3.UP
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye + Vector3.FORWARD, eye + Vector3.BACK))
			if hit.is_empty() or hit.collider.get_meta("street_id", "") != prop.kind:
				failures.append("Missing service yard fence at %s" % eye)
		for i in range(-4, 5):
			var gap := Vector2(1618.7, -861.8 + .55 * i)
			var level: float = city._surface_y(gap, floor_y + .48)
			standing.transform = Transform3D(Basis.IDENTITY, Vector3(gap.x, level + .96, gap.y))
			if not is_finite(level) or not space.intersect_shape(standing, 1).is_empty():
				failures.append("Service yard gate blocked at %s" % gap)
			count += 1
	return count
