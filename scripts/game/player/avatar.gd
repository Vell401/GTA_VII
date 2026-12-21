extends Node3D

const Crowd := preload("res://scripts/life/pedestrians.gd")
const Cast := preload("res://scripts/life/walker_batches.gd")
const Reaction := preload("res://scripts/life/reaction.gd")
const Footsteps := preload("res://scripts/game/player/footsteps.gd")

var _wardrobe: Array[Crowd.Walker] = []
var _outfit := 0
var _rig := Cast.new()
var _parts: Array[MultiMeshInstance3D] = []
var _steps := Footsteps.new()
var _clock := 0.0
var _phase := 0.0
var _gait := 0.0
var _run := 0.0
var _air := 0.0
var _landing := 0.0
var _lead := 1.0
var _shadow_only := false


func _ready() -> void:
	for cut: int in [Cast.Look.BAY, Cast.Look.SHORE, Cast.Look.GARAGE]:
		var look := Crowd.Walker.new()
		look.index = _wardrobe.size()
		look.wear(cut)
		_wardrobe.append(look)
	scale = Vector3(1.02, 1.018, 1.025)
	_rig.setup(self, _wardrobe, AABB(Vector3(-1.1, -0.5, -1.1), Vector3(2.2, 2.6, 2.2)), 1)
	_parts.assign(get_children())
	add_child(_steps)
	visibility_changed.connect(_steps.reset)


func next_outfit() -> void:
	_outfit = (_outfit + 1) % _wardrobe.size()


func shadows_only(value: bool) -> void:
	if value == _shadow_only:
		return
	_shadow_only = value
	for part in _parts:
		if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			part.visible = not value
		else:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if value else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func reset(yaw: float) -> void:
	_steps.reset()
	rotation.y = yaw
	_clock = 0.0
	_phase = 0.0
	_gait = 0.0
	_run = 0.0
	_air = 0.0
	_landing = 0.0
	animate(Vector3.ZERO, true, 0.0)


func animate(motion: Vector3, grounded: bool, delta: float, reaction: Reaction = null) -> void:
	_clock += delta
	var speed := Vector2(motion.x, motion.z).length()
	var falling := reaction and reaction.locked
	if falling:
		speed = 0.0
	if speed > 0.12 and (not reaction or not reaction.active or reaction.age > .28):
		var yaw := atan2(-motion.x, -motion.z)
		rotation.y = rotate_toward(rotation.y, yaw, 12.0 * delta)
	_gait = move_toward(_gait, smoothstep(0.08, 1.1, speed), delta * 7.5)
	_run = move_toward(_run, smoothstep(1.95, 5.85, speed), delta * 4.5)
	if falling and grounded and reaction.take_landing():
		Footsteps.Sounds.one(_steps, "land1", Footsteps.LAND_DB, .93)
	if not falling and grounded and _air > 0.8:
		if _landing == 0.0:
			_steps.contact(_run, true)
		_landing = 0.095
	if not falling and not grounded and _air == 0.0:
		if motion.y > 1.0:
			_steps.takeoff()
		else:
			_steps.stop()
		_lead = signf(cos(_phase))
	_air = move_toward(_air, 0.0 if grounded else 1.0, delta * 8.0)
	_landing = move_toward(_landing, 0.0, 0.52 * delta)
	# Keep the sole fixed during stance. Stride and stance time both
	# change with speed, leaving a flight phase between running steps.
	var stride := lerpf(Crowd.STRIDE, 3.14, _run)
	if grounded:
		var previous := _phase
		_phase = fposmod(_phase + speed * delta * TAU / (stride * scale.z), TAU)
		# Each ankle begins stance at cycle zero, half a stride apart.
		if (_phase >= PI) != (previous >= PI) and _air == 0.0 and speed > 0.25:
			_steps.contact(_run, false)
	_pose(stride, grounded and (not reaction or not reaction.active), reaction)


func _pose(stride: float, grounded: bool, reaction: Reaction = null) -> void:
	_rig.begin()
	var gait := _gait * (1.0 - _air)
	var stance := lerpf(Crowd.STANCE, 0.285, _run)
	var hip_y := 0.904 - 0.015 * cos(_phase * 2.0) * gait - _landing
	hip_y -= _run * gait * (0.023 + 0.03 * cos(_phase * 2.0 - 1.45))
	var resting := (1.0 - _gait) * (1.0 - _air)
	var settle := sin(_clock * .82 + .89)
	var shift := .029 * settle * resting + .018 * sin(_phase) * gait
	var ankles := PackedVector3Array()
	var shoes: Array[Quaternion] = []
	for i in 2:
		var side := float(i * 2 - 1)
		var cycle := fposmod(_phase / TAU + 0.5 * i, 1.0)
		var swing := maxf(0.0, (cycle - stance) / (1.0 - stance))
		var reach := stride * stance * 0.5
		var travel := cycle * stride - reach
		if swing > 0.0:
			travel = lerpf(reach, -reach, smoothstep(0.0, 1.0, swing))
			travel += sin(TAU * swing) * 0.1 * _run
		var lift := sin(swing * PI) * (0.08 + _run * (0.21 + 0.12 * cos(PI * swing)))
		var step := Vector3(side * (0.116 - 0.026 * gait), 0.105 + lift * gait,
			0.018 + travel * gait + side * 0.06 * (1.0 - gait))
		var roll := minf(1.0, cycle / stance) * Crowd.STANCE + swing * (1.0 - Crowd.STANCE)
		var tilt := Crowd._shoe_angle(roll) * gait
		step.y += maxf(0.0, (0.09 if tilt > 0.0 else -0.17) * sin(tilt) - 0.1 * (1.0 - cos(tilt)))
		if _air > 0.0:
			var front := side * _lead < 0.0
			step.z += (-0.25 if front else 0.18) * _air
			step.y += (0.22 if front else 0.12) * _air
			tilt -= (0.22 if front else 0.64) * _air
		var slope := Quaternion.IDENTITY
		if grounded:
			var sole := to_global(Vector3(step.x, 0, step.z - 0.046 + tilt * 0.11))
			var query := PhysicsRayQueryParameters3D.create(sole + Vector3.UP * 0.36, sole - Vector3.UP * 0.42, 3)
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and hit.normal.y > 0.68:
				var normal := (global_basis.transposed() * Vector3(hit.normal)).normalized()
				var contact := to_local(hit.position)
				step.y += contact.y
				slope = Quaternion(Vector3.UP, normal)
				_rig.shoe_contact(contact, normal, Vector3.BACK, 1.0, lift * gait + _air * 0.16)
		ankles.append(step)
		shoes.append(slope * Quaternion(Vector3.RIGHT, tilt))
		var span := Vector2(shift + side * 0.09 - step.x, 0.006 - step.z)
		hip_y = minf(hip_y, step.y + sqrt(maxf(0.0, 0.803 * 0.803 - span.length_squared())))

	var pelvis := Vector3(shift, hip_y, 0.006)
	var twist := sin(_phase + 0.6) * gait
	var hips := Quaternion(Vector3.UP, -0.067 * twist) * Quaternion(Vector3.FORWARD, shift * 1.8)
	var chest := pelvis + hips * (Crowd.CHEST_REST - Crowd.HIP_REST)
	chest.y += sin(_clock * 1.8) * 0.004
	var torso := Quaternion(Vector3.UP, 0.14 * twist)
	torso *= Quaternion(Vector3.FORWARD, -.043 * settle * resting)
	torso *= Quaternion(Vector3.UP, .078 * resting)
	torso *= Quaternion(Vector3.RIGHT, -(0.045 + 0.22 * _run) * gait - 0.16 * _air - _landing)
	var head := chest + torso * (Crowd.HEAD_REST - Crowd.CHEST_REST)
	var look := Quaternion(Vector3.UP, 0.045 * twist + sin(_clock * 0.72) * 0.12 * (1.0 - _gait))
	look *= Quaternion(Vector3.RIGHT, -.042 * sin(_clock * 1.1 + .6) * resting)
	_rig.joint(0, 0, Crowd.HIP_REST, pelvis, hips)
	_rig.joint(0, 1, Crowd.CHEST_REST, chest, torso)
	_rig.joint(0, 2, Crowd.HEAD_REST, head, look)
	for i in 2:
		var side := float(i * 2 - 1)
		var hip := Crowd.HIP_REST + Vector3.RIGHT * side * 0.09
		var start := pelvis + hips * (hip - Crowd.HIP_REST)
		var knee := Vector3(side * 0.095, 0.50, -0.022)
		var ankle := Vector3(side * 0.09, 0.105, 0.018)
		var bend := Cast.bend(start, ankles[i], Vector3(side * 0.08, 0, -1), 0.407, 0.397)
		_segment(7 + i * 3, hip, knee, start, bend)
		_segment(8 + i * 3, knee, ankle, bend, ankles[i])
		_rig.joint(0, 9 + i * 3, ankle, ankles[i], shoes[i])
		var shoulder := Vector3(side * 0.193, 1.372, 0.001)
		var elbow := Vector3(side * 0.254, 1.123, 0.010)
		var wrist := Vector3(side * 0.286, 0.880, -0.025)
		var arm := chest + torso * (shoulder - Crowd.CHEST_REST)
		var swing := cos(_phase + PI * i + 0.25) * gait - side * _lead * _air
		var upper := -0.07 - 0.32 * _run - (0.42 + 0.36 * _run) * swing
		var forearm := 0.2 + 0.75 * _run + 0.45 * _air - 0.46 * swing
		upper -= resting * (.096 + .06 * side + .028 * settle)
		forearm += resting * (.175 + .092 * side + .035 * settle)
		var middle := arm + Basis(Vector3.RIGHT, upper) * (elbow - shoulder)
		middle.x += side * (0.12 * _air - 0.014)
		var hand := middle + Basis(Vector3.RIGHT, forearm) * (wrist - elbow)
		hand.x -= side * (0.02 + _run * 0.05)
		_segment(3 + i * 2, shoulder, elbow, arm, middle)
		_segment(4 + i * 2, elbow, wrist, middle, hand)
	if reaction and reaction.active:
		reaction.pose(_rig, global_transform, get_world_3d().direct_space_state)
	_rig.draw(_wardrobe[_outfit], Transform3D.IDENTITY, _phase, gait, true, true)
	_rig.finish()


func _segment(id: int, a: Vector3, b: Vector3, start: Vector3, end: Vector3) -> void:
	var turn := Quaternion((b - a).normalized(), (end - start).normalized())
	_rig.joint(0, id, a, start, turn)
