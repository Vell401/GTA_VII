extends "res://scripts/life/pedestrians.gd"

## One Boardwalk pedestrian checks a phone, looks up, then raises it to call.
## The feet stay planted on the level pavement in the witness's local frame.
var _idle_yaw := 0.0
var _calling := 0.0


func _ready() -> void:
	name = "Witness"
	_dress([{"count": 1, "curve": null, "length": 1.0, "idle": true,
			"activity": 5, "outfit": 1, "top": Color("#e2ac49")}], 86)
	for batch: MultiMeshInstance3D in get_children():
		batch.multimesh.custom_aabb = AABB(Vector3(-.8, -.1, -.8), Vector3(1.6, 2.3, 1.6))
	standby(false)


func place(at: Vector3, pickup: Vector3) -> void:
	position = at
	_idle_yaw = atan2(at.x - pickup.x, at.z - pickup.z) - .55


func standby(active: bool) -> void:
	visible = active
	set_physics_process(active)
	_calling = 0.0
	rotation.y = _idle_yaw
	if active:
		_physics_process(0.0)


func call_patrol(delta: float, at: Vector3) -> void:
	set_physics_process(false)
	show()
	_calling = move_toward(_calling, 1.0, delta * 1.45)
	var aim := atan2(position.x - at.x, position.z - at.z)
	rotation.y = rotate_toward(rotation.y, aim, delta * 2.2)
	_physics_process(delta)


func _physics_process(delta: float) -> void:
	begin_walkers(delta)
	draw_walker(0, Vector3.ZERO, Vector3.FORWARD, 0, 0, 0)
	finish_walkers(Vector3.ZERO, delta)


func _support(_space: PhysicsDirectSpaceState3D, sole: Vector3) -> Dictionary:
	return {"position": sole, "normal": Vector3.UP}


func _pose_walker(person: Walker, pose: Transform3D, phase: float, gait: float,
		space: PhysicsDirectSpaceState3D, check_floor: bool) -> void:
	super(person, pose, phase, gait, space, check_floor)
	if _calling <= 0.0:
		return
	var head := _batches.posed_point(2, HEAD_REST)
	_batches.blend_joint(2, HEAD_REST, head, Quaternion(Vector3.FORWARD, .075), smoothstep(0, .5, _calling))
	var weight := smoothstep(.12, 1.0, _calling)
	var shoulder := Vector3(.193, 1.372, .001)
	var elbow := Vector3(.254, 1.123, .010)
	var wrist := Vector3(.286, .880, -.025)
	var start := _batches.posed_point(5, shoulder)
	var hand := _batches.posed_point(6, wrist).lerp(head + Vector3(.165, .06, -.06), weight)
	var hint := Vector3(.53, -.85, .55).lerp(Vector3(.65, -.55, -1), weight)
	var middle := Cast.bend(start, hand, hint, .256, .248)
	_bone_segment(0, 5, shoulder, elbow, start, middle)
	_bone_segment(0, 6, elbow, wrist, middle, hand)
	var phone := hand + Vector3(-.027, -.033, -.044).lerp(Vector3(-.045, .032, .025), weight)
	var angle := Quaternion(Vector3.RIGHT, -.33).slerp(Quaternion(Vector3.UP, PI * .5), weight)
	_batches.joint(0, 13, Vector3.ZERO, phone, angle)
