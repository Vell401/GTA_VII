extends RefCounted

## Planar intersections are shared only when both surveys meet at the same grade.
## Each port retains its chainage on the original traffic alignment.
class Port:
	var at: Vector2
	var other: Vector2
	var level: float
	var end_level: float
	var along: Vector2
	var right: Vector2
	var cut: Vector2
	var chainage: float
	var road: Dictionary
	var half: float
	var walk: float
	var lanes: int
	var trim := 0.0
	var throat := 0.0
	var mate: Port
	var merge_host: Dictionary = {}

	func _init(a: Vector3, b: Vector3, record: Dictionary, station: float) -> void:
		at = Vector2(a.x, a.z)
		other = Vector2(b.x, b.z)
		level = a.y
		end_level = b.y
		along = at.direction_to(other)
		right = Vector2(-along.y, along.x)
		cut = right
		chainage = station
		road = record
		half = float(record.width) * .5
		walk = float(record.get("sidewalk", 0.0))
		lanes = 0 if record.kind in ["trail", "promenade"] else int(record.get("lanes", 2))

	func rise(distance: float) -> float:
		return lerpf(level, end_level, distance / at.distance_to(other))


var nodes := {}
var links: Array[Port] = []
var underpasses := {}


func read(roads: Array) -> void:
	var segments: Array[Dictionary] = []
	for road: Dictionary in roads:
		var points: PackedVector3Array = road.points
		var distance := 0.0
		for i in range(1, points.size()):
			var a := points[i - 1]
			var b := points[i]
			var p := Vector2(a.x, a.z)
			var step := Vector2(b.x, b.z) - p
			if step.length_squared() < .0001:
				continue
			segments.append({"a": a, "b": b, "p": p, "step": step, "length": step.length(),
					"road": road, "s": distance, "cuts": [0.0, 1.0]})
			distance += step.length()
	for i in segments.size():
		for j in range(i + 1, segments.size()):
			_cut(segments[i], segments[j])
	var edges := {}
	for segment in segments:
		segment.cuts.sort()
		var previous := 0.0
		for end: float in segment.cuts:
			if (end - previous) * float(segment.length) < .02:
				continue
			var a: Vector3 = segment.a.lerp(segment.b, previous)
			var b: Vector3 = segment.a.lerp(segment.b, end)
			var k := _key(a)
			var l := _key(b)
			var edge := [k, l] if k < l else [l, k]
			if not edges.has(edge):
				var start := Port.new(a, b, segment.road, segment.s + previous * segment.length)
				var finish := Port.new(b, a, segment.road, segment.s + end * segment.length)
				start.mate = finish
				finish.mate = start
				links.append(start)
				_add(k, start)
				_add(l, finish)
				edges[edge] = true
			previous = end
	for arms: Array in nodes.values():
		arms.sort_custom(func(a: Port, b: Port) -> bool: return a.along.angle() < b.along.angle())
		if arms.size() == 1:
			_merge(arms.front(), segments)


func release() -> void:
	for port in links:
		port.mate.mate = null
		port.mate = null
	nodes.clear()
	links.clear()


func _add(key: Vector3i, port: Port) -> void:
	if not nodes.has(key):
		nodes[key] = []
	nodes[key].append(port)


func _key(p: Vector3) -> Vector3i:
	var key := Vector3i(roundi(p.x * 32), roundi(p.y * 8), roundi(p.z * 32))
	for row in range(key.y - 1, key.y + 2):
		var neighbor := Vector3i(key.x, row, key.z)
		if nodes.has(neighbor) and absf(nodes[neighbor][0].level - p.y) <= .09:
			return neighbor
	return key


func _cut(a: Dictionary, b: Dictionary) -> void:
	var d: Vector2 = b.p - a.p
	var det: float = a.step.cross(b.step)
	if absf(det) < .0001:
		if absf(d.cross(a.step)) > .01 * float(a.length):
			return
		for s: float in [0.0, 1.0]:
			var ta: float = (d + b.step * s).dot(a.step) / a.step.length_squared()
			_split(a, b, ta, s)
			var tb: float = (-d + a.step * s).dot(b.step) / b.step.length_squared()
			_split(a, b, s, tb)
		return
	var ta := d.cross(b.step) / det
	var tb := d.cross(a.step) / det
	if ta >= 0 and ta <= 1 and tb >= 0 and tb <= 1:
		var rise := lerpf(a.a.y, a.b.y, ta) - lerpf(b.a.y, b.b.y, tb)
		if absf(rise) > 1.0:
			var upper: Dictionary = a if rise > 0 else b
			var lower: Dictionary = b if rise > 0 else a
			if not underpasses.has(upper.road.id):
				underpasses[upper.road.id] = []
			var normal := Vector2(-lower.step.y, lower.step.x) / float(lower.length)
			underpasses[upper.road.id].append({"at": a.p + a.step * ta, "normal": normal,
					"width": float(lower.road.width) * .5 + float(lower.road.get("sidewalk", 0))})
			return
	_split(a, b, ta, tb)


static func _split(a: Dictionary, b: Dictionary, ta: float, tb: float) -> void:
	if ta < -.000001 or ta > 1.000001 or tb < -.000001 or tb > 1.000001:
		return
	if absf(lerpf(a.a.y, a.b.y, ta) - lerpf(b.a.y, b.b.y, tb)) > .09:
		return
	a.cuts.append(clampf(ta, 0, 1))
	b.cuts.append(clampf(tb, 0, 1))


static func _merge(port: Port, segments: Array[Dictionary]) -> void:
	# Slip roads start inside the host carriageway and leave at a shallow angle.
	# Clip the whole slip-road mouth against the surveyed edge of the host.
	if port.lanes != 1:
		return
	var nearest := INF
	for segment in segments:
		if segment.road == port.road or segment.road.kind not in ["avenue", "street", "highway"]:
			continue
		var host: Vector2 = segment.step / segment.length
		var normal := Vector2(-host.y, host.x)
		var offset: float = (port.at - segment.p).dot(normal)
		if offset < 0:
			normal = -normal
		var edge := float(segment.road.width) * .5
		var s: float = (port.at - segment.p).dot(host)
		if s < -.01 or s > float(segment.length) + .01 or absf(offset) > edge + port.half + 1.5:
			continue
		if absf(port.level - lerpf(segment.a.y, segment.b.y, s / segment.length)) > .25:
			continue
		if port.along.dot(normal) <= .015 or absf(offset) >= nearest:
			continue
		port.merge_host = {"position": segment.p + normal * edge, "normal": normal, "road": segment.road,
				"axis": host, "start": segment.p, "station": segment.s, "length": segment.length,
				"level": Vector2(segment.a.y, segment.b.y)}
		nearest = absf(offset)
