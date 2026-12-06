extends Node3D

const Paths := preload("res://scripts/life/street_routes.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")

const FINISHES := [
	Color("#c7c7c1"), Color("#dfdcd1"), Color("#b4b8b6"), Color("#9ea6ab"),
	Color("#848789"), Color("#586267"), Color("#42484e"), Color("#343c41"),
	Color("#4d657b"), Color("#606f68"), Color("#82524d"), Color("#a49a87"),
]
const SPORT_FINISHES := [Color("#ac3628"), Color("#315a7f"), Color("#e1b044"), Color("#ddd9ca")]
const FREQUENCY := {
	"compact": 7, "sedan": 7, "suv": 6, "wagon": 6, "van": 4, "pickup": 4,
	"utility": 3, "taxi": 3, "classic": 3, "sport": 3, "service": 2, "transit": 1, "supercar": 1,
}
const DETAIL_DISTANCE := 112.0
const PARK_DISTANCE := 730.0
const MAX_CURB_LENGTH := 6.15
const MAX_CURB_WIDTH := 2.34
const CELL_SIZE := 32.0
const BRAKING := 9.0
const UPDATE_INTERVAL := 1.0 / 30.0


class Car:
	var route: Dictionary
	var model: int
	var finish: Color
	var distance: float
	var cruise: float
	var speed: float
	var half_length: float
	var half_width: float
	var axles: Vector2
	var radius: float
	var point: Vector3
	var yaw := 0.0
	var pitch := 0.0
	var spin := 0.0

	func pose() -> Transform3D:
		return Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0), EULER_ORDER_YXZ), point)

	func headlight_pose() -> Transform3D:
		var stance := pose()
		var lens := stance * Vector3(0, clampf(radius * 1.96, 0.39, 0.91), -half_length - 0.09)
		return Transform3D(stance.basis * Basis(Vector3.RIGHT, -0.11), lens)


class ModelDeck:
	var cards := PackedInt32Array()
	var next := 0
	var random := RandomNumberGenerator.new()

	func _init(models: Array[Dictionary], deck_seed: int, length_limit := INF, curb := false) -> void:
		random.seed = deck_seed
		for i in models.size():
			var model := models[i]
			if model.length > length_limit or (curb and (model.width > MAX_CURB_WIDTH or model.category == "transit")):
				continue
			for repeat in int(FREQUENCY.get(model.category, 4)):
				cards.append(i)
		next = cards.size()

	func draw() -> int:
		if next >= cards.size():
			for i in range(cards.size() - 1, 0, -1):
				var j := random.randi_range(0, i)
				var swap := cards[i]
				cards[i] = cards[j]
				cards[j] = swap
			next = 0
		var index := cards[next]
		next += 1
		return index


class DrawPool:
	var bodies: MultiMesh
	var wheels: MultiMesh
	var distant: MultiMesh
	var written := 0
	var far_written := 0
	var near_points := AABB()
	var far_points := AABB()
	var near_bounds := AABB()
	var far_bounds := AABB()
	var margin: float

	func publish() -> void:
		if written > 0:
			var bounds := _bounds(near_points)
			if bounds != near_bounds:
				near_bounds = bounds
				bodies.custom_aabb = bounds
				wheels.custom_aabb = bounds
		if far_written > 0:
			var bounds := _bounds(far_points)
			if bounds != far_bounds:
				far_bounds = bounds
				distant.custom_aabb = bounds
		if bodies.visible_instance_count != written:
			bodies.visible_instance_count = written
			wheels.visible_instance_count = written * 4
		if distant.visible_instance_count != far_written:
			distant.visible_instance_count = far_written

	func _bounds(points: AABB) -> AABB:
		var low := ((points.position - Vector3.ONE * margin) / 8.0).floor() * 8.0
		var high := ((points.end + Vector3.ONE * margin) / 8.0).ceil() * 8.0
		return AABB(low, high - low)


var explorer: CharacterBody3D
var _routes: Array[Dictionary]
var _models: Array[Dictionary]
var _moving: Array[Car] = []
var _parked: Array[Transform3D]
var _parked_models := PackedInt32Array()
var _garage_slot := -1
var _garage_model := -1
var _pools: Array[DrawPool] = []
var _used_pools: Array[DrawPool] = []
var _longest_half_diagonal := 0.0
var _accumulator := 0.0


static func catalog() -> Array[Dictionary]:
	return Vehicles.catalog()


func headlight_candidates(eye: Vector3, focus: Vector3, radius: float, limit: int) -> Array[Car]:
	var nearest: Array[Vector2] = []
	for i in _moving.size():
		var car := _moving[i]
		if eye.distance_squared_to(car.point) < radius * radius:
			nearest.append(Vector2(focus.distance_squared_to(car.point), i))
	nearest.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var chosen: Array[Car] = []
	for i in mini(limit, nearest.size()):
		chosen.append(_moving[int(nearest[i].y)])
	return chosen


func setup(layout: Dictionary, player: CharacterBody3D, streamer: Node3D = null,
		curb_spaces: Array[Transform3D] = []) -> Dictionary:
	name = "StreetTraffic"
	explorer = player
	_models = catalog()
	if _models.is_empty():
		push_error("Street traffic needs an imported vehicle library.")
		return {"models": 0, "active_cars": 0, "parked_cars": 0, "routes": 0, "garage_car": ""}
	_routes = Paths.driving(layout.roads)
	_parked = Paths.parking(layout.roads) if curb_spaces.is_empty() else curb_spaces.duplicate()
	var counts := PackedInt32Array()
	counts.resize(_models.size())
	var main := ModelDeck.new(_models, 52987)
	var local := ModelDeck.new(_models, 52999, MAX_CURB_LENGTH)
	var curb := ModelDeck.new(_models, 53003, MAX_CURB_LENGTH, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 81023
	for route: Dictionary in _routes:
		# Short residential bends use smaller vehicles. Buses and long commercial
		# bodies run on the broader grid, port and Bayline routes.
		var deck := local if float(route.speed) < 11.4 and not local.cards.is_empty() else main
		for i in int(route.count):
			var car := Car.new()
			car.route = route
			car.model = deck.draw()
			var model := _models[car.model]
			car.axles = model.axles
			car.radius = model.radius
			car.half_length = float(model.length) * 0.5
			car.half_width = float(model.width) * 0.5
			_longest_half_diagonal = maxf(_longest_half_diagonal, Vector2(car.half_length, car.half_width).length())
			car.finish = _finish(model, rng)
			car.distance = (i + rng.randf_range(0.13, 0.82)) / route.count * route.length
			car.cruise = float(route.speed) * rng.randf_range(0.76, 1.06)
			car.speed = car.cruise
			_place(car, 1.0)
			_moving.append(car)
			counts[car.model] += 1

	if curb.cards.is_empty():
		_parked.clear()
	for i in _parked.size():
		var index := curb.draw()
		_parked_models.append(index)
		_parked[i] = _park_on_grade(_parked[i], _models[index])
	if layout.get("home_garage") is Transform3D:
		_garage_model = _models.find_custom(func(model: Dictionary) -> bool: return model.id == "sundial")
		if _garage_model >= 0:
			_garage_slot = _parked.size()
			_parked.append(layout.home_garage)
			_parked_models.append(_garage_model)
			preload("res://scripts/estates/workrooms_sundial.gd").attach(self, streamer, layout.home_garage)
	for i in _parked.size():
		var index := _parked_models[i]
		if streamer:
			_register_parked(streamer, _models[index], _parked[i], i * 0.35)
		else:
			counts[index] += 1
	_pools.resize(_models.size())
	for i in _models.size():
		if counts[i] == 0:
			continue
		var model := _models[i]
		var pool := DrawPool.new()
		pool.bodies = _make_multimesh(model.body, counts[i], "Bodies_" + model.id, true)
		pool.wheels = _make_multimesh(model.wheel, counts[i] * 4, "Wheels_" + model.id)
		pool.distant = _make_multimesh(model.distant, counts[i], "Distant_" + model.id, true)
		var bounds: AABB = model.local_bounds
		pool.margin = bounds.position.abs().max(bounds.end.abs()).length()
		_pools[i] = pool
		_used_pools.append(pool)
	_build_parking_collisions()
	var parking_count := _parked.size()
	if streamer:
		_parked.clear()
		_parked_models.clear()
	_sync_visuals()
	return {"models": _models.size(), "active_cars": _moving.size(), "parked_cars": parking_count,
		"routes": _routes.size(), "garage_car": "sundial" if _garage_slot >= 0 else ""}


static func _finish(model: Dictionary, rng: RandomNumberGenerator) -> Color:
	var color: Color = model.paint
	var category: String = model.category
	# Fleet liveries retain the colour paired with their emblems and painted bands.
	if category in ["sport", "supercar"]:
		if rng.randf() < 0.25:
			color = SPORT_FINISHES[rng.randi_range(0, SPORT_FINISHES.size() - 1)]
	elif category not in ["taxi", "transit", "service", "van", "utility"] and rng.randf() < 0.55:
		color = FINISHES[rng.randi_range(0, FINISHES.size() - 1)]
	color = color.srgb_to_linear()
	color.a = 0.625
	return color


static func _park_on_grade(pose: Transform3D, model: Dictionary) -> Transform3D:
	var heights := PackedFloat32Array()
	for mount: Vector3 in model.wheel_positions:
		var contact := pose * Vector3(mount.x, 0.0, mount.z)
		heights.append(Terrain.surface_at(contact.x, contact.z))
	var axles: Vector2 = model.axles
	var front := (heights[0] + heights[1]) * 0.5
	var rear := (heights[2] + heights[3]) * 0.5
	var forward := -pose.basis.z * (axles.y - axles.x)
	forward.y = front - rear
	var right := pose.basis.x * float(model.track)
	right.y = (heights[1] + heights[3] - heights[0] - heights[2]) * 0.5
	var lift := pose.origin.y - Terrain.surface_at(pose.origin.x, pose.origin.z)
	pose.origin.y = lift + lerpf(front, rear, -axles.x / (axles.y - axles.x))
	pose.basis = Basis.looking_at(forward.normalized(), right.cross(forward).normalized())
	return pose


static func _register_parked(streamer: Node3D, model: Dictionary, pose: Transform3D, spin: float) -> void:
	# A small group and identical bounds make the body, wheels and distant
	# silhouette switch at exactly the same distance, including at a cell edge.
	var tile := Vector2i(floori(pose.origin.x / 48.0), floori(pose.origin.z / 48.0))
	var key := "parked_%s_%d_%d" % [model.id, tile.x, tile.y]
	var bounds: AABB = pose * (model.local_bounds as AABB)
	streamer.register_instance(key + "_body", model.body, pose, DETAIL_DISTANCE, Callable(), 0.0, bounds)
	var roll := Basis(Vector3.RIGHT, spin)
	for mount: Vector3 in model.wheel_positions:
		streamer.register_instance(key + "_wheel", model.wheel, pose * Transform3D(roll, mount),
			DETAIL_DISTANCE, Callable(), 0.0, bounds)
	streamer.register_instance(key + "_distant", model.distant, pose, PARK_DISTANCE,
		Callable(), DETAIL_DISTANCE, bounds)


func _physics_process(delta: float) -> void:
	_accumulator += delta
	if _accumulator < UPDATE_INTERVAL or _moving.is_empty():
		return
	var dt := _accumulator
	_accumulator = 0.0
	var grid := {}
	for car in _moving:
		var cell := _cell(car.point)
		if not grid.has(cell):
			grid[cell] = []
		grid[cell].append(car)
	for car in _moving:
		var ahead := _at(car, maxf(3.8, car.half_length + 1.2)) - car.point
		var direction := Vector3(ahead.x, 0, ahead.z).normalized()
		var desired := _safe_speed(car, direction, grid)
		var yaw := atan2(-direction.x, -direction.z)
		if absf(angle_difference(car.yaw, yaw)) > 0.18:
			desired = minf(desired, car.cruise * 0.57)
		car.finish.a = 0.75 if desired < car.speed - 0.4 or desired < 0.1 else 0.625
		car.speed = move_toward(car.speed, desired, (3.5 if desired > car.speed else BRAKING) * dt)
	for car in _moving:
		var travel := car.speed * dt
		car.distance = fposmod(car.distance + travel, car.route.length)
		_place(car, minf(dt * 9.0, 1.0))
		car.spin = fposmod(car.spin - travel / car.radius, TAU)
	_sync_visuals()


func _safe_speed(car: Car, direction: Vector3, grid: Dictionary) -> float:
	var limit := car.cruise
	var across := Vector3(-direction.z, 0, direction.x)
	var clearance := car.half_length + 1.15 + car.speed * 0.23
	var grade := tan(car.pitch)
	if not explorer.flying and not explorer.riding:
		var player := explorer.global_position - car.point
		var ahead := player.dot(direction)
		if absf(player.y - grade * ahead) < 2.1 and ahead > 0.0 and absf(player.dot(across)) < car.half_width + 0.43:
			limit = minf(limit, sqrt(2.0 * BRAKING * maxf(0.0, ahead - clearance - 0.36)))
	var current := _cell(car.point)
	var sight := clearance + _longest_half_diagonal + car.cruise * car.cruise / (2.0 * BRAKING)
	var span := ceili(sight / CELL_SIZE)
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			for other: Car in grid.get(current + Vector2i(dx, dz), []):
				if other == car:
					continue
				var offset := other.point - car.point
				var ahead := offset.dot(direction)
				if ahead < 0.05 or ahead > sight or absf(offset.y - grade * ahead) > 2.3:
					continue
				var heading := Vector3(-sin(other.yaw), 0.0, -cos(other.yaw))
				var along := heading.dot(direction)
				var crosswise := absf(heading.dot(across))
				var other_width := absf(along) * other.half_width + crosswise * other.half_length
				if absf(offset.dot(across)) >= car.half_width + other_width + 0.08:
					continue
				var other_length := absf(along) * other.half_length + crosswise * other.half_width
				var room := maxf(0.0, ahead - clearance - other_length)
				var lead_speed := other.speed * maxf(0.0, along)
				limit = minf(limit, sqrt(lead_speed * lead_speed + 2.0 * BRAKING * room))
	return limit


static func _at(car: Car, lead: float) -> Vector3:
	var curve: Curve3D = car.route.curve
	return curve.sample_baked(fposmod(car.distance + lead, car.route.length))


static func _place(car: Car, turn: float) -> void:
	# Negative local Z is forward. Sampling at both axles also grounds the body
	# of a long vehicle when one axle has started climbing a crest or a ramp.
	var front := _at(car, -car.axles.x)
	var rear := _at(car, -car.axles.y)
	var heading := front - rear
	car.point = front.lerp(rear, -car.axles.x / (car.axles.y - car.axles.x))
	car.yaw = lerp_angle(car.yaw, atan2(-heading.x, -heading.z), turn)
	car.pitch = atan2(heading.y, Vector2(heading.x, heading.z).length())


func _sync_visuals() -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else explorer.global_position
	var elevation := maxf(0, eye.y - 23.0)
	var moving_distance := minf(1160.0, 610.0 + elevation * 3.0)
	var parked_distance := minf(PARK_DISTANCE, 470.0 + elevation * 2.0)
	for pool in _used_pools:
		pool.written = 0
		pool.far_written = 0
	for car in _moving:
		if _flat_distance_squared(eye, car.point) > moving_distance * moving_distance:
			continue
		_write(car.model, car.pose(), car.spin, car.finish, eye)
	for i in _parked.size():
		var pose := _parked[i]
		if _flat_distance_squared(eye, pose.origin) <= parked_distance * parked_distance:
			_write(_parked_models[i], pose, i * 0.35, Color(0, 0, 0, 0), eye)
	for pool in _used_pools:
		pool.publish()


func _write(index: int, pose: Transform3D, spin: float, finish: Color, eye: Vector3) -> void:
	var pool := _pools[index]
	var point := pose.origin
	if point.distance_squared_to(eye) > DETAIL_DISTANCE * DETAIL_DISTANCE:
		pool.distant.set_instance_transform(pool.far_written, pose)
		pool.distant.set_instance_custom_data(pool.far_written, finish)
		pool.far_points = pool.far_points.expand(point) if pool.far_written else AABB(point, Vector3.ZERO)
		pool.far_written += 1
		return
	pool.bodies.set_instance_transform(pool.written, pose)
	pool.bodies.set_instance_custom_data(pool.written, finish)
	var locations: PackedVector3Array = _models[index].wheel_positions
	var roll := Basis(Vector3.RIGHT, spin)
	for i in locations.size():
		pool.wheels.set_instance_transform(pool.written * 4 + i, pose * Transform3D(roll, locations[i]))
	pool.near_points = pool.near_points.expand(point) if pool.written else AABB(point, Vector3.ZERO)
	pool.written += 1


func _make_multimesh(mesh: Mesh, count: int, title: String, custom := false) -> MultiMesh:
	var many := MultiMesh.new()
	many.mesh = mesh
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = custom
	many.instance_count = count
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = many
	add_child(node)
	return many


func _build_parking_collisions() -> void:
	var sections: Dictionary[Vector2i, StaticBody3D] = {}
	var shapes: Array[BoxShape3D] = []
	for model in _models:
		var shape := BoxShape3D.new()
		shape.size = Vector3(model.width * 0.91, model.height * 0.78, model.length * 0.94)
		shapes.append(shape)
	for i in _parked.size():
		var pose := _parked[i]
		var tile := Vector2i(floori(pose.origin.x / 245.0), floori(pose.origin.z / 245.0))
		if not sections.has(tile):
			var section := StaticBody3D.new()
			section.name = "Parked_%s_%s" % [tile.x, tile.y]
			add_child(section)
			sections[tile] = section
		var collider := CollisionShape3D.new()
		if i == _garage_slot:
			collider.name = "GarageSundial"
		var shape := shapes[_parked_models[i]]
		collider.shape = shape
		collider.transform = pose.translated_local(Vector3.UP * (shape.size.y * 0.5 + 0.12))
		sections[tile].add_child(collider)


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


static func _flat_distance_squared(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_squared_to(Vector2(b.x, b.z))
