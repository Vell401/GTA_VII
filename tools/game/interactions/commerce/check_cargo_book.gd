extends SceneTree

const Store := preload("res://scripts/game/campaign/store.gd")
const Shifts := Store.Shifts
const CAR := "mesa_suntrail"
const TASK := {"id": "side_b", "step": 2.0}
const START := "car_12000_1430_0"
const END := "car_1000_1430_0"
const STOPS := ["bayglass_florist_12000_500_14", "bay_12000_1300_0",
		"bay_1000_1300_0", "citrus_market_1000_500_14"]
var folder := "res://.godot/interactions-26/cargo-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var errors: Array[String] = []
var store := Store.new()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _initialize() -> void:
	_check(store.open("flowers", "solo", folder) == OK and store.save_checkpoint(TASK) == OK, "Isolated task")
	_first()
	_contact()
	_bad_addresses()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	print("CARGO_LEDGER_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _first() -> void:
	var quote := Shifts.quote(Shifts.FLOWERS, STOPS)
	_check(quote == 26 and store.start_shift("one", Shifts.FLOWERS, STOPS) == OK and store.balance() == 0,
			"Base rate and no deposit")
	var order: Dictionary = store.shift_state().active
	_check(order.step == 1 and order.tip == 5 and not store.bag().owned.has("bouquet"),
			"Commercial flowers never become a personal gift")
	_check(store.visit_shift(order.id, STOPS[1]) != OK and store.move_cargo("bad", Shifts.UNLOAD, order,
			CAR, END, 110) != OK and store.pay_shift("pay_one", Shifts.FLOWERS, quote) != OK,
			"Cannot deliver on foot or bypass the loading receipt")
	_check(store.move_cargo("bad", Shifts.LOAD, order, CAR, END) != OK
			and store.move_cargo("bad", Shifts.LOAD, order, CAR, "car_12000_1430_800") != OK,
			"Only load on the correct street and level")
	_check(store.move_cargo("pack", Shifts.LOAD, order, CAR, START) == OK
			and store.move_cargo("pack", Shifts.LOAD, order, CAR, START) == OK
			and store.move_cargo("two", Shifts.LOAD, order, "juniper", START) != OK,
			"Single vehicle and one loading receipt")
	_check(store.open("flowers", "solo", folder) == OK, "Reload in transit")
	order = store.shift_state().active
	_check(order.step == 2 and order.load == "pack" and order.vehicle == CAR and order.tip == 5,
			"Travel receipt includes the model, load ID and bonus")
	_check(store.move_cargo("bad", Shifts.UNLOAD, order, "juniper", END, 110) != OK
			and store.move_cargo("bad", Shifts.UNLOAD, order, CAR, START, 110) != OK
			and store.move_cargo("bad", Shifts.UNLOAD, order, CAR, END, 8) != OK
			and store.move_cargo("bad", Shifts.UNLOAD, order, CAR, "car_1000_1430_800", 110) != OK,
			"Reject another vehicle, wrong floor, wrong counter and insufficient travel")
	_check(store.move_cargo("exit", Shifts.UNLOAD, order, CAR, END, 114) == OK
			and store.open("flowers", "solo", folder) == OK and store.shift_state().active.step == 3,
			"Resume at the last walk to the shop")
	var pay := Shifts.payment(store.shift_state().active)
	_check(pay.amount == quote + 5 and store.pay_shift(pay.id, pay.work, pay.amount) != OK
			and store.pay_shift(pay.id, pay.work, pay.amount, pay.tip) == OK and store.balance() == 31,
			"One receipt includes the promised gratuity")
	_check(store.open("flowers", "solo", folder) == OK and store.pay_shift(pay.id, pay.work, pay.amount, pay.tip) == OK
			and store.balance() == 31 and store.history()[0].tip == 5 and store.checkpoint() == TASK,
			"Retransmission after loading cannot pay twice")


func _contact() -> void:
	_check(store.purchase("personal", "bayglass_florist", "bouquet") == OK
			and store.start_shift("next", Shifts.FLOWERS, STOPS) == OK, "Carry an independent personal bouquet")
	var order: Dictionary = store.shift_state().active
	_check(store.move_cargo("pack2", Shifts.LOAD, order, CAR, START) == OK, "Load next order")
	order = store.shift_state().active
	_check(store.move_cargo("hit", Shifts.IMPACT, order, CAR) == OK and store.balance() == 22
			and store.move_cargo("hit2", Shifts.IMPACT, order, CAR) != OK, "One contact notice, no fine")
	_check(store.open("flowers", "solo", folder) == OK and store.shift_state().active.tip == 0
			and store.move_cargo("retry", Shifts.RETURN, order, CAR) == OK, "Recover at the issuing counter")
	_check(store.move_cargo("bad", Shifts.UNLOAD, order, CAR, END, 110) != OK
			and store.move_cargo("pack3", Shifts.LOAD, store.shift_state().active, CAR, START) == OK
			and store.move_cargo("bad", Shifts.UNLOAD, order, CAR, END, 110) != OK, "Previous load cannot be delivered")
	order = store.shift_state().active
	_check(order.tip == 0 and order.reward == 26 and order.number == 2
			and store.move_cargo("exit2", Shifts.UNLOAD, order, CAR, END, 114) == OK, "Preserve the base rate")
	var pay := Shifts.payment(store.shift_state().active)
	_check(pay.amount == 26 and store.pay_shift(pay.id, pay.work, 31, 5) != OK
			and store.pay_shift(pay.id, pay.work, pay.amount, pay.tip) == OK
			and store.balance() == 48 and store.bag().owned.has("bouquet"), "Pay for the box and keep the gift")
	_check(store.start_shift("last", Shifts.FLOWERS, STOPS) == OK
			and store.move_cargo("pack4", Shifts.LOAD, store.shift_state().active, CAR, START) == OK
			and store.cancel_shift("last") == OK and store.pay_shift("pay_last", pay.work, 31, 5) != OK
			and store.shift_state().completed[Shifts.FLOWERS] == 2, "Cancel delivery in transit")


func _bad_addresses() -> void:
	for invalid: Variant in [null, 3.2, "bay_0_0", END, "bay_1000_1300_850", "bay_11900_1300_0"]:
		var stops := STOPS.duplicate()
		stops[2] = invalid
		_check(store.start_shift("invalid", Shifts.FLOWERS, stops) != OK
				and store.shift_state().active.is_empty(), "Reject invalid bay " + str(invalid))
