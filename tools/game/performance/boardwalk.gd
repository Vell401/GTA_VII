extends SceneTree

## godot --headless --path . --script res://tools/game/performance/boardwalk.gd
## godot --path . --rendering-method forward_plus --disable-vsync --script res://tools/game/performance/boardwalk.gd
## CPU measures animation, support and batch submission. GPU times only the isolated viewport.
const Crowd := preload("res://scripts/life/pedestrians.gd")
const DT := 1. / 60.
var cpu := DisplayServer.get_name() == "headless"
var screen := SubViewport.new()
var camera := Camera3D.new()
var draws := 0
var geometry := 0
var styles := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(screen)
	if not cpu and RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("Boardwalk GPU measurements require Forward+")
		quit(1)
		return
	screen.size = Vector2i(64, 64) if cpu else Vector2i(1920, 1080)
	screen.world_3d = World3D.new()
	screen.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	screen.add_child(sun)
	sun.look_at(Vector3(-.72, -.65, .85))
	var ground := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(floor_shape)
	screen.add_child(ground)
	if not cpu:
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		RenderingServer.viewport_set_measure_render_time(screen.get_viewport_rid(), true)
	await physics_frame
	await physics_frame
	for portrait: bool in ([false] if cpu else [false, true]):
		camera.fov = 23. if portrait else 58.
		camera.look_at_from_position(Vector3(.05, 1.57, -1.15) if portrait else Vector3(0, 1.62, 0),
				Vector3(0, 1.50, 0) if portrait else Vector3(0, 1., 7.))
		var series: Array[float] = []
		for i in 5:
			var value := await _measure(portrait)
			if not is_finite(value) or value <= 0.:
				push_error("Invalid Boardwalk sample in series %d, portrait=%s" % [i + 1, portrait])
				quit(1)
				return
			series.append(value)
		var sorted := series.duplicate()
		sorted.sort()
		print("BOARDWALK_PERF ", JSON.stringify({
			"scene": "lea" if portrait else "crowd", "godot": Engine.get_version_info().string,
			"device": OS.get_processor_name() if cpu else RenderingServer.get_video_adapter_name(),
			"renderer": "headless" if cpu else RenderingServer.get_current_rendering_method(),
			"size": str(screen.size), "shadows": false, "hz": 60, "warmup": 60 if cpu else 30,
			"samples": 300 if cpu else 60, "metric": "cpu_mean_us" if cpu else "gpu_median_ms",
			"series": series, "median": sorted[2], "lod_counts": [1, 0, 0] if portrait else [4, 20, 36],
			"body_hair_triangles": geometry, "body_variants": styles,
			"draw_calls": draws if not cpu else null,
		}))
	quit()

func _measure(portrait: bool) -> float:
	var crowd := Crowd.new()
	screen.add_child(crowd)
	if portrait:
		crowd.set_physics_process(false)
		var lea := Crowd.Walker.new()
		lea.width = 1.
		lea.scale = 1.
		lea.wear(Crowd.Cast.Look.LEA)
		crowd._people.append(lea)
		crowd._batches.setup(crowd, crowd._people)
	else:
		crowd.setup_controlled(60, null)
	var gpu: Array[float] = []
	var start := 0
	for frame in (360 if cpu else 90):
		if cpu and frame == 60:
			start = Time.get_ticks_usec()
		crowd.begin_walkers(DT)
		if portrait:
			crowd.draw_walker(0, Vector3.ZERO, Vector3.FORWARD.rotated(Vector3.UP, .27), 0., 0., 1.)
		else:
			for j in 60:
				var d := 2. + j if j < 24 else 12. + j
				crowd.draw_walker(j, Vector3(d*(.202*(j%6)-.505), 0, d), Vector3.FORWARD, frame*.02, 1.2, d*d)
		crowd.finish_walkers(Vector3.ZERO, DT)
		if not cpu:
			await RenderingServer.frame_post_draw
			if frame >= 30:
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(screen.get_viewport_rid()))
	var elapsed := Time.get_ticks_usec() - start
	var counts := Vector3i.ZERO
	geometry = 0
	var designs := {}
	for node: MultiMeshInstance3D in crowd.get_children():
		var title := String(node.name).rstrip("0123456789")
		var lod := ["Look", "MidLook", "FarLook"].find(title)
		var instances := node.multimesh.visible_instance_count
		if instances > 0 and (lod >= 0 or title.ends_with("Hair")):
			geometry += instances * node.multimesh.mesh.get_faces().size() / 3
		if lod >= 0:
			counts[lod] += instances
			if instances > 0:
				designs[String(node.name).trim_prefix(title)] = true
	styles = designs.size()
	if not cpu:
		draws = screen.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	crowd.free()
	if counts != (Vector3i(1, 0, 0) if portrait else Vector3i(4, 20, 36)):
		return NAN
	if cpu:
		return elapsed / 300.
	if draws <= 0 or gpu.any(func(ms: float) -> bool: return not is_finite(ms) or ms <= 0.):
		return NAN
	gpu.sort()
	return (gpu[29] + gpu[30]) * .5
