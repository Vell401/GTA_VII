extends RefCounted

const Store := preload("res://scripts/game/campaign/store.gd")

var _store: Store


func _init(campaign: Store) -> void:
	_store = campaign


func subtitle() -> String:
	if not _store:
		return "Свободный план. Можно попробовать операции без списаний и сохранения."
	if not _store.ready:
		return "Личный счёт недоступен. " + _store.last_error
	return "При себе   %d $     ·     На счёте   %d $" % [_store.balance(), _store.bank_balance()]


func actions() -> Array:
	if _store and not _store.ready:
		return []
	var rows := [{"id": "statement", "label": "Выписка по счёту", "detail": "Последние операции"}]
	for deposit in [true, false]:
		var row := {"id": "bank_in" if deposit else "bank_out",
				"label": "Внести наличные" if deposit else "Снять наличные", "amount": true}
		if not _store:
			row.detail = "Демонстрация"
			row.confirm = "Пример операции. Деньги кампании не изменятся."
		else:
			var cash := _store.balance() if deposit else _store.bank_balance()
			var target := _store.bank_balance() if deposit else _store.balance()
			var limit := mini(cash, Store.LIMIT - target)
			row.receipt = _store.next_transaction_id("atm")
			row.detail = "Доступно %d $  ·  Без комиссии" % limit
			row.confirm = "На личный счёт без комиссии." if deposit else "С личного счёта без комиссии."
			if cash == 0:
				row.disabled = "Нет наличных" if deposit else "На счёте нет денег"
			elif limit == 0:
				row.disabled = "Достигнут лимит получателя"
		rows.append(row)
	return rows


func perform(action: Dictionary, amount: int) -> Dictionary:
	if _store and not _store.ready:
		return _reply("Кампания недоступна.", false)
	if action.id == "statement":
		return _statement()
	if action.id not in ["bank_in", "bank_out"] or amount < 1 or amount > Store.LIMIT:
		return _reply("Введите целую сумму больше нуля.", false)
	var deposit: bool = action.id == "bank_in"
	if not _store:
		var text := "Из кошелька на счёт" if deposit else "Со счёта в кошелёк"
		return _reply("Пример. %s — %d $. Деньги кампании не изменились." % [text, amount])
	var receipt: String = action.get("receipt", "")
	var known := _store.has_transaction(receipt)
	if _store.bank_transfer(receipt, amount, deposit) != OK:
		return _reply(_store.last_error, false)
	if known:
		return _reply("Операция уже выполнена.")
	var text := "Зачислено на счёт %d $." if deposit else "Выдано наличными %d $."
	return _reply(text % amount + (" " + _store.last_error if not _store.last_error.is_empty() else ""))


func _statement() -> Dictionary:
	if not _store:
		return _reply("В режиме «Играть» здесь видны внесения и снятия по личному счёту.")
	var history := _store.bank_history()
	if history.is_empty():
		return _reply("Операций пока нет. За дела и подработки платят наличными.")
	var lines := PackedStringArray()
	for item in history:
		lines.append(("Внесение     +%d $" if item.kind == "bank_in" else "Снятие     −%d $") % item.amount)
	return _reply("\n".join(lines))


static func _reply(text: String, ok := true) -> Dictionary:
	return {"message": text, "stay": true, "ok": ok}
