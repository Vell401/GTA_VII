extends "res://tools/game/interactions/commerce/cargo_case.gd"

const Neighbours := preload("res://scripts/game/interactions/neighbours/provider.gd")
const Bouquet := Neighbours.Bouquet
var neighbours: Neighbours


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/reply-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "GESTURES_CHECK", "gestures")


func _cleanup() -> void:
	_check(not paused, "Finish with free controls")


func _campaign() -> void:
	await _ticks()
	for provider in game.interactions._providers:
		if provider is Neighbours:
			neighbours = provider
	if not _check(neighbours and game.outing.store.complete_job("gift_test", 20) == OK, "Isolated shopping money"):
		return
	var crowd := game.district.motion._contacts.promenade
	var actor := crowd.walkers[3]
	if not _buy() or not await _face(actor):
		return
	var player := game.player
	var avatar := player._avatar
	var origin := player.global_position
	_tap(KEY_E)
	await _ticks(24)
	var right := _hand(6, 1.)
	if not _check(avatar.reply and not avatar.reply.offering and right.y > 1.48 and right.z < -.12,
			"Tap E raises the hero's own palm"):
		return
	await _angle("01-hello", Vector3(-2.04, 1.54, -1.57), Vector3(0, 1.30, -.47), 34.)
	var clock := avatar.reply.age
	paused = true
	await _ticks(7)
	_check(clock == avatar.reply.age and _hand(6, 1.).is_equal_approx(right), "Pause freezes the wave")
	paused = false
	await _ticks(12)
	_check(right.distance_to(_hand(6, 1.)) > .08, "A short wave crosses the shoulder")
	await _angle("02-wave", Vector3(1.13, 1.43, -1.49), Vector3(.10, 1.42, -.27), 38.)
	await _ticks(42)
	_check(not avatar.reply and _hand(6, 1.).y < 1. and player.global_position.distance_to(origin) < .02,
			"Finish in the walking pose without moving the capsule")
	if not await _give(actor):
		return
	var flowers := _flowers(crowd)
	await _ticks(19)
	if not _check(flowers and flowers.visible and avatar.reply and avatar.reply.offering,
			"The single confirmed bouquet appears in the donor's hand"):
		return
	_check(flowers.to_global(Bouquet.GRIP).distance_to(avatar.reply.palm) < .002,
			"Paper sleeve follows the donor's palm")
	await _angle("03-offer", Vector3(-1.88, 1.42, -.16), Vector3(0, 1.23, -.51), 39.)
	var previous := flowers.to_global(Bouquet.GRIP)
	var jump := 0.
	for i in 36:
		await physics_frame
		var grip := flowers.to_global(Bouquet.GRIP)
		jump = maxf(jump, grip.distance_to(previous))
		previous = grip
		if i == 12:
			_check(avatar.reply.palm.distance_to(avatar.reply.receiver) < .12, "Meet at the sleeve")
			await _angle("04-handoff", Vector3(-1.83, 1.44, -.76), Vector3(0, 1.25, -.53), 39.)
			await _angle("05-hands", Vector3(-1.21, 1.30, -.53), Vector3(0, 1.29, -.54), 35.)
	_check(jump < .075 and not flowers._offer and flowers == _flowers(crowd),
			"One continuous hand-off without a duplicate or a jump")
	await _angle("06-received", Vector3(-1.93, 1.52, -.11), Vector3(0, 1.25, -.58), 36.)
	await _ticks(24)
	_check(not avatar.reply and _hand(4, -1.).y < 1. and flowers.visible and game.outing.store.balance() == 11,
			"Only the neighbour keeps the purchase")
	if not await _take_order() or not _buy() or not await _face(crowd.walkers[0]):
		return
	_tap(KEY_E)
	await _ticks(24)
	var box := avatar.hands.box
	_check(avatar.reply and box and box.visible and _hand(6, 1.).y < 1.40, "Nod with a parcel in both hands")
	await _ticks(54)
	if not await _give(crowd.walkers[0]):
		return
	var gift := _flowers(crowd, crowd.walkers[0])
	if not _check(gift != null, "A distinct gift beside the delivery"):
		return
	var samples := _vertices(gift.mesh)
	var clear := true
	for tick in 104:
		await physics_frame
		if gift.visible:
			var local := box.global_transform.affine_inverse() * gift.global_transform
			# Include the blooms above the .354 m cardboard walls. Test
			# only indexed vertices of this bouquet, not the entire cart.
			var volume := AABB(Vector3(-.254, 0, -.18), Vector3(.508, .53, .36))
			for point in samples:
				if volume.has_point(local * point):
					clear = false
					break
		if tick == 28:
			_check(box == avatar.hands.box and box.visible and avatar.reply.offering,
					"A separate gift does not consume the delivery")
			await _angle("07-separate-orders", Vector3(2.16, 1.52, -1.21), Vector3(0, 1.18, -.56), 39.)
	_check(clear and gift.visible and not avatar.reply, "Clear the load through transfer and recovery")
	_tap(KEY_E)
	await _ticks(3)
	player.receive_traffic_impulse(Vector3.RIGHT * .91)
	await _ticks(3)
	_check(not avatar.reply and not box.visible, "A traffic reaction owns the pose")
	await _ticks(46)
	_check(avatar.hands.box == box and avatar.hands.carrying and _order().step == 1,
			"Return to the delivery after interruption")


func _buy() -> bool:
	var shop := _target("bayglass_florist")
	var stock := commerce.actions(shop)
	var item := stock.find_custom(func(a): return a.id == "bouquet")
	return _check(item >= 0 and commerce.perform(shop, stock[item], 0).ok and commerce.has_bouquet(),
			"Buy one gift at the real counter")


func _face(actor: Neighbours.Actor) -> bool:
	var player := game.player
	if player.first_person:
		player.toggle_view()
	var at := game.district.motion.to_global(actor.at)
	player.spawn_at(at + actor.forward * 1.18 + Vector3.UP * .02, at + Vector3.UP * 1.54)
	await _ticks(7)
	# A walker at a route end may still be taking a scheduled short break.
	for i in 95:
		if game.interactions.current.get("actor") == actor:
			break
		await physics_frame
	return _check(game.interactions.current.get("actor") == actor, "Select a real local walker")


func _give(actor: Neighbours.Actor) -> bool:
	var target := game.interactions.current
	_down(KEY_E, true)
	await _ticks(26)
	_down(KEY_E, false)
	if not _check(menu.visible and target.get("actor") == actor, "Hold for the local walker's actions"):
		return false
	var gift := _choose("gift")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_check(commerce.has_bouquet() and not game.player._avatar.reply, "Back starts no gesture or transfer")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	return _check(not paused and not commerce.has_bouquet() and not neighbours.perform(target, gift, 0).ok,
			"Confirm once, ignore a duplicate")


func _flowers(crowd: Node, actor: Neighbours.Actor = null) -> Bouquet:
	for node in crowd.get_children():
		if node is Bouquet and (not actor or node._actor == actor):
			return node
	return null


func _vertices(mesh: Mesh) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for index in data[Mesh.ARRAY_INDEX]:
			points.append(vertices[index])
	return points


func _hand(id: int, side: float) -> Vector3:
	var poses := game.player._avatar._rig._poses
	var q := poses.get_pixel(2 * id, 0)
	var t := poses.get_pixel(2 * id + 1, 0)
	return Vector3(t.r, t.g, t.b) + Quaternion(q.r, q.g, q.b, q.a) * Vector3(.282 * side, .81, -.037)


func _angle(id: String, eye: Vector3, aim: Vector3, lens: float) -> void:
	if capture.is_empty():
		return
	var frame := game.player._avatar.global_transform.orthonormalized()
	var camera := game.player.camera
	var original := camera.global_transform
	var fov := camera.fov
	paused = true
	game.ui.hide()
	camera.fov = lens
	camera.global_position = frame * eye
	camera.look_at(frame * aim)
	await _shot(id)
	camera.global_transform = original
	camera.fov = fov
	game.ui.show()
	paused = false
