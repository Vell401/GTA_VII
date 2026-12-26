extends RefCounted

## The tread, leading/trailing arcs and two shoulders share a single contact.
## A kerb under the edge of a tyre must be felt before the hub crosses it.
const Handling := preload("res://scripts/game/cars/handling.gd")
const TREAD := [0, -1, 1, -2, 2]
const LOOSE := {"gravel": .79, "sand": .67, "lawn": .63, "clover": .63, "worn_path": .73}

var wheel: MeshInstance3D
var _visual_position: Vector3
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
var surface_grip := 1.0
var loose_surface := false
var _query := PhysicsRayQueryParameters3D.new()
var _reach: float
var _radius: float
var _shoulder: float
var _last_stroke := 0.0
var _continuous := false
var _grip := 1.0


func _init(node: MeshInstance3D, body: RID, share: float, driven: float, width: float,
		anchor := Vector3.ZERO) -> void:
	wheel = node
	mount = wheel.position if wheel else anchor
	_visual_position = mount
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
	surface_grip = 1.0
	loose_surface = false
	spin = 0.0
	stroke = 0.0
	_visual_position = mount
	if wheel:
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
	_continuous = grounded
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
			_grip = LOOSE.get(hit.collider.get_meta(&"footing", ""), 1.0)
			loose_surface = _grip < 1.0


## Prepare both wheels before splitting axle torque. Solve the spring and
## damper at the end of this step so a kerb cannot excite a one-tick rebound.
func prepare(setup: Handling, opposite, speed: Vector3, dt: float) -> void:
	velocity = speed
	# Honour a drop in friction immediately. Pick the load back up over the
	# next few ticks as the tread clears the loose edge of the road.
	surface_grip = minf(_grip, surface_grip + 3.2 * dt) if _continuous else _grip
	var spring := setup.spring * stroke
	if opposite.grounded:
		# Limit the anti-roll bar's leverage over the wheel still on the road.
		spring += .25 * setup.spring * clampf(stroke - opposite.stroke, -.065, .065)
	var vertical := speed.dot(normal)
	var damping := setup.damper + setup.spring * dt
	# Subtract chassis motion. The damper also feels steps which a flat
	# contact normal cannot capture. On landing or deep compression leave
	# the impact to the spring and the actual vertical speed.
	var rise := stroke - _last_stroke + vertical * dt
	if _continuous:
		var kick := clampf(.36 * rise / dt, -.10, .96)
		spring += setup.damper * kick * (1.0 - smoothstep(.05, .115, maxf(absf(rise), stroke)))
	var response := (spring - damping * vertical) / (1.0 + damping * dt)
	normal_load = clampf(1.0 + response / 9.81, 0.0, 6.0)
	bump = maxf(smoothstep(.02, .065, absf(rise)), move_toward(bump, 0.0, dt * 4.0))


func animate(dt: float, lock: float) -> void:
	var extension := clampf(stroke, -_reach, _radius * .27)
	_visual_position.y = move_toward(_visual_position.y, _radius + extension, 2.8 * dt)
	spin = fposmod(spin - dt * rolling_speed * (1.0 - lock) / _radius, TAU)
	if wheel:
		show_pose()


func show_pose() -> void:
	wheel.position = _visual_position
	wheel.basis = Basis(Vector3.UP, -angle) * Basis(Vector3.RIGHT, spin)
