extends SceneTree

## Headless checks use the actual hero and all production districts. For review,
## start normally with -- --capture [ids...] to save the matching camera views.
const Ports := preload("res://scripts/game/transit/ports.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Train := preload("res://scripts/game/transit/train.gd")
const Light := preload("res://scripts/world/coastal_lighting.gd")
const DT := 1.0 / 60.0

var _failures: Array[String] = []
var _name := ""
var _checks := 0
var _folder := ""
var _light := Light.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(_name + " " + label)
		push_error(_failures.back())


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		_folder = "res://.godot/transit-%s" % RenderingServer.get_current_rendering_method()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	root.add_child(_light)
	var all := Ports.Boat.HULLS.keys() + Ports.Air.Aircraft.MODELS.keys() + ["ocean_line_train"]
	var chosen := all.filter(func(id: String) -> bool: return id in args)
	for id: String in all if chosen.is_empty() else chosen:
		_name = id
		await _exercise(id)
	# The dummy mixer releases stopped WAV playbacks on a real-time thread.
	# A fixed-fps run otherwise quits before that final mix block completes.
	for block in 12:
		OS.delay_msec(12)
		await process_frame
	print("TRANSIT_PORTS_CHECK ", JSON.stringify({"checks": _checks, "errors": _failures}))
	quit(0 if _failures.is_empty() else 1)


func _exercise(id: String) -> void:
	var ports := Ports.new()
	root.add_child(ports)
	var pose := ports.build(id)
	_check_scenery(ports)
	var player := Player.new()
	player.piloting_changed.connect(_light.set_flight_shadows)
	player.enabled = false
	ports.add_child(player)
	_light.follow(player.camera, [], null)
	var script := Train if id == "ocean_line_train" else (Ports.Air if id in Ports.Air.AIRFRAMES else Ports.Boat)
	var body = script.new()
	body.configure(id)
	body.add_to_group(&"game_transport")
	body.transform = pose
	ports.add_child(body)
	await physics_frame
	await physics_frame
	_check(not ports.out_of_bounds(pose.origin) and ports.out_of_bounds(pose.origin + Vector3.DOWN * 20.0),
			"spawn inside district")
	_check(player.board(body), "board")
	player.enabled = true
	await physics_frame
	await physics_frame
	await _capture("chase")
	player.toggle_view()
	await _capture("seat")
	player.toggle_view()
	_check(player.try_exit(), "exit onto firm ground")
	for tick in 8:
		await physics_frame
	if not player.vehicle:
		print("TRANSIT_ACCESS ", id, " ", player.global_position)
		await _capture("exit")
		_check(player.try_enter(), "board from access point")
	player.enabled = false
	if body is Train:
		for stop in [1, 2, 1, 0]:
			var direction := 1.0 if body.distance < Train.STOPS[stop] else -1.0
			for i in range(60 * 38):
				body.drive({"throttle": direction}, DT)
				if i == 60 * 12 and stop == 1 and direction > 0.0:
					player.camera.ride(body, false, 0.0)
					await _capture("line")
				if body.distance == Train.STOPS[stop] and body.can_exit():
					break
			_check(body.distance == Train.STOPS[stop] and body.can_exit(), "station %d %s" % [stop, body.position])
			if stop == 1 and direction < 0.0:
				player.toggle_view()
				await _capture("reverse-seat")
				player.toggle_view()
			await _reboard(player, "platform %d" % stop)
	elif body is Ports.Air:
		var helicopter: bool = Ports.Air.AIRFRAMES[id].has("climb")
		for i in range(60 * 9):
			if helicopter:
				body.drive({"lift": 1.0} if i < 192 else {"pitch": -1.0}, DT)
			else:
				var rotate: bool = body.flight_info().altitude < 0.6
				body.drive({"throttle": 1.0, "pitch": 1.0 if rotate else 0.0}, DT)
		_check(body.position.y > 10.0 and body.position.z < -20.0, "climb %s" % body.position)
		player.camera.ride(body, false, 0.0)
		await _capture("flight")
		var touched := false
		var stalled := false
		for i in range(60 * 25):
			var height: float = body.flight_info().altitude
			var sink: float = body.velocity.y
			if helicopter:
				body.drive({"brake": true, "lift": -1.0 if i >= 300 else 0.0}, DT)
			else:
				var pitch := 0.0
				if height > 10.0 and body.basis.z.y < 0.08:
					pitch = -1.0
				elif height < 8.0 and body.basis.z.y > 0.155:
					pitch = 1.0
				body.drive({"throttle": -1.0, "pitch": pitch,
						"brake": height <= 3.0}, DT)
				stalled = stalled or body.flight_info().stall
			if body.grounded and not touched:
				touched = true
				print("TRANSIT_TOUCHDOWN ", id, " ", body.position, " sink=%.2f speed=%.1f" % [sink, body.speed_kmh()])
				_check(sink > (-2.5 if helicopter else -5.0), "controlled descent %.2f" % sink)
				_check(helicopter or body.speed_kmh() > 35.0, "retain runway speed at touchdown")
		_check(touched and not stalled, "touchdown without stalling")
		for i in 60:
			body.drive({}, DT)
		_check(body.can_exit() and not ports.out_of_bounds(body.position),
				"%s landing %s" % ["hover" if helicopter else "runway", body.position])
		await _reboard(player, "after landing")
	else:
		for i in range(60 * 8):
			body.drive({"throttle": 1.0}, DT)
		_check(body.position.z < -10.0 and not body.can_exit(), "leave berth")
		player.camera.ride(body, false, 0.0)
		await _capture("cruise")
	if not _folder.is_empty() and "--approach" in OS.get_cmdline_user_args():
		body.reset_at(pose)
		await _approach(player, body)
	body.set_driver(false)
	_light.set_flight_shadows(false)
	ports.free()
	await process_frame


func _check_scenery(ports: Ports) -> void:
	for kind: String in Ports.Street.CANOPY:
		var batches := ports.find_children(kind + "_*", "MultiMeshInstance3D", false, false)
		var valid := not batches.is_empty()
		for batch: MultiMeshInstance3D in batches:
			var distance := batch.visibility_range_end
			valid = valid and distance > 0.0 and distance <= 640.0
		_check(valid, kind + " canopy range")
	var shared: Dictionary[Mesh, Mesh] = {}
	var repeated := false
	var reduced := false
	for distant: MeshInstance3D in ports.find_children("DistantBuilding", "MeshInstance3D", true, false):
		var parts := distant.get_parent().find_children("*", "MeshInstance3D", false, false)
		parts.erase(distant)
		if parts.size() != 1 or not distant.mesh is ArrayMesh:
			_check(false, "near and distant building pair")
			return
		var original := parts[0] as MeshInstance3D
		_check(original.get_node_or_null(original.visibility_parent) == distant
				and distant.transform == original.transform and distant.visibility_range_begin >= 180.0
				and distant.visibility_range_begin_margin > 0.0 and distant.visibility_range_end == 0.0,
				"continuous visibility and hysteresis")
		_check(distant.get_child_count() == 0 and original.get_node_or_null("Structure") is StaticBody3D,
				"only the original building supplies collision")
		if shared.has(original.mesh):
			repeated = true
			_check(distant.mesh == shared[original.mesh], "reuse distant building mesh")
			continue
		var mesh := distant.mesh as ArrayMesh
		shared[original.mesh] = mesh
		_check(mesh.get_surface_count() in [1, 2, 3] and mesh.custom_aabb == original.mesh.get_aabb(),
				"merged finishes at original bounds")
		reduced = reduced or _indices(mesh) < _indices(original.mesh as ArrayMesh)
	_check(repeated and reduced, "shared building geometry with fewer triangles")


func _indices(mesh: ArrayMesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		total += mesh.surface_get_array_index_len(i)
	return total


func _reboard(player: Player, where: String) -> void:
	player.enabled = true
	_check(player.try_exit(), "exit " + where)
	for tick in 8:
		await physics_frame
	_check(player.try_enter(), "board " + where)
	player.enabled = false


func _approach(player: Player, body: Node3D) -> void:
	var foot: Vector3 = body.to_global(body.access_points()[0])
	var lane := foot
	lane.x += 1.15 if body is Train else 0.90
	if body is Ports.Air:
		lane.x = body.position.x + signf(foot.x - body.position.x) * (10.3 if _name == "aster_sj90" else 3.8)
	var focus := foot + Vector3.UP * 1.28 + Vector3.FORWARD * 0.8
	player.first_person = true
	for step in 3:
		var point := lane + Vector3.BACK * (16 - 8 * step)
		player.spawn_at(point, focus)
		await _capture("approach-%d" % step)


func _capture(label: String) -> void:
	if _folder.is_empty():
		return
	for i in 4:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := _folder.path_join(_name + "-" + label + ".jpg")
	_check(frame.save_jpg(path, 0.94) == OK, "capture " + label)
