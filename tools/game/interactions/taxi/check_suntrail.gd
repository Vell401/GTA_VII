extends "res://tools/game/interactions/taxi/check_driver.gd"

## The Suntrail wheel lives in the furnished Interior mesh. Drive the real
## coach from its aisle and its outside landing, including the cockpit.
const Mesa := preload("res://scripts/game/interactions/mesa/provider.gd")


func _initialize() -> void:
	folder = "res://.godot/interactions-26/pose-lab/coach-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_run.call_deferred(_campaign, _cleanup, "SUNTRAIL_DRIVER_CHECK", "suntrail-driver")


func _campaign() -> void:
	await _ticks()
	car = game.district.find_car("mesa_suntrail")
	if not _check(is_instance_valid(car), "Stock parked Suntrail"):
		return
	var room := car.find_child("Interior", true, false) as MeshInstance3D
	_wheel_faces(room)
	var original := room.get_active_material(0) as ShaderMaterial
	var previous_override := room.get_surface_override_material(0)
	var glass := car._rig._body.get_active_material(car._rig._glass)
	var lamp := car.find_child("CabinLight0", true, false) as OmniLight3D
	var player := game.player
	if not player.first_person:
		player.toggle_view()
	player.spawn_at(car.to_global(Vector3(0, .74, -1.79)), car.to_global(Vector3(0, 2.64, -.99)))
	await _ticks()
	if not _check(Mesa.inside(player, car) and game.interactions.current.get("feature") == "light",
			"Walk to the cabin switch without instantiating a driver"):
		return
	var light := lamp.visible
	_tap(KEY_E)
	_check(lamp.visible != light and not player._driver and original == room.get_active_material(0),
			"The walking hero can still operate the fixture")
	if not lamp.visible:
		_tap(KEY_E)
	var seat := car.interior_access_points()[1]
	player.spawn_at(car.to_global(seat + Vector3.UP * .03), car.to_global(Vector3(-.76, 1.53, -3.16)))
	await _ticks()
	_tap(KEY_F)
	await _ticks(76)
	if not _check(player.vehicle == car and player.first_person and player._driver != null, "F in the aisle"):
		return
	d = player._driver
	var driving := room.get_active_material(0) as ShaderMaterial
	_check(driving != original and driving.shader == original.shader and d._cabin == driving
			and lamp.visible and _arms_only(), "Private trim retains the original finish and working light")
	_down(KEY_D, true)
	await _ticks(42)
	_check(car.steering > .52 and _match_wheel(driving) and d._clock == 0. and _arms_only(),
			"Turn right in V without posing a body")
	player.camera.turn(Vector2(0, 93), true, true)
	await _ticks(3)
	await _shot("01-cockpit")
	_tap(KEY_V)
	await _ticks(3)
	_check(d.visible and _match_wheel(driving) and _contact() and car._rig._body.get_active_material(car._rig._glass) == glass,
			"The same wheel angle, hands and original reflective glass")
	await _angle("02-driver", Vector3(-.045,1.863,-2.8), Vector3(-.74,1.673,-3.014), 57.)
	await _angle("03-window", Vector3(-2.56,1.94,-3.52), Vector3(-.74,1.803,-2.986), 33.)
	_down(KEY_D, false)
	_down(KEY_A, true)
	await _ticks(54)
	_check(car.steering < -.52 and _match_wheel(driving) and _contact(), "Opposite lock in exterior view")
	await _angle("04-driver", Vector3(-.04,1.894,-3.205), Vector3(-.745,1.715,-2.997), 56.)
	_down(KEY_A, false)
	await _ticks(48)
	_check(absf(car.steering) < .001 and _match_wheel(driving) and _contact(), "Return the wheel to centre")
	_tap(KEY_F)
	await _ticks(76)
	_check(not player.vehicle and not is_instance_valid(d) and player._avatar.visible
			and room.get_active_material(0) == original and room.get_surface_override_material(0) == previous_override,
			"Exit restores the parked finish with no driver left behind")
	_tap(KEY_F)
	await _ticks(76)
	if not _check(player.vehicle == car and player._driver != null, "F beside the door"):
		return
	d = player._driver
	_check(d._cabin != driving and lamp.visible, "Fresh material on re-entry, light unchanged")
	_tap(KEY_V)
	await _ticks(3)
	_check(_arms_only() and _match_wheel(d._cabin), "Closing the session from the cockpit")


func _match_wheel(material: ShaderMaterial) -> bool:
	var turn: float = car._rig._moving.get_shader_parameter("turn")
	var angle: Vector2 = material.get_shader_parameter("wheel_turn")
	return angle.is_equal_approx(Vector2.from_angle(turn)) and is_equal_approx(turn, -1.65 * car.steering)


func _wheel_faces(room: MeshInstance3D) -> void:
	# The shaft shares a trim slot with the rim. A mixed triangle would
	# stretch from the static dashboard to the moving steering wheel.
	var data := room.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var turns := PackedByteArray()
	turns.resize(positions.size())
	var axis := Vector3(0, .30, .9539392)
	for i in positions.size():
		var slot := floori(uv[i].x * 32.)
		if slot != 3 and slot != 10:
			continue
		var p := positions[i] - car._rig.hub
		var depth := p.dot(axis)
		var radius := p.slide(axis).length()
		var pad := (p - Vector3(0, -.001416, .008832)) / Vector3(.061, .044, .026)
		var spoke := slot == 3 and absf(depth) < .001
		var rim := slot == 10 and radius > .181 and absf(depth) < .016
		var centre := slot == 10 and absf(pad.length_squared() - 1.) < .012
		turns[i] = int(radius < .219 and (spoke or rim or centre))
	var moving := 0
	var mixed := 0
	for i in range(0, indices.size(), 3):
		var count := turns[indices[i]] + turns[indices[i+1]] + turns[indices[i+2]]
		if count == 3:
			moving += 1
		elif count != 0:
			mixed += 1
	_check(mixed == 0 and moving == 414, "Only the 288 rim, 6 spoke and 120 pad triangles turn")
