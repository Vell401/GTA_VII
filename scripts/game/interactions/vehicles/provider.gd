extends RefCounted

## Only locally playable cars have a physics hull on layer two. Probe the
## player's immediate surroundings, never enumerate the entire fleet.
const Car := preload("res://scripts/game/cars/car.gd")
const Horn := preload("res://scripts/game/interactions/vehicles/horn.gd")
const Lamps := preload("res://scripts/game/interactions/vehicles/lamps.gd")
const TAXI_MODEL := preload("res://scripts/game/campaign/shifts.gd").TAXI_MODEL
const REACH := 2.10
var _host: Node
var _near := PhysicsShapeQueryParameters3D.new()
var _driver: Car
var _parked: Car
var _tip := 0.0
var _cooldown := 0.0
var _lamps: Lamps


func setup(session, _hub) -> void:
	_host = session
	_lamps = Lamps.new(session)
	var box := BoxShape3D.new()
	# Include the Suntrail's landing and its deployed steps.
	box.size = Vector3(7.5, 1.82, 7.5)
	_near.shape = box
	_near.collision_mask = 2
	Horn.clip()


func advance(delta: float) -> void:
	_tip = maxf(0, _tip - delta)
	_cooldown = maxf(0, _cooldown - delta)
	var driving := _host.player.vehicle as Car
	if _driver != driving:
		_parked = _driver if _valid(_driver) else null
		_driver = driving
		_tip = 3.2 if driving else 0.0
	_lamps.advance(delta, driving)


func _valid(car) -> bool:
	return is_instance_valid(car) and car.is_inside_tree() and not car.is_queued_for_deletion() and \
			car.get_world_3d() == _host.player.get_world_3d()


func driver_target(car: Car) -> Dictionary:
	var target := _target(car, car.global_position, true, car.can_toggle_door())
	target.screen_pin = true
	target.brief = _tip > 0
	if car.get_meta(&"model_id") == TAXI_MODEL:
		var service: RefCounted = _host.interactions.inventory_provider()
		if service and service.has_method(&"taxi_prompt"):
			service.taxi_prompt(target)
	return target


func nearby(feet: Vector3) -> Array:
	var options := []
	var seen := {}
	_near.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * .91)
	var space: PhysicsDirectSpaceState3D = _host.player.get_world_3d().direct_space_state
	for hit in space.intersect_shape(_near, 24):
		var car := hit.collider as Car
		if not car or seen.has(car) or not _valid(car):
			continue
		seen[car] = true
		if car._occupied or car.speed_kmh() > .5 or not car.can_exit():
			continue
		var local := car.to_local(feet)
		var size: Vector3 = _record(car).bounds.size
		var half := size * .5
		if absf(local.y) > .47 or (absf(local.x) < half.x and absf(local.z) < half.z):
			continue
		var panel := local.clamp(-half, half)
		panel.y = minf(1.11, size.y * .67)
		var door: bool = car.has_door() and _host.player._can_operate(car, 0) and \
				local.distance_to(car.access_points()[0]) <= 1.8
		if door:
			# The landing can be over two metres from the parked hull. Follow
			# the opening instead of the panel nearest the player's feet.
			var entry: Vector3 = car.access_points()[0]
			panel = Vector3(half.x + .08 + .70 * car._rig.door.amount, 1.22, entry.z)
		var target := _target(car, car.to_global(panel), false, door)
		if door:
			target.reach = 3.6
			target.preferred = true
		options.append(target)
	return options


func _record(car: Car) -> Dictionary:
	return _host.fleet.entries[car.get_meta(&"model_id")]


func _cargo() -> RefCounted:
	var source: RefCounted = _host.interactions.inventory_provider()
	if source and source.has_method(&"cargo_action") and source.has_method(&"cargo_perform"):
		return source
	return null


func _target(car: Car, point: Vector3, driving: bool, door: bool) -> Dictionary:
	var target := {"id": ("cab." if driving else "car.") + str(car.get_instance_id()),
			"kind": "За рулём" if driving else "На стоянке", "title": _record(car).title,
			"point": point, "owner": car, "reach": REACH, "driving": driving, "hint": "Осмотреть машину"}
	if door:
		target.hint = "Закрыть дверь" if car._rig.door.target > 0 else "Открыть дверь"
		target.quick = "door"
	elif driving:
		target.hint = "Посигналить"
		target.quick = "horn"
	else:
		var cargo := _cargo()
		if cargo and cargo.has_method(&"cargo_hint") and cargo.has_method(&"cargo_quick"):
			var hint: String = cargo.cargo_hint(car)
			if not hint.is_empty():
				target.hint = hint
				target.quick = cargo.cargo_quick(car)
	return target


func subtitle(target: Dictionary) -> String:
	var car: Car = target.owner
	var engine := "Электромобиль" if car.handling.electric else "Двигатель внутреннего сгорания"
	return "%s   ·   %s" % [_record(car).kind, engine]


func actions(target: Dictionary) -> Array:
	var car: Car = target.owner
	var rows := []
	if target.get("quick") == "door":
		rows.append({"id": "door", "label": target.hint})
	var cargo := _cargo() if not target.driving else null
	if cargo:
		var pickup: Dictionary = cargo.cargo_action(target)
		if not pickup.is_empty():
			rows.append(pickup)
	# A short press on the horn also queries actions. Survey the city
	# only for a held-E menu or resolve the current passenger's shortcut.
	elif target.driving and car.get_meta(&"model_id") == TAXI_MODEL and \
			(_host.get_tree().paused or target.get("quick", "").begins_with("taxi.")):
		var service: RefCounted = _host.interactions.inventory_provider()
		if service and service.has_method(&"taxi_action"):
			var ride: Dictionary = service.taxi_action(car)
			if not ride.is_empty():
				rows.append(ride)
	rows.append_array(_lamps.actions(car))
	if target.driving:
		rows.append({"id": "horn", "label": "Посигналить", "detail": "Короткий сигнал"})
	var remember := {"id": "remember", "label": "Запомнить парковку",
			"detail": "Найти машину через I после выхода"}
	if car.speed_kmh() > .5 or not car.can_exit():
		remember.disabled = "Сначала остановитесь"
	rows.append(remember)
	rows.append({"id": "specs", "label": "Характеристики", "detail": "Размеры, масса и привод"})
	return rows


func inventory_actions() -> Array:
	if not _valid(_parked) or _parked._occupied:
		return []
	var at := _parked.global_position
	var gap: float = _host.player.global_position.distance_to(at)
	var action := {"id": "vehicle.find", "label": "Найти машину", "car": _parked,
			"detail": "%s   ·   %d м по прямой" % [_record(_parked).title, roundi(gap)]}
	if _host.ui.minimap.navigation.replaces_pin(at):
		action.confirm = "Заменить вашу метку на карте?"
	return [action]


func _locate(action: Dictionary) -> Dictionary:
	if not _valid(_parked) or action.car != _parked or _parked._occupied:
		return {"ok": false, "message": "Машины уже нет на стоянке."}
	var at := _parked.global_position
	var map = _host.ui.minimap
	map.set_place(at, _record(_parked).title)
	if _host.player.global_position.distance_squared_to(at) <= 42.0 * 42.0:
		_lamps.operate(_parked, {"id": "locate"})
	var text := "Машина отмечена на карте. Нажмите M, чтобы увидеть путь."
	if map.navigation.mission:
		text = "Машина отмечена. Путь появится после текущего дела."
	elif map.navigation.on_shift:
		text = "Машина отмечена. Путь появится после подработки."
	return {"title": _record(_parked).title, "message": text}


func perform(target: Dictionary, action: Dictionary, _amount: int) -> Dictionary:
	if action.id == "vehicle.find":
		return _locate(action)
	if not _valid(target.get("owner")) or target.driving != (_host.player.vehicle == target.owner):
		return {"ok": false, "message": "Машина недоступна."}
	var car: Car = target.owner
	if action.id.begins_with("taxi."):
		var service: RefCounted = _host.interactions.inventory_provider()
		if target.driving and service and service.has_method(&"taxi_perform"):
			return service.taxi_perform(car, action)
		return {"ok": false, "message": "Смена доступна за рулём Sunline."}
	if action.id.begins_with("cargo."):
		var cargo := _cargo() if not target.driving else null
		if cargo and not car._occupied and car.speed_kmh() <= .5 and car.can_exit():
			return cargo.cargo_perform(target, action)
		return {"ok": false, "message": "Погрузка доступна у припаркованной машины."}
	match action.id:
		"lights", "lights_auto", "hazards":
			return _lamps.operate(car, action)
		"door":
			if car.can_toggle_door() and (target.driving or _host.player.door_in_reach()):
				car.toggle_door()
				return {"silent": true}
		"horn":
			if target.driving:
				if _cooldown <= 0.0:
					_cooldown = .48
					Horn.play(car, _record(car).bounds.size, _host.district.motion)
				return {"silent": true}
		"remember":
			if car.speed_kmh() <= .5 and car.can_exit():
				_parked = car
				return {"message": "Парковку запомнили. Пешком откройте рюкзак клавишей I и выберите «Найти машину»."}
		"specs":
			var size: Vector3 = _record(car).bounds.size
			var drive := "Полный привод"
			if car.handling.front_drive == 1:
				drive = "Передний привод"
			elif car.handling.front_drive == 0:
				drive = "Задний привод"
			var specs := "%s   ·   %d кг\nДлина %.2f м, ширина %.2f м, высота %.2f м"
			return {"message": (specs % [drive, roundi(car.mass), size.z, size.x, size.y]).replace(".", ",")}
	return {"ok": false, "message": "Действие недоступно."}
