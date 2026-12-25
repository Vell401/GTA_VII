extends RefCounted

## Optional Open Delirium++ hybrid physics. Only the falling pose comes
## from the native solver. Godot or CityMotion moves the pedestrian.
const Cast := preload("res://scripts/life/walker_batches.gd")
const PATH := "res://.godot/luma_delirium/"
const EXTENSION := PATH + "delirium_studio.gdextension"
const LIMIT := 2
const NEAR := 18.0
const FAR := 23.0
const FINISH := .72
const BUDGET_USEC := 1250
const STEP := 1.0 / 60.0
const PARTS := 21
# Boardwalk hips, chest, head, upper/lower arms, thighs, shins, shoes.
const MAP := [0, 10, 12, 14, 15, 18, 19, 1, 2, 3, 4, 5, 6]
const PARENT := [-1, 0, 1, 1, 3, 1, 5, 0, 7, 8, 0, 10, 11]
const REST := [
	Cast.HIP_REST, Cast.CHEST_REST, Cast.HEAD_REST,
	Vector3(-.193, 1.372, .001), Vector3(-.254, 1.123, .010),
	Vector3(.193, 1.372, .001), Vector3(.254, 1.123, .010),
	Vector3(-.09, .906, .006), Vector3(-.095, .50, -.022), Vector3(-.09, .105, .018),
	Vector3(.09, .906, .006), Vector3(.095, .50, -.022), Vector3(.09, .105, .018),
]

# Each native step advances an entire world. Isolated slots keep two
# pedestrians on unrelated roads from colliding inside the local solver.
static var _initialized := false
static var _free: Array[RefCounted] = []
static var _tick := -1
static var _steps := 0
static var _usec := 0

var _world: RefCounted
var _actor := -1
var _rest := PackedFloat32Array()
var _frames := PackedFloat32Array()
var _time := 0.0
var _direction := Vector3.ZERO
var _previous: Array[Quaternion] = []


static func prepare() -> void:
	if _initialized:
		return
	_initialized = true
	if not OS.has_feature("windows") or not OS.has_feature("x86_64") or "--no-delirium" in OS.get_cmdline_user_args():
		return
	for file: String in [EXTENSION, PATH + "delirium_studio.dll", PATH + "delirium_physics.dll"]:
		if not FileAccess.file_exists(file):
			return
	if not ClassDB.class_exists(&"DeliriumRuntime"):
		GDExtensionManager.load_extension(EXTENSION)
	if not ClassDB.class_exists(&"DeliriumRuntime"):
		return
	for slot in LIMIT:
		var sdk := ClassDB.instantiate(&"DeliriumRuntime") as RefCounted
		if not sdk or not sdk.initialize():
			break
		_free.append(sdk)


func start(kick: Vector3) -> bool:
	if _free.is_empty():
		return false
	_world = _free.pop_back()
	# The built-in character faces +Z, Boardwalk faces -Z.
	_actor = _world.spawn(Vector3.ZERO, PI)
	if _actor < 0:
		close()
		return false
	_rest = _world.part_frames(_actor)
	if _rest.size() != PARTS * 7:
		close()
		return false
	# Spread a broad panel strike across the pelvis and upper trunk. The
	# bridge takes Godot vectors in world space, in newton-seconds.
	kick = kick.limit_length(8.5)
	_direction = kick.normalized()
	if _world.impulse(_actor, 0, _point(_rest, 0), kick * 22.0) < 0 or \
			_world.impulse(_actor, 10, _point(_rest, 10), kick * 18.0) < 0:
		close()
		return false
	return true


func close() -> void:
	if not _world:
		return
	_release(_world, _actor)
	_world = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _world:
		_release(_world, _actor)


static func _release(world: RefCounted, actor: int) -> void:
	if actor >= 0:
		world.remove(actor)
	_free.append(world)


func _sample(age: float) -> void:
	if not _world:
		return
	var tick := Engine.get_physics_frames()
	if _tick != tick:
		_tick = tick
		_steps = 0
		_usec = 0
	# A skipped frame must not cause an unbounded catch-up burst.
	while _time + STEP <= age + .00001 and _steps < LIMIT and _usec < BUDGET_USEC:
		var start_time := Time.get_ticks_usec()
		_steps += 1
		if _world.step() < 0:
			close()
			return
		_frames = _world.part_frames(_actor)
		_usec += Time.get_ticks_usec() - start_time
		if _frames.size() != PARTS * 7:
			close()
			return
		_time += STEP


func apply(rig: Cast, age: float, room: float, reach: float, floor_rotation: Quaternion, distance_sq: float) -> void:
	_sample(age)
	if not _world or _frames.is_empty():
		return
	var weight := smoothstep(.015, .13, age) * (1.0 - smoothstep(.39, FINISH, age))
	weight *= smoothstep(.42, .93, room) * (1.0 - smoothstep(.04, .16, age - _time))
	weight *= 1.0 - smoothstep(NEAR * NEAR, FAR * FAR, distance_sq)
	if weight <= 0.0:
		_previous.clear()
		return
	# Calibrate each rotation in the native bind frame. Rebuild the chains
	# with Boardwalk's own segment lengths, without adding solver travel.
	var rotations: Array[Quaternion] = []
	var brace := smoothstep(.14, .43, age) * smoothstep(.45, .95, -_direction.z)
	var lateral := smoothstep(.57, .98, absf(_direction.x))
	var inverse := floor_rotation.inverse()
	var entering := _previous.is_empty()
	for i in MAP.size():
		var turn := _rotation(_frames, MAP[i]) * _rotation(_rest, MAP[i]).inverse()
		# Reach out before a face-first landing. On a side impact start
		# separating the legs before the roll onto the back.
		var amount := weight
		if i >= 7:
			amount *= smoothstep(.31, .87, reach) * (1.0 - lateral * .82)
		elif i >= 3:
			amount *= 1.0 - brace * .91
		var base := inverse * rig.joint_rotation(i)
		# A delayed first step (or a catch-up after a full fade) has no
		# previous solver pose. Limit its turn from the procedural pose.
		if entering:
			_previous.append(base)
		rotations.append(base.slerp(turn, amount).normalized())
	var pelvis := inverse * rig.posed_point(0, Cast.HIP_REST)
	var side := absf((rotations[0] * Vector3.RIGHT).y)
	pelvis.y = lerpf(pelvis.y, clampf(_frames[2], .16 + .067 * side, .99), weight)
	var points := PackedVector3Array()
	for i in MAP.size():
		var point := pelvis
		if i > 0:
			var parent: int = PARENT[i]
			point = points[parent] + rotations[parent] * (REST[i] - REST[parent])
		points.append(point)
		# A longer shin or a differently shaped shoe must not carry the
		# end of the chain through the local support plane.
		if i == 0:
			var width := absf((rotations[1] * Vector3.RIGHT).y)
			rotations[i] = _support(rotations[i], REST[1] - REST[0], point.y, .15 + width * .083)
		elif i == 1:
			var chin := minf(0.0, (rotations[2] * Vector3.UP).y)
			rotations[i] = _support(rotations[i], REST[2] - REST[1], point.y, .143 - chin * .17)
		elif i in [3, 5]:
			rotations[i] = _support(rotations[i], REST[i + 1] - REST[i], point.y, .078)
		elif i in [7, 10]:
			_plant(rotations, i, point)
		var angle := _previous[i].angle_to(rotations[i])
		if angle > .36:
			rotations[i] = _previous[i].slerp(rotations[i], .36 / angle).normalized()
		if i in [4, 6]:
			var wrist := Vector3(-.286 if i == 4 else .286, .88, -.025)
			rotations[i] = _support(rotations[i], wrist - REST[i], point.y, .12)
		rig.joint(rig.near_count, i, REST[i], floor_rotation * point, floor_rotation * rotations[i])
	_previous = rotations


static func _plant(rotations: Array[Quaternion], i: int, hip: Vector3) -> void:
	var shoe := rotations[i + 2]
	var sole := -minf((shoe * Vector3(0, -.10, .09)).y, (shoe * Vector3(0, -.09, -.19)).y)
	sole = maxf(.075, sole + .058 * absf((shoe * Vector3.RIGHT).y))
	var thigh: Vector3 = rotations[i] * (REST[i + 1] - REST[i])
	var shin: Vector3 = rotations[i + 1] * (REST[i + 2] - REST[i + 1])
	var ankle := hip + thigh + shin
	if ankle.y >= sole and hip.y + thigh.y >= .08:
		return
	ankle.y = maxf(sole, ankle.y)
	var hint := thigh + rotations[i] * Vector3.FORWARD * .12
	var knee := Cast.bend(hip, ankle, hint, thigh.length(), shin.length())
	knee.y = maxf(knee.y, .08)
	rotations[i] = Quaternion(thigh.normalized(), hip.direction_to(knee)) * rotations[i]
	rotations[i + 1] = Quaternion(shin.normalized(), knee.direction_to(ankle)) * rotations[i + 1]


static func _support(rotation: Quaternion, segment: Vector3, height: float, minimum: float) -> Quaternion:
	var current := rotation * segment
	if height + current.y >= minimum:
		return rotation
	var target := current.slide(Vector3.UP).normalized()
	var y := minimum - height
	target *= sqrt(maxf(0.0, segment.length_squared() - y * y))
	target.y = y
	return (Quaternion(current.normalized(), target.normalized()) * rotation).normalized()


# part_frames returns 21 raw [x,y,z, qx,qy,qz,qw] records in Z-up axes.
static func _point(frames: PackedFloat32Array, part: int) -> Vector3:
	var i := 7 * part
	return Vector3(frames[i], frames[i + 2], -frames[i + 1])


static func _rotation(frames: PackedFloat32Array, part: int) -> Quaternion:
	var i := 7 * part + 3
	return Quaternion(frames[i], frames[i + 2], -frames[i + 1], frames[i + 3]).normalized()
