extends "res://tools/game/interactions/taxi/check_driver.gd"

## -- --capture [--evening] uses the regular V camera, with additional
## pans toward the passenger, right of centre and a moving departure.
var arms: Driver.Arms


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/hands-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "DRIVER_HANDS_CHECK", "driver-hands")


func _take(model: String, cut: Dictionary) -> bool:
	var player := game.player
	if not player.first_person:
		player.toggle_view()
	player._avatar.apply_style(cut)
	car = game.district.find_car(model)
	if not _check(is_instance_valid(car) and player.board(car), "Driver enters " + model):
		return false
	d = player._driver
	if not _check(is_instance_valid(d), "Driver supported in " + model):
		return false
	await _ticks(82 if car.has_door() else 24)
	arms = d._arms
	return _check(_arms_only(), "Real pose without head or torso")


func _campaign() -> void:
	await _ticks(24)
	var player := game.player
	if not await _take("sunline_taxi", Styles.fresh(Cast.Look.BAY)):
		return
	var initial := car.global_transform
	await _shot("01-default")
	player.camera.turn(Vector2(0,139), true, true)
	await _ticks(4)
	await _shot("02-down")
	_down(KEY_D, true)
	await _ticks(40)
	_check(_arms_only() and car.steering > .50, "Right lock")
	await _shot("03-right")
	_down(KEY_D, false)
	_down(KEY_A, true)
	await _ticks(54)
	_check(_arms_only() and car.steering < -.50, "Left lock")
	await _shot("04-left")
	_down(KEY_A, false)
	await _ticks(40)
	player.camera.turn(Vector2(325.,-42.), true, true)
	await _ticks(5)
	await _shot("04-quarter")
	player.camera.turn(Vector2(126.,31.), true, true)
	await _ticks(4)
	await _shot("04-further")
	player.camera.turn(Vector2(279.,-31.), true, true)
	await _ticks(5)
	_check(not arms.is_visible_in_tree() and not d._body.visible and not d._hair.visible, "Clear passenger view")
	await _shot("05-shoulder")
	var batch := arms.multimesh
	for i in 4:
		_tap(KEY_V)
		await _ticks(3)
		_check(not arms.visible and d._body.is_visible_in_tree() and d._hair.is_visible_in_tree(), "Full exterior")
		if not i:
			await _angle("06-back-outside", Vector3(-1.86,1.46,-1.16), Vector3(-.4,1.36,-.535), 30.)
		_tap(KEY_V)
		await _ticks(3)
		_check(d._arms == arms and arms.multimesh == batch and _arms_only(), "V reuses the same sleeves")
	player._avatar.apply_style(Styles.resident(0))
	await _ticks(4)
	player.camera.turn(Vector2(0,124), true, true)
	await _ticks(2)
	_check(not is_instance_valid(arms) and _arms_only() and d._person.look == player._avatar.style().look,
			"A saved style replaces the previous sleeves")
	await _shot("07-ines")
	_down(KEY_W, true)
	await _ticks(37)
	_check(car.speed_kmh() > 2. and _arms_only(), "Wheel and both hands stay in sync during acceleration")
	await _shot("07-moving")
	_down(KEY_W, false)
	_down(KEY_SPACE, true)
	await _ticks(65)
	_down(KEY_SPACE, false)
	car.reset_at(initial)
	await _ticks(12)
	arms = d._arms
	_check(player.try_exit(), "F after a stop")
	await _ticks(5)
	_check(not is_instance_valid(arms) and not is_instance_valid(d) and player._avatar.visible,
			"Release both driver views on exit")
	if not await _take("mesa_suntrail", Styles.fresh(Cast.Look.GARAGE)):
		return
	await _shot("08-coach")
	player.camera.turn(Vector2(0,145), true, true)
	_down(KEY_A, true)
	await _ticks(43)
	_check(absf(car.steering) > .5 and _arms_only(), "Coach lock")
	await _shot("09-coach-left")
	_down(KEY_A, false)
	await _ticks(36)
	_check(d._cabin != null and _arms_only(), "Private wheel in the coach")
	if not await _take("juniper", Styles.fresh(Cast.Look.RUNNER)):
		return
	await _shot("10-juniper")
	player.camera.turn(Vector2(-325.,168.), true, true)
	await _ticks(4)
	await _shot("11-quarter")
	for cut: int in Styles.ORDER:
		player._avatar.apply_style(Styles.fresh(cut))
		await _ticks(2)
		_check(_arms_only() and _sleeves(cut), "Only complete sleeves and opposed thumbs in look %d" % cut)


func _sleeves(cut: int) -> bool:
	var data := d._arms.multimesh.mesh.surface_get_arrays(0)
	var weights: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var marked := 0
	for weight in weights:
		var bone := floori(weight.x * 16.)
		if bone >= 3 and bone <= 6 and fposmod(weight.y * 16., 1.) > .5:
			marked += 1
	# Street cuts, residents and the three original outfits have
	# different numbers of rings in the thumb meshes.
	if marked != (70 if cut < 3 else 56 if cut <= 5 else 112):
		return false
	for i in indices:
		var first := floori(weights[i].x*16.)
		var second := floori(weights[i].y*16.)
		if first < 3 or first > 6 or second < 3 or second > 6:
			return false
	return indices.size() > 750
