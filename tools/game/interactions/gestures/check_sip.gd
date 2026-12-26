extends "res://tools/game/interactions/commerce/cargo_case.gd"

const Styles := preload("res://scripts/life/style_book.gd")
const Sip := preload("res://scripts/game/player/sip.gd")


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/sip-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _plan, "SIP_CHECK", "sip")


func _campaign() -> void:
	await _ticks()
	var player := game.player
	var avatar := player._avatar
	if not _check(game.outing.store.complete_job("sip_test", 20) == OK, "Fund the isolated coffee purchase"):
		return
	if not await _visit("manta_diner"):
		return
	var coffee := _choose("coffee")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_check(not avatar.drink and not player.sprint_bonus_left, "Back starts neither a drink nor a bonus")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	var paper := avatar.drink
	if not _check(paper and not paper.reusable and game.outing.store.balance() == 17, "Issue one takeaway cup"):
		return
	await _ticks(14)
	_check(player.first_person and not paper.visible, "No cup covers the first-person view")
	player.toggle_view()
	await _ticks(9)
	_check(paper.is_visible_in_tree() and paper.mesh.get_aabb().size.y > .12, "Uncover the real Boardwalk cup")
	await _angle("01-manta", Vector3(1.40, 1.48, -1.08))
	_tap(KEY_I)
	var age := paper.age
	await _ticks(8)
	_check(paused and paper.age == age, "A menu freezes the sip")
	_tap(KEY_ESCAPE)
	_tap(KEY_C)
	await _ticks(28)
	_check(paper == avatar.drink and paper.visible and _at_lips(paper), "Meet the rim after a change of clothes")
	await _angle("02-espresso", Vector3(.94, 1.52, -.69))
	await _ticks(66)
	_check(not avatar.drink and not is_instance_valid(paper) and player.sprint_bonus_left > 41.,
			"Return to the normal stance while the paid bonus continues")
	_check(not commerce.perform(_target("manta_diner"), coffee, 0).ok and not avatar.drink,
			"An expired receipt cannot replay the drink")
	if not await _take_order() or not await _visit("manta_diner"):
		return
	_choose("shake")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	await _ticks(6)
	_check(not avatar.drink and avatar.hands.box and avatar.hands.carrying and player.sprint_bonus_left > 54.,
			"Busy hands keep the delivery and the purchase still works")


func _plan() -> void:
	var plan := Session.Document.new()
	plan.new_starter()
	plan.add_object("mesa_suntrail", Vector3(-38, .012, -5.93), 90.)
	plan.add_object(Session.Document.Catalog.PAVING_ID, Vector3(142, .14, 18.45))
	plan.add_object("lirio_atelier", Vector3(142, .14, 20))
	if not _start(plan):
		return
	await _ticks()
	var player := game.player
	var avatar := player._avatar
	if not await _tea(false):
		game.free()
		return
	await _ticks(115)
	if not await _visit("lirio_atelier"):
		game.free()
		return
	_choose("mug")
	_tap(KEY_ENTER)
	_check(commerce.has_mug() and not avatar.drink, "Taking the empty mug does not start drinking")
	if not await _tea(true):
		game.free()
		return
	await _ticks(52)
	var mug := avatar.drink
	_check(mug and mug.visible and _at_lips(mug), "The ceramic rim reaches the mouth inside Mesa")
	await _angle("03-kitchen", Vector3(-1.32, 1.45, -.34))
	await _angle("04-tea", Vector3(1.08, 1.48, -.35))
	await _ticks(66)
	_check(not avatar.drink and not is_instance_valid(mug) and player.sprint_bonus_left > 26.,
			"Keep Lirio's longer benefit after the gesture")
	if await _visit("manta_diner"):
		_choose("coffee")
		_tap(KEY_ENTER)
		if menu.visible:
			_tap(KEY_ENTER)
		player.toggle_view()
		avatar.apply_style(Styles.fresh(Styles.Look.COURIER))
		await _ticks(27)
		_check(avatar.drink and avatar.drink.reusable and avatar.drink.visible, "Reuse Lirio outside the coach")
		await _angle("05-lirio", Vector3(-1.18, 1.48, -.96))
		await _ticks(25)
		_check(avatar.drink and _at_lips(avatar.drink), "The courier uses the free left hand")
		await _angle("06-left-hand", Vector3(-.84, 1.49, -.62))
		player.receive_traffic_impulse(Vector3.RIGHT * .75)
		await _ticks(2)
		_check(not avatar.drink and player.sprint_bonus_left > 42., "An impact releases the hand, preserving the bonus")
	game.free()


func _tea(personal: bool) -> bool:
	var car := game.district.find_car("mesa_suntrail")
	if not _check(is_instance_valid(car), "Park Suntrail on the test plan"):
		return false
	var player := game.player
	if not player.first_person:
		player.toggle_view()
	player.spawn_at(car.to_global(Vector3(0, .74, .96)), car.to_global(Vector3(.82, 1.87, .96)))
	await _ticks()
	if not _check(game.interactions.current.get("feature") == "kettle", "Find the Mesa kettle"):
		return false
	_tap(KEY_E)
	# Look along the aisle when the third-person camera comes back.
	var axis := car.global_basis.z
	player.camera.heading = atan2(-axis.x, -axis.z)
	player.camera._pitch = -.08
	player.toggle_view()
	var cup := player._avatar.drink
	return _check(cup and cup.reusable == personal, "Brew tea in the cup currently owned")


func _at_lips(cup: Sip) -> bool:
	var avatar := game.player._avatar
	var poses := avatar._rig._poses
	var q := poses.get_pixel(4, 0)
	var t := poses.get_pixel(5, 0)
	var mouth := Vector3(t.r, t.g, t.b) + Quaternion(q.r, q.g, q.b, q.a) * Vector3(0, 1.513, -.129)
	var side := -1. if avatar.style().look == Styles.Look.COURIER else 1.
	var rim := Vector3(.046 * side, .054, 0) if cup.reusable else Vector3(0, .073, .038)
	return cup.to_global(rim).distance_to(avatar.to_global(mouth)) < .007


func _angle(id: String, eye: Vector3) -> void:
	if capture.is_empty():
		return
	var frame := game.player._avatar.global_transform.orthonormalized()
	var camera := game.player.camera
	var original := camera.global_transform
	var fov := camera.fov
	paused = true
	game.ui.hide()
	camera.fov = 34.
	camera.global_position = frame * eye
	camera.look_at(frame * Vector3(0, 1.43, -.10))
	await _shot(id)
	camera.global_transform = original
	camera.fov = fov
	game.ui.show()
	paused = false
