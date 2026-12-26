extends RefCounted

## Survey only candidates for the next order. The island contains many
## branches of each brand, including shops attached to Northspan sections.
const Shifts := preload("res://scripts/game/campaign/shifts.gd")
const Photo := preload("res://scripts/game/interactions/commerce/work/press_photo.gd")
var _shops := {}
var _by_target := {}
var _by_model := {}
var _legacy := {}
var _access := {}
var _photos := {}


## A failed leg can rule out every counter of the same kind. Keep this
## result only for the current search, since owners can leave the scene.
class Survey:
	var exhausted := false
	var close_customers := PackedVector2Array()

	func serves_customer(at: Vector3) -> bool:
		var point := Vector2(at.x, at.z)
		for customer in close_customers:
			if point.distance_to(customer) >= 3.0:
				return true
		return false


func _init(targets: Array[Dictionary]) -> void:
	for target in targets:
		if not target.has("model") or not is_instance_valid(target.get("owner")):
			continue
		var key := Shifts.address(target.model, target.owner.global_position)
		if _shops.has(key):
			_access[key] = false # Two copies in exactly one place are ambiguous.
			continue
		var branch := target.duplicate()
		branch.address = key
		_shops[key] = branch
		_by_target[target.id] = key
		_by_model.get_or_add(target.model, []).append(branch)
		var flat := key.left(key.rfind("_"))
		_legacy[flat] = "" if _legacy.has(flat) else key


func resolve(key: String) -> Dictionary:
	var branch: Dictionary = _shops.get(_legacy.get(key, key), {})
	if branch.is_empty() or not is_instance_valid(branch.owner) or not branch.owner.is_inside_tree() \
			or branch.owner.is_queued_for_deletion():
		return {}
	if not _access.has(branch.address):
		_access[branch.address] = _can_stand(branch)
	return branch if _access[branch.address] else {}


func at_target(id: String) -> Dictionary:
	return resolve(_by_target.get(id, ""))


static func _can_stand(branch: Dictionary) -> bool:
	var space: PhysicsDirectSpaceState3D = branch.owner.get_world_3d().direct_space_state
	var feet: Vector3 = branch.approach
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .32,
			feet - Vector3.UP * .32, 1))
	if ground.is_empty() or ground.normal.y < .85 or branch.point.y - ground.position.y > 2.8:
		return false
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = .36
	var room := PhysicsShapeQueryParameters3D.new()
	room.collision_mask = 1
	room.shape = capsule
	room.transform = Transform3D(Basis.IDENTITY, ground.position + Vector3.UP * .94)
	if not space.intersect_shape(room, 1).is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(ground.position + Vector3.UP * 1.65,
			branch.point + branch.front * .06, 1)
	return space.intersect_ray(ray).is_empty()


func frame(branch: Dictionary) -> Dictionary:
	if branch.is_empty() or not Photo.PANELS.has(branch.model):
		return {}
	if not _photos.has(branch.address):
		_photos[branch.address] = Photo.site(branch)
	return _photos[branch.address]


func _nearest(models: Array, from: Vector3) -> Array:
	# Sort distances once in native code. Only exact ties need a comparison
	# of the stable addresses, including shops on different floors.
	var distances := PackedFloat64Array()
	var nearest: Dictionary[float, Dictionary] = {}
	var ties: Dictionary[float, Array] = {}
	for model in models:
		for branch: Dictionary in _by_model.get(model, []):
			var distance := from.distance_squared_to(branch.approach)
			if nearest.has(distance):
				ties.get_or_add(distance, [nearest[distance]]).append(branch)
			else:
				distances.append(distance)
				nearest[distance] = branch
	distances.sort()
	var sorted := []
	for distance in distances:
		if ties.has(distance):
			var row := ties[distance]
			row.sort_custom(func(a, b): return a.address < b.address)
			sorted.append_array(row)
		else:
			sorted.append(nearest[distance])
	return sorted


func _next(models: Array, source: Dictionary, previous: String, round_index: int,
		survey: Survey, photo := false) -> Dictionary:
	var candidates := []
	var short_leg := []
	var reachable := false
	var filter_bakeries := not survey.close_customers.is_empty() and models == Shifts.BAKERIES
	var close_customers := PackedVector2Array()
	for branch: Dictionary in _nearest(models, source.approach):
		if resolve(branch.address).is_empty() or (photo and frame(branch).is_empty()):
			continue
		if filter_bakeries and not survey.serves_customer(branch.owner.global_position):
			continue
		reachable = true
		var delta: Vector3 = source.owner.global_position - branch.owner.global_position
		var distance := Vector2(delta.x, delta.z).length()
		if distance < 3:
			if models == Shifts.CUSTOMERS:
				var at: Vector3 = branch.owner.global_position
				close_customers.append(Vector2(at.x, at.z))
			continue
		if distance < 12:
			short_leg.append(branch)
		else:
			candidates.append(branch)
		if candidates.size() >= 4:
			break
	if candidates.size() < 2:
		candidates.append_array(short_leg)
	if candidates.is_empty():
		# A target closer than 3 m may still work from another counter.
		survey.exhausted = not reachable
		if not close_customers.is_empty():
			survey.close_customers = close_customers
		return {}
	var next := round_index % candidates.size()
	if candidates[next].address == previous:
		next = (next + 1) % candidates.size()
	return candidates[next]


func proposal(source: Dictionary, state: Dictionary, survey := Survey.new()) -> Dictionary:
	if source.is_empty() or not state.active.is_empty():
		return {}
	var work := Shifts.BREAKFAST if source.model == "citrus_market" else Shifts.PRESS
	if work == Shifts.PRESS and source.model not in Shifts.PUBLISHERS:
		return {}
	var last: Array = state.last.get(work, ["", "", ""])
	var round_index: int = state.completed.get(work, 0)
	var pickup := _next(Shifts.SIGNS if work == Shifts.PRESS else Shifts.BAKERIES,
			source, last[1], round_index, survey, work == Shifts.PRESS)
	if pickup.is_empty():
		return {}
	var final := source
	if work == Shifts.BREAKFAST:
		final = _next(Shifts.CUSTOMERS, pickup, last[2], round_index, survey)
		if final.is_empty() and not survey.exhausted:
			# All reachable customers share a block with this bakery. We now
			# know the full set and can filter the other bakeries in one pass.
			pickup = _next(Shifts.BAKERIES, source, last[1], round_index, survey)
			if not pickup.is_empty():
				final = _next(Shifts.CUSTOMERS, pickup, last[2], round_index, survey)
		if final.is_empty():
			return {}
	var stops := [source.address, pickup.address, final.address]
	var reward := Shifts.quote(work, stops)
	if reward <= 0:
		return {}
	return {"work": work, "stops": stops, "reward": reward, "number": state.number + 1}


func offers(home: Vector3, state: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for group in [["citrus_market"], Shifts.PUBLISHERS]:
		var survey := Survey.new()
		for branch: Dictionary in _nearest(group, home):
			var offer := proposal(resolve(branch.address), state, survey)
			if not offer.is_empty():
				result.append(offer)
				break
			if survey.exhausted:
				break
	return result
