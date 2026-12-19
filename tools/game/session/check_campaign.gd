extends SceneTree

const Store := preload("res://scripts/game/campaign/store.gd")
const POINT := {"id": "side_b", "step": 2}
var checks := 0
var errors: Array[String] = []
var folder := "res://.godot/campaign-check-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)
		push_error(message)


func _initialize() -> void:
	_wallets()
	_failures()
	_recovery()
	_limits()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	print("CAMPAIGN_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _wallets() -> void:
	var local := Store.new()
	_check(local.open("first", "solo", folder) == OK and local.ready and not local.recovered, "Open campaign")
	_check(local.balance() == 0 and local.vault() == 0 and local.history().is_empty(), "Fresh wallet")
	var mutable := POINT.duplicate()
	_check(local.save_checkpoint(mutable) == OK, "Save active job")
	mutable.step = 4
	local.checkpoint().step = 5
	_check(local.checkpoint().step == 2, "Owned snapshot")
	var resumed := Store.new()
	_check(resumed.open("first", "solo", folder) == OK and resumed.checkpoint().step == 2, "Resume after restart")
	_check(resumed.complete_job("side_b", 240, "niko") == OK and resumed.checkpoint().is_empty(), "Atomic reward")
	_check(resumed.completed("side_b") and resumed.balance() == 240 and resumed.has_contact("niko"), "Reward and contact")
	var next := {"id": "encore", "step": 1}
	_check(resumed.save_checkpoint(next) == OK, "Start a second job")
	_check(resumed.complete_job("side_b", 240, "niko") == OK and resumed.checkpoint() == next
			and resumed.history().size() == 1, "Delayed retry keeps later task")
	_check(resumed.complete_job("side_b", 500, "niko") != OK and resumed.balance() == 240, "Conflicting receipt")
	_check(local.complete_job("side_b", 400) == ERR_BUSY and local.balance() == 0, "Stale instance cannot overwrite a payout")
	var tx := resumed.next_transaction_id()
	_check(resumed.transfer(tx, 150, true) == OK and resumed.vault() == 150 and resumed.balance() == 90, "Deposit")
	_check(resumed.transfer(tx, 150, true) == OK and resumed.history().size() == 2, "Idempotent deposit")
	_check(resumed.transfer(tx, 150, false) != OK and resumed.vault() == 150, "Transfer replay with changed direction")
	_check(local.open("first", "solo", folder) == OK and local.transfer(tx, 150, true) == OK, "Retry after restart")
	_check(local.next_transaction_id() != tx and local.vault() == 150 and local.balance() == 90, "Sequence survives restart")
	_check(local.checkpoint().id == "encore" and local.has_contact("niko"), "Transfer preserves progress")
	var other := Store.new()
	_check(other.open("first", "visitor", folder) == OK and other.balance() == 0 and other.vault() == 150
			and other.completed("side_b") and other.has_contact("niko"), "Member wallet and crew progress")
	_check(other.transfer(tx, 150, true) != OK and other.complete_job("side_b", 240, "niko") != OK, "Wrong member replay")
	var debit := other.next_transaction_id()
	_check(other.transfer(debit, 50, false) == OK and other.transfer(debit, 50, false) == OK and
			other.vault() == 100 and other.balance() == 50, "Idempotent withdrawal")
	_check(other.open("second", "visitor", folder) == OK and other.balance() == 0 and other.vault() == 0
			and not other.has_contact("niko") and not other.completed("side_b") and other.checkpoint().is_empty(),
			"Another campaign is isolated")
	_check(local.open("first", "solo", folder) == OK and local.balance() == 90 and local.vault() == 100, "Personal share retained")
	_check(local.complete_job("encore", 160) == OK and local.balance() == 250 and local.history().size() == 4, "Second reward")
	for i in 12:
		_check(local.transfer(local.next_transaction_id(), 1, i % 2 == 0) == OK, "Bank transfer %d" % i)
	var log := local.history()
	_check(log.size() == Store.HISTORY_SIZE and log[0].kind == "withdraw", "Recent history only")
	log[0].amount = 9999
	_check(local.history()[0].amount == 1 and local.transfer(tx, 150, true) == OK and local.balance() == 250
			and local.vault() == 100, "Independent history and long-lived receipts")


func _failures() -> void:
	var store := Store.new()
	for id in ["", "../first", "name/file", "a\\b", "slot.1", "test\n", "a".repeat(65)]:
		_check(store.open(id, "solo", folder) != OK and not store.ready, "Invalid campaign ID")
	_check(store.open("bad", "/save", folder) != OK and store.save_checkpoint({}) != OK, "Invalid member ID")
	_check(store.open("valid", "solo", folder) == OK, "Reopen valid campaign")
	_check(store.save_checkpoint({"bad": Vector3.ZERO}) != OK and store.save_checkpoint({"bad": INF}) != OK
			and store.save_checkpoint({"bad": "x".repeat(16385)}) != OK, "Only finite bounded JSON")
	_check(store.complete_job("", 10) != OK and store.complete_job("night", -1) != OK
			and store.complete_job("night", 1.5) != OK and store.complete_job("night", 10, "../") != OK, "Invalid awards")
	_check(store.transfer("n", -50, false) != OK and store.transfer("n", 0, true) != OK
			and store.transfer("n", 1.25, true) != OK, "Invalid transfers")
	_check(store.transfer("n", 1, true) != OK and store.transfer("n", 1, false) != OK
			and store.history().is_empty(), "No overdraft")
	# A regular file in place of the save directory makes every write fail.
	var blocked := folder.path_join("file")
	_write(blocked, "keep")
	_check(store.open("bad", "solo", blocked) == OK, "Open in-memory state before first write")
	_check(store.complete_job("side_b", 240, "niko") != OK and not store.last_error.is_empty()
			and not store.completed("side_b") and not store.has_contact("niko") and store.balance() == 0
			and FileAccess.get_file_as_string(blocked) == "keep", "Failed write leaves no in-memory or disk payout")


static func _write(path: String, raw: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(raw)
	file.close()


func _recovery() -> void:
	var path := folder.path_join("slot-rescue.json")
	var store := Store.new()
	_check(store.open("rescue", "solo", folder) == OK and store.complete_job("side_b", 240, "niko") == OK
			and store.transfer("vault_77", 75, true) == OK, "Successful save")
	var original := FileAccess.get_file_as_string(path)
	_check(original == FileAccess.get_file_as_string(path + ".bak"), "Mirror preserves latest transaction")
	_write(path, "{")
	_check(store.open("rescue", "solo", folder) == OK and store.recovered and store.vault() == 75
			and store.balance() == 165 and store.has_contact("niko"), "Recover interrupted save")
	_check(store.transfer("vault_77", 75, true) == OK and store.vault() == 75, "Retry after recovery")
	_check(store.save_checkpoint({"id": "encore", "step": 1}) == OK and not store.recovered, "Commit recovered state")
	_check(store.open("rescue", "solo", folder) == OK and not store.recovered and store.checkpoint().id == "encore",
			"Recovered state now primary")
	var payload: Dictionary = JSON.parse_string(original)
	payload.version = 2
	_write(path, JSON.stringify(payload))
	_check(store.open("rescue", "solo", folder) != OK and not store.ready, "Do not replace a future version from backup")
	payload.version = Store.VERSION
	payload.events.append(payload.events[0])
	_write(path, JSON.stringify(payload))
	_write(path + ".bak", "broken")
	var before := FileAccess.get_sha256(path)
	_check(store.open("rescue", "solo", folder) != OK and not store.ready and store.save_checkpoint({}) != OK
			and FileAccess.get_sha256(path) == before, "Corrupt saves cannot be silently reset")
	DirAccess.remove_absolute(path)
	_write(path + ".bak", original)
	_check(store.open("rescue", "solo", folder) == OK and store.recovered and store.balance() == 165, "Missing primary")


func _limits() -> void:
	var store := Store.new()
	_check(store.open("limit", "solo", folder) == OK and store.complete_job("large", Store.LIMIT) == OK, "Exact cap")
	_check(store.complete_job("excess", 1) != OK and store.balance() == Store.LIMIT, "Personal limit")
	_check(store.transfer("all", Store.LIMIT, true) == OK and store.balance() == 0, "Exact funds")
	_check(store.complete_job("rest", 120) == OK and store.transfer("extra", 1, true) != OK
			and store.balance() == 120 and store.vault() == Store.LIMIT, "Vault limit")
