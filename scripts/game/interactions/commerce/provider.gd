extends RefCounted

signal work_changed

const Street := preload("res://scripts/game/interactions/street_objects.gd")
const Frontages := preload("res://scripts/game/interactions/commerce/frontages.gd")
const Terminal := preload("res://scripts/game/interactions/commerce/terminal.gd")
const Banking := preload("res://scripts/game/interactions/commerce/banking.gd")
const Equipment := preload("res://scripts/game/interactions/commerce/equipment.gd")
const Board := preload("res://scripts/game/interactions/commerce/work/board.gd")
const Talk := preload("res://scripts/game/interactions/neighbours/shop_talk.gd")
const Hosts := preload("res://scripts/game/interactions/shops/hosts.gd")
const Store := preload("res://scripts/game/campaign/store.gd")
const Goods := Store.Goods

var _store: Store
var _bank: Banking
var _equipment: Equipment
var _work: Board
var _talk: Talk
var _hosts: Hosts
var _hub: WeakRef
var _player: CharacterBody3D
var _demo := Goods.empty_bag()
var _demo_serial := 1


func setup(session, hub) -> void:
	_hub = weakref(hub)
	_player = session.player
	_store = session.outing.store if session.outing else null
	_bank = Banking.new(_store)
	_equipment = Equipment.new(session)
	var items := Street.for_plan(session.district.plan, Frontages.DOORS.keys())
	for item in items:
		hub.add_target(self, Frontages.shop(item))
	var atm := Terminal.install(session.district, items, session.district.home.origin)
	if not atm.is_empty():
		hub.add_target(self, atm)
	_equipment.restore(_bag())
	var shops: Array[Dictionary] = hub.targets("Магазин")
	_work = Board.new(session, shops, _store)
	_talk = Talk.new(session, hub)
	_hosts = Hosts.new()
	_hosts.mount(session.district, session.player, shops)


func work_places() -> Array[Dictionary]:
	return _work.places()


func keepsakes() -> Dictionary:
	return _work.keepsakes()


func advance(delta: float) -> void:
	var update := _work.advance(delta)
	if update.is_empty():
		return
	if update.get("work_changed", false):
		work_changed.emit()
	_hub.get_ref().prompt.answer(update, {"id": "delivery", "title": "Доставка"})


func cargo_hint(car: Board.Van.Car) -> String:
	match cargo_quick(car):
		"cargo.load": return "Погрузить коробку"
		"cargo.unload": return "Выгрузить коробку"
	return ""


func cargo_quick(car: Board.Van.Car) -> String:
	return _work.cargo_quick(car)


func cargo_action(target: Dictionary) -> Dictionary:
	return _work.cargo_action(target)


func cargo_inspection(car: Board.Van.Car) -> Dictionary:
	return _work.cargo_inspection(car)


func cargo_perform(target: Dictionary, action: Dictionary) -> Dictionary:
	var result := _work.cargo_perform(target, action)
	if result.get("work_changed", false):
		work_changed.emit()
	return result


func taxi_prompt(target: Dictionary) -> void:
	_work.taxi_prompt(target)


func taxi_action(car: Board.Van.Car) -> Dictionary:
	return _work.taxi_action(car)


func taxi_perform(car: Board.Van.Car, action: Dictionary) -> Dictionary:
	var result := _work.taxi_perform(car, action)
	if result.get("work_changed", false):
		work_changed.emit()
	return result


func nearby(feet: Vector3) -> Array:
	return _work.nearby(feet)


func inventory_target() -> Dictionary:
	return {"id": "inventory", "kind": "Инвентарь", "title": "Рюкзак", "hint": "Открыть рюкзак"}


func in_submenu() -> bool:
	return _equipment.reading


func _bag() -> Dictionary:
	return _store.bag() if _store else _demo


func _receipt(prefix: String) -> String:
	return _store.next_transaction_id(prefix) if _store else "%s_%d" % [prefix, _demo_serial]


func _used(receipt: String, prefix: String) -> bool:
	if not receipt.begins_with(prefix + "_"):
		return true
	return _store.has_transaction(receipt) if _store else receipt != _receipt(prefix)


func subtitle(target: Dictionary) -> String:
	if target.kind == "Банкомат":
		return _bank.subtitle()
	if _store and not _store.ready:
		return "Кампания недоступна. " + _store.last_error
	if _equipment.reading:
		return "Путеводитель · Ближайший адрес каждой лавки"
	if target.kind == "Фотозадание":
		return "Расположите вывеску в центре кадра."
	var line := "При себе   %d $" % _store.balance() if _store else "Свободный план · Всё бесплатно"
	if _player.sprint_bonus_left > 0:
		line += "\nБег на 10%% быстрее · ещё %d с" % ceili(_player.sprint_bonus_left)
	if target.id == "inventory":
		var note := _work.inventory_note()
		if not note.is_empty():
			line += "\n" + note
		elif _bag().owned.is_empty():
			line += "\nЗдесь появятся вещи из магазинов."
	elif target.kind == "Магазин":
		line += _talk.remark(target)
	return line


func actions(target: Dictionary) -> Array:
	if _store and not _store.ready:
		return []
	if target.kind == "Банкомат":
		return _bank.actions()
	var bag := _bag()
	if target.id == "inventory":
		var rows := _equipment.actions(bag)
		for row: Dictionary in rows:
			if row.id == "save":
				row.receipt = _receipt("outfit")
		if not in_submenu():
			rows.append_array(_work.inventory_actions())
		return rows
	var shift := _work.counter_action(target)
	if target.kind == "Фотозадание":
		return [] if shift.is_empty() else [shift]
	var rows := []
	for product: String in Goods.STOCK.get(target.model, []):
		rows.append(_offer(target.model, product, bag))
	if target.model in ["sienna_tailor", "sunset_laundrette"]:
		rows.append({"id": "fit", "label": "Примерить другой комплект", "detail": "Бесплатно · C сменить одежду"})
		if _store and _equipment.has_fitting_room():
			rows.append({"id": "atelier", "label": "Открыть примерочную", "detail": "Гардероб · K"})
	if Goods.sold_by(target.model, "binoculars"):
		rows.append({"id": "look", "label": "Посмотреть в бинокль", "detail": "Пробный осмотр на 15 секунд"})
	if not shift.is_empty():
		if shift.id == "work.start":
			rows.append(shift)
		else:
			rows.push_front(shift)
	var tip := _talk.tip(target)
	if not tip.is_empty():
		rows.append(tip)
	return rows


func _offer(shop: String, product: String, bag: Dictionary) -> Dictionary:
	var spec: Dictionary = Goods.PRODUCTS[product]
	var row := {"id": product, "shop": shop, "label": spec.title, "receipt": _receipt("shop"),
			"detail": spec.get("detail", ""), "price": spec.price if _store else 0}
	if spec.has("seconds"):
		row.detail = "Бег на 10%% быстрее · %d с" % spec.seconds
	if row.price:
		row.confirm = "Оплата наличными. " + row.detail
	if bag.owned.has(product):
		row.disabled = "Уже в рюкзаке · I открыть"
	elif product == "sample" and bag.samples.has(shop):
		row.disabled = "Вы уже пробовали здесь"
	elif product == "single" and _store and not _store.completed("side_b"):
		row.disabled = "После дела «Сторона Б»"
	elif _store and row.price > _store.balance():
		row.disabled = "Не хватает %d $ наличными" % (row.price - _store.balance())
	elif spec.has("seconds") and _player.sprint_bonus_left >= spec.seconds:
		row.disabled = "Сейчас уже действует более долгий бонус"
	elif spec.has("seconds") and _player.sprint_bonus_left > 0:
		row.confirm = row.get("confirm", row.detail) + "\nЗаменить текущий бонус?"
	return row


func perform(target: Dictionary, action: Dictionary, amount: int) -> Dictionary:
	if _store and not _store.ready:
		return _fail("Кампания недоступна.")
	if target.kind == "Банкомат":
		return _bank.perform(action, amount)
	if action.id.begins_with("work."):
		var result := _work.perform(target, action)
		if result.get("work_changed", false):
			work_changed.emit()
		return result
	if target.id == "inventory":
		if action.id == "save":
			return _save_outfit(action)
		return _equipment.use(action, _bag())
	if target.model in ["sienna_tailor", "sunset_laundrette"]:
		if _store and action.id == "atelier" and _equipment.has_fitting_room():
			return _equipment.open_fitting_room()
		if action.id == "fit":
			_player.set_outfit((_player.get_outfit() + 1) % Equipment.OUTFIT_COUNT)
			return {"message": "Вы сменили комплект. Нажмите C, чтобы примерить следующий."}
	if action.id == "look" and Goods.sold_by(target.model, "binoculars"):
		return _equipment.look()
	if action.id == "neighbour.tip" and target.kind == "Магазин":
		return _talk.send(target, action)
	var sale := _purchase(target.model, action)
	if sale.ok:
		_hosts.sold(target)
		if action.id == "bouquet":
			_talk.sold(target)
		elif action.id in ["coffee", "juice", "lemonade", "water", "shake"]:
			_player._avatar.sip(has_mug())
	return sale


func _purchase(shop: String, action: Dictionary) -> Dictionary:
	var product: String = action.id
	if not Goods.sold_by(shop, product) or action.get("shop") != shop:
		return _fail("В этом магазине такого товара нет.")
	var row := _offer(shop, product, _bag())
	if row.has("disabled"):
		return _fail(row.disabled)
	var receipt: String = action.get("receipt", "")
	if _used(receipt, "shop") or row.price != action.get("price"):
		return _fail("Выберите товар заново.")
	if _store:
		if _store.purchase(receipt, shop, product) != OK:
			return _fail(_store.last_error)
	else:
		_demo_serial += 1
		if Goods.carry(product):
			_demo.owned[product] = true
	# Deliver effects only after the receipt is durable. A cancelled order
	# or a failed write cannot grant a free boost or change the wardrobe.
	var spec: Dictionary = Goods.PRODUCTS[product]
	var message := "Вещь в рюкзаке. Откройте его клавишей I."
	if spec.has("seconds"):
		_player.sprint_bonus_left = spec.seconds
		message = row.detail + "."
	if row.price:
		message += " Осталось %d $." % _store.balance()
	return _success(spec.title, message)


func _save_outfit(action: Dictionary) -> Dictionary:
	var index: int = _player.get_outfit()
	var receipt: String = action.get("receipt", "")
	if not _bag().owned.has("wardrobe") or _used(receipt, "outfit"):
		return _fail("Чехол недоступен.")
	var style := _equipment.style()
	if _store:
		if _store.remember_outfit(receipt, index, style) != OK:
			return _fail(_store.last_error)
	else:
		_demo_serial += 1
		_demo.outfit = index
		_demo.style = style
	var note := "Вы начнёте следующий выезд в этом комплекте." if _store else "Комплект сохранён до выхода с плана."
	return _success("Любимый комплект", note)


func back(_target: Dictionary) -> bool:
	var reading := _equipment.reading
	_equipment.reading = false
	return reading


func opened(target: Dictionary) -> void:
	_hosts.opened(target)


func closed(target: Dictionary) -> void:
	_hosts.closed(target)
	_equipment.reading = false


func has_bouquet() -> bool:
	return _bag().owned.has("bouquet")


func has_mug() -> bool:
	return _bag().owned.has("mug")


func gift_receipt() -> String:
	return _receipt("gift")


func give_bouquet(receipt: String, person_id: String) -> Dictionary:
	if _used(receipt, "gift") or not has_bouquet() or person_id.is_empty():
		return _fail("В рюкзаке нет букета для подарка.")
	if _store:
		if _store.give_bouquet(receipt, person_id) != OK:
			return _fail(_store.last_error)
	else:
		_demo_serial += 1
		_demo.owned.erase("bouquet")
	return _success("Bayglass", "Букет вручён.")


func _success(title: String, message: String) -> Dictionary:
	if _store and not _store.last_error.is_empty():
		message += " " + _store.last_error
	return {"ok": true, "title": title, "message": message}


static func _fail(text: String) -> Dictionary:
	return {"ok": false, "message": text, "stay": true}
