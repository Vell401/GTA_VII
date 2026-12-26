extends RefCounted

## A conversation uses the board's live offers, including a photographer's
## standing spot or a vehicle bay. It never accepts an order on the player's behalf.
const Street := preload("res://scripts/game/interactions/street_objects.gd")


static func available(hub) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var counter = hub.inventory_provider()
	if not counter:
		return result
	for place: Dictionary in counter.work_places():
		if place.approach.is_finite() and not place.title.is_empty():
			result.append(place)
	return result


static func current(hub, previous: Dictionary) -> bool:
	for mark in available(hub):
		if mark.id == previous.id and mark.active == previous.active and mark.number == previous.number \
				and mark.caption == previous.caption and mark.title == previous.title \
				and mark.approach.is_equal_approx(previous.approach):
			return true
	return false


static func protect_pin(action: Dictionary, map, at: Vector3) -> void:
	if map.navigation.replaces_pin(at):
		action.confirm = "Заменить вашу метку на карте?"


static func question(hub, origin: Vector3, previous: String, map) -> Dictionary:
	var action := {"id": "work", "label": "Где подработать?"}
	var offers := available(hub)
	if offers.is_empty():
		return action
	var place := Street.nearest(offers, origin)
	if place.active:
		# The map already tracks this address separately, below the story
		# objective and above the personal pin.
		action.label = "Подскажете адрес по заказу?"
		action.detail = place.caption + " · " + place.title
	else:
		if offers.size() > 1 and place.id == previous and not map.navigation.replaces_pin(place.approach) \
				and map.navigation.manual().is_finite():
			offers.erase(place)
			place = Street.nearest(offers, origin)
			action.label = "А кому ещё нужна помощь?"
		action.detail = place.caption + ("  ·  %d $" % place.reward if place.reward > 0 else "  ·  Без оплаты")
		protect_pin(action, map, place.approach)
	action.place = place
	return action
