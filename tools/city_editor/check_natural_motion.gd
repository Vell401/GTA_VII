extends SceneTree

## Run without a camera or physics world so gait, timing and passing
## behaviour are measured in the simulation, including distant actors.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Course := Actor.Course
const DT := 1.0 / 30.0


class Pavement extends Course:
	var space := .4
	var pinch := INF

	func margin(s: float) -> float:
		return lerpf(.34, space, smoothstep(0, 1.6, absf(s - pinch)))


var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--stress" in args or "--northspan" in args:
		_stress("--northspan" in args, args)
	else:
		_distribution()
		_drift()
		_loop()
		_meetings()
		_shoulders()
		_narrow()
		_player()
		_stops()
		_signal_horizon()
		_vehicle_forecast()
		_transport()
	print("NATURAL_MOTION checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)


## Optional 120 s trial in either district. Use -- --northspan 517 for
## a single seed, or -- --stress --realtime 517 for Marea at 60 Hz.
func _stress(northspan: bool, args: PackedStringArray) -> void:
	var hz := 60 if "--realtime" in args else 10
	var dt := 1.0 / hz
	var sample_ticks := roundi(.5 * hz)
	var motion := preload("res://scripts/mobility/city_motion.gd").new()
	var doc := preload("res://tools/city_editor/document.gd").new()
	var player := CharacterBody3D.new()
	var camera := Camera3D.new()
	root.add_child(motion)
	var seeds := [517, 42, 0]
	var authored := 0
	if northspan:
		var error := doc.load_json("res://tools/city_editor/examples/northspan.json")
		_expect(error == OK, "Open Northspan plan")
		for row in doc.routes:
			authored += int(row.get("count", 1))
	else:
		root.add_child(player)
		root.add_child(camera)
		camera.look_at_from_position(Vector3(38, 45, 70), Vector3(38, 0, 0))
		player.position = Vector3(0, 0, 30)
		doc.new_starter()
		seeds.append_array([2147483647, 127, 2026])
	for arg in args:
		if arg.is_valid_int():
			seeds = [arg.to_int()]
	for k in seeds:
		doc.set_traffic_options(k, 1)
		motion.refresh(doc, null if northspan else camera, null if northspan else player)
		var bus: Actor
		var car: Actor
		var idle := {}
		var progress := {}
		var contacts := {}
		for actor in motion.actors:
			idle[actor] = 0
			progress[actor] = actor.along
			if actor.mode == "bus" and actor.path.loop:
				bus = actor
			elif actor.mode == "car" and actor.path.loop:
				car = actor
		var longest := {}
		for tick in 120 * hz:
			motion._step(dt, roundi(tick * dt * 1000.0))
			for a in motion.actors:
				if not a.active:
					continue
				idle[a] = idle[a] + 1 if absf(a.along - progress[a]) < .05 * dt else 0
				progress[a] = a.along
				if not a.finished and (not northspan or a.number < authored):
					longest[a.mode] = maxf(longest.get(a.mode, 0.0), idle[a] * dt)
				if tick % sample_ticks == 0:
					motion._nearby(a)
					for b in motion._near:
						if b.active and b.number > a.number and a.overlaps(b, 0):
							contacts[Vector2i(a.number, b.number)] = true
		var moved := {}
		var waiting := []
		var stalled := []
		for a in motion.actors:
			if a.metres > 1 and (not northspan or a.number < authored):
				moved[a.mode] = moved.get(a.mode, 0) + 1
			if idle[a] > 25 * hz and not a.finished:
				if not northspan or a.number < authored:
					waiting.append(a.number)
					if idle[a] >= 64 * hz:
						stalled.append(a.number)
				if "--trace" in args:
					print("  ", a.number, " ", a.at, " axis=", a._axis, " lane=", snappedf(a._lane * a.direction, .01), "/", snappedf(a.path.margin(a.along), .01), " zebra=", not a.crossing.is_empty(), " travel=", snappedf(a.metres, .1))
					motion._nearby(a)
					for b in motion._near:
						if b.overlaps(a, .12) or a._clearance([b]) < .02:
							print("    by ", b.number, " ", b.mode, " ", b.at, " axis=", b.forward, " room=", snappedf(a._clearance([b]), .01), " vel=", b.speed, " id=", b.id)
		print("NORTHSPAN" if northspan else "MAREA", " seed=", k, " hz=", hz, " actors=", motion.actors.size(),
				" moved=", moved, " longest_stop_s=", longest, " waiting_25s=", waiting, " contacts=", contacts.keys())
		_expect(contacts.is_empty(), "No overlapping actors for seed %d" % k)
		_expect(stalled.is_empty(), "No unfinished trip stationary for the last two signal cycles: %s" % [stalled])
		if northspan:
			var total := 0
			for amount: int in moved.values():
				total += amount
			_expect(total == authored, "All authored participants progress for seed %d" % k)
		else:
			if bus and car:
				print("  bus=", bus.metres, "/", bus.path.length, " car=", car.metres)
			_expect(bus and car and bus.metres > 100 and car.metres > 100, "Marea " + str(k))
	motion.free()
	camera.free()
	player.free()


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)


func _line(mode: String = "walk") -> Dictionary:
	return {"mode": mode, "loop": false, "points": PackedVector3Array([Vector3.ZERO, Vector3.RIGHT * 128]),
			"signals": [], "stops": PackedFloat32Array()}


func _new_actor(course: Course, key: int, variation := 1.0, i := 0, count := 1, automatic := false) -> Actor:
	var actor := Actor.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	actor.configure(course, rng, i, count, automatic, variation)
	actor.number = key
	return actor


func _distribution() -> void:
	for mode: String in ["walk", "car"]:
		var line := Course.new(_line(mode))
		var fixed := _new_actor(line, 1, 0)
		var varied := _new_actor(line, 1, 1, 0, 8)
		var gap := 0.0
		var pace := 0.0
		for i in range(1, 8):
			var other := _new_actor(line, i + 1, 1, i, 8)
			var nominal := (fixed.last - fixed.first) / 8.0
			gap = maxf(gap, absf(other.along - varied.along - nominal))
			pace = maxf(pace, absf(other.cruise - varied.cruise))
			varied = other
		_expect(gap > 2.0 and pace > .15, "%s group varies in starting intervals and pace" % mode)
		var other := _new_actor(line, 99, 0)
		for tick in 120:
			fixed.advance(DT, 0, [])
			other.advance(DT, 0, [])
		_expect(fixed.speed == other.speed and fixed.at.z == 0.0 and other.at.z == 0.0,
				"%s with variation off follows the axis at a common speed" % mode)


func _drift() -> void:
	var line := Pavement.new(_line())
	line.space = 1.2
	var max_angle := 0.0
	var span := 0.0
	var smooth := true
	for seed_value in range(1, 10):
		var a := _new_actor(line, seed_value)
		var b := _new_actor(line, seed_value)
		var min_lane := a.at.z
		var max_lane := a.at.z
		for tick in 1200:
			var start := a.at
			var facing := a.forward
			a.advance(DT, 0, [])
			b.advance(DT, 0, [])
			var motion := a.at - start
			smooth = smooth and a.at == b.at and motion.normalized().dot(a.forward) > .999
			smooth = smooth and facing.dot(a.forward) > .999 and absf(a.at.z) <= line.space
			max_angle = maxf(max_angle, a.forward.angle_to(Vector3.RIGHT))
			min_lane = minf(min_lane, a.at.z)
			max_lane = maxf(max_lane, a.at.z)
		span += max_lane - min_lane
	span /= 9.0
	print("FREE_WALK mean_span=%.3f max_angle_deg=%.2f" % [span, rad_to_deg(max_angle)])
	_expect(span > .27 and max_angle < deg_to_rad(14), "Visible, gentle drift on open paving")
	_expect(smooth, "Repeatable heading follows actual movement without frame noise")
	var full := _new_actor(line, 13)
	var half := _new_actor(line, 13)
	for tick in 600:
		full.advance(DT, 0, [])
		half.advance(DT * .5, 0, [])
		half.advance(DT * .5, 0, [])
	_expect(full.at.distance_to(half.at) < .05, "Same route and seed stay close at 30 and 60 Hz")


func _loop() -> void:
	var row := _line()
	row.loop = true
	var ring := PackedVector3Array()
	for i in 48:
		ring.append((Vector3.RIGHT * 8).rotated(Vector3.UP, TAU * i / 48.0))
	ring.append(ring[0])
	row.points = ring
	var actor := _new_actor(Course.new(row), 8)
	actor.place(actor.path.length - .3)
	var offsets := []
	var smooth := true
	for tick in 2000:
		var before := actor.at
		var heading := actor.forward
		var distance := actor.along
		actor.advance(DT, 0, [])
		if actor.along < distance:
			offsets.append(actor._lane)
		smooth = smooth and before.distance_to(actor.at) < .09 and heading.dot(actor.forward) > .98
	_expect(smooth and offsets.size() > 1 and absf(offsets[0] - offsets[1]) > .01,
			"Continuous curve and different offsets across successive laps")


func _pair(a: Actor, b: Actor, ticks: int, note: String) -> void:
	var clear := true
	for i in ticks:
		a.advance(DT, 0, [b])
		clear = clear and not a.overlaps(b, 0)
		b.advance(DT, 0, [a])
		clear = clear and not a.overlaps(b, 0) and absf(a._lane) <= a.path.margin(a.along) + .0001
		clear = clear and absf(b._lane) <= b.path.margin(b.along) + .0001
	_expect(clear and a.along > b.along + .75, "%s at %s / %s" % [note, a.at, b.at])


func _meetings() -> void:
	var line := Pavement.new(_line())
	for seed_value in 5:
		var a := _new_actor(line, seed_value, 0 if seed_value == 0 else 1)
		var b := _new_actor(line, seed_value + 30)
		b.direction = -1
		a.place(20)
		b.place(20.85 if seed_value == 0 else 27)
		_pair(a, b, 165, "Head-on passing")
		a = _new_actor(line, 10 + seed_value)
		b = _new_actor(line, 20 + seed_value)
		a.place(12)
		b.place(14)
		a.speed = 1.75
		a.cruise = a.speed
		b.speed = 1.05
		b.cruise = b.speed
		_pair(a, b, 210, "Overtaking")
	var bend := _line()
	bend.points = PackedVector3Array([Vector3.ZERO, Vector3(15, 0, 0), Vector3(16, 0, 1), Vector3(16, 0, 20)])
	line = Pavement.new(bend)
	line.pinch = 15.7
	var a := _new_actor(line, 31)
	var b := _new_actor(line, 32)
	a.place(12.5)
	b.direction = -1
	b.place(18.9)
	_pair(a, b, 180, "Opposing walkers near a narrowing bend")
	a.place(0.0)
	b.place(1.0)
	_pair(a, b, 130, "Room to reverse at the end of an open walk")


func _narrow() -> void:
	for kind: String in ["auto", "authored", "crossing", "signal"]:
		var row := _line()
		if kind == "crossing":
			row.crossings = [{"first": 14.0, "last": 26.0}]
		elif kind == "signal":
			row.signals = [{"distance": 22.0, "phase": 0}]
		var line := Pavement.new(row)
		line.space = .14
		var a := _new_actor(line, 1)
		var b := _new_actor(line, 2, 1.0, 0, 1, kind != "authored")
		a.place(20)
		b.direction = -1
		b.place(22)
		var clear := true
		var turns := 0
		for i in 180:
			var start := b.at
			var heading := b.direction
			a.advance(DT, 0, [b])
			b.advance(DT, 0, [a])
			turns += int(b.direction != heading)
			clear = clear and not a.overlaps(b, 0) and b.at.distance_to(start) < .09
		_expect(clear and turns == int(kind == "auto") and a.direction == 1, "Single file: " + kind)


func _shoulders() -> void:
	var line := Pavement.new(_line())
	var a := _new_actor(line, 1, 0)
	var b := _new_actor(line, 2, 0)
	a.place(20)
	b.direction = -1
	b.place(20.67)
	a._blocked_time = .5
	a.advance(DT, 0, [b])
	_expect(a.along < 20 and a.forward.x < -.99 and a.walk_heading().x > .99,
			"A step back does not reverse the torso")
	var smooth := true
	for tick in 90:
		var before := a.walk_heading()
		a.advance(DT, 0, [b])
		b.advance(DT, 0, [a])
		smooth = smooth and a.walk_heading().angle_to(before) < .20
		smooth = smooth and a.walk_heading().angle_to(Vector3.RIGHT) < deg_to_rad(30.01)
	_expect(smooth and a.along > b.along, "Shoulders ease through a close meeting")


func _player() -> void:
	var line := Pavement.new(_line())
	var player := Actor.new()
	player.mode = "player"
	player.at = Vector3.RIGHT * 30
	for margin: float in [.4, .94]:
		line.space = margin
		var actor := _new_actor(line, 5)
		var clear := true
		for tick in 240:
			actor.advance(DT, 0, [player])
			clear = clear and not actor.overlaps(player, 0) and absf(actor.at.z) <= margin
		if margin > .8:
			_expect(clear and actor.along > 31.0, "Pass player when space allows")
		else:
			_expect(clear and actor.along < 29.3 and actor.speed == 0.0, "Stop on narrow walk")
			player.at.z = 3.0
			actor.advance(DT, 0, [player])
			_expect(actor.speed > 0.0, "Restart after player moves")
			player.at.z = 0.0


func _stops() -> void:
	var row := _line()
	row.signals = [{"distance": 26, "phase": 0}]
	var a := _new_actor(Pavement.new(row), 14)
	for tick in 120:
		a.advance(DT, 16000, [])
	var wait := a.at
	var waiting_heading := a.walk_heading()
	var odometer := a.metres
	for tick in 60:
		a.advance(DT, 16000, [])
	_expect(a.speed == 0.0 and a.at == wait and a.metres == odometer and a.walk_heading() == waiting_heading,
			"No drift, twist or stride while stopped")
	a.advance(DT, 0, [])
	var obstacle := Actor.new()
	obstacle.mode = "car"
	obstacle.forward = Vector3.RIGHT
	obstacle.at = a.at + Vector3.RIGHT * .73
	a.speed = 1.0
	var start := a.at
	var facing := a.forward
	odometer = a.metres
	a.advance(DT, 0, [obstacle])
	_expect(a.at == start and a.metres == odometer and a.forward == facing and a.speed == 0.0,
			"Rejected step preserves position, orientation and stride")


func _signal_horizon() -> void:
	var row := _line("car")
	row.signals = [{"distance": 1.0, "phase": 0}, {"distance": 32.0, "phase": 0},
			{"distance": 72.0, "phase": 1}, {"distance": 74.0, "phase": 0}]
	var road := Course.new(row)
	_expect(road.red_light(0, 1, 2, 16000) == 0.0, "A bumper starting beyond the first red line waits")
	_expect(road.red_light(31, 1, 2, 16000) == INF and road.red_light(32, 1, 2, 16000) == 39.75,
			"Skip a passed stop line and a green light, brake at the exact 40 m horizon")
	row.loop = true
	row.signals = [{"distance": .03, "phase": 0}, {"distance": 128.0, "phase": 0}]
	road = Course.new(row)
	_expect(is_equal_approx(road.red_light(124, 1, 2, 16000), 1.78),
			"Preserve stop-line order within the braking margin at a loop join")


func _vehicle_forecast() -> void:
	var row := _line("car")
	row.points = PackedVector3Array([Vector3.ZERO, Vector3(2, 0, 0), Vector3(20, 1, 0),
			Vector3(21, 1, 2), Vector3(21, 1, 20), Vector3(0, 0, 20), Vector3.ZERO])
	for circuit in [false, true]:
		row.loop = circuit
		var car := _new_actor(Course.new(row), 12)
		var worker := _new_actor(car.path, 12)
		var inside := true
		for i in 401:
			car.place(lerpf(car.first, car.last, i / 400.0))
			var bounds := car.path.forecast_bounds(car.along)
			car.copy_motion_to(worker)
			inside = inside and car._forecast_box() == bounds.expand(car.at) \
					and worker._forecast_box() == car._forecast_box()
			for point in car._predict():
				inside = inside and bounds.has_point(point)
		_expect(inside, "Forecast stays inside its bounds over bends, a slope and a loop join")
	var main := _new_actor(Course.new(_line("car")), 1, 0.0)
	row = _line("car")
	row.points = PackedVector3Array([Vector3(40, 0, -20), Vector3(40, 0, 20)])
	var side := _new_actor(Course.new(row), 2, 0.0)
	main.place(30)
	side.place(10)
	_expect(main._clearance([side]) == INF and side._clearance([main]) < INF,
			"Keep right of way when two trajectories cross within the forecast")
	row.points = PackedVector3Array([Vector3(0, 0, 6), Vector3(128, 0, 6)])
	var parallel := _new_actor(Course.new(row), 5, 0.0)
	main.place(30)
	parallel.place(30)
	_expect(main._clearance([parallel]) == INF and main._forecast.is_empty() and parallel._forecast.is_empty(),
			"Disjoint lanes need no sampling of future poses")
	parallel.at = main.at + Vector3.RIGHT * 3.0
	parallel.forward = Vector3.BACK
	_expect(main._clearance([parallel]) == 0.0, "A collision can push a vehicle out of its cached lane")
	var sampled := parallel._forecast_box()
	parallel.at += Vector3.BACK * 12.0
	_expect(parallel._forecast_box() == sampled, "Keep the sampled forecast origin until the next pose")
	var bus := _new_actor(Course.new(_line("bus")), 3)
	var consistent := true
	for angle in 12:
		bus.forward = Vector3.RIGHT.rotated(Vector3.UP, angle * PI / 12.)
		for offset in range(-48, 49):
			bus.at = main.at + Vector3(offset * .25, 0, 1.1)
			consistent = consistent and (main._blocked([bus], true) != null) == main.overlaps(bus, .05)
	_expect(consistent, "Broad phase preserves contact with a turning bus")
	var walker := _new_actor(Course.new(_line()), 4)
	walker.at = main.at + Vector3.RIGHT * 12.
	walker.crossing = {"mode": "walk", "at": main.at, "forward": Vector3.RIGHT,
			"height": 1.8, "half_width": 2., "half_length": 3.}
	_expect(main._blocked([walker], false) == walker, "A reserved crossing can extend beyond its walker")


func _transport() -> void:
	for mode: String in ["car", "rail", "bus"]:
		var row := _line(mode)
		if mode != "car":
			row.points = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT * 47, Vector3.RIGHT * 128])
			row.stops = PackedFloat32Array([47])
		var a := _new_actor(Course.new(row), 12)
		var visited := false
		var maximum := 0.0
		var from := a.at
		for tick in 300:
			a.advance(DT, 0, [])
			maximum = maxf(maximum, absf(a.at.z))
			if a.dwell > 0.0 and absf(a.along - 47) < .001:
				visited = a.at.z == 0.0 and a.speed == 0.0
		if mode == "car":
			_expect(maximum > .002 and maximum <= .20 and absf(a.at.z - from.z) < .06,
					"Driver keeps a restrained offset within one lane")
		else:
			_expect(visited and (mode != "rail" or maximum == 0.0), "%s stops precisely on axis" % mode)
