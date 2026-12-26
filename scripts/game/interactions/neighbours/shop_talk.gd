extends RefCounted

## The paid order identifies a particular branch, including its floor.
## Decor, purchases and the movement of other people are not evidence that
## this clerk has already met the player.
const Store := preload("res://scripts/game/campaign/store.gd")
const Shifts := Store.Shifts
const Addresses := preload("res://scripts/game/interactions/commerce/work/addresses.gd")
const Leads := preload("res://scripts/game/interactions/neighbours/leads.gd")
const SOUVENIRS := {
	"seafoam_cycles": ["water", "вода с лаймом"],
	"sienna_tailor": ["wardrobe", "чехлы для одежды"],
	"poppy_surf": ["binoculars", "морские бинокли"],
	"bayglass_florist": ["bouquet", "букеты пионов"],
	"sunset_laundrette": ["coffee", "эспрессо"],
	"tidal_fishmarket": ["fish_roll", "роллы с лососем"],
}

var _host: Node
var _hub: WeakRef
var _store: Store
var _branches: Addresses
var _visits := {}
var _florist := ""


func _init(session, hub) -> void:
	_host = session
	_hub = weakref(hub)
	_store = session.outing.store if session.outing else null


func sold(target: Dictionary) -> void:
	# Purchase receipts identify the brand, not the originating branch.
	# Remember the counter only while this particular play copy exists.
	if _store and target.model in Shifts.FLORISTS:
		_florist = target.id


func remark(target: Dictionary) -> String:
	var story := _story(target)
	if story.is_empty():
		return ""
	var count: int = _visits.get(target.id, 0)
	_visits[target.id] = count + 1
	var lines: Array = story.lines
	var line: String = lines[count % lines.size()]
	if story.has("work"):
		line += " В «%s» есть заказ." % story.work.title
	return "\n— " + line


func tip(target: Dictionary) -> Dictionary:
	var story := _story(target)
	if story.has("wear"):
		return {"id": "neighbour.tip", "label": "Надеть любимый комплект",
				"detail": "Достать из чехла", "wear": true, "source": target.id}
	var task := story.has("work")
	var place: Dictionary = story.get("work", story.get("subject", {}))
	if place.is_empty():
		return {}
	var action := {"id": "neighbour.tip", "source": target.id, "to": place.approach, "title": place.title,
			"label": "Где взять заказ?" if task else "К месту съёмки",
			"detail": place.title + (" · " + place.caption if task else " · На карте")}
	Leads.protect_pin(action, _host.ui.minimap, place.approach)
	return action


func send(target: Dictionary, action: Dictionary) -> Dictionary:
	var current := tip(target)
	if current.is_empty() or current != action:
		return {"ok": false, "stay": true, "message": "Давайте сверимся ещё раз."}
	if action.has("wear"):
		var counter = _hub.get_ref().inventory_provider()
		return counter.perform(counter.inventory_target(), {"id": "wear"}, 0)
	_host.ui.minimap.set_place(action.to, action.title)
	return {"title": action.title, "message": _host.ui.minimap.waypoint_hint()}


func _story(target: Dictionary) -> Dictionary:
	if not _store or not _store.ready or target.kind != "Магазин":
		return {}
	var last: Dictionary = _store.shift_state().last
	var photos: Array = last.get(Shifts.PRESS, [])
	if target.model in Shifts.PUBLISHERS and photos.size() == 3 and _matches(photos[2], target):
		return _photo(photos[1])
	var delivery: Array = last.get(Shifts.BREAKFAST, [])
	if delivery.size() == 3:
		if _matches(delivery[2], target):
			var lines := ["Спасибо за завтрак! Как раз вся смена собралась.",
					"Помню вас! Это вы привезли нам завтрак."]
			if target.model == "sienna_tailor":
				lines = ["Спасибо за завтрак! Успели перекусить между примерками.",
						"Узнаю вас! В тот раз завтрак застал нас за выкройками."]
			return _recommend(target, lines, Shifts.PRESS)
		if _matches(delivery[1], target):
			return _recommend(target, ["Выпечку для смены у нас забирали вы? Спасибо за помощь!",
					"Помню вас по доставке завтрака. Снова ищете заказ?"], Shifts.BREAKFAST)
		if _matches(delivery[0], target):
			return _recommend(target, ["Спасибо, что развезли завтрак. Снова за работу?",
					"Помните наш фреш для смены? Спасибо за доставку!"], Shifts.PRESS)
	if target.id == _florist and not _store.bag().owned.has("bouquet"):
		return _recommend(target, ["Как приняли пионы? Спасибо, что выбрали именно их.",
				"Это вы у нас брали пионы в подарок! Как вам букет?"], Shifts.BREAKFAST)
	if target.model in ["sienna_tailor", "sunset_laundrette"] and _store.bag().outfit >= 0:
		var counter = _hub.get_ref().inventory_provider()
		for row: Dictionary in counter.actions(counter.inventory_target()):
			if row.id == "wear" and not row.get("disabled", ""):
				return {"lines": ["В чехле ваш любимый комплект. Достать?",
						"Хотите примерить то, что в чехле?"], "wear": true}
	return {}


func _branch(address: String) -> Dictionary:
	# Resolve only upon visiting an involved counter. No search per walker
	# or per tick, and no lifelong address book for a free editor preview.
	if not _branches:
		_branches = Addresses.new(_hub.get_ref().targets("Магазин"))
	var branch := _branches.resolve(address)
	if branch.is_empty() or branch.owner.is_queued_for_deletion() or not branch.owner.is_visible_in_tree():
		return {}
	if Shifts.address(branch.model, branch.owner.global_position) != branch.address:
		return {}
	return branch


func _matches(address: String, target: Dictionary) -> bool:
	return _branch(address).get("id") == target.id


func _photo(address: String) -> Dictionary:
	var subject := _branch(address)
	if subject.is_empty():
		return {"lines": ["Спасибо за снимок для номера!", "Рады снова видеть нашего фотографа!"]}
	var goods: Array = SOUVENIRS.get(subject.model, [])
	if goods.is_empty() or not Store.Goods.sold_by(subject.model, goods[0]):
		return {"lines": ["Спасибо за фотографию вывески «%s»!" % subject.title], "subject": subject}
	var lines := ["Снимок «%s» пошёл в номер. Там, кстати, есть %s." % [subject.title, goods[1]],
			"Помните вывеску «%s»? За ней продают %s." % [subject.title, goods[1]]]
	return {"lines": lines, "subject": subject}


func _recommend(target: Dictionary, lines: Array, preferred: String) -> Dictionary:
	var story := {"lines": lines}
	for place in Leads.available(_hub.get_ref()):
		if place.active or place.approach.is_equal_approx(target.approach):
			continue
		if not story.has("work") or place.work == preferred:
			story.work = place
	return story
