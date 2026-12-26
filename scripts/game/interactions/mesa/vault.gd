extends RefCounted

## The journal and the physical lid share the same family account and
## replay-safe transfer API. A plan preview never opens or writes a slot.
const Store := preload("res://scripts/game/campaign/store.gd")
var _store: Store


func _init(store: Store) -> void:
	_store = store


func subtitle() -> String:
	if not _store:
		return "Свободный план. Переводы можно попробовать без записи в кампанию."
	if not _store.ready:
		return "Сейф недоступен. " + _store.last_error
	return "При себе   %d $     ·     В сейфе   %d $" % [_store.balance(), _store.vault()]


func actions() -> Array:
	if _store and not _store.ready:
		return []
	var rows := []
	for deposit in [true, false]:
		var row := {"id": "deposit" if deposit else "withdraw", "amount": true,
				"label": "Внести в сейф" if deposit else "Забрать из сейфа"}
		if _store:
			var source := _store.balance() if deposit else _store.vault()
			var target := _store.vault() if deposit else _store.balance()
			var limit := mini(source, Store.LIMIT - target)
			row.detail = "Доступно %d $" % limit
			row.confirm = "Из кошелька в семейный сейф." if deposit else "Из семейного сейфа в кошелёк."
			row.receipt = _store.next_transaction_id()
			if source <= 0:
				row.disabled = "Нет наличных" if deposit else "Сейф пуст"
			elif limit <= 0:
				row.disabled = "Достигнут лимит получателя"
		else:
			row.confirm = "Пробный перевод. Деньги кампании не изменятся."
			row.detail = "Демонстрация"
		rows.append(row)
	return rows


func transfer(action: Dictionary, amount: int) -> Dictionary:
	if action.id not in ["deposit", "withdraw"] or amount < 1 or amount > Store.LIMIT:
		return _reply("Укажите положительную целую сумму.", false)
	var deposit: bool = action.id == "deposit"
	var label := "Внесено в сейф" if deposit else "Получено из сейфа"
	if not _store:
		return _reply("Пример. %s %d $. Деньги кампании не изменились." % [label, amount])
	var receipt: String = action.get("receipt", "")
	if not _store.ready or receipt.is_empty():
		return _reply("Сейф недоступен.", false)
	var duplicate := _store.has_transaction(receipt)
	if _store.transfer(receipt, amount, deposit) != OK:
		return _reply(_store.last_error, false)
	if duplicate:
		return _reply("Этот перевод уже выполнен.")
	var note := "" if _store.last_error.is_empty() else " " + _store.last_error
	return _reply("%s %d $." % [label, amount] + note)


static func _reply(message: String, ok := true) -> Dictionary:
	return {"message": message, "ok": ok, "stay": true}
