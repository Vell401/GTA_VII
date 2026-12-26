extends Node3D

const Document := preload("res://tools/city_editor/document.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const CityMotion := preload("res://scripts/mobility/city_motion.gd")
const BuildingLod := preload("res://scripts/game/session/building_lod.gd")
const Details := preload("res://scripts/game/session/block_details.gd")
const RoadLod := preload("res://scripts/game/session/road_lod.gd")
const DistrictGeometry := preload("res://scripts/game/session/district_geometry.gd")
const Walkers := preload("res://tools/city_editor/preview_walkers.gd")
const Shops := preload("res://tools/city_editor/storefront_preview.gd")
const Fleet := preload("res://scripts/game/session/fleet.gd")
const ParkedDetails := preload("res://scripts/game/cars/parked_details.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Spawns := preload("res://scripts/game/session/spawns.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Marea := preload("res://scripts/game/session/marea.gd")


## Keep Document's shared road, lighting and paving builders. Substitute
## drivers only in the private copy, after all support geometry exists.
class PlayPlan extends Document:
	var preview: Document
	var details: Details
	var _parking_boxes: Dictionary[String, Dictionary] = {}

	class ParkingSlot extends Node3D:
		pass

	# The road survey runs before the fleet has replaced the static cars.
	# Keep the original box and cache the bounds from one full GLB per model.
	func _parking_slot(id: String, scenes: Dictionary[String, PackedScene]) -> ParkingSlot:
		if not _parking_boxes.has(id):
			var sample := catalog.instantiate_object(id, true, scenes)
			if not sample:
				return null
			var box := Catalog.ParkedVehicle.staging_box(sample, id)
			if not box.is_empty():
				catalog.bounds(id, sample)
			_parking_boxes[id] = box
			sample.free()
		var box := _parking_boxes[id]
		if box.is_empty():
			return null
		var slot := ParkingSlot.new()
		Catalog._add_box(slot, "ParkedBody", box.size, box.center)
		return slot

	func _build_object(index: int, row: Dictionary, paths: Array[Dictionary],
			scenes: Dictionary[String, PackedScene], large: bool) -> Node3D:
		if details:
			var anchor: Node3D = details.place(row, _render_pose(row), scenes)
			if not anchor and catalog.entry(row.id).get("group") == "vehicle" \
					and not row.has("facade") and is_equal_approx(row.get("scale", 1.0), 1.0):
				anchor = _parking_slot(row.id, scenes)
				if anchor:
					anchor.transform = _render_pose(row)
			if anchor:
				anchor.name = _node_name("object", row.id, index)
				anchor.set_meta(&"editor_kind", "object")
				anchor.set_meta(&"editor_index", index)
				return anchor
		return super(index, row, paths, scenes, large)

	func _refresh_plantings() -> void:
		if not _planting_node and plantings.size() >= 512 and layout.pieces.size() >= RoadLod.LARGE_PLAN:
			_planting_node = Plantings.new()
			_content.add_child(_planting_node)
			_planting_node.prepare_stream(self, preview._planting_node if preview else null)
			return
		# Only the initial bind has an exact, suspended editor snapshot.
		# A plan loaded directly from disk still resolves all its own strokes.
		if preview and preview._planting_node and not _planting_node:
			_planting_node = preview._planting_node.play_copy()
			_content.add_child(_planting_node)
		else:
			super()

	func _build_paving(content: Node3D, paving: Array[Dictionary], paths: Array[Dictionary],
			surface_nodes: Array[Node3D]) -> void:
		if layout.pieces.size() >= RoadLod.LARGE_PLAN and paving.size() >= 512:
			DistrictGeometry.build_paving(self, content, paving, paths, surface_nodes)
		else:
			super(content, paving, paths, surface_nodes)

	func _paving_source(index: int, record: Dictionary) -> Paving.LawnSurface:
		# The editor owns the original slab. Only its immutable resources
		# can be shared while the new stage creates its own physics bodies.
		if not preview or index < 0 or index >= preview._surface_nodes.size():
			return null
		var source := preview.node_for("surface", index)
		if not is_instance_valid(source) or preview.surfaces[index] != record:
			return null
		return source as Paving.LawnSurface

	# Resolve cars in the private play copy so a driver can leave a parking
	# bay without modifying the section or creating a second parked mesh.
	func include_roadside_cars() -> void:
		for road in _road_nodes:
			for child in road.get_children():
				if child is Catalog.ParkedVehicle:
					objects.append({"id": child.model_id, "pose": road.transform * child.transform})
					_object_nodes.append(child)

	func fit_vehicle(index: int, vehicle: Node3D) -> void:
		var old := _object_nodes[index]
		vehicle.name = old.name
		old.free()
		_content.add_child(vehicle)
		_object_nodes[index] = vehicle


class Beam:
	var target: Node3D
	var mount: Transform3D
	var _scale: float
	var _traffic: CityMotion.Contacts

	func _init(car: Node3D, size: Vector3, side: int, traffic: CityMotion.Contacts = null) -> void:
		target = car
		_traffic = traffic
		var height := minf(size.y * .47, 1.12)
		# High coach lamps hit the road more directly than the low coupé.
		_scale = sqrt(clampf(.76 / height, .67, 1.4))
		mount = Transform3D(Basis(Vector3.RIGHT, -.065),
			Vector3(side * size.x * .32, height, -size.z * .5 - .02))

	func beam_scale() -> float:
		return _scale

	func road_limit(ray: PhysicsRayQueryParameters3D) -> float:
		if not is_instance_valid(target) or not target.is_inside_tree():
			return 40.0
		ray.exclude = [target.get_rid()]
		var sensor := Vector3(0, mount.origin.y, mount.origin.z + .08)
		var gap := _obstacle(ray, target.to_global(sensor))
		# Route cars have no physics nodes. The contact pass has already
		# culled the traffic to the player's immediate surroundings.
		if _traffic and not _traffic._local.is_empty():
			var local := target.global_transform.affine_inverse() * _traffic._world
			for body in _traffic._local:
				if body.pedestrian or not body.actor.active:
					continue
				var car := body.actor
				var offset := local * car.at - sensor
				if offset.z >= 0.0 or offset.y > .1 or offset.y < -car.height:
					continue
				var axis := (local.basis * car.forward).abs()
				var rear := -offset.z - car.half_length * axis.z - car.half_width * axis.x
				var side := absf(offset.x) - car.half_length * axis.x - car.half_width * axis.z
				if rear >= 0.0 and side <= minf(.58 + .09 * rear, 1.5):
					gap = minf(gap, rear)
		# Keep the obstacle in the soft end of the spot, leaving the road
		# in front of it lit. A free lane retains the full 40 metre throw.
		return minf(40.0, gap + minf(.08 * gap + .10, 1.0))

	func _obstacle(ray: PhysicsRayQueryParameters3D, start: Vector3) -> float:
		var center := _distance(ray, start)
		if center >= 39.0:
			# A vehicle just off-axis may still catch the core of one beam.
			return minf(_distance(ray, start, .58, .09), _distance(ray, start, -.58, -.09))
		# Require two hits for walls. Looking past a signpost must not
		# switch the pair off, or suddenly relight a wall behind the post.
		var right := _distance(ray, start, .58)
		if absf(right - center) <= 1.65:
			return center
		var left := _distance(ray, start, -.58)
		if absf(left - center) <= 1.65:
			return center
		return minf(left, right) if absf(left - right) <= 1.65 else 40.0

	func _distance(ray: PhysicsRayQueryParameters3D, start: Vector3, side := 0.0, spread := 0.0) -> float:
		var at := start + target.global_basis.x * side
		ray.from = at
		ray.to = at + (target.global_basis.x * spread - target.global_basis.z) * 40.0
		var hit := target.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y > .55:
			return 40.0 # The uphill road ahead is not an obstruction.
		if spread != 0.0 and not hit.collider is RigidBody3D:
			return 40.0
		# Use the nearest face of the oriented footprint. As the beam crosses
		# a bumper, a ladder or a recessed door, its range stays continuous.
		var car := hit.collider as Fleet.Car
		if car:
			var edge := car.to_local(start).abs() - car._rig.half_size
			return Vector2(maxf(edge.x, 0), maxf(edge.z, 0)).length() + .10
		return (at - hit.position).dot(target.global_basis.z)

	func headlight_pose() -> Transform3D:
		if is_instance_valid(target) and target.is_inside_tree():
			return target.global_transform * mount
		return Transform3D(Basis.IDENTITY, Vector3.DOWN * 1000)


var plan := PlayPlan.new()
var parked: Array[Node3D] = []
var spawns: Spawns
var home: Transform3D
var fixtures: Array[Dictionary]
var ground := Ground.new()
var motion: CityMotion
var headlight_selector := Callable()
var _transfers: Array[Dictionary] = []
var _player: Player
var _fleet: Fleet


func build(source: Document, fleet: Fleet, player: Player) -> Error:
	name = "District"
	_player = player
	_fleet = fleet
	if source == null:
		Marea.build(plan)
	else:
		plan.title = source.title
		plan.objects = source.objects.duplicate(true)
		plan.surfaces = source.surfaces.duplicate(true)
		plan.terrain = source.terrain.duplicate(true)
		plan.plantings = source.plantings.duplicate(true)
		plan.routes = source.routes.duplicate(true)
		plan.presentation = source.presentation.duplicate(true)
		plan.layout.pieces = source.layout.pieces.duplicate(true)
		for piece in plan.layout.pieces:
			piece.erase("_curve")
			piece.erase("_placement_geometry")
		plan.layout.rebuild_ports()
	add_child(ground)
	ground.material.set_shader_parameter("show_grid", false)
	ground.material.set_shader_parameter("coastal_ground", plan.presentation.get("coastal_ground", true))
	var basins := plan.harbor_poses()
	preload("res://locations/luma_bay/quay_paint.gd").refresh(ground, plan)
	ground.set_estates(plan.estate_poses())
	ground.refresh(plan.layout, basins, plan.terrain, source.preview_ground if source else null)
	# Ground assigns its shape after entering the tree. Empty plans need it
	# in the physics space before the first synchronous spawn query.
	for body: StaticBody3D in ground.find_children("GroundCollision", "StaticBody3D", true, false):
		body.force_update_transform()
	var large := plan.layout.pieces.size() >= RoadLod.LARGE_PLAN
	var buildings: BuildingLod
	if large and source and source.preview_buildings:
		buildings = source.preview_buildings.play_copy()
	else:
		buildings = BuildingLod.new(large)
	if large and plan.objects.size() >= Details.MIN_OBJECTS:
		plan.details = Details.new(plan.catalog, plan._facades, buildings)
		add_child(plan.details)
	plan.preview = source
	var error := plan.bind_stage(self)
	plan.preview = null
	if error:
		return error
	plan.include_roadside_cars()
	# The tyre-mark layer is optional. Bind its material during loading,
	# leaving zero visible strips until the very first skid. Creating the
	# shader in the wheel sampler can stall that physics tick for 25+ ms.
	var marks := get_node_or_null(^"SkidMarks") as MultiMeshInstance3D
	if marks and not marks.multimesh and marks.has_method(&"_start_batch"):
		marks.call(&"_start_batch")
	if large:
		var geometry := DistrictGeometry.new()
		geometry.prepare(plan)
		add_child(geometry)
		RoadLod.new().attach(plan, source)
	var stream_cars := large and plan.objects.size() >= 2048
	for i in plan.objects.size():
		var row := plan.objects[i]
		var instance := plan.node_for("object", i)
		if instance is Details.Anchor:
			continue
		Catalog.Streetscape.configure_game_object(instance, row.id, Catalog.PLANTS, large)
		if large and row.id in Catalog.PLANTS:
			Catalog.Streetscape.configure_large_plant(instance, Catalog.PLANTS[row.id])
		if plan.catalog.entry(row.id).get("group") == "architecture":
			buildings.attach(instance)
		elif large and Catalog.Streetscape.Furniture.Library.MODELS.has(row.id):
			buildings.attach_prop(instance)
		if not fleet.entries.has(row.id):
			continue
		var model := fleet.entries[row.id] as Dictionary
		if _drive_here(i, model, basins):
			var vehicle := fleet.create(row.id, row.pose, stream_cars)
			if large and vehicle is Fleet.Car:
				Catalog.ParkedVehicle.attach_distance(vehicle, row.id)
			if vehicle is Fleet.Boat:
				# Juniper's quay deck is higher above the water than the
				# marina pontoons. Sample the full step up to a raised berth.
				var doors: Array[Vector3] = vehicle.access_points()
				for d in doors.size():
					doors[d].y = 0.86
			plan.fit_vehicle(i, vehicle)
			parked.append(vehicle)
		elif not _add_transfer(i, model):
			return ERR_CANT_CREATE
	fixtures = Shops.fixtures(plan.objects)
	fixtures.append_array(Shops.fixtures(plan.layout.roadside_objects()))
	spawns = Spawns.new(get_world_3d(), plan, source == null, ground)
	home = spawns.pedestrian(parked, _transfers, source == null)
	if not home.origin.is_finite():
		return ERR_CANT_CREATE
	if stream_cars and not parked.is_empty():
		var details := ParkedDetails.new(parked, player.camera)
		add_child(details)
		details.update_at(home.origin, home.origin, true)
	process_priority = 100
	set_process(plan.details != null or plan._planting_node != null)
	if plan._planting_node:
		plan._planting_node.stream_at(home.origin, home.origin, true)
	if plan.details:
		plan.details.stream_at(home.origin, true)
	var walkers := Walkers.new()
	add_child(walkers)
	walkers.refresh(plan.presentation.get("walkers", []), player, player.camera,
			plan.traffic_seed, plan.traffic_variation)
	if walkers._crowd or not plan.routes.is_empty() or plan.presentation.get("traffic", false):
		motion = CityMotion.new()
		motion.name = "CityMotion"
		add_child(motion)
		var resolved: Array[Dictionary] = []
		if source and is_instance_valid(source.preview_motion):
			resolved = source.preview_motion.itineraries
		motion.enable_contacts(walkers._crowd)
		motion.refresh(plan, player.camera, player, resolved)
	return OK


func _process(_delta: float) -> void:
	var current := get_viewport().get_camera_3d()
	var active := is_instance_valid(_player) and _player.is_inside_tree()
	if not current and active:
		current = _player.camera
	if not is_instance_valid(current) or not current.is_inside_tree():
		return
	var eye := current.global_position
	if plan._planting_node:
		plan._planting_node.stream_at(eye, _player.global_position if active else eye)
	if plan.details:
		plan.details.stream_at(eye)


func headlight_candidates(eye: Vector3, focus: Vector3, distance: float, limit: int, daytime := false) -> Array:
	if not is_inside_tree() or limit <= 0:
		return []
	var lights := []
	var cars: Array = []
	if headlight_selector.is_valid():
		cars = headlight_selector.call(eye, distance, daytime)
	elif _player.vehicle is Fleet.Car and not daytime:
		cars.append(_player.vehicle)
	for car: Fleet.Car in cars:
		var size: Vector3 = _fleet.entries[car.get_meta(&"model_id")].bounds.size
		lights.append(Beam.new(car, size, -1, motion._contacts if motion else null))
		if lights.size() == limit:
			return lights
		lights.append(Beam.new(car, size, 1))
		if lights.size() == limit:
			return lights
	if motion and not daytime:
		lights.append_array(motion.headlight_candidates(eye, focus, distance, limit - lights.size()))
	return lights


func _drive_here(index: int, model: Dictionary, basins: Array[Transform3D]) -> bool:
	var row := plan.objects[index]
	if not is_equal_approx(row.get("scale", 1.0), 1.0) or model.group == "rail":
		return false
	var at: Vector3 = row.pose.origin
	if model.group == "vessel":
		for basin in basins:
			var local := basin.affine_inverse() * at
			if absf(local.y) < 0.15 and Geometry2D.is_point_in_polygon(Vector2(local.x, local.z),
					Catalog.HarborProfile.ring()):
				return true
		return false
	# A car or helicopter on a plinth can remain usable. A floating display
	# piece should instead offer a transfer to the street or the runway.
	var omit: Array[RID] = []
	for body: StaticBody3D in plan.node_for("object", index).find_children("*", "StaticBody3D", true, false):
		omit.append(body.get_rid())
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.15, at - Vector3.UP * 0.25, 1, omit)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.normal.y > 0.8


func _add_transfer(index: int, model: Dictionary) -> bool:
	var row := plan.objects[index]
	var original := plan.node_for("object", index)
	if original is PlayPlan.ParkingSlot:
		# Restore the complete catalog car for a floating display.
		var placement := plan._instantiate("object", index, row)
		if not placement:
			return false
		var order := original.get_index()
		plan.fit_vehicle(index, placement)
		plan._content.move_child(placement, order)
		# A later placement can query support before the first physics tick.
		var body := placement.get_node(^"ParkedBody") as StaticBody3D
		body.force_update_transform()
		original = placement
	var box: AABB = model.bounds
	var has_body := false
	for shape: CollisionShape3D in original.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as StaticBody3D
		if body and body.collision_layer & 3 and not shape.disabled:
			has_body = true
			break
	if not has_body:
		Catalog._add_box(original, "Body", box.size, box.get_center())
	var scale_factor := float(row.get("scale", 1.0))
	_transfers.append({"model": row.id, "pose": row.pose, "node": original,
		"box": AABB(box.position * scale_factor, box.size * scale_factor)})
	return true


func transfer_at(feet: Vector3) -> String:
	# Measure the nearest side, so a long train can be approached at either end.
	var best := ""
	var reach := 2.0
	for transfer in _transfers:
		var pose: Transform3D = transfer.pose
		var box: AABB = transfer.box
		var local := pose.affine_inverse() * (feet + Vector3.UP * 0.9)
		var nearest := local.clamp(box.position, box.end)
		var gap := nearest.distance_to(local)
		if gap >= reach:
			continue
		if gap > 0.01:
			var ray := PhysicsRayQueryParameters3D.create(pose * local, pose * nearest, 3)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and not transfer.node.is_ancestor_of(hit.collider):
				continue
		best = transfer.model
		reach = gap
	return best


func restore_parking() -> void:
	for vehicle in parked:
		vehicle.reset_at(vehicle.get_meta(&"spawn"))
		vehicle.force_update_transform()


func find_car(id: String) -> Node3D:
	for vehicle in parked:
		if vehicle.get_meta(&"model_id") == id:
			return vehicle
	return null
