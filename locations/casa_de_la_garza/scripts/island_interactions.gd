extends RefCounted

## Adapter for the island's E prompt. The house still owns all operating
## distances, sweep guards, animations, sounds and saved switch positions.
const Player := preload("res://scripts/game/player/player.gd")
const ID := "casa_de_la_garza"
const TITLES := {
	"pool": "Бассейн", "archive": "Книжный шкаф",
	"armory": "Гардероб", "armory_drawer": "Ящик коллекции",
	"glasshouse": "Витрина", "bunker": "Вентиляционная решётка",
	"heron_clock": "Механическая цапля", "moon_negative": "Фотонегатив",
	"bunker_radio": "Радиоприёмник", "record": "Проигрыватель", "tap": "Ванна",
}
# The secret switches specify *foot* positions. Aim at the brasswork and
# the return jambs on the two sides, which remain reachable with leaves open.
const MARKERS := {
	"armory": [Vector3(-13.19, 1.37, -25.58), Vector3(-12.31, 1.36, -26.91)],
	"glasshouse": [Vector3(12.07, -3.48, 5.85), Vector3(12.76, -3.46, 6.54)],
	"bunker": [Vector3(-12.38, -3.63, 9.57), Vector3(-14.53, -3.56, 9.45)],
}

var _player: Player
var _homes: Array[Node3D] = []


func setup(session, _controller) -> void:
	_player = session.player
	var plan = session.district.plan
	for i in plan.objects.size():
		if plan.objects[i].id != ID:
			continue
		var home: Node3D = plan.node_for("object", i)
		if not is_instance_valid(home) or not home.has_method(&"interaction_hint"):
			continue
		# Keep protecting a moving panel even after the reticle leaves its
		# switch or the player steps into the opening from the other side.
		home.visitor = _player
		home.secrets.visitor = _player
		_homes.append(home)


func nearby(feet: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _homes.is_empty() or not is_instance_valid(_player) or not _player.can_interact() or _player.street_action:
		return result
	for home in _homes:
		if not is_instance_valid(home) or not home.is_inside_tree() or home.is_queued_for_deletion():
			continue
		var p := home.to_local(feet)
		if absf(p.x) > 39 or absf(p.z) > 35 or p.y > 2.0 or p.y < -7.5:
			continue
		var target := _target(home, p)
		if not target.is_empty() and not _player.door_in_reach():
			result.append(target)
	return result


func _target(home: Node3D, p: Vector3) -> Dictionary:
	var caption: String = home.interaction_hint(_player)
	if not caption.begins_with("E · "):
		# Occupied sweep volumes have a warning but no usable switch.
		return {}
	var key := ""
	var side := 0
	var point := Vector3.ZERO
	var control: int = home._control(p)
	if control >= 0:
		key = "pool" if control == 0 else "archive"
		var outer: Vector3 = home.POOL_OUT if control == 0 else home.ARCHIVE_OUT
		var inner: Vector3 = home.POOL_IN if control == 0 else home.ARCHIVE_IN
		side = int(p.distance_squared_to(inner) < p.distance_squared_to(outer))
		point = (inner if side else outer) + Vector3.UP * 1.25
	else:
		key = home.secrets._nearest(p)
		if MARKERS.has(key):
			var switches: Array = home.secrets.doors[key].switches
			side = int(p.distance_squared_to(switches[1].at) < p.distance_squared_to(switches[0].at))
			point = MARKERS[key][side]
		else:
			match key:
				"armory_drawer":
					var drawer: Node3D = home.secrets.doors[key].leaves[0].body
					point = home.to_local(drawer.to_global(Vector3(0, .035, .405)))
				"heron_clock":
					point = home.to_local(home.glasshouse.bird.global_position) + Vector3.UP * .58
				"moon_negative":
					point = home.to_local(home.glasshouse.viewer.global_position)
				"bunker_radio":
					point = Vector3(-25.58, -4.42, 7.07)
				_:
					match home.activities._control(p):
						0:
							key = "record"
							point = home.to_local(home.activities.record.global_position)
						1:
							key = "tap"
							point = home.activities.SPOUT
						_:
							return {}
	return {"id": "garza.%d.%s.%d" % [home.get_instance_id(), key, side],
			"kind": "Каса-де-ла-Гарса", "title": TITLES[key], "owner": home,
			"point": home.to_global(point), "reach": 3.3, "quick": "use",
			"hint": caption.trim_prefix("E · ")}


func actions(target: Dictionary) -> Array:
	return [{"id": "use", "label": target.hint}]


func perform(target: Dictionary, action: Dictionary, _amount: int) -> Dictionary:
	# A held key can outlive a change of side or switch state. Never turn
	# that release into an operation on the other face of a closed wall.
	if action.id == "use" and is_instance_valid(_player):
		for now in nearby(_player.global_position):
			if now.id == target.id and now.hint == action.label:
				return {"ok": now.owner.interact(_player)}
	return {"ok": false}
