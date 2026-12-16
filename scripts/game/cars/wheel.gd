extends RefCounted

## One unsprung contact. The two shorter rays follow the tyre's round profile
## so a kerb, or a gap at the end of a bridge, is felt before the axle crosses it.
var wheel: MeshInstance3D
var front: bool
var mount: Vector3
var static_share: float
var drive_share: float
var normal: Vector3
var offset: Vector3
var stroke: float
var grounded: bool
var angle: float
var spin: float
var rolling_speed: float
## Local slip before the vehicle-wide peak/decay, sampled at the contact patch.
var lateral_speed := 0.0
var normal_load := 0.0
var loose_surface := false
var _query := PhysicsRayQueryParameters3D.new()
var _reach: float
var _radius: float


func _init(node: MeshInstance3D, body: RID, share: float, driven: float) -> void:
	wheel = node
	mount = wheel.position
	front = mount.z < 0.0
	static_share = share
	drive_share = driven
	_radius = mount.y
	_reach = _radius * .38
	_query.exclude = [body]
	_query.collision_mask = 3


func reset() -> void:
	grounded = false
	angle = 0.0
	rolling_speed = 0.0
	lateral_speed = 0.0
	normal_load = 0.0
	loose_surface = false
	spin = 0.0
	stroke = 0.0
	wheel.transform = Transform3D(Basis.IDENTITY, mount)


func sample(space: PhysicsDirectSpaceState3D, pose: Transform3D, steering: float, base: float) -> void:
	# Ackermann steering, positive angle points to the right (-Z is forward).
	var tangent := tan(steering)
	angle = atan(base * tangent / (base - mount.x * tangent)) if front else 0.0
	var up := pose.basis.y
	var origin := pose * Vector3(mount.x, 0, mount.z)
	var lead := -pose.basis.z * (_radius * .54)
	grounded = false
	stroke = -_reach
	for index in range(-1, 2):
		var point := origin + lead * index
		_query.from = point + up * (_radius * 1.4)
		_query.to = point - up * _reach
		var hit := space.intersect_ray(_query)
		if hit.is_empty():
			continue
		var n: Vector3 = hit.normal
		if n.dot(up) < .48:
			continue
		var h: Vector3 = hit.position
		# sagitta = radius * (1 - sqrt(1 - .54²))
		var deflection := (h - point).dot(up) - (.1583 * _radius if index else 0.0)
		if deflection > stroke:
			grounded = true
			stroke = deflection
			offset = h - pose.origin
			normal = n
			loose_surface = hit.collider.get_meta(&"footing", "") in ["gravel", "lawn", "clover", "worn_path"]


func animate(dt: float, lock: float) -> void:
	var extension := clampf(stroke, -_reach, _radius * .27)
	wheel.position.y = move_toward(wheel.position.y, _radius + extension, 2.8 * dt)
	spin = fposmod(spin - dt * rolling_speed * (1.0 - lock) / _radius, TAU)
	wheel.basis = Basis(Vector3.UP, -angle) * Basis(Vector3.RIGHT, spin)
