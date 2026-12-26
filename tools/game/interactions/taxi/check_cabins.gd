extends "res://tools/game/interactions/taxi/check_driver.gd"

## Use -- --capture for glass and hand checks. The garage factory creates
## the actual vehicle in the district, including its stock trim and glass.
func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/cabins-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "DRIVER_CABINS_CHECK", "driver-cabins")


func _campaign() -> void:
	await _ticks()
	var parked := game.district.find_car("sunline_taxi") as Car
	var player := game.player
	var spawn := parked.global_transform.translated_local(Vector3.LEFT * 2.8)
	var feet := player.global_position
	if player.first_person:
		player.toggle_view()
	var n := 0
	for model: String in Driver.CABINS:
		if model == "sunline_taxi":
			continue
		car = game.fleet.create(model, game.district.global_transform.affine_inverse() * spawn)
		game.district.add_child(car)
		if not _check(player.board(car), "Take the wheel of " + model):
			car.free()
			continue
		d = player._driver
		_check(d and d.get_parent() == car._rig._sprung and d.visible, "One sprung driver in " + model)
		for cut: int in Styles.ORDER:
			for build in Styles.WIDTH.size():
				var style := Styles.fresh(cut)
				style.build = build
				player._avatar.apply_style(style)
				var clear := true
				for lock: float in [-1., 0., 1.]:
					car._rig.instruments(lock * car.handling.steering_lock, false, false)
					d.advance(.02, false)
					clear = clear and _contact() and _knees()
				_check(clear, "Hands on the rim, knees clear in %s, look %d build %d" % [model, cut, build])
		player._avatar.apply_style(Styles.resident(n % Styles.RESIDENTS.size()))
		car._rig.instruments(0., false, false)
		d.advance(0., false)
		player.toggle_view()
		_check(not d.visible and player.first_person, "First-person view in " + model)
		player.toggle_view()
		_check(d.visible and not player.first_person, "Exterior view in " + model)
		if not capture.is_empty():
			var center := car._rig.hub + Vector3(0, .35, .233)
			await _angle("%02d-%s-outside" % [n,model], center + Vector3(-1.64,.075,-.635), center, 31.)
			car._rig.instruments(.46 if n%2 else -.46, false, false)
			d.advance(.06, false)
			await _angle("%02d-%s-inside" % [n,model], center + Vector3(.69,.103,.057),
					center + Vector3(0,-.116,-.073), 59.)
		player.spawn_at(feet, feet + Vector3.FORWARD)
		_check(not d.visible and not car._rig._moving.get_shader_parameter("avatar_driver"), "Exit " + model)
		car.free()
		n += 1
	_check(n == Driver.CABINS.size() - 1, "Every additional driver seat")


func _knees() -> bool:
	var poses := d._rig._poses
	for i in 2:
		var j := 8+3*i
		var q := poses.get_pixel(2*j, 0)
		var t := poses.get_pixel(2*j+1, 0)
		var knee := Driver.Crowd.KNEE * Vector3(2*i-1, 1, 1)
		var point := Quaternion(q.r,q.g,q.b,q.a) * knee + Vector3(t.r,t.g,t.b)
		var offset := d.transform * point - car._rig.hub
		var axis := Vector3(0,.30,.9539392)
		var distance := Vector2(offset.slide(axis).length()-Driver.RADIUS, offset.dot(axis)).length()
		if distance < .09:
			return false
	return true
