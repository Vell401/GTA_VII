extends RefCounted

## Metres in city coordinates. The mesh, picking, prop placement and static
## export all use this same one-metre lattice and top-left → bottom-right split.
const RoadGrade := preload("res://scripts/terrain/terrain_roads.gd")
const TILE := 24
const BRUSHES := ["raise", "lower", "smooth"]
const EDGES := ["wall", "rock", "embankment"]
const MAX_POINTS := 4096
const LIMIT := 13000

var active := {} # Vector2i → true, only where a change of elevation is possible.
var edges: Array[Dictionary] = []
var roads := RoadGrade.new(TILE, active)
var _edits := {}
var _smooth_areas := []
var _history_samples := {}


static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= low and value <= high


static func _pair(value: Variant, low: float, high: float) -> bool:
	return value is Array and value.size() == 2 and _number(value[0], low, high) and _number(value[1], low, high)


static func validate(row: Dictionary) -> bool:
	var op: Variant = row.get("op")
	if not op is String: return false
	if op == "roads":
		return row.get("enabled", true) is bool and _number(row.get("feather", 5), 1, 128)
	if op == "flatten":
		return _pair(row.get("center"), -LIMIT, LIMIT) and _pair(row.get("size"), .5, 512) \
				and _number(row.get("height"), -1000, 1000) and _number(row.get("feather", 4), 0, 128) \
				and _number(row.get("yaw", 0), -TAU * 100, TAU * 100)
	var brush: bool = op in BRUSHES
	if not (brush or op in EDGES) or not row.get("points") is Array:
		return false
	if row.points.size() < (1 if brush else 2) or row.points.size() > MAX_POINTS:
		return false
	for i in row.points.size():
		if not _pair(row.points[i], -LIMIT, LIMIT):
			return false
		if not brush and i > 0 and _xz(row.points[i]).is_equal_approx(_xz(row.points[i - 1])):
			return false
	if brush:
		return _number(row.get("radius"), 1, 128) and _number(row.get("strength"), 0, 1 if op == "smooth" else 100) \
				and row.strength > 0
	return _number(row.get("height"), .25, 40) and _number(row.get("width", 4), 1, 100) \
			and (op != "wall" or row.get("material", "concrete") in ["concrete", "stone", "brick"])


static func _xz(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


static func _key(p: Vector2) -> Vector2i:
	return Vector2i((p / TILE).floor())


func _init(layout: Variant = null, rows: Array = [], basins: Array = []) -> void:
	if rows.is_empty():
		return
	var fit := true
	var feather := 5.0
	for i in rows.size():
		var row: Dictionary = rows[i]
		if row.op == "roads":
			fit = row.get("enabled", true)
			feather = row.get("feather", 5.0)
		elif row.op == "flatten":
			_pad(row, i)
		else:
			_path(row, i)
	roads.build(layout, basins, fit, feather)


func _add(key: Vector2i, edit: Dictionary) -> void:
	if not active.has(key):
		active[key] = true
		_edits[key] = []
	_edits[key].append(edit)


func _pad(row: Dictionary, order: int) -> void:
	var center := _xz(row.center)
	var half := _xz(row.size) * .5
	var yaw: float = row.get("yaw", 0)
	var feather: float = row.get("feather", 4)
	var extent := half * absf(cos(yaw)) + Vector2(half.y, half.x) * absf(sin(yaw)) + Vector2.ONE * (feather + 1.0)
	var low := _key(center - extent)
	var high := _key(center + extent)
	var edit := {"op": "flatten", "order": order, "center": center, "half": half,
			"yaw": yaw, "height": float(row.height), "feather": feather}
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			_add(Vector2i(x, z), edit)


func _path(row: Dictionary, order: int) -> void:
	var brush: bool = row.op in BRUSHES
	var edit := {"op": row.op, "order": order}
	var radius: float
	if brush:
		radius = row.radius
		edit.radius = radius
		edit.strength = float(row.strength) * (-1 if row.op == "lower" else 1)
	else:
		edit.height = float(row.height)
		edit.width = float(row.get("width", 4))
		edit.crest = 2.0 if row.op == "wall" else edit.width + 1.5
		edit.flat = edit.width if row.op == "wall" else 1.5
		edit.runout = maxf(3.0, edit.height * 1.7)
		radius = edit.crest + edit.flat + edit.runout
		if not edges.is_empty() and edges[-1].order == order - 1:
			_join(edit, edges[-1].row.points, row.points)
	# Keep only the relevant pairs in each tile. Appending a point to a long
	# stroke leaves the recipes (and the mesh resources) at its start intact.
	var local := {}
	var points: Array = row.points
	for i in maxi(1, points.size() - 1):
		var a := _xz(points[i])
		var b := _xz(points[mini(i + 1, points.size() - 1)])
		var influence := radius + 1.01
		var low := _key(a.min(b) - Vector2.ONE * influence)
		var high := _key(a.max(b) + Vector2.ONE * influence)
		for z in range(low.y, high.y + 1):
			# Bound each scanline of a long diagonal independently.
			var start_x := low.x
			var end_x := high.x
			if absf(b.y - a.y) > TILE:
				var r := Vector2(z * TILE - influence, (z + 1) * TILE + influence)
				var t := ((r - Vector2.ONE * a.y) / (b.y - a.y)).clamp(Vector2.ZERO, Vector2.ONE)
				var xz := Vector2.ONE * a.x + t * (b.x - a.x)
				start_x = floori((minf(xz.x, xz.y) - influence) / TILE)
				end_x = floori((maxf(xz.x, xz.y) + influence) / TILE)
			for x in range(start_x, end_x + 1):
				var key := Vector2i(x, z)
				var center := (Vector2(key) + Vector2.ONE * .5) * TILE
				var nearest := a if a == b else Geometry2D.get_closest_point_to_segment(center, a, b)
				if center.distance_to(nearest) > influence + TILE * .708:
					continue
				if not local.has(key):
					local[key] = edit.duplicate()
					local[key].pairs = PackedVector2Array()
					_add(key, local[key])
				local[key].pairs.append(a)
				local[key].pairs.append(b)
	if row.op == "smooth":
		_smooth_areas.append(local.keys())
	elif not brush:
		var normalized := row.duplicate(true)
		normalized.width = edit.width
		if row.op == "wall": normalized.material = row.get("material", "concrete")
		edges.append({"row": normalized, "order": order, "tiles": local.keys()})


## A second edge drawn end-to-start can meet the first before its 1.5 m
## runout has finished. Only blend continuations, never parallel terraces.
static func _join(edit: Dictionary, previous: Array, current: Array) -> void:
	var a := _xz(previous[-1])
	var b := _xz(current[0])
	var along := (_xz(current[1]) - b).normalized()
	var incoming := (a - _xz(previous[-2])).normalized()
	var gap := b - a
	if incoming.dot(along) < .7 or gap.length() >= 3.0: return
	var axis := (incoming + along).normalized()
	if gap.dot(axis) < -.01 or absf(gap.cross(axis)) > .02 + gap.length() * .24: return
	edit.join = [a, incoming, b, along]


## The only nonlocal dependency is the blur filter. Propagate dirty neighbours
## once per later blur, in operation order, even across a tile boundary.
func changes(previous: RefCounted) -> Dictionary:
	if not previous:
		return active.duplicate()
	var dirty := {}
	for key: Vector2i in previous.active:
		if not active.has(key): dirty[key] = true
	for key: Vector2i in active:
		if not previous.active.has(key) or not _same_edits(_edits.get(key, []), previous._edits.get(key, [])) \
				or roads.by_tile.get(key) != previous.roads.by_tile.get(key) \
				or (roads.by_tile.has(key) and roads.feather != previous.roads.feather):
			dirty[key] = true
	for keys: Array in _smooth_areas:
		var neighbours := {}
		for key: Vector2i in keys:
			if dirty.has(key): continue
			for z in range(-1, 2):
				for x in range(-1, 2):
					if dirty.has(key + Vector2i(x, z)):
						neighbours[key] = true
		dirty.merge(neighbours)
	return dirty


static func _same_edits(current: Array, previous: Array) -> bool:
	if current.size() != previous.size(): return false
	for i in current.size():
		var old: Dictionary = previous[i]
		# Removing an unrelated stroke may renumber all later rows. Only the
		# relative order inside this tile affects its shape.
		if old.order != current[i].order:
			old = old.duplicate()
			old.order = current[i].order
		if old != current[i]: return false
	return true


func height_at(x: float, z: float, before: int = -1) -> float:
	var p := Vector2(x, z)
	var a := p.floor()
	var f := p - a
	var v := sample(a, before)
	if f == Vector2.ZERO:
		return v
	var other := Vector2.RIGHT if f.x >= f.y else Vector2.DOWN
	return v * (1.0 - maxf(f.x, f.y)) + sample(a + other, before) * absf(f.x - f.y) \
			+ sample(a + Vector2.ONE, before) * minf(f.x, f.y)


func sample(point: Vector2, before := -1, grade: RoadGrade = roads) -> float:
	var key := _key(point)
	if not active.has(key): return 0.0
	var y := _sculpt(point, key, before)
	if roads.by_tile.has(key):
		return grade.fit(point, y, roads.by_tile[key])
	return y


func _sculpt(point: Vector2, key: Vector2i, before: int) -> float:
	var y := 0.0
	var last_bank := 0.0
	var last_order := -2
	for edit: Dictionary in _edits.get(key, []):
		if before >= 0 and edit.order >= before:
			# The next facing starts on the same datum, including between
			# lattice samples that straddle the preceding end.
			if edit.order == before and edit.has("join") and last_order == before - 1:
				y -= last_bank
			break
		if edit.op == "flatten":
			var local: Vector2 = (point - edit.center).rotated(edit.yaw)
			var d := (local.abs() - Vector2(edit.half)).max(Vector2.ZERO).length()
			if d == 0:
				y = edit.height
			elif d < edit.feather:
				y = lerpf(edit.height, y, smoothstep(0, edit.feather, d))
		elif edit.op in EDGES:
			var rise := _bank(point, edit)
			if rise > 0 and last_bank > 0 and last_order == edit.order - 1 and edit.has("join"):
				var j: Array = edit.join
				var a := 1.0 - smoothstep(0, 1.5, (point - j[0]).dot(j[1]))
				var b := 1.0 - smoothstep(0, 1.5, (j[2] - point).dot(j[3]))
				rise = (last_bank + rise) / maxf(1.0, a + b) - last_bank
			y += rise
			last_bank = rise
			last_order = edit.order
		else:
			var pairs: PackedVector2Array = edit.pairs
			var near_sq: float = edit.radius * edit.radius
			for i in range(0, pairs.size(), 2):
				var a := pairs[i]
				var b := pairs[i + 1]
				var nearest := a if a == b else Geometry2D.get_closest_point_to_segment(point, a, b)
				near_sq = minf(near_sq, point.distance_squared_to(nearest))
			var weight: float = edit.strength * (1.0 - smoothstep(0.0, edit.radius, sqrt(near_sq)))
			if weight == 0: continue
			if edit.op == "smooth":
				y = lerpf(y, _blur(point, y, edit), weight)
			else:
				y += weight
	return y


func _blur(point: Vector2, center: float, edit: Dictionary) -> float:
	# Sample the frozen field *before* this stroke, independent of tile order.
	var stride := clampi(roundi(edit.radius * .25), 1, 6)
	var sum := center * 4.0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dz == 0: continue
			var p := point + Vector2(dx, dz) * stride
			var index := Vector3i(int(p.x), edit.order, int(p.y))
			if not _history_samples.has(index):
				_history_samples[index] = _sculpt(p, _key(p), edit.order)
			sum += float(_history_samples[index]) * (2 if dx == 0 or dz == 0 else 1)
	return sum / 16.0


static func _bank(point: Vector2, edit: Dictionary) -> float:
	var pairs: PackedVector2Array = edit.pairs
	var near_sq := INF
	var lateral := 0.0
	var past_end := 0.0
	for i in range(0, pairs.size(), 2):
		var a := pairs[i]
		var b := pairs[i + 1]
		var near := Geometry2D.get_closest_point_to_segment(point, a, b)
		var d := point.distance_squared_to(near)
		if d >= near_sq: continue
		near_sq = d
		# The high side of an outside corner is a circular sector. Both
		# adjacent pairs are present in every tile reached by the vertex.
		# Include the final-to-first join of an explicitly closed polyline.
		if (near == b and pairs[(i + 2) % pairs.size()] == b
				and (b - a).cross(pairs[(i + 3) % pairs.size()] - b) < 0.0) or (
				near == a and pairs[i - 1] == a and (a - pairs[i - 2]).cross(b - a) < 0.0):
			lateral = sqrt(d)
			past_end = 0.0
			continue
		var along := (b - a).normalized()
		lateral = along.cross(point - a)
		past_end = absf(along.dot(point - near))
	if lateral <= 0 or past_end >= 1.5: return 0.0
	var start := .6 if edit.op == "wall" else .7
	var shoulder: float = edit.crest + edit.flat
	return edit.height * smoothstep(start, edit.crest, lateral) * (1.0 - smoothstep(0, 1.5, past_end)) \
			* (1.0 - smoothstep(shoulder, shoulder + edit.runout, lateral))
