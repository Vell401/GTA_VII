extends MeshInstance3D

## Reuse the wrapped coral peonies on the upper right of the Bayglass cart.
## Its vase and shelf are separate materials. Select the stems, sleeve,
## foliage and petals once during loading and share them between recipients.
const Cart := preload("res://assets/streetscape/bayglass_flower_stand.glb")
const Crowd := preload("res://scripts/life/pedestrians.gd")
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Reply := preload("res://scripts/game/player/reply.gd")
const CROP := AABB(Vector3(.335, .92, 0), Vector3(.37, .55, .31))
const GRIP := Vector3(.521, 1.025, .154)
const MATERIALS := ["Bayglass pleated brown paper", "Bayglass coral peonies",
		"Bayglass deep leaf green", "Bayglass laurel green"]
static var _flowers: ArrayMesh

var _crowd: Crowd
var _walker: Crowd.Walker
var _actor: Actor
var _age := 0.0
var _left := false
var _offer: Reply
var _release := Vector3.INF
var _travel := 0.
var _beside_box := false
var _away := 0.


static func prepare() -> void:
	if _flowers:
		return
	var stand := Cart.instantiate()
	_flowers = ArrayMesh.new()
	for part: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
		var source := part.mesh
		for i in source.get_surface_count():
			var material := source.surface_get_material(i)
			if not material or material.resource_name not in MATERIALS:
				continue
			var arrays := source.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var selected := PackedInt32Array()
			for j in range(0, index.size(), 3):
				if CROP.has_point(points[index[j]]) and CROP.has_point(points[index[j+1]]) \
						and CROP.has_point(points[index[j+2]]):
					selected.append(index[j])
					selected.append(index[j+1])
					selected.append(index[j+2])
			if selected.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = selected
			_flowers.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			_flowers.surface_set_material(_flowers.get_surface_count() - 1, material)
	stand.free()


func give_to(crowd: Crowd, walker: Crowd.Walker, actor: Actor, offer: Reply) -> void:
	_crowd = crowd
	_offer = offer
	_beside_box = offer.beside_box
	_walker = walker
	_actor = actor
	_left = walker.look == Crowd.Cast.Look.COURIER
	mesh = _flowers
	custom_aabb = CROP
	process_physics_priority = 1
	hide()
	crowd.add_child(self)


func _physics_process(delta: float) -> void:
	_age += delta
	if not _actor.active or _actor.reaction or not _walker.detailed or _walker.eye_distance_sq > 18. * 18.:
		queue_free()
		return
	if _age < (.26 if _beside_box else .13):
		return
	# Pose rows change as pedestrians enter the close-up batch. Read the
	# CPU pose already calculated this tick, without a renderer readback.
	var row := _crowd._nearby.find(_walker)
	if row < 0:
		queue_free()
		return
	var poses := _crowd._batches._poses
	var column := 8 if _left else 12
	var q := poses.get_pixel(column, row)
	var offset := poses.get_pixel(column + 1, row)
	var hand := Vector3(offset.r, offset.g, offset.b)
	var side := -1. if _left else 1.
	hand += Quaternion(q.r, q.g, q.b, q.a) * Vector3(side * .285, .819, -.035)
	var body := _walker.transform_at(_walker.at, _walker._facing)
	hand = body * hand
	var hold := body.basis.orthonormalized() * Basis(Vector3.FORWARD, .21 * side)
	# Keep the stems upright until the recipient has drawn the gift clear
	# of the separate delivery carton.
	var tilt := -.49
	if _beside_box:
		if not _walker.attention:
			_away += delta
		tilt = lerpf(.40, -.06, smoothstep(.72, 1.36, _age))
		tilt = lerpf(tilt, -.49, smoothstep(.12, .68, _away))
	hold *= Basis(Vector3.RIGHT, tilt)
	if _offer:
		if _age < Reply.RELEASE:
			_offer.receiver = _crowd.to_global(hand)
		if not _offer.visible():
			_offer = null
			hide()
		else:
			var turn := smoothstep(.32, .64, _age)
			hold = (_crowd.global_basis.orthonormalized().transposed() * _offer.hold).slerp(hold, turn)
			hand = _handover(hand)
	if not _offer and _age < .46:
		return
	transform = Transform3D(hold, hand - hold * GRIP)
	cast_shadow = SHADOW_CASTING_SETTING_SHADOWS_ONLY if _walker.camera_fade >= 1. else SHADOW_CASTING_SETTING_ON
	show()


func _handover(target: Vector3) -> Vector3:
	if _age <= Reply.RELEASE:
		return _crowd.to_local(_offer.palm)
	# Let go once. Close hands overlap briefly, while a longer exchange
	# follows a shallow underarm arc to the moving recipient's fingers.
	if not _release.is_finite():
		_release = _crowd.to_local(_offer.palm)
		_travel = clampf(_release.distance_to(target) / 4.1, .10, .32)
	var t := _age - Reply.RELEASE
	if t >= _travel:
		_offer = null
		return target
	var point := _release.lerp(target, t / _travel)
	return point + Vector3.UP * 4.905 * t * (_travel - t)
