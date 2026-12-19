extends SceneTree

const Network := preload("res://scripts/mobility/route_network.gd")
const Course := preload("res://scripts/mobility/motion_path.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
const Starter := preload("res://tools/city_editor/starter_block.gd")

var failed := 0
var checks := 0
var network := Network.new()


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--benchmark"):
		_benchmark()
		return
	_run.call_deferred()


func _run() -> void:
	_storage()
	_catalog()
	_shapes()
	_streets()
	_fork()
	_bridges()
	_transit()
	_widths()
	_bends()
	_starter()
	_retail()
	await _alley_lamps()
	print("ROUTE_NETWORK sections=%d checks=%d failed=%d" % [Parts.PARTS.size(), checks, failed])
	quit(1 if failed else 0)


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)


func _route(mode: String, anchors: Array, expected := true) -> Dictionary:
	var result := network.resolve({"mode": mode, "points": anchors})
	_expect(result.ok == expected, "%s %s expected %s, %s" % [mode, anchors, expected, result.error])
	if expected and result.ok:
		var smooth := true
		for i in range(1, result.points.size()):
			var segment: Vector3 = result.points[i] - result.points[i - 1]
			if segment.length() > 1.6 or absf(segment.y) > .3:
				smooth = false
		_expect(smooth, "Jump on %s %s" % [mode, anchors])
	return result


func _one(id: String) -> Layout:
	var layout := Layout.new()
	layout.add_piece(id, Transform3D.IDENTITY)
	network.build(layout)
	return layout


func _join(layout: Layout, id: String, from: int, slot: int, start := 0) -> int:
	return layout.add_piece(id, Layout.snap(id, start, layout.port_at(from, slot)))


func _storage() -> void:
	var layout := Layout.new()
	layout.add_piece("avenue_straight_32", Transform3D.IDENTITY)
	var car := {"mode": "car", "points": [[0, 1.8], [32, 5.2]]}
	var bus := {"mode": "bus", "points": [[0, 1.8], [32, 1.8]]}
	var preview := Network.new()
	preview.build(layout)
	preview.prepare_routes([car, bus])
	_expect(preview._graphs.is_empty(), "Small preview stays lazy")
	_expect(preview.resolve(car).ok and preview._graphs.keys() == ["car"], "Single-mode preview")
	for i in range(1, Network.PARALLEL_SECTIONS):
		layout.pieces.append({"id": "avenue_straight_32", "pose": Transform3D(Basis.IDENTITY, Vector3.RIGHT * i * 32)})
	layout.rebuild_ports()
	preview.build(layout)
	var direct := Network.new()
	direct.build(layout)
	preview.prepare_routes([car, {"mode": "bus", "points": []}])
	_expect(preview._graphs.is_empty(), "Invalid rows do not request a second mode")
	preview.prepare_routes([car, bus])
	for row: Dictionary in [bus, car]:
		var expected := direct.resolve(row)
		_expect(expected.ok and preview.resolve(row) == expected, "Prepared path " + row.mode)
		_expect(preview.auto_routes(row.mode, 3, 517) == direct.auto_routes(row.mode, 3, 517),
				"Prepared seeded paths " + row.mode)
	_expect(preview._graphs.size() == 2, "Only requested graphs built")

	layout = Layout.new()
	var shape := {"profile": "avenue", "a": [36, 0], "b": [64, 60], "reverse": true, "end": [100, 4, 60]}
	layout.add_piece("drawn", Transform3D.IDENTITY, shape)
	preview.build(layout)
	var original := layout.pieces[0]
	var tracks: Array = preview._sections[0].tracks
	original.pose = Transform3D(Basis.IDENTITY, Vector3.RIGHT)
	layout.rebuild_ports()
	preview.build(layout)
	_expect(is_same(preview._sections[0].tracks, tracks) and preview._sections[0].pose == original.pose,
			"Moving a curve reuses only local tracks")
	var changed := original.duplicate(true)
	changed.erase("_curve")
	changed.curve.end[1] = 3
	layout.pieces[0] = changed
	layout.rebuild_ports()
	preview.build(layout)
	_expect(preview._sections[0].tracks != tracks and preview._curves.size() == 1, "Edited curve replaces tracks")
	layout.pieces[0] = original
	layout.rebuild_ports()
	preview.build(layout)
	_expect(preview._sections[0].tracks == tracks and preview._curves.size() == 1, "Undo restores tracks")


func _catalog() -> void:
	for id: String in Parts.PARTS:
		var layout := _one(id)
		var count := 0
		for mode: String in Network.MODES:
			var tracks := network.lines(mode)
			if tracks.is_empty():
				continue
			count += tracks.size()
			var a := network.auto_routes(mode, 2, 42)
			var b := network.auto_routes(mode, 2, 42)
			_expect(a == b and a.size() == 2 and a[0].length > 2, "Deterministic auto " + id + " " + mode)
			for route in a:
				_path_checks(id, route)
			if mode == "walk":
				_inspect_masts(id, layout)
		_expect(count > 0, "No tracks on " + id)
		if id.ends_with("_interchange"):
			_interchange(id)


func _path_checks(id: String, route: Dictionary) -> void:
	var course := Course.new(route)
	var valid: bool = course.points.size() == route.margins.size() and is_equal_approx(course.length, route.length)
	var max_width: float = {"rail": 0.0, "walk": 1.3, "car": .24, "bus": .09}[route.mode]
	var s := 0.0
	for i in course.points.size():
		if i > 0:
			var a := course.points[i - 1]
			var b := course.points[i]
			var distance := a.distance_to(b)
			var t := s + distance * .25
			var p := course.sample(t)
			valid = valid and absf(p.y - lerpf(a.y, b.y, .25)) < .0001
			valid = valid and p.distance_to(a.lerp(b, .25)) < .115
			s += distance
		valid = valid and course.sample(s).distance_to(course.points[i]) < .0001
		var margin := course.margin(s)
		valid = valid and margin >= 0 and margin <= minf(max_width, route.margins[i]) + .00001
	for stop in course.stations:
		valid = valid and course.margin(stop) < .001
	_expect(valid, "Graph knots, height and lateral envelope on %s %s" % [id, route.mode])


func _inspect_masts(id: String, layout: Layout) -> void:
	var seen := INF
	var where := Vector3.ZERO
	var lights := Layout.RoadLights.placements(layout.pieces, Layout.routes_for)
	for line in network.lines("walk"):
		var anchors := []
		for p in line:
			anchors.append([p.x, p.y, p.z])
		var route := network.resolve({"mode":"walk","points":anchors})
		if not route.ok:
			continue
		var c := Course.new(route)
		for k in ceili(c.length * 10) + 1:
			var s := k * .1
			var p := c.sample(s)
			for lamp in lights:
				if lamp.kind == "tunnel" or absf(lamp.base.y - p.y) > 1:
					continue
				var d := p.distance_to(lamp.base) - c.margin(s)
				if d < seen:
					seen = d
					where = p
	_expect(seen >= (.465 if id == "alley_straight_24" else .54), "Mast clearance %s %s %.3f" % [id, where, seen])


func _alley_lamps() -> void:
	var layout := _one("alley_straight_24")
	_join(layout, "viaduct_yard", 0, 1)
	network.build(layout)
	var course := Course.new(_route("walk", [[0, 2.74], [24, 2.74], [44, 3.24]]))
	var scene := layout.scene_root()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	var fixtures := scene.get_node("RoadLighting/Fixtures")
	var space := scene.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = .36
	capsule.height = 1.80
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	var clear := true
	var level := 0.0
	var lamps := 0
	for pole: Node3D in fixtures.get_children():
		if pole.get_meta("road_piece") != 0:
			continue
		lamps += 1
		var foot := pole.to_global(Vector3(0, 0, Layout.RoadLights.MARINA_MAST_Z))
		_expect(foot.z + .175 * pole.scale.z <= 3.0, "Alley foot on paving")
	for i in 240:
		var p := course.sample(i * .1)
		query.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * .90)
		for hit in space.intersect_shape(query):
			clear = clear and not fixtures.is_ancestor_of(hit.collider)
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .3, p - Vector3.UP * .3)
		var floor_hit := space.intersect_ray(ray)
		if floor_hit.is_empty():
			clear = false
		else:
			level = maxf(level, absf(p.y - floor_hit.position.y))
	_expect(lamps == 2 and clear and level < .055, "Alley lamp collision and garage slopes %.4f" % level)
	scene.free()


func _retail() -> void:
	var doc: Variant = load("res://tools/city_editor/document.gd").new()
	if doc.load_json("res://tools/city_editor/examples/northspan.json") != OK:
		_expect(false, "Cannot load Northspan")
		return
	network.build(doc.layout, doc.objects)
	for side: int in [-1, 1]:
		var curb := 32 + 5.4 * side
		var course := Course.new(_route("walk", [[56, curb], [120, curb]]))
		var tight := INF
		var post := INF
		var seat := INF
		var location := Vector3.ZERO
		for i in ceili(course.length * 10):
			var s := i * .1
			var p := course.sample(s)
			var room := course.margin(s)
			tight = minf(tight, room)
			var x := p.x - 56
			var z := (p.z - 32) * side
			var d := Vector2(maxf(0, absf(x - (38 if side > 0 else 26)) - .56), maxf(0, absf(z - 7.03) - .14)).length() - room
			if post > d:
				post = d
				location = p
			if side > 0:
				seat = minf(seat, Vector2(maxf(0, absf(x - 32.5) - .98), maxf(0, absf(z - 7.18) - .34)).length() - room)
		_expect(tight >= .335 and minf(post, seat) >= .36,
				"Retail pass %s width %.3f stop %.3f bench %.3f" % [location, tight, post, seat])


func _fork() -> void:
	_one("street_y")
	for slot in [1, 2]:
		var arm: Dictionary = Parts.PARTS.street_y.ports[slot]
		var axis := Vector3(arm.out[0], 0, arm.out[1])
		var side := signf(axis.z)
		var west := Vector3(-24, 0, side * 1.8)
		var branch := Layout.point(arm.at) + axis.cross(Vector3.UP) * side * 1.8
		var anchors := [[west.x, west.z], [branch.x, branch.z]]
		if side < 0:
			anchors.reverse()
		var bus := Course.new(_route("bus", anchors))
		# Compare the swept side of the Baylink shuttle to the actual
		# outside kerb fillet in tools/roads/fork.py.
		var radius := 7.0 / tan(axis.angle_to(Vector3.RIGHT) * .5)
		var center := Vector2(-7, side * radius)
		var room := INF
		for i in ceili(bus.length * 10):
			var s := .1 * i
			var p := bus.sample(s)
			var gap := Vector2(p.x, p.z).distance_to(center) - (radius - 3.70)
			room = minf(room, gap - 1.054 - bus.margin(s))
		_expect(room > .75, "Baylink stays inside Y arm %d by %.3f" % [slot, room])


func _widths() -> void:
	_one("street_straight_32")
	var row := _route("walk", [[0, .15, 5.4], [32, .15, 5.4]])
	var street := Course.new(row)
	var back := Course.new(_route("walk", [[32, .15, 5.4], [0, .15, 5.4]]))
	_expect(street.margin(16) > .65 and street.margin(8) < .42, "Room recovers past street lamp")
	var clear := true
	for k in 320:
		var s := k * .1
		var p := street.sample(s)
		var room := street.margin(s)
		clear = clear and p.z - room >= 4.07 and p.z + room <= 6.04
		clear = clear and room >= .335 and absf(room - street.margin(s - .1)) < .026
		clear = clear and p.distance_to(back.sample(back.length - s)) < .0001
		clear = clear and absf(room - back.margin(back.length - s)) < .0001
	_expect(clear, "Street kerbs, continuity and identical reverse traversal")
	row.erase("margins")
	var old := Course.new(row)
	_expect(old.margin(16) > 0 and old.margin(16) <= .45, "Conservative older scene")
	var car := Course.new(_route("car", [[0, 1.8], [32, 1.8]]))
	var bus := Course.new(_route("bus", [[0, 1.8], [32, 1.8]]))
	_expect(car.margin(16) >= .12 and bus.margin(16) > .01 and bus.margin(16) < car.margin(16),
			"Less drift for the longer vehicle")
	for spec in [["avenue_straight_32", 32, 9.72], ["park_straight_24", 24, 0],
			["path_straight_16", 16, 0], ["canal_32", 32, -9.4]]:
		_one(spec[0])
		var wide := Course.new(_route("walk", [[0, spec[2]], [spec[1], spec[2]]]))
		_expect(wide.margin(1.0) > .95, "Open promenade on " + str(spec[0]))
	_one("street_cross")
	var cross := Course.new(_route("walk", [[-15, 5.4], [-15, -5.4]]))
	var mark: Dictionary = cross.crossings[0]
	_expect(cross.signals[0].distance == mark.first and cross.reverse_signals[0].distance == mark.last
			and absf(cross.sample(mark.first).z - 5.4) < .001 and absf(cross.sample(mark.last).z + 5.4) < .001
			and cross.margin((mark.first + mark.last) * .5) <= .64
			and minf(cross.margin(mark.first), cross.margin(mark.last)) >= .5,
			"Kerbs, zebra width, room to pass and both signals")
	_one("marina_32")
	var finger := Course.new(_route("walk", [[3, 12], [3, 25.5]]))
	_expect(finger.margin(6) < .22, "Narrow pontoon")
	_one("street_bus_bay")
	var bay := Course.new(_route("bus", [[0, 1.8], [56, 1.8]]))
	var station := bay.stations[1]
	_expect(bay.margin(station) == 0 and bay.margin(station + 3) < bay.margin(station + 8)
			and bay.margin(station - 3) < bay.margin(station - 8), "Approach and depart along platform")


func _bends() -> void:
	_one("path_t")
	var course := Course.new(_route("walk", [[10, 0], [0, 10]]))
	var at := course.length * .5
	var before := (course.sample(at) - course.sample(at - .003)).normalized()
	var after := (course.sample(at + .003) - course.sample(at)).normalized()
	_expect(before.dot(after) > .999 and course.sample(at).distance_to(Vector3(0, .15, 0)) < .001,
			"Continuous tangents at a right-angle footpath junction")
	var points := PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(1, 0, 1), Vector3.BACK, Vector3.ZERO])
	var ring := Course.new({"mode":"walk", "loop":true, "points":points, "stops":PackedFloat32Array(),
			"signals":[], "margins":PackedFloat32Array([.6,.4,.7,.7,.6])})
	before = (ring.sample(0) - ring.sample(-.003)).normalized()
	after = (ring.sample(.003) - ring.sample(0)).normalized()
	_expect(before.dot(after) > .999 and absf(ring.margin(-.003) - ring.margin(.003)) < .001
			and ring.sample(-.5) == ring.sample(3.5), "No seam on the closing corner")


func _interchange(id: String) -> void:
	var ports: Array = Parts.PARTS[id].ports
	for i in ports.size():
		for j in ports.size():
			if i == j:
				continue
			var anchors := []
			for k: int in [i, j]:
				var port: Dictionary = ports[k]
				var d := Vector3(port.out[0], 0, port.out[1])
				var p := Layout.point(port.at) + d.cross(Vector3.UP) * (-1.8 if k == i else 1.8)
				anchors.append([p.x, p.y, p.z])
			var result := _route("car", anchors)
			var a := Layout.point(anchors[0])
			var b := Layout.point(anchors[1])
			_expect(result.length >= a.distance_to(b) - 1, "%s %d → %d" % [id, i, j])
	_expect(network.lines("walk").is_empty(), "No pedestrian ramps on " + id)


func _shapes() -> void:
	for invalid: Variant in [{}, {"mode": "bad", "points": [[0, 0], [1, 0]]},
			{"mode": "walk", "points": [[0, 0]]}, {"mode": "walk", "points": [[0, 1], [1, NAN]]},
			{"mode": "bus", "points": [[1, 2], [3, 5]], "count": -2},
			{"mode": "car", "points": [[0, 1, 2, 3], [1, 2]]},
			{"mode": "rail", "points": [[0, 1], [1, 2]], "count": 1.5}]:
		_expect(not Network.validate(invalid), "Invalid row accepted")
	_expect(Network.validate({"mode": "walk", "points": [[1, 2, 3], [3, 4]], "count": 64.0}), "Mixed heights")
	for profile: String in Layout.RoadCurve.TEMPLATES:
		var layout := Layout.new()
		var curve := {"profile": profile, "a": [36, 0], "b": [64, 60], "reverse": true,
				"end": [100, 0 if profile == "canal" else 4, 60]}
		_expect(layout.add_piece("drawn", Transform3D.IDENTITY, curve) == 0, "Accepted curve " + profile)
		network.build(layout)
		var mode := "walk" if profile in ["park", "path", "canal"] else "car"
		var z := 9.4 if profile == "canal" else 0.0
		var route := _route(mode, [[0, z], [100, 60 + z]])
		_expect(route.length > 110, "Curve length " + profile)
		if profile == "rail":
			_route("rail", [[0, 11.5, -8.3], [100, 15.5, 51.7]])


func _streets() -> void:
	var layout := _one("street_straight_32")
	_route("car", [[2, 0], [30, 0]])
	_route("car", [[30, 0], [2, 0]])
	_route("car", [[30, 1.8], [2, 1.8]], false)
	_route("walk", [[2, 5.4], [2, -5.4]], false)
	_join(layout, "street_turnaround", 0, 1)
	network.build(layout)
	_route("car", [[5, 1.8], [5, -1.8]])
	_route("walk", [[5, 5.4], [5, -5.4]])
	layout = _one("street_cross")
	var along := _route("car", [[-15, 1.8], [1.8, -15]])
	_expect(along.signals.size() == 1 and along.signals[0].phase == 0, "Stop at X approach")
	var across := _route("bus", [[-1.8, -15], [15, 1.8]])
	_expect(across.signals.size() == 1 and across.signals[0].phase == 1, "Stop at Z approach")
	var crossing := _route("walk", [[-15, 5.4], [-15, -5.4]])
	_expect(crossing.signals.size() == 1 and crossing.signals[0].phase == 1, "Wait before zebra")
	layout = _one("street_driveway_32")
	_join(layout, "alley_straight_24", 0, 2)
	network.build(layout)
	_route("car", [[2, 1.8], [14.85, 32]])
	_route("walk", [[2, 5.4], [13.26, 32]])
	_route("bus", [[2, 1.8], [14.85, 32]], false)
	_one("street_parking_48")
	_route("car", [[1, 1.8], [24, 4.95], [47, 1.8]])
	_one("avenue_straight_32")
	_route("car", [[0, 1.8], [32, 5.2]])
	_route("car", [[0, 1.8], [32, -5.2]], false)
	layout = _one("street_straight_32")
	_join(layout, "street_straight_32", 0, 1)
	_join(layout, "street_straight_32", 1, 1)
	network.build(layout)
	_route("car", [[2, 1.8], [93, 1.8]])
	layout.pieces.remove_at(1)
	layout.rebuild_ports()
	network.build(layout)
	_route("car", [[2, 1.8], [93, 1.8]], false)
	_route("walk", [[2, 5.4], [93, 5.4]], false)


func _bridges() -> void:
	var layout := _one("canal_bridge")
	_join(layout, "canal_32", 0, 1)
	network.build(layout)
	_route("car", [[14.2, -55], [14.2, 55]])
	_route("walk", [[2, 9.4], [60, 9.4]])
	_route("walk", [[2, 9.4], [2, -9.4]], false)
	_route("walk", [[2, 0, 9.4], [10.6, 3.76, 0]], false)
	layout = _one("viaduct_yard")
	_route("car", [[0, 8, 1.8], [64, 0, 5.15]], false)
	_route("car", [[0, 8, 1.8], [64, 8, 1.8]])
	_route("car", [[0, 0, 5.15], [64, 0, 5.15]])
	layout = _one("northspan_crossing")
	_join(layout, "northspan_approach", 0, 0, 1)
	_join(layout, "northspan_approach", 0, 1, 1)
	network.build(layout)
	var bridge := _route("car", [[-100, 8.8], [100, -12]])
	_expect(bridge.length > 190 and bridge.points[bridge.points.size() / 2].y > 12, "Northspan crest")
	_route("walk", [[-100, 17], [100, -4]])
	layout = _one("street_tunnel_portal")
	_join(layout, "street_tunnel_straight_32", 0, 1)
	network.build(layout)
	_route("car", [[1, 0, 1.8], [148, -8, 1.8]])
	_expect(network.snap("car", Vector3(147, 0, 1.8)).is_empty(), "No snap into a tunnel")
	layout = _one("quay_32")
	_join(layout, "marina_32", 0, 1)
	network.build(layout)
	_route("walk", [[0, 0], [35, 25]])


func _transit() -> void:
	var layout := _one("street_bus_bay")
	_join(layout, "street_retail_64", 0, 1)
	network.build(layout)
	_expect(network.stations("bus").size() == 3, "Boarding areas")
	var bus := _route("bus", [[0, 1.8], [117, 1.8]])
	_expect(bus.stops.size() == 4, "Both eastbound stops and user terminals")
	var car := _route("car", [[0, 1.8], [117, 1.8]])
	_expect(car.length < bus.length and car.stops.is_empty(), "Through lane bypasses bus bay")
	layout = _one("avenue_monorail_entry")
	_join(layout, "avenue_monorail_straight_32", 0, 1)
	_join(layout, "avenue_monorail_exit", 1, 1)
	network.build(layout)
	var train := _route("rail", [[12, 11.5, 13.2], [84, 11.5, 13.2]])
	_expect(is_equal_approx(train.length, 72.0), "Beam ends")
	_route("rail", [[12, 11.5, 13.2], [84, 11.5, 8.3]], false)
	_route("rail", [[84, 8.3], [12, 8.3]])


func _starter() -> void:
	var layout := Layout.new()
	var objects: Array[Dictionary] = []
	Starter.build(layout, objects)
	network.build(layout, objects)
	_expect(network.stations("bus").size() == 1, "Stop sign supplied by the city plan")
	_route("walk", [[-45, 9.7], [40, 65]])
	_route("car", [[-50, 1.8], [-15, 1.8], [70, 1.8]])
	var row := {"mode": "walk", "loop": true, "points": [[32, 9.7], [40, 33]], "count": 3}
	var result := network.resolve(row)
	_expect(result.ok and result.loop and result.points[0] == result.points[-1], "Closed course")
	for mode: String in ["car", "bus", "walk"]:
		var generated := network.auto_routes(mode, 12, 1337)
		_expect(generated.size() == 12, "Population seeds " + mode)
		for route in generated:
			_expect(route.length > 24, "Through routes on Marea " + mode)


func _benchmark() -> void:
	var doc: Variant = load("res://tools/city_editor/document.gd").new()
	if doc.load_json("res://tools/city_editor/examples/northspan.json") != OK:
		push_error("Cannot load Northspan")
		quit(1)
		return
	var rows: Array[Dictionary] = []
	for i in 128:
		var a := -190 + (i * 13) % 120
		var b := 106 + (i * 19) % 126
		var anchors := [[a, 0, 33.8], [b, 0, 33.8]] if i % 2 == 0 else [[b, 0, 30.2], [a, 0, 30.2]]
		rows.append({"mode": "car", "points": anchors})
	var start := Time.get_ticks_usec()
	var builds: Array[int] = []
	var queries: Array[int] = []
	var warmup := 0
	var metres := 0.0
	var nodes := {}
	# Preload the plan once. Rebuild all four graphs on a fresh instance,
	# then issue 128 full resolve() calls against that instance.
	for iteration in 11:
		network = Network.new()
		var before := Time.get_ticks_usec()
		network.build(doc.layout, doc.objects)
		for mode: String in Network.MODES:
			network.lines(mode)
		if iteration >= 2:
			builds.append(Time.get_ticks_usec() - before)
		for mode: String in Network.MODES:
			nodes[mode] = network._graphs[mode]._star.get_point_count()
		for row in rows:
			before = Time.get_ticks_usec()
			var result := network.resolve(row)
			var elapsed := Time.get_ticks_usec() - before
			if not result.ok:
				push_error("%s  %s" % [row, result.error])
				quit(1)
				return
			if iteration >= 2:
				queries.append(elapsed)
				metres += result.length
		if iteration == 1:
			warmup = Time.get_ticks_usec() - start
	builds.sort()
	queries.sort()
	print("ROUTE_BENCH ", JSON.stringify({"engine": Engine.get_version_info().string,
			"cpu": OS.get_processor_name(), "display": DisplayServer.get_name(),
			"viewport": str(root.get_visible_rect().size), "render": RenderingServer.get_current_rendering_method(),
			"sections": doc.layout.pieces.size(), "nodes": nodes, "warmup_us": warmup, "warmup_iterations": 2,
			"builds": builds.size(), "build_median_us": builds[builds.size() / 2],
			"queries": queries.size(), "avg_metres": metres / queries.size(),
			"resolve_median_us": queries[queries.size() / 2], "resolve_p95_us": queries[ceili(queries.size() * .95) - 1]}))
	quit(0)
