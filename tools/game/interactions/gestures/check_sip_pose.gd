extends SceneTree

## Validate the two existing drinking vessels against the skin of every
## selectable Boardwalk outfit at four widths and in a moving turn.
const Avatar := preload("res://scripts/game/player/avatar.gd")
const Styles := Avatar.Styles
var errors: Array[String] = []
var samples := 0
var grip_gap := 0.
var lip_gap := 0.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hero := Avatar.new()
	root.add_child(hero)
	for look: int in Styles.ORDER:
		var data := Styles.fresh(look)
		var arm := 4 if look == Styles.Look.COURIER else 6
		for build in Styles.WIDTH.size():
			data.build = build
			hero.apply_style(data)
			var body := hero._rig._close_body[look].mesh.mesh.surface_get_arrays(0)
			var lips := PackedVector3Array()
			var fingers := PackedVector3Array()
			var skin: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
			var colors: PackedVector2Array = body[Mesh.ARRAY_TEX_UV]
			var weights: PackedVector2Array = body[Mesh.ARRAY_TEX_UV2]
			for i in skin.size():
				var bone := floori(weights[i].x * 16)
				var dye := floori(colors[i].x * 32)
				if bone == 2 and dye in [1, 29] and absf(skin[i].x) < .01:
					lips.append(skin[i])
				elif bone == arm and dye == 0 and skin[i].y < .87:
					fingers.append(skin[i])
			for mug in [false, true]:
				if not _fits(hero, arm, lips, fingers, mug):
					errors.append("Look %d build %d mug=%s" % [look, build, mug])
	hero.free()
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("SIP_POSE_CHECK ", JSON.stringify({"poses": samples, "lip_mm": lip_gap * 1000.,
			"grip_mm": grip_gap * 1000., "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _joint(hero: Avatar, id: int) -> Transform3D:
	var image := hero._rig._poses
	var q := image.get_pixel(2 * id, 0)
	var p := image.get_pixel(2 * id + 1, 0)
	return Transform3D(Basis(Quaternion(q.r, q.g, q.b, q.a)), Vector3(p.r, p.g, p.b))


func _fits(hero: Avatar, arm: int, lips: PackedVector3Array, fingers: PackedVector3Array, mug: bool) -> bool:
	hero.reset(0.)
	hero.sip(mug)
	for frame in 112:
		var running := frame > 26 and frame < 88
		var yaw := .19 * (frame - 37) if frame > 37 and frame < 71 else 0.
		var move := Vector3.FORWARD.rotated(Vector3.UP, yaw) * (6.6 if running else 2.)
		hero.animate(move, true, 1. / 60.)
		if frame not in [17, 26, 34, 45, 54, 64, 71, 83, 91]:
			continue
		var cup := hero.drink
		if not cup or not cup.visible or not cup.global_basis.is_equal_approx(cup.global_basis.orthonormalized()):
			return false
		var palm := cup.transform.affine_inverse() * _joint(hero, arm)
		var grip := INF
		for point in fingers:
			var q := palm * point
			# Hand contacts the narrow ceramic loop or paper sleeve.
			var gap := maxf(absf(q.y) - .055, Vector2(q.x, q.z).length() - .035)
			if mug:
				gap = maxf(absf(q.y - .006) - .028, Vector2(q.x, q.z + .071).length() - .009)
			grip = minf(grip, gap)
		grip_gap = maxf(grip_gap, grip)
		if grip > .010:
			return false
		if frame in [45, 54, 64]:
			var rim := Vector3(.046 if arm == 6 else -.046, .054, 0) if mug else Vector3(0, .073, .038)
			var head := cup.transform.affine_inverse() * _joint(hero, 2)
			var contact := INF
			for point in lips:
				contact = minf(contact, rim.distance_to(head * point))
			lip_gap = maxf(lip_gap, contact)
			if contact > .011:
				return false
		samples += 1
	return not hero.drink
