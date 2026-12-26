extends RefCounted

## A short list for the paused map. The backpack guide still offers the
## full directory by shop name. Distances here include changes of floor.
const Street := preload("res://scripts/game/interactions/street_objects.gd")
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


static func collect(session: Node, origin: Vector3, work: Array[Dictionary]) -> Array[Place]:
	var result: Array[Place] = []
	for offer in work:
		result.append(Place.new(WORK[offer.work], offer, origin))
	var groups := {}
	for target: Dictionary in session.interactions.targets():
		if not CATEGORIES.has(target.kind) or not target.has("approach"):
			continue
		var kind: Kind = CATEGORIES[target.kind]
		if kind == Kind.SHOP and target.get("model") in ["sienna_tailor", "sunset_laundrette"]:
			kind = Kind.SERVICE
		if not groups.has(kind):
			var empty: Array[Dictionary] = []
			groups[kind] = empty
		groups[kind].append(target)
	# The start flag stays where the play copy began. The door follows the
	# parked Suntrail, even if the player drove it across the district.
	for vehicle: Node3D in session.district.parked:
		if not is_instance_valid(vehicle) or vehicle.get_meta(&"model_id") != "mesa_suntrail":
			continue
		if session.outing and vehicle != session.outing._base:
			continue
		var doors: Array[Vector3] = vehicle.access_points()
		if doors.is_empty():
			continue
		var at := vehicle.to_global(doors[0])
		var homes: Array[Dictionary] = []
		if not groups.has(Kind.HOME):
			groups[Kind.HOME] = homes
		groups[Kind.HOME].append({"title": "Mesa Suntrail", "point": at, "approach": at, "owner": vehicle})
	for kind: Kind in TITLES:
		if groups.has(kind):
			var nearest := Street.nearest(groups[kind], origin)
			if not nearest.is_empty():
				result.append(Place.new(kind, nearest, origin))
	return result
