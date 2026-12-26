extends RefCounted

## Static points are indexed once, including any cells touched by their
## reach. Providers only have to resample people and other moving targets.
const Player := preload("res://scripts/game/player/player.gd")
const CELL := 6.0
const RETAIN := .13

var player: Player
var places: Array[Dictionary] = []
var groups: Dictionary[String, StaticTargets] = {}
var moving: Array[RefCounted] = []
var seat: RefCounted
var driver: RefCounted
var _cells: Dictionary[Vector2i, Array] = {}
var _ray := PhysicsRayQueryParameters3D.new()


## One play copy owns the same fixed approaches for the map and dispatch.
## Keep registration order for ties. Cars and pedestrians are sampled live.
class StaticTargets:
	var rows: Array[Dictionary] = []
	var points := PackedVector3Array()
	var fronts := PackedVector3Array()

	func add(target: Dictionary) -> void:
		rows.append(target)
		points.append(target.get("approach", Vector3.INF))
		if target.kind == "Магазин":
			fronts.append(target.get("front", Vector3.ZERO))

	func available(i: int) -> bool:
		var row := rows[i]
		return points[i].is_finite() and (not row.has("owner") or (is_instance_valid(row.owner)
				and row.owner.is_inside_tree() and not row.owner.is_queued_for_deletion()))


func _init(visitor: Player) -> void:
	player = visitor
	_ray.collision_mask = 1 | 2
	_ray.hit_from_inside = true


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


func add_target(provider: RefCounted, target: Dictionary) -> void:
	var at: Vector3 = target.point
	var extent := Vector3.ONE * float(target.get("reach", 2.5))
	var low := _cell(at - extent)
	var high := _cell(at + extent)
	var entry := {"provider": provider, "target": target}
	places.append(target)
	if not groups.has(target.kind):
		groups[target.kind] = StaticTargets.new()
	groups[target.kind].add(target)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(entry)


func _clear(from: Vector3, to: Vector3, owner: Node3D) -> bool:
	_ray.from = from
	_ray.to = to
	var hit := player.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return true
	# A target on a thick object does not grant sight through the whole
	# vehicle or building. Only its own surface close to the point counts.
	return owner and (owner == hit.collider or owner.is_ancestor_of(hit.collider)) and \
			hit.position.distance_squared_to(to) < .36


func can_see(point: Vector3, owner: Node3D = null) -> bool:
	var camera := player.camera
	if not camera.is_position_in_frustum(point):
		return false
	var eye := player.global_position + Vector3.UP * Player.View.EYE
	if not _clear(eye, point, owner):
		return false
	# A chase camera may see round a corner that still blocks the player,
	# and the camera itself can be behind a second occluder.
	return camera.global_position.is_equal_approx(eye) or _clear(camera.global_position, point, owner)


func _consider(result: Array[Dictionary], provider: RefCounted, target: Dictionary, keep: String) -> void:
	var at: Vector3 = target.point
	var offset := at - player.global_position
	if not offset.is_finite() or offset.y < -.15 or offset.y > 2.8:
		return
	offset.y = 0
	var reach: float = target.get("reach", 2.5)
	if reach <= 0 or offset.length_squared() > reach * reach:
		return
	if target.has("front") and offset.dot(target.front) >= 0:
		return
	if target.has("owner") and (not is_instance_valid(target.owner) or
			not target.owner.is_visible_in_tree() or target.owner.is_queued_for_deletion()):
		return
	var camera := player.camera
	var aim := -camera.global_basis.z
	var direction := aim.slide(Vector3.UP).normalized().dot(offset.normalized())
	if direction < .06 or not can_see(at, target.get("owner")):
		return
	var center := aim.dot(camera.global_position.direction_to(at))
	var score := direction * .48 + center * 1.65 - offset.length() / reach * .28
	# Keep the advertised door shortcut when a pedestrian crosses the
	# landing. The pedestrian remains selectable in the held-E menu.
	if target.get("preferred", false):
		score += 1.5
	if target.id == keep:
		score += RETAIN
	result.append({"provider": provider, "target": target, "score": score})


func available() -> bool:
	return player.can_interact() or (driver and player.vehicle is Player.View.Car)


func find(keep: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if player.vehicle:
		if driver and player.vehicle is Player.View.Car:
			result.append({"provider": driver, "target": driver.driver_target(player.vehicle)})
		return result
	# Standing up must be possible even when looking away from the bench.
	# Only an occupied seat takes precedence over the normal sight tests.
	if seat:
		var active: Dictionary = seat.seated_target()
		if not active.is_empty():
			var choice := active.duplicate()
			choice.screen_pin = true
			result.append({"provider": seat, "target": choice})
			return result
	var feet := player.global_position
	for entry: Dictionary in _cells.get(_cell(feet), []):
		_consider(result, entry.provider, entry.target, keep)
	for provider in moving:
		for target: Dictionary in provider.nearby(feet):
			_consider(result, provider, target, keep)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.target.id < b.target.id if a.score == b.score else a.score > b.score)
	return result
