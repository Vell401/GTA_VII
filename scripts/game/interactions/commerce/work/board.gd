extends RefCounted

## Orders are taken at a real counter, never from the map or the backpack.
## Only the campaign store records progress. A plan uses the same steps in
## memory and awards no cash. Navigation belongs to the city map.
const Store := preload("res://scripts/game/campaign/store.gd")
const Shifts := Store.Shifts
const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Photo := Addresses.Photo
const COMPASS := ["к северу", "к северо-востоку", "к востоку", "к юго-востоку",
		"к югу", "к юго-западу", "к западу", "к северо-западу"]

var _host: Node
var _store: Store
var _routes: Addresses
var _state := Shifts.fresh()
var _places: Array[Dictionary] = []
var _camera: Photo
var _photo_target := {}


func _init(session: Node, shops: Array[Dictionary], campaign: Store) -> void:
	_host = session
	_store = campaign
	_routes = Addresses.new(shops)
	_refresh()


func places() -> Array[Dictionary]:
	return _places.duplicate(true)


func nearby(feet: Vector3) -> Array:
	if not _photo_target.is_empty() and feet.distance_squared_to(_photo_target.point) < 64:
		return [_photo_target]
	return []


func _refresh() -> void:
	if is_instance_valid(_camera):
		_camera.hide()
		_camera.queue_free()
		_camera = null
	_photo_target = {}
	_places.clear()
	if _store:
		if not _store.ready:
			return
		_state = _store.shift_state()
	var order: Dictionary = _state.active
	if order.is_empty():
		for offer in _routes.offers(_host.district.home.origin, _state):
			var shop := _routes.resolve(offer.stops[0])
			_places.append(_place(shop, offer, false))
		return
	var next := _routes.resolve(order.stops[order.step])
	if next.is_empty():
		return # Keep cancellation available for an address missing after a map edit.
	var marker := _place(next, order, true)
	if order.work == Shifts.PRESS and order.step == 1:
		var frame := _routes.frame(next)
		if frame.is_empty():
			return
		_camera = Photo.new(_host, frame)
		_host.ui._root.add_child(_camera)
		_photo_target = {"id": "photo." + order.id, "kind": "Фотозадание", "title": next.title,
				"hint": "Снять вывеску", "quick": "work.photo", "point": frame.point, "owner": next.owner,
				"custom_prompt": _camera, "preferred": true,
				"reach": 6.7, "front": frame.front, "approach": frame.approach}
		marker.viewfinder = true
		marker.approach = frame.approach
		marker.point = frame.aim
	_places.append(marker)


func _place(shop: Dictionary, order: Dictionary, active: bool) -> Dictionary:
	var title: String = Shifts.TITLES[order.work]
	return {"id": "work." + order.work, "work": order.work, "title": shop.title,
			"caption": _step(order) if active else title, "point": shop.point, "approach": shop.approach,
			"active": active, "number": order.number, "reward": order.reward if _store else 0}


static func _step(order: Dictionary) -> String:
	if order.work == Shifts.BREAKFAST:
		return "Забрать выпечку" if order.step == 1 else "Передать завтрак"
	return "Снять вывеску" if order.step == 1 else "Сдать фотозаметку"


func _directions(at: Vector3) -> String:
	var offset: Vector3 = at - _host.player.global_position
	var metres := roundi(Vector2(offset.x, offset.z).length())
	if absf(offset.y) > 2.5:
		var level := "выше" if offset.y > 0 else "ниже"
		return "%d м, на %d м %s" % [metres, roundi(absf(offset.y)), level]
	if metres <= 2:
		return "рядом с вами"
	return "%d м %s" % [metres, COMPASS[posmod(roundi(atan2(offset.x, -offset.z) * 8 / TAU), 8)]]


func _pay(order: Dictionary) -> String:
	return "Оплата %d $" % order.reward if _store else "Репетиция без оплаты"


func _destination() -> String:
	if _places.is_empty():
		return "Адрес недоступен. Заказ можно отменить в рюкзаке."
	var place := _places[0]
	return "%s · %s, %s." % [place.caption, place.title, _directions(place.approach)]


func inventory_note() -> String:
	if not _state.active.is_empty():
		return _destination()
	if not _places.is_empty():
		return "Подработки без взноса" if _store else "Пробные подработки"
	return ""


func inventory_actions() -> Array:
	var rows := []
	var order: Dictionary = _state.active
	if order.is_empty():
		for place in _places:
			rows.append({"id": "work.find." + place.work, "label": place.caption,
					"detail": "%s · %s" % [place.title, _directions(place.approach)]})
	else:
		rows.append({"id": "work.info", "label": "№%d · %s" % [order.number, Shifts.TITLES[order.work]],
				"detail": _pay(order) + " · Условия заказа", "order": order.id})
		rows.append({"id": "work.cancel", "label": "Отказаться от заказа", "order": order.id,
				"confirm": "Закрыть заказ №%d без оплаты? Сюжетное дело продолжится." % order.number})
	return rows


func _description(offer: Dictionary) -> String:
	var middle := _routes.resolve(offer.stops[1])
	var final := _routes.resolve(offer.stops[2])
	if middle.is_empty() or final.is_empty():
		return "Адрес недоступен."
	if offer.work == Shifts.BREAKFAST:
		return "Возьмите сок в Citrus, заберите выпечку в %s и доставьте завтрак в %s." % [middle.title, final.title]
	return "Снимите вывеску %s и вернитесь в %s за гонораром." % [middle.title, final.title]


func _order_id() -> String:
	return _store.next_transaction_id("order") if _store else "demo_%d" % (_state.number + 1)


func counter_action(target: Dictionary) -> Dictionary:
	var order: Dictionary = _state.active
	if order.is_empty():
		if target.get("model") != "citrus_market" and target.get("model") not in Shifts.PUBLISHERS:
			return {}
		var offer := _routes.proposal(_routes.at_target(target.id), _state)
		if offer.is_empty():
			return {}
		return {"id": "work.start", "label": Shifts.TITLES[offer.work],
				"detail": "Подработка · " + _pay(offer), "order": _order_id(), "stops": offer.stops,
				"confirm": "%s\n%s. Взять заказ №%d?" % [_description(offer), _pay(offer), offer.number]}
	if _places.is_empty():
		return {}
	var photo := not _photo_target.is_empty()
	var where := _photo_target if photo else _routes.resolve(order.stops[order.step])
	if where.get("id") != target.id:
		return {}
	var action := "work.photo" if photo else ("work.collect" if order.step == 1 else "work.finish")
	return {"id": action, "order": order.id, "label": _step(order),
			"detail": "№%d · %s" % [order.number, Shifts.TITLES[order.work]]}


func perform(target: Dictionary, action: Dictionary) -> Dictionary:
	var order: Dictionary = _state.active
	if target.id == "inventory":
		if order.is_empty():
			for place in _places:
				if action.id == "work.find." + place.work:
					var task := "Забрать заказ" if place.work == Shifts.BREAKFAST else "Взять задание фотографа"
					return {"message": "%s можно у входа в %s, %s. Нажмите E у прилавка." % [
							task, place.title, _directions(place.approach)], "stay": true}
		elif action.get("order") == order.id:
			if action.id == "work.info":
				return {"message": _description(order), "stay": true}
			if action.id == "work.cancel":
				return _commit(Shifts.cancel(order.id))
		return _error("Заказ уже изменился.")
	var expected := counter_action(target)
	if expected.get("id") != action.id or expected.get("order") != action.get("order"):
		return _error("Заказ уже изменился.")
	if action.id == "work.start":
		var offer := _routes.proposal(_routes.at_target(target.id), _state)
		if offer.is_empty() or offer.stops != action.get("stops"):
			return _error("Адрес изменился. Проверьте предложение ещё раз.")
		return _commit(Shifts.start(action.order, offer.work, offer.stops))
	if action.id == "work.photo" and not _camera.advice().is_empty():
		# The live viewfinder is already showing this advice. Never leave a
		# second, stale instruction on screen when the player corrects aim.
		return {"ok": false}
	if order.step == 1:
		return _commit(Shifts.visit(order.id, order.stops[1]))
	return _commit(Shifts.payment(order))


func _commit(event: Dictionary) -> Dictionary:
	var before: Dictionary = _state.active
	if _store:
		var result: Error
		match event.kind:
			Shifts.OPEN: result = _store.start_shift(event.id, event.work, event.stops)
			Shifts.VISIT: result = _store.visit_shift(before.id, event.at)
			Shifts.CANCEL: result = _store.cancel_shift(before.id)
			_: result = _store.pay_shift(event.id, event.work, event.amount)
		if result != OK:
			return _error(_store.last_error)
	elif not Shifts.apply(_state, event):
		return _error("Не удалось продолжить заказ.")
	_refresh()
	var title: String
	var text: String
	match event.kind:
		Shifts.OPEN:
			title = "Заказ №%d · %s" % [_state.number, Shifts.TITLES[event.work]]
			text = ("Сок у вас. " if event.work == Shifts.BREAKFAST else "") + _destination()
		Shifts.VISIT:
			title = "Завтрак собран" if before.work == Shifts.BREAKFAST else "Снимок готов"
			text = _destination()
		Shifts.CANCEL:
			title = "Заказ №%d отменён" % before.number
			text = "Можно взять новую подработку."
		_:
			title = "Заказ №%d выполнен" % before.number
			text = "Получено %d $. При себе %d $." % [event.amount, _store.balance()] if _store else "Репетиция завершена."
	if _store and not _store.last_error.is_empty():
		text += " " + _store.last_error
	return {"ok": true, "title": title, "message": text, "work_changed": true}


static func _error(message: String) -> Dictionary:
	return {"ok": false, "message": message}
