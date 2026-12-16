extends SceneTree

## godot --path . --audio-driver Dummy --script res://tools/game/performance/juniper.gd -- flight --qhd
## Four 12 s passes, city/runway/runway/city. Add --once for a single city pass.
## Project interpolation and VSync apply unless overridden. For uncapped results
## put --disable-vsync BEFORE --script. Measurements exclude capture and file I/O.
const Session := preload("res://scripts/game/session.gd")
const Air := preload("res://scripts/game/transit/aircraft.gd")
const Variants := preload("res://tools/game/performance/variants.gd")
const OUTPUT := "res://.godot/juniper-perf/"
const RESOLUTION := Vector2i(2560, 1440)
const SPEED := 78.0
const PROBE_EVERY := 5
const USAGE := "Use -- flight [--once] | scan | models | ab [x y z pan_deg [cases...]]" + \
		" with optional --qhd, --evening, --interpolate or --no-interpolation."

var game: Session
var jet: Air
var viewport: RID
var results: FileAccess
var args := Array(OS.get_cmdline_user_args())
var folder := ""
var failure := ""


class PoseTrack:
	var node: Node3D
	var last: Transform3D
	var since: int
	var max_hold := 0
	var changes := 0
	var z: Array[float] = []

	func _init(target: Node3D, start: int) -> void:
		node = target
		last = node.get_global_transform_interpolated()
		since = start

	func sample(now: int) -> void:
		var pose := node.get_global_transform_interpolated()
		z.append(pose.origin.z)
		max_hold = maxi(max_hold, now - since)
		if not last.is_equal_approx(pose):
			changes += 1
			since = now
			last = pose


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _benchmark()
	if results:
		results.close()
	if is_instance_valid(game):
		game.free()
	if not failure.is_empty():
		push_error(failure)
		quit(1)
		return
	print("JUNIPER_DONE ", folder)
	# Release the stopped aircraft audio stream before destroying the tree.
	for i in 12:
		await process_frame
	quit()


func _benchmark() -> void:
	if DisplayServer.get_name() == "headless" or "--fixed-fps" in OS.get_cmdline_args():
		failure = "Run with a display and the real clock."
		return
	var interpolate := args.has("--interpolate")
	var control := args.has("--no-interpolation")
	var qhd := args.has("--qhd")
	var evening := args.has("--evening")
	for flag in ["--qhd", "--evening", "--interpolate", "--no-interpolation"]:
		args.erase(flag)
	var mode := "flight" if args.is_empty() else str(args.pop_front())
	if (interpolate and control) or not _valid_args(mode):
		failure = USAGE
		return
	# All static instances must enter the tree in the requested mode.
	if interpolate or control:
		physics_interpolation = interpolate
	# The editor host disables canvas scaling before starting play mode.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if qhd:
		root.borderless = true
		root.size = RESOLUTION
	await process_frame
	if qhd and root.get_texture().get_size() != Vector2(RESOLUTION):
		failure = "Unexpected render size %s" % root.get_texture().get_size()
		return
	# Some engine builds consume --fixed-fps before exposing command line
	# arguments. Check that the simulation clock follows a delayed frame.
	var before := root.get_process_delta_time()
	OS.delay_msec(70)
	await process_frame
	var delayed := root.get_process_delta_time()
	await process_frame
	if is_equal_approx(before, delayed) and is_equal_approx(delayed, root.get_process_delta_time()):
		failure = "Clock did not react to a delayed frame. Remove --fixed-fps."
		return
	folder = OUTPUT + mode + "-" + str(OS.get_process_id()) + "/"
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		failure = "Cannot create " + folder
		return
	results = FileAccess.open(folder + "results.jsonl", FileAccess.WRITE)
	if not results:
		failure = "Cannot open results file in " + folder
		return
	game = Session.new()
	root.add_child(game)
	var error := game.start(null, evening)
	if error != OK:
		failure = "Cannot start game session. " + error_string(error)
		return
	if not game.select_vehicle("aster_sj90") or not game.player.vehicle is Air:
		failure = "Could not board Aster"
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.focus_exited.disconnect(game._focus_lost)
	game.set_process_input(false)
	game.player.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	jet = game.player.vehicle
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await physics_frame
	_pose(Vector3(235, 34, 130), 20.0)
	var initial := Time.get_ticks_usec()
	var warm := await _warm(2.0, 50)
	var camera_mode := game.player.camera.is_physics_interpolated_and_enabled()
	var model_mode := jet.model.is_physics_interpolated_and_enabled()
	if (interpolate or control) and (physics_interpolation != interpolate \
			or camera_mode != interpolate or model_mode != interpolate):
		failure = "Interpolation mismatch. Requested %s, tree %s, camera %s, model %s." % [
				interpolate, physics_interpolation, camera_mode, model_mode]
		return
	_log("JUNIPER_RUN", {
		"version": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(),
		"size": str(root.get_texture().get_size()), "scale": root.scaling_3d_scale,
		"msaa": root.msaa_3d, "taa": root.use_taa, "lod": root.mesh_lod_threshold,
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps,
		"physics_hz": Engine.physics_ticks_per_second, "interpolation": physics_interpolation,
		"camera_interpolated": camera_mode, "model_interpolated": model_mode,
		"warmup_frames": warm, "warmup_s": (Time.get_ticks_usec() - initial) * 1.0e-6,
		"args": OS.get_cmdline_user_args(), "folder": ProjectSettings.globalize_path(folder),
	})
	if not failure.is_empty():
		return
	match mode:
		"scan":
			await _scan()
		"ab", "models":
			await _ab(mode)
		"flight":
			await _flight()


func _valid_args(mode: String) -> bool:
	if mode == "flight":
		return args.is_empty() or args == ["--once"]
	if mode == "ab" and args.size() >= 4:
		for i in 4:
			if not args[i].is_valid_float() or not is_finite(args[i].to_float()):
				return false
		return true
	return mode in ["scan", "models", "ab"] and args.is_empty()


func _log(tag: String, data: Dictionary) -> void:
	data["kind"] = tag
	var line := JSON.stringify(data)
	print(tag, " ", line)
	results.store_line(line)
	results.flush()
	if results.get_error() != OK:
		failure = "Failed writing " + results.get_path()


func _pose(at: Vector3, right: float) -> void:
	jet.reset_at(Transform3D(Basis.IDENTITY, at))
	jet.grounded = false
	jet.velocity = Vector3.FORWARD * SPEED
	jet._wing.power = pow(SPEED / Air.AIRFRAMES.aster_sj90.speed, 2.0)
	jet._wing.flaps = 0.0
	jet.drive({}, 1.0 / 120.0)
	jet.global_position = at
	game.player.global_position = at
	var view := game.player.camera
	view.take_seat(jet, false)
	view.turn(Vector2(deg_to_rad(right) / view.SENSITIVITY, 0), true, false)
	view.ride(jet, false, 0.0)
	jet.reset_physics_interpolation()
	game.player.reset_physics_interpolation()
	game._update_hud()


func _scan() -> void:
	var best := {}
	for i in 22:
		var at := Vector3(235, 34, 130 - 51 * i)
		_pose(at, 20.0)
		var row := await _measure("scan-%02d" % i, 0.23)
		if not failure.is_empty():
			return
		if best.is_empty() or row.median_ms > best.ms:
			best = {"at": at, "ms": row.median_ms}
	_pose(best.at, 20.0)
	await _measure("peak", 1.5)
	await _shot("peak")
	if not failure.is_empty():
		return
	_pose(best.at, -90.0)
	await _measure("away", 1.5)
	await _shot("away")


func _ab(mode: String) -> void:
	var variants := Variants.new(game)
	var at := Vector3(235, 34, 79)
	var pan := 20.0
	if args.size() >= 4:
		at = Vector3(args[0].to_float(), args[1].to_float(), args[2].to_float())
		pan = args[3].to_float()
		if game.ports.out_of_bounds(at) or absf(pan) > 180.0:
			failure = "Pose outside the airfield or pan outside ±180°"
			return
	var labels := PackedStringArray(Variants.DEFAULT)
	if mode == "models":
		labels = PackedStringArray(["base"] + variants.models.keys() + ["base"])
	elif args.size() > 4:
		labels = PackedStringArray(args.slice(4))
	_pose(at, pan)
	for label in labels:
		var count := variants.apply(label)
		if count < 0:
			failure = "Unknown variant " + label
			break
		print("JUNIPER_CASE ", label, " changes=", count)
		await _measure(label, 1.0)
		if not failure.is_empty():
			break
	variants.reset()


func _flight() -> void:
	# Native 60 Hz aircraft physics and chase camera. Hold the orbit as if
	# the player kept panning, otherwise it eases back to centre after 1.25s.
	var at := Vector3(240, 22, 130)
	var views := [20.0, -90.0, -90.0, 20.0]
	if "--once" in args:
		views = [20.0]
	for i in views.size():
		_pose(at, views[i])
		game.player.camera._return_delay = 60.0
		var label := "pass-%d-%s" % [i + 1, "city" if views[i] > 0 else "runway"]
		await _measure(label, 12.0, true)
		if not failure.is_empty():
			return
		if i < 2:
			_pose(at + Vector3.FORWARD * 62.0, views[i])
			await _warm(0.15)
			await _shot(label)
			if not failure.is_empty():
				return


func _warm(seconds: float, minimum := 12) -> int:
	var start := Time.get_ticks_usec()
	var frames := 0
	while frames < minimum or Time.get_ticks_usec() - start < seconds * 1.0e6:
		await process_frame
		frames += 1
	return frames


func _measure(label: String, seconds: float, flying := false) -> Dictionary:
	var pre := Time.get_ticks_usec()
	var warm := await _warm(0.1)
	var warm_s := (Time.get_ticks_usec() - pre) * 1.0e-6
	var times: Array[float] = []
	var cpu: Array[float] = []
	var gpu: Array[float] = []
	var primitives: Array[float] = []
	var calls: Array[float] = []
	var shadows: Array[float] = []
	var shadow_calls: Array[float] = []
	var start_at := jet.global_position
	var view := game.player.camera
	var positions: Array[Vector2] = []
	# Start at a full frame boundary. The first delta belongs to two
	# consecutive process_frame signals, without the setup or warmup cost.
	await process_frame
	var start := Time.get_ticks_usec()
	var last := start
	var camera := PoseTrack.new(view, start)
	var model := PoseTrack.new(jet.model, start)
	game.player.set_physics_process(flying)
	while last - start < seconds * 1.0e6 or times.size() < 15:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) * 0.001)
		last = now
		if not is_instance_valid(jet) or not jet.is_inside_tree() or not view.is_current() \
				or game.player.vehicle != jet or game.player.first_person or paused:
			failure = "Lost external Aster camera or flight session"
			return {}
		if flying:
			positions.append(Vector2(jet.global_position.z, view.global_position.z))
			camera.sample(now)
			model.sample(now)
		if times.size() % PROBE_EVERY == 0:
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			primitives.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			calls.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
			shadows.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			shadow_calls.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	var elapsed := (last - start) * 1.0e-6
	game.player.set_physics_process(false)
	var trace := {}
	if flying:
		if jet.grounded or jet.flight_info().crashed or jet.global_position.z >= start_at.z:
			failure = "Aster failed to fly the route"
			return {}
		trace = _trace(label, times, positions, camera, model)
		if not failure.is_empty():
			return {}
		trace["camera_hz"] = snappedf(camera.changes / elapsed, 0.1)
		trace["model_hz"] = snappedf(model.changes / elapsed, 0.1)
		trace["start"] = str(start_at)
	times.sort()
	var row := {
		"label": label, "at": str(jet.global_position), "eye": str(game.player.camera.global_position),
		"forward": str(-game.player.camera.global_basis.z), "fov": game.player.camera.fov,
		"warmup_frames": warm, "warmup_s": snappedf(warm_s, 0.001),
		"n": times.size(), "seconds": snappedf(elapsed, 0.001), "fps": snappedf(times.size() / elapsed, 0.1),
		"median_ms": times[ceili(times.size() * 0.5) - 1], "p95_ms": times[ceili(times.size() * 0.95) - 1],
		"p99_ms": times[ceili(times.size() * 0.99) - 1], "worst_ms": times.back(),
		"viewport_cpu_ms": _median(cpu), "viewport_gpu_ms": _median(gpu),
		"primitives": _median(primitives), "calls": _median(calls), "shadow_primitives": _median(shadows),
		"shadow_calls": _median(shadow_calls),
		"video_mib": roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
	}
	row.merge(trace)
	_log("JUNIPER_SAMPLE", row)
	return row


func _trace(label: String, times: Array[float], positions: Array[Vector2],
		camera: PoseTrack, model: PoseTrack) -> Dictionary:
	var path := folder + label + ".csv"
	var csv := FileAccess.open(path, FileAccess.WRITE)
	if not csv:
		failure = "Cannot create " + path
		return {}
	csv.store_line("frame,ms,aircraft_z,camera_z,interpolated_camera_z,interpolated_model_z")
	var long_frames := 0
	var peak := 0
	for i in times.size():
		if times[i] > 16.667:
			long_frames += 1
		if times[i] > times[peak]:
			peak = i
		csv.store_line("%d,%.3f,%.6f,%.6f,%.6f,%.6f" % [i, times[i],
				positions[i].x, positions[i].y, camera.z[i], model.z[i]])
	csv.flush()
	if csv.get_error() != OK:
		failure = "Failed writing " + path
	csv.close()
	return {"frames_over_16_667ms": long_frames, "peak_z": positions[peak].x,
			"camera_max_hold_ms": camera.max_hold * 0.001, "model_max_hold_ms": model.max_hold * 0.001,
			"camera_repeats": times.size() - camera.changes, "model_repeats": times.size() - model.changes}


static func _median(values: Array[float]) -> float:
	values.sort()
	return snappedf(values[ceili(values.size() * 0.5) - 1], 0.001)


func _shot(label: String) -> void:
	if not failure.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not image or image.save_jpg(folder + label + ".jpg", 0.94) != OK:
		failure = "Cannot save " + label
