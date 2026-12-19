extends SceneTree

## Compare the same island on the same machine. Headless measures the
## editor → play → editor path. A display measures a standalone session.
const Document := preload("res://tools/city_editor/document.gd")
const Session := preload("res://scripts/game/session.gd")
const PLAN := "res://locations/luma_bay/island.json"
const VIEWS := [
	["avenue", Vector3(272, 1.8, -6.8), Vector3(160, 6, -3)],
	["aerial", Vector3(571, 230, 315), Vector3(140, 12, -95)],
	["island", Vector3(0, 3900, 1000), Vector3(0, 0, -200)],
	["ridge", Vector3(-650, 360, -2450), Vector3(-720, 5, -1500)],
]
const WARMUP_US := 1500000
const SAMPLE_US := 3000000


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if headless:
		root.size = Vector2i(1920, 1080)
	await process_frame
	print("ISLAND_RUN ", JSON.stringify({
		"godot": Engine.get_version_info().string, "cpu": OS.get_processor_name(),
		"renderer": "headless" if headless else RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "size": str(root.size),
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps,
	}))
	var ok: bool = await _editor() if headless else await _game()
	if not ok:
		push_error("Island benchmark could not finish the scenario")
	quit(0 if ok else 1)


func _stage(label: String, start: int) -> void:
	print("ISLAND_STAGE ", JSON.stringify({"stage": label, "ms": Time.get_ticks_msec() - start,
			"nodes": get_node_count(), "static_mib": OS.get_static_memory_usage() >> 20}))


func _editor() -> bool:
	var app := (load("res://scenes/city_editor.tscn") as PackedScene).instantiate()
	app.remember_panels = false
	root.add_child(app)
	for i in 12:
		await process_frame
	var start := Time.get_ticks_msec()
	app.command("island_example")
	_stage("open", start)
	if app.doc.title == Document.Starter.TITLE or not app.doc.load_problem.is_empty():
		push_error("Cannot open island " + app.doc.load_problem)
		app.free()
		return false
	for i in 20:
		await process_frame
	start = Time.get_ticks_msec()
	app.modes.open("play_plan")
	_stage("play", start)
	var game := app.modes.current as Session
	if not game:
		app.free()
		return false
	for i in 12:
		await process_frame
	var ok: bool = (game.district.plan.title == app.doc.title and game.district.motion != null
			and game.district.motion.rail_services.size() == 2)
	game.request_return()
	for i in 10:
		await process_frame
	ok = ok and app.visible and not app.modes.current
	app.free()
	print("ISLAND_RETURN ", ok)
	return ok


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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.focus_exited.disconnect(game._focus_lost)
	game.set_process_input(false)
	game.player.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	var camera := game.player.camera
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _measure("start")
	for view in VIEWS:
		camera.global_position = view[1]
		camera.look_at(view[2])
		await _measure(view[0])
	game._spawn_home()
	game.toggle_evening()
	await _measure("evening")
	var ok := camera.is_current() and game.lighting.evening and not paused
	game.free()
	return ok


func _measure(label: String) -> void:
	var warmup := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec() - warmup < WARMUP_US or frames < 20:
		await process_frame
		frames += 1
	var warm_ms := (Time.get_ticks_usec() - warmup) / 1000
	var times := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var viewport := root.get_viewport_rid()
	await process_frame
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < SAMPLE_US or times.size() < 30:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) * .001)
		last = now
		if times.size() % 10 == 0:
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	times.sort()
	cpu.sort()
	gpu.sort()
	print("ISLAND_VIEW ", JSON.stringify({
		"view": label, "warm_ms": warm_ms, "frames": times.size(),
		"fps": snappedf(times.size() * 1.0e6 / (last - start), .1),
		"median_ms": times[ceili(.5 * times.size()) - 1], "p95_ms": times[ceili(.95 * times.size()) - 1],
		"viewport_cpu_ms": cpu[ceili(.5 * cpu.size()) - 1], "viewport_gpu_ms": gpu[ceili(.5 * gpu.size()) - 1],
		"draws": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
	}))
	if "--capture" in OS.get_cmdline_user_args():
		# A walker crosses the start camera at the end of the sample.
		# Let the crossing finish outside the timed interval.
		if label == "start":
			await create_timer(1.25).timeout
		var error := root.get_texture().get_image().save_jpg("res://.godot/luma-bay-%s.jpg" % label, .95)
		if error != OK:
			push_error("Cannot save %s view. %s" % [label, error_string(error)])
