extends RefCounted

## A printed timetable may outlive its line. Offer only consecutive calls
## of a Baylink already present in the play copy, on the side with the doors.
const Motion := preload("res://scripts/mobility/city_motion.gd")
const Actor := Motion.Actor
const UP := Vector3.UP
const DIRECTIONS := ["на север", "на восток", "на юг", "на запад"]


class Stop:
	var along: float
	var at: Vector3
	var forward: Vector3
	var signs: Array[Dictionary] = []
	var title: String

	func _init(motion: Motion, path: Motion.Course, s: float) -> void:
		along = s
		at = motion.to_global(path.sample(s))
		forward = (motion.global_basis * path.heading(s, 2.1)).slide(UP).normalized()

	func matches(sign: Dictionary) -> bool:
		if at.distance_squared_to(sign.approach) > 14.0 * 14.0:
			return false
		var delta: Vector3 = sign.owner.global_position - at
		var right := forward.cross(UP)
		var offset := delta.dot(right)
		# Northspan mounts the post up to 7.8 m ahead of the bay centre.
		# On the island some shelters stand behind a second pedestrian path.
		return absf(delta.y) < .42 and offset >= 1.65 and offset <= 10.0 \
				and absf(delta.dot(forward)) <= 8.0 and right.dot(sign.front) < -.85

	func label(buildings: Array[Dictionary]) -> void:
		var right := forward.cross(UP)
		var limit := 34.0 * 34.0
		for building in buildings:
			var delta: Vector3 = building.at - at
			if absf(delta.y) > 1.5 or delta.dot(right) < 3.0 or delta.length_squared() >= limit:
				continue
			limit = delta.length_squared()
			title = building.name
		if title.is_empty():
			var heading := roundi(atan2(forward.x, -forward.z) * 2.0 / PI)
			title = "%s · %s" % [signs[0].plate, DIRECTIONS[posmod(heading, 4)]]
		for sign in signs:
			sign.title = title


class Leg:
	var origin: Stop
	var destination: Stop
	var metres: float
	var line: String
	var buses: Array[Actor]

	func _init(a: Stop, b: Stop, distance: float, name: String, fleet: Array[Actor]) -> void:
		origin = a
		destination = b
		metres = distance
		line = name
		buses = fleet


var _by_sign: Dictionary[String, Array] = {}


func departures(sign: Dictionary) -> Array:
	return _by_sign.get(sign.id, [])


func build(motion: Motion, signs: Array[Dictionary], plan) -> void:
	_by_sign.clear()
	if not motion or signs.is_empty():
		return
	var routes := {}
	for actor in motion.actors:
		if actor.mode == "bus" and actor.id == Actor.BUS and actor.path.stations.size() >= 2:
			if not routes.has(actor.path):
				var group: Array[Actor] = []
				routes[actor.path] = group
			routes[actor.path].append(actor)
	if routes.is_empty():
		return
	var buildings: Array[Dictionary] = []
	for item: Dictionary in plan.objects + plan.layout.roadside_objects():
		var entry: Dictionary = plan.catalog.entry(item.id)
		if entry.get("group") == "architecture":
			buildings.append({"name": entry.name, "at": motion.to_global(item.pose.origin)})
	for path: Motion.Course in routes:
		var name := "Baylink"
		for row in motion.itineraries:
			# An automatic trip may follow the same points as a named line.
			if row.mode == "bus" and row.has("name") and is_same(row.points, path.points):
				if not row.name.strip_edges().is_empty():
					name = row.name.strip_edges()
				break
		_index(motion, routes[path], signs, buildings, name)


func _index(motion: Motion, buses: Array[Actor], signs: Array[Dictionary],
		buildings: Array[Dictionary], line: String) -> void:
	var first := buses[0]
	var path := first.path
	var calls: Array[Stop] = []
	for s in path.stations:
		# A loop repeats the first call at the closing vertex. An open
		# service stops with the whole body still inside its end points.
		if path.loop and s >= path.length - .01 and path.stations[0] < .01:
			continue
		var stop := Stop.new(motion, path, clampf(s, first.first, first.last))
		for sign in signs:
			if stop.matches(sign):
				stop.signs.append(sign)
		calls.append(stop)
	for i in calls.size() if path.loop else calls.size() - 1:
		var a := calls[i]
		var b := calls[(i + 1) % calls.size()]
		if a.signs.is_empty() or b.signs.is_empty() or a.at.distance_to(b.at) < first.half_length * 2:
			continue
		if a.signs.any(func(sign): return b.signs.has(sign)):
			continue
		if a.title.is_empty():
			a.label(buildings)
		if b.title.is_empty():
			b.label(buildings)
		var distance := b.along - a.along
		var leg := Leg.new(a, b, distance + path.length if distance < 0 else distance, line, buses)
		for sign in a.signs:
			_by_sign.get_or_add(sign.id, []).append(leg)
