extends SceneTree

## GPU test. Compare the same cabin region on the frames immediately
## surrounding a real traffic LOD change, including between physics ticks.
const Motion := preload("res://scripts/mobility/city_motion.gd")
const Lights := preload("res://scripts/world/coastal_lighting.gd")
const Actor := Motion.Actor
const DISPLAY_HZ := 240.0
const PHYSICS_HZ := 60.0
const WARMUP := 12
const FRAMES := 20

class ControlledMotion extends Motion:
	# Keep physics enabled for CityMotion._process, but drive both clocks
	# explicitly so GPU readback speed cannot change the measured path.
	func _physics_process(_delta: float) -> void:
		pass

	func tick() -> void:
		super._physics_process(1.0 / PHYSICS_HZ)

var _motion := ControlledMotion.new()
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _lights := Lights.new()
var _car: Actor
var _changes := 0
var _between_ticks := 0
var _wheels := 0
var _frames := 0
var _peak := 0.0
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _error(reason: String) -> void:
	if _errors.size() < 6:
		var message := "%s frame %d: %s" % [_car.id, _frames, reason]
		_errors.append(message)
		push_error(message)


func _vehicle(id: String) -> void:
	if _motion._fleet:
		_motion._fleet.free()
		_motion.actors.clear()
	_motion._fleet = Motion.Fleet.new()
	_motion.add_child(_motion._fleet)
	var road := Actor.Course.new({"mode": "car", "signals": [], "loop": false,
			"points": PackedVector3Array([Vector3(-500, 0, 0), Vector3(500, 0, 0)]),
			"stops": PackedFloat32Array()})
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	_car = Actor.new()
	_car.vehicle_size(id)
	_car.configure(road, rng, 0, 1, false, 0.0)
	_car.active = true
	_motion.actors.append(_car)
	_motion._fleet.reserve(_car)


func _check_instance(mesh: MultiMesh, index: int, expected: Transform3D, paint: Color) -> void:
	if not mesh.get_instance_transform(index).is_equal_approx(expected):
		_error("Wrong body pose or wheel rotation")
	if not mesh.custom_aabb.grow(.02).encloses(expected * mesh.mesh.get_aabb()):
		_error("Instance outside the culling bounds")
	var actual := mesh.get_instance_custom_data(index)
	if absf(actual.r - paint.r) > .003 or absf(actual.g - paint.g) > .003 \
			or absf(actual.b - paint.b) > .003 or absf(actual.a - paint.a) > .003:
		_error("Wrong enamel or brake light")


func _check_pose() -> void:
	var group := _motion._fleet._models[_car.id]
	var batch := group.body if _car.detailed else group.distant
	var wheels := group.wheels.mesh
	if batch.mesh.visible_instance_count != 1 or group.body.mesh.visible_instance_count \
			+ group.distant.mesh.visible_instance_count != 1 or batch.actors.find(_car) != 0:
		_error("Missing or duplicate body")
		return
	var pose := Transform3D(Basis.looking_at(_car.forward), _car.at)
	var paint := _motion._fleet._paint[_car]
	paint.a = .75 if _car.brake_light_left > 0 else .65
	_check_instance(batch.mesh, 0, pose, paint)
	if wheels.visible_instance_count != (group.mounts.size() if _car.detailed else 0):
		_error("Wrong wheel count")
		return
	# The road is straight, so both axles have the same roll and zero steer.
	var roll := Basis(Vector3.RIGHT, -_car.metres / _car.model.radius)
	for i in wheels.visible_instance_count:
		_check_instance(wheels, i, pose * Transform3D(roll, group.mounts[i]), paint)
		_wheels += 1


func _window_luminance() -> float:
	var image := _view.get_texture().get_image()
	var side := _car.at + Vector3(0, .73 * _car.height, _car.half_width)
	var center := _camera.unproject_position(side)
	var scale := center.y - _camera.unproject_position(side + Vector3.UP).y
	var extent := Vector2(_car.half_length * .24, _car.height * .09) * scale
	var sum := 0.0
	var count := 0
	for y in range(floori(center.y - extent.y), ceili(center.y + extent.y)):
		for x in range(floori(center.x - extent.x), ceili(center.x + extent.x)):
			if ((Vector2(x + .5, y + .5) - center) / extent).length_squared() <= 1.0:
				sum += image.get_pixel(x, y).get_luminance()
				count += 1
	if count < 4:
		_error("Window projection too small")
	return sum / maxi(1, count)


func _pass(kmh: float, receding: bool) -> void:
	_car.place(499.5)
	_car.speed = _car.cruise
	_car.brake_light_left = .05
	_camera.position = Vector3(0, 1.8, _car.half_length * (18.0 if receding else 24.0))
	_motion._view()
	_motion._draw(0.0)
	var distance := _car.half_length * (22.0 if receding else 20.0)
	var step := kmh / 3.6 / DISPLAY_HZ * (1.0 if receding else -1.0)
	# Cross after two idle frames. At 160 km/h the third frame alone is
	# enough to trigger the camera-only reclassification before the tick.
	_camera.position.z = distance - step * 10.4
	for i in WARMUP:
		await RenderingServer.frame_post_draw
	var last := _window_luminance()
	var before := _changes
	for i in FRAMES:
		_camera.position.z = distance + step * (i - 10.4)
		var tick := i % 4 == 0
		var metres := _car.metres
		var detailed := _car.detailed
		if tick:
			_motion.tick()
		_motion._process(1.0 / DISPLAY_HZ)
		await RenderingServer.frame_post_draw
		_frames += 1
		_check_pose()
		if not tick and _car.metres != metres:
			_error("Camera motion advanced the wheels")
		var value := _window_luminance()
		if detailed != _car.detailed:
			_changes += 1
			_between_ticks += int(not tick)
			var jump := absf(value - last)
			_peak = maxf(_peak, jump)
			if jump > .12:
				_error("Side window luminance jumped from %.3f to %.3f" % [last, value])
		last = value
	if _changes != before + 1 or _car.detailed == receding:
		_error("Expected one change of detail")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("TRAFFIC_LOD_CHECK requires a GPU renderer")
		for node in [_view, _camera, _lights, _motion]:
			node.free()
		quit(1)
		return
	_view.world_3d = World3D.new()
	_view.size = Vector2i(1280, 720)
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_view.add_child(_lights)
	_view.add_child(_camera)
	_view.add_child(_motion)
	_camera.fov = 62.0
	_motion._camera = _camera
	_motion.set_physics_process(true)
	_motion.set_process(false)
	var models := Motion.TrafficModels.all_models()
	models.append(Actor.BUS)
	for id in models:
		_vehicle(id)
		for evening in [false, true]:
			_lights.set_evening(evening)
			for kmh in [30.0, 160.0]:
				for receding in [true, false]:
					await _pass(kmh, receding)
	if not _between_ticks or not _wheels:
		_error("Did not exercise the camera-only transition and wheel batches")
	print("TRAFFIC_LOD_CHECK ", JSON.stringify({"gpu": RenderingServer.get_video_adapter_name(),
			"models": models.size(),
			"renderer": RenderingServer.get_current_rendering_method(), "size": str(_view.size),
			"taa": _view.use_taa, "warmup": WARMUP, "frames": _frames, "wheels": _wheels,
			"transitions": _changes, "between_ticks": _between_ticks, "peak_luminance_jump": _peak,
			"errors": _errors}))
	_view.free()
	quit(0 if _errors.is_empty() else 1)
