extends SceneTree

## Sample the imported clothing and skin in carton space. Check where the
## actual fingertips enter the slots, independently of the solver's targets.
const Avatar := preload("res://scripts/game/player/avatar.gd")
const Box := preload("res://scripts/game/interactions/commerce/work/flower_box.gd")
const Styles := Avatar.Styles
var errors: Array[String] = []
var samples := 0
var deepest := 0.
var loosest := 0.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var avatar := Avatar.new()
	root.add_child(avatar)
	var box := Box.new()
	box.pack_flowers(1)
	avatar.hands.carry(avatar, box)
	for look: int in Styles.ORDER:
		for build in Styles.WIDTH.size():
			var data := Styles.fresh(look)
			data.build = build
			avatar.apply_style(data)
			var arrays := avatar._rig._close_body[look].mesh.mesh.surface_get_arrays(0)
			avatar.reset(0.)
			avatar.hands._lift = 0.
			for tick in 104:
				var air := tick >= 52 and tick < 86
				var yaw := .17 * (tick - 37) if tick >= 37 and tick < 71 else 0.
				var speed := 6.6 if tick >= 25 and tick < 88 else (2. if tick >= 10 and tick < 25 else 0.)
				var motion := Vector3.FORWARD.rotated(Vector3.UP, yaw) * speed
				if air:
					motion.y = 6.1 - .35 * (tick - 52)
				avatar.animate(motion, not air, 1. / 60.)
				if tick % 8 == 0 and not _fits(avatar, arrays, look):
					errors.append("Look %d build %d frame %d" % [look, build, tick])
					break
	avatar.free()
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("FLOWER_GRIP_CHECK ", JSON.stringify({"poses": samples, "deepest_mm": deepest * 1000.,
			"min_entry_mm": (.254 - loosest) * 1000., "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _fits(avatar: Avatar, arrays: Array, look: int) -> bool:
	var box := avatar.hands.box
	if not box.visible or not box.global_basis.is_equal_approx(box.global_basis.orthonormalized()):
		return false
	var poses := avatar._rig._poses
	var joints: Array[Transform3D] = []
	for i in Avatar.Cast.JOINTS:
		var q := poses.get_pixel(2 * i, 0)
		var t := poses.get_pixel(2 * i + 1, 0)
		var joint := Transform3D(Basis(Quaternion(q.r, q.g, q.b, q.a)), Vector3(t.r, t.g, t.b))
		joints.append(box.transform.affine_inverse() * joint)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var rig: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var touch := Vector2.ONE
	var worst := 0.
	for i in points.size():
		var p := points[i]
		if p.y < .34 or p.y > 1.47:
			continue
		var a := floori(16 * rig[i].x)
		var b := floori(16 * rig[i].y)
		if look == Avatar.Cast.Look.MARKET and a == 4 and p.y < .84 and floori(32 * uv[i].x) != 0:
			if not avatar.hands._basket.get_shader_parameter(&"stow_basket"):
				return false
			continue
		var q := joints[a] * p
		if a != b:
			var blend := clampf((16 * rig[i].x - a - .12) / .46, 0., 1.)
			q = q.lerp(joints[b] * p, blend)
		q.x = absf(q.x)
		if q.x >= .254 or q.y <= 0. or q.y >= .354 or absf(q.z) >= .18:
			continue
		var depth := minf(.254 - q.x, minf(minf(q.y, .354 - q.y), .18 - absf(q.z)))
		if a == 4 or a == 6:
			var slot := maxf(absf(q.y - .258) - .0205, absf(q.z) - .070)
			if p.y < .86 and slot < 0.:
				var side := int(a == 6)
				touch[side] = minf(touch[side], q.x)
			depth = minf(depth, slot)
		worst = maxf(worst, depth)
	loosest = maxf(loosest, maxf(touch.x, touch.y))
	deepest = maxf(deepest, worst)
	samples += 1
	return maxf(touch.x, touch.y) <= .250 and worst < .004
