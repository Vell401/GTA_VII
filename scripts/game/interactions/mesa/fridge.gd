extends RefCounted

## Paid memories and the next available addresses have separate lives.
## A new job can send the player to a different counter of the same brand.
const Magnets := preload("res://scripts/game/interactions/mesa/magnets.gd")
const Leads := preload("res://scripts/game/interactions/neighbours/leads.gd")
const Shifts := Magnets.Shifts
const Car := preload("res://scripts/game/cars/car.gd")

var display: Magnets
var _hub: WeakRef
var _session: Node
var _notes := {}


func _init(session: Node, hub) -> void:
	_session = session
	_hub = weakref(hub)
	hub.inventory_provider().work_changed.connect(_refresh)


func mount(car: Car) -> void:
	if is_instance_valid(display):
		if display.get_parent() == car._rig._sprung:
			return
		display.queue_free()
	display = Magnets.new()
	car._rig._sprung.add_child(display)
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(display):
		return
	var hub = _hub.get_ref()
	_notes = hub.inventory_provider().keepsakes()
	display.update_cards(_notes, Leads.available(hub))


func subtitle() -> String:
	var lines := PackedStringArray()
	for work in Magnets.JOBS:
		if not _notes.has(work):
			continue
		var card: Dictionary = _notes[work]
		var author: String = card.from if not card.from.is_empty() else "Лума-Бэй"
		match work:
			Shifts.BREAKFAST:
				lines.append("«Спасибо за завтрак!» — " + author)
			Shifts.PRESS:
				var shot := "Ваш снимок" if card.title.is_empty() else "Ваш снимок „%s“" % card.title
				lines.append("«%s уже в номере!» — %s" % [shot, author])
			Shifts.FLOWERS:
				lines.append("«Поставили цветы у входа. Заходите полюбоваться!» — " + author)
	var offers := Leads.available(_hub.get_ref())
	if offers.is_empty():
		lines.append("Новых адресов пока нет.")
	elif offers[0].active:
		lines.append("Следующий адрес заказа №%d уже на карте." % offers[0].number)
	elif _notes.is_empty():
		lines.append("Начните с «%s». Выберите адрес, а у прилавка нажмите E." % offers[0].title)
	else:
		lines.append("Куда отправимся за следующим заказом?")
	return "\n".join(lines)


func actions() -> Array:
	var choices := []
	for place in Leads.available(_hub.get_ref()):
		var distance := roundi(_session.player.global_position.distance_to(place.approach))
		var detail := "%s · %d м" % [place.title, distance]
		if not place.active:
			detail += " · %d $" % place.reward if place.reward else " · Без оплаты"
		var row := {"id": "route." + place.work, "label": place.caption, "detail": detail, "place": place}
		if not place.active:
			Leads.protect_pin(row, _session.ui.minimap, place.approach)
		choices.append(row)
	return choices


func choose(action: Dictionary) -> Dictionary:
	var map = _session.ui.minimap
	for row: Dictionary in actions():
		if row != action:
			continue
		var place: Dictionary = row.place
		if place.active:
			return {"title": place.title, "message": place.caption + ". Нажмите M, чтобы увидеть адрес."}
		map.set_place(place.approach, place.title)
		return {"title": place.title, "message": map.waypoint_hint()}
	return {"ok": false, "stay": true, "message": "Адрес изменился. Выберите его заново."}
