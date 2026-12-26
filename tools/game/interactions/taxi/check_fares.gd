extends SceneTree

## Validate the saved part of a Sunline ride independently of live traffic.
const Store := preload("res://scripts/game/campaign/store.gd")
const Shifts := Store.Shifts
const Book := preload("res://scripts/game/jobs/job_book.gd")
const CAB := Shifts.TAXI_MODEL
const STOPS := ["citrus_market_0_1000_14", "bay_0_0_0", "bay_10000_0_0", "manta_diner_10000_1000_14"]
const PICKUP := "car_0_100_0"
const DROP := "car_10000_100_0"
const FARE := 16
const TASK := {"id": "side_b", "step": 2.0}
var folder := "res://.godot/interactions-26/taxi-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var store := Store.new()
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _run() -> void:
	_check(store.open("fares", "solo", folder) == OK and store.save_checkpoint(TASK) == OK, "Isolated episode")
	_routes()
	_booking()
	_drop_off()
	_cancel()
	_rehearsal()
	_recovery()
	for file in ["slot-fares.json", "slot-fares.json.bak"]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_check(DirAccess.remove_absolute(folder) == OK, "Release the disposable slot")
	print("TAXI_FARES_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _routes() -> void:
	_check(Shifts.quote(Shifts.TAXI, STOPS) == FARE, "Fixed price for 100 m")
	for leg in [[64, 0], [65, 14], [300, 30], [500, 30]]:
		var stops := STOPS.duplicate()
		stops[2] = Shifts.address("bay", Vector3(leg[0], 0, 0))
		stops[3] = Shifts.address("paper_nautilus", Vector3(leg[0], .14, 12))
		_check(Shifts.quote(Shifts.TAXI, stops) == leg[1], "Short trip and fare limits at %d m" % leg[0])
	for swap in [[0, null], [0, "pier_0_1000_14"], [1, PICKUP], [1, "bay_0_0"],
			[2, "bay_10000_0_800"], [3, "bench_10000_1000_14"], [3, "manta_diner_10000_3400_14"]]:
		var stops := STOPS.duplicate()
		stops[swap[0]] = swap[1]
		_check(store.start_shift("invalid", Shifts.TAXI, stops) != OK and store.history().is_empty(),
				"Reject invalid address " + str(swap[1]))


func _booking() -> void:
	_check(store.start_shift("trip", Shifts.TAXI, STOPS) == OK and store.balance() == 0
			and store.open("fares", "solo", folder) == OK, "Accept with an empty wallet and reload before pickup")
	var waiting: Dictionary = store.shift_state().active
	_check(waiting.step == 1 and waiting.ride == "" and waiting.reward == FARE and waiting.number == 1
			and store.start_shift("other", Shifts.TAXI, STOPS) != OK, "One active order, no passenger yet")
	_check(store.visit_shift("trip", STOPS[1]) != OK and store.pay_shift("pay_trip", Shifts.TAXI, FARE) != OK
			and store.pay_taxi(waiting, CAB, DROP, 100) != OK, "No fare for a walk or a skipped pickup")
	_check(store.board_taxi("bad", waiting, "juniper", PICKUP) != OK
			and store.board_taxi("bad", waiting, CAB, "car_0_601_0") != OK
			and store.board_taxi("bad", waiting, CAB, "car_0_0_151") != OK
			and store.board_taxi("bad", waiting, CAB, STOPS[1]) != OK, "Only a Sunline at the right kerb and level")
	_check(store.board_taxi("ride1", waiting, CAB, PICKUP) == OK
			and store.board_taxi("ride1", waiting, CAB, PICKUP) == OK and store.history().size() == 2,
			"Retry the same pickup without adding a receipt")
	var first: Dictionary = store.shift_state().active
	_check(first.step == 2 and first.ride == "ride1" and first.vehicle == CAB and first.origin == PICKUP
			and store.open("fares", "solo", folder) == OK and store.shift_state().active == first,
			"Reload the ride identity, pickup and original quote")
	_check(store.pay_taxi(first, CAB, DROP, 100) != OK and store.balance() == 0,
			"A restored booking still requires a new live pickup")
	_check(store.board_taxi("ride2", waiting, CAB, PICKUP) != OK and store.board_taxi("ride2", first, CAB, DROP) != OK
			and store.board_taxi("ride2", first, CAB, PICKUP) == OK, "Reboard at the original stop after losing the car")
	_check(store.pay_taxi(first, CAB, DROP, 100) != OK and store.shift_state().active.number == 1
			and store.balance() == 0, "The old car cannot deliver this passenger")


func _drop_off() -> void:
	var order: Dictionary = store.shift_state().active
	_check(store.pay_shift("pay_trip", Shifts.TAXI, FARE) != OK
			and store.pay_taxi(order, "juniper", DROP, 100) != OK
			and store.pay_taxi(order, CAB, "car_10000_0_800", 100) != OK
			and store.pay_taxi(order, CAB, "car_10000_601_0", 100) != OK
			and store.pay_taxi(order, CAB, PICKUP, 100) != OK, "Require a ride receipt and the right drop-off")
	var changed := order.duplicate()
	changed.reward += 1
	_check(store.pay_taxi(changed, CAB, DROP, 100) != OK and store.pay_taxi(order, CAB, DROP, 89) != OK
			and store.pay_taxi(order, CAB, DROP, 100.5) != OK and store.balance() == 0, "Check the fare and odometer")
	var guest := Store.new()
	_check(guest.open("fares", "guest", folder) == OK and guest.pay_taxi(order, CAB, DROP, 100) != OK
			and guest.cancel_shift("trip") != OK and guest.balance() == 0, "Only the assigned driver can finish")
	_check(store.pay_taxi(order, CAB, DROP, 168) == OK and store.open("fares", "solo", folder) == OK
			and store.pay_taxi(order, CAB, DROP, 168) == OK and store.balance() == FARE and store.history().size() == 4,
			"One payment, no extra charge for detours or a second button press")
	var state := store.shift_state()
	_check(state.active.is_empty() and state.completed[Shifts.TAXI] == 1 and state.last[Shifts.TAXI] == STOPS
			and store.checkpoint() == TASK and store.vault() == 0 and store.bank_balance() == 0, "Only personal cash changes")
	var book := Book.new()
	book.theme = Book.S.theme()
	root.add_child(book)
	book.present({"stage": "task", "id": "side_b", "title": "Сторона Б", "step": 2, "steps": 4,
			"caption": "", "text": "", "reward": 240}, store, false, false)
	_check(book._entries[0].text == "Смена в Sunline" and book._changes[0].text == "+16 $"
			and book._entries[1].text == "Пассажир в такси" and book._changes[1].text == "—",
			"Boarding is a progress entry in J, only drop-off shows cash")
	book.free()
	_check(store.start_shift("next", Shifts.TAXI, STOPS) == OK and store.pay_taxi(order, CAB, DROP, 168) == OK
			and store.balance() == FARE and store.shift_state().active.id == "next", "Late retry preserves the next fare")


func _cancel() -> void:
	_check(store.board_taxi("ride3", store.shift_state().active, CAB, PICKUP) == OK, "Next passenger")
	var order: Dictionary = store.shift_state().active
	_check(store.cancel_shift("next") == OK and store.cancel_shift("next") == OK
			and store.pay_taxi(order, CAB, DROP, 100) != OK and store.balance() == FARE
			and store.shift_state().active.is_empty(), "No fare or penalty after cancellation in transit")


func _rehearsal() -> void:
	var path := folder.path_join("slot-fares.json")
	var stamp := FileAccess.get_sha256(path)
	var demo := Shifts.fresh()
	_check(Shifts.apply(demo, Shifts.start("free", Shifts.TAXI, STOPS))
			and Shifts.apply(demo, Shifts.board_taxi("pickup", demo.active, CAB, PICKUP)), "Rehearse the same route")
	var receipt := Shifts.taxi_payment(demo.active, CAB, DROP, 90)
	_check(Shifts.apply(demo, receipt) and not Shifts.apply(demo, receipt) and demo.completed[Shifts.TAXI] == 1
			and FileAccess.get_sha256(path) == stamp and store.balance() == FARE, "Rehearsal stays in memory")


func _recovery() -> void:
	var path := folder.path_join("slot-fares.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for invalid in [{"ride": "ride1"}, {"at": "car_10000_0_900"}, {"metres": -1}, {"metres": 89.9},
			{"vehicle": "juniper"}, {"amount": 99}, {"tip": 5}]:
		var events: Array = data.events.duplicate(true)
		events[3].merge(invalid, true)
		_check(Store._replay(events, TASK).is_empty(), "Reject altered fare " + str(invalid))
	data.events[1].amount = 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_check(store.open("fares", "solo", folder) == OK and store.recovered and store.balance() == FARE
			and store.shift_state().completed[Shifts.TAXI] == 1 and store.checkpoint() == TASK,
			"Recover from a corrupted pickup without duplicating money")
