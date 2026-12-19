extends SceneTree

## Without arguments, run the regression suite. Pass -- path.json to test a
## writer's candidate episode against the actual Marea geometry and route graphs.
const Jobs := preload("res://scripts/game/jobs/jobs.gd")
const Music := preload("res://scripts/game/jobs/record_music.gd")
const Marea := preload("res://scripts/game/session/marea.gd")
const Network := preload("res://scripts/mobility/route_network.gd")
const Spawns := preload("res://scripts/game/session/spawns.gd")
const HOME := Spawns.MAREA_WALK
var checks := 0
var samples := 0
var errors: Array[String] = []
var legs := []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		errors.append(label)
		push_error(label)
	return condition


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var jobs := Jobs.new(args[0] if not args.is_empty() else Jobs.DATA)
	var error := jobs.setup(HOME)
	if args.size() > 1:
		error = "После -- укажи только путь к JSON эпизода."
	if _check(error.is_empty(), error):
		if args.is_empty():
			_progress(jobs)
			_invalid()
			var player := Music.new()
			root.add_child(player)
			await _locations(jobs)
			await _music(player)
		else:
			await _locations(jobs)
	print("JOBS_CHECK ", JSON.stringify({"checks": checks, "errors": errors, "ids": jobs.ids(),
			"access_samples": samples, "legs_m": legs}))
	quit(0 if errors.is_empty() else 1)


func _progress(jobs: Jobs) -> void:
	var shop := jobs.place("records")
	var hall := jobs.place("hall")
	_check(jobs.ids() == ["side_b", "encore"] and jobs.state().stage == "offer" and
			jobs.state().at == HOME and jobs.checkpoint().is_empty(), "Optional first job at Mesa")
	_check(jobs.interact(shop).event == "none" and jobs.interact(HOME + Vector3.UP * 4).event == "none"
			and not jobs.can_interact(Vector3.INF), "Reject remote, invalid and wrong-floor input")
	_check(jobs.interact(HOME).event == "started" and jobs.state().at == shop and
			jobs.interact(HOME).event == "none", "One acceptance leads to the shop")
	_check(jobs.cancel().event == "cancelled" and jobs.state().stage == "offer", "Cancel before the meeting")
	jobs.interact(HOME)
	_check(jobs.interact(shop).event == "advanced" and jobs.state().at == hall,
			"Meeting the owner points the player to the concert hall")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(jobs.checkpoint()))
	_check(jobs.setup(HOME, [], saved).is_empty() and jobs.state().at == hall, "Restore after the meeting")
	_check(jobs.interact(hall).event == "pursuit" and jobs.state().stage == "pursuit"
			and jobs.state().at == hall and jobs.state().action == "", "Only pickup starts a chase")
	_check(jobs.interact(shop).event == "none" and not jobs.can_interact(hall), "No delivery during pursuit")
	saved = JSON.parse_string(JSON.stringify(jobs.checkpoint()))
	_check(jobs.setup(HOME, [], saved).is_empty() and jobs.state().stage == "task" and
			jobs.state().at == hall, "Reload cannot bypass the chase")
	jobs.interact(hall)
	var failed := jobs.pursuit(false)
	_check(failed.event == "failed" and failed.reward == 0 and jobs.state().at == HOME
			and jobs.checkpoint().is_empty() and jobs.pursuit(true).event == "none", "Arrest and stale pursuit signal")
	jobs.interact(HOME)
	jobs.interact(shop)
	jobs.interact(hall)
	_check(jobs.cancel().event == "cancelled" and jobs.pursuit(false).event == "none", "Cancel during pursuit")
	jobs.interact(HOME)
	jobs.interact(shop)
	jobs.interact(hall)
	_check(jobs.pursuit(true).event == "advanced" and jobs.state().at == shop, "Escape before drop-off")
	saved = jobs.checkpoint()
	_check(jobs.setup(HOME, [], saved).is_empty() and jobs.state().at == shop, "Restore after escape")
	var event := jobs.interact(shop)
	_check(event.event == "completed" and event.id == "side_b" and event.reward == 240
			and event.contact == "niko" and event.contact_name == "Нико" and not event.replay,
			"Handing over the reel awards cash and unlocks Niko")
	_check(jobs.setup(HOME, ["side_b"]).is_empty() and jobs.state().id == "encore"
			and jobs.state().stage == "offer" and jobs.state().contact == "niko", "Contact survives reload")
	_check(jobs.replay().event == "offer" and jobs.state().replay, "Replay the paid part")
	_replay_first(jobs, shop, hall)
	_check(not jobs.state().replay and jobs.state().reward == 160, "Unpaid second job remains eligible")
	jobs.interact(shop)
	jobs.interact(jobs.place("cinema"))
	saved = jobs.checkpoint()
	_check(jobs.setup(HOME, ["side_b"], saved).is_empty() and jobs.state().at == jobs.place("clock")
			and jobs.replay().event == "none", "Resume second delivery without losing progress")
	event = jobs.interact(jobs.place("clock"))
	_check(event.id == "encore" and event.reward == 160 and event.contact == "" and jobs.state().stage == "done"
			and jobs.interact(shop).event == "none", "Second handover awards exactly once")
	_check(jobs.setup(HOME, jobs.ids()).is_empty() and jobs.state().stage == "done", "Paid episode stays done")
	jobs.replay()
	_replay_first(jobs, shop, hall)
	jobs.interact(shop)
	jobs.interact(jobs.place("cinema"))
	event = jobs.interact(jobs.place("clock"))
	_check(event.replay and event.reward == 0 and event.contact == "" and jobs.state().stage == "done"
			and jobs.checkpoint().is_empty(), "Replay ends without a second payout")
	for bad in [{"id":"encore","step":0}, {"id":"side_b","step":true}, {"id":"side_b","step":1.1},
			{"id":"side_b","step":-1}, {"id":"side_b","step":99}]:
		_check(not jobs.setup(HOME, [], bad).is_empty(), "Reject invalid checkpoint " + str(bad))
	_check(not jobs.setup(HOME, ["encore"]).is_empty() and jobs.state().stage == "done", "Invalid restore is atomic")
	jobs.setup(HOME)


func _replay_first(jobs: Jobs, shop: Vector3, hall: Vector3) -> void:
	jobs.interact(HOME)
	jobs.interact(shop)
	jobs.interact(hall)
	jobs.pursuit(true)
	_check(jobs.checkpoint().is_empty(), "No checkpoint for a replay")
	var event := jobs.interact(shop)
	_check(event.event == "completed" and event.reward == 0 and event.contact == "" and event.replay,
			"Replay neither charges nor reopens a contact")


func _invalid() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Jobs.DATA))
	for change: Callable in [
			func(d): d.places.hall = [2,0],
			func(d): d.places.erase("witness"),
			func(d): d.jobs[1].id = "side_b",
			func(d): d.jobs[0].reward = 7.5,
			func(d): d.jobs[0].offer.place = "somewhere",
			func(d): d.jobs[0].steps[0].radius = 10,
			func(d): d.jobs[0].steps[0].prize = 1,
			func(d): d.jobs[0].steps[1].place = "clock",
			func(d): d.jobs[1].steps.clear()]:
		var data := source.duplicate(true)
		change.call(data)
		_check(not Jobs.validate(data).is_empty(), "Reject malformed job content")


## Marea's shop doors and stairs have their own collision. Probe the entire
## connection from the nearest public walkway, not just the destination dot.
func _approach(space: PhysicsDirectSpaceState3D, at: Vector3, walk: Vector3, name: String) -> void:
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.80
	capsule.radius = .36
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1 | 2
	query.shape = capsule
	var count := maxi(1, ceili(at.distance_to(walk) / .1))
	var previous := at.y
	for i in range(count + 1):
		var p := at.lerp(walk, float(i) / count)
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .45, p - Vector3.UP * .4, 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf(hit.position.y - previous) > (.05 if i == 0 else .2):
			_check(false, "%s · проверь высоту и опору у %s" % [name, p])
			return
		previous = hit.position.y
		query.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * .94)
		if not space.intersect_shape(query, 1).is_empty():
			_check(false, "%s · занят подход у %s" % [name, p])
			return
		samples += 1


func _locations(jobs: Jobs) -> void:
	var scene := Node3D.new()
	var plan := Marea.Document.new()
	root.add_child(scene)
	Marea.build(plan)
	if not _check(plan.bind_stage(scene) == OK, "Сборка квартала Мареа"):
		scene.free()
		return
	await physics_frame
	await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var network := Network.new()
	network.build(plan.layout, plan.objects)
	var previous := HOME
	var points := {HOME:"Mesa"}
	while jobs.state().stage != "done":
		var state := jobs.state()
		var at: Vector3 = state.at
		var label := "%s · %s" % [state.title, state.caption]
		points[at] = label
		if previous != at:
			var lengths := {}
			for mode in ["walk", "car"]:
				var start := network.snap(mode, previous)
				var finish := network.snap(mode, at)
				if not _check(not start.is_empty() and not finish.is_empty(), "%s · нет доступа %s" % [label, mode]):
					continue
				var anchors := []
				for p: Vector3 in [start.point, finish.point]:
					anchors.append([p.x, p.y, p.z])
				var route := network.resolve({"mode":mode, "points":anchors})
				if _check(route.ok, "%s · прерван маршрут %s" % [label, mode]):
					lengths[mode] = snappedf(route.length, .01)
			legs.append(lengths)
		previous = at
		var event := jobs.pursuit(true) if state.stage == "pursuit" else jobs.interact(at)
		if not _check(event.event != "none", label + " · нет перехода"):
			break
	var witness := jobs.place("witness")
	if witness.is_finite():
		points[witness] = "Свидетель"
	for point: Vector3 in points:
		var snap := network.snap("walk", point)
		if _check(not snap.is_empty(), "%s · далеко от тротуара" % points[point]):
			_approach(space, point, snap.point, points[point])
	plan.bind_stage(null)
	scene.free()


func _music(player: Music) -> void:
	var record := Music.clip()
	var other := Music.new()
	root.add_child(other)
	await process_frame
	await process_frame
	await physics_frame
	_check(player.stream == record and other.stream == record and player.playing and other.playing,
			"One rendered take is reused on the next visit")
	_check(player.bus == Music.Sounds.WORLD and player.max_distance > player.unit_size and
			player.max_distance < 30 and player.process_mode == Node.PROCESS_MODE_PAUSABLE,
			"Music is local to the shop and pauses with the game")
	var pcm := record.data
	_check(record.loop_mode == AudioStreamWAV.LOOP_FORWARD and record.loop_end == pcm.size() / 2
			and record.get_length() > 8, "Loop uses complete, aligned sample frames")
	var peak := 0
	for i in range(0, pcm.size(), 2):
		peak = maxi(peak, absi(pcm.decode_s16(i)))
	_check(peak > 4000 and peak < 32767 and absi(pcm.decode_s16(0) - pcm.decode_s16(pcm.size() - 2)) < 300,
			"Audible recording without a click or clipping")
	player.stop()
	other.stop()
	player.free()
	other.free()
	# The dummy mixer drains queued playback references on a wall clock,
	# independently of Godot's accelerated --fixed-fps test ticks.
	for block in 8:
		OS.delay_msec(12)
		await process_frame
