extends Node3D

const Paths := preload("res://scripts/life/street_routes.gd")
const Civilian := preload("res://scripts/vehicles/civilian_models.gd")
const Fleet := preload("res://scripts/vehicles/fleet_models.gd")
# Neutral, metallic and muted enamel shared by the civilian fleet.
const FINISHES := [
	Color("#c7c7c1"), Color("#dfdcd1"), Color("#b4b8b6"), Color("#9ea6ab"),
	Color("#848789"), Color("#586267"), Color("#42484e"), Color("#343c41"),
	Color("#4d657b"), Color("#606f68"), Color("#82524d"), Color("#a49a87"),
]
const CELL_SIZE := 10.0
const UPDATE_INTERVAL := 1.0 / 30.0


class Car:
	var route: Dictionary
	var model: int
	var finish: Color
	var distance: float
	var cruise: float
	var speed: float
	var point: Vector3
	var yaw := 0.0
	var spin := 0.0


class DrawPool:
	var bodies: MultiMesh
	var wheels: MultiMesh
	var written := 0


var explorer: CharacterBody3D
var _routes: Array[Dictionary]
var _models: Array[Dictionary]
var _moving: Array[Car] = []
var _parked: Array[Transform3D]
var _garage_slot := -1
var _garage_model := -1
var _pools: Array[DrawPool] = []
var _accumulator := 0.0


static func catalog() -> Array[Dictionary]:
	var result := Civilian.catalog()
	result.append_array(Fleet.catalog())
	return result


func setup(layout: Dictionary, player: CharacterBody3D, streamer: Node3D = null) -> Dictionary:
	name = "StreetTraffic"
	explorer = player
	_models = catalog()
	_routes = Paths.driving(layout.roads)
	_parked = Paths.parking(layout.roads)
	if layout.get("home_garage") is Transform3D:
		_garage_model = _models.find_custom(func(model: Dictionary) -> bool: return model.id == "sundial")
		if _garage_model >= 0:
			_garage_slot = _parked.size()
			_parked.append(layout.home_garage)
	var rng := RandomNumberGenerator.new()
	rng.seed = 81023
	var counts := PackedInt32Array()
	counts.resize(_models.size())
	for route: Dictionary in _routes:
		for i in int(route.count):
			var car := Car.new()
			car.route = route
			car.model = rng.randi_range(0, _models.size() - 1)
			car.finish = FINISHES[absi(hash(Vector2i(_moving.size(), car.model))) % FINISHES.size()].srgb_to_linear()
			# The glass and paint shaders distinguish moving vehicles from a
			# default instance attribute (alpha zero or one) on streamed meshes.
			car.finish.a = 0.625
			car.distance = (i + rng.randf_range(0.13, 0.82)) / route.count * route.length
			car.cruise = float(route.speed) * rng.randf_range(0.76, 1.06)
			car.speed = car.cruise
			car.point = _at(car, 0.0)
			car.yaw = _heading(car)
			_moving.append(car)
			counts[car.model] += 1
	for i in _parked.size():
		var model_index := _parked_model(i)
		if i == _garage_slot:
			preload("res://scripts/estates/workrooms_sundial.gd").attach(self,streamer,_parked[i])
		if streamer == null:
			counts[model_index] += 1
			continue
		var model: Dictionary = _models[model_index]
		var pose := _parked[i]
		streamer.register_instance("parked_body_" + model.id, model.body, pose, 730.0)
		var roll := Basis(Vector3.RIGHT, i * 0.35)
		for mount: Vector3 in model.wheel_positions:
			streamer.register_instance("parked_wheel_" + model.id, model.wheel, pose * Transform3D(roll, mount), 730.0)
	for i in _models.size():
		var model: Dictionary = _models[i]
		var pool := DrawPool.new()
		pool.bodies = _make_multimesh(model.body, counts[i], "Bodies_" + model.id, true)
		pool.wheels = _make_multimesh(model.wheel, counts[i] * 4, "Wheels_" + model.id)
		_pools.append(pool)
	_build_parking_collisions()
	var parking_count := _parked.size()
	if streamer != null:
		_parked.clear()
	_sync_visuals()
	return {"models": _models.size(), "active_cars": _moving.size(), "parked_cars": parking_count,
		"routes": _routes.size(), "garage_car": "sundial" if _garage_slot >= 0 else ""}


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
		var target := _at(car, 3.8)
		var direction := (target - car.point).normalized()
		var desired := car.cruise
		var yaw := atan2(-direction.x, -direction.z)
		if absf(angle_difference(car.yaw, yaw)) > 0.18:
			desired *= 0.57
		if not _clear(car, direction, grid):
			desired = 0.0
		# Both markers identify an occupied car; the upper marker also
		# switches on its existing stop-lamp lenses.
		car.finish.a = 0.75 if desired < car.speed - 0.4 or desired < 0.1 else 0.625
		var rate := 3.5 if desired > car.speed else 9.0
		car.speed = move_toward(car.speed, desired, rate * dt)
	for car in _moving:
		car.distance = fposmod(car.distance + car.speed * dt, car.route.length)
		car.point = _at(car, 0.0)
		car.yaw = lerp_angle(car.yaw, _heading(car), minf(dt * 7.5, 1.0))
		car.spin = fposmod(car.spin - car.speed * dt / float(_models[car.model].radius), TAU)
	_sync_visuals()


func _clear(car: Car, direction: Vector3, grid: Dictionary) -> bool:
	var point := car.point
	if not explorer.flying and not explorer.riding:
		var player := explorer.global_position - point
		if absf(player.y) < 1.9 and player.dot(direction) > 0.0 and player.length_squared() < 49.0:
			if absf(player.x * direction.z - player.z * direction.x) < 1.35:
				return false
	var current := _cell(point)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for other: Car in grid.get(current + Vector2i(dx, dz), []):
				if other == car:
					continue
				var d := other.point - point
				var ahead := d.dot(direction)
				if absf(d.y) < 2.1 and ahead > 0.05 and ahead < 5.6 + car.speed * 0.29:
					if absf(d.x * direction.z - d.z * direction.x) < 1.95:
						return false
	return true


func _sync_visuals() -> void:
	var eye := explorer.global_position
	var elevation := maxf(0, eye.y - 23.0)
	var moving_distance := minf(1160.0, 610.0 + elevation * 3.0)
	var parked_distance := minf(730.0, 470.0 + elevation * 2.0)
	for pool in _pools:
		pool.written = 0
	for car in _moving:
		if _flat_distance_squared(eye, car.point) > moving_distance * moving_distance:
			continue
		var forward := _at(car, 1.7)
		var pitch := clampf(atan2(forward.y - car.point.y, 1.7), -0.29, 0.29)
		var stance := Basis.from_euler(Vector3(pitch, car.yaw, 0), EULER_ORDER_YXZ)
		_write(car.model, Transform3D(stance, car.point), car.spin, car.finish)
	for index in _parked.size():
		var pose := _parked[index]
		if _flat_distance_squared(eye, pose.origin) <= parked_distance * parked_distance:
			_write(_parked_model(index), pose, index * 0.35)
	for pool in _pools:
		pool.bodies.visible_instance_count = pool.written
		pool.wheels.visible_instance_count = pool.written * 4


func _write(index: int, pose: Transform3D, spin: float, finish := Color(0, 0, 0, 0)) -> void:
	var pool := _pools[index]
	pool.bodies.set_instance_transform(pool.written, pose)
	pool.bodies.set_instance_custom_data(pool.written, finish)
	var locations: PackedVector3Array = _models[index].wheel_positions
	var roll := Basis(Vector3.RIGHT, spin)
	for i in locations.size():
		pool.wheels.set_instance_transform(pool.written * 4 + i, pose * Transform3D(roll, locations[i]))
	pool.written += 1


func _make_multimesh(mesh: Mesh, count: int, title: String, body := false) -> MultiMesh:
	var many := MultiMesh.new()
	many.mesh = mesh
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = body
	many.instance_count = count
	many.visible_instance_count = 0
	many.custom_aabb = AABB(Vector3(-2500, -5, -1700), Vector3(5000, 400, 3200))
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
		collider.shape = shapes[_parked_model(i)]
		collider.transform = pose.translated(Vector3.UP * ((collider.shape as BoxShape3D).size.y * 0.5 + 0.12))
		sections[tile].add_child(collider)


func _at(car: Car, lead: float) -> Vector3:
	var curve: Curve3D = car.route.curve
	return curve.sample_baked(fposmod(car.distance + lead, car.route.length))


func _heading(car: Car) -> float:
	var front := _at(car, 1.1) - _at(car, -0.8)
	return atan2(-front.x, -front.z)


func _parked_model(index: int) -> int:
	if index == _garage_slot:
		return _garage_model
	return (index * 13 + floori(index / 9.0)) % _models.size()


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


static func _flat_distance_squared(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_squared_to(Vector2(b.x, b.z))
