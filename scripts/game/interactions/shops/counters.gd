extends RefCounted

## Shoe positions in the GLB's own coordinates, including its finished floor.
## The customer's approach gives each clerk a natural direction even on
## bevelled corners or inside a rotated Northspan fitting.
const Motion := preload("res://scripts/mobility/city_motion.gd")
const Look := Motion.Crowd.Cast.Look
const CART := "paloma_coffee_cart"
const STREET_COUNTERS := [CART, "huerta_fruit_stall", "sol_gelato"]
const STALL_LOOKS := {
	"huerta_fruit_stall": [Look.BRETON, Look.MARKET, Look.BARISTA, Look.VARSITY],
	"sol_gelato": [Look.BARISTA, Look.CLUB, Look.BRETON, Look.MARKET],
}
const MARKS := {
	"sienna_tailor": [Vector3(-2.02, .18, -3.34), Look.CLUB, "98334b", 1.],
	"paper_nautilus": [Vector3(-.65, .165, -6.32), Look.PHOTOGRAPHER, "d7a260", .99],
	"citrus_market": [Vector3(3.85, .18, -2.62), Look.VARSITY, "317559", 1.035],
	"manta_diner": [Vector3(1.52, .195, -.47), Look.BARISTA, "b84a34", .99],
	"bayglass_florist": [Vector3(2.50, .17, -1.92), Look.BRETON, "49786d", 1.01],
	"sunset_laundrette": [Vector3(2.85, .155, -2.08), Look.CLUB, "d89238", 1.025],
	"huerta_fruit_stall": [Vector3(.06, 0, .69), Look.BRETON, "a73143", 1.01],
	"sol_gelato": [Vector3(-.09, 0, .98), Look.BARISTA, "138c85", 1.],
	CART: [Vector3(.10, 0, .94), Look.BARISTA, "28695f", 1.02],
	"redwood_corner": [Vector3(1.94, .16, -1.05), Look.BARISTA, "99623b", 1.],
	"seafoam_cycles": [Vector3(.20, .136, -.44), Look.CLUB, "32616c", 1.025],
	"poppy_surf": [Vector3(-1.25, .12, 1.58), Look.RUNNER, "d85c53", 1.01],
	"dawn_petrol": [Vector3(-6.57, .161, 7.63), Look.CREW, "d66733", 1.01],
	"tidal_fishmarket": [Vector3(4.71, .11, -2.18), Look.MARINER, "ce872d", 1.045],
	"side_b_records": [Vector3(3.75, .185, -3.11), Look.VARSITY, "613f72", 1.025],
	"alameda_mercado": [Vector3(-3.48, .054, -2.35), Look.CLUB, "467662", 1.03],
	"arena_surf_club": [Vector3(.30, .088, .50), Look.RUNNER, "d85b45", 1.015],
	"lirio_atelier": [Vector3(1.65, .09, 5.85), Look.CLUB, "cd8140", .99],
	"rivet_toolroom": [Vector3(-.2, .04, 2.92), Look.CREW, "b56636", 1.02],
	"rosal_courtyard": [Vector3(-5.72, .09, -3.78), Look.BARISTA, "9e4351", 1.],
}
const LIMIT := 4
const ENTER := 23.0
const EXIT := 27.0


class Station:
	var shop: Dictionary
	var feet: Vector3
	var facing: Vector3
	var distance: float
	var variation := -1
	var checked := false
	var clear := false

	func live() -> bool:
		return is_instance_valid(shop.owner) and shop.owner.is_inside_tree() and shop.owner.is_visible_in_tree() \
				and not shop.owner.is_queued_for_deletion()


var cells: Dictionary[Vector2i, Array] = {}
var styles: Dictionary[String, int] = {}
var _motion: Motion
var _room := PhysicsShapeQueryParameters3D.new()
var _lanes: Dictionary[Motion.Course, AABB] = {}


func _init(district: Node3D, shops: Array[Dictionary]) -> void:
	_motion = district.motion
	for shop in shops:
		if not MARKS.has(shop.model):
			continue
		var pose: Transform3D = shop.owner.global_transform
		if pose.basis.y.normalized().y < .999:
			continue
		var station := Station.new()
		station.shop = shop
		station.feet = pose * MARKS[shop.model][0]
		station.facing = (shop.approach - station.feet).slide(Vector3.UP).normalized()
		if station.facing.is_zero_approx():
			continue
		if STALL_LOOKS.has(shop.model):
			station.variation = _stall_variant(station)
		cells.get_or_add(_cell(station.feet), []).append(station)
		if not styles.has(shop.model):
			styles[shop.model] = styles.size() * LIMIT
	if _motion:
		for id: String in STREET_COUNTERS:
			if styles.has(id):
				_index_lanes()
				break
	var body := CapsuleShape3D.new()
	body.height = 1.83
	body.radius = .32
	_room.shape = body
	_room.collision_mask = 1


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / EXIT), floori(point.z / EXIT))


## Assign a permanent look when the plan opens. Adjacent pitches should
## not have the same clerk when an alternative is still available.
func _stall_variant(station: Station) -> int:
	var center := _cell(station.feet)
	var used := {}
	for x in range(center.x - 1, center.x + 2):
		for z in range(center.y - 1, center.y + 2):
			for other: Station in cells.get(Vector2i(x, z), []):
				if other.shop.model == station.shop.model and other.feet.distance_squared_to(station.feet) < EXIT * EXIT:
					used[other.variation] = true
	var first := posmod(hash([station.shop.model, station.feet.snapped(Vector3.ONE * .01)]), LIMIT)
	for i in LIMIT:
		var slot := (first + i) % LIMIT
		if not used.has(slot):
			return slot
	return first


func nearest(eye: Vector3, current: Dictionary, serving: String) -> Array[Station]:
	var center := _cell(eye)
	var nearby: Array[Station] = []
	for x in range(center.x - 1, center.x + 2):
		for z in range(center.y - 1, center.y + 2):
			for station: Station in cells.get(Vector2i(x, z), []):
				var id: String = station.shop.id
				var keep := current.has(id)
				var distance := eye.distance_squared_to(station.feet)
				if distance > (EXIT * EXIT if keep else ENTER * ENTER) or not station.live():
					continue
				if not station.checked:
					station.clear = _standing_room(station)
					station.checked = true
				if station.clear:
					station.distance = -1. if serving == id else distance * (.87 if keep else 1.)
					nearby.append(station)
	nearby.sort_custom(func(a: Station, b: Station): return a.distance < b.distance)
	if nearby.size() > LIMIT:
		nearby.resize(LIMIT)
	return nearby


## An edited plan may put a planter behind a cart, lift it over a kerb, or
## run a pedestrian lane through the pitch. Probe once when this cell is
## first visited. A clerk is visual only, never a body or an extra target.
func _standing_room(station: Station) -> bool:
	var shop := station.shop
	var space: PhysicsDirectSpaceState3D = shop.owner.get_world_3d().direct_space_state
	var side := station.facing.cross(Vector3.UP)
	var grade := 0.
	for i: float in [-1., 1.]:
		var sole := station.feet + side * (.12 * i) + station.facing * (.025 - .06 * i)
		var ray := PhysicsRayQueryParameters3D.create(sole + Vector3.UP * .12, sole - Vector3.UP * .12, 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < .98:
			return false
		if shop.model not in STREET_COUNTERS and not shop.owner.is_ancestor_of(hit.collider):
			return false
		if i == 1 and absf(grade - hit.position.y) > .02:
			return false
		grade = hit.position.y
	station.feet.y = grade
	_room.transform = Transform3D(Basis.IDENTITY, station.feet + Vector3.UP * .95)
	if not space.intersect_shape(_room, 1).is_empty():
		return false
	return shop.model not in STREET_COUNTERS or _off_path(station.feet)


## A walking line can serve many people. Bound each distinct centreline
## once, rather than revisiting the island's whole crowd at each new cart.
func _index_lanes() -> void:
	for actor in _motion.actors:
		if actor.mode == "walk":
			_lanes[actor.path] = AABB()
	if _motion._contacts and _motion._contacts.promenade:
		for actor in _motion._contacts.promenade.walkers:
			_lanes[actor.path] = AABB()
	for path in _lanes:
		var bounds := AABB(path.points[0], Vector3.ZERO)
		var margin := 0.
		for i in path.points.size():
			bounds = bounds.expand(path.points[i])
			margin = maxf(margin, path._margins[i])
		_lanes[path] = bounds.grow(.93 + margin)


func _off_path(feet: Vector3) -> bool:
	if not is_instance_valid(_motion):
		return true
	var at := _motion.to_local(feet)
	for path in _lanes:
		if not _lanes[path].has_point(at):
			continue
		for i in range(1, path.points.size()):
			var nearest := Geometry3D.get_closest_point_to_segment(at, path.points[i - 1], path.points[i])
			var width := .93 + maxf(path._margins[i - 1], path._margins[i])
			if at.distance_squared_to(nearest) < width * width:
				return false
	return true
