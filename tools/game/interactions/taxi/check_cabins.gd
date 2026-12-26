extends "res://tools/game/interactions/taxi/check_driver.gd"

## Use -- --capture for glass and hand checks. The garage factory creates
## the actual vehicle in the district, including its stock trim and glass.
## Add --compare for the short cabins with a neighbour on the sidewalk.
const Passenger := preload("res://scripts/game/interactions/taxi/passenger.gd")
const Landing := preload("res://scripts/game/interactions/taxi/landing.gd")


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/cabins-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "DRIVER_CABINS_CHECK", "driver-cabins")


func _campaign() -> void:
	await _ticks()
	var parked := game.district.find_car("sunline_taxi") as Car
	var player := game.player
	var spawn := parked.global_transform.translated_local(Vector3.LEFT * 2.8)
	var compare := "--compare" in OS.get_cmdline_user_args()
	var street := Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(51.64,.015,5.93))
	var sidewalk := Landing.new(game).sample(street.translated_local(Vector3.BACK*2.).rotated_local(Vector3.UP,PI))
	var feet := player.global_position
	if player.first_person:
		player.toggle_view()
	var n := 0
	for model: String in Driver.CABINS:
		if model == "sunline_taxi":
			continue
		var short_cabin: bool = Driver.CABINS[model].z == 0. and model != "mesa_suntrail"
		var pose := street if short_cabin else spawn
		car = game.fleet.create(model, game.district.global_transform.affine_inverse() * pose)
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
		_check(_arms_only() and player.first_person, "First-person view in " + model)
		player.toggle_view()
		_check(d._body.visible and d._hair.visible and not d._arms.visible and not player.first_person,
				"Exterior view in " + model)
		if short_cabin:
			await _compact(model, sidewalk, compare)
		if not capture.is_empty() and not compare:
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


func _compact(model: String, sidewalk: Vector3, compare: bool) -> void:
	game.player._avatar.apply_style(Styles.fresh(Cast.Look.RUNNER))
	d.advance(0., false)
	var clearance := _headroom()
	_check(clearance > .005 and _contact(), "Clear the headliner with a tied ponytail in " + model)
	print("DRIVER_HEADROOM ", model, " ", snappedf(clearance, .001))
	if not _check(sidewalk.is_finite(), "Raised sidewalk beside the car") or capture.is_empty() or not compare:
		return
	var other := Passenger.new()
	other.wait_at(game.district, sidewalk, car.global_position - sidewalk, "fare_2")
	other.advance(.07)
	var center := car._rig.hub + Vector3(0, .30, .218)
	await _angle(model + "-street", Vector3(-5.4,1.42,-3.15), Vector3(-.72,1.04,-.07), 25.)
	other.clear()
	car._rig.instruments(-.39, false, false)
	d.advance(.016, false)
	await _angle(model + "-inside", center + Vector3(.66,.035,.01), center + Vector3(0,-.076,-.086), 56.)


func _headroom() -> float:
	var poses := d._rig._poses
	var q := poses.get_pixel(4, 0)
	var t := poses.get_pixel(5, 0)
	var head := d.transform * Transform3D(Basis(Quaternion(q.r, q.g, q.b, q.a)), Vector3(t.r,t.g,t.b))
	var top := Vector3.ZERO
	for point: Vector3 in d._hair.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at := head * point
		if at.y > top.y:
			top = at
	var gap := INF
	var mesh := car._rig._body.mesh
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for j in range(0, indices.size(), 3):
			var a := points[indices[j]]
			if a.y < top.y - .25:
				continue
			var hit = Geometry3D.segment_intersects_triangle(top - Vector3.UP * .12, top + Vector3.UP * .36,
					a, points[indices[j+1]], points[indices[j+2]])
			if hit != null:
				gap = minf(gap, hit.y - top.y)
	return gap if is_finite(gap) else 0.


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
		var distance := Vector2(offset.slide(axis).length()-d._radius, offset.dot(axis)).length()
		if distance < .09:
			return false
	return true
