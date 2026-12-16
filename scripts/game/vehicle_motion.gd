extends RefCounted

## A reversible glTF clip driven by the physics clock. Sample only this clip's
## tracks so a running engine, a spinning wheel or another clip keeps its pose.
var amount := 0.0
var target := 0.0
var _clip: Animation
var _gear: bool
var _parts: Dictionary[StringName, Node3D] = {}
var _tracks: Dictionary[int, Node3D] = {}
var _links: Array[Dictionary] = []


func _init(player: AnimationPlayer, clip_name: StringName) -> void:
	_clip = player.get_animation(clip_name)
	_gear = clip_name == &"RetractGear"
	var root := player.get_node(player.root_node)
	for i in _clip.get_track_count():
		# glTF import also supplies single rest keys for the other clip's
		# nodes. Sampling those would redeploy a stair when retracting gear.
		if _clip.track_get_key_count(i) < 2:
			continue
		var part := root.get_node(_clip.track_get_path(i)) as Node3D
		_tracks[i] = part
		_parts[part.name] = part


func bind(shape: CollisionShape3D, part_name: StringName) -> void:
	if _parts.has(part_name):
		var part := _parts[part_name]
		_links.append({"shape": shape, "part": part, "offset": part.transform.affine_inverse() * shape.transform})


func reset(value: float) -> void:
	target = value
	_sample(value)


func moving() -> bool:
	return target != amount


func duration() -> float:
	return _clip.length


func advance(delta: float, rate := 1.0) -> void:
	if moving():
		var value := move_toward(amount, target, delta * rate / _clip.length)
		_sample(target if absf(target - value) < .000001 else value)


func _sample(value: float) -> void:
	amount = value
	var time := _clip.length * amount
	for i in _tracks:
		var part := _tracks[i]
		match _clip.track_get_type(i):
			Animation.TYPE_POSITION_3D:
				part.position = _clip.position_track_interpolate(i, time)
			Animation.TYPE_ROTATION_3D:
				part.quaternion = _clip.rotation_track_interpolate(i, time)
	for link in _links:
		var shape: CollisionShape3D = link.shape
		var part: Node3D = link.part
		shape.transform = part.transform * link.offset
		if _gear:
			shape.disabled = amount == 1.0
