extends SceneTree

## Compare the indexed directory and both bounded dispatch lists with a
## full search. The road and real-door tests run in check_service.gd.
const Hub := preload("res://scripts/game/interactions/controller.gd")
const Places := preload("res://scripts/game/interactions/map/places.gd")
const Routes := preload("res://scripts/game/interactions/taxi/routes.gd")
var checks := 0
var errors: Array[String] = []
var city := Fixture.new()


class Fixture extends Node3D:
	var interactions := Hub.new()
	var district := {"parked": []}
	var outing = null

	func _init() -> void:
		interactions._focus = Hub.Focus.new(null)
		add_child(interactions.menu)
		add_child(interactions.prompt)


class Coach extends Node3D:
	func access_points() -> Array[Vector3]:
		return [Vector3(1.02, .25, -.87)]


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		errors.append(text)
		push_error(text)


func _add(name: String, at: Vector3, model := "paper_nautilus", facing := Vector3.RIGHT) -> Dictionary:
	var owner := Node3D.new()
	city.add_child(owner)
	owner.position = at
	var row := {"id": name, "kind": "Магазин" if model else "Остановка", "title": name,
			"model": model, "point": at + Vector3.UP, "approach": at, "front": facing, "owner": owner}
	city.interactions.add_target(null, row)
	return row


func _at(kind: Places.Kind, origin := Vector3.ZERO) -> String:
	for mark in Places.collect(city, origin, []):
		if mark.kind == kind:
			return mark.title
	return ""


func _run() -> void:
	root.add_child(city)
	var hub := city.interactions
	_check(Places.collect(city, Vector3.ZERO, []).is_empty(), "An empty copy has no stale directory")
	var ground := _add("lower", Vector3.ZERO)
	var upper := _add("upper", Vector3.UP * 8.)
	_add("fitting", Vector3(3, 0, 0), "sienna_tailor")
	var stop := _add("sign", Vector3(12, .14, -4), "")
	hub.add_target(null, {"id": "test", "kind": "Магазин", "point": Vector3.ZERO})
	var copy := hub.targets("Магазин")
	copy.clear()
	_check(hub.targets("Магазин").size() == 4 and hub.targets().size() == 5, "Give callers their own list")
	_check(_at(Places.Kind.SHOP, Vector3.UP * 4.) == "lower", "Equal distances keep registration order")
	_check(_at(Places.Kind.SHOP, Vector3.UP * 6.) == "upper", "Upstairs entrance stays distinct")
	_check(_at(Places.Kind.SERVICE) == "fitting", "Separate fitting service")
	city.remove_child(upper.owner)
	_check(_at(Places.Kind.SHOP, Vector3.UP * 8.) == "lower", "Ignore a detached shop")
	city.add_child(upper.owner)
	ground.owner.queue_free()
	_check(_at(Places.Kind.SHOP) == "upper", "Skip a queued owner before the next frame")
	_check(_at(Places.Kind.STOP) == "sign", "Keep the fixed bus stop separate from approaching vehicles")
	stop.owner.free()
	_check(_at(Places.Kind.STOP).is_empty(), "No marker for a removed stop")
	var coach := Coach.new()
	coach.set_meta(&"model_id", "mesa_suntrail")
	city.add_child(coach)
	city.district.parked.append(coach)
	for turn in [0., 1.4]:
		coach.transform = Transform3D(Basis(Vector3.UP, turn), Vector3(5, 1, turn * 20.))
		var rows := Places.collect(city, Vector3.ZERO, [])
		_check(rows.back().kind == Places.Kind.HOME and rows.back().at == coach.to_global(coach.access_points()[0]),
				"Sample the moving home door at map opening")
	coach.queue_free()
	await process_frame
	_check(_at(Places.Kind.HOME).is_empty(), "A stale parked reference is harmless")
	var shops := hub.static_targets("Магазин")
	for i in 30:
		_add("tie_%02d" % (29 - i), Vector3(0, 0, -143))
	_compare(shops, upper, Transform3D.IDENTITY, "")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42075
	for i in 160:
		var at := Vector3(rng.randi_range(-230, 230), 8 * (i % 2), rng.randi_range(-230, 230))
		var facing := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(-PI, PI))
		_add("shop_%03d" % i, at, "sunset_laundrette" if i % 4 == 0 else "manta_diner", facing)
	for i in 64:
		var at := Vector3(rng.randf_range(-340, 340), rng.randf_range(-1, 13), rng.randf_range(-340, 340))
		_compare(shops, upper, Transform3D(Basis(Vector3.UP, rng.randf_range(-PI, PI)), at), "tie_01")
	city.free()
	city = Fixture.new()
	root.add_child(city)
	_check(not city.interactions.static_targets("Магазин") and Places.collect(city, Vector3.ZERO, []).is_empty(),
			"A new plan does not inherit the previous directory")
	city.free()
	print("STATIC_TARGETS_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _compare(shops: Hub.Focus.StaticTargets, source: Dictionary, pose: Transform3D, previous: String) -> void:
	var starts := []
	var drops := []
	var regular: Array[Dictionary] = []
	var fitting: Array[Dictionary] = []
	for shop in shops.rows:
		if not shop.has("approach") or not is_instance_valid(shop.owner) or not shop.owner.is_inside_tree() \
				or shop.owner.is_queued_for_deletion():
			continue
		if shop.model in ["sienna_tailor", "sunset_laundrette"]:
			fitting.append(shop)
		else:
			regular.append(shop)
		var gap: Vector3 = shop.approach - pose.origin
		var turn := 1. + pose.basis.x.dot(shop.front)
		var reverse := 80. if gap.dot(pose.basis.z) > 11. else 0.
		starts.append([gap.length() + 35. * turn + reverse, shop.id])
		if shop.id == source.id or gap.length() < Routes.Shifts.TAXI_MIN_DISTANCE - 17.:
			continue
		var bend: float = 2. - (-pose.basis.z).dot(gap.normalized()) - source.front.dot(shop.front)
		var score := absf(gap.length() - 145.) + 55. * bend
		drops.append([score + (240. if shop.id == previous else 0.), shop.id])
	starts.sort()
	drops.sort()
	var pickup := {"at": pose.origin, "forward": -pose.basis.z}
	_check(Routes._sources(shops, pose) == starts.slice(0, Routes.MAX_SOURCES), "Pickup order and tied cutoff")
	_check(Routes._drops(shops, source, pickup, previous) == drops.slice(0, Routes.MAX_DROPS), "Rank drop-off options")
	_check(_at(Places.Kind.SHOP, pose.origin) == Places.Street.nearest(regular, pose.origin).title, "Nearest store")
	_check(_at(Places.Kind.SERVICE, pose.origin) == Places.Street.nearest(fitting, pose.origin).title, "Nearest fitting")
