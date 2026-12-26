extends "res://tools/game/interactions/commerce/cargo_case.gd"

## -- --capture for a front, side and detail view at the actual florist.
## Add --portraits to stop after the street sequence, or --drive to run
## the full Mesa trip and reload once more on the final walking leg.
const Styles := preload("res://scripts/life/style_book.gd")
const AvatarLook := Styles.Look
var issuer := {}
var ticket := ""


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/carry-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "CARRY_CHECK", "carry")


func _cleanup() -> void:
	_check(not paused, "Finish with free controls")


func _campaign() -> void:
	await _ticks()
	issuer = _marker()
	if not await _take_order():
		return
	ticket = _order().id
	await _ticks(2)
	var player := game.player
	var hands := player._avatar.hands
	if not _check(player.first_person and hands.box and not hands.box.visible, "Clear first-person view"):
		return
	_tap(KEY_I)
	_check(menu._subtitle.text.contains("Коробка №1 у вас"), "Backpack identifies the carried order")
	_tap(KEY_ESCAPE)
	player.toggle_view()
	await _street()
	if "--portraits" in OS.get_cmdline_user_args():
		return
	if not _held():
		return
	commerce._equipment.look()
	await _ticks(3)
	_check(player.first_person and not hands.box.visible, "Binoculars do not magnify the parcel")
	_tap(KEY_V)
	await _ticks(4)
	_check(not player.first_person and hands.box.visible, "Restore after binoculars")
	await _rest("Скамья")
	await _rest("Питьевой фонтанчик")
	player.receive_traffic_impulse(Vector3.RIGHT * 4.5)
	await _ticks(7)
	_check(player._reaction.locked and not hands.box.visible, "Give the fall full control of the arms")
	await _ticks(135)
	_check(not player._reaction.active and hands.carrying, "Return the same order after recovery")
	var car := game.district.find_car("pacifica_wagon") as Car
	_check(player.board(car) and not hands.box.is_visible_in_tree() and _order().step == 1,
			"Simply boarding is not loading")
	game.return_home()
	await _ticks()
	if not _held() or not await _restart(1) or not _held():
		return
	car = game.district.find_car("harbor_van") as Car
	if not await _load_box(car, -1):
		return
	await _ticks()
	var load_box := commerce._work._van._box
	_check(not game.player._avatar.hands.box and load_box and load_box.get_meta(&"delivery_order") == ticket
			and load_box.get_parent() == car._rig._sprung, "Only the vehicle now holds the numbered box")
	car.reset_at(Transform3D(car.global_basis, car.global_position + Vector3.RIGHT * 4.))
	await _ticks()
	_check(not commerce._work._van.attached() and not game.player._avatar.hands.box and _order().step == 2,
			"A lost box never appears in the hands")
	if not await _restart(2) or not _check(not game.player._avatar.hands.box, "Reload keeps the box lost"):
		return
	var source := _shop_at(issuer)
	if not await _visit(source.model, source):
		return
	_choose("work.reissue")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_check(not game.player._avatar.hands.box, "No replacement until confirmation")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	game.player.toggle_view()
	await _ticks()
	if not _held():
		return
	if "--drive" in OS.get_cmdline_user_args():
		car = game.district.find_car("mesa_suntrail") as Car
		_position_empty_car(car)
		await _ticks()
		if not await _load_box(car, -1) or not await _enter(car) or not await _drive(car) or not await _unload(car):
			return
		game.player.toggle_view()
		await _ticks()
		if not _held() or not await _restart(3) or not _held():
			return
	_tap(KEY_I)
	_choose("work.cancel")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	await _ticks()
	_check(not game.player._avatar.hands.box and _order().is_empty(), "Cancellation frees both hands")
	if await _restart(0):
		_check(not game.player._avatar.hands.box, "No box after restarting a cancelled order")


func _held() -> bool:
	var box := game.player._avatar.hands.box
	if not _check(box and box.is_visible_in_tree() and box.get_meta(&"delivery_order") == ticket,
			"Carry the correct numbered order"):
		return false
	var labels := box.find_children("*", "Label3D", true, false)
	return _check(labels.size() == 2 and labels[0].text == "BAYGLASS\n№ 1"
			and box.find_children("*", "MeshInstance3D", true, false).size() == 4
			and box.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"Original Solstice carton, three bouquets and matching labels without collisions")


func _restart(step: int) -> bool:
	game.free()
	await process_frame
	if not _start(null):
		return false
	await _ticks()
	return _check(_order().get("step", 0) == step, "Resume dispatch step %d" % step)


func _rest(kind: String) -> void:
	var player := game.player
	var box := player._avatar.hands.box
	var place: Dictionary = game.interactions.targets(kind)[0]
	player.spawn_at(place.approach + place.front * .50 + Vector3.UP * .025, place.point)
	await _ticks()
	_tap(KEY_E)
	await _ticks(100 if kind == "Скамья" else 70)
	_check(player.street_action and player.street_action.weight >= .95 and not box.visible,
			"Give both arms to " + kind)
	_tap(KEY_E)
	await _ticks(42)
	_check(not player.street_action and box == player._avatar.hands.box and player._avatar.hands.carrying,
			"Resume the same load after " + kind)


func _street() -> void:
	var player := game.player
	var avatar := player._avatar
	var shop := _shop_at(issuer)
	var at: Vector3 = shop.approach + shop.front * .72 + Vector3.UP * .03
	player.spawn_at(at, at + Vector3.UP * 1.65 + shop.front * 4.)
	await _ticks(37)
	if not _held():
		return
	await _angle("01-bayglass", Vector3(-1.28, 1.44, -2.54), .99, 40.)
	await _angle("02-handle", Vector3(1.34, 1.38, -.93), 1.17, 33.)
	_down(KEY_W, true)
	await _ticks(24)
	_check(avatar._speed > 1.8 and avatar.hands.box.visible, "Walk with the parcel")
	await _angle("03-walk", Vector3(2.40, 1.28, -1.60), .88, 42.)
	player.camera.heading += PI / 2.
	_down(KEY_SHIFT, true)
	await _ticks(30)
	_check(avatar._speed > 5.5 and avatar.hands.box.visible, "Turn and run with the parcel")
	await _angle("04-run", Vector3(2.06, 1.12, -1.88), .89, 42.)
	_down(KEY_SHIFT, false)
	_down(KEY_W, false)
	await _ticks(30)
	_tap(KEY_C)
	await _ticks(4)
	_check(player.get_outfit() == 1 and avatar.hands.box.visible, "Quick outfit keeps the box")
	await _angle("05-shore", Vector3(1.36, 1.36, -2.16), 1.17, 33.)
	var style := Styles.fresh(AvatarLook.MARKET)
	style.build = Styles.WIDTH.size() - 1
	avatar.apply_style(style)
	await _ticks(4)
	_check(avatar.hands._basket.get_shader_parameter(&"stow_basket") and avatar.hands.box.visible,
			"An integrated basket yields to the parcel on this wearer")
	await _angle("06-market", Vector3(-1.46, 1.38, -1.45), 1.23, 35.)
	avatar.apply_style(Styles.fresh(AvatarLook.PHOTOGRAPHER))
	await _ticks(4)
	await _angle("07-camera", Vector3(1.68, 1.42, -.74), 1.16, 40.)
	avatar.apply_style(Styles.DEFAULT)
	await _ticks(4)


func _angle(id: String, eye: Vector3, height: float, lens: float) -> void:
	if capture.is_empty():
		return
	# Freeze an actual play tick. Preserve the walking camera and inputs.
	var frame := game.player._avatar.global_transform.orthonormalized()
	var camera := game.player.camera
	var original := camera.global_transform
	var fov := camera.fov
	paused = true
	game.ui.hide()
	camera.fov = lens
	camera.global_position = frame * eye
	camera.look_at(frame * Vector3(0, height, -.18))
	await _shot(id)
	camera.global_transform = original
	camera.fov = fov
	game.ui.show()
	paused = false
