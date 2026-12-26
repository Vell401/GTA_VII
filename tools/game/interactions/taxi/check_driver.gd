extends "res://tools/game/interactions/commerce/cargo_case.gd"

## -- --capture for both full-locks, visor clearance, stowed baggage
## and the unchanged first-person view on the same Sunline.
const Driver := preload("res://scripts/game/player/driver.gd")
const Cast := Driver.Cast
const Styles := Driver.Avatar.Styles
var car: Car
var d: Driver


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/driver-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "TAXI_DRIVER_CHECK", "taxi-driver")


func _cleanup() -> void:
	_check(not paused and not is_instance_valid(d), "Session releases the last occupied seat")


func _campaign() -> void:
	await _ticks()
	car = game.district.find_car("sunline_taxi")
	if not _check(is_instance_valid(car), "Stock Sunline on the street"):
		return
	var initial := car.global_transform
	var player := game.player
	var hero := player._avatar
	if player.first_person:
		player.toggle_view()
	if not _check(player.board(car), "Enter Sunline"):
		return
	d = player._driver
	await _ticks(24)
	if not _check(d and not hero.visible and d.visible and d._person == hero._wardrobe[hero._outfit],
			"Current outfit and face behind the wheel"):
		return
	_check(d._body.multimesh == hero._rig._close_body[d._person.look].mesh
			and d._hair.multimesh == hero._rig._close_hair[d._person.haircut].mesh,
			"Reuse both live batches")
	_check(d.get_parent() == car._rig._sprung and car._rig._moving.get_shader_parameter("avatar_driver")
			and not car._rig._moving.get_shader_parameter("cockpit"), "Sprung seat without cockpit changes")
	await _angle("01-wheel", Vector3(.32,1.43,-.60), Vector3(-.395,1.22,-.58), 59.)
	await _angle("02-window", Vector3(-2.01,1.44,-1.03), Vector3(-.395,1.33,-.547), 32.)
	await _angle("03-windscreen", Vector3(-.64,1.57,-2.62), Vector3(-.40,1.365,-.48), 30.)
	_check(absf(car.steering) < .02 and _contact(), "Wheel centred and both hands in place")
	_down(KEY_D, true)
	await _ticks(38)
	_check(car.steering > .51 and _contact(), "Right lock")
	await _angle("04-right", Vector3(.125,1.47,-.235), Vector3(-.389,1.19,-.624), 55.)
	_down(KEY_D, false)
	_down(KEY_A, true)
	await _ticks(48)
	_check(car.steering < -.51 and _contact(), "Left lock")
	await _angle("05-left", Vector3(.17,1.425,-.795), Vector3(-.395,1.23,-.52), 59.)
	_down(KEY_A, false)
	await _ticks(20)
	_tap(KEY_V)
	var clock := d._clock
	await _ticks(10)
	_check(player.first_person and _arms_only() and d._clock == clock
			and car._rig._moving.get_shader_parameter("cockpit"), "V suspends the body, leaves hands on the wheel")
	await _shot("06-cockpit")
	_tap(KEY_V)
	await _ticks(3)
	_check(not player.first_person and d._body.visible and not d._arms.visible and d._clock > clock and not hero.visible
			and not car._rig._moving.get_shader_parameter("cockpit"), "V restores exterior seat")
	_down(KEY_W, true)
	await _ticks(36)
	_down(KEY_W, false)
	_down(KEY_SPACE, true)
	await _ticks(75)
	_down(KEY_SPACE, false)
	_check(initial.origin.distance_to(car.global_position) > .5 and absf(d.position.z + .488) < .001
			and _contact(), "Driver stays seated in motion")
	car.reset_at(initial)
	await _ticks(10)
	_check(player._driver == d and _contact(), "Reset keeps the same driver")
	_check(player.try_exit(), "Exit")
	await _ticks(10)
	_check(not is_instance_valid(d) and hero.visible and not hero._shadow_only
			and not car._rig._moving.get_shader_parameter("avatar_driver"), "Walking restored, car empty")
	hero.apply_style(Styles.resident(0))
	await _ticks(4)
	player.toggle_view()
	_check(player.board(car), "Enter from first person with saved style")
	d = player._driver
	_check(_arms_only(), "Entering in V leaves the cabin unobstructed")
	player.toggle_view()
	await _ticks(12)
	_check(d._person.look == hero.style().look and d._person.haircut == hero.style().haircut, "Saved profile")
	await _angle("07-ines", Vector3(-1.86,1.46,-1.16), Vector3(-.4,1.36,-.535), 30.)
	await _angle("08-ines", Vector3(.10,1.55,-.897), Vector3(-.40,1.29,-.48), 54.)
	await _outfits()
	var other := game.district.find_car("harbor_van") as Car
	_check(player.board(other), "Move to another vehicle")
	await _ticks(3)
	_check(not is_instance_valid(d) and not player._driver and not car._rig._moving.get_shader_parameter("avatar_driver"),
			"Changing cars releases the driver")
	_check(player.board(car), "Return to Sunline for shutdown")
	d = player._driver
	await _ticks(4)


func _arms_only() -> bool:
	return not d._body.visible and not d._hair.visible and d._arms and d._arms.is_visible_in_tree() and _contact() \
			and d._arms.material_override.get_shader_parameter("driver_grips") == d._grips


func _contact() -> bool:
	var poses := d._rig._poses
	var turn: float = car._rig._moving.get_shader_parameter("turn")
	for i in 2:
		var j := 4 + 2*i
		var q := poses.get_pixel(j*2, 0)
		var offset := poses.get_pixel(j*2+1, 0)
		var side := 2.*i - 1.
		var at := Quaternion(q.r, q.g, q.b, q.a) * d._pad(side) + Vector3(offset.r, offset.g, offset.b)
		var radial := Vector3.RIGHT * side * cos(d._angle) + Driver.UP * sin(d._angle)
		var rim := car._rig.hub + radial.rotated(Vector3(0, .30, .9539392), turn) * d._radius
		if (d.transform * at).distance_to(rim) > .001:
			return false
	return true


func _outfits() -> void:
	var styles := []
	for cut: int in Styles.ORDER:
		for build in Styles.WIDTH.size():
			var s := Styles.fresh(cut)
			s.build = build
			styles.append(s)
	for i in Styles.RESIDENTS.size():
		styles.append(Styles.resident(i))
	var hero := game.player._avatar
	for style: Dictionary in styles:
		hero.apply_style(style)
		d.advance(0., false)
		var valid := d._person == hero._wardrobe[hero._outfit] and hero.style() == style and _boot()
		for ratio: float in [-1., -.66, 0., .66, 1.]:
			car._rig.instruments(ratio * car.handling.steering_lock, false, false)
			d.advance(.016, false)
			valid = valid and _contact()
		var base := hero._rig._close_body[style.look].original
		_check(valid and d._cloth != base and d._cloth.get_shader_parameter("driver_wheel").w > 0.
				and not base.get_shader_parameter("driver_wheel"), "Wheel and walking materials %s" % Styles.code(style))
		if not capture.is_empty() and style.build == 1 and style.look in [Cast.Look.COURIER, Cast.Look.SKATER, Cast.Look.MARKET, Cast.Look.RUNNER] and style == Styles.fresh(style.look):
			car._rig.instruments(0., false, false)
			d.advance(0., false)
			await _angle("09-%s-back" % style.look, Vector3(-.004,1.58,.43), Vector3(-.402,1.34,-.458), 44.)
			await _angle("10-%s-front" % style.look, Vector3(.139,1.525,-.837), Vector3(-.397,1.308,-.46), 56.)
	car._rig.instruments(0., false, false)


func _boot() -> bool:
	# Check actual shoe vertices on the floor, including the longer boots.
	var poses := d._rig._poses
	var q := poses.get_pixel(18, 0)
	var t := poses.get_pixel(19, 0)
	var left := d.transform * Transform3D(Basis(Quaternion(q.r, q.g, q.b, q.a)), Vector3(t.r, t.g, t.b))
	var data := d._body.multimesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var weights: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var floor_y := INF
	for i in points.size():
		if floori(weights[i].x * 16.) != 9:
			continue
		var at := left * points[i]
		if at.x < -.480 and at.z < -1.019:
			return false
		floor_y = minf(floor_y, at.y)
	return absf(floor_y - .415) < .003


func _angle(id: String, eye: Vector3, aim: Vector3, lens: float) -> void:
	if capture.is_empty():
		return
	var frame := car._rig._sprung.global_transform.orthonormalized()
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
