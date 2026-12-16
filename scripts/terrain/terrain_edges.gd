extends RefCounted

## A section runs from the exposed toe towards the high side, then down into
## the ground. All samples are in city metres. Ground supplies the datum shift.
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const FINISH := preload("res://scripts/terrain/terrain_edge.gdshader")
const LEVEL := .02
const TOE := -.10
const STONE := ["#ba9d7e", "#a0907e", "#c5aa88", "#a57f64", "#b39b86"]
static var _materials: Dictionary[String, Material] = {}


class Part:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func point(p: Vector3, metres := Vector2.ZERO, tint := Color.WHITE) -> int:
		positions.append(p)
		normals.append(Vector3.ZERO)
		uv.append(metres)
		colors.append(tint)
		return positions.size() - 1

	func triangle(a: int, b: int, c: int) -> void:
		var n := (positions[c] - positions[a]).cross(positions[b] - positions[a])
		if n.length_squared() < 1e-14: return # Toe of a radial join.
		indices.append(a)
		indices.append(b)
		indices.append(c)
		normals[a] += n
		normals[b] += n
		normals[c] += n

	func quad(a: int, b: int, c: int, d: int) -> void:
		if positions[a].distance_squared_to(positions[c]) <= positions[b].distance_squared_to(positions[d]):
			triangle(a, b, c)
			triangle(a, c, d)
		else:
			triangle(a, b, d)
			triangle(b, c, d)

	# Hard edges on masonry and coping. The slope instead shares its vertices.
	func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
			lo: Vector2, hi: Vector2, tint := Color.WHITE) -> void:
		var i := point(a, lo, tint)
		point(b, Vector2(hi.x, lo.y), tint)
		point(c, hi, tint)
		point(d, Vector2(lo.x, hi.y), tint)
		quad(i, i + 1, i + 2, i + 3)

	func commit(mesh: ArrayMesh, material: Material) -> void:
		if indices.is_empty(): return
		for i in normals.size():
			normals[i] = normals[i].normalized() if normals[i] != Vector3.ZERO else Vector3.UP
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)


var _height: Callable
var _kind: String
var _finish: String
var _rise: float
var _width: float
var _crest: float
var _body := Part.new()
var _trim := Part.new()
var _soil := Part.new()
var _stone := Part.new()
var _noise := FastNoiseLite.new()
var _fractures := FastNoiseLite.new()
var _rock_mid := Vector2.INF
var _rock_length := 0.0
var _steps: int
var _previous := PackedVector3Array()
var _last_u := 0.0


static func build(row: Dictionary, height: Callable) -> Node3D:
	return new()._build(row, height)


static func _material(id: String) -> Material:
	if _materials.has(id): return _materials[id]
	var material := ShaderMaterial.new()
	material.resource_name = "Terrain · " + id
	if id == "shoulder":
		material.shader = preload("res://shaders/city_editor_ground.gdshader")
		material.set_shader_parameter("show_grid", false)
		material.set_shader_parameter("sculpted_ground", true)
	else:
		material.shader = FINISH
		var maps := {
			"concrete": [0, Surfaces.QUAY_CONCRETE, Surfaces.QUAY_CONCRETE_NORMAL],
			"coping": [1, Surfaces.QUAY_CONCRETE, Surfaces.QUAY_CONCRETE_NORMAL],
			"brick": [2, preload("res://assets/surfaces/town_brick_albedo.jpg"), preload("res://assets/surfaces/town_brick_normal.jpg")],
			"stone": [3, preload("res://assets/surfaces/bluff_rock_albedo.jpg"), preload("res://assets/surfaces/bluff_rock_normal.jpg")],
			"rock": [4, preload("res://assets/surfaces/bluff_rock_albedo.jpg"), preload("res://assets/surfaces/bluff_rock_normal.jpg")],
			"embankment": [5, preload("res://assets/surfaces/sand_albedo.jpg"), preload("res://assets/surfaces/sand_normal.jpg")],
		}
		material.set_shader_parameter("finish", maps[id][0])
		material.set_shader_parameter("albedo_map", maps[id][1])
		material.set_shader_parameter("normal_map", maps[id][2])
		if id == "embankment":
			material.set_shader_parameter("grass_map", preload("res://assets/surfaces/grass_albedo.jpg"))
			material.set_shader_parameter("grass_normal", preload("res://assets/surfaces/grass_normal.jpg"))
	_materials[id] = material
	return material


func _build(row: Dictionary, height: Callable) -> MeshInstance3D:
	_height = height
	_kind = row.op
	_rise = row.height
	_width = row.get("width", 4.0)
	_crest = 2.0 if _kind == "wall" else _width + 1.5
	_finish = row.get("material", "concrete") if _kind == "wall" else _kind
	_noise.seed = 1469
	_noise.frequency = .58
	_noise.fractal_octaves = 3
	_fractures.noise_type = FastNoiseLite.TYPE_CELLULAR
	_fractures.fractal_type = FastNoiseLite.FRACTAL_NONE
	_fractures.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	_fractures.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	_fractures.frequency = .32
	var path := PackedVector2Array()
	for p: Array in row.points:
		path.append(Vector2(p[0], p[1]))
	_sweep(path)

	var mesh := ArrayMesh.new()
	_body.commit(mesh, _material(_finish))
	_trim.commit(mesh, _material("coping"))
	_soil.commit(mesh, _material("shoulder"))
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	body.set_meta(&"editor_ground", true)
	var shape := CollisionShape3D.new()
	shape.name = "Surface"
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	surface.add_child(body)
	# Keep split sandstone arrises out of the visitor's sliding collision.
	if not _stone.indices.is_empty():
		_stone.commit(mesh, _material("stone"))
	return surface


func _sweep(path: PackedVector2Array) -> void:
	var count := path.size() - 1
	var closed := path[0] == path[-1] and count > 2
	var normals := PackedVector2Array()
	var length := 0.0
	for i in count:
		var leg := path[i + 1] - path[i]
		normals.append(Vector2(-leg.y, leg.x).normalized())
		length += leg.length()
	# Reduce density on unusually long or wide cuts.
	var spacing := maxf(.30 if _kind == "rock" else .74, sqrt(length * maxf(_crest, _rise) / 55000.0))
	_steps = maxi(6, ceili(Vector2(_width, _rise).length() / spacing))
	var joins := PackedVector2Array()
	var runs := PackedFloat32Array()
	for i in count + 1:
		var a := normals[i - 1]
		var b := normals[i % count]
		var inner := (closed or (i > 0 and i < count)) and a.cross(b) > 0 and a.dot(b) > -.9999
		# Inside mitres intersect at equal perpendicular distances to both legs.
		var mitre := (a + b) / (1.0 + a.dot(b)) if inner else Vector2.ZERO
		joins.append(mitre)
		runs.append(absf(a.cross(mitre)) * _crest)
	for i in count + 1:
		if joins[i] == Vector2.ZERO: continue
		# A short leg between acute bends cannot hold two full mitres. Pinch
		# the shoulder before the offset reverses and produces inverted faces.
		var j := i - 1 if i > 0 else count - 1
		var k := i + 1 if i < count else 1
		var before := path[i].distance_to(path[j]) / (runs[i] + runs[j])
		var after := path[i].distance_to(path[k]) / (runs[i] + runs[k])
		joins[i] *= minf(1.0, .98 * minf(before, after))

	var u := 0.0
	var first := PackedVector3Array()
	for i in count:
		var a := path[i]
		var b := path[i + 1]
		var n := normals[i]
		var start := joins[i] if joins[i] != Vector2.ZERO else n
		var end := joins[i + 1] if joins[i + 1] != Vector2.ZERO else n
		if i == 0:
			if not closed and _kind != "wall":
				_return(a, a.direction_to(b), n, true)
			_station(a, start, u)
			first = _previous
		var distance := a.distance_to(b)
		var spans := maxi(1, ceili(distance / spacing))
		for j in range(1, spans + 1):
			var t := float(j) / spans
			_station(a.lerp(b, t), start.lerp(end, t), u + t * distance)
		if _finish == "stone": _blocks(a, b, u)
		u += distance
		if i + 1 == count and not closed:
			if _kind == "wall":
				_end(first, path[0], normals[0], true)
				_end(_previous, b, n, false)
			else:
				_return(b, a.direction_to(b), n, false)
		elif joins[i + 1] == Vector2.ZERO:
			# Outside turns follow the same radial distance as Terrain._bank.
			var next := normals[(i + 1) % count]
			var turn := n.angle_to(next)
			if is_zero_approx(turn): continue
			var pieces := maxi(2, ceili(absf(turn) * _crest / spacing))
			for j in range(1, pieces + 1):
				_station(b, next if j == pieces else n.rotated(turn * j / pieces), u)


func _at(p: Vector2, lift: float) -> Vector3:
	return Vector3(p.x, _height.call(p.x, p.y) + lift, p.y)


## Carry the natural slopes down into the same 1.5 m runout as the ground,
## so their returns end below grade instead of exposing vertical cut planes.
func _return(p: Vector2, along: Vector2, n: Vector2, first: bool) -> void:
	for i in range(1, 7):
		var offset := float(i - 7 if first else i) * .25
		_station(p + along * offset, n, 0, 1.0 - smoothstep(0, 1.5, absf(offset)))


func _station(p: Vector2, n: Vector2, u: float, taper := 1.0) -> void:
	var ring := PackedVector3Array()
	if _kind == "wall":
		_wall(p, n, u, ring)
	else:
		_slope(p, n, ring, taper)
	var back := p + n * _crest
	var lift := lerpf(TOE, _rise + LEVEL, taper)
	ring.append(_at(back - n * .75, lift))
	ring.append(_at(back, lift))
	ring.append(_at(back, TOE))
	if not _previous.is_empty():
		for i in range(-4, -1):
			_soil.face(_previous[i], ring[i], ring[i + 1], _previous[i + 1], Vector2.ZERO, Vector2.ONE)
	_previous = ring
	_last_u = u


func _wall(p: Vector2, n: Vector2, u: float, ring: PackedVector3Array) -> void:
	var bed := minf(.24, _rise * .22)
	var lip := _rise - minf(.14, _rise * .28)
	var recess := .057 if _finish == "stone" else .024
	var foot := _at(p, 0)
	for xy: Vector2 in [Vector2(0, TOE), Vector2(0, bed - .022), Vector2(recess, bed),
			Vector2(recess, lip), Vector2(0, lip + .014), Vector2(0, _rise - .007), Vector2(.027, _rise + LEVEL)]:
		ring.append(foot + Vector3(n.x * xy.x, xy.y, n.y * xy.x))
	ring.append(_at(p + n * .46, _rise + LEVEL))
	if _previous.is_empty(): return
	for i in ring.size() - 1:
		var part := _body if i == 2 else _trim
		var tint := Color(.115, .085, .062) if i == 2 and _finish == "stone" else Color.WHITE
		var lo := Vector2(_last_u, ring[i].y - foot.y)
		var hi := Vector2(u, ring[i + 1].y - foot.y)
		if i == 6:
			lo.y = .027
			hi.y = .46
		part.face(_previous[i], ring[i], ring[i + 1], _previous[i + 1], lo, hi, tint)


func _slope(p: Vector2, n: Vector2, ring: PackedVector3Array, taper: float) -> void:
	var start := _body.positions.size()
	var rock := _kind == "rock"
	var reach := 0.0
	var developed := Vector2(_width, _rise).length()
	if rock:
		# Measure the middle of the cut so a radial join has texture space.
		var mid := p + n * (_width * .5)
		if _rock_mid.is_finite(): _rock_length += _rock_mid.distance_to(mid)
		_rock_mid = mid
		reach = smoothstep(-.4, .45, _noise.get_noise_2d(p.x * .38, p.y * .38))
	for i in _steps + 1:
		var t := float(i) / _steps
		var d := _width * t
		var at := p + n * d
		var exposure := .65
		if rock and i > 0 and i < _steps:
			# Bow broad spurs towards the road, keeping the offset strictly
			# increasing and both ends of the section on their design lines.
			t += _noise.get_noise_2d(at.x * 6.7, at.y * 6.7) * .23 / _steps
			d = _width * t - reach * t * (1.0 - t) * minf(3.9, _width * .71)
			at = p + n * d
		var lift := _rise * smoothstep(0.0, 1.0, t) + LEVEL
		lift += (TOE - LEVEL) * (1.0 - smoothstep(0.0, .4, d))
		if rock and i > 0 and i < _steps:
			# Oblique bedding planes split into unequal angular blocks. Limit
			# their crowns and bury the fractured foot in the existing grade.
			var dip := lift * 1.46 + at.x * .16 - at.y * .19
			var joint := _fractures.get_noise_3d(at.x + lift * .22, dip, at.y - lift * .33) + 1.0
			var bed := _noise.get_noise_3d(at.x * .51, dip * .36, at.y * .51)
			var shoulder := smoothstep(0, .19, t) * (1.0 - smoothstep(.76, 1.0, t))
			exposure = clampf(joint * 3.65, 0.0, 1.0)
			var block := .075 + .24 * reach + .29 * smoothstep(-.32, .36, bed) + .43 * exposure
			lift += shoulder * block * minf(1.87, _rise * .37)
		var vertex := _at(at, lerpf(TOE, lift, taper))
		ring.append(vertex)
		var b := _body.point(vertex, Vector2(_rock_length, t * developed), Color(exposure, reach, t)) if rock else _body.point(vertex)
		if start > 0 and i > 0:
			var a := b - _steps - 1
			_body.quad(a - 1, b - 1, b, a)


func _end(ring: PackedVector3Array, p: Vector2, n: Vector2, first: bool) -> void:
	var section := PackedVector2Array()
	var start := _body.positions.size()
	for vertex in ring:
		var xy := Vector2((Vector2(vertex.x, vertex.z) - p).dot(n), vertex.y - ring[0].y + TOE)
		section.append(xy)
		_body.point(vertex, xy)
	var indices := Geometry2D.triangulate_polygon(section)
	for i in range(0, indices.size(), 3):
		var a := start + indices[i]
		var b := start + indices[i + 1]
		var c := start + indices[i + 2]
		_body.triangle(a, c if first else b, b if first else c)


func _blocks(a: Vector2, b: Vector2, u: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(a)
	var along := a.direction_to(b)
	var out := Vector3(along.y, 0.0, -along.x)
	var length := a.distance_to(b)
	var bottom := minf(.24, _rise * .22)
	var span := _rise - minf(.14, _rise * .28) - bottom
	var courses := maxi(1, roundi(span / .36))
	for row in courses:
		var y := bottom + row * span / courses + .009
		var h := span / courses - .018
		var x := 0.0
		while x < length - .09:
			var end := x + rng.randf_range(.62, 1.26)
			if end > length - .38: end = length
			var lo := _at(a + along * (x + .009), y) - out * .059
			var hi := _at(a + along * (end - .009), y) - out * .059
			var size := Vector3.UP * h
			var corners := [lo, hi, hi + size, lo + size]
			var front := PackedVector3Array()
			var mid := (lo + hi + size) * .5
			var depth := rng.randf_range(.044, .079)
			var tint := Color(STONE[rng.randi_range(0, STONE.size() - 1)]).srgb_to_linear()
			for v: Vector3 in corners:
				var inset := v.move_toward(mid, rng.randf_range(.018, .046))
				inset.y += signf(mid.y - v.y) * rng.randf_range(.005, .017)
				front.append(inset + out * (depth + rng.randf_range(-.009, .009)))
			var uv := Vector2(u + x, y)
			_stone.face(front[0], front[1], front[2], front[3], uv, Vector2(u + end, y + h), tint)
			for i in 4:
				_stone.face(corners[i - 1], corners[i], front[i], front[i - 1], uv,
						uv + Vector2(front[i].distance_to(front[i - 1]), depth), tint * .87)
			x = end
