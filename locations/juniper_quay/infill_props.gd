extends Node3D

enum Layout { COURT, CANOPY }

@export var layout: Layout

static var _canopy: ArrayMesh


func _ready() -> void:
	match layout:
		Layout.COURT: _build_court()
		Layout.CANOPY: _build_canopy()


func _build_court() -> void:
	var deck := _material(Color("#536e68"), .92)
	var key := _material(Color("#986654"), .90)
	var paint := _material(Color("#e1d7bc"), .70)
	var steel := _material(Color("#344a48"), .57)
	var rim := _material(Color("#ce6840"), .54)
	_box(Vector3(0, -.12, 0), Vector3(15.60, .24, 19.60), deck, true)
	_box(Vector3(0, .002, -4.7), Vector3(4.90, .004, 6.05), key)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.set_material(paint)
	var outline := [Vector2(-7.12, -8.97), Vector2(7.12, -8.97),
		Vector2(7.12, 8.97), Vector2(-7.12, 8.97), Vector2(-7.12, -8.97)]
	var lane := [Vector2(-2.45, -8.97), Vector2(-2.45, -1.68),
		Vector2(2.45, -1.68), Vector2(2.45, -8.97)]
	for path: Array in [outline, lane]:
		for i in path.size() - 1:
			_line(lines, path[i], path[i + 1])
	_arc(lines, Vector2(0, -1.68), 1.80, 0, PI)
	_arc(lines, Vector2(0, -7.34), 6.30, -.25, PI + .25)
	var marks := MeshInstance3D.new()
	marks.mesh = lines.commit()
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marks)
	_box(Vector3(0, 1.8, -9.55), Vector3(.20, 3.60, .20), steel, true)
	_box(Vector3(0, 3.30, -8.89), Vector3(.13, .14, 1.32), steel)
	_box(Vector3(0, 3.39, -8.28), Vector3(1.81, 1.03, .075), paint)
	var basket := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .224
	ring.outer_radius = .245
	ring.rings = 20
	ring.ring_segments = 8
	ring.material = rim
	basket.mesh = ring
	basket.position = Vector3(0, 3.05, -7.96)
	add_child(basket)
	for i in 10:
		var angle := TAU * i / 10.0
		var next := angle + TAU / 20
		var top := basket.position + Vector3(cos(angle) * .225, 0, sin(angle) * .225)
		var lower := basket.position + Vector3(cos(next) * .134, -.31, sin(next) * .134)
		var strand := _box((top + lower) * .5, Vector3(.011, top.distance_to(lower), .011), paint)
		strand.basis = Basis(Quaternion(Vector3.UP, (top - lower).normalized()))


func _build_canopy() -> void:
	# All courtyards share the two finishes. Each post still blocks the
	# same space, including after a plan move or rotation.
	var steel := SurfaceTool.new() if not _canopy else null
	var size := Vector3(.14, 3.04, .14)
	for x in [-4.18, 4.18]:
		for z in [-1.72, 1.72]:
			var center := Vector3(x, 1.52, z)
			_solid(self, size, center)
			if steel:
				_append_box(steel, center, size)
	if steel:
		for z in [-1.72, 1.72]:
			_append_box(steel, Vector3(0, 2.94, z), Vector3(9.14, .22, .18))
		var cedar := SurfaceTool.new()
		for i in 21:
			_append_box(cedar, Vector3(-4.52 + i * .452, 3.075, 0), Vector3(.15, .12, 4.16))
		steel.set_material(_material(Color("#334c48"), .75))
		cedar.set_material(_material(Color("#ac8154"), .85))
		_canopy = steel.commit()
		cedar.commit(_canopy)
	var shelter := MeshInstance3D.new()
	shelter.mesh = _canopy
	add_child(shelter)


static func _append_box(surface: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	surface.append_from(box, 0, Transform3D(Basis.IDENTITY, center))


static func _solid(parent: Node3D, size: Vector3, center := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.position = center
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	parent.add_child(body)


func _box(center: Vector3, size: Vector3, surface: Material, solid := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var geometry := BoxMesh.new()
	geometry.size = size
	geometry.material = surface
	instance.mesh = geometry
	instance.position = center
	add_child(instance)
	if solid:
		_solid(instance, size)
	return instance


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = roughness
	return surface


static func _line(tool: SurfaceTool, a: Vector2, b: Vector2) -> void:
	var direction := (b - a).normalized()
	var edge := Vector2(direction.y, -direction.x) * .028
	for p: Vector2 in [a + edge, b + edge, b - edge, a + edge, b - edge, a - edge]:
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(p.x, .009, p.y))


static func _arc(tool: SurfaceTool, center: Vector2, radius: float, start: float, end: float) -> void:
	var previous := center + Vector2.from_angle(start) * radius
	for i in range(1, 49):
		var point := center + Vector2.from_angle(lerpf(start, end, float(i) / 48)) * radius
		_line(tool, previous, point)
		previous = point
