extends RefCounted

## A short list for the paused map. The backpack guide still offers the
## full directory by shop name. Distances here include changes of floor.
const Street := preload("res://scripts/game/interactions/street_objects.gd")
const StaticTargets := preload("res://scripts/game/interactions/focus.gd").StaticTargets
enum Kind { BREAKFAST, PRESS, FLOWERS, BANK, SHOP, SERVICE, HOME, WATER, BENCH, STOP, SIGN, TAXI }
const WORK := {"breakfast": Kind.BREAKFAST, "press": Kind.PRESS, "bayglass_delivery": Kind.FLOWERS,
		"sunline_ride": Kind.TAXI}
const CATEGORIES := {
	"Банкомат": Kind.BANK, "Магазин": Kind.SHOP, "Питьевой фонтанчик": Kind.WATER,
	"Скамья": Kind.BENCH, "Остановка": Kind.STOP, "Указатель": Kind.SIGN,
}
const TITLES := {
	Kind.BANK: "Банкомат", Kind.SHOP: "Магазин", Kind.SERVICE: "Примерочная",
	Kind.HOME: "Дом на колёсах", Kind.WATER: "Питьевой фонтанчик",
	Kind.BENCH: "Скамья", Kind.STOP: "Расписание", Kind.SIGN: "Указатель",
}


class Place:
	var kind: Kind
	var label: String
	var title: String
	var at: Vector3
	var distance: float
	var rise: float
	var reward := -1
	var tip := 0
	var active := false

	func _init(type: Kind, target: Dictionary, origin: Vector3) -> void:
		kind = type
		label = target.get("caption", TITLES.get(kind, ""))
		title = target.title
		at = target.approach
		distance = origin.distance_to(at)
		rise = at.y - origin.y
		reward = target.get("reward", -1)
		tip = target.get("tip", 0)
		active = target.get("active", false)


## The same shop list supplies two map rows. Only a nearer candidate
## needs a live owner check or even a lookup of the model name.
static func _nearest(group: StaticTargets, kind: Kind, origin: Vector3, found: Dictionary) -> void:
	var best := INF
	var fitting := INF if kind == Kind.SHOP else -INF
	for i in group.points.size():
		var gap := origin.distance_squared_to(group.points[i])
		if (gap >= best and gap >= fitting) or not group.available(i):
			continue
		var row := group.rows[i]
		if kind == Kind.SHOP and row.get("model") in ["sienna_tailor", "sunset_laundrette"]:
			if gap < fitting:
				fitting = gap
				found[Kind.SERVICE] = row
		elif gap < best:
			best = gap
			found[kind] = row


static func collect(session: Node, origin: Vector3, work: Array[Dictionary]) -> Array[Place]:
	var result: Array[Place] = []
	for offer in work:
		result.append(Place.new(WORK[offer.work], offer, origin))
	var found := {}
	for name: String in CATEGORIES:
		var group: StaticTargets = session.interactions.static_targets(name)
		if group:
			_nearest(group, CATEGORIES[name], origin, found)
	# The start flag stays where the play copy began. The door follows the
	# parked Suntrail, even if the player drove it across the district.
	var homes: Array[Dictionary] = []
	# Validate before a typed cast: a removed coach can still have a
	# stale entry in the parked list until it is rebuilt.
	for vehicle in session.district.parked:
		if not is_instance_valid(vehicle) or vehicle.get_meta(&"model_id") != "mesa_suntrail" \
				or not vehicle.is_inside_tree() or vehicle.is_queued_for_deletion():
			continue
		if session.outing and vehicle != session.outing._base:
			continue
		var doors: Array[Vector3] = vehicle.access_points()
		if doors.is_empty():
			continue
		var at: Vector3 = vehicle.to_global(doors[0])
		homes.append({"title": "Mesa Suntrail", "point": at, "approach": at, "owner": vehicle})
	if not homes.is_empty():
		found[Kind.HOME] = Street.nearest(homes, origin)
	for kind: Kind in TITLES:
		if found.has(kind):
			result.append(Place.new(kind, found[kind], origin))
	return result
