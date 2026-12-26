extends SceneTree

const Store := preload("res://scripts/game/campaign/store.gd")
const Shifts := Store.Shifts
const EPISODE := {"id": "side_b", "step": 2.0}
var folder := "res://.godot/interactions-26/shifts-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var errors: Array[String] = []
var delivery := [
	Shifts.address("citrus_market", Vector3(-3.23, .14, -8.13)),
	Shifts.address("redwood_corner", Vector3(20.3, .15, 44.01)),
	Shifts.address("paper_nautilus", Vector3(62, .15, 43.02)),
]
var press := [delivery[2], Shifts.address("bayglass_florist", Vector3(93, .12, 12)), delivery[2]]


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _initialize() -> void:
	_orders()
	_failures()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	print("SHIFT_LEDGER_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _orders() -> void:
	var store := Store.new()
	_check(store.open("one", "solo", folder) == OK and store.save_checkpoint(EPISODE) == OK,
			"Resume an unrelated episode")
	var id := store.next_transaction_id("order")
	var cost := Shifts.quote(Shifts.BREAKFAST, delivery)
	_check(cost >= 12 and cost <= 32 and store.start_shift(id, Shifts.BREAKFAST, delivery) == OK
			and store.balance() == 0 and store.shift_state().active.reward == cost, "Accept with an empty wallet")
	_check(store.start_shift(id, Shifts.BREAKFAST, delivery) == OK and store.history().size() == 1
			and store.start_shift("conflict", Shifts.PRESS, press) != OK, "One active order")
	var order := store.shift_state().active as Dictionary
	_check(order.number == 1 and order.stops == delivery and order.step == 1 and order.id == id,
			"Numbered order and correct next step")
	order.stops[1] = "altered"
	_check(store.shift_state().active.stops == delivery and store.visit_shift(id, delivery[2]) != OK,
			"No skipping addresses or mutating state")
	var pay := Shifts.payment(order)
	_check(store.pay_shift(pay.id, pay.work, pay.amount) != OK and store.pay_shift(pay.id, "other", 1) != OK
			and store.transfer(pay.id, 12, true) != OK and store.balance() == 0, "Reserved payment is locked")
	var other := Store.new()
	_check(other.open("one", "guest", folder) == OK and other.shift_state().active.is_empty()
			and other.visit_shift(id, delivery[1]) != OK and other.cancel_shift(id) != OK,
			"Another member cannot advance or cancel this order")
	_check(other.start_shift("guest_run", Shifts.PRESS, press) == OK and other.shift_state().active.number == 1,
			"Independent assignments in the same city")
	_check(store.visit_shift(id, delivery[1]) == ERR_BUSY and store.shift_state().active.step == 1,
			"No unpublished progress on stale writes")
	_check(store.open("one", "solo", folder) == OK and store.start_shift(id, Shifts.BREAKFAST, delivery) == OK
			and store.visit_shift(id, delivery[1]) == OK and store.visit_shift(id, delivery[1]) == OK
			and store.shift_state().active.step == 2, "Resume and collect once")
	_check(store.pay_shift(pay.id, pay.work, pay.amount + 1) != OK
			and store.pay_shift(pay.id, Shifts.PRESS, pay.amount) != OK and store.balance() == 0,
			"Reject a changed quote or work type")
	_check(store.open("one", "solo", folder) == OK and store.pay_shift(pay.id, pay.work, pay.amount) == OK
			and store.pay_shift(pay.id, pay.work, pay.amount) == OK and store.balance() == cost
			and store.shift_state().active.is_empty() and store.shift_state().completed[pay.work] == 1
			and store.shift_state().last[pay.work] == delivery, "Atomic handover and cash payment")
	_check(store.cancel_shift(id) != OK and store.checkpoint() == EPISODE and not store.completed("side_b"),
			"Payment leaves episode progress alone")
	var next := store.next_transaction_id("order")
	_check(store.start_shift(next, Shifts.PRESS, press) == OK and store.shift_state().active.number == 2
			and store.bank_transfer("bank", 4, true) == OK and store.purchase("drink", "citrus_market", "juice") == OK
			and store.visit_shift(next, press[1]) == OK, "Number and route survive other activities")
	_check(store.pay_shift(pay.id, pay.work, pay.amount) == OK and store.shift_state().active.id == next
			and store.shift_state().active.step == 2 and store.balance() == cost - 7,
			"Delayed retry cannot pay twice or remove the next order")
	_check(store.cancel_shift(next) == OK and store.cancel_shift(next) == OK
			and store.pay_shift("pay_" + next, Shifts.PRESS, Shifts.quote(Shifts.PRESS, press)) != OK
			and store.shift_state().active.is_empty() and store.balance() == cost - 7,
			"Cancellation closes the order without a payout")
	_check(other.open("one", "guest", folder) == OK and other.visit_shift("guest_run", press[1]) == OK,
			"Recover guest's photo assignment")
	var fee := Shifts.payment(other.shift_state().active)
	_check(other.pay_shift(fee.id, fee.work, fee.amount) == OK and other.balance() == fee.amount
			and other.bank_balance() == 0 and other.checkpoint() == EPISODE,
			"Separate photo fee and personal account")
	_check(store.open("two", "solo", folder) == OK and store.shift_state() == Shifts.fresh(),
			"Isolated campaigns")


func _failures() -> void:
	var store := Store.new()
	store.open("invalid", "solo", folder)
	for route in [[], [1, null, false], delivery.slice(0, 2), press,
			[delivery[0], delivery[0], delivery[2]], [delivery[0], "redwood_corner_4.2_test", delivery[2]]]:
		_check(store.start_shift("bad", Shifts.BREAKFAST, route) != OK and store.history().is_empty(),
				"Reject invalid order " + str(route))
	_check(store.start_shift("..", Shifts.BREAKFAST, delivery) != OK
			and store.start_shift("valid", "other", delivery) != OK and store.history().is_empty(),
			"Invalid order ID or work")
	_check(store.start_shift("photo", Shifts.PRESS, press) == OK and store.visit_shift("photo", press[1]) == OK,
			"Submit photo")
	var file := folder.path_join("slot-invalid.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	data.events[1].at = delivery[1]
	var damaged := FileAccess.open(file, FileAccess.WRITE)
	damaged.store_string(JSON.stringify(data))
	damaged.close()
	_check(store.open("invalid", "solo", folder) == OK and store.recovered and store.shift_state().active.step == 2
			and store.balance() == 0, "Bad visit evidence falls back to the last validated receipt")
	DirAccess.remove_absolute(file + ".bak")
	_check(store.open("invalid", "solo", folder) != OK and not store.ready, "Do not grant unverified evidence")
