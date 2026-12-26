extends "res://tools/game/interactions/commerce/cargo_case.gd"


func _initialize() -> void:
	_run.call_deferred(_campaign, _plan, "CARGO_DRIVE_CHECK", "cargo")


func _campaign() -> void:
	await _ticks()
	var store := game.outing.store
	_check(store.balance() == 0 and store.history().is_empty(), "Work available at zero cash")
	_tap(KEY_I)
	_choose("work.find." + Shifts.FLOWERS)
	_tap(KEY_ENTER)
	_check(menu._feedback.text.contains("Bayglass"), "Find the florist from the backpack")
	await _shot("01-backpack")
	_tap(KEY_ESCAPE)
	_tap(KEY_M)
	await _ticks(2)
	var panel := game.ui.minimap._places
	var index := panel.rows.find_custom(func(row): return row.kind == panel.Places.Kind.FLOWERS)
	if not _check(index >= 0, "First map view includes the new job"):
		return
	for i in index:
		_tap(KEY_DOWN)
	_check(panel.rows[index].reward > 0 and panel.rows[index].tip == 5, "Map quote")
	await _shot("02-map")
	_tap(KEY_ESCAPE)
	var pin := game.district.home.origin + Vector3(2, 0, -4)
	game.ui.minimap.set_place(pin, "Личная метка")
	if not await _take_order("03-terms"):
		return
	_check(not store.bag().owned.has("bouquet") and store.balance() == 0, "No personal flowers, no fee")
	var car := game.district.find_car("mesa_suntrail") as Car
	# Stage the actual home vehicle before the loading receipt. Everything
	# from pickup to parking below runs under the regular driving physics.
	_position_empty_car(car)
	await _ticks()
	if not await _load_box(car, 0, "04-load"):
		return
	var box := commerce._work._van._box
	_check(box.get_meta(&"delivery_order") == _order().id
			and box.find_children("*", "MeshInstance3D", true, false).size() == 4,
			"Carton and three wrapped floral pieces on the rear bunk")
	_check(box.find_children("*", "CollisionShape3D", true, false).is_empty(), "Furnishing does not obstruct the aisle")
	game.player.spawn_at(car.to_global(Vector3(0, .74, 1.63)), box.global_position + Vector3.UP * .29)
	await _ticks()
	var prompt := game.interactions.prompt
	_check(game.interactions.current.get("feature") == "parcel" and game.interactions.current.hint == "Осмотреть заказ",
			"Inspect instead of sleeping on a loaded box")
	await _shot("05-package")
	_tap(KEY_E)
	_check(not paused and prompt._message.text.contains("Цветы в порядке") and prompt._message.text.contains("снаружи")
			and prompt._message.text.contains(commerce.cargo_inspection(car).recipient),
			"Read condition, destination and external unload instructions")
	await _shot("05-inspect")
	_tap(KEY_I)
	_check(menu._subtitle.text.contains("Коробка") and menu._subtitle.text.contains("Mesa"),
			"Cargo and assigned vehicle visible in backpack")
	await _shot("06-cargo")
	_tap(KEY_ESCAPE)
	game.player.spawn_at(car.to_global(Vector3(.48, .74, -1.24)), car.to_global(Vector3(-.4, .91, -1.59)))
	await _ticks()
	_check(game.interactions.current.get("feature") == "vault", "Keep access to the family safe")
	if not await _enter(car):
		return
	_tap(KEY_M)
	await _ticks(3)
	var nav := game.ui.minimap.navigation
	_check(not nav.points.is_empty() and nav.mode == "car" and nav.on_shift and nav.goal == _marker().approach,
			"Driving directions point to the unloading bay")
	await _shot("07-driving-map")
	_tap(KEY_ESCAPE)
	if not await _drive(car):
		return
	_check(_order().tip == 5 and not commerce._work._van.impact_pending, "Normal acceleration and braking keep the tip")
	if not await _unload(car, "08-unload"):
		return
	game.player.spawn_at(car.to_global(Vector3(0, .74, 1.63)), car.to_global(Vector3(0, 1.37, 2.72)))
	await _ticks()
	_check(game.interactions.current.get("feature") == "bed" and game.interactions.current.hint == "Отдохнуть",
			"Unloading restores the bed")
	_tap(KEY_E)
	_check(menu.visible and menu._actions.any(func(row): return row.id == "hours"), "Wake-up schedule restored")
	await _shot("08-bed")
	_tap(KEY_ESCAPE)
	var base: int = _order().reward
	if not await _handover():
		return
	_check(store.balance() == base + 5 and store.history()[0].tip == 5 and store.history().size() == 4,
			"Base pay and full tip in one receipt")
	_check(nav.goal == pin and store.checkpoint().is_empty() and game.outing.state.stage == "offer",
			"Return to the personal pin without accepting a story mission")
	await _shot("09-payment")
	_tap(KEY_J)
	_check(game.outing.book._entries[0].text.contains("доставка"), "Journal labels delivery payment")
	await _shot("10-journal")
	_tap(KEY_J)


func _plan() -> void:
	var path := folder.path_join("slot-marea.json")
	var stamp := FileAccess.get_sha256(path)
	var plan := Session.Document.new()
	for i in 4:
		plan.layout.add_piece("avenue_straight_32", Transform3D(Basis.IDENTITY, Vector3.RIGHT * i * 32))
	plan.add_object("bayglass_florist", Vector3(110, .14, -16.1), 180)
	plan.add_object("sunset_laundrette", Vector3(14, .14, -17.5), 180)
	plan.add_object("breakwater_pickup", Vector3(109, .01, -5.8), 90)
	var snapshot := plan.objects.duplicate(true)
	if not _start(plan, false):
		return
	# A raised repair strip in the disposable test scene. The suspension
	# has to travel, but the body should not suffer a horizontal impact.
	var patch := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.05, .06, 3.1)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	patch.add_child(collider)
	game.add_child(patch)
	patch.global_position = Vector3(64, .035, -5.8)
	if await _take_order():
		var car := game.district.find_car("breakwater_pickup") as Car
		if await _load_box(car, 1) and await _enter(car):
			_check(not game.outing and _marker().tip == 0, "Rehearsal has no money")
			if await _drive(car) and await _unload(car):
				_check(vertical_speed > .12 and _order().tip == Shifts.TIP,
						"A road bump moves the suspension without a damage event")
				await _handover()
	_check(FileAccess.get_sha256(path) == stamp and plan.objects == snapshot, "Unchanged player slot and editor plan")
	game.free()
