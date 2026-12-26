extends SceneTree

const Motion := preload("res://scripts/mobility/city_motion.gd")
const Preview := preload("res://tools/city_editor/preview_walkers.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Car := preload("res://scripts/game/cars/car.gd")
const Actor := Motion.Actor
const DT := 1.0 / 60.0


class TestCar extends Car:
	var hits := 0
	var impulse := Vector3.ZERO

	func receive_traffic_impulse(push: Vector3, point: Vector3) -> void:
		hits += 1
		impulse += push
		super(push, point)


## Hold one prediction until the live tick has fallen back. The test
## releases the worker before closing the prediction or the scene.
class LateStep extends Motion.MotionStep:
	var release := Semaphore.new()
	var hold := true
	var interrupted := false

	func _run() -> void:
		if hold:
			# A discarded job may have updated either private buffer.
			_routes[-1].at += Vector3.UP * 100.0
			_walkers[0].metres += 100.0
			release.wait()
		super._run()
		interrupted = not _complete


## Keep the real game callbacks, but choose the exact camera cuts,
## contact changes and catch-up ticks between submission and use.
class LiveProbe extends Motion:
	var clock := 0
	var prepared_tick := false

	func _physics_process(_dt: float) -> void:
		pass

	func _process(_dt: float) -> void:
		pass

	func _advance(dt: float, msec: int, prepared: MotionStep = null) -> void:
		clock = msec
		prepared_tick = prepared != null
		super._advance(dt, msec, prepared)

	func tick(dt: float) -> void:
		super._physics_process(dt)

	func submit() -> void:
		super._process(1.0 / 165.0)


var player := Player.new()
var motion: Motion
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _run() -> void:
	_box(Vector3(0, -.25, 0), Vector3(300, .5, 120))
	root.add_child(player)
	player.set_physics_process(false)
	await physics_frame
	_walls()
	_player_on_foot()
	_promenade()
	_background_walks(12, 240)
	_background_walks(25, 60)
	_walk_view_limits()
	_walk_handover()
	_traffic()
	_passing()
	await _drive()
	await _prepared_traffic()
	await _route_turnover()
	await _stationary_queue()
	_catch_up_routes()
	_contact_batches()
	_shared_readers()
	_index_order()
	_route_cells()
	_distance_schedule()
	_distant_signals()
	_island_schedule()
	await _distant_camera()
	_reader_cells()
	await _single_local_step()
	if "--bench" in OS.get_cmdline_user_args():
		_benchmark()
	motion.free()
	player.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("TRAFFIC_CONTACTS checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	wall.add_child(shape)
	wall.position = center
	root.add_child(wall)
	wall.force_update_transform()
	return wall


func _line(mode: String, axis := Vector3.RIGHT, center := Vector3.ZERO, count := 1) -> Dictionary:
	return {"mode": mode, "loop": false, "points": PackedVector3Array([center - axis * 95, center + axis * 95]),
			"signals": [], "stops": PackedFloat32Array(), "count": count}


func _start(routes: Array[Dictionary], crowd: Preview.Promenade = null, live := true) -> void:
	if motion:
		motion.free()
	motion = Motion.new()
	root.add_child(motion)
	if live:
		motion.enable_contacts(crowd)
	var doc := Document.new()
	doc.traffic_variation = 0.0
	motion.refresh(doc, player.camera, player, routes)
	motion.set_physics_process(false)


func _place(index: int, distance: float, speed: float) -> Actor:
	var actor := motion.actors[index]
	actor.active = true
	actor.place(actor.path.length * .5 + distance)
	actor.speed = speed
	return actor


func _walls() -> void:
	player.spawn_at(Vector3(0, 0, -6), Vector3.ZERO)
	var wall := _box(Vector3(0, 1, 1.25), Vector3(12, 2, .10))
	for mode: String in ["car", "walk"]:
		_start([_line(mode, Vector3(1, 0, .17).normalized(), Vector3(0, 0, 1.0))])
		var actor := _place(0, -7, 9.0 if mode == "car" else 1.36)
		var max_z := -INF
		var min_speed := INF
		for i in (170 if mode == "car" else 1100):
			motion._step(DT, 0)
			if absf(actor.at.x) < 5:
				max_z = maxf(max_z, actor.at.z + actor.half_width)
				min_speed = minf(min_speed, actor.speed)
		_check(max_z > .6 and max_z < 1.21 and min_speed > 1, "%s slides against an oblique wall" % mode)
		_check(actor.at.x > 13 and actor.deflection.length() < .20, "%s recovers its route beyond the wall" % mode)
	_start([_line("car", Vector3(.6, 0, .8))])
	var angled := _place(0, -3.2, 9.0)
	for i in 45:
		motion._step(DT, 0)
	_check(angled.at.x > 1.0 and angled.forward.x > .8, "An acute approach turns along the wall while retaining the tangent")
	wall.free()
	wall = _box(Vector3(0, 1, 0), Vector3(.04, 2, 10))
	_start([_line("car")])
	var blocked := _place(0, -3, 10)
	for i in 180:
		motion._step(DT, 0)
	_check(blocked.at.x < -blocked.half_length and blocked.at.x > -blocked.half_length - .10
			and blocked.speed < .1, "Head-on obstruction blocks the hull without tunnelling")
	wall.free()


func _player_on_foot() -> void:
	player.spawn_at(Vector3.ZERO, Vector3.RIGHT)
	_start([_line("walk")])
	var walker := _place(0, .65, .25)
	player.velocity = Vector3.RIGHT * 3.0
	motion._step(DT, 0)
	_check(walker.reaction and not walker.reaction.locked and player.velocity.x < 2,
			"A shoulder bump transfers speed to a pedestrian")
	player.spawn_at(Vector3.ZERO, Vector3.RIGHT)
	_start([_line("car")])
	var car := _place(0, -motion.actors[0].half_length - .42, 10)
	motion._step(DT, 0)
	_check(player._reaction.locked and player.velocity.x > 5 and not car.overlaps(motion._observer, -.02),
			"A sudden incursion into the stopping distance transfers a route car impact to the player")
	player.spawn_at(Vector3(0, 0, -7), Vector3.ZERO)


func _promenade() -> void:
	var preview := Preview.new()
	root.add_child(preview)
	preview.refresh([{"points": [[-5, 0, 0], [5, 0, 0]], "count": 1}], player, player.camera, 517, 0.0)
	_start([], preview._crowd)
	var actor := preview._crowd.walkers[0]
	player.spawn_at(actor.at - Vector3.RIGHT * .65, actor.at)
	player.velocity = Vector3.RIGHT * 3.4
	motion._physics_process(DT)
	_check(actor.physical and actor.reaction and not preview._crowd.is_physics_processing()
			and preview._crowd._controlled, "Promenade-only scene uses one simulation, including impacts")
	player.spawn_at(Vector3(0, 0, -7), Vector3.ZERO)
	preview.free()


func _background_walks(lines: int, ticks: int) -> void:
	# Change the set in contact range on both halves of a 30 Hz walk.
	# The serial and parallel paths must expose the same completed step.
	var rows := []
	for i in lines:
		var z := 5.0 + 4.0 * i
		rows.append({"points": [[-110, 0, z], [110, 0, z]], "count": 10})
	var previews: Array[Preview] = []
	var trials: Array[Motion] = []
	for parallel: bool in [false, true]:
		var preview := Preview.new()
		root.add_child(preview)
		preview.refresh(rows, player, player.camera)
		previews.append(preview)
		_start([], preview._crowd)
		motion._contacts._parallel = parallel
		trials.append(motion)
		motion = null
	var matched := true
	var transitions := 0
	var remote := 0
	var a := previews[0]._crowd.walkers
	var b := previews[1]._crowd.walkers
	var last_physical := PackedByteArray()
	last_physical.resize(a.size())
	for tick in ticks:
		player.position = Vector3(75 * sin(.047 * tick), 0, -6)
		var dt := DT if tick < 180 else DT * 1.5
		trials[0]._step(dt, 0)
		trials[1]._step(dt, 0)
		var contacts := trials[1]._contacts
		remote = maxi(remote, contacts._free_walk.actors.size())
		matched = matched and contacts._walk_task == -1
		for i in a.size():
			var left := a[i]
			var right := b[i]
			if tick > 0 and last_physical[i] != int(left.physical):
				transitions += 1
			last_physical[i] = int(left.physical)
			matched = matched and left.physical == right.physical and left.direction == right.direction \
					and left.at.distance_squared_to(right.at) < 1e-10 and absf(left.speed - right.speed) < .00001 \
					and absf(left.metres - right.metres) < .00001 and absf(left._lane - right._lane) < .00001
	_check(remote >= Motion.Contacts.MIN_BACKGROUND_WALKERS and transitions > 0, "Exercise both distance bands in a crowd")
	_check((remote >= Motion.Contacts.MIN_GROUP_WALKERS) == (a.size() >= Motion.Contacts.MIN_GROUP_WALKERS),
			"Exercise both a single worker and grouped walkers with a partial last batch")
	_check(matched, "No missing, delayed or repeated free steps when entering and leaving contact range")
	for trial in trials:
		trial.free()
	for preview in previews:
		preview.free()
	player.spawn_at(Vector3(0, 0, -7), Vector3.ZERO)


func _walk_handover() -> void:
	var saved := player.position
	for amount in [12, Preview.DistanceSteps.MIN_WALKERS]:
		var rows := [{"points": [[-100, 0, 0], [100, 0, 0]], "count": 1},
				{"points": [[1800, 0, 0], [2000, 0, 0]], "count": amount - 1}]
		for entry in [0, 1]:
			var preview := Preview.new()
			root.add_child(preview)
			preview.refresh(rows, player, player.camera, 517, 0.0)
			var city := LiveProbe.new()
			root.add_child(city)
			city._camera = player.camera
			city._player = player
			city.enable_contacts(preview._crowd)
			var walker := preview._crowd.walkers[0]
			walker.direction = 1
			walker.place(100.)
			walker.speed = walker.cruise
			var seconds := 0.0
			var exact := true
			var contacts := 0
			for i in 60:
				# Cross 32 m on either half of a free step. Exit 40 m on
				# the opposite half, moving the observer by .2 m per tick.
				player.position = Vector3(walker.at.x, 0, 31.9 + .2 * absi(i - entry))
				var dt := DT if i < 50 or i % 2 else DT * .75
				seconds += dt
				city._step(dt, 0)
				if walker.physical:
					contacts += 1
					var start := city._contacts._bodies[walker].origin
					exact = exact and absf(walker.at.distance_to(start) - walker.cruise * dt) < .00002
				if walker.physical or i % 2 == 1:
					exact = exact and absf(walker.along - 100. - walker.cruise * seconds) < .00001
			_check(contacts == 41 and exact,
					"Pay each walk tick once across both contact boundaries (%d, phase %d)" % [amount, entry])
			city.free()
			preview.free()
	player.position = saved


func _walk_view_limits() -> void:
	var rows := []
	for x in [300, 434, 70, 900]:
		rows.append({"points": [[x, 0, -32], [x, 0, 32]], "count": 1})
	rows.append({"points": [[410, 0, 350], [410, 0, 390]], "count": 1})
	for i in 13:
		var x := 2000 + i * 30
		rows.append({"points": [[x, 0, 0], [x, 0, 240]], "count": 39})
	player.spawn_at(Vector3.ZERO, Vector3.FORWARD)
	player.camera.global_position = Vector3(0, 20, 0)
	var preview := Preview.new()
	root.add_child(preview)
	preview.refresh(rows, player, player.camera, 517, 0.0)
	var crowd := preview._crowd
	var schedule := crowd.distance_steps
	for i in 4:
		var walker := crowd.walkers[i]
		walker.direction = 1
		walker.place(32.)
		walker.speed = walker.cruise
	_start([], crowd)
	# Move 40 m and add 39.6 m of view radius without rebuilding.
	player.position.x = 40
	player.camera.global_position = Vector3(40, 44, 0)
	motion._step(DT, 0)
	_check(schedule._eye == Vector2.ZERO and schedule._radius == 245. and crowd.walkers[0].along > 32.,
			"The cached view covers simultaneous camera movement and zoom")
	_check(crowd.walkers[2].physical, "Enter contact range on a background tick")
	player.camera.global_position = Vector3(0, 230, 0)
	motion._step(DT, 0)
	var visits := 0
	for slot in schedule._slots:
		visits += int(slot.has(crowd.walkers[4]))
	_check(visits == 1, "The far corner of the vehicle view needs only a hidden walk")
	var previous := crowd.walkers[1].along
	player.camera.global_position = Vector3(40, 230, 0)
	motion._step(DT, 0)
	_check(schedule._eye == Vector2.ZERO and crowd.walkers[1].along > previous,
			"A walk just inside the shifted aerial radius gets every step")
	# The observer jumps away from the aerial camera on a contact-only tick.
	var remote := crowd.walkers[3]
	var owed := schedule._clock - schedule._last[remote.number]
	previous = remote.along
	player.position.x = 880
	motion._step(DT, 0)
	_check(owed > 0. and remote.physical and not crowd.walkers[2].physical
			and absf(remote.along - previous - remote.cruise * (owed + DT)) < 1e-6,
			"Retire the old contact and catch up before the first local step")
	player.position.x = 0
	motion._step(DT, 0)
	_check(not remote.physical and not motion._contacts._bodies.has(remote), "Release the remote contact")
	preview.free()
	player.spawn_at(Vector3(0, 0, -7), Vector3.ZERO)


func _prepared_traffic() -> void:
	var casts: Array[Preview] = []
	var trials: Array[LiveProbe] = []
	# The first loop contains a chain of cars spaced 21 m apart. The
	# second loop is independent until a parked car appears on it.
	var routes: Array[Dictionary] = []
	for line in 2:
		var origin := Vector3(-30.0 + line * 410, 0, 0)
		var wide := Vector3.RIGHT * (180.0 + line * 180)
		var deep := Vector3.BACK * (72.0 + line * 72)
		routes.append({"mode": "car", "loop": true, "count": 24 if line == 0 else 56,
				"signals": [], "stops": PackedFloat32Array(), "points": PackedVector3Array([
					origin, origin + wide, origin + wide + deep, origin + deep, origin])})
	# Its query visits the chain's grid cells but never reaches the cars.
	routes.append(_line("car", Vector3.RIGHT, Vector3(55, 0, 29.8)))
	player.spawn_at(Vector3(0, 0, -12), Vector3.ZERO)
	for version in 2:
		var preview := Preview.new()
		root.add_child(preview)
		preview.refresh([{"points": [[-180, 0, -5], [180, 0, -5]], "count": 72}], player, player.camera)
		casts.append(preview)
		var trial := LiveProbe.new()
		root.add_child(trial)
		trial.enable_contacts(preview._crowd)
		trial._contacts._parallel = version == 1
		trial.refresh(Document.new(), player.camera, player, routes)
		for i in 24:
			trial.actors[i].place(55.0 + i * 21.0)
		trial.actors[-1].place(95.0)
		trials.append(trial)
	var serial := trials[0]
	var live := trials[1]
	var camera := Camera3D.new()
	root.add_child(camera)
	var same := true
	var propagated := false
	var independent := true
	var impact := false
	var late: LateStep
	var obstacle := false
	var full_ticks := 0
	var a := serial.actors + casts[0]._crowd.walkers
	var b := live.actors + casts[1]._crowd.walkers
	for tick in 32:
		if tick == 8:
			for trial in trials:
				var parked := Actor.new()
				parked.vehicle_size("mistral")
				parked.at = trial.actors[24].at + trial.actors[24].forward * 7.0
				parked.forward = trial.actors[24].forward
				trial._parked.append(parked)
		if tick == 14:
			# Replacing a single walker keeps both the count and its slot.
			var replacement := Motion.MotionStep._clone(casts[1]._crowd.walkers[0])
			casts[1]._crowd.walkers[0] = replacement
			b[live.actors.size()] = replacement
		if tick == 15:
			live._camera = camera
		if tick > 12:
			player.position.x = sin(.4 * tick) * 90
		var dt := DT * .5 if tick == 19 else DT
		live.tick(dt)
		if tick == 23:
			late.invalidate()
			late.release.post()
			late.close()
			_check(late.interrupted and not late._synced, "Late work stops before publishing either buffer")
			late.hold = false
		serial._step(dt, live.clock)
		if live.prepared_tick:
			full_ticks += 1
			var replay := live._prediction._replay
			if tick < 8:
				independent = independent and not replay[-1]
				propagated = propagated or (replay[0] and replay[1] and replay[2] and replay[3] and not replay[24])
			if tick >= 8:
				obstacle = obstacle or replay[24]
		if tick == 10:
			impact = live._contacts._pairs.has(live.actors[0]) and live.actors[0].speed < 8.5
		if tick in [14, 15, 19, 20, 23, 25, 27, 28, 29]:
			_check(not live.prepared_tick, "Changed inputs or an unavailable prediction force a live tick")
		for i in a.size():
			var left := a[i]
			var right := b[i]
			same = same and left.physical == right.physical and left.active == right.active \
					and left.braking == right.braking and left.direction == right.direction \
					and left.at.distance_squared_to(right.at) < 1e-10 and left.forward == right.forward \
					and absf(left.speed - right.speed) < .00001 and absf(left.metres - right.metres) < .00001
		if tick == 9:
			# Make the next prepared tick hit a stopped car inside contact range.
			player.position.x = 12.0
			for trial in trials:
				var car := trial.actors[0]
				var lead := trial.actors[1]
				car.place(52.0)
				car.speed = 9.0
				lead.place(52.0 + car.half_length + lead.half_length - .05)
				lead.speed = 0.0
				lead.dwell = 4.0
			live._prediction.invalidate()
		if tick == 22:
			# The next tick is the half of the walking cycle without a free
			# walk task, so this also works with a single available worker.
			late = LateStep.new(live.actors, live._parked, true)
			live._prediction = late
			live.submit()
			_check(late._task != -1, "The late game step was submitted")
		elif tick != 24:
			live.submit()
			var job := live._prediction
			while job and job._task >= 0 and not WorkerThreadPool.is_task_completed(job._task):
				await process_frame
			if tick == 23 or tick in [27, 28, 29]:
				_check(job == late and job._complete, "Reusing the same job starts with no stale cancellation")
			if tick in [26, 27, 28]:
				# Simulate losing the race after the final checkpoint. Even a
				# completed job must be rejected, with no pending signal left.
				job.invalidate()
				job.invalidate()
	_check(full_ticks > 12 and propagated, "A live contact invalidates later readers across consecutive grid cells")
	_check(independent, "Sharing cells outside the distance test preserves the independent prediction")
	_check(impact, "The live pair solver handles the stopped car")
	_check(obstacle, "A newly occupied cell invalidates an otherwise independent route")
	_check(same, "Prepared game traffic and crowd match every serial tick while crossing the contact radius")
	for trial in trials:
		trial.free()
	for preview in casts:
		preview.free()
	camera.free()
	player.spawn_at(Vector3(0, 0, -7), Vector3.ZERO)


func _route_turnover() -> void:
	# Two followers sit behind opposite ends of the same journey.
	# A fourth car far away should still take its prepared step.
	var routes: Array[Dictionary] = []
	for x: float in [600, 600, 500, 1400]:
		routes.append(_line("car", Vector3.RIGHT, Vector3(x, 0, 0)))
	var camera := Camera3D.new()
	root.add_child(camera)
	var serial := LiveProbe.new()
	var live := LiveProbe.new()
	for trial: LiveProbe in [serial, live]:
		root.add_child(trial)
		trial.enable_contacts()
		trial.refresh(Document.new(), camera, player, routes)
		var lead := trial.actors[0]
		lead.place(lead.last)
		lead.finished = true
		lead.dwell = 0.0
		lead.speed = 0.0
		trial.actors[1].place(lead.last - 8.0)
		trial.actors[2].place(100.0 + lead.first - 8.0)
	var job := Motion.MotionStep.new(live.actors, live._parked, true)
	for tick in 4:
		# While the entrance is visible no car enters, so its neighbours
		# can keep the worker result. Moving away releases the queue.
		camera.position = live.actors[0].at + Vector3.UP * 2.0 if tick == 1 else Vector3.ZERO
		var frame := live._contacts._frame
		job.schedule(live.actors, null, DT, 0, frame)
		while job._task >= 0 and not WorkerThreadPool.is_task_completed(job._task):
			await process_frame
		var ready := job.accept(live.actors, null, DT, 0, frame)
		_check(ready, "Retiring and admitting a car keeps independent predictions")
		if not ready:
			break
		serial._step(DT, 0)
		live._advance(DT, 0, job)
		_check(not job._replay[3], "A distant car is independent of route turnover")
		if tick == 0:
			_check(not live.actors[0].active and job._replay[1], "Recheck the follower at the exit")
		elif tick == 1:
			_check(not live.actors[0].active and not job._replay[2], "A waiting car does not occupy the entrance")
		elif tick == 2:
			_check(live.actors[0].active and job._replay[2], "Recheck the follower once a car enters")
		for i in live.actors.size():
			var a := serial.actors[i]
			var b := live.actors[i]
			_check(a.active == b.active and a.at == b.at and a.speed == b.speed and a.braking == b.braking,
					"Match the serial queue on tick %d, car %d" % [tick, i])
	job.close()
	serial.free()
	live.free()
	camera.free()


func _stationary_queue() -> void:
	var city := LiveProbe.new()
	root.add_child(city)
	city.enable_contacts()
	city.refresh(Document.new(), player.camera, player, [_line("car", Vector3.RIGHT, Vector3(600, 0, 0), 2)])
	var first := city.actors[0]
	first.place(85.0)
	first.speed = 0.0
	first.dwell = DT
	city.actors[1].place(109.0)
	# Only the first reader sees this parked obstacle. The second reader
	# sees the first from 24 m away, outside the obstacle's 29 m range.
	var parked := Actor.new()
	parked.vehicle_size("mistral")
	parked.at = first.at - Vector3.RIGHT * 18.0
	city._parked.append(parked)
	var job := Motion.MotionStep.new(city.actors, city._parked, true)
	for tick in 2:
		var frame := city._contacts._frame
		job.schedule(city.actors, null, DT, 0, frame)
		while job._task >= 0 and not WorkerThreadPool.is_task_completed(job._task):
			await process_frame
		var ready := job.accept(city.actors, null, DT, 0, frame)
		_check(ready, "Accept the stationary queue step")
		if not ready:
			break
		city._advance(DT, 0, job)
		_check(job._replay[0] and bool(job._replay[1]) == (tick == 1),
				"Propagate a repeated stop only when the car starts moving")
	job.close()
	city.free()


func _catch_up_routes() -> void:
	# Both parties approach a cell boundary and the walker starts to
	# check the full crossing. Even a rejected reader must be isolated
	# from concurrent writes to the distant end of that same cell.
	var line: Array[Actor] = []
	for x: float in [28.7, 93.4, 603.0, 711.0]:
		var actor := Actor.new()
		actor.mode = "car"
		actor.at.x = x
		actor.number = line.size()
		line.append(actor)
	line[0].mode = "walk"
	line[2].mode = "rail"
	var groups := Motion.RouteBatches.new()
	groups._rebuild(line)
	line[0].at.x += 3.3
	line[1].at.x -= 3.8
	line[0].approach = {"distance": 1.0}
	_check(groups._valid(line) and groups._roots[0] == groups._roots[1]
			and groups._roots[2] == groups._roots[3] and groups._roots[0] != groups._roots[2],
			"Pad candidate and reader cells, keep trains' long lookahead")
	line[1].at.x += 8.0
	_check(not groups._valid(line), "Rebuild before a route leaves its padded area")
	# Their projected centres move into cells 0 and 3. In the current
	# pose the first car still reads cell 2, occupied by the second.
	line[0].mode = "car"
	line[0].at.x = 31.1
	line[1].at.x = 89.9
	line[0].forward = Vector3.LEFT
	line[1].forward = Vector3.RIGHT
	for i in 2:
		line[i].speed = 11.0
	groups._rebuild(line)
	_check(groups._valid(line) and groups._roots[0] == groups._roots[1],
			"Padding still protects the initial cells of cars moving apart")
	line[1].at.x += 6.6
	_check(groups._valid(line), "Reuse the group along the direction of travel")
	line[0].at.x += 1.0
	_check(not groups._valid(line), "A sudden reversal can exit the projected margin sooner")
	if OS.get_processor_count() < 4 or OS.has_feature("web"):
		return
	var routes: Array[Dictionary] = []
	for i in 12:
		var center := Vector3.RIGHT * (500 + i * 320)
		routes.append(_line("car", Vector3.RIGHT, center, 8))
		routes.append(_line("car", Vector3.LEFT, center + Vector3.BACK * 4.0, 8))
	var serial := LiveProbe.new()
	var live := LiveProbe.new()
	for trial: LiveProbe in [serial, live]:
		root.add_child(trial)
		trial.enable_contacts()
		trial.refresh(Document.new(), player.camera, player, routes)
	serial._contacts._parallel = false
	# Three frames with eight physics steps each. No idle prediction is
	# available. The observer, an admission and a retirement force
	# parts of the route order onto the main thread.
	var saved := player.global_position
	player.global_position = live.actors[3].at + Vector3.BACK * 15.0
	for tick in 24:
		if tick == 6:
			for trial: LiveProbe in [serial, live]:
				var actor := trial.actors[37]
				actor.place(actor.last)
				actor.finished = true
				actor.dwell = 0.0
				actor.speed = 0.0
		serial._step(DT, tick * 17)
		live._step(DT, tick * 17)
		if tick == 0:
			_check(not serial._batches and live._batches and live.actors.size() - live._batches.main_routes.size() > 140,
					"An unprepared step can advance independent routes together")
			_check(live.actors[3].physical and 3 in live._batches.main_routes,
					"The observer's contact group stays on the main thread")
		if tick in [6, 7]:
			_check(37 in live._batches.main_routes and live.actors[37].active == (tick == 7),
					"Use the live camera when a vehicle leaves and re-enters")
		var equal := true
		for i in live.actors.size():
			var a := serial.actors[i]
			var b := live.actors[i]
			if a.at != b.at or a.forward != b.forward or a.speed != b.speed or a.along != b.along \
					or a.braking != b.braking or a.active != b.active or a._forecast != b._forecast:
				equal = false
				break
		_check(equal, "Parallel catch-up agrees with serial traffic on step %d" % tick)
	player.global_position = saved
	live._clear()
	_check(not live._batches, "Release old groups when replacing a plan")
	serial.free()
	live.free()


func _shared_readers() -> void:
	if OS.get_processor_count() < 4 or OS.has_feature("web"):
		return
	var routes: Array[Actor] = []
	var grid := Motion.MotionStep.Grid.new()
	var groups := Motion.RouteBatches.new()
	var steps := PackedFloat64Array()
	var due := PackedInt32Array()
	# The padded bounds connect the whole road. Cars 0 and 1 query
	# one common cell holding a car that does not move on this tick.
	var deferred := Motion.RouteBatches.MIN_ROUTES - 1
	for i in deferred + 1:
		var actor := Actor.new()
		actor.mode = "car"
		actor.number = i
		actor.at.x = 45.0 if i == deferred else 3.0 + i * 60.0
		if i < 2:
			actor.at.x = 29.0 if i == 0 else 61.0
		actor.active = true
		actor.physical = i == 0
		actor.dwell = 1.0
		grid.insert(actor)
		routes.append(actor)
		steps.append(0.0 if i == deferred else DT)
		if i != deferred:
			due.append(i)
	var parallel := groups.run(grid, routes, DT, 0, steps, true, due)
	groups.finish()
	_check(parallel and groups.main_routes == PackedInt32Array([0, 1]),
			"Keep both readers of a deferred forecast together while disjoint cars advance")
	_check(routes[0].dwell == 1.0 and routes[1].dwell == 1.0 and routes[-1].dwell == 1.0
			and routes[2].dwell == 1.0 - DT, "Advance each independent route exactly once")
	# The same overlap in empty space imposes no ordering constraint.
	grid.cells.erase(Motion.MotionStep.Grid.cell(routes[-1].at))
	routes[-1].at.x = -150.0
	grid.insert(routes[-1])
	parallel = groups.run(grid, routes, DT, 17, steps, true, due)
	groups.finish()
	_check(parallel and groups.main_routes == PackedInt32Array([0]) and routes[1].dwell == 1.0 - DT,
			"Do not serialize readers that share only an empty cell")


func _contact_batches() -> void:
	if OS.get_processor_count() < 4 or OS.has_feature("web"):
		return
	var routes: Array[Actor] = []
	var grid := Motion.MotionStep.Grid.new()
	var steps := PackedFloat64Array()
	var groups := Motion.RouteBatches.new()
	for i in Motion.RouteBatches.MIN_ROUTES:
		var actor := Actor.new()
		actor.mode = "car"
		actor.number = i
		actor.at.x = 6.0 if i == 1 else i * 120.0
		actor.active = true
		actor.physical = i == 1
		actor.dwell = 1.0
		grid.insert(actor)
		routes.append(actor)
		steps.append(DT)
	# Car 0 would normally lead the group. It must stay available to
	# the main thread while car 1 resolves a physical contact.
	_check(groups.run(grid, routes, DT, 0, steps, true) and groups._task != -1
			and groups.main_routes == PackedInt32Array([0, 1]), "Hold the entire contact group until the live pass")
	groups.finish()
	_check(groups._task == -1 and routes[0].dwell == 1.0 and routes[2].dwell == 1.0 - DT,
			"Only disjoint groups advance before joining")
	# Car 0 is now deferred, although it shares car 1's contact group.
	# Keep it in the grid, but advance neither its pose nor its timer.
	routes[0].dwell = 0.0
	var schedule := Motion.DistanceSteps.new()
	var far := Vector3.LEFT * 1000.0
	schedule.prepare(routes, far, 245.0, far, DT)
	_check(0 not in schedule.due and groups.run(grid, routes, DT, 17, schedule.steps, true, schedule.due)
			and groups._task != -1 and groups.main_routes == PackedInt32Array([1]),
			"Skip a deferred neighbour without losing the physical contact")
	groups.finish()
	routes[0].dwell = 1.0
	routes[-1].active = false
	grid.cells.erase(Motion.MotionStep.Grid.cell(routes[-1].at))
	schedule.prepare(routes, far, 245.0, far, DT)
	_check(groups.run(grid, routes, DT, 34, schedule.steps, true, schedule.due) and groups._task == -1
			and groups.main_routes == PackedInt32Array([1, routes.size() - 1]),
			"Finish all readers before an admission can change the grid")
	groups.finish()


func _index_order() -> void:
	var city := Motion.new()
	city.enable_contacts()
	var occupied := RigidBody3D.new()
	var expected := Motion.MotionStep.Grid.new()
	var contacts: Array[Actor] = []
	for x in [-60.001, -60.0, -59.999, -32.0, -.001, 0.0, 29.999, 30.0, 32.0, 32.001, 38.0, 60.0]:
		var parked := Actor.new()
		parked.at = Vector3(x, 0, .01)
		city._parked.append(parked)
		if x == 0.0:
			city._drivers[parked] = occupied
		else:
			expected.insert(parked)
		var actor := Actor.new()
		actor.mode = "rail" if x == 30.0 else "car"
		actor.active = x != -.001
		actor.physical = x >= 38.0
		actor.at = Vector3(x, 0, 0)
		city.actors.append(actor)
		if actor.active and city._contacts.near(actor):
			contacts.append(actor)
	city._index_group(city._parked, true, occupied)
	city._index_group(city.actors, false)
	for actor in city.actors:
		if actor.active:
			expected.insert(actor)
	_check(city._grid.cells == expected.cells, "Bulk grid matches ordered inserts at both sides of cell boundaries")
	_check(city.actors.filter(func(a): return a.physical) == contacts,
			"Contact entry, retention and exit still respect the player radius and exclude trains")
	# Exercise the large-plan path with an initially static cell.
	var far := Vector3(1500, 0, 1500)
	for i in range(city._parked.size(), Motion.ParkingIndex.MIN_CARS):
		var stationary := Actor.new()
		stationary.at = far
		city._parked.append(stationary)
	# A menu transfer can move a frozen chassis between physics ticks.
	# Its footprint must follow both a cell change and a turn on the spot.
	root.add_child(city)
	city.position = Vector3(25, 0, -14)
	occupied.freeze = true
	var lot := Node3D.new()
	root.add_child(lot)
	lot.add_child(occupied)
	var linked := city._drivers.find_key(occupied) as Actor
	city._index()
	var far_key := Motion.MotionStep.Grid.cell(far)
	var before := city._grid.cells[far_key].duplicate()
	var newcomer := Actor.new()
	newcomer.at = far
	city._insert(newcomer)
	_check(city._grid.cells[far_key].back() == newcomer and city._parking_index.cells[far_key] == before,
			"Admission cannot change the remembered parking order")
	city._index()
	_check(city._grid.cells[far_key] == before, "Reuse only the parked occupants on the next step")
	var old_cell := Motion.MotionStep.Grid.cell(linked.at)
	paused = true
	occupied.position = Vector3(55.01, .12, -14.01)
	paused = false
	city._index()
	var point := city.to_local(occupied.global_position)
	var key := Motion.MotionStep.Grid.cell(point)
	_check(linked.at == point and old_cell != key and linked not in city._grid.cells.get(old_cell, [])
			and city._grid.cells.get(key, []).count(linked) == 1, "Follow a frozen car moved during pause")
	occupied.rotate_y(.7)
	city._index()
	_check(linked.forward == -occupied.global_basis.z and linked.at == point,
			"Refresh the parked footprint after rotation without translation")
	lot.rotate_y(.45)
	city._index()
	_check(linked.at == city.to_local(occupied.global_position) and linked.forward == -occupied.global_basis.z,
			"Include the moving parent of a parked car")
	key = Motion.MotionStep.Grid.cell(linked.at)
	city._observer.at = linked.at
	city._contacts._obstacle(city, linked, DT)
	lot.remove_child(occupied)
	city._index()
	_check(linked not in city._grid.cells.get(key, []) and not city._contacts._bodies.has(linked),
			"Drop the parked obstacle and its contact while detached")
	lot.add_child(occupied)
	city._index()
	_check(city._grid.cells.get(key, []).count(linked) == 1, "Restore one footprint when the chassis returns")
	root.remove_child(city)
	point = linked.at
	occupied.position = Vector3.ZERO
	city._grid.cells.clear()
	city._index_group(city._parked, true)
	_check(linked.at == point, "Do not sample the world on a detached traffic controller")
	root.add_child(city)
	city._index()
	key = Motion.MotionStep.Grid.cell(linked.at)
	city._observer.at = linked.at
	city._contacts._obstacle(city, linked, DT)
	occupied.free()
	city._index()
	_check(linked not in city._grid.cells.get(key, []) and not city._contacts._bodies.has(linked),
			"Never retain a freed car as a collision target")
	# Deletion while driving bypasses the normal leave-seat callback.
	var replacement := RigidBody3D.new()
	replacement.set_meta(&"model_id", "mistral")
	lot.add_child(replacement)
	city._drivers[linked] = replacement
	city._player = player
	var previous := player.vehicle
	player.vehicle = replacement
	city._index()
	var driver := city._observer
	city._contacts._obstacle(city, driver, DT)
	replacement.free()
	city._index()
	player.vehicle = previous
	_check(city._observer.mode == "player" and not city._contacts._bodies.has(driver)
			and not is_instance_valid(city._contacts.driver), "Release the deleted driver's contact body")
	lot.free()
	city._clear()
	_check(not city._parking_index, "Replacing a plan releases the parked cells")
	city.free()


func _same_route_cells(city: Motion, label: String) -> void:
	city._index(DT)
	var expected := Motion.MotionStep.Grid.new()
	for actor in city._parked:
		if city._drivers.has(actor):
			var car := city._drivers[actor]
			if not is_instance_valid(car) or not car.is_inside_tree() or (city._contacts and car == player.vehicle):
				continue
		expected.insert(actor)
	if city._player:
		expected.insert(city._observer)
	for actor in city.actors:
		if actor.active:
			expected.insert(actor)
	_check(city._parking_index.routes and city._grid.cells == expected.cells, label)


func _route_cells() -> void:
	var city := LiveProbe.new()
	root.add_child(city)
	city._distance = Motion.DistanceSteps.new()
	for i in Motion.ParkingIndex.MIN_CARS:
		var actor := Actor.new()
		actor.at = Vector3.RIGHT * i * 4.0
		city._parked.append(actor)
	for i in Motion.DistanceSteps.MIN_ROUTES:
		var actor := Actor.new()
		actor.number = i
		actor.mode = "car"
		actor.active = i % 4 != 0
		actor.at = Vector3.RIGHT * i * 2.0
		city.actors.append(actor)
	_same_route_cells(city, "Seed the shared parking and route grid without contacts")
	_same_route_cells(city, "Keep unchanged routes and parking in their original order")
	city.actors[2].at = city.actors[70].at
	city.actors[30].at = Vector3(-30.1, 0, 0)
	city.actors[69].active = false
	city.actors[4].active = true
	_same_route_cells(city, "Cross cells, vacate and admit between earlier and later slots")
	var guest := Actor.new()
	guest.at = city.actors[2].at
	city._insert(guest)
	_check(city._grid.cells[Motion.MotionStep.Grid.cell(guest.at)].back() == guest,
			"Late arrivals are visible to later readers")
	guest.at = Vector3.FORWARD * 700.0
	city._insert(guest)
	_same_route_cells(city, "Discard transient occupants in existing and previously empty cells")
	city.actors.reverse()
	_same_route_cells(city, "Respect a replacement order even with the same route count")
	city.actors.reverse()
	var car := RigidBody3D.new()
	car.freeze = true
	car.set_meta(&"model_id", "mistral")
	root.add_child(car)
	city._drivers[city._parked[0]] = car
	city.enable_contacts()
	var previous := player.vehicle
	player.vehicle = car
	city._player = player
	_same_route_cells(city, "The occupied car yields its parking slot to the observer")
	_check(city.actors[1].physical, "Check contact entry on a retained route")
	car.position = Vector3(245, 0, 0)
	_same_route_cells(city, "Move the occupied seat to a new route cell")
	_check(not city.actors[1].physical and city.actors[121].physical,
			"Refresh contacts even when both actors stay in their cells")
	player.vehicle = null
	city._player = null
	_same_route_cells(city, "Restore a vacated parking slot among moving cars")
	car.position = Vector3(-241, 0, 0)
	_same_route_cells(city, "Keep a teleported parked car outside its old cell")
	root.remove_child(car)
	_same_route_cells(city, "Drop an unparented chassis before using the merged grid")
	root.add_child(car)
	_same_route_cells(city, "Restore a reattached chassis once")
	car.free()
	_same_route_cells(city, "Remove a freed chassis while retaining route order")
	player.vehicle = previous
	city.free()


func _distance_schedule() -> void:
	var schedule := Motion.DistanceSteps.new()
	var routes: Array[Actor] = []
	var far := Vector3.RIGHT * 900.0
	var observer := Vector3.RIGHT * 1200.0
	for i in 15:
		var actor := Actor.new()
		actor.number = i
		actor.mode = "car"
		actor.active = true
		actor.at = far
		routes.append(actor)
	routes[10].mode = "rail"
	routes[11].at.x = 300.0 # Hidden but within the camera's safety margin.
	routes[12].at.x = observer.x - 100.0
	routes[13].dwell = .8
	routes[14].finished = true
	var visits := PackedInt32Array()
	var paid := PackedFloat64Array()
	visits.resize(10)
	paid.resize(10)
	var elapsed := 0.0
	var balanced := true
	var immediate := true
	for tick in Motion.DistanceSteps.PERIOD:
		var dt := DT if tick % 2 == 0 else DT * .5
		schedule.prepare(routes, Vector3.ZERO, 245.0, observer, dt)
		elapsed += dt
		var due := 0
		for i in 10:
			if schedule.steps[i] > 0.0:
				visits[i] += 1
				due += 1
				paid[i] += schedule.steps[i]
		var expected := PackedInt32Array()
		for i in routes.size():
			if schedule.steps[i] > 0.0:
				expected.append(i)
		_check(schedule.due == expected, "List only positive steps in route order on tick %d" % tick)
		balanced = balanced and due == 2
		for i in range(10, routes.size()):
			immediate = immediate and schedule.steps[i] == dt
	_check(balanced and visits.count(1) == 10, "Spread ten hidden cars evenly over the cycle")
	_check(immediate, "Keep trains, camera and observer margins, dwell and retirement on every tick")
	# Slots 2 and 3 still owe time. The old trip must not pass that time
	# to the contact solver or to a car that re-enters the same slot.
	_check(schedule._carry[2] > 0.0 and schedule._carry[3] > 0.0, "Defer both cars before handover")
	routes[2].physical = true
	routes[3].active = false
	schedule.prepare(routes, Vector3.ZERO, 245.0, observer, DT)
	_check(schedule.steps[2] == DT and schedule.steps[3] == DT, "Start local and vacant slots with one step")
	for i in 10:
		paid[i] += schedule.steps[i]
	routes[2].physical = false
	routes[3].active = true
	var slow := DT * 4.0
	schedule.prepare(routes, Vector3.ZERO, 245.0, observer, slow)
	var conserved := true
	for i in 10:
		var expected := slow if i in [2, 3] else elapsed + DT + slow - paid[i]
		conserved = conserved and absf(schedule.steps[i] - expected) < 1e-8
	_check(conserved, "A longer tick flushes exactly the outstanding intervals, excluding handovers")
	routes[5].number = 0
	schedule.prepare(routes, Vector3.ZERO, 245.0, observer, DT)
	_check(schedule.steps.is_empty() and schedule._carry.is_empty() and schedule.due.is_empty(),
			"Fall back safely for reordered slots")
	routes[5].number = 5
	schedule.prepare(routes, Vector3.RIGHT * 600.0, 480.0, observer, DT)
	_check(schedule.due == PackedInt32Array(range(routes.size())) and schedule.steps.count(DT) == routes.size(),
			"Rebuild a complete schedule after restoring the route numbers")


func _island_schedule() -> void:
	var schedule := Motion.DistanceSteps.new()
	var routes: Array[Actor] = []
	var observer := Vector3.LEFT * 1200.0
	for i in Motion.DistanceSteps.DENSE_ROUTES:
		var actor := Actor.new()
		actor.number = i
		actor.mode = "car"
		actor.active = true
		actor.at = Vector3.RIGHT * 1200.0
		routes.append(actor)
	routes[1].mode = "walk"
	routes[2].mode = "rail"
	routes[3].physical = true
	routes[4].dwell = 1.0
	routes[5].finished = true
	routes[6].presented = true
	routes[7].mode = "walk"
	routes[7].at = Vector3.RIGHT * 30.0
	routes[10].at = Vector3.RIGHT * 500.0
	routes[20].at = observer + Vector3.RIGHT * 280.0
	var visits := Vector3i.ZERO
	var ordered := true
	var hot := true
	for tick in Motion.DistanceSteps.FAR_PERIOD:
		schedule.prepare(routes, Vector3.ZERO, 245.0, observer, DT)
		visits += Vector3i(int(schedule.steps[0] > 0), int(schedule.steps[10] > 0), int(schedule.steps[20] > 0))
		var expected := PackedInt32Array()
		for i in routes.size():
			if schedule.steps[i] > 0.0:
				expected.append(i)
		ordered = ordered and schedule.due == expected
		for i in range(2, 8):
			hot = hot and schedule.steps[i] == DT
	_check(visits == Vector3i(1, 2, 2), "Use both camera and player for the outer traffic band")
	_check(ordered and hot, "Keep local, visible, train and terminal steps in original route order")
	_check(schedule.walkers[7] == 1 and not schedule.due.has(1), "A hidden walker keeps its batch slot")
	_check(schedule.can_filter_view(Vector3.RIGHT * 70.0, 300.0, routes.size())
			and not schedule.can_filter_view(Vector3.RIGHT * 70.0, 340.0, routes.size())
			and not schedule.can_filter_view(Vector3.ZERO, 245.0, routes.size()),
			"Zooming past the margin invalidates a filtered view until the next tick")
	for tick in 8:
		schedule.prepare(routes, Vector3.ZERO, 245.0, observer, DT)
	routes[30].physical = true
	routes[40].presented = true
	routes[50].active = false
	schedule.prepare(routes, Vector3.ZERO, 245.0, observer, DT)
	_check(schedule.steps[30] == DT and schedule.steps[40] == DT and schedule.steps[50] == DT,
			"Do not replay distant travel on a new contact, visible car or vacant slot")
	schedule.prepare(routes, Vector3.ZERO, 245.0, observer, DT * 2.0)
	_check(absf(schedule.steps[0] - DT * 11.0) < 1e-8 and schedule._carry[0] == 0.0,
			"A slower clock consumes the outstanding interval exactly once")
	_distant_signals(routes)


func _distant_signals(routes: Array[Actor] = []) -> void:
	const Lamps := Motion.Course.Lamps
	if routes.is_empty():
		routes.resize(1)
	for phase in 2:
		var line := _line("car", Vector3.RIGHT, Vector3.RIGHT * 900.0)
		var direction := 1 if phase == 0 else -1
		line["signals" if direction > 0 else "reverse_signals"] = [{"distance": 95.0, "phase": phase}]
		var path := Motion.Course.new(line)
		var amber := Lamps.GREEN_MS + phase * Lamps.HALF_CYCLE_MS
		# Without the stop-line check, slot zero waits until amber in
		# both cases. Only the closer car can cross on the final green.
		for gap: float in [.35, 1.6]:
			var schedule := Motion.DistanceSteps.new()
			var car := Actor.new()
			car.vehicle_size("mistral")
			car.configure(path, RandomNumberGenerator.new(), 0, 1, false, 0.0)
			car.active = true
			car.direction = direction
			car.place(95.0 - direction * (car.half_length + gap))
			car.speed = 9.0
			routes[0] = car
			for i in 60:
				var now := amber + roundi((i - 3) * DT * 1000.0)
				schedule.prepare(routes, Vector3.ZERO, 245.0, Vector3.ZERO, DT, now)
				if schedule.steps[0] > 0.0:
					car.advance(schedule.steps[0], now, [])
			var front := (car.along - 95.0) * direction + car.half_length
			_check(front > 0.0 if gap < 1.0 else front < 0.0 and car.speed == 0.0,
					"Respect the final green and the stop line on signal phase %d" % phase)
		# Slot zero is due exactly on green. Its red interval cannot count
		# toward acceleration, even if it was stationary the entire time.
		var waiting := routes[0]
		waiting.place(95.0 - direction * (waiting.half_length + .25))
		waiting.speed = 0.0
		var release := Motion.DistanceSteps.new()
		var green := (2 - phase) * Lamps.HALF_CYCLE_MS
		for i in range(1 - Motion.DistanceSteps.FAR_PERIOD, 1):
			var now := green + roundi(i * DT * 1000.0)
			release.prepare(routes, Vector3.ZERO, 245.0, Vector3.ZERO, DT, now)
			if release.steps[0] > 0.0:
				waiting.advance(release.steps[0], now, [])
		_check(release.steps[0] == DT and is_equal_approx(waiting.speed, waiting._power * DT),
				"Accelerate for only one tick on green for phase %d" % phase)
		line.mode = "walk"
		line.crossings = [{"first": 95.0, "last": 110.0} if direction > 0 else {"first": 80.0, "last": 95.0}]
		var pedestrian := Actor.new()
		pedestrian.configure(Motion.Course.new(line), RandomNumberGenerator.new(), 0, 1, false, 0.0)
		pedestrian.active = true
		pedestrian.direction = direction
		pedestrian.place(95.0 - direction * (pedestrian.half_length + .09))
		pedestrian.speed = pedestrian.cruise
		routes[0] = pedestrian
		var crossing := Motion.DistanceSteps.new()
		for i in range(-9, 51):
			var now := amber + roundi(i * DT * 1000.0)
			crossing.prepare(routes, Vector3.ZERO, 245.0, Vector3.ZERO, DT, now)
			if crossing.steps[0] > 0.0:
				pedestrian.advance(crossing.steps[0], now, [])
		_check((pedestrian.along - 95.0) * direction > .9, "Enter the crossing on the last green for phase %d" % phase)


func _distant_camera() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	var city := LiveProbe.new()
	root.add_child(city)
	city.enable_contacts()
	var routes: Array[Dictionary] = []
	# Include a few visible rows so there is enough work for route batches.
	for i in range(0, Motion.DistanceSteps.MIN_ROUTES, 8):
		var center := Vector3.RIGHT * (700 + i * 40)
		if i >= Motion.DistanceSteps.MIN_ROUTES - 32:
			center = Vector3.BACK * (100 + Motion.DistanceSteps.MIN_ROUTES - i)
		routes.append(_line("car", Vector3.RIGHT, center, 8))
	var doc := Document.new()
	doc.traffic_variation = 0.0
	city.refresh(doc, camera, player, routes)
	var car := city.actors[0]
	var start := car.at
	var early := city.actors[2]
	var origin := early.at
	# Car 9 must stop behind car 10 even on a tick that skips car 10.
	var follower := city.actors[9]
	var lead := city.actors[10]
	lead.speed = 0.0
	follower.place(lead.along - lead.half_length - follower.half_length - .1)
	var queued := follower.at
	for tick in Motion.DistanceSteps.PERIOD - 1:
		city.tick(DT)
		city.submit()
	_check(city._distance and not city._prediction and not car.presented and car.at == start,
			"Keep the hidden pose until the scheduled step without submitting a full prediction")
	_check(early.speed > 0.0 and absf(early.at.distance_to(origin) - early.speed * DT * 2.0) < .001,
			"A hidden car consumes both ticks when its slot comes up")
	_check(follower.speed == 0.0 and follower.at == queued, "Deferred cars remain in the traffic grid")
	paused = true
	await process_frame
	paused = false
	camera.position = start + Vector3(0, 2, 8)
	city.submit()
	_check(car.presented and car.at == start, "A camera cut reveals the last pose without advancing")
	camera.position = Vector3.ZERO
	city.submit()
	_check(not car.presented, "A cut back before the next tick also retires the remote car")
	camera.position = start + Vector3(0, 2, 8)
	city.submit()
	var saved := player.global_position
	var local := city.actors[16]
	player.global_position = local.at + Vector3.BACK * 15.0
	city.tick(DT)
	city.submit()
	_check(car.speed > 0.0 and absf(car.at.distance_to(start) - car.speed * DT) < .001,
			"The first visible move after a pause and camera cut covers exactly one tick")
	_check(local.physical and city._distance and city._distance.steps[16] == DT and city._distance._carry[16] == 0.0,
			"Entering contact range far from the camera discards the hidden interval")
	_check(not city.actors[19].physical and city._distance and city._distance.steps[19] == DT,
			"Resume normal ticks near the observer before contact range")
	player.global_position = saved
	city._clear()
	_check(not city._distance, "Replacing a large plan releases its deferred steps")
	city.free()
	camera.free()


func _reader_cells() -> void:
	var a := Actor.new()
	var b := Actor.new()
	b.number = 1
	for actor: Actor in [a, b]:
		actor.mode = "walk"
		actor.at = Vector3(15, 0, 15)
	var job := Motion.MotionStep.new([a, b], [], true)
	var grid := job._grid
	for tick in 3:
		grid.nearby(a, true)
		grid.nearby(b, true)
	_check(grid.readers.size() == 1 and grid.readers[Vector2i.ZERO] == [0, 1],
			"Record each reader once, even in an empty cell")
	a.at.x = -15.0
	grid.nearby(a, true)
	_check(grid.readers[Vector2i.ZERO] == [1] and grid.readers[Vector2i.LEFT] == [0],
			"Moving one reader preserves its neighbour")
	a.approach = {"distance": 1.0}
	grid.nearby(a, true)
	_check(grid.readers.size() == 9 and grid.readers[Vector2i.ZERO].has(0),
			"Approaching a crossing extends the pedestrian query")
	grid.set_query(a.number, Rect2i())
	_check(grid.readers.size() == 1 and grid.readers[Vector2i.ZERO] == [1],
			"Local contact removes the old query and all vacant cells")


func _single_local_step() -> void:
	var preview := Preview.new()
	root.add_child(preview)
	preview.refresh([{"points": [[-50, 0, -5], [50, 0, -5]], "count": 1}], player, player.camera)
	var crowd := preview._crowd
	crowd.set_physics_process(false)
	var walker := crowd.walkers[0]
	var job := Motion.MotionStep.new([], [], true)
	for frame in [1, 2, 3]:
		job.schedule([], crowd, DT, 0, frame)
		while job._task >= 0 and not WorkerThreadPool.is_task_completed(job._task):
			await process_frame
		var ready := job.accept([], crowd, DT, 0, frame)
		_check(ready, "Accept the walker step after the worker finishes")
		if not ready:
			break
		if frame == 1:
			# Contact supersedes the first free step after it was prepared.
			walker.physical = true
			walker.place(12.0)
		elif frame == 2:
			# It ends on the intervening tick without a free step.
			walker.physical = false
		else:
			var expected := Motion.MotionStep._clone(walker)
			expected.advance(2 * DT * crowd.pace_at(walker, crowd._time + DT), 0, [])
			_check(job.publish_walker(walker) and walker.at == expected.at and walker.metres == expected.metres,
					"Resume background walking from the final contact pose")
	job.close()
	preview.free()


func _traffic() -> void:
	_start([_line("car"), _line("walk")])
	var car := _place(0, -motion.actors[0].half_length - .36, 11)
	var walker := _place(1, 0, 1.0)
	motion._step(DT, 0)
	_check(walker.reaction and walker.reaction.locked and car.speed < 10.8, "Traffic knocks down a walker and loses momentum")
	var foot := walker.at
	var contact_time := 0.0
	for i in 240:
		motion._step(DT, 0)
		if walker.reaction and walker.reaction.locked:
			contact_time += DT
		if i == 30:
			motion._draw(DT)
			_check(walker.at.distance_to(foot) > 1.0 and walker.speed == 0.0,
					"Downed pedestrian slides while gait is suspended")
	_check(contact_time > 1.65 and contact_time < 1.9 and not walker.reaction and walker.speed > .9,
			"One impact, get up and resume walking")
	_start([_line("car"), _line("walk", Vector3.RIGHT, Vector3.UP * 6)])
	car = _place(0, -motion.actors[0].half_length - .36, 11)
	walker = _place(1, 0, 1.0)
	for i in 45:
		motion._step(DT, 0)
	_check(not walker.reaction and car.speed > 9.0 and walker.at.y == 6.0, "Different decks never interact")
	_start([_line("car"), _line("bus", Vector3.FORWARD, Vector3.RIGHT * 1.2)])
	var bus := _place(1, 0, 0)
	bus.dwell = 4.0
	car = _place(0, 1.2 - bus.half_width - motion.actors[0].half_length - .08, 10.5)
	motion._step(DT, 0)
	for i in 12:
		motion._step(DT, 0)
	_check(car.speed < 4 and bus.at.x > 1.3 and not bus.overlaps(car, -.02),
			"Two route vehicles exchange momentum according to mass")


func _passing() -> void:
	var right := _line("walk")
	var left := _line("walk", Vector3.LEFT)
	right.margins = PackedFloat32Array([.22, .22])
	left.margins = right.margins
	_start([right, left])
	var a := _place(0, -1.2, 1.4)
	var b := _place(1, -1.2, 1.4)
	var gap := INF
	for i in 200:
		motion._step(DT, 0)
		gap = minf(gap, a.at.distance_to(b.at))
	_check(gap > .615 and a.at.x > 1 and b.at.x < -1, "Pedestrians slide past one another along a narrow promenade")
	_start([_line("car")])
	var car := _place(0, -1, 7)
	var parked := Actor.new()
	parked.vehicle_size("mistral")
	parked.forward = Vector3.RIGHT
	parked.at = Vector3(0, 0, car.half_width + parked.half_width - .03)
	motion._parked.append(parked)
	var speed := INF
	for i in 70:
		motion._step(DT, 0)
		speed = minf(speed, car.speed)
	_check(speed > 6.8 and car.at.x > 6 and not car.overlaps(parked, 0), "Light rubbing against a parked car preserves travel")


func _drive() -> void:
	var live := TestCar.new()
	live.configure("mistral")
	live.set_meta(&"model_id", "mistral")
	root.add_child(live)
	player.board(live)
	_start([_line("car")])
	var car := _place(0, 0, 3.5)
	var obstacle := Actor.new()
	obstacle.vehicle_size("mistral")
	motion._parked.append(obstacle)
	motion._drivers[obstacle] = live
	live.reset_at(Transform3D(Basis.IDENTITY, Vector3(1.3, .01, car.half_width + obstacle.half_length - .06)))
	live.linear_velocity = Vector3.FORWARD * 13.0
	motion._step(DT, 0)
	_check(live.hits == 1 and live.impulse.z > 1500 and car.at.z < -.02, "Occupied parking slot transfers exactly one impulse")
	await physics_frame
	_check(live.linear_velocity.z > -12.9, "Real rigid chassis loses normal speed after a sideswipe")
	live.reset_at(Transform3D(Basis.IDENTITY, Vector3(1.3, .01, 10)))
	for i in 25:
		motion._step(DT, 0)
	_check(absf(car.forward.z) > .05 and car.at.z < -.4, "An off-centre impact yaws the traffic car")
	for i in 220:
		motion._step(DT, 0)
	_check(absf(car.forward.z) < .02 and absf(car.at.z) < .15 and car.speed > 2.0, "Traffic steers back after a shove")
	# Tab may replace a borrowed car by another of the same model before
	# the motion controller has had a chance to see an empty seat.
	_start([_line("walk")])
	var old_observer := motion._observer
	var other := TestCar.new()
	other.configure("mistral")
	other.set_meta(&"model_id", "mistral")
	root.add_child(other)
	player.board(other)
	live.free()
	var walker := _place(0, 0, 0.0)
	var wall := _box(Vector3(0, 1, -1.2), Vector3(12, 2, .08))
	other.reset_at(Transform3D(Basis.IDENTITY, Vector3(0, .01, obstacle.half_length + .20)))
	other.linear_velocity = Vector3.FORWARD * 14
	motion._step(DT, 0)
	_check(motion._observer != old_observer and other.hits == 1 and walker.reaction and walker.reaction.locked,
			"A replacement vehicle hits a pedestrian through its own chassis")
	for i in 6:
		other.position.z -= .2
		motion._step(DT, 0)
	_check(other.hits == 1 and walker.at.z > -.86, "Sustained contact does not replay the hit or push a walker through a wall")
	wall.free()
	_start([_line("car")])
	player.spawn_at(Vector3(0, 0, -7), Vector3.ZERO)
	other.reset_at(Transform3D(Basis.IDENTITY, Vector3.ZERO))
	car = _place(0, -obstacle.half_width - motion.actors[0].half_length - .07, 10.5)
	motion._step(DT, 0)
	_check(other.hits == 2 and not other.freeze and car.speed < 8, "An abandoned loan car remains physical after the player exits")
	other.free()


func _benchmark() -> void:
	var lines: Array[Dictionary] = []
	for z in [-11, -9, -7, 7, 9, 11]:
		lines.append(_line("walk", Vector3.RIGHT, Vector3(0, 0, z), 34))
	for z in [-4, 0, 4]:
		lines.append(_line("car", Vector3.RIGHT, Vector3(0, 0, z), 12))
	player.spawn_at(Vector3(0, 0, 13), Vector3.ZERO)
	_start(lines, null, false)
	var reference := motion
	motion = null
	_start(lines)
	# Alternate the order at every tick so both runs see the same CPU load.
	var times := [PackedInt64Array(), PackedInt64Array()]
	var overhead := PackedInt64Array()
	var locals := 0
	for frame in 300:
		for i in 2:
			var index := (i + frame) % 2
			var trial := motion if index == 1 else reference
			var tick := Time.get_ticks_usec()
			trial._step(DT, 0)
			var elapsed := Time.get_ticks_usec() - tick
			if frame >= 60:
				times[index].append(elapsed)
		if frame >= 60:
			overhead.append(times[1][-1] - times[0][-1])
			locals += motion._contacts._local.size()
	overhead.sort()
	times[0].sort()
	times[1].sort()
	print("TRAFFIC_BENCH backend=%s method=%s viewport=%s cpu=%s fixed=60Hz warmup=60 n=240 actors=%d local=%.1f median_us=%d/%d p95_us=%d/%d paired_median_us=%d" %
			[DisplayServer.get_name(), RenderingServer.get_current_rendering_method(), root.size, OS.get_processor_name(),
			motion.actors.size(), float(locals) / overhead.size(), times[0][120], times[1][120],
			times[0][228], times[1][228], overhead[120]])
	reference.free()
