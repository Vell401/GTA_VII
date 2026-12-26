extends SceneTree

const Book := preload("res://scripts/game/jobs/job_book.gd")
const Jobs := preload("res://scripts/game/jobs/jobs.gd")
const Store := Book.Store
const STEP := {"id": "encore", "step": 1.0} # JSON numbers are decoded as floats.
const OLD_EVENTS := [
	{"kind": "reward", "id": "side_b", "amount": 240, "member": "solo", "contact": "niko"},
	{"kind": "deposit", "id": "vault_2", "member": "solo", "amount": 40},
]
var folder := "res://.godot/interactions-26/bank-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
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
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "Isolated slot")
	_campaign()
	_limit()
	_invalid()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	print("BANK_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _legacy(id: String, events: Array) -> String:
	var path := folder.path_join("slot-" + id + ".json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format": "luma-bay-campaign", "version": 1, "campaign": id,
			"events": events, "checkpoint": STEP}))
	file.close()
	return path


func _campaign() -> void:
	var path := _legacy("old", OLD_EVENTS)
	var before := FileAccess.get_sha256(path)
	var player := Store.new()
	_check(player.open("old", "solo", folder) == OK and player.balance() == 200 and player.vault() == 40
			and player.bank_balance() == 0 and player.bank_history().is_empty(), "Existing personal share")
	_check(player.completed("side_b") and player.has_contact("niko") and player.checkpoint() == STEP,
			"Keep episode, task and contact")
	_check(FileAccess.get_sha256(path) == before and not FileAccess.file_exists(path + ".bak"),
			"Opening a legacy slot writes nothing")
	var stale := Store.new()
	stale.open("old", "solo", folder)
	var first := player.next_transaction_id("atm")
	_check(not player.has_transaction(first) and player.bank_transfer(first, 200, true) == OK
			and player.has_transaction(first) and player.balance() == 0 and player.bank_balance() == 200,
			"Full deposit without fee")
	_check(player.bank_transfer(first, 200, true) == OK and player.bank_transfer(first, 200, false) != OK
			and player.bank_transfer(first, 1, true) != OK and player.transfer(first, 40, false) != OK
			and player.pay_shift(first, "courier", 12) != OK, "Idempotent across all money operations")
	_check(stale.bank_transfer("stale", 1, true) == ERR_BUSY and stale.bank_balance() == 0,
			"Stale player cannot overwrite a deposit")
	var shift := player.next_transaction_id("shift")
	var second := player.next_transaction_id("atm")
	_check(shift != second and player.bank_transfer(second, 201, false) != OK
			and player.bank_transfer(second, 75, false) == OK and player.vault() == 40
			and player.bank_balance() == 125 and player.balance() == 75, "Withdrawal respects the account")
	_check(player.pay_shift(shift, "courier", 12) == OK and player.pay_shift(shift, "courier", 12) == OK
			and player.pay_shift(shift, "courier", 14) != OK and player.pay_shift(shift, "parcel", 12) != OK
			and player.balance() == 87 and not player.completed("courier"), "Pay each shift once")
	_check(player.pay_shift(player.next_transaction_id("shift"), "courier", 12) == OK
			and player.balance() == 99 and player.checkpoint() == STEP, "Next shift does not reset a job")
	var guest := Store.new()
	_check(guest.open("old", "guest", folder) == OK and guest.vault() == 40 and guest.balance() == 0
			and guest.bank_balance() == 0 and guest.bank_history().is_empty() and guest.bank_transfer("x", 1, false) != OK
			and guest.pay_shift(shift, "courier", 12) != OK, "Separate member accounts")
	_check(guest.transfer("share", 15, false) == OK and guest.bank_transfer("guest_bank", 15, true) == OK
			and guest.bank_balance() == 15 and guest.vault() == 25, "Shared safe remains separate")
	_check(player.open("old", "solo", folder) == OK and player.balance() == 99 and player.vault() == 25
			and player.bank_balance() == 125 and player.bank_history().size() == 2
			and player.bank_history()[0].id == second and player.history(true)[0].kind == "shift",
			"Personal statement and cash log omit other members' transactions")
	player.bank_history()[0].amount = 9999
	_check(player.bank_history()[0].amount == 75 and player.bank_transfer(first, 200, true) == OK
			and player.pay_shift(shift, "courier", 12) == OK and player.balance() == 99
			and player.bank_balance() == 125 and player.checkpoint() == STEP, "Restart and delayed retries")
	_check(player.bank_transfer(player.next_transaction_id("atm"), 125, false) == OK
			and player.bank_balance() == 0 and player.balance() == 224, "Exact withdrawal")
	_check(FileAccess.get_file_as_bytes(path) == FileAccess.get_file_as_bytes(path + ".bak"),
			"Ledger mirrored after withdrawal")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	_check(player.open("old", "solo", folder) == OK and player.recovered and player.balance() == 224
			and player.bank_balance() == 0 and player.bank_history().size() == 3, "Restore bank from mirror")
	_book(player)
	_check(player.open("other", "solo", folder) == OK and player.bank_balance() == 0
			and player.balance() == 0 and player.vault() == 0 and not player.has_transaction(first),
			"No transfer between campaigns")


func _book(player: Store) -> void:
	var jobs := Jobs.new()
	jobs.setup(Vector3.ZERO, ["side_b"], STEP)
	var book := Book.new()
	book.theme = Book.S.theme()
	root.add_child(book)
	book.present(jobs.state(), player, false, false)
	_check(book._account.text.ends_with("0 $") and book._entries[0].text == "С личного счёта"
			and book._changes[0].text == "+125 $" and book._send.disabled, "ATM receipt in journal")
	_check(player.bank_transfer("one", 1, true) == OK and player.pay_shift("last", "courier", 15) == OK,
			"More transactions")
	book.present(jobs.state(), player, false, false)
	_check(book._account.text.ends_with("1 $") and book._entries[0].text == "Подработка"
			and book._changes[0].text == "+15 $" and book._entries[1].text == "На личный счёт"
			and book._changes[1].text == "−1 $", "Correct cash signs")
	book.free()


func _limit() -> void:
	var local := Store.new()
	_check(local.open("limits", "solo", folder) == OK and local.pay_shift("all", "night", Store.LIMIT) == OK
			and local.bank_transfer("full", Store.LIMIT, true) == OK and local.pay_shift("more", "night", 1) == OK,
			"Account reaches limit")
	_check(local.bank_transfer("extra", 1, true) != OK and local.bank_transfer("excess", Store.LIMIT, false) != OK
			and local.balance() == 1 and local.bank_balance() == Store.LIMIT, "No overflow on either side")
	_check(local.transfer("put_away", 1, true) == OK and local.bank_transfer("clear", Store.LIMIT, false) == OK
			and local.pay_shift("above", "night", 2) != OK, "Shift limit")


func _invalid() -> void:
	var local := Store.new()
	local.open("empty", "solo", folder)
	for amount in [null, true, -1, 0, 1.1, "10", Store.LIMIT + 1]:
		_check(local.bank_transfer("a", amount, true) != OK and local.pay_shift("b", "night", amount) != OK
				and local.history().is_empty(), "Reject amount %s" % str(amount))
	_check(local.bank_transfer("!", 1, false) != OK and local.pay_shift("!", "night", 1) != OK
			and local.pay_shift("ok", "", 1) != OK, "Reject missing IDs")
	for event in [{"kind": "shift", "work": "../"}, {"kind": "bank_out"}, {"kind": "bank_in", "amount": 201},
			{"kind": "bank_in", "id": "vault_2"}, {"kind": "bank_in", "amount": 1.2}]:
		var row := {"amount": 20, "member": "solo", "id": "future"}
		row.merge(event, true)
		_legacy("bad", OLD_EVENTS + [row])
		_check(local.open("bad", "solo", folder) != OK and not local.ready and local.bank_balance() == 0,
				"Reject invalid history " + str(event))
