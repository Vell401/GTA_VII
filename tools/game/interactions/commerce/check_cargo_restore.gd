extends "res://tools/game/interactions/commerce/cargo_case.gd"

var first_order := ""
var issuer := {}


func _initialize() -> void:
	_run.call_deferred(_campaign, _cleanup, "CARGO_RESTORE_CHECK", "cargo-recovery")


func _cleanup() -> void:
	_check(not paused, "No modal left after recovery")


func _restart() -> bool:
	game.free()
	await process_frame
	if not _start(null):
		return false
	await _ticks()
	return _check(_order().get("id") == first_order and _order().number == 1, "Keep the original order number")


func _replace_box(tip: int) -> bool:
	var source := _counter()
	if not _check(not source.is_empty() and _marker().approach == source.approach
			and game.ui.minimap.navigation.shift == source.approach, "Recovery leads to the issuing counter"):
		return false
	if not await _visit(source.model, source):
		return false
	var pending := _order()
	var button := _choose("work.reissue")
	_tap(KEY_ENTER)
	_check(menu.page == Menu.Page.CONFIRM and _order() == pending, "Reissue needs confirmation")
	_tap(KEY_ENTER)
	_check(not commerce.perform(source, button, 0).ok, "No stale reissue")
	return _check(_order().step == 1 and _order().tip == tip and _order().id == first_order
			and _order().load.is_empty() and game.outing.store.balance() == 0,
			"Same job, same tip status, no money or duplicate box")


func _counter() -> Dictionary:
	return _shop_at(issuer)


func _campaign() -> void:
	await _ticks()
	issuer = _marker()
	if not await _take_order():
		return
	first_order = _order().id
	# Both vehicles already belong to this street. Neither is repositioned.
	var estate := game.district.find_car("pacifica_wagon") as Car
	if not await _load_box(estate):
		return
	var delivery := _order().load as String
	var other := game.district.find_car("harbor_van") as Car
	if await _approach(other):
		_check(commerce.cargo_action(game.interactions.current).is_empty()
				and not commerce.cargo_quick(other), "A different parked car never receives this load")
	if not await _restart():
		return
	_check(_order().load == delivery and not commerce._work._van.attached(), "Do not attach old cargo by model ID")
	_tap(KEY_I)
	_choose("work.info")
	_tap(KEY_ENTER)
	_check(menu._feedback.text.contains("Bayglass") and menu._subtitle.text.contains("повторно"),
			"Backpack explains where to resume after a restart")
	await _shot("01-recovery")
	_tap(KEY_ESCAPE)
	if not await _replace_box(5):
		return
	var van := game.district.find_car("harbor_van") as Car
	if not await _load_box(van, -1) or not await _enter(van):
		return
	var heading := -van.global_basis.z
	van.receive_traffic_impulse(heading * van.mass * .35, van.global_position)
	await _ticks(3)
	_check(_order().tip == 5, "A light nudge does not affect the tip")
	# A directory cannot be replaced by a file. Force one real write
	# failure using our disposable campaign folder, then restore its slot.
	var store := game.outing.store
	var slot := store._path
	var stamp := store._stamp
	var reward: int = _order().reward
	var receipt := store.next_transaction_id("box")
	store._path = folder
	store._stamp = Provider.Store._fingerprint(folder)
	van.receive_traffic_impulse(heading * van.mass * 3.3, van.global_position)
	await _ticks(5)
	store._path = slot
	store._stamp = stamp
	_check(not store.last_error.is_empty() and not store.has_transaction(receipt)
			and commerce._work._van.impact_pending and _order().tip == 5,
			"A failed write leaves one pending impact and the original saved order")
	await _ticks(65)
	_check(store.has_transaction(receipt) and not commerce._work._van.impact_pending
			and _order().reward == reward and _order().id == first_order,
			"Retry the same receipt and keep the original order and base reward")
	_check(_order().tip == 0 and store.balance() == 0 and _marker().tip == 0
			and game.interactions.prompt._message.text.contains("без чаевых"),
			"Strong impulse triggers a single clear notice and no fine")
	await _shot("02-impact")
	van.receive_traffic_impulse(heading * van.mass * 3.3, van.global_position)
	await _ticks(3)
	_check(store.history().filter(func(row): return row.kind == Shifts.IMPACT).size() == 1,
			"Further impacts do not generate notices or extra receipts")
	_tap(KEY_R)
	await _ticks()
	_check(not commerce._work._van.attached() and _order().step == 2, "R cannot move a load to its destination")
	_tap(KEY_F)
	await _ticks()
	if not await _replace_box(0):
		return
	if not await _change_vehicle() or not await _replace_box(0):
		return
	if not await _port() or not await _replace_box(0):
		return
	# After recovering the order, drive and unload on the correct street.
	var car := game.district.find_car("mesa_suntrail") as Car
	_position_empty_car(car)
	await _ticks()
	if not await _load_box(car, -1):
		return
	var report := commerce.cargo_inspection(car)
	_check(report.get("message", "").contains("тряхнуло") and report.load == _order().load,
			"Inspection keeps the original condition after reissue")
	if not await _enter(car) or not await _drive(car) or not await _unload(car):
		return
	var recipient: Vector3 = _marker().approach
	if not await _restart():
		return
	_check(_order().step == 3 and _marker().approach == recipient and _order().tip == 0,
			"After unloading, resume the walk to the correct store")
	var base: int = _order().reward
	if await _handover():
		store = game.outing.store
		_check(store.balance() == base and base == reward and store.history()[0].tip == 0 and store.shift_state().number == 1,
				"Pay exactly the base after recovery, once")


func _change_vehicle() -> bool:
	_tap(KEY_TAB)
	_check(game.ui.transport_menu.visible, "Open garage through Tab")
	if not _check(game.select_vehicle("lowtide"), "Select a temporary pickup"):
		return false
	await _ticks()
	var loan := game.player.vehicle as Car
	_tap(KEY_F)
	await _ticks()
	_position_empty_car(loan)
	await _ticks()
	if not await _load_box(loan):
		return false
	_tap(KEY_TAB)
	_check(game.select_vehicle("arcflash"), "Replace the temporary car")
	await _ticks()
	_check(not is_instance_valid(loan) and not commerce._work._van.attached() and _order().step == 2,
			"Free the removed vehicle without transferring its load")
	game.return_home()
	await _ticks()
	return true


func _port() -> bool:
	var van := game.district.find_car("harbor_van") as Car
	if not await _load_box(van):
		return false
	var key := _order().load as String
	var nav := game.ui.minimap.navigation
	_check(game.select_vehicle("aster_sj90"), "Travel to the airport")
	await _ticks()
	_check(nav.in_port and not nav.on_shift and _order().load == key, "No delivery in the detached district")
	game.return_home()
	await _ticks()
	_check(nav.on_shift and commerce._work._van.attached() and _order().load == key,
			"An unchanged vehicle and package survive an airport visit")
	var source := _counter()
	if not await _visit(source.model, source):
		return false
	_choose("work.reissue")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	_check(commerce._work._van.attached(), "Cancel replacement at the counter without losing the car")
	# Detect a discontinuity even when no garage command was used.
	van.reset_at(Transform3D(van.global_basis, Shifts.point(_order().stops[2])))
	await _ticks()
	game.return_home()
	await _ticks()
	return _check(not commerce._work._van.attached() and _order().step == 2,
			"Moving a parked van directly to the destination never grants delivery")
