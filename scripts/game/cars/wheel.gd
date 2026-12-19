extends RefCounted

## The tread, leading/trailing arcs and two shoulders share a single contact.
## A kerb under the edge of a tyre must be felt before the hub crosses it.
const Handling := preload("res://scripts/game/cars/handling.gd")
const TREAD := [0, -1, 1, -2, 2]
const LOOSE := ["gravel", "lawn", "clover", "worn_path"]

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
var velocity := Vector3.ZERO
var bump := 0.0
## Local slip before the vehicle-wide peak/decay, sampled at the contact patch.
var lateral_speed := 0.0
var normal_load := 0.0
var loose_surface := false
var _query := PhysicsRayQueryParameters3D.new()
var _reach: float
var _radius: float
var _shoulder: float
var _last_stroke := 0.0


func _init(node: MeshInstance3D, body: RID, share: float, driven: float, width: float) -> void:
	wheel = node
	mount = wheel.position
	front = mount.z < 0.0
	static_share = share
	drive_share = driven
	_radius = mount.y
	_shoulder = width * .40
	_reach = _radius * .38
	_query.exclude = [body]
	_query.collision_mask = 3


func reset() -> void:
	grounded = false
	angle = 0.0
	rolling_speed = 0.0
	velocity = Vector3.ZERO
	bump = 0.0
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
	var ahead := pose.basis.x * sin(angle) - pose.basis.z * cos(angle)
	var lead := ahead * (_radius * .54)
	var shoulder := ahead.cross(up) * _shoulder
	_last_stroke = stroke
	grounded = false
	normal_load = 0.0
	stroke = -_reach
	# Start with the centre. On a continuous road no other ray needs
	# to read material metadata or replace the contact point.
	for index: int in TREAD:
		var edge := absi(index) == 2
		var point := origin + (shoulder * signi(index) if edge else lead * index)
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
		var arc := .1583 * _radius if index else 0.0
		var deflection := (h - point).dot(up) - (.16 * _shoulder if edge else arc)
		if deflection > stroke:
			grounded = true
			stroke = deflection
			offset = h - pose.origin
			normal = n
			loose_surface = hit.collider.get_meta(&"footing", "") in LOOSE


## Prepare both wheels before splitting axle torque. Solve the spring and
## damper at the end of this step so a kerb cannot excite a one-tick rebound.
func prepare(setup: Handling, opposite, speed: Vector3, dt: float) -> void:
	velocity = speed
	var spring := setup.spring * stroke
	if opposite.grounded:
		# Limit the anti-roll bar's leverage over the wheel still on the road.
		spring += .25 * setup.spring * clampf(stroke - opposite.stroke, -.065, .065)
	var vertical := speed.dot(normal)
	var damping := setup.damper + setup.spring * dt
	var response := (spring - damping * vertical) / (1.0 + damping * dt)
	normal_load = clampf(1.0 + response / 9.81, 0.0, 6.0)
	# Subtract chassis motion. Only an abrupt change in road height should
	# release differential preload, not steady roll or braking dive.
	var step := absf(stroke - _last_stroke + vertical * dt)
	bump = maxf(smoothstep(.02, .065, step), move_toward(bump, 0.0, dt * 4.0))


func animate(dt: float, lock: float) -> void:
	var extension := clampf(stroke, -_reach, _radius * .27)
	wheel.position.y = move_toward(wheel.position.y, _radius + extension, 2.8 * dt)
	spin = fposmod(spin - dt * rolling_speed * (1.0 - lock) / _radius, TAU)
	wheel.basis = Basis(Vector3.UP, -angle) * Basis(Vector3.RIGHT, spin)
