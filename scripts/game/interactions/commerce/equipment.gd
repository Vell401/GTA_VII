extends RefCounted

const Record := preload("res://scripts/game/jobs/record_music.gd")
const Binoculars := preload("res://scripts/game/interactions/commerce/binoculars.gd")
const Goods := preload("res://scripts/game/campaign/goods.gd")
const OUTFIT_COUNT := 3

var reading := false
var _session: Node
var _record: AudioStreamPlayer3D
var _ambient: AudioStreamPlayer3D
var _volume := 0.0


func _init(session: Node) -> void:
	_session = session


func style() -> Dictionary:
	var avatar: Node = _session.player.get_node("Boardwalk")
	return avatar.style() if avatar.has_method(&"style") else {}


func restore(bag: Dictionary) -> void:
	if bag.outfit < 0:
		return
	# Prefer a quick change within the current profile. If the profile has
	# since changed, restore the saved look on the avatar only.
	_session.player.set_outfit(bag.outfit)
	var avatar: Node = _session.player.get_node("Boardwalk")
	if not bag.style.is_empty() and avatar.has_method(&"apply_style") and bag.style != style():
		avatar.apply_style(bag.style)


func has_fitting_room() -> bool:
	return _session.has_method(&"open_wardrobe")


func open_fitting_room() -> Dictionary:
	# The interaction menu releases the player before the fitting room
	# checks their position and opens its own modal controls.
	_session.call_deferred(&"open_wardrobe")
	return {"message": ""}


func actions(bag: Dictionary) -> Array:
	if reading and bag.owned.has("guide"):
		return _directory()
	var rows := []
	if bag.owned.has("guide"):
		rows.append({"id": "guide", "label": "Путеводитель", "detail": "Адреса магазинов на карте"})
	if bag.owned.has("single"):
		rows.append({"id": "single", "label": "Пластинка Side B",
				"detail": "Остановить запись" if is_instance_valid(_record) else "Слушать концертную запись"})
	if bag.owned.has("binoculars"):
		rows.append({"id": "binoculars", "label": "Морской бинокль", "detail": "Смотреть 15 секунд · V убрать"})
	if bag.owned.has("mug"):
		rows.append({"id": "mug", "label": Goods.PRODUCTS.mug.title,
				"detail": "Чай в Mesa · Бег на 10%% быстрее на %d с" % Goods.MUG_TEA_SECONDS})
	if bag.owned.has("wardrobe"):
		var current: int = _session.player.get_outfit()
		var current_style := style()
		var wearing: bool = current == bag.outfit and (bag.style.is_empty() or current_style.is_empty() or bag.style == current_style)
		if bag.outfit >= 0:
			rows.append({"id": "wear", "label": "Надеть любимый комплект", "detail": "Из чехла для одежды",
					"disabled": "Уже на вас" if wearing else ""})
		if not wearing:
			rows.append({"id": "save", "label": "Запомнить текущий комплект",
					"detail": "Чехол для одежды · C сменить комплект",
					"confirm": "Заменить любимый комплект?" if bag.outfit >= 0 else ""})
	if bag.owned.has("bouquet"):
		rows.append({"id": "bouquet", "label": "Букет Bayglass", "detail": "Как подарить цветы"})
	return rows


func _directory() -> Array:
	var nearest := {}
	for shop: Dictionary in _session.interactions.targets("Магазин"):
		if not shop.has("model") or not is_instance_valid(shop.get("owner")) or not shop.owner.is_inside_tree():
			continue
		var at: Vector3 = shop.approach
		var distance: float = _session.player.global_position.distance_to(at)
		if nearest.has(shop.model) and nearest[shop.model].distance <= distance:
			continue
		var replace: bool = _session.ui.minimap.navigation.replaces_pin(at)
		nearest[shop.model] = {"id": "pin." + shop.model, "label": shop.title, "marker": at,
				"distance": distance, "detail": "%d м по прямой · На карту" % roundi(distance),
				"confirm": "Заменить текущую метку на карте?" if replace else ""}
	var rows := nearest.values()
	rows.sort_custom(func(a, b): return a.distance < b.distance)
	rows.append({"id": "close", "label": "Закрыть путеводитель", "detail": "Вернуться к вещам"})
	return rows


func use(action: Dictionary, bag: Dictionary) -> Dictionary:
	# Resolve the offer again. Only show items the member still owns and
	# places which exist in this district.
	for row: Dictionary in actions(bag):
		if action.id != row.id or not row.get("disabled", "").is_empty():
			continue
		match row.id:
			"guide", "close":
				reading = row.id == "guide"
				return {"stay": true, "message": ""}
			"single": return _listen()
			"binoculars": return look()
			"mug":
				return {"stay": true, "message": "В припаркованном Mesa нажмите E у чайника. Кружка останется у вас."}
			"bouquet":
				return {"stay": true, "message": "Подойдите к прохожему, удерживайте E и выберите «Подарить букет»."}
			"wear":
				restore(bag)
				return {"message": "На вас любимый комплект."}
			_:
				if row.has("marker"):
					_session.ui.minimap.set_place(row.marker, row.label)
					return {"message": _session.ui.minimap.waypoint_hint(), "title": row.label}
	return {"ok": false, "message": "Вещь недоступна."}


func look() -> Dictionary:
	_session.ui._root.add_child(Binoculars.new(_session.player))
	return {"title": "Морской бинокль", "message": "Осмотр на 15 секунд. Нажмите V, чтобы убрать бинокль."}


func _listen() -> Dictionary:
	# The same local recording is already playing at the shop after the
	# handover. Mute only that source while listening on the move.
	if is_instance_valid(_record):
		_record.queue_free()
		_record = null
		if is_instance_valid(_ambient):
			_ambient.volume_db = _volume
		return {"message": "Запись остановлена."}
	_ambient = _session.district.get_node_or_null("SideBRecord")
	if _ambient:
		_volume = _ambient.volume_db
		_ambient.volume_db = -80
	_record = Record.new()
	_record.volume_db = -16
	_session.player.camera.add_child(_record)
	return {"title": "Side B Records", "message": "Играет концертная запись. Чтобы остановить её, выберите пластинку в рюкзаке ещё раз."}
