extends RefCounted

## Seat profiles in metres, from the slat and casting contact lines in
## tools/streetscape/designs. Both sides of Tide Court are usable.
const StreetObjects := preload("res://scripts/game/interactions/street_objects.gd")
const StreetAction := preload("res://scripts/game/interactions/neighbours/street_action.gd")
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const MODELS := ["palisade_bench", "tide_court_bench", "paseo_refill"]
const TIDE_CENTER := Vector3(0, 0, -2.087991)
const TIDE_RADIUS := 2.48
const SOLIDS := 1 | 2 | 4
const UP := Vector3.UP

var _session: Node
var _hub: WeakRef
var _drink: StreetAction


func setup(session, hub) -> void:
	_session = session
	_hub = weakref(hub)
	for item in StreetObjects.for_plan(session.district.plan, MODELS):
		var pose: Transform3D = item.pose
		# Outside human scale the feet cannot stay planted on the pavement.
		if pose.basis.y.length() < .76 or pose.basis.y.length() > 1.18:
			continue
		if item.id == "paseo_refill":
			if pose.basis.y.length() >= .90 and pose.basis.y.length() <= 1.10:
				var front := -pose.basis.z.normalized()
				hub.add_target(self, {"id": "water." + item.key, "title": "Paseo",
						"kind": "Питьевой фонтанчик", "owner": item.owner, "model": item.id,
						"point": pose * StreetAction.NOZZLE, "front": front, "reach": 1.52,
						"approach": pose * Vector3(-.251, 0, -.224) + front * .415,
						"hint": "Попить воды", "quick": "drink"})
		elif item.id == "palisade_bench":
			_seat(item, "Palisade", "middle", Vector3(0, .45, -.065), Vector3.FORWARD, .25, 1.85)
		else:
			for angle: int in [-34, 0, 34]:
				var normal := Vector3.BACK.rotated(UP, deg_to_rad(angle))
				for side: int in [-1, 1]:
					var place := TIDE_CENTER + normal * (TIDE_RADIUS + side * .23) + UP * .46
					_seat(item, "Tide Court", "%d.%d" % [angle, side], place, normal * side, .25, 1.42)


func _seat(item: Dictionary, title: String, slot: String, local: Vector3,
		direction: Vector3, lip: float, reach: float) -> void:
	var pose: Transform3D = item.pose
	var seat := pose * local
	var front := (pose.basis * direction).normalized()
	var edge := pose * (local.slide(UP) + direction * lip)
	_hub.get_ref().add_target(self, {"id": "bench.%s.%s" % [item.key, slot],
			"title": title, "kind": "Скамья", "owner": item.owner, "model": item.id,
			"seat": seat, "point": seat + UP * .035, "front": front, "reach": reach,
			"approach": edge + front * .415, "hint": "Сесть", "quick": "sit"})


func seated_target() -> Dictionary:
	var action: StreetAction = _session.player.street_action
	return action.exit if action else {}


func advance(_delta: float) -> void:
	if not _drink or _drink == _session.player.street_action:
		return
	if _drink.drunk and _session.player.can_interact():
		_hub.get_ref().prompt.answer({"message": "Вы освежились. Бег на 10%% быстрее ещё %d с." %
				ceili(_session.player.sprint_bonus_left)}, _drink.exit)
	_drink = null


func actions(target: Dictionary) -> Array:
	if target.quick == "drink":
		return [{"id": "drink", "label": "Попить воды", "detail": "Бег на 10% быстрее · 15 с"}]
	if target.quick == "stop":
		return [{"id": "stop", "label": "Отойти от фонтанчика"}]
	if target.quick == "stand":
		return [{"id": "stand", "label": "Встать", "detail": "Также можно начать движение"}]
	return [{"id": "sit", "label": "Сесть", "detail": "E или движение, чтобы встать"}]


func perform(target: Dictionary, action: Dictionary, _amount: int) -> Dictionary:
	var player = _session.player
	if action.id in ["stand", "stop"]:
		if player.street_action:
			player.street_action.rise()
		return {}
	if player.street_action or not player.can_interact() or player._reaction.active:
		return {"ok": false, "message": "Сначала остановитесь."}
	var selected := _placement(target)
	if selected.is_empty():
		return {"ok": false, "message": "Здесь тесно. Попробуйте подойти с другой стороны."}
	player.street_action = StreetAction.new(target, selected)
	if action.id == "drink":
		_drink = player.street_action
	return {}


func _placement(target: Dictionary) -> Dictionary:
	var player: CharacterBody3D = _session.player
	var owner: Node3D = target.owner
	if not is_instance_valid(owner) or not owner.is_visible_in_tree() or owner.is_queued_for_deletion():
		return {}
	var front: Vector3 = target.front
	var water: bool = target.quick == "drink"
	var anchor: Vector3 = target.get("seat", target.point)
	var landing: Vector3 = target.approach
	var start := player.global_position
	var delta := start - anchor
	if delta.dot(front) <= 0 or delta.slide(UP).length() > target.reach or absf(start.y - landing.y) > .25:
		return {}
	if target.model == "palisade_bench":
		var side := owner.global_basis.x
		var shift := side * clampf(owner.to_local(start).x, -.52, .52)
		anchor += shift
		landing += shift
	if not _hub.get_ref().can_see(anchor + UP * .035, owner):
		return {}
	var space := player.get_world_3d().direct_space_state
	var support := owner.to_global(Vector3(-.2, .78, -.03)) if water else anchor
	var contact := _floor(space, support, .12)
	if not contact or (owner != contact.collider and not owner.is_ancestor_of(contact.collider)):
		return {}
	var floor_hit := _floor(space, landing, .23)
	if not floor_hit:
		return {}
	landing = floor_hit.position
	var height := anchor.y - landing.y
	if absf(start.y - landing.y) > .24 or height < (.77 if water else .33) or height > (.96 if water else .565):
		return {}
	# Test both feet and the standing spot on the correct deck, even on a
	# narrow quay. The player's full capsule remains there while seated.
	var across := front.cross(UP)
	for side: int in [-1, 1]:
		if not _floor(space, landing - front * .15 + across * .15 * side, .1):
			return {}
	if not _clear(player, space, landing, anchor, owner):
		return {}
	return {"anchor": anchor, "landing": landing, "front": front}


static func _floor(space: PhysicsDirectSpaceState3D, at: Vector3, distance: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + UP * distance, at - UP * distance, 1)
	var hit := space.intersect_ray(query)
	return hit if hit and hit.normal.y > .89 else {}


func _clear(player: CharacterBody3D, space: PhysicsDirectSpaceState3D,
		landing: Vector3, anchor: Vector3, owner: Node3D) -> bool:
	var room := PhysicsShapeQueryParameters3D.new()
	room.collision_mask = SOLIDS
	room.exclude = [player.get_rid()]
	room.shape = _session.player._capsule.shape
	room.transform.origin = landing + UP * .93
	if not space.intersect_shape(room, 1).is_empty():
		return false
	var origin := player.global_transform
	origin.origin.y = maxf(origin.origin.y, landing.y) + .035
	if player.test_move(origin, (landing - origin.origin).slide(UP)):
		return false
	var torso := CapsuleShape3D.new()
	torso.radius = .235
	torso.height = .96
	room.shape = torso
	room.transform.origin = anchor + UP * .52
	for hit in space.intersect_shape(room, 12):
		if hit.collider != owner and not owner.is_ancestor_of(hit.collider):
			return false
	# Moving pedestrians are solved outside Godot's body broad phase.
	var motion = _session.district.motion
	if motion and motion._contacts:
		for body in motion._contacts._local:
			var actor: Actor = body.actor
			var gap: Vector3 = motion.to_global(actor.at) - landing
			if gap.y >= 1.8 or gap.y <= -actor.height:
				continue
			var heading: Vector3 = motion.global_basis * actor.forward
			if absf(gap.dot(heading)) < actor.half_length + .36 and \
					absf(gap.dot(heading.cross(UP))) < actor.half_width + .36:
				return false
	return true
