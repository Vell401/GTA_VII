extends SceneTree

const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Shifts := Addresses.Shifts
const Frontages := preload("res://scripts/game/interactions/commerce/frontages.gd")
const Street := preload("res://scripts/game/interactions/street_objects.gd")
const Marea := preload("res://scripts/game/session/marea.gd")
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)
	return ok


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var plan := Marea.Document.new()
	Marea.build(plan)
	_check(plan.bind_stage(stage) == OK, "Bind Marea")
	await physics_frame
	var shops: Array[Dictionary] = []
	var home: Vector3
	for row in plan.objects:
		if row.id == "mesa_suntrail":
			home = row.pose.origin
	for item in Street.for_plan(plan, Frontages.DOORS.keys()):
		shops.append(Frontages.shop(item))
	var routes := Addresses.new(shops)
	_repeats(routes, home)
	_frames(routes, shops)
	_sparse(shops, home)
	stage.free()
	await _decks()
	print("WORK_PLACES_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _repeats(routes: Addresses, home: Vector3) -> void:
	var state := Shifts.fresh()
	for round_index in 6:
		var offers := routes.offers(home, state)
		_check(offers.size() == 2, "Two independent locations from the initial parking area")
		for offer in offers:
			var source := routes.resolve(offer.stops[0])
			var middle := routes.resolve(offer.stops[1])
			var last := routes.resolve(offer.stops[2])
			if not _check(not source.is_empty() and not middle.is_empty() and not last.is_empty(),
					"All order addresses accessible"):
				continue
			var fresh := state.last.get(offer.work, []) as Array
			var index := 2 if offer.work == Shifts.BREAKFAST else 1
			_check(fresh.is_empty() or offer.stops[index] != fresh[index], "Rotate the repeat destination")
			if round_index == 0:
				_check(home.distance_to(source.approach) < (25 if offer.work == Shifts.BREAKFAST else 110),
						"Nearest local offer " + offer.work)
			print("WORK_ROUTE ", offer.work, " ", source.title, " / ", middle.title, " / ", last.title,
					" fee=", offer.reward)
			state.last[offer.work] = offer.stops
			state.completed[offer.work] = round_index + 1


func _frames(routes: Addresses, shops: Array[Dictionary]) -> void:
	var signs := {}
	for target in shops:
		if target.model not in Shifts.SIGNS:
			continue
		var site := routes.frame(routes.at_target(target.id))
		if site.is_empty():
			continue
		signs[target.model] = true
		_check(site.probes.size() == 5 and site.front.is_normalized() and site.approach.distance_to(site.point) < 6,
				"Frame and field of view at " + target.id)
		print("PRESS_SITE ", target.title, " ", site.approach, " aim=", site.aim)
	for id in Shifts.SIGNS:
		_check(signs.has(id), "Reachable photographic subject " + id)


func _sparse(shops: Array[Dictionary], home: Vector3) -> void:
	var starts: Array[Dictionary] = []
	for target in shops:
		if target.model in ["paper_nautilus", "citrus_market"]:
			starts.append(target)
	_check(Addresses.new([]).offers(home, Shifts.fresh()).is_empty(), "Empty plan")
	_check(Addresses.new(starts).offers(home, Shifts.fresh()).is_empty(), "No destination or pickup on this plan")
	var pickup: Array[Dictionary] = shops.filter(func(x): return x.model in ["citrus_market", "manta_diner"])
	_check(Addresses.new(pickup).offers(home, Shifts.fresh()).is_empty(), "No customer on this plan")


func _decks() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var shops: Array[Dictionary] = []
	for y in [0, 7, 14]:
		var node := Node3D.new()
		stage.add_child(node)
		node.position = Vector3(18, y, -13)
		var row := Frontages.shop({"id": "paper_nautilus", "key": "deck_%d" % y, "pose": node.global_transform,
				"owner": node})
		shops.append(row)
		if y == 14:
			continue # This branch has no pavement outside the door.
		var body := StaticBody3D.new()
		var slab := CollisionShape3D.new()
		slab.shape = BoxShape3D.new()
		slab.shape.size = Vector3(5, .2, 5)
		body.add_child(slab)
		body.position = row.approach - Vector3.UP * .1
		stage.add_child(body)
	await physics_frame
	var routes := Addresses.new(shops)
	var ground := routes.at_target(shops[0].id)
	var upper := routes.at_target(shops[1].id)
	_check(not ground.is_empty() and not upper.is_empty() and ground.address != upper.address
			and routes.resolve(upper.address).owner == shops[1].owner, "Stacked foyers have distinct addresses")
	_check(routes.at_target(shops[2].id).is_empty(), "No offers from a suspended doorway")
	_check(routes.resolve("paper_nautilus_1800_-1300").is_empty(), "Do not guess an ambiguous old address")
	_check(Addresses.new([shops[0]]).resolve("paper_nautilus_1800_-1300").owner == shops[0].owner,
			"Recognise a unique old ground-floor address")
	stage.free()
