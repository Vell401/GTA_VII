extends "res://tools/game/interactions/commerce/cargo_case.gd"

## All playable road vehicles, one at a time in the same isolated delivery
## zone. Each one uses its actual meshes, suspension and parking collision.
var models := 0


func _initialize() -> void:
	_fleet.call_deferred()


func _fleet() -> void:
	var plan := Session.Document.new()
	for i in 4:
		plan.layout.add_piece("avenue_straight_32", Transform3D(Basis.IDENTITY, Vector3.RIGHT * i * 32))
	plan.add_object("bayglass_florist", Vector3(110, .14, -16.1), 180)
	plan.add_object("sunset_laundrette", Vector3(14, .14, -17.5), 180)
	if _start(plan, false):
		var source := _shop_at(_marker())
		if await _take_order():
			for id in game.fleet.entries:
				if game.fleet.entries[id].group == "vehicle":
					if not await _car(id, source):
						break
		game.free()
	_check(not DirAccess.dir_exists_absolute(folder), "No slot written by temporary fleet")
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("CARGO_FLEET_CHECK ", JSON.stringify({"models": models, "checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _car(id: String, source: Dictionary) -> bool:
	var pose := Transform3D(Basis(Vector3.UP, PI * .5), Shifts.point(_order().stops[1]))
	var car := game.fleet.create(id, pose) as Car
	game.district.add_child(car)
	await _ticks(2)
	var bodies := car.find_children("*", "CollisionShape3D", true, false).size()
	for side in [0, -1, 1]:
		if not await _approach(car, side):
			return false
		if not _check(game.interactions.current.get("quick") == "cargo.load", "Panel %d of %s" % [side, id]):
			return false
	_tap(KEY_E)
	if not _check(_order().step == 2 and _order().vehicle == id and commerce._work._van.attached(), "Load " + id):
		return false
	_check(car.find_children("*", "CollisionShape3D", true, false).size() == bodies,
			"Keep the original vehicle collision " + id)
	var carton := commerce._work._van._box
	if id == "mesa_suntrail" or carton.BEDS.has(id):
		_check(carton.find_children("*", "MeshInstance3D", true, false).size() == 4
				and carton.get_child(0).mesh.get_surface_count() >= 3, "Packed flowers in " + id)
		_check(game.fleet.entries[id].bounds.has_point(car.to_local(carton.global_position)),
				"Carton rooted inside the cargo area " + id)
	car.free()
	await _ticks(5)
	if not _check(not commerce._work._van.attached() and _marker().approach == source.approach,
			"Removed " + id + " returns the order to Bayglass"):
		return false
	if not await _visit(source.model, source):
		return false
	_choose("work.reissue")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	models += 1
	return _check(_order().step == 1 and _order().number == 1, "Reissue for " + id)
