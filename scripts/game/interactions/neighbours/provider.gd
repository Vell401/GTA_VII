extends RefCounted

## Only the local, physical walkers of the current play copy can answer.
## Contacts, witnesses and background extras have their own controllers.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const CityMotion := preload("res://scripts/mobility/city_motion.gd")
const Crowd := preload("res://scripts/life/pedestrians.gd")
const Cast := Crowd.Cast
const StreetObjects := preload("res://scripts/game/interactions/street_objects.gd")
const Clock := preload("res://scripts/world/time_of_day.gd")
const Bouquet := preload("res://scripts/game/interactions/neighbours/bouquet.gd")
const Reply := preload("res://scripts/game/player/reply.gd")
const Leads := preload("res://scripts/game/interactions/neighbours/leads.gd")
const Gesture := Crowd.Attention.Gesture
const REACH := 2.45
const SAME_LEVEL := .72
const QUESTIONS := {
	"Магазин": "Где ближайший магазин?",
	"Банкомат": "Где снять наличные?",
	"Остановка": "Где ближайшая остановка?",
	"Скамья": "Где можно присесть?",
	"Питьевой фонтанчик": "Где попить воды?",
}
const COMPASS := ["к северу", "к северо-востоку", "к востоку", "к юго-востоку",
		"к югу", "к юго-западу", "к западу", "к северо-западу"]

var _session: Node
var _hub: WeakRef
var _motion: CityMotion
var _people: Dictionary[Actor, Crowd.Walker] = {}
var _speaker: Actor
var _remaining := 0.0
var _answered := false
var _next_sight := 0.0
var _time := 0.0
var _last_greeting: Dictionary[Actor, float] = {}
var _greetings: Dictionary[Actor, int] = {}
var _suggested: Dictionary[Actor, String] = {}
var _familiar: Dictionary[Actor, bool] = {}
var _thanked: Dictionary[Actor, bool] = {}


func setup(session, hub) -> void:
	_session = session
	_hub = weakref(hub)
	_motion = session.district.motion
	if not _motion or not _motion._contacts:
		return
	# CityMotion numbers vehicles and walkers together. The draw batch
	# contains walkers only, in their original route order.
	var index := 0
	for actor in _motion.actors:
		if actor.mode == "walk":
			_people[actor] = _motion._crowd._people[index]
			index += 1
	var promenade := _motion._contacts.promenade
	if promenade:
		for actor in promenade.walkers:
			_people[actor] = promenade._people[actor.number]
	if not _people.is_empty():
		for crowd: Crowd in [_motion._crowd, promenade]:
			if crowd:
				crowd._batches.prepare_camera()
				crowd.camera_fade = _camera_fade
		Bouquet.prepare()
		if session.outing:
			_remember(session.outing.store.bouquet_recipients())


## Only the two live street crowds use this test. Their pose rows, contacts
## and hand followers must still advance when a walker crosses the lens.
func _camera_fade(person: Crowd.Walker, eye: Vector3, pose: Transform3D, rig: Cast) -> float:
	var player = _session.player
	if not player.enabled or _session.ports or player.street_action or not player.camera.current:
		return -1.
	var toward := _motion.to_local(player.global_position) + Vector3.UP * 1.35 - eye
	if toward.length_squared() > 14.:
		return -1.
	var selected: Actor = _hub.get_ref().current.get("actor")
	if selected and _people.get(selected) == person:
		return -1.
	if _speaker:
		toward = _speaker.at + Vector3.UP * 1.53 * _people[_speaker].scale - eye
	# Only the beginning of the shoulder boom leads into the lens.
	# A face alongside the player stays visible in first person.
	var tip := eye + toward.limit_length(.68)
	if player.first_person:
		var camera: Camera3D = player.camera
		tip = _motion.to_local(camera.global_position - camera.global_basis.z * camera.near)
	var size := person.scale * maxf(1., person.width)
	var head := pose * rig.posed_point(2, Vector3(0, 1.60, -.025))
	var shoulders := pose * rig.posed_point(1, Vector3(0, 1.30, 0))
	var face := Geometry3D.get_closest_point_to_segment(head, eye, tip)
	var body := Geometry3D.get_closest_points_between_segments(eye, tip, pose.origin, shoulders)
	var gap := minf(head.distance_to(face) / size, body[0].distance_to(body[1]) / size - .045)
	if player.first_person:
		return 1. - smoothstep(.16, .27, gap) if gap < .40 else -1.
	# Start the fade before a peripheral face fills a side of the screen.
	# The wider outer band readies the cached variant while still opaque.
	var chest := Geometry3D.get_closest_point_to_segment(eye, pose.origin, shoulders)
	var lens := minf(eye.distance_to(head), eye.distance_to(chest)) / size
	if lens > 1.30 and gap > .56:
		return -1.
	return 1. - minf(smoothstep(.15, .39, gap), smoothstep(.36, .86, lens))


static func _recipient(actor: Actor) -> String:
	# Traffic seed, route geometry (including height), duplicate and person
	# index are stable across sessions. An instance ID or outfit is not.
	return "walker_%08x" % actor.variant_key


func _remember(recipients: Dictionary) -> void:
	if recipients.is_empty():
		return
	var unique := {}
	for actor in _people:
		var id := _recipient(actor)
		if recipients.has(id):
			# Do not assign a personal memory to either of two ambiguous IDs.
			unique[id] = null if unique.has(id) else actor
	for actor in unique.values():
		if actor:
			_familiar[actor] = true


func nearby(feet: Vector3) -> Array:
	var found := []
	if _people.is_empty() or not _available():
		return found
	var origin := _motion.to_local(feet)
	for body in _motion._contacts._local:
		var actor := body.actor
		if not body.pedestrian or not _eligible(actor, origin):
			continue
		var person := _people[actor]
		if not person.detailed or person.idle or person.seated or person.look in [Cast.Look.LEA, Cast.Look.NIKO]:
			continue
		found.append({"id": "walker.%d" % actor.get_instance_id(), "title": _title(person),
				"kind": "Прохожий", "hint": "Поздороваться", "quick": "greet",
				"point": _point(actor),
				"reach": REACH, "actor": actor})
	return found


func _point(actor: Actor) -> Vector3:
	return _motion.to_global(actor.at + Vector3.UP * 1.53 * _people[actor].scale)


func _available() -> bool:
	return is_instance_valid(_motion) and _motion.is_inside_tree() and not _session.ports \
			and (not _session.outing or _session.outing.state.get("stage") != "pursuit")


func _eligible(actor: Actor, origin: Vector3) -> bool:
	var gap := actor.at - origin
	return absf(gap.y) <= SAME_LEVEL and gap.x * gap.x + gap.z * gap.z <= REACH * REACH \
			and actor.active and actor.physical and not actor.reaction and actor.crossing.is_empty() \
			and not actor.finished and actor.dwell <= 0.0 and _people.has(actor)


static func _title(person: Crowd.Walker) -> String:
	match person.look:
		Cast.Look.COURIER: return "Курьер"
		Cast.Look.MARKET: return "Покупатель с корзиной"
		Cast.Look.CREW: return "Рабочий"
		Cast.Look.BARISTA: return "Бариста"
		Cast.Look.SKATER: return "Скейтер"
		Cast.Look.MARINER: return "Моряк"
		Cast.Look.RUNNER: return "На пробежке"
		Cast.Look.PHOTOGRAPHER: return "Фотограф"
		Cast.Look.VISITOR: return "Турист"
		_: return "Местный житель"


func _can_answer(actor: Actor, sight := true) -> bool:
	if not _available() or not _session.player.can_interact():
		return false
	if not _eligible(actor, _motion.to_local(_session.player.global_position)):
		return false
	return not sight or _hub.get_ref().can_see(_point(actor))


func _release() -> void:
	if not _speaker:
		return
	var person := _people[_speaker]
	if person.attention:
		# A distant walker no longer receives the close pose that unwinds
		# the reply. Do not resume a stale turn on returning to the street.
		if not is_instance_valid(_motion) or not _motion.is_inside_tree() \
				or _motion.to_global(_speaker.at).distance_to(_session.player.camera.global_position) >= Crowd.CLOSE_EXIT:
			person.attention = null
		else:
			person.attention.remaining = 0.0
	if is_instance_valid(_motion):
		_motion._contacts.listen(null, 0.0)
	_speaker = null
	_answered = false


func _listen(actor: Actor, duration: float) -> void:
	if actor != _speaker:
		_release()
	var person := _people[actor]
	_speaker = actor
	_remaining = duration
	_next_sight = .1
	_motion._contacts.listen(actor, duration)
	if not person.attention:
		person.attention = Crowd.Attention.new(person.heading)
	person.attention.remaining = duration


func pressed(target: Dictionary) -> void:
	if _can_answer(target.actor):
		_listen(target.actor, 1.0)
		_answered = false


func closed(target: Dictionary) -> void:
	if _speaker == target.actor and not _answered:
		_release()


func advance(delta: float) -> void:
	_time += delta
	if not _speaker:
		return
	_remaining -= delta
	_next_sight -= delta
	if _remaining <= 0.0 or not _can_answer(_speaker, _next_sight <= 0.0):
		_release()
	elif _next_sight <= 0.0:
		_next_sight = .1


func actions(target: Dictionary) -> Array:
	var hub = _hub.get_ref()
	var map = _session.ui.minimap
	var origin: Vector3 = _session.player.global_position
	var list := [{"id": "greet", "label": "Поздороваться"},
			Leads.question(hub, origin, _suggested.get(target.actor, ""), map),
			{"id": "time", "label": "Который сейчас час?"}]
	var inventory = hub.inventory_provider()
	if inventory and inventory.has_bouquet() and not _thanked.has(target.actor):
		list.append({"id": "gift", "label": "Подарить букет", "detail": "Цветы из Bayglass",
				"confirm": "Передать букет этому человеку?", "receipt": inventory.gift_receipt()})
	for kind: String in QUESTIONS:
		var place := StreetObjects.nearest(hub.targets(kind), origin)
		if place.is_empty():
			continue
		var at: Vector3 = place.get("approach", place.point)
		var action := {"id": kind, "label": QUESTIONS[kind], "place": place,
				"detail": "Показать на карте"}
		if kind == "Остановка":
			action.detail = place.title
		Leads.protect_pin(action, map, at)
		if action.has("confirm") and kind != "Остановка":
			action.detail = "Заменить метку на карте"
		list.append(action)
	return list


func _greeting(actor: Actor) -> String:
	var again: bool = _time - _last_greeting.get(actor, -INF) < 14.0
	_last_greeting[actor] = _time
	var visit: int = _greetings.get(actor, 0)
	_greetings[actor] = visit + 1
	if _familiar.has(actor) and visit % 3 == 0:
		return "О, это вы! Спасибо за те пионы." if visit == 0 else "Когда вижу пионы, сразу вас вспоминаю."
	var choice := actor.variant_key + visit
	if again:
		return ["Да, слушаю.", "Ещё что-нибудь подсказать?", "Вы хотели о чём-то спросить?"][posmod(choice, 3)]
	var hour := floori(_session.time_minutes / 60.0)
	var hello := "Добрый день!"
	if hour < 5 or hour >= 23:
		hello = "Доброй ночи!"
	elif hour < 12:
		hello = "Доброе утро!"
	elif hour >= 18:
		hello = "Добрый вечер!"
	if visit % 3 == 0:
		match _people[actor].look:
			Cast.Look.COURIER: return hello + " Я на доставке, но минутка есть."
			Cast.Look.MARKET: return hello + " Магазин ищете?"
			Cast.Look.CREW: return hello + " У меня как раз перерыв."
			Cast.Look.RUNNER: return hello + " Дайте отдышаться. Куда вам?"
			Cast.Look.PHOTOGRAPHER: return hello + " Хороший свет сегодня. Вы тоже снимаете?"
			Cast.Look.VISITOR: return hello + " Я здесь проездом. Давайте сверимся с картой."
		var offers := Leads.available(_hub.get_ref())
		if not offers.is_empty() and not offers[0].active:
			var offer := StreetObjects.nearest(offers, _session.player.global_position)
			var tips := [" Ищете подработку? Могу показать «%s».",
					" В «%s» есть заказ. Подсказать дорогу?",
					" Нужна работа? Загляните в «%s»."]
			return hello + tips[posmod(choice, tips.size())] % offer.title
	var reply := [" Хорошей прогулки!", " Как дела?", " Подсказать дорогу?", " Вы здесь впервые?"]
	return hello + reply[posmod(choice, reply.size())]


func _give_bouquet(actor: Actor, receipt: String) -> Dictionary:
	var inventory = _hub.get_ref().inventory_provider()
	if not inventory or _thanked.has(actor):
		return {"ok": false, "message": "Букет уже вручён."}
	var result: Dictionary = inventory.give_bouquet(receipt, _recipient(actor))
	if not result.ok:
		return result
	_thanked[actor] = true
	_familiar[actor] = true
	_greetings.erase(actor)
	var crowd := _motion._crowd
	var group := _motion._contacts.promenade
	if group and actor.number < group.walkers.size() and group.walkers[actor.number] == actor:
		crowd = group
	var avatar: Node3D = _session.player._avatar
	avatar.reply = Reply.new(avatar, _point(actor), true, _people[actor].look == Cast.Look.COURIER)
	Bouquet.new().give_to(crowd, _people[actor], actor, avatar.reply)
	return result


static func _directions(title: String, offset: Vector3) -> String:
	var distance := offset.length()
	if offset.slide(Vector3.UP).length_squared() < 12.25 and absf(offset.y) > 3.0:
		return title + (" выше нас." if offset.y > 0 else " ниже нас.")
	if distance < 5.0:
		return "%s совсем рядом." % title
	var sector := posmod(roundi(atan2(offset.x, -offset.z) * 4.0 / PI), 8)
	var length := "%d м" % roundi(distance)
	if distance >= 999.5:
		length = ("%.1f км" % (distance * .001)).replace(".", ",")
	return "%s — %s %s." % [title, length, COMPASS[sector]]


func perform(target: Dictionary, action: Dictionary, _amount: int) -> Dictionary:
	var actor: Actor = target.actor
	if not _can_answer(actor):
		_release()
		return {"ok": false, "message": "Прохожий уже отошёл."}
	var message := ""
	var direction := Vector3.ZERO
	var gesture := Gesture.WAVE
	match action.id:
		"greet":
			message = _greeting(actor)
			var avatar: Node3D = _session.player._avatar
			if not avatar.reply:
				avatar.reply = Reply.new(avatar, _point(actor))
			if _familiar.has(actor):
				gesture = Gesture.THANK
			elif _greetings[actor] % 2 == 0:
				gesture = Gesture.NOD
		"time":
			message = "Сейчас %s." % Clock.format_time(_session.time_minutes)
			gesture = Gesture.TIME
		"gift":
			var result := _give_bouquet(actor, action.receipt)
			if not result.ok:
				return result
			gesture = Gesture.RECEIVE
			message = "Мне? Спасибо! Очень люблю пионы. Поставлю их у окна."
		"work":
			var place: Dictionary = action.get("place", {})
			if place.is_empty():
				message = "Пока о заказах в округе не слышно."
				gesture = Gesture.UNSURE
			elif not Leads.current(_hub.get_ref(), place):
				message = "Похоже, заказ сменился. Давайте проверим адрес ещё раз."
				gesture = Gesture.UNSURE
			else:
				var at: Vector3 = place.approach
				message = _directions(place.title, at - _session.player.global_position)
				if place.active:
					message += " Это ваш следующий адрес."
				else:
					_session.ui.minimap.set_place(at, place.title)
					_suggested[actor] = place.id
					message += " Спросите у продавца."
				gesture = Gesture.POINT
				direction = _motion.to_local(at) - actor.at
		_:
			var place: Dictionary = action.place
			var at: Vector3 = place.get("approach", place.point)
			message = _directions(place.title, at - _session.player.global_position)
			_session.ui.minimap.set_place(at, place.title)
			if action.id == "Остановка" and not place.title.contains(place.get("plate", "")):
				message += " Ищите табличку %s." % place.plate
			else:
				message += " Вот, смотрите на карте."
			gesture = Gesture.POINT
			direction = _motion.to_local(at) - actor.at
	var duration := clampf(.85 + message.length() * .044, 2.0, 3.65)
	_listen(actor, duration)
	_answered = true
	_people[actor].attention.answer(duration - .28, direction, gesture)
	return {"title": target.title, "speaker": true, "message": message}
