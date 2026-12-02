extends RefCounted

const Surfaces := preload("res://scripts/world/surface_materials.gd")

const CELL := 64.0
const STEP := 4.0
const DECK := 0.13
const MEDIAN_HALF_WIDTH := 0.82
const MEDIAN_HEIGHT := 0.27
const PRIORITY := {"trail": 0, "promenade": 1, "service": 2, "street": 3, "avenue": 4, "ramp": 5, "highway": 6}
const COLORS := {
	"trail": Color("#b7a587"), "promenade": Color("#a5a195"), "service": Color("#515152"),
	"street": Color("#504d49"), "avenue": Color("#514f4c"), "ramp": Color("#474744"),
	"highway": Color("#464749"), "sidewalk": Color("#b3a896"), "curb": Color("#c1b6a4"),
	"white": Color("#ded8c4"), "yellow": Color("#d9aa4d"),
	"structure": Color("#777674"), "rail": Color("#8b9396"), "planting_soil": Color("#665242"),
	"cast_iron": Color("#524e46"), "lid_socket": Color("#353430")
}
const NON_SOLID := ["white", "yellow", "cast_iron", "lid_socket"]


static func interchange_roads() -> Array:
	return [
		_spec("bayline", "highway", "Bayline Expressway", 31.0, 6, [
			Vector3(-1600, 0, 990), Vector3(-1050, 0, 990), Vector3(-985, 0, 990),
			Vector3(-905, 3.2, 990), Vector3(-800, 9.0, 990), Vector3(-682, 9.0, 990),
			Vector3(-575, 3.2, 990), Vector3(-495, 0, 990), Vector3(1040, 0, 990), Vector3(1125, 0, 990),
			Vector3(1210, 3, 990), Vector3(1295, 8, 990), Vector3(1345, 10, 990),
			Vector3(1415, 10, 990), Vector3(1465, 8, 990), Vector3(1550, 3, 990),
			Vector3(1635, 0, 990), Vector3(2070, 0, 990)
		]),
		_spec("harbor_spur", "highway", "Harbor Spur", 27.0, 4, [
			Vector3(1380, 0, 430), Vector3(1380, 0, 1540)
		]),
		_spec("west_north", "ramp", "West to North", 8.0, 1, [
			Vector3(1040, 0, 979), Vector3(1180, 0, 967), Vector3(1265, 0, 928),
			Vector3(1315, 0, 875), Vector3(1356, 0, 801), Vector3(1371, 0, 695)
		]),
		_spec("north_east", "ramp", "North to East", 8.0, 1, [
			Vector3(1389, 0, 695), Vector3(1404, 0, 800), Vector3(1445, 0, 875),
			Vector3(1495, 0, 928), Vector3(1580, 0, 967), Vector3(1710, 0, 979)
		]),
		_spec("east_south", "ramp", "East to South", 8.0, 1, [
			Vector3(1710, 0, 1001), Vector3(1580, 0, 1013), Vector3(1495, 0, 1052),
			Vector3(1445, 0, 1105), Vector3(1404, 0, 1180), Vector3(1389, 0, 1275)
		]),
		_spec("south_west", "ramp", "South to West", 8.0, 1, [
			Vector3(1371, 0, 1275), Vector3(1356, 0, 1180), Vector3(1315, 0, 1105),
			Vector3(1265, 0, 1052), Vector3(1180, 0, 1013), Vector3(1040, 0, 1001)
		]),
		_spec("vista_nw", "ramp", "Vista Exit · West to North", 6.8, 1, [
			Vector3(-1050, 0, 979), Vector3(-989, 0, 977), Vector3(-915, 0, 955),
			Vector3(-824, 0, 911), Vector3(-747, 0, 873)
		]),
		_spec("vista_ne", "ramp", "Vista Exit · North to East", 6.8, 1, [
			Vector3(-733, 0, 873), Vector3(-656, 0, 911), Vector3(-565, 0, 955),
			Vector3(-491, 0, 977), Vector3(-430, 0, 979)
		]),
		_spec("vista_se", "ramp", "Vista Exit · East to South", 6.8, 1, [
			Vector3(-430, 0, 1001), Vector3(-491, 0, 1003), Vector3(-565, 0, 1026),
			Vector3(-663, 0, 1068), Vector3(-745, 0, 1117)
		]),
		_spec("vista_sw", "ramp", "Vista Exit · South to West", 6.8, 1, [
			Vector3(-759, 0, 1117), Vector3(-837, 0, 1072), Vector3(-915, 0, 1026),
			Vector3(-989, 0, 1003), Vector3(-1050, 0, 1001)
		])
	]


static func _spec(id: String, kind: String, label: String, width: float, lanes: int, points: Array) -> Dictionary:
	return {"id": id, "kind": kind, "name": label, "width": width, "lanes": lanes, "points": PackedVector3Array(points)}


static func build(parent: Node3D, roads: Array, height_at: Callable) -> Dictionary:
	var root := Node3D.new()
	root.name = "RoadNetwork"
	parent.add_child(root)
	var prepared: Array[Dictionary] = []
	var grid: Dictionary = {}
	var materials: Dictionary = {}
	for key in COLORS:
		materials[key] = Surfaces.road(key, COLORS[key])
	for spec in roads:
		var points: PackedVector3Array = PackedVector3Array(spec.get("points", []))
		if points.size() < 2:
			continue
		var road: Dictionary = spec.duplicate()
		road["kind"] = spec.get("kind", "street")
		if not PRIORITY.has(road.kind):
			road["kind"] = "street"
		road["index"] = prepared.size()
		road["half"] = maxf(0.5, float(road.get("width", 8.0)) * 0.5)
		road["sidewalk"] = maxf(0.0, float(road.get("sidewalk", 0.0)))
		road["samples"] = _sample(points, clampf(road.get("mesh_spacing", STEP), 0.75, STEP))
		if road.samples.size() < 2:
			continue
		prepared.append(road)
		_index_road(grid, road)
	var stats := {"roads": prepared.size(), "road_count": prepared.size(), "segments": 0,
		"triangles": 0, "supports": 0, "utility_covers": 0, "planted_medians": 0}
	for road in prepared:
		_build_road(root, road, grid, materials, height_at, stats)
	return stats


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func _sample(points: PackedVector3Array, spacing: float = STEP) -> PackedVector3Array:
	var samples := PackedVector3Array([points[0]])
	for i in range(1, points.size()):
		var first := points[i - 1]
		var last := points[i]
		var length := _xz(first).distance_to(_xz(last))
		if length < 0.001:
			continue
		var pieces := ceili(length / spacing)
		for j in range(1, pieces + 1):
			samples.append(first.lerp(last, float(j) / pieces))
	return samples


static func _index_road(grid: Dictionary, road: Dictionary) -> void:
	var samples: PackedVector3Array = road.samples
	var padding := Vector2.ONE * (float(road.half) + float(road.sidewalk) + STEP)
	for i in range(1, samples.size()):
		var a := _xz(samples[i - 1])
		var b := _xz(samples[i])
		var minimum := a.min(b) - padding
		var maximum := a.max(b) + padding
		for z in range(floori(minimum.y / CELL), floori(maximum.y / CELL) + 1):
			for x in range(floori(minimum.x / CELL), floori(maximum.x / CELL) + 1):
				var key := Vector2i(x, z)
				if not grid.has(key):
					grid[key] = []
				grid[key].append([road, samples[i - 1], samples[i]])


static func _crossing(grid: Dictionary, sample: Vector3, road: Dictionary, margin: float, higher_only: bool) -> bool:
	var p := _xz(sample)
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var rank: int = PRIORITY[road.kind]
	for edge in grid.get(key, []):
		var other: Dictionary = edge[0]
		if other.index == road.index:
			continue
		if higher_only and (PRIORITY[other.kind] < rank or (PRIORITY[other.kind] == rank and other.index > road.index)):
			continue
		var a := _xz(edge[1])
		var delta := _xz(edge[2]) - a
		var projection := (p - a).dot(delta) / delta.length_squared()
		if higher_only and (projection < 0.0 or projection > 1.0):
			continue
		var t := clampf(projection, 0, 1)
		var y := lerpf(edge[1].y, edge[2].y, t)
		if absf(sample.y - y) < 1.15 and p.distance_squared_to(a + delta * t) < pow(maxf(0.0, other.half + margin), 2):
			return true
	return false


static func _normal(samples: PackedVector3Array, i: int) -> Vector2:
	var previous := _xz(samples[maxi(i - 1, 0)])
	var current := _xz(samples[i])
	var next := _xz(samples[mini(i + 1, samples.size() - 1)])
	var incoming := (current - previous).normalized()
	var outgoing := (next - current).normalized()
	var tangent := (incoming + outgoing).normalized()
	if tangent.length_squared() < 0.01:
		tangent = outgoing if outgoing.length_squared() > 0.01 else incoming
	var miter := maxf(0.72, absf(tangent.dot(outgoing)))
	if i == samples.size() - 1:
		miter = 1.0
	return Vector2(-tangent.y, tangent.x) / miter


static func _point(p: Vector3, lateral: Vector2, width: float, lift: float, height_at: Callable) -> Vector3:
	var x := p.x + lateral.x * width
	var z := p.z + lateral.y * width
	var terrain: float = height_at.call(x, z)
	if p.y > 0.0:
		terrain = lerpf(terrain, height_at.call(p.x, p.z), smoothstep(0.0, 3.0, p.y))
	return Vector3(x, terrain + p.y + DECK + lift, z)


static func _quad(batches: Dictionary, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if not batches.has(key):
		batches[key] = PackedVector3Array()
	var vertices: PackedVector3Array = batches[key]
	vertices.append_array([a, b, c, a, c, d])
	batches[key] = vertices


static func _strip(batches: Dictionary, key: String, ends: Array, left: float, right: float, left_y: float, right_y: float, height_at: Callable) -> void:
	_quad(batches, key,
		_point(ends[0], ends[2], left, left_y, height_at),
		_point(ends[1], ends[3], left, left_y, height_at),
		_point(ends[1], ends[3], right, right_y, height_at),
		_point(ends[0], ends[2], right, right_y, height_at))


static func _build_road(root: Node3D, road: Dictionary, grid: Dictionary, materials: Dictionary, height_at: Callable, stats: Dictionary) -> void:
	var road_node := Node3D.new()
	road_node.name = String(road.get("id", "Road_%d" % road.index)).validate_node_name()
	road_node.set_meta("road_name", road.get("name", road_node.name))
	root.add_child(road_node)
	var batches: Dictionary = {}
	var road_uvs := PackedVector2Array()
	var samples: PackedVector3Array = road.samples
	var main: String = road.kind
	var half: float = road.half
	var walk: float = road.sidewalk
	var lanes := maxi(1, int(road.get("lanes", 4 if main == "avenue" else 2)))
	var driving := main not in ["trail", "promenade"]
	var medians: PackedVector2Array = road.get("planted_medians", PackedVector2Array())
	stats.planted_medians += medians.size()
	var length := 0.0
	var cover_spacing := 58.0 if main == "avenue" else 72.0
	var next_cover := 19.0 + fmod(road.index * 19.0, cover_spacing - 8.0) if walk > 0.0 else INF
	var last_pier := -100.0
	var level: float = 0.004 * float(PRIORITY[main]) - 0.002 * float(road.index) / (road.index + 1.0)
	var band_width := clampf(road.get("mesh_spacing", 4.5), 0.75, 4.5)
	var surface_bands := maxi(1, ceili(half * 2.0 / band_width))
	var a_side := _normal(samples, 0)
	for i in range(1, samples.size()):
		var a := samples[i - 1]
		var b := samples[i]
		var b_side := _normal(samples, i)
		var center := (a + b) * 0.5
		var side := (a_side + b_side) * 0.5
		var ends := [a, b, a_side, b_side]
		var span := _xz(a).distance_to(_xz(b))
		var next_length := length + span
		var middle_blocked := driving and _crossing(grid, center, road, 4.0, false)
		if not _crossing(grid, center, road, -half, true):
			for band in surface_bands:
				var left := lerpf(-half, half, band / float(surface_bands))
				var right := lerpf(-half, half, (band + 1) / float(surface_bands))
				_strip(batches, main, ends, left, right, level, level, height_at)
				if driving:
					var wear := 0.0 if middle_blocked else 1.0
					var uv_left := Vector2(left / half, wear)
					var uv_right := Vector2(right / half, wear)
					road_uvs.append_array([uv_left, uv_left, uv_right, uv_left, uv_right, uv_right])
		stats.segments += 1
		var median_a := _median_width(length, medians)
		var median_b := _median_width(next_length, medians)
		var has_median := median_a > 0.0 or median_b > 0.0
		if has_median:
			_median(batches, ends, median_a, median_b, level, height_at)
		if next_cover <= next_length:
			if not middle_blocked and center.y < 0.6:
				var at := a.lerp(b, (next_cover - length) / span)
				var left := -1.0 if stats.utility_covers % 2 == 0 else 1.0
				var offset := left * minf(half - 0.65, 1.54 + half * 0.13)
				_utility_cover(batches, _point(at, side, offset, level + 0.049, height_at), height_at)
				stats.utility_covers += 1
			next_cover += cover_spacing
		for sign_value in [-1.0, 1.0]:
			var sign_side: float = sign_value
			var edge := half * sign_side
			var outer := (half + walk) * sign_side
			var edge_center := center + Vector3(side.x, 0, side.y) * edge
			var blocked := _crossing(grid, edge_center, road, walk + 1.1, false)
			if walk > 0.0 and not blocked:
				_strip(batches, "curb", ends, edge, edge, level, level + 0.15, height_at)
				_strip(batches, "sidewalk", ends, minf(edge, outer), maxf(edge, outer), level + 0.15, level + 0.15, height_at)
				_strip(batches, "curb", ends, outer, outer, level, level + 0.15, height_at)
			if main in ["highway", "ramp"] and not blocked:
				var line := (half - 0.65) * sign_side
				_strip(batches, "white", ends, line - 0.11, line + 0.11, level + 0.035, level + 0.035, height_at)
				if center.y > 2.0:
					_strip(batches, "structure", ends, edge, edge, -0.75, level, height_at)
					_strip(batches, "rail", ends, edge, edge, 0.57, 0.97, height_at)
					var rail_inside := (half - 0.14) * sign_side
					_strip(batches, "rail", ends, minf(edge, rail_inside), maxf(edge, rail_inside), 0.97, 0.97, height_at)
					if i % 2 == 0:
						var rail_point := _point(a, a_side, rail_inside, 0.52, height_at)
						_box(batches, "rail", rail_point, Vector3(0.23, 1.0, 0.23))
		if driving and not middle_blocked:
			for lane in range(1, lanes):
				var offset := lerpf(-half + 0.8, half - 0.8, float(lane) / lanes)
				if lane * 2 == lanes:
					if has_median:
						continue
					for separation in [-0.16, 0.16]:
						var line: float = offset + separation
						_strip(batches, "yellow", ends, line - 0.075, line + 0.075, level + 0.035, level + 0.035, height_at)
				else:
					var dash_start := maxf(length, floorf(length / 11.0) * 11.0)
					var dash_end := minf(next_length, floorf(length / 11.0) * 11.0 + 5.2)
					if dash_end <= dash_start:
						dash_start = ceilf(length / 11.0) * 11.0
						dash_end = minf(next_length, dash_start + 5.2)
					if dash_end > dash_start:
						var t1 := (dash_start - length) / span
						var t2 := (dash_end - length) / span
						var dash := [a.lerp(b, t1), a.lerp(b, t2), a_side.lerp(b_side, t1), a_side.lerp(b_side, t2)]
						_strip(batches, "white", dash, offset - 0.10, offset + 0.10, level + 0.035, level + 0.035, height_at)
		if main in ["highway", "ramp"] and center.y > 2.0:
			_strip(batches, "structure", ends, half, -half, -0.75, -0.75, height_at)
			var ground_point := Vector3(center.x, 0, center.z)
			if center.y > 3.0 and length - last_pier > 42.0 and not _crossing(grid, ground_point, road, 7.0, false):
				last_pier = length
				stats.supports += 1
				for sign_value in [-0.57, 0.57]:
					var pier := _point(center, side, half * sign_value, -0.55, height_at)
					var ground: float = height_at.call(pier.x, pier.z) - 0.3
					var tower_height := pier.y - ground
					_box(batches, "structure", Vector3(pier.x, ground + tower_height * 0.5, pier.z), Vector3(2.1, tower_height, 2.1))
					_box(batches, "structure", pier, Vector3(3.35, 0.64, 3.35))
		length = next_length
		a_side = b_side
	_emit(road_node, batches, materials, stats, main, road_uvs, Vector2(half, lanes))


static func _median_width(distance: float, limits: PackedVector2Array) -> float:
	for interval in limits:
		if distance >= interval.x and distance <= interval.y:
			return MEDIAN_HALF_WIDTH * smoothstep(0.0, 5.0, minf(distance - interval.x, interval.y - distance))
	return 0.0


static func _median(batches: Dictionary, ends: Array, start_width: float, end_width: float,
		level: float, height_at: Callable) -> void:
	var a := maxf(0.045, start_width)
	var b := maxf(0.045, end_width)
	var bed_a := a * 0.83
	var bed_b := b * 0.83
	var pa: Vector3 = ends[0]
	var pb: Vector3 = ends[1]
	var side_a: Vector2 = ends[2]
	var side_b: Vector2 = ends[3]
	var top := level + MEDIAN_HEIGHT
	_quad(batches, "planting_soil", _point(pa, side_a, -bed_a, top - 0.015, height_at),
		_point(pb, side_b, -bed_b, top - 0.015, height_at), _point(pb, side_b, bed_b, top - 0.015, height_at),
		_point(pa, side_a, bed_a, top - 0.015, height_at))
	for side: float in [-1.0, 1.0]:
		var outer_a := _point(pa, side_a, a * side, top - 0.038, height_at)
		var outer_b := _point(pb, side_b, b * side, top - 0.038, height_at)
		var inner_a := _point(pa, side_a, bed_a * side, top, height_at)
		var inner_b := _point(pb, side_b, bed_b * side, top, height_at)
		_quad(batches, "curb", outer_a - Vector3.UP * MEDIAN_HEIGHT, outer_b - Vector3.UP * MEDIAN_HEIGHT, outer_b, outer_a)
		_quad(batches, "curb", outer_a, outer_b, inner_b, inner_a)


static func _utility_cover(batches: Dictionary, center: Vector3, height_at: Callable) -> void:
	var offset: float = center.y - height_at.call(center.x, center.z)
	var rim := PackedVector3Array()
	var lid := PackedVector3Array()
	for i in 12:
		var direction := Vector2.from_angle(i * TAU / 12.0)
		for radius: float in [0.43, 0.34]:
			var x := center.x + direction.x * radius
			var z := center.z + direction.y * radius
			var at := Vector3(x, height_at.call(x, z) + offset, z)
			if radius < 0.4:
				lid.append(at + Vector3.UP * 0.005)
			else:
				rim.append(at)
	var faces: PackedVector3Array = batches.get("cast_iron", PackedVector3Array())
	for i in 12:
		var j := (i + 1) % 12
		_quad(batches, "lid_socket", rim[i], rim[j], lid[j], lid[i])
		faces.append_array([center + Vector3.UP * 0.005, lid[i], lid[j]])
	batches["cast_iron"] = faces


static func _box(batches: Dictionary, key: String, center: Vector3, size: Vector3) -> void:
	var half := size * 0.5
	var a := center + Vector3(-half.x, -half.y, -half.z)
	var b := center + Vector3(half.x, -half.y, -half.z)
	var c := center + Vector3(half.x, -half.y, half.z)
	var d := center + Vector3(-half.x, -half.y, half.z)
	var lift := Vector3.UP * size.y
	_quad(batches, key, d, c, b, a)
	_quad(batches, key, a + lift, b + lift, c + lift, d + lift)
	_quad(batches, key, a, b, b + lift, a + lift)
	_quad(batches, key, b, c, c + lift, b + lift)
	_quad(batches, key, c, d, d + lift, c + lift)
	_quad(batches, key, d, a, a + lift, d + lift)


static func _emit(node: Node3D, batches: Dictionary, materials: Dictionary, stats: Dictionary,
		road_surface: String, road_uvs: PackedVector2Array, cross_section: Vector2) -> void:
	var mesh := ArrayMesh.new()
	var collision := PackedVector3Array()
	for key in batches:
		var positions: PackedVector3Array = batches[key]
		var normals := PackedVector3Array()
		for i in range(0, positions.size(), 3):
			var normal := (positions[i + 2] - positions[i]).cross(positions[i + 1] - positions[i]).normalized()
			normals.append_array([normal, normal, normal])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_NORMAL] = normals
		if key == road_surface and not road_uvs.is_empty():
			var metadata := PackedVector2Array()
			metadata.resize(positions.size())
			metadata.fill(cross_section)
			arrays[Mesh.ARRAY_TEX_UV] = road_uvs
			arrays[Mesh.ARRAY_TEX_UV2] = metadata
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials[key])
		stats.triangles += positions.size() / 3
		if key not in NON_SOLID:
			collision.append_array(positions)
	if mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	node.add_child(instance)
	if collision.is_empty():
		return
	var body := StaticBody3D.new()
	node.add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(collision)
	shape.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)


