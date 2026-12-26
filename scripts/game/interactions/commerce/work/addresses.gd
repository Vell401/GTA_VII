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
	if branch.is_empty() or not is_instance_valid(branch.owner) or not branch.owner.is_inside_tree():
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
	var sorted := []
	for model in models:
		sorted.append_array(_by_model.get(model, []))
	sorted.sort_custom(func(a, b):
		var left := from.distance_squared_to(a.approach)
		var right := from.distance_squared_to(b.approach)
		return left < right if left != right else a.address < b.address)
	return sorted


func _next(models: Array, source: Dictionary, previous: String, round_index: int, photo := false) -> Dictionary:
	var candidates := []
	var short_leg := []
	for branch: Dictionary in _nearest(models, source.approach):
		if resolve(branch.address).is_empty() or (photo and frame(branch).is_empty()):
			continue
		var delta: Vector3 = source.owner.global_position - branch.owner.global_position
		var distance := Vector2(delta.x, delta.z).length()
		if distance < 3:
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
		return {}
	var next := round_index % candidates.size()
	if candidates[next].address == previous:
		next = (next + 1) % candidates.size()
	return candidates[next]


func proposal(source: Dictionary, state: Dictionary) -> Dictionary:
	if source.is_empty() or not state.active.is_empty():
		return {}
	var work := Shifts.BREAKFAST if source.model == "citrus_market" else Shifts.PRESS
	if work == Shifts.PRESS and source.model not in Shifts.PUBLISHERS:
		return {}
	var last: Array = state.last.get(work, ["", "", ""])
	var round_index: int = state.completed.get(work, 0)
	var pickup := _next(Shifts.SIGNS if work == Shifts.PRESS else Shifts.BAKERIES,
			source, last[1], round_index, work == Shifts.PRESS)
	if pickup.is_empty():
		return {}
	var final := source if work == Shifts.PRESS else _next(Shifts.CUSTOMERS, pickup, last[2], round_index)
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
		for branch: Dictionary in _nearest(group, home):
			var offer := proposal(resolve(branch.address), state)
			if not offer.is_empty():
				result.append(offer)
				break
	return result
