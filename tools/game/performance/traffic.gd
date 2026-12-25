extends SceneTree

## godot --path . --resolution 1920x1080 --disable-vsync --audio-driver Dummy \
##   --script res://tools/game/performance/traffic.gd -- dense
## Use "stock" to keep the island's normal routes, "rush" for 192 requests
## or "hidden" to hide road vehicles with all actors still simulated.
## Add plan=res://.../island.json to compare the same archived layout.
const Document := preload("res://tools/city_editor/document.gd")
const Session := preload("res://scripts/game/session.gd")
const Motion := preload("res://scripts/mobility/city_motion.gd")
const PLAN := "res://locations/luma_bay/island.json"
const WARM := 3.0
const DURATION := 10.0
const SAMPLE_INTERVAL := 10
var game := Session.new()
var motion: Motion
var camera: Camera3D
var rendered := 0
var timings := PackedFloat64Array()
var near_count := PackedInt32Array()
var far_count := PackedInt32Array()
var visible := PackedInt32Array()
var shadows := PackedInt32Array()
var draws := PackedInt32Array()
var viewport_cpu := PackedFloat64Array()
var viewport_gpu := PackedFloat64Array()
var swaps := 0
var physics_cars := PackedInt32Array()
var pending := PackedInt32Array()
var waiting := PackedInt32Array()
var last_detail := {}
var physics_times := PackedFloat64Array()


class PhysicsTimer extends Node:
	var start := 0
	var ticks := 0
	var history: PackedFloat64Array

	func begin() -> void:
		ticks += 1
		start = Time.get_ticks_usec()

	func _physics_process(_dt: float) -> void:
		if start:
			history.append((Time.get_ticks_usec() - start) * .001)


func _initialize() -> void:
	_run.call_deferred()


func _queue_traffic(doc: Document, per_lane: int) -> void:
	# Two lanes each way on the Centro avenue through the monorail station.
	# Let the production route resolver, signal and car-following code run.
	doc.routes = doc.routes.filter(func(r: Dictionary): return r.mode not in ["car", "bus"])
	for offset in [-5.2, -1.8, 1.8, 5.2]:
		var points := [[36., .015, -86.63 + offset], [221.62, .015, -88.62 + offset],
				[291., .015, -89.19 + offset]]
		if offset < 0:
			points.reverse()
		doc.routes.append({"mode": "car", "points": points, "loop": false, "count": per_lane})


func _pose(phase: float) -> void:
	var x := lerpf(261., 116., phase)
	var z := -88.62 - (x - 221.62) * .0108 - 1.8
	camera.look_at_from_position(Vector3(x, 3.05, z), Vector3(x - 24., 1.40, z + .26))


func _sample() -> void:
	var near_vehicles := 0
	var far_vehicles := 0
	var contacts := 0
	var queued := 0
	for group: Motion.Fleet.Model in motion._fleet._models.values():
		near_vehicles += group.body.mesh.visible_instance_count
		far_vehicles += group.distant.mesh.visible_instance_count
	for car in motion.actors:
		if not car.active or car.finished:
			queued += 1
		if car.physical and car.mode == "car":
			contacts += 1
		if car.mode != "car" or not car.presented:
			continue
		if last_detail.has(car) and last_detail[car] != car.detailed:
			swaps += 1
		last_detail[car] = car.detailed
	near_count.append(near_vehicles)
	far_count.append(far_vehicles)
	physics_cars.append(contacts)
	waiting.append(queued)
	pending.append(int(motion._prediction != null and motion._prediction._task != -1))
	visible.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	shadows.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	viewport_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
	viewport_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))


static func _avg(values) -> float:
	var total := 0.
	for value in values:
		total += value
	return snappedf(total / values.size(), .01)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a real viewport for the traffic benchmark")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var plan := PLAN
	for arg in args:
		if arg.begins_with("plan="):
			plan = arg.trim_prefix("plan=")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(2560, 1440) if "qhd" in args else Vector2i(1920, 1080)
	await process_frame
	var doc := Document.new()
	if doc.load_json(plan) != OK:
		push_error(doc.load_problem)
		quit(1)
		return
	var per_lane := 48 if "rush" in args else 24
	if "stock" not in args:
		_queue_traffic(doc, per_lane)
	root.add_child(game)
	if game.start(doc, "evening" in args) != OK:
		quit(1)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.focus_exited.disconnect(game._focus_lost)
	game.set_process_input(false)
	game.player.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	camera = game.player.camera
	motion = game.district.motion
	var total := motion.actors.filter(func(car): return car.mode == "car").size()
	var models := {}
	for car in motion.actors:
		if car.mode == "car":
			models[car.id] = models.get(car.id, 0) + 1
	if not motion._fleet or ("stock" not in args and total != 4 * per_lane):
		push_error("Traffic routes resolved to %d cars" % total)
		quit(1)
		return
	if "hidden" in args:
		motion._fleet.hide()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var timer := PhysicsTimer.new()
	timer.history = physics_times
	timer.process_physics_priority = 1000
	game.add_child(timer)
	physics_frame.connect(timer.begin)
	RenderingServer.frame_post_draw.connect(func(): rendered += 1)
	_pose(0.)
	var warm_start := Time.get_ticks_usec()
	var start := warm_start
	while start - warm_start < WARM * 1.0e6:
		await process_frame
		start = Time.get_ticks_usec()
	if "shot" in args:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://.godot/traffic-scene.jpg", .96)
		game.free()
		print("TRAFFIC_BENCH shot")
		quit()
		return
	await process_frame
	var first_tick := timer.ticks
	var first_frame := rendered
	physics_times.clear()
	start = Time.get_ticks_usec()
	var last := start
	var slow := 0
	var over_33 := 0
	var previous_ticks := 0
	var worst_ms := 0.0
	var worst_frame := {}
	while last - start < DURATION * 1.0e6:
		_pose((last - start) / (DURATION * 1.0e6))
		if timings.size() % SAMPLE_INTERVAL == 0:
			_sample()
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) * .001
		timings.append(ms)
		slow += int(ms > 1000. / 60.)
		over_33 += int(ms > 1000. / 30.)
		# Physics callbacks executed between these exact process_frame
		# signals. GPU timers are asynchronous, so do not attribute an
		# individual stall to the last GPU reading or subtract it here.
		if ms > worst_ms:
			worst_ms = ms
			var physics_ms := 0.0
			for i in range(previous_ticks, physics_times.size()):
				physics_ms += physics_times[i]
			worst_frame = {"frame": timings.size(), "elapsed_s": snappedf((now - start) * 1.0e-6, .001),
					"ticks": physics_times.size() - previous_ticks, "physics_ms": snappedf(physics_ms, .001)}
		previous_ticks = physics_times.size()
		last = now
	var elapsed := (last - start) * 1.0e-6
	var n := timings.size()
	var frames := rendered - first_frame
	var hz := (timer.ticks - first_tick) / elapsed
	var valid := not paused and camera.is_current() and frames >= n - 1 and n > 10 \
			and absf(hz - Engine.physics_ticks_per_second) < 3. and swaps > 0
	timings.sort()
	physics_times.sort()
	print("TRAFFIC_BENCH ", JSON.stringify({
		"args": args, "plan": plan, "objects": doc.objects.size(),
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(),
		"resolution": str(root.get_texture().get_size()), "scale": root.scaling_3d_scale,
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps,
		"warmup_s": WARM, "seconds": snappedf(elapsed, .001), "frames": frames,
		"fps": snappedf(frames / elapsed, .1), "physics_hz": snappedf(hz, .1),
		"p50_ms": timings[ceili(.50*n)-1], "p95_ms": timings[ceili(.95*n)-1],
		"p99_ms": timings[ceili(.99*n)-1], "max_ms": timings[n-1], "over_16ms": slow,
		"over_33ms": over_33, "worst_frame": worst_frame, "models": models,
		"actors": total, "near": _avg(near_count), "far": _avg(far_count), "swaps": swaps,
		"contacts": _avg(physics_cars), "waiting": _avg(waiting), "worker_pending": _avg(pending),
		"tick_ms": _avg(physics_times), "p95_tick_ms": physics_times[ceili(.95 * physics_times.size()) - 1],
		"primitives": _avg(visible), "shadow_primitives": _avg(shadows), "draws": _avg(draws),
		"cpu_ms": _avg(viewport_cpu), "gpu_ms": _avg(viewport_gpu), "valid": valid,
	}))
	game.free()
	quit(0 if valid else 1)
