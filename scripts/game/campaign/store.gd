extends RefCounted

## One file per campaign. Receipts are the only source of balances, completed
## jobs and contacts. Checkpoints never contain money or modify the city plan.
const VERSION := 1
const FORMAT := "luma-bay-campaign"
const LIMIT := 1_000_000_000
const MAX_BYTES := 2 * 1024 * 1024
const HISTORY_SIZE := 8
const Goods := preload("res://scripts/game/campaign/goods.gd")
const Shifts := preload("res://scripts/game/campaign/shifts.gd")

var ready := false
var recovered := false
var last_error := ""
var _campaign: String
var _member: String
var _path: String
var _stamp: String
var _book := {}
var _restored_ride := ""


static func _id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 64:
		return false
	for c in value:
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789_-":
			return false
	return true


static func _json(value: Variant, depth := 0) -> bool:
	if depth > 12:
		return false
	match typeof(value):
		TYPE_DICTIONARY, TYPE_ARRAY:
			for k in value:
				if value is Dictionary and not k is String:
					return false
				if not _json(value[k] if value is Dictionary else k, depth + 1):
					return false
			return true
		TYPE_INT, TYPE_FLOAT:
			return is_finite(value) and absf(value) <= 9007199254740991.0
		_:
			return value == null or value is String or value is bool


func _error(code: Error, message: String) -> Error:
	last_error = message
	return code


func open(campaign_id := "marea", member_id := "solo", directory := "user://campaigns") -> Error:
	ready = false
	recovered = false
	last_error = ""
	_book = {}
	if not _id(campaign_id) or not _id(member_id) or not directory.is_absolute_path():
		return _error(ERR_INVALID_PARAMETER, "Проверьте имя кампании, игрока и папку.")
	_campaign = campaign_id
	_member = member_id
	_path = directory.path_join("slot-" + campaign_id + ".json")
	_stamp = _fingerprint(_path)
	if _stamp.is_empty() and not FileAccess.file_exists(_path + ".bak"):
		_book = _replay([], {})
	else:
		_book = _read(_path)
		if _book.is_empty() and last_error.is_empty():
			_book = _read(_path + ".bak")
			recovered = not _book.is_empty()
		if _book.is_empty():
			return _error(ERR_FILE_CORRUPT, last_error if not last_error.is_empty() else
					"Не удалось прочитать кампанию и резервную копию. Файлы сохранены.")
	ready = true
	# The saved order survives, but its passenger and vehicle do not.
	_restored_ride = shift_state().active.get("ride", "")
	return OK


func balance() -> int:
	return _book.wallets.get(_member, 0) if ready else 0


func bank_balance() -> int:
	return _book.accounts.get(_member, 0) if ready else 0


func vault() -> int:
	return _book.vault if ready else 0


func bag() -> Dictionary:
	if not ready or not _book.bags.has(_member):
		return Goods.empty_bag()
	return _book.bags[_member].duplicate(true)


func shift_state() -> Dictionary:
	if not ready or not _book.shifts.has(_member):
		return Shifts.fresh()
	return _book.shifts[_member].duplicate(true)


func completed(job_id: String) -> bool:
	return ready and _book.jobs.has(job_id)


func has_contact(contact_id: String) -> bool:
	return ready and _book.contacts.has(contact_id)


func checkpoint() -> Dictionary:
	return _book.checkpoint.duplicate(true) if ready else {}


func history(personal_only := false) -> Array[Dictionary]:
	return _recent(personal_only, false)


## A gift remains a shared memory after its receipt leaves the journal's
## short list. Only a personal purchase can supply the one carried bouquet.
func bouquet_recipients() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	if not ready:
		return result
	var source := ""
	for event: Dictionary in _book.events:
		if event.member != _member:
			continue
		if event.kind == "purchase" and event.product == "bouquet":
			source = event.shop
		elif event.kind == "gift":
			result[event.recipient] = source
			source = ""
	return result


func bank_history() -> Array[Dictionary]:
	return _recent(true, true)


func _recent(personal_only: bool, bank_only: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not ready:
		return result
	for i in range(_book.events.size() - 1, -1, -1):
		var item: Dictionary = _book.events[i]
		if personal_only and item.member != _member:
			continue
		if bank_only and item.kind not in ["bank_in", "bank_out"]:
			continue
		result.append(item.duplicate(true))
		if result.size() == HISTORY_SIZE:
			break
	return result


func has_transaction(transaction_id: String) -> bool:
	return ready and _book.operations.has(transaction_id)


## Capture one ID when offering an action. A shift may span many other
## payments, so give it a distinct prefix and reuse its ID on delivery.
func next_transaction_id(prefix := "vault") -> String:
	if not ready or not _id(prefix) or prefix.length() > 48:
		return ""
	var serial: int = _book.events.size() + 1
	while has_transaction("%s_%d" % [prefix, serial]):
		serial += 1
	return "%s_%d" % [prefix, serial]


func save_checkpoint(data: Dictionary) -> Error:
	if not _json(data) or JSON.stringify(data).to_utf8_buffer().size() > 16384:
		return _error(ERR_INVALID_DATA, "Некорректная контрольная точка задания.")
	return _commit(data)


func complete_job(job_id: String, reward: Variant, contact_id := "") -> Error:
	if not _id(job_id) or (not contact_id.is_empty() and not _id(contact_id)) or not reward is int:
		return _error(ERR_INVALID_PARAMETER, "Проверьте задание и награду.")
	return _commit({}, {"kind": "reward", "id": job_id, "member": _member, "amount": reward, "contact": contact_id})


func transfer(transaction_id: String, amount: Variant, to_vault: bool) -> Error:
	return _move_cash(transaction_id, amount, "deposit" if to_vault else "withdraw")


func bank_transfer(transaction_id: String, amount: Variant, to_bank: bool) -> Error:
	return _move_cash(transaction_id, amount, "bank_in" if to_bank else "bank_out")


func _move_cash(transaction_id: String, amount: Variant, kind: String) -> Error:
	if not _id(transaction_id) or not amount is int:
		return _error(ERR_INVALID_PARAMETER, "Для перевода нужна целая сумма и номер операции.")
	return _commit(checkpoint(), {"kind": kind, "id": transaction_id, "member": _member, "amount": amount})


func start_shift(transaction_id: String, work: String, stops: Array) -> Error:
	return _shift(Shifts.start(transaction_id, work, stops))


func visit_shift(order: String, address_id: String) -> Error:
	return _shift(Shifts.visit(order, address_id))


func cancel_shift(order: String) -> Error:
	return _shift(Shifts.cancel(order))


func _shift(event: Dictionary) -> Error:
	if not _id(event.id):
		return _error(ERR_INVALID_PARAMETER, "Неизвестный номер заказа.")
	event.member = _member
	return _commit(checkpoint(), event)


func move_cargo(transaction_id: String, kind: String, order: Dictionary, vehicle: String,
		at := "", metres := 0) -> Error:
	if kind not in Shifts.CARGO or not _id(order.get("id")) or not order.get("load") is String or not _id(vehicle):
		return _error(ERR_INVALID_PARAMETER, "Проверьте номер заказа и автомобиль.")
	return _shift(Shifts.cargo(kind, transaction_id, order, vehicle, at, metres))


static func _taxi_order(order: Dictionary) -> bool:
	return order.get("work") == Shifts.TAXI and _id(order.get("id")) \
			and order.get("ride") is String and order.get("reward") is int


func board_taxi(transaction_id: String, order: Dictionary, vehicle: String, at: String) -> Error:
	if not _taxi_order(order):
		return _error(ERR_INVALID_PARAMETER, "Проверьте заказ Sunline.")
	return _shift(Shifts.board_taxi(transaction_id, order, vehicle, at))


func pay_taxi(order: Dictionary, vehicle: String, at: String, metres: Variant) -> Error:
	if not _taxi_order(order) or not metres is int:
		return _error(ERR_INVALID_PARAMETER, "Проверьте заказ и пройденный путь Sunline.")
	if not _restored_ride.is_empty() and order.ride == _restored_ride:
		return _error(ERR_INVALID_DATA, "Заберите пассажира на месте посадки ещё раз.")
	return _shift(Shifts.taxi_payment(order, vehicle, at, metres))


func pay_shift(transaction_id: String, work_id: String, reward: Variant, tip := 0) -> Error:
	if not _id(transaction_id) or not _id(work_id) or not reward is int:
		return _error(ERR_INVALID_PARAMETER, "Проверьте подработку, номер смены и оплату.")
	var event := {"kind": "shift", "id": transaction_id, "work": work_id, "member": _member, "amount": reward}
	if work_id == Shifts.FLOWERS:
		event.tip = tip
	return _commit(checkpoint(), event)


func purchase(transaction_id: String, shop: String, product: String) -> Error:
	if not _id(transaction_id) or not Goods.sold_by(shop, product):
		return _error(ERR_INVALID_PARAMETER, "Товара нет в этом магазине.")
	var price: int = Goods.PRODUCTS[product].price
	return _commit(checkpoint(), {"kind": "purchase", "id": transaction_id, "member": _member,
			"amount": price, "shop": shop, "product": product})


func remember_outfit(transaction_id: String, index: int, style := {}) -> Error:
	if not _id(transaction_id) or index < 0 or index > 2:
		return _error(ERR_INVALID_PARAMETER, "Неизвестный комплект одежды.")
	var event := {"kind": "outfit", "id": transaction_id, "member": _member, "amount": 0, "outfit": index}
	if not style.is_empty():
		event.style = style.duplicate()
	return _commit(checkpoint(), event)


func give_bouquet(transaction_id: String, recipient: String) -> Error:
	if not _id(transaction_id) or not _id(recipient):
		return _error(ERR_INVALID_PARAMETER, "Не удалось вручить букет.")
	return _commit(checkpoint(), {"kind": "gift", "id": transaction_id, "member": _member,
			"amount": 0, "recipient": recipient})


static func _valid_amount(kind: String, value: Variant) -> bool:
	if kind in Shifts.PROGRESS:
		return (value is int or value is float) and value == 0
	var minimum := 0 if kind in ["purchase", "outfit", "gift"] else 1
	return (value is int or value is float) and is_finite(value) and value >= minimum \
			and value <= LIMIT and floorf(value) == value


## Validate the full ledger including intermediate balances, rejecting
## duplicated receipts and withdrawals from an empty account.
static func _replay(events: Array, point: Dictionary) -> Dictionary:
	# Original version 1 slots contain only rewards and vault transfers.
	# Replay starts personal accounts at zero without rewriting the old file.
	var book := {"wallets": {}, "accounts": {}, "vault": 0, "events": events, "jobs": {},
			"contacts": {}, "operations": {}, "bags": {}, "shifts": {}, "reserved": {}, "checkpoint": point}
	for item: Variant in events:
		if not item is Dictionary or not _id(item.get("id")) or not _id(item.get("member")):
			return {}
		if not item.get("kind") is String or not _valid_amount(item.kind, item.get("amount")):
			return {}
		item.amount = int(item.amount)
		var wallet: int = book.wallets.get(item.member, 0)
		# Story receipts use a job ID. All other operations share one ID space.
		var known: Dictionary = book.jobs if item.kind == "reward" else book.operations
		if known.has(item.id):
			return {}
		if item.kind != "reward" and book.reserved.has(item.id) and item.kind != book.reserved[item.id]:
			return {}
		known[item.id] = item
		match item.get("kind"):
			"reward":
				var contact: Variant = item.get("contact")
				if not contact is String or (contact != "" and not _id(contact)):
					return {}
				if not contact.is_empty():
					book.contacts[contact] = true
				wallet += item.amount
			_ when item.kind == "shift" or item.kind in Shifts.PROGRESS:
				if not _replay_shift(book, item):
					return {}
				wallet += item.amount
			"purchase", "outfit", "gift":
				if item.kind == "gift" and not _id(item.get("recipient")):
					return {}
				if not book.bags.has(item.member):
					book.bags[item.member] = Goods.empty_bag()
				if not Goods.apply(item, book.bags[item.member]):
					return {}
				wallet -= item.amount
			"deposit", "withdraw", "bank_in", "bank_out":
				var delta: int = item.amount if item.kind in ["deposit", "bank_in"] else -item.amount
				wallet -= delta
				if item.kind in ["deposit", "withdraw"]:
					book.vault += delta
				else:
					var account: int = book.accounts.get(item.member, 0) + delta
					if account < 0 or account > LIMIT:
						return {}
					book.accounts[item.member] = account
			_:
				return {}
		if wallet < 0 or wallet > LIMIT or book.vault < 0 or book.vault > LIMIT:
			return {}
		book.wallets[item.member] = wallet
	return book


static func _replay_shift(book: Dictionary, event: Dictionary) -> bool:
	if event.kind in Shifts.CARGO and not _id(event.get("vehicle")):
		return false
	if event.kind == "shift":
		if not _id(event.get("work")):
			return false
		if not Shifts.TITLES.has(event.work):
			# Other kinds of work may have their own acceptance rules.
			return not book.reserved.has(event.id)
	if event.kind == Shifts.OPEN:
		# A cash transfer must never claim a pending order's future receipt.
		for prefix: String in Shifts.RECEIPTS:
			var id := prefix + str(event.id)
			if book.operations.has(id):
				return false
			book.reserved[id] = Shifts.RECEIPTS[prefix]
	if not book.shifts.has(event.member):
		book.shifts[event.member] = Shifts.fresh()
	return Shifts.apply(book.shifts[event.member], event)


func _commit(point: Dictionary, event := {}) -> Error:
	last_error = ""
	if not ready:
		return _error(ERR_UNCONFIGURED, "Кампания недоступна.")
	if _fingerprint(_path) != _stamp:
		return _error(ERR_BUSY, "Сохранение изменилось. Откройте кампанию заново.")
	var events: Array = _book.events.duplicate()
	if not event.is_empty():
		var known: Dictionary = _book.jobs if event.kind == "reward" else _book.operations
		if known.has(event.id):
			# Earlier rewards must not clear a newer task on retry.
			if known[event.id] == event:
				return OK
			return _error(ERR_ALREADY_EXISTS, "Этот номер уже занят другой операцией.")
		if not _valid_amount(event.kind, event.amount):
			return _error(ERR_INVALID_PARAMETER, "Сумма вне допустимого диапазона.")
		events.append(event)
	elif _book.checkpoint == point:
		return OK
	var pending := _replay(events, point.duplicate(true))
	if pending.is_empty():
		if event.get("kind") in Shifts.PROGRESS or event.get("work") == Shifts.TAXI:
			return _error(ERR_INVALID_DATA, "Заказ уже изменился. Проверьте задание в рюкзаке.")
		if event.get("kind") in ["purchase", "gift", "outfit"]:
			return _error(ERR_INVALID_DATA, "Проверьте наличные и вещи в рюкзаке.")
		return _error(ERR_INVALID_DATA, "Недостаточно денег или превышен лимит счёта.")
	var payload := {"format": FORMAT, "version": VERSION, "campaign": _campaign,
			"events": events, "checkpoint": point}
	var bytes := JSON.stringify(payload, "", true, true).to_utf8_buffer()
	if bytes.size() > MAX_BYTES:
		return _error(ERR_OUT_OF_MEMORY, "Сохранение превышает допустимый размер.")
	var err := DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	if err == OK:
		err = _replace(_path, bytes)
	if err != OK:
		return _error(err, "Не удалось записать кампанию. Проверьте папку и место на диске.")
	# Publish only after the validated file is on disk. A failing mirror
	# cannot roll back a completed payment, so report it separately.
	_book = pending
	_stamp = _fingerprint(_path)
	recovered = false
	if _replace(_path + ".bak", bytes) != OK:
		last_error = "Кампания записана. Не удалось обновить резервную копию."
	return OK


static func _fingerprint(path: String) -> String:
	if DirAccess.dir_exists_absolute(path):
		return "directory"
	if not FileAccess.file_exists(path):
		return ""
	var stamp := FileAccess.get_sha256(path)
	return stamp if not stamp.is_empty() else "unreadable"


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if data.get("format") != FORMAT or data.get("campaign") != _campaign:
		return {}
	if data.get("version") != VERSION:
		last_error = "Версия кампании не поддерживается. Файлы сохранены."
		return {}
	if not data.get("events") is Array or not data.get("checkpoint") is Dictionary or not _json(data.checkpoint):
		return {}
	return _replay(data.events, data.checkpoint)


static func _replace(path: String, bytes: PackedByteArray) -> Error:
	var temporary := "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK and FileAccess.get_file_as_bytes(temporary) != bytes:
		error = ERR_FILE_CORRUPT
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return error
