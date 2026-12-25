extends SceneTree

## Forward+ regression. Run with --fixed-fps 165. The camera follows a real
## rigid body, while a parallel car travels on the route clock at 60 Hz.
const Motion := preload("res://scripts/mobility/city_motion.gd")
const Actor := Motion.Actor
const SPEED := 40.0 / 3.6


class Lane extends Motion:
	var tracked: Actor
	var other: Actor
	var tick := 0
	var last := Vector3.ZERO
	var odometer := 0.0

	func _physics_process(dt: float) -> void:
		tick += 1
		match tick:
			20:
				# Compact the second car into the first one's slot.
				_fleet.retire(other)
				other.presented = false
				actors.erase(other)
			93:
				tracked.speed = 0.0
				tracked.dwell = .08
				tracked.braking = true
			105:
				tracked.deflection = Vector3.ZERO
				tracked.place(tracked.along + 16.0)
			118:
				tracked.at.z = -400.0
				tracked.speed = 0.0
				tracked.dwell = .1
			120:
				tracked.at.z = -12.0
		last = tracked.at
		odometer = tracked.metres
		super._physics_process(dt)

	func _advance(dt: float, now: int, predicted: MotionStep = null) -> void:
		super._advance(dt, now, predicted)
		if tick == 82:
			# A correction by the contact solver after normal rolling travel.
			tracked.at += Vector3(0, 0, .81)
			tracked.displace(Vector3(0, 0, .81))


class Follow extends Node:
	var car: RigidBody3D
	var camera: Camera3D
	var lane: Lane
	var frames := 0

	func _process(_dt: float) -> void:
		var solved := PhysicsServer3D.body_get_state(car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D
		var weight := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		var pose := car.global_transform.interpolate_with(solved, weight)
		if lane.tick > 46 and lane.tick < 75:
			pose.origin.z = 42.0 if frames % 13 < 6 else 0.0
		camera.global_transform = pose
		frames += 1


var _lane := Lane.new()
var _camera := Camera3D.new()
var _car := RigidBody3D.new()
var _errors: Array[String] = []
var _wheels := 0
var _moving := 0
var _hidden := 0
var _changes := 0
var _frames := 0
var _last_tick := -1
var _previous := Vector3.ZERO
var _min_x := INF
var _max_x := -INF
var _detailed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and _errors.size() < 8:
		_errors.append(message)
		push_error("%d: %s" % [_lane.tick, message])


func _setup() -> void:
	root.add_child(_camera)
	_camera.fov = 62.0
	_camera.current = true
	_car.position = Vector3(100, 1.4, 0)
	_car.linear_velocity = Vector3.RIGHT * SPEED
	_car.can_sleep = false
	_car.gravity_scale = 0.0
	_car.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_car.linear_damp = 0.0
	_car.collision_layer = 0
	_car.collision_mask = 0
	root.add_child(_car)
	root.add_child(_lane)
	_lane._fleet = Motion.Fleet.new()
	_lane.add_child(_lane._fleet)
	_lane._camera = _camera
	var follow := Follow.new()
	follow.car = _car
	follow.camera = _camera
	follow.lane = _lane
	root.add_child(follow)
	var path := Actor.Course.new({"mode": "car", "loop": false, "signals": [], "stops": PackedFloat32Array(),
			"points": PackedVector3Array([Vector3(0, 0, -12), Vector3(2000, 0, -12)])})
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i in 2:
		var actor := Actor.new()
		actor.vehicle_size("mistral")
		actor.configure(path, rng, 0, 1, false, 0.0)
		actor.cruise = SPEED
		actor.speed = SPEED
		actor.active = true
		actor.place(132.0 if i == 0 else 100.0)
		actor.number = i
		_lane.actors.append(actor)
		_lane._fleet.reserve(actor)
	_lane.tracked = _lane.actors[1]
	_lane.other = _lane.actors[0]
	_lane._fleet.prepare()
	_lane.process_priority = 1
	_lane.set_physics_process(true)
	_lane.set_process(true)


func _verify(force_snap := false) -> void:
	var actor := _lane.tracked
	var group := _lane._fleet._models[actor.id]
	var tick := _lane.tick
	_changes += int(actor.detailed != _detailed)
	_detailed = actor.detailed
	if not actor.presented:
		_hidden += 1
		_check(tick in [118, 119] and not group.body.mesh.visible_instance_count and not group.distant.mesh.visible_instance_count,
				"Wrong range retirement")
		return
	var batch := group.body if _detailed else group.distant
	var slot := batch.actors.find(actor)
	_check(slot == (1 if tick < 20 else 0), "Lost the tracked car during slot compaction")
	if slot < 0:
		return
	var pose := batch.mesh.get_instance_transform(slot)
	var snap := force_snap or tick in [1, 82, 105, 120]
	var weight := 1.0 if snap else clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var expected := _lane.last.lerp(actor.at, weight)
	_check(expected.distance_to(pose.origin) < .0001 and pose.basis.is_equal_approx(Basis.looking_at(actor.forward)),
			"Body deviated from the two solved poses")
	_check(batch.mesh.custom_aabb.grow(.01).encloses(pose * batch.mesh.mesh.get_aabb()), "Body outside culling bounds")
	if tick == _last_tick and tick > 3 and tick < 81:
		_check(_previous != pose.origin, "The car stalled between physics ticks")
		_moving += 1
	if tick > 3 and tick < 46:
		var x := _camera.unproject_position(pose.origin).x * 1920.0 / root.size.x
		_min_x = minf(_min_x, x)
		_max_x = maxf(_max_x, x)
	_last_tick = tick
	_previous = pose.origin
	if _detailed:
		var roll := Basis(Vector3.RIGHT, -lerpf(_lane.odometer, actor.metres, weight) / float(actor.model.radius))
		for j in group.mounts.size():
			var wheel := group.wheels.mesh.get_instance_transform(slot * group.mounts.size() + j)
			var target := pose * Transform3D(roll, group.mounts[j])
			_check(wheel.is_equal_approx(target), "Wheel detached from the body or used the wrong phase")
			_check(group.wheels.mesh.custom_aabb.grow(.01).encloses(wheel * group.wheels.mesh.mesh.get_aabb()),
					"Wheel outside culling bounds")
			_wheels += 1
	_frames += 1


func _queue() -> void:
	# One car rolls past a stopped neighbour. Keep its brake lights,
	# wheels and paint through a slot swap, a camera cut and a restart.
	var fleet := Motion.Fleet.new()
	root.add_child(fleet)
	var road := Actor.Course.new({"mode": "car", "loop": false, "signals": [], "stops": PackedFloat32Array(),
			"points": PackedVector3Array([Vector3.ZERO, Vector3(80, 4, 0)])})
	var moving := Actor.new()
	var stopped := Actor.new()
	for actor: Actor in [moving, stopped]:
		actor.vehicle_size("mistral")
		actor.path = road
		actor.forward = road.heading(10, 1)
		actor.along = 18.0 if actor == moving else 10.0
		actor.at = road.sample(actor.along)
		fleet.reserve(actor)
	fleet._paint[moving] = Color(.8, .2, .1)
	fleet._paint[stopped] = Color(.1, .2, .8)
	fleet.prepare()
	var model := fleet._models[stopped.id]
	# Reuse the same distant slot and brake state after a period with
	# no distant cars. Motion vector buffers can lose the hidden tail.
	stopped.braking = true
	fleet.draw(stopped, 10000.0, 0.0)
	stopped.presented = true
	fleet.finish()
	await RenderingServer.frame_post_draw
	stopped.brake_light_left = 0.0
	for frame in 20:
		var previous := stopped.at
		var travel := stopped.metres
		stopped.braking = frame == 2
		if frame == 5:
			fleet.retire(moving)
			moving.presented = false
		var far := frame == 8 or frame == 9
		for actor: Actor in [moving, stopped]:
			if actor == moving and frame >= 5:
				continue
			actor.speed = 6.0 if actor == moving or frame == 17 else 0.0
			actor.metres += actor.speed / 60.0
			actor.along += actor.speed / 60.0
			actor.at = road.sample(actor.along)
			fleet.draw(actor, 10000.0 if far else 100.0, 1.0 / 60.0, frame)
			actor.presented = true
		fleet.finish(.25)
		fleet.present(.75)
		await RenderingServer.frame_post_draw
		var slot := 1 if frame < 5 else 0
		var body := model.distant.mesh if far else model.body.mesh
		var pose := Transform3D(Basis.looking_at(stopped.forward), previous.lerp(stopped.at, .75))
		var alpha := .75 if frame >= 2 and frame <= 12 else .65
		var state := body.get_instance_custom_data(slot)
		_check(body.visible_instance_count == slot + 1 and body.get_instance_transform(slot).is_equal_approx(pose)
				and absf(state.r - .1) < .003 and absf(state.a - alpha) < .003, "Queue body, paint or brake state")
		var wheels := model.wheels.mesh
		_check(wheels.visible_instance_count == (0 if far else (slot + 1) * 4), "Queue wheel count")
		if not far:
			var roll := Basis(Vector3.RIGHT, -lerpf(travel, stopped.metres, .75) / float(stopped.model.radius))
			for j in 4:
				var i := slot * 4 + j
				var wheel := pose * Transform3D(roll, model.mounts[j])
				_check(wheels.get_instance_transform(i).is_equal_approx(wheel)
						and absf(wheels.get_instance_custom_data(i).a - alpha) < .003, "Queue wheel pose or brake state")
	fleet.free()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("TRAFFIC_PRESENTATION_CHECK requires GPU instance readback")
		for node in [_lane, _camera, _car]:
			node.free()
		quit(1)
		return
	_setup()
	while _lane.tick < 144:
		await RenderingServer.frame_post_draw
		if _lane.tick > 0:
			_verify()
	_check(_moving > 100 and _wheels > 400 and _changes >= 6 and _hidden > 0, "Insufficient transition coverage")
	_check(_max_x - _min_x < .15, "Parallel camera and route travel became out of phase")
	var mesh := _lane._fleet._models[_lane.tracked.id].body.mesh
	var frozen := mesh.get_instance_transform(0)
	paused = true
	for i in 4:
		await RenderingServer.frame_post_draw
		_check(mesh.get_instance_transform(0) == frozen, "Pause changed the rendered pose")
	paused = false
	await physics_frame
	await RenderingServer.frame_post_draw
	_verify(true)
	root.remove_child(_lane)
	root.add_child(_lane)
	await physics_frame
	await RenderingServer.frame_post_draw
	_verify(true)
	var resumed := _lane.tick
	var hz := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 360
	var multiple := false
	for i in 8:
		await RenderingServer.frame_post_draw
		multiple = multiple or _lane.tick - _last_tick > 1
		_verify(_lane.tick == resumed)
	Engine.physics_ticks_per_second = hz
	_check(multiple, "Did not exercise two complete ticks in one frame")
	await _queue()
	print("TRAFFIC_PRESENTATION_CHECK ", JSON.stringify({"gpu": RenderingServer.get_video_adapter_name(),
			"frames": _frames, "moving": _moving, "lod": _changes, "retired": _hidden, "wheels": _wheels,
			"parallel_pixels_1080p": _max_x - _min_x, "errors": _errors}))
	quit(0 if _errors.is_empty() else 1)
