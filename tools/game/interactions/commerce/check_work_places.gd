extends SceneTree

const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Shifts := Addresses.Shifts
const Frontages := preload("res://scripts/game/interactions/commerce/frontages.gd")
const Street := preload("res://scripts/game/interactions/street_objects.gd")
const Marea := preload("res://scripts/game/session/marea.gd")
var checks := 0
var errors: Array[String] = []


class CountedAddresses extends Addresses:
	var searches := 0

	func _nearest(models: Array, from: Vector3) -> Array:
		if models == Shifts.CUSTOMERS:
			searches += 1
		return super._nearest(models, from)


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
	await _delivery_options()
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
	shops.reverse()
	var tied := Addresses.new(shops)._nearest(Shifts.PUBLISHERS, Vector3(18, 3.5, -13))
	_check(tied.size() == 3 and tied[0].address == ground.address and tied[1].address == upper.address,
			"Break equal-distance ties by address, independent of insertion order")
	stage.free()


func _delivery_options() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for y in [0, 7, 14, 21]:
		var floor_body := StaticBody3D.new()
		var slab := CollisionShape3D.new()
		slab.shape = BoxShape3D.new()
		slab.shape.size = Vector3(120, .2, 40)
		floor_body.add_child(slab)
		floor_body.position = Vector3(10, y - .1, 0)
		stage.add_child(floor_body)
	var shops: Array[Dictionary] = []
	for item in [["citrus_market", Vector3.ZERO], ["citrus_market", Vector3(-20, 0, 0)],
			["redwood_corner", Vector3(16, 0, 0)], ["redwood_corner", Vector3(40, 0, 0)],
			["redwood_corner", Vector3(16, 14, 0)], ["redwood_corner", Vector3(16, 21, 0)],
			["sienna_tailor", Vector3(16, 7, 2)]]:
		var node := Node3D.new()
		node.position = item[1]
		stage.add_child(node)
		shops.append(Frontages.shop({"id": item[0], "key": str(shops.size()), "pose": node.global_transform,
				"owner": node}))
	await physics_frame
	var routes := CountedAddresses.new(shops)
	var customer: Node3D = shops[-1].owner
	stage.remove_child(customer)
	_check(routes.offers(Vector3.ZERO, Shifts.fresh()).is_empty() and routes.searches == 1,
			"Do not repeat a failed customer search at every market")
	stage.add_child(customer)
	var far_bakery: Node3D = shops[3].owner
	stage.remove_child(far_bakery)
	routes.searches = 0
	_check(routes.offers(Vector3.ZERO, Shifts.fresh()).is_empty() and routes.searches == 1,
			"One customer search rules out the entire stack of bakeries")
	stage.add_child(far_bakery)
	var orders := routes.offers(Vector3.ZERO, Shifts.fresh())
	_check(orders.size() == 1 and orders[0].stops[1] == routes.at_target(shops[3].id).address,
			"Recheck the customer and use the farther bakery when the nearer one is directly below")
	var near_bakery: Node3D = shops[2].owner
	stage.remove_child(near_bakery)
	var state := Shifts.fresh()
	var direct := Addresses.new([shops[0], shops[3], shops[-1]])
	for i in 5:
		orders = routes.offers(Vector3.ZERO, state)
		_check(orders.size() == 1 and orders == direct.offers(Vector3.ZERO, state)
				and orders[0].number == i + 1 and orders[0].reward == Shifts.quote(Shifts.BREAKFAST, orders[0].stops),
				"Skipping an unavailable bakery preserves the offer and receipt number")
		if orders.is_empty():
			break
		state.number += 1
		state.completed[Shifts.BREAKFAST] = state.number
		state.last[Shifts.BREAKFAST] = orders[0].stops
	stage.add_child(near_bakery)
	stage.free()
