extends "res://tools/game/interactions/rides/ride_case.gd"

## Pass -- --island to include the full island load.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if _start(null):
		await _marea()
		game.free()
	var starter := Session.Document.new()
	starter.new_starter()
	if _start(starter):
		var stops := game.interactions.targets("Остановка")
		_check(stops.size() == 2 and stops.all(func(t): return signs.stops.departures(t).is_empty()),
				"The editor block has one platform with two signs and no second destination")
		game.free()
	_open_trip()
	_district("res://tools/city_editor/examples/northspan.json", "Baylink · Марина — Автовокзал", 5)
	if "--island" in OS.get_cmdline_user_args():
		_district("res://locations/luma_bay/island.json", "Baylink · Меркадо — Оксиденте", 5)
	await _finish("BUS_STOPS_CHECK")


func _marea() -> void:
	var stops := game.interactions.targets("Остановка")
	_check(stops.size() == 3, "One extra physical post in the campaign")
	for target in stops:
		var school: bool = target.title == "Школа Árbol"
		var name := "Библиотека Tidelands" if school else "Школа Árbol"
		var departures := signs.stops.departures(target)
		_check(departures.size() == 2 and departures.all(func(leg):
				return leg.destination.title == name and leg.metres > 120 and leg.metres < 150),
				"Two live buses across the loop join from " + target.title)
		if not school:
			continue
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = game.player._capsule.shape
		room.collision_mask = 3
		var space := game.player.get_world_3d().direct_space_state
		room.transform.origin = target.owner.global_position + UP * .93
		_check(not space.intersect_shape(room, 1).is_empty(), "Solid school post")
		room.transform.origin = game.district.motion._plan.network.snap("walk", target.approach, 1).point + UP * .93
		_check(space.intersect_shape(room, 1).is_empty(), "Keep the walking line clear")
		game.player.spawn_at(target.approach + UP * .02, target.point)
		for view in 2:
			for tick in 9:
				await physics_frame
			_check(game.player.is_on_floor() and game.interactions.current.get("id") == target.id,
					"Read the school post at pedestrian height from camera %d" % view)
			game.player.toggle_view()


func _open_trip() -> void:
	var plan := _custom()
	var previous := hash([plan.objects, plan.routes, plan.presentation])
	if not _start(plan):
		return
	var stops := game.interactions.targets("Остановка")
	if _check(stops.size() == 4, "Four rotated sign posts"):
		var options := signs.stops.departures(stops[0])
		_check(options.size() == 1 and options[0].line == "Школьный маршрут"
				and options[0].destination.signs[0].id == stops[1].id
				and absf(options[0].metres - 24) < .02, "Match two stops along the moved one-way line")
		for index in [1, 2, 3]:
			_check(signs.stops.departures(stops[index]).is_empty(),
					"Exclude the terminus, overhead post and opposite pavement")
	_check(hash([plan.objects, plan.routes, plan.presentation]) == previous and not game.outing
			and not DirAccess.dir_exists_absolute(game.campaign_directory), "Leave the source and campaign alone")
	game.free()
	plan.routes.clear()
	if _start(plan):
		_check(game.interactions.targets("Остановка").all(func(t): return signs.stops.departures(t).is_empty()),
				"Timetables without a live line")
		game.free()


func _district(path: String, name: String, minimum: int) -> void:
	var plan := Session.Document.new()
	if not _check(plan.load_json(path) == OK, "Load " + path) or not _start(plan):
		return
	var served := 0
	for target in game.interactions.targets("Остановка"):
		for leg: Stops.Leg in signs.stops.departures(target):
			if leg.line != name:
				continue
			var path_length := leg.buses[0].path.next_station(leg.origin.along, 1)
			_check(absf(path_length - leg.metres) < .02 and not leg.destination.signs.is_empty(),
					"Only the immediately following signed call on " + name)
			served += 1
			break
	_check(served >= minimum, "Find served timetables on " + name)
	print("BUS_SERVICE ", name, " signs=", served)
	game.free()
