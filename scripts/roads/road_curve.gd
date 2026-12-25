@tool
extends RefCounted

## Planar cubic Bézier with metre-based stations, a level tangent at each end
## of the vertical profile, and the same transverse datums as the baked library.
const Parts := preload("res://scripts/roads/road_parts.gd")
const TEMPLATES := {
	"avenue": ["Авеню", "avenue_straight_32"], "street": ["Улица", "street_straight_32"],
	"path": ["Проход квартала", "path_straight_16"], "park": ["Парковая тропа", "park_straight_24"],
	"viaduct": ["Эстакада", "viaduct_span_32"], "rail": ["Авеню с монорельсом", "avenue_monorail_straight_32"],
	"tunnel": ["Подземный тоннель", "street_tunnel_straight_32"],
	"alley": ["Узкий переулок", "alley_straight_24"], "mountain": ["Горная дорога", "mountain_32"],
	"canal": ["Канал с набережными", "canal_32"]}
const MAX_LENGTH := 800.0
var profile := ""
var template_id := ""
var backwards := false
var a := Vector2.ZERO
var b := Vector2.ZERO
var end := Vector2.ZERO
var rise := 0.0
var length := 0.0
var stations := PackedFloat64Array()
var radius := INF
var error := ""
var sampled := false
var ground_datum := -8.0
var _bounds := AABB()
var _axis: Array[Transform3D] = []


func _init(data: Dictionary) -> void:
	profile = str(data.get("profile", ""))
	if not TEMPLATES.has(profile) or not _coords(data.get("a"), 2) or not _coords(data.get("b"), 2) or not _coords(data.get("end"), 3) or typeof(data.get("reverse", false)) != TYPE_BOOL:
		error = "Некорректные точки или профиль."
		return
	template_id = TEMPLATES[profile][1]
	backwards = data.get("reverse", false)
	ground_datum = -8.0 if profile == "viaduct" else 0.0
	if data.has("ground"):
		if not (data.ground is int or data.ground is float) or not is_finite(float(data.ground)):
			error = "Некорректная отметка основания."
			return
		ground_datum = data.ground
	a = Vector2(data.a[0], data.a[1])
	b = Vector2(data.b[0], data.b[1])
	end = Vector2(data.end[0], data.end[2])
	rise = data.end[1]
	var control_length := a.length() + a.distance_to(b) + b.distance_to(end)
	if control_length > MAX_LENGTH * 2.0 or a.length() < .15 or b.distance_to(end) < .15:
		error = "Разнеси точки направления и концы дороги."
		return
	var count := clampi(ceili(control_length), 24, 1600)
	stations.append(0.0)
	var previous := Vector2.ZERO
	var width := outer_width()
	for i in range(count + 1):
		var t := float(i) / count
		var p := Vector2.ZERO.bezier_interpolate(a, b, end, t)
		var d := Vector2.ZERO.bezier_derivative(a, b, end, t)
		var dd := ((b - 2 * a) * (1.0 - t) + (end - 2 * b + a) * t) * 6.0
		var turn := absf(d.cross(dd))
		if d.length_squared() < .01:
			error = "Изгиб разворачивается на месте."
			return
		if turn > .000001:
			radius = minf(radius, pow(d.length(), 3) / turn)
		if i > 0:
			length += previous.distance_to(p)
			stations.append(length)
		previous = p
	sampled = true
	if length < maxf(4.0, width * 1.15) or length > MAX_LENGTH:
		error = "Длина участка должна быть от %.0f до %.0f м." % [ceilf(maxf(4.0, width * 1.15)), MAX_LENGTH]
	elif radius < width * 1.35:
		error = "Тесный изгиб. Минимальный радиус %.1f м." % (width * 1.35)
	elif profile == "canal" and absf(rise) > .001:
		error = "Концы канала должны быть на одном уровне."
	elif absf(rise) * 1.5 / length > (.105 if profile in ["park", "path"] else .14):
		error = "Уклон слишком крут. Удлини участок или уменьши подъём."
	elif end.length() < width and length > width * 4.0:
		error = "Концы участка перекрываются."
	else:
		# A long cubic can cross its own ribbon even with legal local radii.
		var samples := PackedVector2Array()
		var sample_step := maxf(2.0, width * .65)
		var intervals := ceili(length / sample_step)
		for i in range(intervals + 1):
			var f := frame_at(length * i / intervals)
			var p := Vector2(f.origin.x, f.origin.z)
			for j in range(samples.size()):
				if (i - j) * length / intervals > width * PI and p.distance_squared_to(samples[j]) < 4 * width * width:
					error = "Дорога пересекает собственный изгиб."
					return
			samples.append(p)


static func _coords(v: Variant, n: int) -> bool:
	if not v is Array or v.size() != n:
		return false
	for value: Variant in v:
		if not (value is float or value is int) or not is_finite(float(value)) or absf(value) > MAX_LENGTH * 2:
			return false
	return true


func outer_width() -> float:
	var bounds: Array = Parts.PARTS[template_id].bounds
	return maxf(absf(bounds[0][2]), absf(bounds[1][2]))


func frame_at(distance: float) -> Transform3D:
	var s := clampf(distance, 0, length)
	var index := clampi(stations.bsearch(s), 1, stations.size() - 1)
	var t := (index - 1 + inverse_lerp(stations[index - 1], stations[index], s)) / (stations.size() - 1)
	var p := Vector2.ZERO.bezier_interpolate(a, b, end, t)
	var direction := Vector2.ZERO.bezier_derivative(a, b, end, t).normalized()
	var u := s / length
	return Transform3D(Basis(Vector3(direction.x, 0, direction.y), Vector3.UP, Vector3(-direction.y, 0, direction.x)),
			Vector3(p.x, rise * u * u * (3 - 2 * u), p.y))


func grade_at(s: float) -> float:
	var u := clampf(s / length, 0, 1)
	return rise * 6 * u * (1.0 - u) / length


func ports() -> Array:
	var result := []
	for i in 2:
		var port: Dictionary = Parts.PARTS[template_id].ports[1 - i if backwards else i].duplicate()
		var frame := frame_at(length * i)
		var direction := frame.basis.x * (-1 if i == 0 else 1)
		port.at = [frame.origin.x, frame.origin.y, frame.origin.z]
		port.out = [direction.x, direction.z]
		result.append(port)
	return result


func bounds() -> AABB:
	# A change of alignment or ground datum constructs a new RoadCurve.
	# Keep the sampled local bounds across picking, framing and placement.
	if not _bounds.has_volume():
		_bounds = _measure_bounds()
	return _bounds


## Bounds and route consumers use the same local alignment every three
## metres. Keep only the transforms. Route descriptions remain editable.
func _frames() -> Array[Transform3D]:
	if _axis.is_empty():
		var samples: Array[Transform3D] = []
		var count := ceili(length / 3)
		samples.resize(count + 1)
		for i in samples.size():
			samples[i] = frame_at(length * i / count)
		samples.make_read_only()
		_axis = samples
	return _axis


func _measure_bounds() -> AABB:
	var limits: Array = Parts.PARTS[template_id].bounds
	var size_z := outer_width()
	var bounds3 := AABB(Vector3.ZERO, Vector3.ZERO)
	var levels := [float(limits[0][1]), float(limits[1][1])]
	for frame in _frames():
		for side: int in [-1, 1]:
			for height: float in levels:
				bounds3 = bounds3.expand(frame * Vector3(0, height, side * size_z))
	if profile == "viaduct":
		bounds3 = bounds3.expand(Vector3(bounds3.get_center().x, ground_datum - .45, bounds3.get_center().z))
	elif profile == "mountain":
		bounds3 = bounds3.expand(Vector3(bounds3.get_center().x, ground_datum - .28, bounds3.get_center().z))
	elif profile == "mountain":
		bounds3 = bounds3.expand(Vector3(bounds3.get_center().x, ground_datum - .28, bounds3.get_center().z))
	return bounds3.grow(.08)


func tile_length() -> float:
	return float(Parts.PARTS[template_id].ports[1].at[0])


func repetitions() -> int:
	return maxi(1, roundi(length / tile_length()))


## Deform every mesh, collider and luminaire from the same horizontal frame.
func tile_frame(tile: int, x: float) -> Transform3D:
	var fraction := clampf(x / tile_length(), 0, 1)
	var direction := -1 if backwards else 1
	var s := (tile + (1.0 - fraction if backwards else fraction)) * length / repetitions()
	var frame := frame_at(s)
	frame.basis.x = (frame.basis.x + Vector3.UP * grade_at(s)) * direction
	frame.basis.z *= direction
	return frame


func vertex_at(frame: Transform3D, p: Vector3) -> Vector3:
	var at := frame * Vector3(0, p.y, p.z)
	if profile == "mountain" and p.y <= -.279:
		at.y = minf(at.y, ground_datum + p.y)
	if profile == "viaduct" and p.y < -2.52:
		# The original shaft starts below its hammerhead and ends in a 38 cm
		# foundation. Keep that footing level as the deck gains elevation.
		var weight := clampf((-2.52 - p.y) / (8.07 - 2.52), 0, 1)
		at.y += weight * (minf(ground_datum, frame.origin.y - 3.1) + 8.0 - frame.origin.y)
	return at


## Return pairs of cross-sections where an open road descends below grade.
## The excavation and its retaining walls must sample exactly the same stations.
func trench_sections() -> Array:
	var result := []
	if profile in ["viaduct", "tunnel", "canal"] or minf(0, rise) >= ground_datum - .23:
		return result
	var sides := Vector2(-float(Parts.PARTS[template_id].routes[0].half_width), float(Parts.PARTS[template_id].routes[0].half_width))
	if profile == "rail":
		if backwards: sides.x = -12.45
		else: sides.y = 12.45
	var count := ceili(length / 1.5)
	for i in count:
		var s := length * i / count
		var e := length * (i + 1) / count
		var a := frame_at(s)
		var b_end := frame_at(e)
		var limit := ground_datum - .23
		if minf(a.origin.y, b_end.origin.y) >= limit:
			continue
		if maxf(a.origin.y, b_end.origin.y) > limit:
			var edge := frame_at(lerpf(s, e, inverse_lerp(a.origin.y, b_end.origin.y, limit)))
			if a.origin.y > limit: a = edge
			else: b_end = edge
		result.append([a * Vector3(0, 0, sides.x), b_end * Vector3(0, 0, sides.x),
				b_end * Vector3(0, 0, sides.y), a * Vector3(0, 0, sides.y), a.basis.z, b_end.basis.z])
	return result


func channel_cuts(pose: Transform3D) -> Array:
	var result := []
	var count := ceili(length / 2.0)
	var offset := Vector3.BACK * absf(Parts.PARTS[template_id].cuts[0][0][1])
	var previous := pose * frame_at(0.0)
	for i in range(1, count + 1):
		var current := pose * frame_at(length * i / count)
		var cut := PackedVector2Array()
		for p: Vector3 in [previous * -offset, current * -offset, current * offset, previous * offset]:
			cut.append(Vector2(p.x, p.z))
		result.append(cut)
		previous = current
	return result


func routes() -> Array:
	if profile == "canal":
		var banks := []
		var steps := ceili(length / 2.0)
		for bank: Dictionary in Parts.PARTS[template_id].routes:
			var line := bank.duplicate()
			line.points = []
			for i in range(steps + 1):
				var at := frame_at(length * i / steps) * Vector3(0, 0, bank.points[0][2])
				line.points.append([at.x, at.y, at.z])
			banks.append(line)
		return banks
	var source: Dictionary = Parts.PARTS[template_id].routes[0]
	var route := source.duplicate()
	var frames := _frames()
	var points := []
	points.resize(frames.size())
	for i in frames.size():
		var at := frames[i].origin
		points[i] = [at.x, at.y, at.z]
	route.points = points
	if backwards and route.has("side"):
		route.side = -int(route.side)
	var lights: Array = source.get("lights", Parts.PARTS[template_id].get("lights", []))
	if not lights.is_empty():
		route.lights = []
		for tile in repetitions():
			for light: Dictionary in lights:
				var f := tile_frame(tile, light.at[0])
				var at := f * Vector3(0, light.at[1], light.at[2])
				var beam := (f.basis * Vector3(light.beam[0], light.beam[1], light.beam[2])).normalized()
				route.lights.append({"at": [at.x, at.y, at.z], "beam": [beam.x, beam.y, beam.z]})
	return [route]
