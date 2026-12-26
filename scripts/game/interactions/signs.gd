extends RefCounted

## Text transcribed from the actual plates in the three street designs.
## Map pins use entrances from the current play copy, never baked coordinates.
const StreetObjects := preload("res://scripts/game/interactions/street_objects.gd")
const REFERENCES := {
	"aster_wayfinder": ["Aster", Vector3(0, 1.59, 0),
			"Отметка «Вы здесь» на Астер-авеню. На схеме отмечены сад Астер, эспланада и пирс Палома."],
	"juniper_stop_post": ["Juniper", Vector3(-.344, 1.445, -.12),
			"Ocean Line по будням ходит с рассвета до позднего вечера, в субботу с утра до сумерек, в воскресенье с середины дня до сумерек."],
	"ocean_bus_shelter": ["Ocean Line", Vector3(1.14, 1.48, .57),
			"№ 27   Паромный причал    06:10 · 06:30 · 06:50\n№ 64   Хилл-Парк    06:05 · 06:35 · 07:05"],
}

var _session: Node
var _hub: WeakRef


func setup(session, hub) -> void:
	_session = session
	_hub = weakref(hub)
	for item in StreetObjects.for_plan(session.district.plan, REFERENCES.keys()):
		var info: Array = REFERENCES[item.id]
		var sign: bool = item.id == "aster_wayfinder"
		var offset: Vector3 = info[1]
		var pose: Transform3D = item.pose
		var target := {"id": "sign." + item.key, "title": info[0], "owner": item.owner,
				"point": pose * offset, "approach": pose * Vector3(offset.x, 0, offset.z - .89),
				"kind": "Указатель" if sign else "Остановка", "text": info[2],
				"hint": "Изучить схему" if sign else "Прочитать расписание", "quick": "read"}
		if not sign:
			target.front = -pose.basis.z
		hub.add_target(self, target)


func actions(target: Dictionary) -> Array:
	var list := [{"id": "read", "label": target.hint}]
	var hub = _hub.get_ref()
	for kind: String in ["Остановка", "Магазин", "Банкомат"]:
		if kind == target.kind:
			continue
		var nearest := StreetObjects.nearest(hub.targets(kind), target.approach)
		if not nearest.is_empty():
			var at: Vector3 = nearest.get("approach", nearest.point)
			var gap: float = at.distance_to(target.approach)
			list.append({"id": kind, "label": nearest.title, "detail": "%s  ·  %d м по прямой" % [kind, roundi(gap)],
					"at": at})
	list.append({"id": "home", "label": "К началу маршрута", "detail": "Поставить метку на карте",
			"at": _session.district.home.origin})
	var pin: Vector2 = _session.ui.minimap.navigation.manual()
	if pin.is_finite():
		for action: Dictionary in list:
			if action.has("at") and pin.distance_squared_to(Vector2(action.at.x, action.at.z)) > .01:
				action.confirm = "Заменить вашу метку на карте?"
	return list


func perform(target: Dictionary, action: Dictionary, _amount: int) -> Dictionary:
	if action.id == "read":
		return {"message": target.text}
	var at: Vector3 = action.at
	_session.ui.minimap.set_waypoint(Vector2(at.x, at.z))
	var message := "Метка на карте. Нажмите M, чтобы увидеть путь."
	if _session.ui.minimap.navigation.mission:
		message = "Метка сохранена. Маршрут появится после текущего дела."
	return {"title": action.label, "message": message}
