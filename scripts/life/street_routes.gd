extends RefCounted

const Layout := preload("res://scripts/world/city_layout.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Landmarks := preload("res://scripts/world/landmarks.gd")
const OceanLine := preload("res://scripts/transit/ocean_line.gd")
const CORNER_STOPS := [
	[Vector2(-271, -771), Vector2.UP, 0],
	[Vector2(-208.5, -831.5), Vector2.RIGHT, 1],
	[Vector2(293.5, -581.0), Vector2.DOWN, 2],
]


static func driving(roads: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for iz in range(0, Layout.GRID_Z.size() - 1, 2):
		var north: float = Layout.GRID_Z[iz]
		var south: float = Layout.GRID_Z[mini(iz + 2, Layout.GRID_Z.size() - 1)]
		var right_edge := 15 if south <= 360 else 13
		for ix in range(0, right_edge, 3):
			var west: float = Layout.GRID_X[ix]
			var east: float = Layout.GRID_X[mini(ix + 3, right_edge)]
			var loop := PackedVector3Array([
				Vector3(west, 0, north), Vector3(east, 0, north),
				Vector3(east, 0, south), Vector3(west, 0, south),
			])
			_add_driving(result, loop, 11.6 if iz < 6 else 13.2, 92.0 if iz < 6 else 121.0)
	for block: Array in [[-740.0, -380.0, -920.0], [-380.0, -60.0, -600.0], [-60.0, 420.0, -920.0]]:
		var west: float = block[0]
		var east: float = block[1]
		var parallel: float = block[2]
		_add_driving(result, PackedVector3Array([Vector3(west, 0, -760), Vector3(east, 0, -760),
			Vector3(east, 0, parallel), Vector3(west, 0, parallel)]), 9.2, 113.0)
	var aster := PackedVector3Array([Vector3(100, 0, -920), Vector3(260, 0, -920),
		Vector3(260, 0, -440), Vector3(100, 0, -440)])
	_add_driving(result, aster, 10.1, 52.0)
	result.back()["id"] = "aster_clockwise"
	aster.reverse()
	_add_driving(result, aster, 10.5, 60.0)
	result.back()["id"] = "aster_counterclockwise"
	var named := {}
	for road: Dictionary in roads:
		named[road.id] = road.points
	var hills := PackedVector3Array([Vector3(-1100, 0, -760), Vector3(-1270, 0, -758),
			Vector3(-1430, 0, -694), Vector3(-1550, 0, -625), Vector3(-1680, 0, -500)])
	var winding: PackedVector3Array = named.mirador_drive.duplicate()
	winding.reverse()
	hills.append_array(winding.slice(1))
	_add_driving(result, hills, 11.0, 135.0)
	var port := PackedVector3Array([Vector3(1380, 0, -760)])
	port.append_array(named.port_gate.slice(0, 5))
	var terminal: PackedVector3Array = named.port_road.duplicate()
	terminal.reverse()
	port.append_array(terminal.slice(1, -1))
	_add_driving(result, port, 12.5, 145.0)
	var bayline := PackedVector3Array()
	for p: Vector3 in named.bayline:
		if p.x >= 100.0:
			break
		bayline.append(p)
	bayline.append(Vector3(100, 0, 990))
	var ridge: PackedVector3Array = named.ridge.duplicate()
	ridge.reverse()
	bayline.append_array(ridge.slice(1, -1))
	_add_driving(result, bayline, 16.0, 155.0)
	if named.has("lomas_paseo") and named.has("lomas_cumbre"):
		# Paseo repeats its junction. Camino closes on the connecting block of Paseo.
		var paseo: PackedVector3Array = named.lomas_paseo
		_add_driving(result, paseo.slice(0, -1), 6.7, 126.0)
		result.back()["id"] = "lomas_paseo"
		_add_driving(result, named.lomas_cumbre, 7.8, 145.0)
		result.back()["id"] = "lomas_cumbre"
	return result


static func walking(roads: Array, leisure_routes: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for road: Dictionary in roads:
		var kind: String = road.kind
		var sidewalk: float = road.get("sidewalk", 0.0)
		if sidewalk <= 0.0 and kind not in ["promenade", "trail"]:
			continue
		if road.id == "grid_e_01":
			_paloma_walks(result)
			continue
		if kind == "street" and not String(road.id).begins_with("grid_n_"):
			continue
		var center: PackedVector3Array = road.points
		var total := 0.0
		for i in range(1, center.size()):
			total += center[i].distance_to(center[i - 1])
		var spacing := 74.0
		var offsets := [-float(road.width) * 0.28, float(road.width) * 0.28]
		var lift := 0.19
		if sidewalk > 0.0:
			var edge := float(road.width) * 0.5 + sidewalk * 0.56
			offsets = [-edge, edge]
			lift = 0.302
			spacing = 76.0 if kind == "avenue" else 156.0
		elif kind == "trail":
			spacing = 91.0
		elif kind == "promenade":
			spacing = 36.0 if total > 700.0 else 28.0
		for offset: float in offsets:
			var curve := Curve3D.new()
			curve.bake_interval = 2.0
			for i in range(1, center.size()):
				var a := center[i - 1]
				var b := center[i]
				var direction := Vector2(b.x - a.x, b.z - a.z).normalized()
				var steps := maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() / 4.0))
				for step in range(steps + 1):
					if i > 1 and step == 0:
						continue
					var p := a.lerp(b, float(step) / steps)
					var at := Vector2(p.x, p.z) + _right(direction) * offset
					curve.add_point(Vector3(at.x, Terrain.surface_at(at.x, at.y) + lift + p.y, at.y))
			var length := curve.get_baked_length()
			if length >= 6.0:
				result.append({"curve": curve, "length": length, "count": maxi(1, roundi(length / spacing))})
	for side: int in [-1, 1]:
		var x := Landmarks.PIER_X + side * 4.3
		var level := Landmarks.pier_height()
		var pier := Curve3D.new()
		pier.add_point(Vector3(x, level, Landmarks.PIER_START - 7.0))
		for bay: Vector2 in Landmarks.PIER_BAYS:
			if int(bay.x) != side:
				continue
			var lookout := Landmarks.PIER_X + side * 9.40
			pier.add_point(Vector3(x, level, bay.y + 4.3))
			pier.add_point(Vector3(lookout, level, bay.y + 2.4))
			pier.add_point(Vector3(lookout, level, bay.y - 2.2))
			pier.add_point(Vector3(x, level, bay.y - 4.3))
		pier.add_point(Vector3(x, level, Landmarks.PIER_END - 3.0))
		result.append({"curve": pier, "length": pier.get_baked_length(), "count": 14})
	for index in OceanLine.STOPS.size():
		for side: int in [-1, 1]:
			var p := OceanLine.platform(index, side)
			var platform := Curve3D.new()
			platform.add_point(p - Vector3(23.0, 0.057, 0))
			platform.add_point(p + Vector3(18.0, -0.057, 0))
			result.append({"curve": platform, "length": platform.get_baked_length(), "count": 3})
	for points: PackedVector2Array in leisure_routes:
		_local_walk(result, points, maxi(2, roundi(points[0].distance_to(points[-1]) / 8.0)), 0.30)
	for x: float in [88.1, 111.9]:
		_local_walk(result, PackedVector2Array([Vector2(x, -824), Vector2(x, -775.8)]), 7, 0.302)
		_local_walk(result, PackedVector2Array([Vector2(x, -744.2), Vector2(x, -711)]), 5, 0.302)
	_marina_walks(result)
	_quay_workers(result)
	_neighborhood_life(result)
	_strand_visitors(result)
	_station_waiters(result)
	_local_walk(result, PackedVector2Array([
		Vector2(65, -1008), Vector2(77.8, -1008.3), Vector2(85.3, -1012.8), Vector2(91.4, -1014.3)
	]), 5, 0.28)
	for pair: Array in [
		[Vector2(81.7, -1015.9), Vector2(83, -1019)],
		[Vector2(91.5, -1014.9), Vector2(91, -1018)],
		[Vector2(91.7, -1009.9), Vector2(95, -1010)],
		[Vector2(75.4, -1001), Vector2(71, -1001)],
		[Vector2(-99.2, -959), Vector2(-96, -959)],
		[Vector2(-99.3, -973.5), Vector2(-96, -973.5)],
		[Vector2(-99.1, -987), Vector2(-96, -987)],
		[Vector2(463.6, -1196.1), Vector2(465.6, -1191.3)],
		[Vector2(478.4, -1196.1), Vector2(477.4, -1191.3)],
		[Vector2(485.5, -1178.7), Vector2(491.4, -1169.5)],
		[Vector2(38.1, -1040.8), Vector2(38.1, -1037.9)],
		[Vector2(-40.3, -1092.4), Vector2(-35.7, -1092.5)],
		[Vector2(-28.2, -1087.8), Vector2(-27.2, -1085.3)],
	]:
		var spot: Vector2 = pair[0]
		var target: Vector2 = pair[1]
		_local_pause(result, spot, target, Terrain.surface_at(spot.x, spot.y) + 0.25)
	var mirador_top := Terrain.surface_at(-1692, 482) + 0.94
	for x: float in [-1714, -1694]:
		for z: float in [472, 492]:
			mirador_top = maxf(mirador_top, Terrain.surface_at(x, z) + 0.23)
	_local_pause(result, Vector2(-1680, 478.9), Vector2(-1692, 482),
		Terrain.surface_at(-1680, 478.9) + 0.24)
	_local_pause(result, Vector2(-1700.3, 491.2), Vector2(-1701.3, 508), mirador_top + 0.02)
	_local_pause(result, Vector2(-1695.3, 485.9), Vector2(-1704, 478), mirador_top + 0.02)
	return result


static func _paloma_walks(result: Array[Dictionary]) -> void:
	var y := 5.60 + 2.45 * 0.56
	for section: Array in [[-1079.0, -761.0], [-730.0, -399.0], [-363.0, -74.0],
			[-47.0, 83.0], [119.0, 403.0], [434.0, 561.0],
			[600.0, 884.0], [916.0, 1040.0], [1078.0, 1363.0]]:
		for side: float in [-1, 1]:
			var z := -760.0 + y * side
			var walk := Curve3D.new()
			walk.bake_interval = 1.7
			var length: float = section[1] - section[0]
			var count := ceili(length / 2.0)
			for i in range(count + 1):
				var x := lerpf(section[0], section[1], i / float(count))
				var crossing := 100.0
				for grid_x: int in Layout.GRID_X:
					if grid_x > section[0] and grid_x < section[1]:
						crossing = minf(crossing, absf(float(grid_x) - x))
				var curb := lerpf(0.155, 0.279, smoothstep(4.9, 7.6, crossing))
				_add_grounded(walk, Vector2(x, z), curb)
			var spacing := 26.0 if float(section[0]) > -400 and float(section[0]) < 0 else 44.0
			result.append({"curve": walk, "length": walk.get_baked_length(), "count": maxi(3, roundi(length / spacing))})


static func _neighborhood_life(result: Array[Dictionary]) -> void:
	for stop: Array in CORNER_STOPS:
		var center: Vector2 = stop[0]
		var front: Vector2 = stop[1]
		var across := front.orthogonal()
		var a := center - across * 0.96 - front * 0.38
		var b := center + across * 0.97 - front * 0.33
		_local_pause(result, a, center + across * 0.22, Terrain.surface_at(a.x, a.y) + 0.17)
		result.back()["activity"] = 2 if stop[2] == 0 else 3
		_local_pause(result, b, center - front * 0.19, Terrain.surface_at(b.x, b.y) + 0.17)
		result.back()["activity"] = 3
	for side: float in [-1, 1]:
		var x := -220.0 + 6.63 * side
		_local_walk(result, PackedVector2Array([Vector2(x, -898), Vector2(x, -774.6)]), 4, 0.28)
	for z: float in [-613.3, -586.7]:
		_local_walk(result, PackedVector2Array([Vector2(271.0, z), Vector2(411.0, z)]), 4, 0.28)


static func _strand_visitors(result: Array[Dictionary]) -> void:
	var surf_deck := Terrain.surface_at(267.0, -1217.2) + 0.23
	_local_pause(result, Vector2(265.5, -1218.7), Vector2(265.8, -1221), surf_deck)
	result.back()["activity"] = 1
	_local_pause(result, Vector2(269.8, -1217.7), Vector2(265.5, -1218.7), surf_deck)
	result.back()["activity"] = 2
	var lookout := Terrain.surface_at(683.0, -1196.0) + 0.34
	_local_pause(result, Vector2(682.2, -1197.7), Vector2(655, -1251.0), lookout)
	result.back()["activity"] = 4


static func _station_waiters(result: Array[Dictionary]) -> void:
	for stop: Array in [
		[Vector2(-116.53, -968.63), Vector2(-110, -968.63), 5, 2, Color("#47647b"), true],
		[Vector2(-114.38, -968.8), Vector2(-116.53, -968.63), 3, 0, Color("#a96855"), false],
		[Vector2(-115.6, -959.85), Vector2(-117.4, -959.25), 1, 1, Color("#68927b"), false],
		[Vector2(-105.05, -949.0), Vector2(-103.9, -949.1), 5, 0, Color("#b7a56c"), false],
		[Vector2(-114.38, -953.18), Vector2(-115.60, -952.68), 1, 2, Color("#697377"), false],
	]:
		var spot: Vector2 = stop[0]
		_local_pause(result, spot, stop[1], Terrain.surface_at(spot.x, spot.y) + 0.235)
		result.back()["activity"] = stop[2]
		result.back()["outfit"] = stop[3]
		result.back()["top"] = stop[4]
		result.back()["seated"] = stop[5]
static func _marina_walks(result: Array[Dictionary]) -> void:
	const HEIGHT := 1.12
	const X := 1190.0
	var from := Vector3(X, Terrain.surface_at(X, -1000) + 0.18, -1000)
	var landing := Vector3(X, HEIGHT, -1103)
	var shore := Curve3D.new()
	shore.bake_interval = 1.25
	_add_grounded(shore, Vector2(X, -982.0), 0.27)
	_add_grounded(shore, Vector2(X, -990.0), 0.27)
	for i in range(29):
		var bridge := from.lerp(landing, i / 28.0)
		bridge.y = maxf(bridge.y, Terrain.height_at(bridge.x, bridge.z) + 0.17)
		shore.add_point(bridge + Vector3.UP * 0.026)
	shore.add_point(Vector3(X, HEIGHT + 0.024, -1110.8))
	result.append({"curve": shore, "length": shore.get_baked_length(), "count": 6})
	for section: Array in [[Vector2(1152, -1110.7), Vector2(1224, -1111.25), 6, 0.38],
			[Vector2(1180.57, -1122.3), Vector2(1180.54, -1149.5), 1, 0.14],
			[Vector2(1218.56, -1122.3), Vector2(1218.58, -1150.0), 1, 0.14]]:
		var walk := Curve3D.new()
		for i in range(2):
			var spot: Vector2 = section[i]
			walk.add_point(Vector3(spot.x, HEIGHT + 0.024, spot.y))
		result.append({"curve": walk, "length": walk.get_baked_length(), "count": section[2], "lane": section[3]})


static func _quay_workers(result: Array[Dictionary]) -> void:
	var floor_y := maxf(4.25, Terrain.height_at(1610, -843) + 0.85)
	var walk := Curve3D.new()
	for spot: Vector2 in [Vector2(1588.7, -885.00), Vector2(1618, -885.00), Vector2(1645, -885.00),
			Vector2(1652, -885.35), Vector2(1678, -885.35)]:
		walk.add_point(Vector3(spot.x, floor_y + 0.045, spot.y))
	result.append({"curve": walk, "length": walk.get_baked_length(), "count": 6, "lane": 0.29, "workwear": true})
	for pause: Array in [
		[Vector2(1601.8, -886.6), Vector2(1601.8, -889.8)],
		[Vector2(1630.0, -889.1), Vector2(1632.6, -889.6)],
		[Vector2(1632.6, -889.6), Vector2(1630.0, -889.1)],
		[Vector2(1627.6, -877.1), Vector2(1627.2, -869.2)],
		[Vector2(1617.9, -879.55), Vector2(1617.6, -878.6)],
		[Vector2(1632.8, -880.03), Vector2(1631.85, -878.6)],
		[Vector2(1643.72, -880.12), Vector2(1645.9, -878.3)],
	]:
		_local_pause(result, pause[0], pause[1], floor_y + 0.05)
		result.back()["workwear"] = true


static func _local_pause(result: Array[Dictionary], spot: Vector2, target: Vector2, altitude: float) -> void:
	var queue := Curve3D.new()
	var heading := (target - spot).normalized() * 0.32
	queue.add_point(Vector3(spot.x, altitude, spot.y))
	queue.add_point(Vector3(spot.x + heading.x, altitude, spot.y + heading.y))
	result.append({"curve": queue, "length": queue.get_baked_length(), "count": 1, "idle": true})


static func _local_walk(result: Array[Dictionary], points: PackedVector2Array, count: int, lift: float) -> void:
	var walk := Curve3D.new()
	walk.bake_interval = 1.4
	for i in range(1, points.size()):
		var start := points[i - 1]
		var end := points[i]
		var samples := maxi(1, ceili(start.distance_to(end) / 3.0))
		for j in samples:
			_add_grounded(walk, start.lerp(end, j / float(samples)), lift)
	_add_grounded(walk, points[-1], lift)
	result.append({"curve": walk, "length": walk.get_baked_length(), "count": count})


static func parking(roads: Array) -> Array[Transform3D]:
	var spaces: Array[Transform3D] = []
	for road: Dictionary in roads:
		if road.kind != "avenue" or road.points.size() != 2 or not String(road.id).begins_with("grid"):
			continue
		var a: Vector3 = road.points[0]
		var b: Vector3 = road.points[1]
		var tangent := Vector2(b.x - a.x, b.z - a.z).normalized()
		var across := _right(tangent)
		var half := float(road.width) * 0.5
		var length := a.distance_to(b)
		for step in range(38, int(length) - 25, 34):
			for side: int in [-1, 1]:
				if posmod(step * side + int(a.x + a.z), 7) > 3:
					continue
				var point := Vector2(a.x, a.z) + tangent * step + across * (half - 1.53) * side
				var intersections := Layout.GRID_X if absf(tangent.x) > 0.5 else Layout.GRID_Z
				var along := point.x if absf(tangent.x) > 0.5 else point.y
				if intersections.any(func(axis: int) -> bool: return absf(axis - along) < 23.0):
					continue
				var facing := Vector3(tangent.x * side, 0, tangent.y * side)
				var height := Terrain.surface_at(point.x, point.y) + 0.158
				spaces.append(Transform3D(Basis.looking_at(facing), Vector3(point.x, height, point.y)))
	return spaces


static func _add_driving(routes: Array[Dictionary], points: PackedVector3Array, speed: float, spacing: float) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 1.6
	var level := 0.161
	for i in points.size():
		var previous := points[posmod(i - 1, points.size())]
		var corner := points[i]
		var next := points[(i + 1) % points.size()]
		var incoming := Vector2(corner.x - previous.x, corner.z - previous.z)
		var outgoing := Vector2(next.x - corner.x, next.z - corner.z)
		var radius := minf(10.0, minf(incoming.length(), outgoing.length()) * 0.29)
		var a := incoming.normalized()
		var b := outgoing.normalized()
		var right_a := _right(a) * 2.85
		var right_b := _right(b) * 2.85
		var center := Vector2(corner.x, corner.z)
		var start := center - a * radius + right_a
		var end := center + b * radius + right_b
		var middle := center + (right_a + right_b) * 0.53
		if i > 0:
			var last := curve.get_point_position(curve.point_count - 1)
			var before := Vector2(last.x, last.z)
			var distance := before.distance_to(start)
			var previous_height := last.y - Terrain.surface_at(last.x, last.z) - level
			var elevation := lerpf(corner.y, previous.y, radius / incoming.length())
			_add_straight(curve, before, start, previous_height, elevation, level, distance)
		for j in range(7):
			var t := j / 6.0
			var p := start.lerp(middle, t).lerp(middle.lerp(end, t), t)
			var height_a := lerpf(corner.y, previous.y, radius / incoming.length())
			var height_b := lerpf(corner.y, next.y, radius / outgoing.length())
			_add_grounded(curve, p, lerpf(height_a, height_b, t) + level)
	var begin := curve.get_point_position(0)
	var finish := curve.get_point_position(curve.point_count - 1)
	var a := Vector2(finish.x, finish.z)
	var b := Vector2(begin.x, begin.z)
	var a_offset := finish.y - Terrain.surface_at(a.x, a.y) - level
	var b_offset := begin.y - Terrain.surface_at(b.x, b.y) - level
	_add_straight(curve, a, b, a_offset, b_offset, level, a.distance_to(b))
	curve.add_point(begin)
	var length := curve.get_baked_length()
	routes.append({"curve": curve, "length": length, "speed": speed, "count": maxi(3, roundi(length / spacing))})


static func _add_straight(curve: Curve3D, a: Vector2, b: Vector2, ya: float, yb: float, level: float, length: float) -> void:
	var count := maxi(1, ceili(length / 7.5))
	for i in range(1, count):
		var t := i / float(count)
		_add_grounded(curve, a.lerp(b, t), lerpf(ya, yb, t) + level)


static func _add_grounded(curve: Curve3D, at: Vector2, height: float) -> void:
	curve.add_point(Vector3(at.x, Terrain.surface_at(at.x, at.y) + height, at.y))


static func _right(along: Vector2) -> Vector2:
	return Vector2(-along.y, along.x)
