@tool
extends StaticBody3D

## The seat faces +X. Both cantilevers rise from the water side of the bench.
const TEAL := Color("#216667")
const DEEP := Color("#21434a")
const BRASS := Color("#dda964")
const WIRE := Color("#a5b6b4")
const CEDAR := [Color("#de9b61"), Color("#ce8252"), Color("#d88e58")]
const BASE := Vector3(-.53, 0, 2.02)
const FORK := Vector3(-.65, 2.54, 2.52)

static var _mesh: ArrayMesh


func _init() -> void:
	if not _mesh:
		_mesh = _build()
	var shelter := MeshInstance3D.new()
	shelter.name = "PelicanSailAndSeat"
	shelter.mesh = _mesh
	shelter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(shelter)
	_box(Vector3(.04, .394, 0), Vector3(.56, .13, 3.64))
	_box(Vector3(-.28, .671, 0), Vector3(.109, .56, 3.64), Basis(Vector3.BACK, .24))
	for side: int in [-1, 1]:
		var mirror := Vector3(1, 1, side)
		var pole := (FORK - BASE) * mirror
		_box((FORK + BASE) * mirror * .5, Vector3(.16, pole.length(), .16),
				Basis(Quaternion(Vector3.UP, pole.normalized())))
	for z: float in [-1.79, 0, 1.79]:
		_box(Vector3(.005, .56, z), Vector3(.52, .26, .075))


func _box(center: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(axes, center)
	add_child(collider)


static func _surface(label: String, roughness: float, metallic: float, texture: Texture2D = null) -> SurfaceTool:
	var finish := StandardMaterial3D.new()
	finish.resource_name = label
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = roughness
	finish.metallic = metallic
	finish.albedo_texture = texture
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(finish)
	return tool


static func _build() -> ArrayMesh:
	var canvas := _surface("Sailcloth", .84, 0, preload("res://assets/surfaces/finishes/felt.png"))
	var wood := _surface("Oiled cedar", .49, 0, preload("res://assets/surfaces/finishes/timber.png"))
	var enamel := _surface("Marine enamel", .36, .29)
	var fittings := _surface("Rigging and brightwork", .28, .72)
	_sail(canvas, enamel)
	for side: int in [-1, 1]:
		_mast(enamel, fittings, side)
	_bench(wood, enamel, fittings)
	var result := ArrayMesh.new()
	for tool: SurfaceTool in [canvas, wood, enamel, fittings]:
		tool.index()
		tool.commit(result)
	var fabric := result.surface_get_material(0) as StandardMaterial3D
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result


# A saddle with its two high corners on opposite diagonals. The cut of
# each edge pulls in between clews. The end spars sit outside the cloth.
static func _sail_at(u: float, v: float) -> Vector3:
	var bow := 4 * u * (1 - u)
	var sag := 4 * v * (1 - v)
	var x := lerpf(-.88, 1.075, u) - .235 * sag * (2 * u - 1)
	var y := lerpf(lerpf(2.65, 3.58, u), lerpf(3.64, 2.67, u), v)
	return Vector3(x, y - .255 * sag - .08 * bow + .115 * sag * bow,
			(2.45 - .245 * bow) * (2 * v - 1))


static func _sail(canvas: SurfaceTool, enamel: SurfaceTool) -> void:
	var cuts := [0.0, .04, .065, .075, .14, .21, .29, .39, .50, .61, .71, .79, .86, .925, .935, .96, 1.0]
	var hem := [Color("#277a75"), Color("#ffeac2"), Color("#dea454")]
	# Six widths of cloth, with the overlap sewn into the mesh itself.
	var joins := [0.0, .015, .027, .031]
	for i in range(1, 6):
		var v := i / 6.0
		joins.append_array([v - .083, v - .002, v + .002])
	joins.append_array([.917, .969, .973, .985, 1.0])
	for j in joins.size() - 1:
		for i in cuts.size() - 1:
			var edge := mini(mini(i, cuts.size() - i - 2), mini(j, joins.size() - j - 2))
			var tint := Color("#fff4d8") if j % 3 != 2 else Color("#dbc8a7")
			canvas.set_color(hem[edge] if edge < 3 else tint)
			for offset in [0, 1, 2, 0, 2, 3]:
				var u: float = cuts[i + int(offset == 1 or offset == 2)]
				var v: float = joins[j + int(offset >= 2)]
				var du := _sail_at(u + .001, v) - _sail_at(u - .001, v)
				var dv := _sail_at(u, v + .001) - _sail_at(u, v - .001)
				canvas.set_normal(dv.cross(du).normalized())
				canvas.set_uv(Vector2(u * 3, v * 7))
				canvas.add_vertex(_sail_at(u, v))
	for end: float in [0, 1]:
		var lengthwise: Array[Vector3] = []
		var crosswise: Array[Vector3] = []
		for i in 17:
			lengthwise.append(_sail_at(end, i / 16.0))
			crosswise.append(_sail_at(i / 16.0, end))
		_tube(enamel, Color("#f4dfae"), lengthwise, .014, .014, 6)
		_tube(enamel, Color("#f4dfae"), crosswise, .014, .014, 6)


static func _mast(paint: SurfaceTool, metal: SurfaceTool, side: int) -> void:
	var mirror := Vector3(1, 1, side)
	var base := BASE * mirror
	var fork := FORK * mirror
	var shaft := base.direction_to(fork)
	_tube(paint, DEEP, [base, base + Vector3.UP * .045], .155, .147, 16)
	_tube(paint, TEAL, [base + shaft * .04, base + shaft * .2], .107, .083, 12)
	_tube(paint, TEAL, [base + shaft * .19, fork], .08, .059, 12)
	for i in 4:
		var bolt := base + Vector3(.125, .045, 0).rotated(Vector3.UP, TAU * i / 4)
		_tube(metal, BRASS, [bolt, bolt + Vector3.UP * .015], .017, .017, 6)
	for collar: Vector3 in [base + shaft * .195, fork - shaft * .14]:
		_tube(metal, BRASS, [collar, collar + shaft * .039], .086, .086, 12)
	var rear := _sail_at(0, .5 + .5 * side)
	var fore := _sail_at(1, .5 + .5 * side)
	var head := rear + Vector3(-.113, .066, .236 * side)
	var tip := fore + Vector3(.113, .066, .236 * side)
	_tube(paint, TEAL, [fork - shaft * .14, fork, fork.lerp(head, .46) + Vector3.UP * .056, head], .062, .036)
	# The sweeping compression member and its straight stainless stay
	# make an open truss above the aisle, with no front upright.
	var boom: Array[Vector3] = [fork - shaft * .13]
	for i in 11:
		var t := i / 10.0
		var point := fork.lerp(tip, t)
		point.y -= (tip.y - fork.y) * .85 * t * (1.0 - t)
		point.z += side * .11 * t * (1.0 - t)
		boom.append(point)
	_tube(paint, TEAL, boom, .06, .033, 10)
	_tube(metal, WIRE, [head, tip], .011, .011)
	for end: Vector3 in [head, tip]:
		var clew := rear if end == head else fore
		var stay := end.direction_to(tip if end == head else head)
		_tube(metal, BRASS, [end - stay * .014, end + stay * .145], .024, .022)
		_tube(metal, WIRE, [end, clew], .018, .018)
		_tube(metal, BRASS, [end.lerp(clew, .38), end.lerp(clew, .83)], .033, .027)
		_tube(paint, DEEP, [end - Vector3.BACK * .045, end + Vector3.BACK * .045], .057, .057, 10)
		_tube(metal, BRASS, [end - Vector3.BACK * .05, end + Vector3.BACK * .05], .029, .029, 10)


static func _bench(wood: SurfaceTool, paint: SurfaceTool, metal: SurfaceTool) -> void:
	# Section through the slats, from the rolled lip to the reclining back.
	var section := [Vector2(.329, .418), Vector2(.243, .448), Vector2(.15, .442),
			Vector2(.056, .432), Vector2(-.038, .423), Vector2(-.132, .42),
			Vector2(-.207, .454), Vector2(-.233, .535), Vector2(-.244, .62),
			Vector2(-.263, .707), Vector2(-.288, .794), Vector2(-.316, .881), Vector2(-.346, .958)]
	for i in section.size() - 1:
		var a: Vector2 = section[i]
		var b: Vector2 = section[i + 1]
		var edge := a.direction_to(b) * .005
		for side: int in [-1, 1]:
			_slat(wood, a + edge, b - edge, side * .9, i)
	# Each bank carries on two ribs, joined by a continuous front rail.
	_tube(paint, DEEP, [Vector3(.249, .383, -1.80), Vector3(.249, .383, 1.80)], .037, .037)
	for z: float in [-1.735, -.063, .063, 1.735]:
		_tube(paint, DEEP, [Vector3(.272, .393, z), Vector3(-.114, .364, z),
				Vector3(-.213, .392, z), Vector3(-.262, .458, z),
				Vector3(-.288, .61, z), Vector3(-.373, .925, z)], .042, .032)
	for z: float in [-1.79, 0, 1.79]:
		var foot := Vector3(.008, 0, z)
		_tube(paint, DEEP, [foot, foot + Vector3.UP * .03], .112, .10, 12)
		_tube(paint, TEAL, [foot + Vector3.UP * .027, foot + Vector3.UP * .225,
				Vector3(-.035, .363, z)], .071, .047, 10)
		_tube(metal, BRASS, [foot + Vector3.UP * .047, foot + Vector3.UP * .07], .074, .074, 10)
		_tube(paint, TEAL, [Vector3(.25, .385, z), Vector3(.302, .528, z),
				Vector3(.3, .586, z), Vector3(.275, .629, z), Vector3(.218, .65, z),
				Vector3(-.294, .666, z)], .026, .03, 10)
		_tube(metal, BRASS, [Vector3(-.301, .664, z - .047), Vector3(-.301, .664, z + .047)], .023, .023)


# Chamfered boards. Unwrap the grain along the board and round each lip.
static func _slat(wood: SurfaceTool, a: Vector2, b: Vector2, z: float, index: int) -> void:
	var along := a.direction_to(b) * .006
	var out := along.orthogonal().normalized()
	var ring := [a + along + out * .02, b - along + out * .02, b + out * .014,
			b - out * .014, b - along - out * .02, a + along - out * .02,
			a - out * .014, a + out * .014]
	var u := index * .139
	var near := z - .857
	var far := z + .857
	wood.set_color(CEDAR[index % 3])
	for i in ring.size():
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % ring.size()]
		var next := u + p.distance_to(q)
		var normal := p.direction_to(q).orthogonal()
		wood.set_normal(Vector3(normal.x, normal.y, 0))
		for offset in [0, 1, 2, 0, 2, 3]:
			var xy := q if offset >= 2 else p
			var depth := far if offset == 1 or offset == 2 else near
			wood.set_uv(Vector2(next if offset >= 2 else u, depth) * 1.2)
			wood.add_vertex(Vector3(xy.x, xy.y, depth))
		u = next
	for depth: float in [near, far]:
		wood.set_normal(Vector3.FORWARD if depth == near else Vector3.BACK)
		for i in range(1, ring.size() - 1):
			for k in ([0, i, i + 1] if depth == near else [0, i + 1, i]):
				var xy: Vector2 = ring[k]
				wood.set_uv(xy)
				wood.add_vertex(Vector3(xy.x, xy.y, depth))


static func _tube(tool: SurfaceTool, tint: Color, path: Array[Vector3], start: float, finish: float,
		sides := 8) -> void:
	tool.set_color(tint)
	var axis := path[0].direction_to(path[1])
	var x := Vector3.BACK if absf(axis.z) < .95 else Vector3.RIGHT
	var prev := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in path.size():
		axis = path[maxi(0, i - 1)].direction_to(path[mini(i + 1, path.size() - 1)])
		var y := axis.cross(x).normalized()
		x = y.cross(axis)
		var radius := lerpf(start, finish, float(i) / (path.size() - 1))
		var ring := PackedVector3Array()
		var radial := PackedVector3Array()
		for j in sides:
			var angle := TAU * j / sides
			var n := x * cos(angle) + y * sin(angle)
			radial.append(n)
			ring.append(path[i] + n * radius)
		for j in sides:
			var k := (j + 1) % sides
			if i > 0:
				for id: int in [0, 1, 2, 0, 2, 3]:
					var idx := j if id < 2 else k
					var current := id == 1 or id == 2
					tool.set_normal(radial[idx] if current else normals[idx])
					tool.add_vertex(ring[idx] if current else prev[idx])
			if i == 0 or i == path.size() - 1:
				tool.set_normal(-axis if i == 0 else axis)
				tool.add_vertex(path[i])
				tool.add_vertex(ring[j] if i == 0 else ring[k])
				tool.add_vertex(ring[k] if i == 0 else ring[j])
		prev = ring
		normals = radial
