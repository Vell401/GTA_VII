extends Node3D

## A visual simulation in local city coordinates. Only the road network can
## supply paths. Its participants never enter picking, input or driving groups.
const Plan := preload("res://scripts/mobility/traffic_plan.gd")
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Course := preload("res://scripts/mobility/motion_path.gd")
const Crowd := preload("res://scripts/life/pedestrians.gd")
const Contacts := preload("res://scripts/mobility/traffic_contacts.gd")
const PreviewWalkers := preload("res://tools/city_editor/preview_walkers.gd")
const MotionStep := preload("res://scripts/mobility/motion_step.gd")
const DistanceSteps := preload("res://scripts/mobility/distance_steps.gd")
const RouteBatches := preload("res://scripts/mobility/route_batches.gd")
const Fleet := preload("res://scripts/mobility/traffic_fleet.gd")
const TrafficModels := preload("res://scripts/mobility/traffic_models.gd")
const Train := preload("res://scripts/mobility/line_train.gd")
const CAPACITY := {"walk": 320, "car": 896, "bus": 208, "rail": 8}
const PREVIEW_MIN_ACTORS := 48
const RANGE_MARGIN := 12.0

## Scene exports contain resolved paths, never AStar ids, transient agents,
## Resource refs to the document, or a dependency on an editor camera.
@export_storage var itineraries: Array[Dictionary] = []
@export_storage var parking: Array[Dictionary] = []
@export_storage var traffic_seed := Plan.SEED
@export_storage var traffic_variation := Plan.VARIATION

var actors: Array[Actor] = []
var _plan := Plan.new()
var _camera: Camera3D
var _player: CharacterBody3D
var _capsule: CollisionShape3D
var _crowd: Crowd
var _fleet: Fleet
var _trains: Dictionary[Actor, Train] = {}
var _parked: Array[Actor] = []
var _drivers: Dictionary[Actor, Node3D] = {}
var _parking_index: ParkingIndex
var _observer := Actor.new()
var _grid := MotionStep.Grid.new()
var _near := _grid.near
var _eye := Vector3.ZERO
var _radius := 0.0
var _contacts: Contacts
var _editor_walkers: PreviewWalkers
var _prediction: MotionStep
var _batches: RouteBatches
var _distance: DistanceSteps
var _prepare_delta := 0.0
var _prepare_camera := 0


func enable_editor_preview(walkers: PreviewWalkers) -> void:
	_stop_preview()
	if OS.get_processor_count() < 4:
		return
	_editor_walkers = walkers
	# Publish the next walk before Promenade draws this physics frame.
	process_physics_priority = -1


func _can_prepare() -> bool:
	# The prediction describes one uniform tick, not pending intervals.
	if _distance:
		return false
	if _contacts:
		if _contacts.promenade and _contacts.promenade.distance_steps:
			return false
		# A dense local crowd still needs the real physics space.
		return _contacts._parallel and actors.size() - _contacts._local.size() >= PREVIEW_MIN_ACTORS
	return is_instance_valid(_editor_walkers) and _editor_walkers.is_inside_tree() \
			and (not _editor_walkers._crowd or not _editor_walkers._crowd.distance_steps) \
			and actors.size() >= PREVIEW_MIN_ACTORS \
			and is_instance_valid(_capsule) and _capsule.disabled \
			and not _contacts and _drivers.is_empty()


func _stop_preview() -> void:
	_prepare_delta = 0.0
	if _prediction:
		_prediction.close()
		_prediction = null


func _notification(what: int) -> void:
	if what in [NOTIFICATION_DISABLED, NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE] and is_instance_valid(_fleet):
		_fleet.reset_samples()
	if what == NOTIFICATION_EXIT_TREE:
		_stop_preview()
	elif _prediction and (what == NOTIFICATION_DISABLED or what == NOTIFICATION_PAUSED):
		_prepare_delta = 0.0
		_prediction.close()


## The editor and exported previews have no live chassis or player.
func enable_contacts(promenade: Contacts.Promenade = null) -> void:
	_stop_preview()
	_contacts = Contacts.new(promenade)


static func export_routes(root: Node3D, doc) -> void:
	var motion := new()
	motion.name = "CityMotion"
	motion._read_plan(doc)
	root.add_child(motion)
	motion.owner = root


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if not itineraries.is_empty():
		_start()


## Report when the live nodes were replaced, including any station lamps.
func refresh(doc, camera: Camera3D, player: CharacterBody3D, resolved: Array[Dictionary] = []) -> bool:
	_camera = camera
	_player = player
	_capsule = null
	if is_instance_valid(player):
		for child in player.get_children():
			if child is CollisionShape3D:
				_capsule = child
				break
	if not _read_plan(doc, resolved):
		if _crowd:
			_crowd.explorer = player
		return false
	_clear()
	if is_inside_tree() and (not itineraries.is_empty() or (_contacts and _contacts.promenade)):
		_start(doc)
	return true


func preview_network(doc, stops: PackedVector3Array) -> Plan.Network:
	return _plan.preview_network(doc, stops)


func _read_plan(doc, resolved: Array[Dictionary] = []) -> bool:
	if not _plan.update(doc, resolved):
		return false
	itineraries = _plan.routes
	parking = _plan.parked
	traffic_seed = _plan.traffic_seed
	traffic_variation = _plan.traffic_variation
	return true


func _clear() -> void:
	_stop_preview()
	_batches = null
	_distance = null
	set_process(false)
	set_physics_process(false)
	for actor in actors:
		actor.active = false
	actors.clear()
	_trains.clear()
	_grid.cells.clear()
	_near.clear()
	_parked = []
	_drivers = {}
	_parking_index = null
	for child in get_children():
		child.free()
	_fleet = null
	_crowd = null


func _start(doc = null) -> void:
	var models := TrafficModels.for_seed(traffic_seed)
	for row in parking:
		var obstacle := Actor.new()
		obstacle.vehicle_size(row.id, row.scale)
		obstacle.at = row.pose.origin
		obstacle.forward = -row.pose.basis.z
		_parked.append(obstacle)
		if doc and row.index >= 0:
			var live: Node3D = doc.node_for("object", row.index)
			if live is RigidBody3D:
				_drivers[obstacle] = live
	if doc and _parked.size() >= ParkingIndex.MIN_CARS and not _drivers.is_empty():
		# The plan fixes membership until _clear(). Each body and actor
		# remains mutable, with transforms tracked by ParkingPoses.
		_parked.make_read_only()
		_drivers.make_read_only()
	var duplicates := {}
	var walker_keys := PackedInt64Array()
	var remaining := CAPACITY.duplicate()
	for route in itineraries:
		var course := Course.new(route)
		var count := mini(remaining[course.mode], int(route.get("count", 1)))
		if course.mode == "rail":
			var buffers := int(course.has_start_buffer) + int(course.has_end_buffer)
			var usable := course.length - buffers * Actor.BUFFER
			count = mini(count, floori(usable / (Actor.TRAIN_HALF * 2.0 + .6)))
		if count < 1 or course.length < .05:
			continue
		# Older exported scenes have no key yet. Identical trips may occur
		# more than once, particularly in a small automatic network.
		var key: int = route.variant_key if route.has("variant_key") else Plan.route_key(route)
		var copy: int = duplicates.get(key, 0)
		duplicates[key] = copy + 1
		for i in count:
			var actor := Actor.new()
			actor.variant_key = hash([traffic_seed, key, copy, i])
			if course.mode == "car":
				var model := hash([actor.variant_key, "make"]) % models.size()
				actor.vehicle_size(models[model])
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([actor.variant_key, "motion"])
			actor.configure(course, rng, i, count, route.get("automatic", false), traffic_variation)
			if actor.last <= actor.first:
				continue
			remaining[course.mode] -= 1
			actor.number = actors.size()
			actors.append(actor)
			if actor.mode == "walk":
				walker_keys.append(actor.variant_key)
			elif actor.mode in ["car", "bus"]:
				if not _fleet:
					_fleet = Fleet.new()
					_fleet.name = "Traffic"
					add_child(_fleet)
				_fleet.reserve(actor)
			elif actor.mode == "rail":
				# Prepare the carriages and destination panel off camera.
				# The first approach must not load a train in the physics tick.
				var train := Train.new()
				train.name = "OceanLine%d" % _trains.size()
				train.hide()
				add_child(train)
				train.follow(actor)
				_trains[actor] = train
	if actors.size() >= DistanceSteps.MIN_ROUTES:
		_distance = DistanceSteps.new()
	if _fleet:
		_fleet.prepare()
	if not walker_keys.is_empty():
		_crowd = Crowd.new()
		_crowd.name = "RouteWalkers"
		add_child(_crowd)
		_crowd.setup_controlled(walker_keys.size(), _player, traffic_seed, walker_keys)
	_view()
	_index()
	var placement := RandomNumberGenerator.new()
	for actor in actors:
		# Offset independent lines sharing the same lane. Participants that
		# cannot yet fit queue off stage until the origin clears.
		placement.seed = hash([actor.variant_key, "placement"])
		for attempt in 14:
			if _admit(actor):
				break
			actor.place(placement.randf_range(actor.first, actor.last))
			actor.dwell = 0.0
		if not actor.active:
			actor.place(actor.first)
	_draw(0.0)
	# Editor navigation finishes its orbit/zoom in the idle frame.
	process_priority = 1
	set_process(_fleet != null)
	set_physics_process(not actors.is_empty() or (_contacts and _contacts.promenade))


func _view() -> void:
	if not is_instance_valid(_camera) or not _camera.is_inside_tree():
		_camera = get_viewport().get_camera_3d()
	if _camera:
		_eye = to_local(_camera.global_position)
	_radius = clampf(245.0 + (_eye.y - 20.0) * 1.65, 245.0, 480.0)


## The live solver reads parking, the observer and local walkers, then
## moving routes in document order. Only rebuild a row when a route
## changes cell. Transient contacts and admissions last one tick.
class RouteCells:
	var cells: Dictionary[Vector2i, Array] = {}
	var _saved: Dictionary[Vector2i, Variant] = {}
	var _owners: Array[Actor] = []
	var _order: Dictionary[Actor, int] = {}
	var _keys: Array[Vector2i] = []
	var _active := PackedByteArray()

	func temporary(key: Vector2i) -> Array:
		if not _saved.has(key):
			_saved[key] = cells.get(key)
			cells[key] = cells[key].duplicate() if cells.has(key) else []
		return cells[key]

	func refresh(routes: Array[Actor], parked: Dictionary[Vector2i, Array],
			extras: Dictionary[Vector2i, Array], contacts: Contacts, center: Vector3) -> void:
		const CELL := MotionStep.Grid.CELL
		const CLOSE_SQ := Contacts.RADIUS * Contacts.RADIUS
		if _owners.is_empty() or _owners != routes:
			_owners.assign(routes)
			_order.clear()
			for i in routes.size():
				_order[routes[i]] = i
			_keys.resize(routes.size())
			_active.resize(routes.size())
			_active.fill(0)
			cells.assign(parked)
		else:
			for key: Vector2i in _saved:
				if _saved[key] == null:
					cells.erase(key)
				else:
					cells[key] = _saved[key]
		_saved.clear()
		for i in routes.size():
			var actor := routes[i]
			var point := actor.at
			if actor.active and contacts and (actor.physical or point.distance_squared_to(center) <= CLOSE_SQ):
				actor.physical = contacts.near(actor)
			var key := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
			if _active[i]:
				var old := _keys[i]
				if actor.active and old == key:
					continue
				cells[old].erase(actor)
				if cells[old].is_empty():
					cells.erase(old)
			_active[i] = int(actor.active)
			if not actor.active:
				continue
			_keys[i] = key
			if not cells.has(key):
				cells[key] = []
			elif is_same(cells[key], parked.get(key)):
				cells[key] = cells[key].duplicate()
			var row := cells[key]
			var slot := row.size()
			while slot > 0 and _order.get(row[slot - 1], -1) > i:
				slot -= 1
			row.insert(slot, actor)
		for key: Vector2i in extras:
			var row := temporary(key)
			var slot := parked[key].size() if parked.has(key) else 0
			for actor: Actor in extras[key]:
				row.insert(slot, actor)
				slot += 1


## Large plans reuse parked cell membership between moves.
class ParkingIndex:
	const Poses := preload("res://scripts/mobility/parking_poses.gd")
	var _poses: Poses
	var routes: RouteCells
	const MIN_CARS := 512
	var cells: Dictionary[Vector2i, Array] = {}
	var _owners: Array[Actor] = []
	var _links: Dictionary[Actor, Node3D] = {}
	var _moving: Array[Actor] = []
	var _targets: Array[Node3D] = []
	var _static: Array[Actor] = []
	var _points := PackedVector3Array()
	var _fixed := PackedVector3Array()
	var _occupied: Node3D

	func refresh(parked: Array[Actor], drivers: Dictionary[Actor, Node3D], occupied: Node3D,
			contacts: Contacts, inverse: Transform3D) -> void:
		# A live plan fixes the registration order and body bindings only.
		# For editable lists keep a separate snapshot so reorders and
		# replacement bodies are detected even when the sizes match.
		var rebuild := not _poses or parked != _owners or drivers != _links
		if rebuild:
			_owners = parked if parked.is_read_only() else parked.duplicate()
			_links = drivers if drivers.is_read_only() else drivers.duplicate()
			_moving = drivers.keys()
			_targets = drivers.values()
			_poses = Poses.new(_targets)
			_static.clear()
			_fixed.clear()
			for actor in parked:
				if not drivers.has(actor):
					_static.append(actor)
					_fixed.append(actor.at)
			_points.resize(_moving.size())
			_points.fill(Vector3.INF)
		if _occupied != occupied:
			_occupied = occupied
			rebuild = true
		for i in _static.size():
			var point := _static[i].at
			if point != _fixed[i]:
				_fixed[i] = point
				rebuild = true
		# Pose updates include a frozen chassis moved while paused.
		for i: int in _poses.changed(_targets, inverse):
			var car := _targets[i]
			var actor := _moving[i]
			if not is_instance_valid(car) or not car.is_inside_tree():
				if contacts:
					contacts._bodies.erase(actor)
				if _points[i].is_finite():
					_points[i] = Vector3.INF
					rebuild = true
				continue
			var pose := car.global_transform
			var point := inverse * pose.origin
			actor.forward = -pose.basis.z
			if actor.at != point:
				actor.at = point
			if _points[i] != point:
				if not rebuild and car != occupied and (not _points[i].is_finite() or
						MotionStep.Grid.cell(_points[i]) != MotionStep.Grid.cell(point)):
					rebuild = true
				_points[i] = point
		if not rebuild:
			return
		routes = null
		# Retain the original parking order, independent of dictionary
		# order. The occupied car is represented by the observer.
		cells.clear()
		for actor in parked:
			if drivers.has(actor):
				var car := drivers[actor]
				if not is_instance_valid(car) or not car.is_inside_tree() or car == occupied:
					continue
			var key := MotionStep.Grid.cell(actor.at)
			if cells.has(key):
				cells[key].append(actor)
			else:
				cells[key] = [actor]


func _index(delta := 0.0, prepared: MotionStep = null) -> void:
	# Start with a separate table for the observer and contact candidates.
	if _parking_index and _parking_index.routes:
		_grid.cells = {}
	else:
		_grid.cells.clear()
	# A removed seat can leave an invalid object in the player's slot.
	# Check the reference before casting or reserving its parking space.
	var seat: Variant = _player.get("vehicle") if is_instance_valid(_player) else null
	var car: Node3D
	if is_instance_valid(seat) and seat is Node3D and seat.is_inside_tree():
		car = seat
	var occupied := car if _contacts else null
	if _contacts and _observer.mode == "driver" and (not is_instance_valid(_contacts.driver)
			or not _contacts.driver.is_inside_tree()):
		_contacts._bodies.erase(_observer)
	var cached := _distance and not prepared and is_inside_tree() and _parked.size() >= ParkingIndex.MIN_CARS
	if cached:
		_refresh_parking(_parked, occupied)
		if not _parking_index.routes:
			_parking_index.routes = RouteCells.new()
	else:
		_index_group(_parked, true, occupied)
	if is_instance_valid(_player) and _player.is_inside_tree():
		if car:
			var id := String(car.get_meta(&"model_id", ""))
			if id != _observer.id or (_contacts and car != _contacts.driver):
				_observer = Actor.new()
				_observer.vehicle_size(id)
			_observer.at = to_local(car.global_position)
			_observer.forward = -car.global_basis.z
			_observer.mode = "driver"
			# A passenger moves the contact centre. The bus already has a body.
			if not car.has_meta(&"traffic_passenger"):
				_insert(_observer)
		elif not _capsule or not _capsule.disabled:
			if _observer.mode != "player":
				_observer = Actor.new()
				_observer.mode = "player"
			_observer.at = to_local(_player.global_position)
			_insert(_observer)
	if _contacts:
		_contacts.index(self, occupied, delta, prepared)
		if prepared:
			prepared.check_obstacles(_grid, actors)
	if cached:
		_parking_index.routes.refresh(actors, _parking_index.cells, _grid.cells, _contacts, _observer.at)
		_grid.cells = _parking_index.routes.cells
	else:
		_index_group(actors, false)


func _refresh_parking(group: Array[Actor], occupied: Node3D) -> void:
	if not _parking_index:
		_parking_index = ParkingIndex.new()
	_parking_index.refresh(group, _drivers, occupied, _contacts, global_transform.affine_inverse())


## Insert each group in its existing order. The inner loop matches Grid.cell
## and Grid.insert, without dispatching both functions per participant.
func _index_group(group: Array[Actor], parked: bool, occupied: Node3D = null) -> void:
	if parked and is_inside_tree() and group.size() >= ParkingIndex.MIN_CARS:
		_refresh_parking(group, occupied)
		_parking_index.routes = null
		# Copy the table now, but copy a row only when a live actor
		# enters it. Admissions and the observer also go through _insert.
		_grid.cells.assign(_parking_index.cells)
		return
	if parked:
		_parking_index = null
	const CELL := MotionStep.Grid.CELL
	const CLOSE_SQ := Contacts.RADIUS * Contacts.RADIUS
	var cells := _grid.cells
	var center := _observer.at
	# A frozen car can be repositioned while paused. Sample its whole
	# transform before excluding the occupied slot from the parked group.
	var live := parked and not _drivers.is_empty()
	var refresh_pose := live and is_inside_tree()
	var inverse := global_transform.affine_inverse() if refresh_pose else Transform3D.IDENTITY
	for actor in group:
		if parked:
			if live and _drivers.has(actor):
				var driver := _drivers[actor]
				if refresh_pose:
					if not is_instance_valid(driver) or not driver.is_inside_tree():
						# A temporary removal leaves the slot available for re-entry.
						# Neither the old footprint nor its body can take an impact.
						if _contacts:
							_contacts._bodies.erase(actor)
						continue
					var pose := driver.global_transform
					var local := inverse * pose.origin
					if actor.at != local:
						actor.at = local
					if actor.forward != -pose.basis.z:
						actor.forward = -pose.basis.z
				if occupied and driver == occupied:
					continue
		elif not actor.active:
			continue
		var point := actor.at
		# Only new contacts have a fixed entry radius. A recovering actor
		# can remain physical well outside it, even after a camera cut.
		if not parked and _contacts and (actor.physical or point.distance_squared_to(center) <= CLOSE_SQ):
			actor.physical = _contacts.near(actor)
		var key := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
		if cells.has(key):
			var row := cells[key]
			if _parking_index and is_same(row, _parking_index.cells.get(key)):
				row = row.duplicate()
				cells[key] = row
			row.append(actor)
		else:
			cells[key] = [actor]


func _insert(actor: Actor) -> void:
	if _parking_index:
		var key := MotionStep.Grid.cell(actor.at)
		if _parking_index.routes and is_same(_grid.cells, _parking_index.routes.cells):
			_parking_index.routes.temporary(key).append(actor)
			return
		if _grid.cells.has(key) and is_same(_grid.cells[key], _parking_index.cells.get(key)):
			_grid.cells[key] = _grid.cells[key].duplicate()
	_grid.insert(actor)


func _nearby(actor: Actor) -> void:
	_grid.nearby(actor)


func _admit(actor: Actor) -> bool:
	_nearby(actor)
	for other in _near:
		if not actor.crossing.is_empty() and other.mode != "walk" and other.overlaps(actor.crossing, .2):
			return false
		if actor.overlaps(other, .2 if actor.mode == "walk" else 1.0) or (actor.mode != "walk"
				and not other.crossing.is_empty() and actor.overlaps(other.crossing, .2)):
			return false
	actor.active = true
	_insert(actor)
	return true


## The nose can already be visible when the centre is still outside.
## Use the same exit distance for drawing and retiring a finished trip.
func _in_range(actor: Actor, dist_sq: float) -> bool:
	var radius := _radius + actor.half_length + (RANGE_MARGIN if actor.presented else 0.0)
	return dist_sq <= radius * radius


func _in_view(actor: Actor) -> bool:
	if not _camera or not _in_range(actor, _eye.distance_squared_to(actor.at)):
		return false
	var center := actor.at + Vector3.UP * actor.height * .5
	if _eye.distance_squared_to(center) < 225.0:
		return true
	# A bus flank or roof can still fill the frame when the centreline
	# has left it. Reserve the complete footprint, including the mirrors.
	var pose := global_transform * Transform3D(Basis.looking_at(actor.forward), actor.at)
	var half_size := Vector3(actor.half_width, actor.height * .5, actor.half_length) + Vector3.ONE * .2
	var world_center := pose * (Vector3.UP * actor.height * .5)
	for plane in _camera.get_frustum():
		var radius := half_size.dot((pose.basis.transposed() * plane.normal).abs())
		if plane.distance_to(world_center) > radius:
			return false
	return true


func _physics_process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var candidate := _prediction and _can_prepare() and is_instance_valid(_camera) \
			and _camera.is_inside_tree() and _camera.get_instance_id() == _prepare_camera
	if candidate and _contacts and _prediction.accept(actors, _contacts.promenade, delta, now, _contacts._frame):
		_advance(delta, now, _prediction)
	elif candidate and not _contacts and _prediction.publish(actors, _editor_walkers._crowd, delta, now):
		_view()
	else:
		_step(delta, now)
	var live := Engine.is_in_physics_frame() and is_processing() and not is_physics_interpolated_and_enabled() \
			and is_instance_valid(_camera) and _camera.is_inside_tree()
	_draw(delta, Engine.get_physics_frames() if live else -1)
	if _contacts or is_instance_valid(_editor_walkers):
		_prepare_delta = delta


func _process(_delta: float) -> void:
	# A fast editor zoom or a camera cut can cross a whole LOD band between
	# physics ticks. Reclassify only the cars, without another movement step.
	if not is_physics_processing() or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return
	if _prepare_delta > 0.0:
		# The complete tick, including physical contacts, has settled.
		# Use the interval until the next one without delaying rendering.
		if _can_prepare():
			if not _prediction:
				_prediction = MotionStep.new(actors, _parked, _contacts != null)
			_prepare_camera = _camera.get_instance_id()
			var crowd := _contacts.promenade if _contacts else _editor_walkers._crowd
			var frame := _contacts._frame if _contacts else -1
			_prediction.schedule(actors, crowd, _prepare_delta, Time.get_ticks_msec(), frame)
		_prepare_delta = 0.0
	var changed := false
	if _eye.distance_squared_to(to_local(_camera.global_position)) >= .25:
		_view()
		var subset := _distance and _distance.can_filter_view(_eye, _radius, actors.size())
		for slot in _distance.due.size() if subset else actors.size():
			var actor := actors[_distance.due[slot] if subset else slot]
			if actor.mode in Actor.ROAD_VEHICLES:
				if _present_vehicle(actor, _eye.distance_squared_to(actor.at), 0.0):
					changed = true
	if _fleet:
		_fleet.present(clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0), changed)


func _present_vehicle(actor: Actor, dist_sq: float, delta: float, frame := -1) -> bool:
	var was_visible := actor.presented
	var was_detailed := actor.detailed
	if actor.active and _in_range(actor, dist_sq):
		_fleet.draw(actor, dist_sq, delta, frame)
		actor.presented = true
	elif actor.presented:
		_fleet.retire(actor)
		actor.presented = false
	return was_visible != actor.presented or was_detailed != actor.detailed


func _step(delta: float, msec: int) -> void:
	if _prediction:
		_prediction.invalidate()
	_advance(delta, msec)


func _advance(delta: float, msec: int, prepared: MotionStep = null) -> void:
	_view()
	_index(delta, prepared)
	var steps := PackedFloat64Array()
	if _distance and not prepared and delta > 0.0 and is_instance_valid(_camera):
		_distance.prepare(actors, _eye, _radius, _observer.at if _contacts else _eye, delta, msec)
		steps = _distance.steps
	elif _distance:
		_distance.invalidate_view()
	var scheduled := not steps.is_empty()
	var due := _distance.due if scheduled else PackedInt32Array()
	var batched := false
	if prepared:
		prepared.check_contacts(actors)
	elif actors.size() >= RouteBatches.MIN_ROUTES and OS.get_processor_count() >= 4 and not OS.has_feature("web") \
			and (not _contacts or _contacts._parallel):
		if not _batches:
			_batches = RouteBatches.new()
		batched = _batches.run(_grid, actors, delta, msec, steps, _contacts != null and scheduled, due)
		if batched:
			due = _batches.main_routes
	var subset := batched or scheduled
	for slot in due.size() if subset else actors.size():
		var i := due[slot] if subset else slot
		var actor := actors[i]
		var step := delta if steps.is_empty() else steps[i]
		if not actor.active:
			if not _in_view(actor):
				var admitted := _admit(actor)
				if admitted and prepared:
					prepared.mark_after(actors, actor, actor.at)
			continue
		if prepared and prepared.publish_route(actor):
			continue
		var indexed_at := actor.at
		var local := actor.physical
		if not local and actor.finished and actor.mode in ["car", "bus"] and actor.dwell <= 0.0:
			if not _in_view(actor):
				actor.active = false
				actor.finished = false
				actor.place(actor.first)
				if prepared:
					# The old cell still holds this actor until the next index.
					prepared.mark_after(actors, actor, indexed_at)
			continue
		_nearby(actor)
		if local:
			_contacts.advance(actor, delta, msec, _near)
		else:
			actor.advance(step, msec, _near)
		if prepared:
			prepared.mark_after(actors, actor, indexed_at)
	if batched:
		_batches.finish()
	if _contacts:
		_contacts.solve(self, delta)


func _draw(delta: float, frame := -1) -> void:
	if _contacts and _contacts.promenade:
		_contacts.promenade.local_walkers = _contacts._local_walkers
		_contacts.promenade._draw_people(delta)
	if _crowd:
		_crowd.begin_walkers(delta)
	var index := -1
	var subset := _distance and _distance.can_filter_view(_eye, _radius, actors.size())
	for slot in _distance.due.size() if subset else actors.size():
		var i := _distance.due[slot] if subset else slot
		var actor := actors[i]
		if actor.mode == "walk":
			index = _distance.walkers[i] if subset else index + 1
		var dist_sq := _eye.distance_squared_to(actor.at)
		# Most vehicles on the island were already out of range. Avoid a
		# fleet update until the nearest part can enter the view again.
		if not actor.presented and actor.mode != "rail":
			var limit := _radius + actor.half_length
			if dist_sq > limit * limit:
				continue
		if actor.mode in Actor.ROAD_VEHICLES:
			_present_vehicle(actor, dist_sq, delta, frame)
			continue
		if not actor.active or not _in_range(actor, dist_sq):
			actor.presented = false
			if actor.mode == "rail" and _trains.has(actor):
				_trains[actor].hide()
			continue
		match actor.mode:
			"walk":
				var heading := actor.walk_heading()
				if actor.finished:
					heading = heading.rotated(Vector3.UP, PI * (1.0 - smoothstep(0.0, .5, actor.dwell)))
				_crowd.draw_walker(index, actor.at, heading, actor.metres, actor.speed, dist_sq, actor.reaction)
			"rail":
				_trains[actor].show()
				_trains[actor].follow(actor)
		actor.presented = true
	if _fleet:
		if frame >= 0:
			_fleet.pending = true
		else:
			_fleet.finish()
	if _crowd:
		_crowd.finish_walkers(_eye, delta)


func headlight_candidates(eye: Vector3, focus: Vector3, distance: float, limit: int) -> Array:
	var result := []
	if limit <= 0:
		return result
	for actor in actors:
		if actor.active and actor.mode in ["car", "bus"] and actor.at.distance_squared_to(eye) < distance * distance:
			result.append(actor)
	result.sort_custom(func(a: Actor, b: Actor) -> bool:
		return a.at.distance_squared_to(focus) < b.at.distance_squared_to(focus))
	return result.slice(0, limit)
