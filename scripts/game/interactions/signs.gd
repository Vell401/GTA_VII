extends RefCounted

## Text transcribed from the actual plates in the three street designs.
## Map pins use entrances from the current play copy, never baked coordinates.
const StreetObjects := preload("res://scripts/game/interactions/street_objects.gd")
const Stops := preload("res://scripts/game/interactions/rides/stops.gd")
const REFERENCES := {
	"aster_wayfinder": ["Aster", Vector3(0, 1.59, 0),
			"Отметка «Вы здесь» на Астер-авеню. На схеме отмечены сад Астер, эспланада и пирс Палома."],
	"juniper_stop_post": ["Juniper", Vector3(-.344, 1.445, -.12),
			"Ocean Line по будням ходит с рассвета до позднего вечера, в субботу с утра до сумерек, в воскресенье с середины дня до сумерек."],
	"ocean_bus_shelter": ["Ocean Line", Vector3(1.14, 1.48, .57),
			"№ 27   Паромный причал    06:10 · 06:30 · 06:50\n№ 64   Хилл-Парк    06:05 · 06:35 · 07:05"],
}

var stops := Stops.new()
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
			target.front = -pose.basis.z.normalized()
			target.plate = info[0]
		hub.add_target(self, target)
	stops.build(session.district.motion, hub.targets("Остановка"), session.district.plan)


func actions(target: Dictionary) -> Array:
	var list := [{"id": "read", "label": target.hint}]
	var hub = _hub.get_ref()
	if target.kind == "Остановка":
		list.append_array(hub.rides.options(stops.departures(target)))
		list[0].service = list.size() > 1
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
	for action: Dictionary in list:
		if action.has("at") and _session.ui.minimap.navigation.replaces_pin(action.at):
			action.confirm = "Заменить вашу метку на карте?"
	return list


func perform(target: Dictionary, action: Dictionary, _amount: int) -> Dictionary:
	if action.id == "read":
		var title: String = target.get("plate", target.title)
		if action.get("service", false):
			title += "   ·   Зажмите E для поездки на автобусе"
		return {"title": title, "message": target.text}
	_session.ui.minimap.set_place(action.at, action.label)
	return {"title": action.label, "message": _session.ui.minimap.waypoint_hint()}
