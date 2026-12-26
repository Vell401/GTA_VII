extends "res://tools/game/interactions/commerce/play_case.gd"

const Routes := preload("res://scripts/game/interactions/commerce/work/flower_routes.gd")
const Shifts := Routes.Shifts


func _initialize() -> void:
	_run.call_deferred(_campaign, _plans, "CARGO_ROUTES_CHECK", "cargo-routes")


func _survey() -> Routes:
	return Routes.new(game, commerce._work._routes, game.interactions.targets("Магазин"))


func _campaign() -> void:
	var routes := _survey()
	var state := Shifts.fresh()
	var first := routes.offer(state)
	if not _check(not first.is_empty(), "A real route from the local florist"):
		return
	print("BAYGLASS_PRIMARY ", first)
	_check(first.reward >= 24 and first.reward <= 40 and first.tip == 5,
			"Up-front quote includes the optional bonus")
	_check(first.stops[0].begins_with("bayglass_florist"), "Issuing shop")
	var source := routes._routes.resolve(first.stops[0])
	var pickup := Shifts.point(first.stops[1])
	_check(source.approach.distance_to(pickup) <= 17, "Near the florist")
	_check(routes._kerbs.graph.snap(pickup, 2, false).get("distance", INF) < 1.0, "Start on a lane")
	var nearby := 0
	for vehicle in game.district.parked:
		if vehicle is Session.Fleet.Car and vehicle.global_position.distance_to(pickup) <= Shifts.LOAD_RADIUS:
			print("BAYGLASS_CAR ", vehicle.get_meta(&"title"), " ", vehicle.global_position)
			nearby += 1
	_check(nearby > 0, "An existing vehicle can already take the first order")
	for cycle in 5:
		var offer := routes.offer(state)
		if not _check(not offer.is_empty(), "Repeat order"):
			return
		var stop := Shifts.point(offer.stops[2])
		var recipient := routes._routes.resolve(offer.stops[3])
		var path := routes._kerbs.graph.resolve({"mode": "car", "points": [
				[pickup.x, pickup.y, pickup.z], [stop.x, stop.y, stop.z]]})
		print("BAYGLASS_DROP ", recipient.title, " bay=", stop, " door=", recipient.approach, " metres=", path.length)
		_check(path.ok and stop.distance_to(recipient.approach) < 18 and path.length >= 60,
				"Connected from the actual garage frontage to the recipient")
		if cycle > 0:
			_check(offer.stops[3] != state.last[Shifts.FLOWERS][3], "Rotate recipients")
		state.last[Shifts.FLOWERS] = offer.stops
		state.completed[Shifts.FLOWERS] = cycle + 1
		state.number += 1
	_check(routes._plans.size() <= Routes.MAX_SOURCES, "Bounded location search")


func _plans() -> void:
	_cold()
	var starter := Session.Document.new()
	starter.new_starter()
	if not _start(starter):
		return
	_check(not _survey().offer(Shifts.fresh()).is_empty(), "Starter plan supports a rehearsal")
	game.free()
	for broken in ["", "gap", "floor", "missing"]:
		var plan := Session.Document.new()
		var base := Transform3D(Basis(Vector3.UP, .87), Vector3(-165, 0, 237))
		for i in 4:
			if i != 2 or broken != "gap":
				plan.layout.add_piece("avenue_straight_32", base.translated_local(Vector3.RIGHT * i * 32))
		plan.objects.append({"id": "bayglass_florist", "pose": base * Transform3D(Basis(Vector3.UP, PI),
				Vector3(110, .14, -16.1))})
		if broken != "missing":
			plan.objects.append({"id": "sunset_laundrette", "pose": base * Transform3D(Basis(Vector3.UP, PI),
					Vector3(14, 8.14 if broken == "floor" else .14, -17.5))})
		plan.objects.append({"id": "juniper", "pose": base * Transform3D(Basis(Vector3.UP, PI * .5),
				Vector3(109, .01, -5.8))})
		if not _start(plan, false):
			return
		var proposal := _survey().offer(Shifts.fresh())
		_check(proposal.is_empty() == (broken != ""), "Rotated roads and shop availability " + broken)
		game.free()


func _cold() -> void:
	var layout := Routes.Kerbs.Network.Layout.new()
	for i in 130:
		var x := 32 * i + (1000 if i > 5 else 0)
		layout.pieces.append({"id": "avenue_straight_32", "pose": Transform3D(Basis.IDENTITY, Vector3.RIGHT * x)})
	layout.rebuild_ports()
	var graph := Routes.Kerbs._local_graph(layout, Vector3.ZERO)
	var a := graph.snap(Vector3(18, 0, 5), 3, false)
	var b := graph.snap(Vector3(154, 0, 5), 3, false)
	_check(not a.is_empty() and not b.is_empty() and graph.resolve({"mode": "car", "points": [a.at, b.at]}).ok,
			"Local graph preserves real nearby connections on a cold large plan")
	_check(graph.snap(Vector3(1500, 0, 5), 3, false).is_empty(), "Do not build the remote district for a local order")
