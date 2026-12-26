extends RefCounted

## Orders are taken at a real counter or a taxi's wheel.
## Only the campaign store records progress. A plan uses the same steps in
## memory and awards no cash. Navigation belongs to the city map.
const Store := preload("res://scripts/game/campaign/store.gd")
const Shifts := Store.Shifts
const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Photo := Addresses.Photo
const FlowerRoutes := preload("res://scripts/game/interactions/commerce/work/flower_routes.gd")
const Van := preload("res://scripts/game/interactions/commerce/work/flower_van.gd")
const Taxi := preload("res://scripts/game/interactions/taxi/service.gd")
const COMPASS := ["к северу", "к северо-востоку", "к востоку", "к юго-востоку",
		"к югу", "к юго-западу", "к западу", "к северо-западу"]

var _host: Node
var _store: Store
var _routes: Addresses
var _state := Shifts.fresh()
var _places: Array[Dictionary] = []
var _camera: Photo
var _photo_target := {}
var _roads: FlowerRoutes
var _van: Van
var _taxi: Taxi
var _dispatch := false
var _transfer_serial := 0
var _impact_retry := 0.0


func _init(session: Node, shops: Array[Dictionary], campaign: Store) -> void:
	_host = session
	_store = campaign
	_routes = Addresses.new(shops)
	_roads = FlowerRoutes.new(session, _routes, shops)
	_van = Van.new(session)
	_dispatch = shops.size() > 1 and not session.district.plan.layout.pieces.is_empty()
	_refresh()


func places() -> Array[Dictionary]:
	return _places.duplicate(true)


## A paid breakfast or bouquet belongs to its recipient. For the paper
## keep the photographed storefront and the editor who ran the picture.
func keepsakes() -> Dictionary:
	var result := {}
	for work: String in _state.last:
		if work == Shifts.TAXI:
			continue
		var stops: Array = _state.last[work]
		var recipient := _routes.resolve(stops[-1])
		var subject := _routes.resolve(stops[1]) if work == Shifts.PRESS else recipient
		result[work] = {"count": _state.completed[work], "title": subject.get("title", ""),
				"from": recipient.get("title", "")}
	return result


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
	_sync_box(order)
	if order.is_empty():
		var offers := _routes.offers(_host.district.home.origin, _state)
		var flowers := _roads.offer(_state)
		if not flowers.is_empty():
			offers.append(flowers)
		for offer in offers:
			var shop := _routes.resolve(offer.stops[0])
			_places.append(_place(shop, offer, false))
		return
	if order.work == Shifts.FLOWERS:
		_flower_marker(order)
		return
	if order.work == Shifts.TAXI:
		var stop := _sunline().destination(order)
		if not stop.is_empty():
			stop.point = stop.approach + Vector3.UP
			_places.append(_place(stop, order, true))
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


## Derive possession from the saved step. A missing vehicle on step two
## requires reissue even after a restart. No attachment can change a receipt.
func _sync_box(order: Dictionary) -> void:
	var avatar: Node3D = _host.player._avatar
	if order.get("work") == Shifts.FLOWERS and order.step in [1, 3]:
		if avatar.hands.box and avatar.hands.box.get_meta(&"delivery_order") == order.id:
			return
		var box := Van.Box.new()
		box.name = "BayglassDelivery"
		box.set_meta(&"delivery_order", order.id)
		box.pack_flowers(order.number)
		avatar.hands.carry(avatar, box)
	elif avatar.hands.box:
		avatar.hands.carry(avatar, null)


func _flower_marker(order: Dictionary) -> void:
	var lost: bool = order.step == 2 and not _van.attached()
	var shop := _routes.resolve(order.stops[0 if order.step == 1 or lost else 3])
	if shop.is_empty():
		return
	var marker := _place(shop, order, true)
	if lost:
		marker.caption = "Забрать повторно"
	elif order.step < 3:
		marker.approach = Shifts.point(order.stops[order.step])
		marker.point = marker.approach + Vector3.UP
		marker.title = ("Погрузка · " if order.step == 1 else "Выгрузка · ") + shop.title
	_places.append(marker)


func _place(shop: Dictionary, order: Dictionary, active: bool) -> Dictionary:
	var title: String = Shifts.TITLES[order.work]
	return {"id": "work." + order.work, "work": order.work, "title": shop.title,
			"caption": shop.get("caption", _step(order)) if active else title, "point": shop.point, "approach": shop.approach,
			"active": active, "number": order.number, "reward": order.reward if _store else 0,
			"tip": order.get("tip", 0) if _store else 0}


static func _step(order: Dictionary) -> String:
	if order.work == Shifts.FLOWERS:
		return ["", "Погрузить коробку", "Отвезти цветы", "Передать коробку"][order.step]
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
	if _store and order.get("tip", 0) > 0:
		return "%d $ и до %d $ чаевых" % [order.reward, order.tip]
	return "Оплата %d $" % order.reward if _store else "Репетиция без оплаты"


func _destination() -> String:
	if _places.is_empty():
		return "Адрес недоступен. Заказ можно отменить в рюкзаке."
	var place := _places[0]
	if place.work == Shifts.FLOWERS and _state.active.step == 2 and _van.attached():
		var model: String = _host.fleet.entries[_state.active.vehicle].title
		return "Коробка №%d в %s. %s, %s." % [place.number, model, place.title, _directions(place.approach)]
	return "%s · %s, %s." % [place.caption, place.title, _directions(place.approach)]


func inventory_note() -> String:
	if not _state.active.is_empty():
		if _state.active.work == Shifts.FLOWERS and _state.active.step in [1, 3]:
			return "Коробка №%d у вас. %s" % [_state.active.number, _destination()]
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
				"confirm": ("Отменить заказ №%d без оплаты?" if _store else "Прервать репетицию №%d?") % order.number})
	return rows


func _description(offer: Dictionary) -> String:
	if offer.work == Shifts.TAXI:
		return _taxi.description(offer.stops)
	if offer.work == Shifts.FLOWERS:
		return _flower_description(offer)
	var middle := _routes.resolve(offer.stops[1])
	var final := _routes.resolve(offer.stops[2])
	if middle.is_empty() or final.is_empty():
		return "Адрес недоступен."
	if offer.work == Shifts.BREAKFAST:
		return "Возьмите сок в Citrus, заберите выпечку в %s и доставьте завтрак в %s." % [middle.title, final.title]
	return "Снимите вывеску %s и сдайте заметку в %s." % [middle.title, final.title]


func _flower_description(order: Dictionary) -> String:
	var recipient := _routes.resolve(order.stops[3])
	if recipient.is_empty():
		return "Адрес недоступен."
	if order.get("step") == 2:
		if not _van.attached():
			return "Машины с заказом нет. Вернитесь в Bayglass и заберите коробку повторно без доплаты."
		return "Остановитесь у метки, выйдите и нажмите E у задней части той же машины. При утрате машины заказ вернут в Bayglass."
	if order.get("step") == 3:
		return "Коробка у вас. Вручите её у входа в %s." % recipient.title
	var description := "Поставьте машину у Bayglass. Нажмите E у багажника, доставьте коробку в %s и выгрузите её." % recipient.title
	if _store and order.tip > 0:
		description += " За поездку без сильных ударов получите чаевые."
	return description


func _order_id() -> String:
	return _store.next_transaction_id("order") if _store else "demo_%d" % (_state.number + 1)


func _offer_at(target: Dictionary) -> Dictionary:
	var shop := _routes.at_target(target.id)
	if target.model in Shifts.FLORISTS:
		return _roads.proposal(shop, _state)
	return _routes.proposal(shop, _state)


func counter_action(target: Dictionary) -> Dictionary:
	var order: Dictionary = _state.active
	if order.get("work") == Shifts.TAXI:
		return {}
	if order.is_empty():
		if target.get("model") != "citrus_market" and target.get("model") not in Shifts.PUBLISHERS \
				and target.get("model") not in Shifts.FLORISTS:
			return {}
		var offer := _offer_at(target)
		if offer.is_empty():
			return {}
		return {"id": "work.start", "label": Shifts.TITLES[offer.work],
				"detail": "Подработка · " + _pay(offer), "order": _order_id(), "stops": offer.stops,
				"confirm": "%s\n%s. Взять заказ №%d?" % [_description(offer), _pay(offer), offer.number]}
	if order.work == Shifts.FLOWERS:
		if order.step == 2 and _routes.resolve(order.stops[0]).get("id") == target.id:
			return {"id": "work.reissue", "label": "Забрать коробку повторно", "order": order.id,
					"load": order.load, "detail": "Заказ №%d · Без доплаты" % order.number,
					"confirm": "Магазин примет прежнюю коробку и выдаст новую. Номер заказа и оплата сохранятся."}
		if order.step < 3:
			return {}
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
					var task := "Взять задание фотографа" if place.work == Shifts.PRESS else "Забрать заказ"
					if place.work == Shifts.FLOWERS:
						task = "Взять заказ на доставку машиной"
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
		var offer := _offer_at(target)
		if offer.is_empty() or offer.stops != action.get("stops"):
			return _error("Адрес изменился. Проверьте предложение ещё раз.")
		return _commit(Shifts.start(action.order, offer.work, offer.stops))
	if action.id == "work.reissue":
		if order.load != action.get("load") or _van.impact_pending:
			return _error("Состояние заказа изменилось. Проверьте его в рюкзаке.")
		return _commit(Shifts.cargo(Shifts.RETURN, _transfer_id("box"), order, order.vehicle))
	if action.id == "work.photo" and not _camera.advice().is_empty():
		# The live viewfinder is already showing this advice. Never leave a
		# second, stale instruction on screen when the player corrects aim.
		return {"ok": false}
	if order.step == 1:
		return _commit(Shifts.visit(order.id, order.stops[1]))
	return _commit(Shifts.payment(order))


func _commit(event: Dictionary, vehicle: Van.Car = null) -> Dictionary:
	var before: Dictionary = _state.active
	if _store:
		var result: Error
		match event.kind:
			Shifts.OPEN: result = _store.start_shift(event.id, event.work, event.stops)
			Shifts.VISIT: result = _store.visit_shift(before.id, event.at)
			Shifts.CANCEL: result = _store.cancel_shift(before.id)
			Shifts.BOARD: result = _store.board_taxi(event.id, before, event.vehicle, event.at)
			"shift":
				if event.work == Shifts.TAXI:
					result = _store.pay_taxi(before, event.vehicle, event.at, event.metres)
				else:
					result = _store.pay_shift(event.id, event.work, event.amount, event.get("tip", 0))
			_: result = _store.move_cargo(event.id, event.kind, before, event.vehicle, event.at, event.metres)
		if result != OK:
			return _error(_store.last_error)
	elif not Shifts.apply(_state, event):
		return _error("Не удалось продолжить заказ.")
	if before.get("work") == Shifts.TAXI or event.get("work") == Shifts.TAXI:
		_taxi.accepted(event, vehicle)
	if event.kind == Shifts.LOAD:
		_van.load_vehicle(vehicle, before)
	elif event.kind in [Shifts.UNLOAD, Shifts.RETURN, Shifts.CANCEL]:
		_van.release()
	if event.kind in [Shifts.IMPACT, Shifts.CANCEL]:
		_van.impact_receipt = {}
	_refresh()
	var title: String
	var text: String
	match event.kind:
		Shifts.OPEN:
			title = "Заказ №%d · %s" % [_state.number, Shifts.TITLES[event.work]]
			text = ("Сок у вас. " if event.work == Shifts.BREAKFAST else "") + _destination()
			if event.work == Shifts.FLOWERS:
				text += " Подойдите к машине сзади и нажмите E."
			elif event.work == Shifts.TAXI:
				text += " Нажмите E у тротуара."
		Shifts.BOARD:
			title = "Пассажир в такси"
			text = _destination() + " Остановитесь у правого края."
		Shifts.LOAD:
			title = "Коробка №%d погружена" % before.number
			text = _destination()
		Shifts.IMPACT:
			title = "Сильный удар"
			text = "Продолжайте доставку. Оплата %d $ сохранена, без чаевых." % before.reward
		Shifts.RETURN:
			title = "Коробка №%d выдана заново" % before.number
			text = _destination()
		Shifts.UNLOAD:
			title = "Коробка №%d у вас" % before.number
			text = _destination()
		Shifts.VISIT:
			title = "Завтрак собран" if before.work == Shifts.BREAKFAST else "Снимок готов"
			text = _destination()
		Shifts.CANCEL:
			title = "Заказ №%d отменён" % before.number
			text = "Можно взять новую подработку."
		_:
			title = "Заказ №%d выполнен" % before.number
			text = "Получено %d $. При себе %d $." % [event.amount, _store.balance()] if _store else "Репетиция завершена."
			if before.work == Shifts.TAXI:
				text = "«Спасибо за поездку!» " + text
			if _store and event.get("tip", 0) > 0:
				text = "Оплата %d $ и %d $ чаевых. При себе %d $." % [before.reward, event.tip, _store.balance()]
	if _store and not _store.last_error.is_empty():
		text += " " + _store.last_error
	return {"ok": true, "title": title, "message": text, "work_changed": true}


func _transfer_id(prefix: String) -> String:
	if _store:
		return _store.next_transaction_id(prefix)
	_transfer_serial += 1
	return "%s_%d" % [prefix, _transfer_serial]


func cargo_quick(car: Van.Car) -> String:
	return _van.quick(car, _state.active) if _state.active.get("work") == Shifts.FLOWERS else ""


func cargo_action(target: Dictionary) -> Dictionary:
	return _van.action(target, _state.active) if _state.active.get("work") == Shifts.FLOWERS else {}


func cargo_inspection(car: Van.Car) -> Dictionary:
	var order: Dictionary = _state.active
	if order.get("work") != Shifts.FLOWERS or order.step != 2:
		return {}
	var point := _van.box_top(car)
	if not point.is_finite():
		return {}
	var recipient: String = _routes.resolve(order.stops[3]).get("title", "Адрес недоступен")
	var status := "Цветы в порядке." if order.tip else "Коробку тряхнуло. Цветы можно передать."
	var note := "%s Везите в «%s». Для выгрузки нажмите E снаружи у заднего бампера." % [status, recipient]
	return {"point": point, "load": order.load, "title": "Заказ №%d · Bayglass" % order.number,
			"recipient": recipient, "message": note}


func cargo_perform(target: Dictionary, action: Dictionary) -> Dictionary:
	if _state.active.get("work") != Shifts.FLOWERS or _van.impact_pending:
		return _error("Проверьте состояние заказа в рюкзаке.")
	var event := _van.receipt(target, action, _state.active, _transfer_id("box"))
	if event.is_empty():
		return _error("Остановите машину у метки и подойдите к ней сзади.")
	return _commit(event, target.owner)


func _sunline() -> Taxi:
	if not _taxi:
		_taxi = Taxi.new(_host, _routes)
	return _taxi


func taxi_prompt(target: Dictionary) -> void:
	var car: Van.Car = target.owner
	if _dispatch and _state.active.is_empty() and car.can_exit() and car.speed_kmh() <= .5:
		target.driver_help = "Удерживайте E · Меню Sunline"
	if _taxi:
		_taxi.prompt(target, _state.active)


func taxi_action(car: Van.Car) -> Dictionary:
	if not _dispatch or (_store and not _store.ready):
		return {}
	return _sunline().action(car, _state, _order_id() if _state.active.is_empty() else "", _store != null)


func taxi_perform(car: Van.Car, action: Dictionary) -> Dictionary:
	if not _taxi or (_store and not _store.ready):
		return _error("Смена недоступна.")
	var id := _transfer_id("ride") if action.id == Taxi.BOARD else _order_id()
	var event := _taxi.receipt(car, action, _state.active, id)
	if event.is_empty():
		return _error("Проверьте заказ. Остановитесь у метки правым бортом к тротуару.")
	return _commit(event, car)


func advance(delta: float) -> Dictionary:
	if _taxi and not _taxi.rider.finished:
		var ride := _taxi.advance(delta, _state.active)
		if ride.get("lost", false):
			_refresh()
			return {"title": "Смена в Sunline", "message": "Такси перемещено. Заберите пассажира повторно у первой метки.",
					"work_changed": true}
		if not ride.is_empty():
			var payment := _commit(ride)
			if not payment.ok:
				payment.title = "Смена в Sunline"
				payment.message += " Повторите высадку по E."
			return payment
	if _state.active.get("work") != Shifts.FLOWERS or _state.active.step != 2:
		return {}
	var event := _van.advance(delta, _state.active)
	if event == "lost":
		_refresh()
		return {"title": "Машина перемещена", "message": "Заберите коробку повторно в Bayglass. Заказ сохранён.",
				"work_changed": true}
	if event == Shifts.IMPACT:
		if not _store:
			_state.active.tip = 0
			return {"title": "Сильный удар", "message": "Можно продолжить пробную доставку."}
		_van.impact_receipt = Shifts.cargo(event, _transfer_id("box"), _state.active, _state.active.vehicle)
	elif _van.impact_pending:
		_impact_retry -= delta
		if _impact_retry > 0.0:
			return {}
	else:
		return {}
	# Reuse one receipt after a failed save. Do not retry every physics
	# tick or keep replacing the original notice while storage is busy.
	_impact_retry = 1.0
	var result := _commit(_van.impact_receipt)
	return result if event == Shifts.IMPACT or result.ok else {}


static func _error(message: String) -> Dictionary:
	return {"ok": false, "message": message}
