extends SceneTree

## Full island integration test. Run separately because it instantiates all
## 939 sections and tests stairs, crosswalks, courtyards and both landings.
const Session := preload("res://scripts/game/session.gd")
const FootstepSurface := preload("res://scripts/game/player/footsteps.gd")
const Doc := preload("res://tools/city_editor/document.gd")
const PLAN := "res://locations/luma_bay/island.json"
const STEP := 1.0 / 60.0
const SIDEWALK := 0.135
var game: Session
var errors: Array[String] = []
var samples := 0
var paths := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var doc := Doc.new()
	if doc.load_json(PLAN) != OK:
		push_error(doc.load_problem)
		quit(1)
		return
	game = Session.new()
	root.add_child(game)
	if game.start(doc, false) != OK:
		push_error("Cannot enter Centro")
		game.free()
		quit(1)
		return
	for tick in 8:
		await physics_frame
	var player := game.player
	var start := Doc.Layout.point(doc.presentation.pedestrian_start.at)
	var district := game.district
	var motion := district.motion
	print("CENTRO_START ", player.position, " plants ", district.plan._planting_node.count)
	_check(player.is_on_floor() and player.position.distance_to(start) < .15, "Walk from Suncrest Square")
	var trains := motion.actors.filter(func(actor) -> bool: return actor.mode == "rail")
	_check(trains.size() == 2, "Two scheduled trains")
	var actors := {}
	for actor in motion.actors:
		actors[actor.mode] = actors.get(actor.mode, 0) + 1
	_check(actors.get("car", 0) >= 1 and actors.get("bus", 0) >= 1 and actors.get("walk", 0) >= 1,
			"Resolve the traffic circuits and station walks")
	# Probe the static scene between ticks. Traffic obeys its own signal test.
	_check(not district.ground.has_node("CentroSkyline"), "Empty lots should remain clear")
	for mode in ["car", "bus", "walk"]:
		var expected := 0
		for route in doc.routes:
			if route.mode == mode:
				expected += int(route.get("count", 1))
		_check(actors.get(mode, 0) == expected, "All scheduled participants on %s routes" % mode)
	_island()
	_shore(district.plan)
	_street_counters(district.plan)
	_bike_racks(district.plan)
	_workplaces(district.plan)
	_expansion(district.plan)
	_caleta(district.plan)
	_occidente()
	_neighborhoods(district.plan)
	_station(district.plan.node_for("road", 888), district.plan.node_for("road", 64))
	_return_trip("Pool", [_at(185, -107), _at(185, -119.7), _at(242, -119.7),
			_at(242, -138), _at(185, -138), _at(185, -107)])
	_return_trip("Shops", [_at(140, -6.1), _at(174, -5.95), _at(206, -6.4),
			_at(236, -6.2), _at(265, -6.4), _at(303, -6.8)])
	_return_trip("Bayglass bouquets", [_at(81.0, -5.2), _at(83.4, -7.05), _at(86.42, -7.14), _at(86.42, -8.13)])
	_return_trip("Paper Nautilus cart", [_at(103, -6.05), _at(105.4, -7.1), _at(107.3, -9.48), _at(108, -12)])
	_return_trip("Reading gallery", [_at(193, -7.0), _at(190, -8.35), _at(188.55, -11.42)])
	_return_trip("Coffee counter", [_at(238, -6.17), _at(244.5, -7.11), _at(246.4, -7.1), _at(248.2, -9.5), _at(248.2, -16.3)])
	print("ISLAND_WALKS ", paths, " pedestrian paths ", doc.presentation.walkers.size())
	_scan(doc.presentation.walkers)
	_check(game.select_vehicle("juniper") and game.player.vehicle != null
			and game.player.vehicle.global_position.distance_to(start) < 80, "Drive from the avenue near the bank")
	_station_preview(trains, doc.presentation.camera.station)
	print("CENTRO_CHECK ", JSON.stringify({"actors": actors, "walks": paths, "samples": samples, "errors": errors}))
	game.free()
	quit(0 if errors.is_empty() else 1)


func _island() -> void:
	var trips: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://locations/luma_bay/checks/island_walks.json"))
	if not trips is Array or trips.is_empty():
		_check(false, "Missing island walks")
		return
	var sectors := {}
	var departures := paths
	var names := {}
	for trip: Dictionary in trips:
		_check(not names.has(trip.name), "Repeated island walk " + trip.name)
		names[trip.name] = true
		var points := PackedVector3Array()
		for p: Array in trip.points:
			points.append(Doc.Layout.point(p) if p.size() == 3 else _at(p[0], p[1]))
		if not sectors.has(trip.sector):
			print("ISLAND_SECTOR ", trip.sector, " routes ", paths)
			sectors[trip.sector] = true
		_return_trip(trip.name, points)
	_check(paths - departures == trips.size() * 2, "All island walks pass in both directions")
	for name: String in ["hill", "north", "brisa", "airport", "port", "sol", "garza", "core", "seams"]:
		_check(sectors.has(name), name + " needs walking coverage")


## Test the actual pose of each asset. The pole and side table leave one
## passable lane under each parasol. Walk both sides of each fruit stand
## and all the way around the ice cream, baggage and cargo carts.
func _shore(plan: Doc) -> void:
	var aisles := {
		"brisa_loungers": [[[.487, -1.87], [.487, 1.87]]],
		"costa_board_rack": [[[-1.95, -1.52], [1.95, -1.52]]],
		"huerta_fruit_stall": [[[-1.6, -1.92], [1.6, -1.92]],
				[[0, 2.26], [0, .73], [1, .73]]],
		"sol_gelato": [_circuit(1.83, 1.32)],
		"juniper_baggage": [_circuit(2.10, 1.28)],
		"marlin_forklift": [_circuit(1.17, 2.37)],
	}
	var counts := {}
	var departures := paths
	for item: Dictionary in plan.objects:
		if not aisles.has(item.id):
			continue
		counts[item.id] = counts.get(item.id, 0) + 1
		var pose: Transform3D = item.pose
		for aisle: Array in aisles[item.id]:
			var points := PackedVector3Array()
			for p: Array in aisle:
				points.append(pose * Vector3(p[0], 0, p[1]))
			if item.id == "brisa_loungers":
				var foot := points[0].lerp(points[-1], .5)
				_check(FootstepSurface.surface(game.player, foot) == "path", "Sand under the canopy at %s" % foot)
			_return_trip("%s at %s" % [item.id, pose.origin], points)
	for id: String in aisles:
		_check(counts.has(id), "Missing " + id)
	print("ISLAND_SHORE ", paths - departures, " paths ", counts)


func _circuit(x: float, z: float) -> Array:
	return [[-x, -z], [x, -z], [x, z], [-x, z], [-x, -z]]


## Include the full crowd here. The placement check for a clerk also
## excludes all scheduled paths, even when nobody is currently walking by.
func _street_counters(plan: Doc) -> void:
	var hosts := game.district.get_node_or_null("ShopHosts")
	_check(hosts != null, "Street vendors")
	if not hosts:
		return
	var expected := {"huerta_fruit_stall": 0, "sol_gelato": 0}
	for item: Dictionary in plan.objects:
		if expected.has(item.id):
			expected[item.id] += 1
	var found := {}
	for cell: Array in hosts.counters.cells.values():
		for station in cell:
			var id: String = station.shop.model
			if expected.has(id):
				found[id] = found.get(id, 0) + 1
				_check(hosts.counters._standing_room(station), "%s vendor at %s" % [id, station.feet])
	_check(found == expected, "A vendor registered at every street counter")
	print("ISLAND_STALLS ", found)


## The two bicycles are parked at 25 degrees. The centre slot has to be
## reachable from the pavement without clipping either handlebar.
func _bike_racks(plan: Doc) -> void:
	var space := game.player.get_world_3d().direct_space_state
	var query := _walking_body()
	var count := 0
	var start_samples := samples
	var end := Vector3(.268, 0, -.125)
	var start := end - Vector3(.423, 0, .906) * 1.55
	for item: Dictionary in plan.objects:
		if item.id != "paseo_bicycles":
			continue
		count += 1
		var pose: Transform3D = item.pose
		for i in 12:
			var point := pose * start.lerp(end, float(i) / 11)
			if not _walkable(space, query, point):
				_check(false, "Paseo centre bay near %s" % point)
				break
		_return_trip("Bike entry at %s" % pose.origin, PackedVector3Array([pose * start, pose * end]))
	_check(count > 0, "Paseo bike parking")
	print("BIKE_ENTRIES ", count, " samples ", samples - start_samples)


## Reuse the model's actual scale. The exchange has a covered cross
## passage, the dispatch windows have an outside counter, and only the
## tool supplier lets customers walk into the ground-floor shop.
func _workplaces(plan: Doc) -> void:
	var walks := {
		"rivet_toolroom": [
			[[0, 0, -10.65], [0, 0, -6.45], [0, 0, -5.07], [0, .04, -3.84], [0, .04, -.18], [0, .04, .88]],
			[[-3.35, .04, 2.77], [-3.35, .04, .88], [3.35, .04, .88], [3.35, .04, 2.77]]],
		"cobre_design_house": [[[0, 0, -12.50], [0, 0, -7.65], [0, .008, -6.48], [0, .056, -5.85], [0, .056, -5.02]]],
		"taller_training_hall": [[[0, 0, -12.40], [0, 0, -8.13], [0, .026, -6.12], [0, .033, -5.65]]],
		"cabrillo_workhall": [[[0, 0, -13.42], [0, 0, -9.60], [0, 0, -8.311], [0, .115, -6.895], [0, .115, -6.56]]],
		"marlin_dispatch": [
			[[0, 0, -11.40], [0, 0, -7.60], [0, .016, -6.222], [0, .04, -6.036], [0, .04, -5.02]],
			[[-7.16, .04, -5.826], [7.16, .04, -5.826]]],
		"alianza_exchange": [
			[[0, 0, -13.42], [0, 0, -9.60], [0, 0, -8.439], [0, .026, -8.19], [0, .026, -6.06]],
			[[-13.90, .026, -6.35], [13.90, .026, -6.35]]],
	}
	var counts := {}
	var departures := paths
	for item: Dictionary in plan.objects:
		if not walks.has(item.id):
			continue
		counts[item.id] = counts.get(item.id, 0) + 1
		var pose := Doc._render_pose(item)
		for route: Array in walks[item.id]:
			var steps := PackedVector3Array()
			for local: Array in route:
				steps.append(pose * Doc.Layout.point(local))
			_return_trip("%s at %s" % [item.id, pose.origin], steps)
	for model: String in walks:
		_check(counts.has(model), "No workplace for " + model)
	print("ISLAND_WORKPLACES ", paths - departures, " paths ", counts)


func _station_preview(services: Array, station: String) -> void:
	var editor := preload("res://tools/city_editor/city_editor.gd")
	editor._preview_arrivals(services, station)
	for train in services:
		var path = train.path
		var stop: int = path.station_names.find(station)
		_check(stop >= 0, "Opening station belongs to the line")
		if stop < 0:
			continue
		var location: float = path.stations[stop]
		var distance := fposmod(location - train.along, path.length)
		_check(distance > 52.0 and distance < 96.0 and train.speed > 0.0, "Clear the canopy before arrival")
		for tick in 240:
			train.advance(.1, tick * 100, [])
			if train.dwell > 0.0:
				break
		_check(absf(train.along - location) < .01 and is_zero_approx(train.speed) and train.dwell > 0.0,
				"Stop at the real platform after the opening approach")


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, SIDEWALK, z)


func _station(station: Node3D, junction: Node3D) -> void:
	var paths_to_track: Array = Doc.Layout.Parts.PARTS.avenue_monorail_station.platform_paths
	for side in paths_to_track.size():
		for east: bool in [true, false]:
			var path := _descent(station, side, east)
			if east:
				# Use the eastern zebra crossing, away from the pier line.
				for p in [station.to_global(Vector3(95.6, .15, 9.72)),
						junction.to_global(Vector3(-24, .15, 9.72)),
						junction.to_global(Vector3(-14.715, .15, 9.72)),
						junction.to_global(Vector3(-14.715, .15, -9.72)), _at(305, -105),
						_at(242, -105), _at(242, -148), _at(217, -148), _at(214, -154.65),
						Vector3(214, .475, -158.7)]:
					path.append(p)
			else:
				path.resize(path.size() - 1)
				for p in [_at(205.25, -69.8), _at(205.1, -58), _at(205.5, -37),
						_at(204, -23), _at(204, -6), _at(193, -6), _at(193, -8)]:
					path.append(p)
			_return_trip("Platform %d %s" % [side + 1, "east" if east else "west"], path)


func _descent(station: Node3D, side: int, east: bool) -> PackedVector3Array:
	var path := PackedVector3Array()
	var exits: Array = Doc.Layout.Parts.PARTS.avenue_monorail_station.platform_paths
	for xyz in exits[side]:
		var p := Doc.Layout.point(xyz)
		if east:
			p.x = 96.0 - p.x
		path.append(station.to_global(p))
	path.reverse()
	return path


func _expansion(plan: Doc) -> void:
	var yard := plan.objects.filter(func(o: Dictionary) -> bool: return o.id == "pelago_boatyard")
	_check(yard.size() == 1 and yard[0].pose.origin.distance_to(Vector3(928, 0, 1633)) < 15,
			"Pelago lift belongs at the head of the Puerto Luma basin")
	var routes: Variant = JSON.parse_string(FileAccess.get_file_as_string(
			"res://locations/luma_bay/checks/expansion.json"))
	if not routes is Array or routes.is_empty():
		_check(false, "Missing Marea, Rivet and Puerto Luma walks")
		return
	for route: Dictionary in routes:
		var walk := PackedVector3Array()
		for p in route.points:
			walk.append(_at(p[0], p[1]))
		if not route.has("station"):
			_return_trip(route.name, walk)
			continue
		var station := plan.node_for("road", int(route.station))
		for side in Doc.Layout.Parts.PARTS.avenue_monorail_station.platform_paths.size():
			var steps := _descent(station, side, route.east)
			if route.get("landing", false):
				# Continue straight off the stair landing into the plaza.
				steps.resize(steps.size() - 1)
			steps.append_array(walk)
			_return_trip("Platform %d to %s" % [side + 1, route.name], steps)
	print("EXPANSION_WALKS ", paths)


func _caleta(plan: Doc) -> void:
	var station := plan.node_for("road", 890)
	for side in Doc.Layout.Parts.PARTS.avenue_monorail_station.platform_paths.size():
		for east: bool in [true, false]:
			var steps := _descent(station, side, east)
			var junction := plan.node_for("road", 95 if east else 276)
			# Pass the pier and the lamp on the inside of the sidewalk,
			# then cross at the zebra. The western junction faces west.
			var across := steps.duplicate()
			var sign_z := 1.0 if east else -1.0
			for dx in [.4, -5.0, -12.0]:
				across.append(station.to_global(Vector3(96.0 - dx if east else dx, .15,
						9.72 if dx > 0 else 8.65)))
			for p in [Vector3(-24, .15, 9.72), Vector3(-21, .15, 8.6), Vector3(-16, .15, 8.6),
					Vector3(-11.185, .15, 9.72), Vector3(-11.185, .15, -9.72)]:
				across.append(junction.to_global(Vector3(p.x, p.y, p.z * sign_z)))
			if east:
				across.append_array(PackedVector3Array([_at(563.95, 171.61), _at(573.94, 171.08),
						_at(572.92, 133.28), _at(562.55, 133.83), _at(562.06, 124.64)]))
			else:
				across.append_array(PackedVector3Array([_at(407.17, 179.99), _at(485.06, 175.825),
						_at(482.52, 128.19)]))
			_return_trip("Caleta %d to %s" % [side + 1, "Pelagia" if east else "Embarcadero"], across)
			# Continue off the stair landing into the pedestrian precinct.
			steps.resize(steps.size() - 1)
			if east:
				steps.append_array(PackedVector3Array([_at(503.35, 210.77), _at(504.88, 239.43),
						_at(514.79, 246.92), _at(516.93, 286.86), _at(518.63, 318.81)]))
			else:
				steps.append_array(PackedVector3Array([_at(470.4, 212.54), _at(472.34, 248.98)]))
			_return_trip("Caleta %d %s" % [side + 1, "shops" if east else "baths"], steps)
	_return_trip("Observatory", [_at(-2.338, 327.916), _at(17.102, 327.78),
			_at(28.437, 327.593), _at(28.665, 338.591), _at(50.66, 338.134), _at(60.658, 337.926)])
	_return_trip("Cafe court", [_at(181.13, 263.21), _at(209.14, 263.13), _at(236.12, 262.27),
			_at(266.13, 262.34), _at(273.24, 262.6)])
	_return_trip("Bus to Pelican Quay", [_at(-103, 486), _at(-115, 490), _at(-125, 501),
			_at(-129, 521), _at(-129, 544), _at(-128, 550)])
	_return_trip("Bay promenade", [_at(-92, 523), _at(-94, 552), _at(-88, 565),
			_at(-50, 571), _at(-28, 571), _at(-26, 585), _at(-8, 585)])
	_landings(plan)


func _landings(plan: Doc) -> void:
	_return_trip("Pelican landing", [Vector3(-115.86, .355, 581.54), _at(-116.54, 586.29),
			_at(-118.4, 599.36), _at(-122.77, 630.05)])
	_return_trip("Sailing pier", [_at(-240.72, 567.4), _at(-240.94, 572.2),
			_at(-241.54, 585.39), _at(-242.96, 616.35)])
	# Check actual boarding points, not just the gap between the rows of seats.
	var slips := {
		"pelican_quay_pier": {"brisa_runabout": Vector2(3.1, -4.35),
				"isla_twin": Vector2(-3.1, 9), "lucerna_flybridge": Vector2(3, 18)},
		"pelican_yard_pier": {"kelp_sound": Vector2(-3.1, -3.4),
				"serein_sloop": Vector2(3.1, 11), "palisade_rib": Vector2(-3.1, 14)}}
	for id in slips:
		var index := plan.objects.find_custom(func(o: Dictionary) -> bool: return o.id == id)
		_check(index >= 0, "Missing pier " + id)
		if index < 0:
			continue
		var pier := plan.node_for("object", index)
		_check(FootstepSurface.surface(game.player, pier.global_position) == "wood",
				"Wooden footsteps on " + id)
		for vessel in slips[id]:
			var spot: Vector2 = slips[id][vessel]
			var feet := pier.to_global(Vector3(spot.x, 0, spot.y))
			_return_trip(vessel, [pier.to_global(Vector3(0, 0, spot.y)), feet])
			_check(game.district.transfer_at(feet) == vessel, "Board " + vessel)


func _occidente() -> void:
	_return_trip("Bluefin gallery", [_at(-375, -98.8), _at(-375, -131), _at(-375, -152.5),
			_at(-375, -173.2)])
	_return_trip("Market to Coastlight", [_at(-375, -130), _at(-375, -101.25),
			_at(-363.46, -100.45), _at(-363.46, -96.854), _at(-363.99, -76.861), _at(-366.2, -76.5),
			_at(-366.4, -70.7), _at(-367.1976, -48.0436), _at(-368.4573, -12.0657),
			_at(-368.1427, -1.0479), _at(-365.3824, 5.8529), _at(-359.4176, 6.9623),
			_at(-359.5926, 11.9592), _at(-320.0168, 13.3449)])
	_return_trip("Paseo del Disco", [_at(-264.9681, 15.7727), _at(-291.6517, 14.8384),
			_at(-319.6276, 13.6588), _at(-320.777, 23.6246), _at(-321.1759, 35.0177)])
	_return_trip("Paseo to the gardens", [_at(-338.8728, 191.7944), _at(-372.852, 190.6046),
			_at(-373.546, 195.931), _at(-374.075, 215.924), _at(-370.1, 216.04), _at(-370.1102, 221.7469),
			_at(-369.7266, 248.0703), _at(-371.125, 265.0469), _at(-371.3125, 273.0469),
			_at(-342.8125, 273.7148), _at(-343.3984, 298.7148)])
	_return_trip("Arbol school", [_at(-425.7414, 341.3094), _at(-426.2652, 363.6594)])
	_return_trip("Solano courtyard", [_at(-272.075, 401.8422), _at(-296.8008, 402.3633),
			_at(-310.8477, 404.0352), _at(-344.3125, 401.75), _at(-373.3359, 402.0703),
			_at(-401.3359, 401.4141), _at(-403.7422, 397.3555), _at(-403.5313, 388.3555),
			_at(-400.0313, 388.4375)])


func _neighborhoods(plan: Doc) -> void:
	# XZ polylines start at the outer sidewalk, or at a Rivet stair landing.
	# In the latter case test the complete trip from both platforms.
	var routes: Variant = JSON.parse_string(FileAccess.get_file_as_string(
			"res://locations/luma_bay/checks/neighborhoods.json"))
	if not routes is Array or routes.is_empty():
		_check(false, "Missing neighborhood walks")
		return
	var rivet := plan.node_for("road", 892)
	for route: Dictionary in routes:
		var walk := PackedVector3Array()
		for p in route.points:
			walk.append(_at(p[0], p[1]))
		if not route.has("rivet_exit"):
			_return_trip(route.name, walk)
			continue
		for side in Doc.Layout.Parts.PARTS.avenue_monorail_station.platform_paths.size():
			var path := _descent(rivet, side, route.rivet_exit == "east")
			if route.rivet_exit == "north":
				# Follow the curb around the post and use the west zebra.
				for xz in [[.4, 9.72], [-5, 8.65], [-14, 8.65], [-19.25, 9.72], [-22, 8.6],
						[-27, 8.6], [-32.065, 9.72], [-32.065, -9.72]]:
					path.append(rivet.to_global(Vector3(xz[0], .15, xz[1])))
			else:
				path.resize(path.size() - 1)
			path.append_array(walk)
			_return_trip("Rivet %d to %s" % [side + 1, route.name], path)
	var link_index := plan.objects.find_custom(func(o: Dictionary) -> bool: return o.id == "aster_skywalk")
	_check(link_index >= 0, "Aster Link connects the two sides of Pasarela")
	if link_index < 0:
		return
	var link := plan.node_for("object", link_index)
	var bridge := PackedVector3Array()
	for local in [Vector3(-29, 0, 0), Vector3(-19.45, .06, 0), Vector3(-19.45, 3.29, 8.93),
			Vector3(-21.47, 3.29, 8.93), Vector3(-21.47, 6.52, 0), Vector3(21.47, 6.52, 0),
			Vector3(21.47, 3.29, -8.93), Vector3(19.45, 3.29, -8.93), Vector3(19.45, .06, 0),
			Vector3(29, 0, 0)]:
		bridge.append(link.to_global(local))
	_return_trip("Aster Link", bridge)


func _return_trip(label: String, points: PackedVector3Array) -> void:
	_walk(label, points)
	points.reverse()
	_walk(label + " return", points)


func _walk(label: String, points: PackedVector3Array) -> void:
	var player := game.player
	player.spawn_at(points[0] + Vector3.UP * .025, points[1] + Vector3.UP * 1.65)
	for i in range(1, points.size()):
		var target := points[i]
		var budget := ceili((target.distance_to(player.position) + 1.0) / STEP)
		for tick in budget:
			var direction := (target - player.position).slide(Vector3.UP)
			if direction.length() < .042:
				break
			player._move(direction.normalized(), false, STEP)
		if not player.is_on_floor() or player.position.distance_to(target) > .155:
			_check(false, "%s blocked at %s toward %s" % [label, player.position, target])
			return
	paths += 1


func _walking_body() -> PhysicsShapeQueryParameters3D:
	var capsule := CapsuleShape3D.new()
	capsule.radius = .36
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 3
	query.exclude = [game.player.get_rid()]
	return query


func _walkable(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, p: Vector3) -> bool:
	query.transform.origin = p + Vector3.UP * .941
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			p + Vector3.UP * .43, p + Vector3.DOWN * 1.1, 1, query.exclude))
	samples += 1
	return not floor_hit.is_empty() and absf(floor_hit.position.y - p.y) <= .045 \
			and space.intersect_shape(query, 1).is_empty()


func _scan(rows: Array) -> void:
	var space := game.player.get_world_3d().direct_space_state
	var query := _walking_body()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var blocked := false
		for j in row.points.size() - 1:
			var a := Doc.Layout.point(row.points[j])
			var b := Doc.Layout.point(row.points[j + 1])
			var right := a.direction_to(b).cross(Vector3.UP)
			var steps := ceili(a.distance_to(b) / .28)
			for k in steps + 1:
				for offset in [0.0, row.lane, -row.lane]:
					var p: Vector3 = a.lerp(b, float(k) / steps) + right * offset
					if not blocked and not _walkable(space, query, p):
						blocked = true
						_check(false, "Pedestrian corridor %d at %s" % [i, p])
