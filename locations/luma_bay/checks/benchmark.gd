extends SceneTree

## Compare the same island on the same machine. Headless measures the
## editor → play → editor path. With a display, --from-editor measures
## that same path and the default measures a standalone session.
## --devtool-play-island measures the direct launcher, then the restored editor.
## Add --only-play to stop before the editor rebuild. --trace includes
## counts of close details after each view settles.
const Document := preload("res://tools/city_editor/document.gd")
const Session := preload("res://scripts/game/session.gd")
const TrafficVisibility := preload("res://locations/luma_bay/checks/traffic_visibility.gd")
const PLAN := "res://locations/luma_bay/island.json"
const VIEWS := [
	["avenue", Vector3(272, 1.8, -6.8), Vector3(160, 6, -3)],
	["aerial", Vector3(571, 230, 315), Vector3(140, 12, -95)],
	["island", Vector3(0, 3900, 1000), Vector3(0, 0, -200)],
	["ridge", Vector3(-650, 360, -2450), Vector3(-720, 5, -1500)],
]
const WARMUP_US := 1500000
const SAMPLE_US := 3000000
const TARGET_FPS := 165
const BUDGET_MS := 1000.0 / TARGET_FPS
var _ticks := 0
var _renders := 0
var _valid := true
var _observed := 0
var _over_budget := 0
var _trace := false
var _pre_draw := 0
var _post_draw := 0
var _physics_start := 0
var _sweep_start := 0
var _sweep: Node
var _district: Session.District


## High FPS can still repeat a camera pose if it only advances at 60 Hz.
## Observe the meshes submitted for drawing, not the physical hitbox.
class DriveFrames:
	var car: Session.Fleet.Car
	var camera: Camera3D
	var previous_eye := Vector3.INF
	var previous_body := Vector3.INF
	var pairs := 0
	var camera_repeats := 0
	var body_repeats := 0

	func _init(vehicle: Session.Fleet.Car, view: Camera3D) -> void:
		car = vehicle
		camera = view

	func sample() -> void:
		if not is_instance_valid(car) or not is_instance_valid(camera) or car.speed_kmh() <= 20.0:
			previous_eye = Vector3.INF
			return
		var eye := camera.global_position
		var body := car._rig._body.global_position
		if previous_eye.is_finite():
			pairs += 1
			camera_repeats += int(eye == previous_eye)
			body_repeats += int(body == previous_body)
		previous_eye = eye
		previous_body = body


func _initialize() -> void:
	_trace = "--trace" in OS.get_cmdline_user_args()
	physics_frame.connect(_tick)
	if _trace:
		RenderingServer.frame_pre_draw.connect(func(): _pre_draw = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(_drawn)
	_run.call_deferred()


func _tick() -> void:
	_ticks += 1
	if _trace and not _physics_start:
		_physics_start = Time.get_ticks_usec()


func _drawn() -> void:
	_renders += 1
	if _trace:
		_post_draw = Time.get_ticks_usec()


func _run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if headless:
		root.size = Vector2i(1920, 1080)
	await process_frame
	print("ISLAND_RUN ", JSON.stringify({
		"godot": Engine.get_version_info().string, "cpu": OS.get_processor_name(),
		"renderer": "headless" if headless else RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"worker_limit": ProjectSettings.get_setting("threading/worker_pool/max_threads"),
		"physics_hz": Engine.physics_ticks_per_second, "max_steps": Engine.max_physics_steps_per_frame,
		"gpu": RenderingServer.get_video_adapter_name(), "size": str(root.size),
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps,
	}))
	var options := OS.get_cmdline_user_args()
	var from_editor := headless or "--from-editor" in options or "--editor-motion" in options \
			or "--devtool-play-island" in options
	var ok: bool = await _editor() if from_editor else await _game()
	ok = ok and _valid
	if not headless:
		print("ISLAND_BUDGET ", JSON.stringify({"valid": ok and _observed > 0,
				"target_fps": TARGET_FPS, "frames": _observed, "over_budget": _over_budget,
				"met": ok and _observed > 0 and _over_budget == 0}))
	if not ok:
		push_error("Island benchmark could not finish the scenario")
	if "--require-165" in options and (_over_budget or not _observed):
		push_error("Frame-time target was not met")
		ok = false
	quit(0 if ok else 1)


func _stage(label: String, start: int) -> void:
	print("ISLAND_STAGE ", JSON.stringify({"stage": label, "ms": Time.get_ticks_msec() - start,
			"nodes": get_node_count(), "static_mib": OS.get_static_memory_usage() >> 20}))


func _has_rail(motion: Document.CityMotion) -> bool:
	var services: Variant = motion.get(&"rail_services") if motion else null
	return services is Array and services.size() == 2


func _ready_to_measure(plan: Document, motion: Document.CityMotion) -> bool:
	# A missing import can leave the plan title intact and the world empty.
	# Reject a partial build before sampling any of its cameras.
	if not plan or not plan.layout or plan.layout.pieces.is_empty() or not _has_rail(motion):
		push_error("Island roads or rail services missing. Check the Godot import log.")
		return false
	var crowd := motion._contacts.promenade if motion._contacts else null
	if not crowd and is_instance_valid(motion._editor_walkers):
		crowd = motion._editor_walkers._crowd
	print("ISLAND_PLAN ", JSON.stringify({
		"mode": "play" if motion._contacts else "editor", "pieces": plan.layout.pieces.size(),
		"objects": plan.objects.size(), "surfaces": plan.surfaces.size(), "strokes": plan.plantings.size(),
		"route_actors": motion.actors.size(), "parked": motion._parked.size(),
		"walkers": crowd.walkers.size() if crowd else 0,
	}))
	return true


func _editor() -> bool:
	var direct := "--devtool-play-island" in OS.get_cmdline_user_args()
	var start := Time.get_ticks_msec()
	var app := (load("res://scenes/city_editor.tscn") as PackedScene).instantiate()
	app.remember_panels = false
	root.add_child(app)
	if direct:
		# The launcher opens the game first and builds the editable plan
		# only after the session is gone. Never load a second copy here.
		for i in 4:
			await process_frame
		_stage("direct", start)
	else:
		for i in 12:
			await process_frame
		start = Time.get_ticks_msec()
		# Use the same template loader as the island launcher. The benchmark
		# starts with a fresh document and has no modal changes to confirm.
		app._file_result("island_example", PLAN)
		_stage("open", start)
		if not await _editor_views(app):
			app.free()
			return false
		start = Time.get_ticks_msec()
		app.modes.open("play_plan")
		_stage("play", start)
	var game := app.modes.current as Session
	if not game or not game.district or not _ready_to_measure(game.district.plan, game.district.motion):
		app.free()
		return false
	var title: String = game.district.plan.title
	_district = game.district
	var ok: bool = title == app.doc.title
	if direct:
		ok = app.doc.objects.is_empty() and not app.visible
		print("ISLAND_DIRECT ", ok)
	var completed := true
	if DisplayServer.get_name() != "headless":
		completed = await _views(game)
	elif _trace:
		_resident("initial")
	if not direct:
		for i in 12:
			await process_frame
	ok = ok and game.district.plan.title == title and _has_rail(game.district.motion)
	if direct and "--only-play" in OS.get_cmdline_user_args():
		app.free()
		print("ISLAND_PLAY ", ok and completed)
		return ok and completed
	start = Time.get_ticks_msec()
	game.request_return()
	for i in 10:
		await process_frame
	ok = ok and app.visible and not app.modes.current
	if direct:
		_stage("editor_after", start)
		ok = ok and not is_instance_valid(game) and app.doc.title == title \
				and not app.doc.dirty and app.doc.file_path.is_empty()
		if ok:
			ok = await _editor_views(app)
	if ok and _valid and DisplayServer.get_name() != "headless" and "--traffic" in OS.get_cmdline_user_args():
		ok = await TrafficVisibility.new().verify(app.motion, app.camera, "editor")
	app.free()
	print("ISLAND_RETURN ", ok)
	return ok and completed


func _editor_views(app: Node) -> bool:
	if app.doc.title == Document.Starter.TITLE or not app.doc.load_problem.is_empty():
		push_error("Cannot open island " + app.doc.load_problem)
		return false
	for i in 20:
		await process_frame
	if not _ready_to_measure(app.doc, app.motion):
		return false
	if DisplayServer.get_name() != "headless":
		await _measure("editor", app.viewport)
		if "--editor-motion" in OS.get_cmdline_user_args():
			# Pass the real camera updates through navigation and the editor
			# overlays. This includes LOD changes, picking and live traffic.
			var eye: Vector3 = app.camera.global_position
			var focus: Vector3 = eye - app.camera.global_basis.z * 300.0
			_sweep = app.navigation
			_sweep_start = Time.get_ticks_usec()
			process_frame.connect(_orbit)
			await _measure("editor_motion", app.viewport)
			process_frame.disconnect(_orbit)
			_sweep = null
			app.navigation.frame_from(eye, focus)
			for i in 12:
				await process_frame
	return true


func _orbit() -> void:
	var seconds := (Time.get_ticks_usec() - _sweep_start) * .000001
	var focus := Vector3(130, 23, -100)
	var radial := Vector3(216, 77, 206).rotated(Vector3.UP, sin(seconds * 1.08) * .66)
	_sweep.frame_from(focus + radial, focus)


func _game() -> bool:
	var doc := Document.new()
	var start := Time.get_ticks_msec()
	if doc.load_json(PLAN) != OK:
		push_error(doc.load_problem)
		return false
	_stage("load_json", start)
	start = Time.get_ticks_msec()
	var game := Session.new()
	root.add_child(game)
	if game.start(doc, false) != OK:
		game.free()
		return false
	_stage("build", start)
	if not game.district or not _ready_to_measure(game.district.plan, game.district.motion):
		game.free()
		return false
	var ok := await _views(game)
	game.free()
	return ok


func _views(game: Session) -> bool:
	_district = game.district
	root.focus_exited.disconnect(game._focus_lost)
	# A long direct start can lose focus before the first four frames
	# settle. Resume that startup pause only in the automated session.
	if paused and game.ui.pause_menu.visible:
		game.resume()
		print("ISLAND_RESUMED true")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused or not game.player.enabled or not _district.can_process():
		push_error("Island simulation is inactive before the first sample")
		return false
	game.set_process_input(false)
	game.player.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	var camera := game.player.camera
	await _measure("start")
	for view in VIEWS:
		if not _valid:
			return false
		camera.global_position = view[1]
		camera.look_at(view[2])
		await _measure(view[0])
	game._spawn_home()
	game.toggle_evening()
	await _measure("evening")
	if not camera.is_current() or not game.lighting.evening or paused:
		return false
	var options := OS.get_cmdline_user_args()
	if "--drive" in options or "--brake" in options or "--walk" in options:
		game.toggle_evening()
		game.player.set_physics_process(true)
		if "--drive" in options and not await _travel(game, true):
			return false
		if "--brake" in options:
			if game.player.vehicle:
				game.return_home()
			if not await _travel(game, true, true):
				return false
		if "--walk" in options:
			game.return_home()
			if not await _travel(game, false):
				return false
	if _valid and "--traffic" in options:
		game.return_home()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		game.player.set_physics_process(false)
		return await TrafficVisibility.new().verify(game.district.motion, camera, "play")
	return true


## Use the real input, player controller, chase camera and speed-dependent
## chart zoom. Count chart rebuilds over the entire trip including warmup.
func _travel(game: Session, driving: bool, braking := false) -> bool:
	if driving and not game.select_vehicle("juniper"):
		return false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for tick in 45:
		await physics_frame
	var subject: Node3D = game.player.vehicle if driving else game.player
	var poses := DriveFrames.new(subject, game.player.camera) if driving and _trace else null
	var start := subject.global_position
	var marks := game.district.get_node_or_null(^"SkidMarks") as MultiMeshInstance3D
	var initial_segments := marks.multimesh.visible_instance_count if marks and marks.multimesh else 0
	var redraws := [0]
	var count_draw := func(): redraws[0] += 1
	game.ui.minimap._chart.draw.connect(count_draw)
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	# Start at a full frame boundary. The usual warmup otherwise hides
	# the very first acceleration, including work triggered by the input.
	var launch_at := 0
	if driving and "--launch" in OS.get_cmdline_user_args():
		await process_frame
		launch_at = Time.get_ticks_usec()
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	var brake := InputEventKey.new()
	brake.keycode = KEY_SPACE
	brake.physical_keycode = KEY_SPACE
	var began := _ticks
	var restores := [0]
	# Apply the handbrake inside the measured interval, independent of
	# whether traffic happens to block this particular trip.
	var manoeuvre := func():
		var elapsed := _ticks - began
		if braking and (elapsed == 180 or elapsed == 225):
			brake.pressed = elapsed == 180
			key.pressed = not brake.pressed
			Input.parse_input_event(key)
			Input.parse_input_event(brake)
			Input.flush_buffered_events()
		else:
			# This automated session bypasses the normal focus-loss pause.
			# The OS may still release the synthetic key when a window opens.
			var held := key if key.pressed else brake
			if not Input.is_physical_key_pressed(held.physical_keycode):
				# Several catch-up ticks can fall in the same display frame.
				Input.parse_input_event(held.duplicate())
				Input.flush_buffered_events()
				restores[0] += 1
	physics_frame.connect(manoeuvre)
	await _measure("brake" if braking else ("drive" if driving else "walk"), root, launch_at, poses)
	physics_frame.disconnect(manoeuvre)
	if braking:
		brake.pressed = false
		Input.parse_input_event(brake)
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	game.ui.minimap._chart.draw.disconnect(count_draw)
	if paused or not is_instance_valid(subject):
		return false
	var distance := start.distance_to(subject.global_position)
	var result := {"start": str(start), "end": str(subject.global_position),
			"distance_m": distance, "input_restores": restores[0], "background_redraws": redraws[0]}
	if driving:
		if game.player.vehicle != subject:
			return false
		result.speed_kmh = game.player.vehicle.speed_kmh()
		if poses:
			result.moving_pairs = poses.pairs
			result.camera_repeats = poses.camera_repeats
			result.body_repeats = poses.body_repeats
		if marks and marks.multimesh:
			result.tyre_segments = marks.multimesh.visible_instance_count
		if braking:
			print("ISLAND_BRAKE ", JSON.stringify(result))
			return distance > 10.0 and (not marks or result.get("tyre_segments", 0) > initial_segments)
		print("ISLAND_DRIVE ", JSON.stringify(result))
		return distance > 10.0
	print("ISLAND_WALK ", JSON.stringify(result))
	return distance > 1.0 and not game.player.vehicle


## Read the live sets outside the timing window. The resident meshes
## include prefetch and hysteresis, so their count differs from draws.
func _resident(label: String) -> void:
	if not is_instance_valid(_district):
		return
	var blocks := _district.plan.details
	var cars := _district.get_node_or_null(^"ParkedDetails") as Session.District.ParkedDetails
	var plants := _district.plan._planting_node
	var window_sources := 0
	if blocks:
		for cell in blocks._active:
			if cell.windows:
				for i in cell.count:
					var anchor := cell.objects[i]
					if is_instance_valid(anchor) and anchor.window:
						window_sources += 1
	var trees := 0
	var grass := 0
	if plants:
		for tile in plants._groves:
			trees += int(tile.detail != null)
			grass += int(tile.low != null)
	print("ISLAND_RESIDENT ", JSON.stringify({
		"view": label, "nodes": get_node_count(),
		"objects": blocks.streamed if blocks else 0, "close": blocks.resident if blocks else 0,
		"window_sources": window_sources,
		"loading_cells": blocks._load.size() if blocks else 0, "retiring_cells": blocks._drop.size() if blocks else 0,
		"parked_close": cars._near.size() if cars else 0, "trees": trees, "grass": grass,
	}))


func _measure(label: String, target: Viewport = root, launch_at := 0, poses: DriveFrames = null) -> void:
	var viewport := target.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var warm_ms := 0
	var warm_peak := 0
	if not launch_at:
		var warmup := Time.get_ticks_usec()
		var previous := warmup
		var frames := 0
		while Time.get_ticks_usec() - warmup < WARMUP_US or frames < 20:
			await process_frame
			frames += 1
			var now := Time.get_ticks_usec()
			warm_peak = maxi(warm_peak, now - previous)
			previous = now
		warm_ms = (Time.get_ticks_usec() - warmup) / 1000
		await process_frame
	var times := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var steps := PackedInt32Array()
	var spans := PackedInt64Array()
	var start := launch_at if launch_at else Time.get_ticks_usec()
	var last := start
	var previous_ticks := _ticks
	var first_render := _renders
	# SceneTree.physics_frame also fires while gameplay is paused. Check
	# the live solver independently so a frozen street cannot pass as FPS.
	var live := is_instance_valid(_district)
	var first_step := _district.motion._contacts._frame if live else 0
	_physics_start = 0
	var duration := SAMPLE_US * (3 if "--long" in OS.get_cmdline_user_args() else 1)
	if launch_at:
		duration += WARMUP_US
	var launch_frames := 0
	if poses:
		RenderingServer.frame_pre_draw.connect(poses.sample)
	while last - start < duration or times.size() < 30:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) * .001)
		if launch_at and last - start < WARMUP_US:
			launch_frames += 1
		if _trace:
			# One interval runs from process_frame to the next. The trailing
			# physics work belongs to the next tick, after the previous draw.
			spans.append(_pre_draw - last)
			spans.append(_post_draw - _pre_draw)
			spans.append((_physics_start if _physics_start else now) - _post_draw)
			spans.append(now - _physics_start if _physics_start else 0)
			_physics_start = 0
		steps.append(_ticks - previous_ticks)
		previous_ticks = _ticks
		last = now
		if times.size() % 10 == 0:
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	if poses:
		RenderingServer.frame_pre_draw.disconnect(poses.sample)
	var late := 0
	var late_with_physics := 0
	var physics_frames := 0
	var physics_ticks := 0
	var physics_us := 0
	var catchup_frames := 0
	var max_ticks := 0
	var over_16 := 0
	var launch_max_ms := 0.0
	for i in times.size():
		if i < launch_frames:
			launch_max_ms = maxf(launch_max_ms, times[i])
		physics_frames += int(steps[i] > 0)
		physics_ticks += steps[i]
		catchup_frames += int(steps[i] > 1)
		max_ticks = maxi(max_ticks, steps[i])
		if _trace:
			physics_us += spans[4*i+3]
		if times[i] > BUDGET_MS:
			late += 1
			late_with_physics += int(steps[i] > 0)
		if times[i] > 1000.0 / 60.0:
			over_16 += 1
	_observed += times.size()
	_over_budget += late
	if _trace:
		var path := "res://.godot/luma-bay-%s.csv" % label
		var trace := FileAccess.open(path, FileAccess.WRITE)
		if trace:
			trace.store_csv_line(["frame", "elapsed_us", "physics_ticks", "before_draw_us",
					"draw_us", "after_draw_us", "physics_us"])
			for i in times.size():
				trace.store_csv_line([str(i), str(roundi(times[i] * 1000.0)), str(steps[i]),
						str(spans[4*i]), str(spans[4*i+1]), str(spans[4*i+2]), str(spans[4*i+3])])
			trace.close()
		else:
			push_error("Cannot write frame times to " + path)
			_valid = false
	times.sort()
	cpu.sort()
	gpu.sort()
	# A minimized or occluded window can still run the main loop, returning
	# stale viewport counters. Never present those iterations as rendered FPS.
	var rendered := _renders - first_render
	var valid := rendered == times.size() and target.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) > 0
	if not valid:
		_valid = false
		push_error("Incomplete rendering in %s (%d draws for %d frames)" % [label, rendered, times.size()])
	var solved := _district.motion._contacts._frame - first_step if live else 0
	if live and (paused or not _district.can_process() or solved <= 0 or solved != physics_ticks):
		push_error("Incomplete simulation in %s (%d traffic steps for %d physics ticks)" % [label, solved, physics_ticks])
		valid = false
		_valid = false
	if _trace:
		_resident(label)
	print("ISLAND_VIEW ", JSON.stringify({
		"view": label, "warm_ms": warm_ms, "frames": times.size(),
		"warm_peak_ms": warm_peak * .001 if not launch_at else null,
		"launch_frames": launch_frames, "launch_max_ms": launch_max_ms,
		"rendered": rendered, "valid": valid,
		"target_fps": TARGET_FPS, "over_budget": late, "over_60hz": over_16,
		"physics_frames": physics_frames, "late_with_physics": late_with_physics,
		"physics_ticks": physics_ticks, "catchup_frames": catchup_frames, "max_ticks": max_ticks,
		"traffic_steps": solved if live else null,
		"ticks_per_second": snappedf(physics_ticks * 1.0e6 / (last - start), .1),
		"physics_ms_per_tick": snappedf(physics_us * .001 / physics_ticks, .001) if _trace and physics_ticks else null,
		"fps": snappedf(rendered * 1.0e6 / (last - start), .1),
		"median_ms": times[ceili(.5 * times.size()) - 1], "p95_ms": times[ceili(.95 * times.size()) - 1],
		"p99_ms": times[ceili(.99 * times.size()) - 1], "max_ms": times[-1],
		"viewport_cpu_ms": cpu[ceili(.5 * cpu.size()) - 1], "viewport_gpu_ms": gpu[ceili(.5 * gpu.size()) - 1],
		"draws": target.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": target.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"shadow_draws": target.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"shadow_primitives": target.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
	}))
	if "--capture" in OS.get_cmdline_user_args():
		# A walker crosses the start camera at the end of the sample.
		# Let the crossing finish outside the timed interval.
		if label == "start":
			await create_timer(1.25).timeout
		var error := root.get_texture().get_image().save_jpg("res://.godot/luma-bay-%s.jpg" % label, .95)
		if error != OK:
			push_error("Cannot save %s view. %s" % [label, error_string(error)])
