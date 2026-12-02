extends RefCounted

const Layout := preload("res://scripts/world/city_layout.gd")
const Terrain := preload("res://scripts/world/terrain.gd")

# The east arm meets Egrets Walk at its fork. The west arm rejoins the esplanade.
const MUSIC_WALK := [
	Vector2(84, -1064), Vector2(87, -1081), Vector2(99, -1102), Vector2(111, -1114),
	Vector2(129, -1116), Vector2(147, -1111), Vector2(161, -1093), Vector2(184, -1075),
]
const READING_WALK := [
	Vector2(-282, -1072), Vector2(-270, -1083), Vector2(-250, -1096),
	Vector2(-230, -1098), Vector2(-210, -1090), Vector2(-194, -1070),
]
const MUSIC_COURT := Rect2(105, -1128, 41, 28)
const READING_COURT := Rect2(-255, -1111, 28, 19)


static func _reserved(point: Vector2, gap: float) -> bool:
	if point.y > -1054 or point.y < -1143:
		return false
	for route: Array in [MUSIC_WALK, READING_WALK]:
		if point.x < route[0].x - gap or point.x > route[-1].x + gap:
			continue
		for i in range(1, route.size()):
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point, route[i-1], route[i])) < gap + 2.2:
				return true
	return MUSIC_COURT.grow(gap).has_point(point) or READING_COURT.grow(gap).has_point(point)


static func plant(layout: Dictionary) -> void:
	var vegetation := ["tree", "pine", "palm", "shrub", "agave", "dune_grass"]
	var existing := PackedVector2Array()
	var lots := layout.lots.filter(func(lot: Dictionary) -> bool: return lot.position.z < -935) as Array
	var waterfront_roads := layout.roads.filter(func(road: Dictionary) -> bool:
		for vertex: Vector3 in road.points:
			if vertex.z < -935:
				return true
		return false) as Array
	layout.props = layout.props.filter(func(prop: Dictionary) -> bool:
		var point := Vector2(prop.position.x, prop.position.z)
		return prop.kind not in vegetation or not _reserved(point, 2.5))
	for prop: Dictionary in layout.props:
		if prop.position.z < -930 and prop.kind not in ["agave", "shrub", "dune_grass"]:
			existing.append(Vector2(prop.position.x, prop.position.z))
	# Wind-shaped pine groups flank the open headland. On the sheltered side,
	# oaks and jacarandas shade the beach club, music lawn and tide court.
	var groups := [
		[Vector2(-1550, -1034), 31, "pine"], [Vector2(-1390, -1015), 46, "pine"],
		[Vector2(-1290, -995), 24, "tree"], [Vector2(-1125, -1011), 28, "pine"],
		[Vector2(-852, -991), 29, "tree"], [Vector2(-688, -1007), 45, "tree"],
		[Vector2(-578, -1029), 34, "pine"], [Vector2(-481, -1010), 34, "tree"],
		[Vector2(-377, -1040), 25, "tree"], [Vector2(-313, -1027), 41, "pine"],
		[Vector2(-256, -1118), 27, "tree"], [Vector2(-208, -1020), 37, "tree"],
		[Vector2(-148, -1084), 21, "pine"], [Vector2(48, -1091), 20, "tree"],
		[Vector2(128, -1134), 28, "pine"], [Vector2(178, -1014), 41, "tree"],
		[Vector2(247, -1040), 36, "tree"], [Vector2(345, -1035), 46, "pine"],
		[Vector2(459, -1104), 34, "tree"], [Vector2(518, -1037), 40, "tree"],
		[Vector2(625, -1044), 36, "pine"], [Vector2(721, -1034), 30, "tree"],
		[Vector2(861, -1007), 24, "tree"], [Vector2(1011, -1041), 28, "pine"],
	]
	for g in groups.size():
		var center: Vector2 = groups[g][0]
		var span := float(groups[g][1])
		var species: String = groups[g][2]
		var offsets := [Vector2(-0.88, 0.1), Vector2(-0.68, 0.72), Vector2(-0.44, -0.37),
			Vector2(-0.24, 0.95), Vector2(0, 0.13), Vector2(0.23, -0.48),
			Vector2(0.45, 0.68), Vector2(0.69, -0.13), Vector2(0.91, 0.41)]
		for i in offsets.size():
			var offset: Vector2 = offsets[(i + 4) % offsets.size()]
			var at := center + offset * Vector2(span, 15 + (g % 3) * 3)
			if _reserved(at, 5.0) or Layout._blocked(at, waterfront_roads, 4.7):
				continue
			if Terrain.coast_distance(at.x, at.y) < 38:
				continue
			if lots.any(func(lot: Dictionary) -> bool:
				return Layout._campus_footprint(Vector2(lot.position.x, lot.position.z),
					lot.width, lot.depth, lot.rotation).grow(5.5).has_point(at)):
				continue
			var crowded := false
			for other in existing:
				if other.distance_squared_to(at) < 48:
					crowded = true
					break
			if crowded:
				continue
			existing.append(at)
			var size := 1.55 + 0.46 * (1.0 - absf(offset.x)) + 0.14 * sin(i * 5 + g)
			_place(layout.props, species, at, i + g, size)
			# Short, staggered banks of flowering shrubs beneath the open canopy.
			for j in 3:
				var plant := at + Vector2(j * 2.3 - 2.3, -3.4 - sin(j * 2 + i))
				if not _reserved(plant, 1.4) and not Layout._blocked(plant, waterfront_roads, 1.2):
					_place(layout.props, "agave" if species == "pine" and j == 2 else "shrub",
						plant, i + j + g, 1.24 + 0.18 * j)


static func _place(props: Array, kind: String, point: Vector2, index: int, size: float) -> void:
	props.append({"kind": kind, "position": Vector3(point.x, Terrain.surface_at(point.x, point.y), point.y),
		"rotation": index * 2.399963, "variant": posmod(index, 4), "scale": size})
