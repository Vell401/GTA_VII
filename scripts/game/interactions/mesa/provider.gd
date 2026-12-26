extends RefCounted

## Only the parked Suntrail has an interior floor. Use the actual support
## under the player's feet, including after parking or changing vehicles.
const Car := preload("res://scripts/game/cars/car.gd")
const Cabin := preload("res://scripts/game/interactions/mesa/cabin.gd")
const Fridge := preload("res://scripts/game/interactions/mesa/fridge.gd")
const Vault := preload("res://scripts/game/interactions/mesa/vault.gd")
const Clock := preload("res://scripts/world/time_of_day.gd")
const Goods := preload("res://scripts/game/campaign/goods.gd")
const FLOOR := .72
const TEA_SECONDS := 20.

var _session: Node
var _hub: WeakRef
var _cabin: Cabin
var _fridge: Fridge
var _open_box: Cabin
var _vault: Vault
var _hours := false


func setup(session, hub) -> void:
	_session = session
	_hub = weakref(hub)
	_vault = Vault.new(session.outing.store if session.outing else null)
	_fridge = Fridge.new(session, hub)


static func _floor_vehicle(player: CharacterBody3D) -> Car:
	if not is_instance_valid(player) or not player.is_inside_tree() or not player.can_interact():
		return null
	var feet := player.global_position
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .12, feet - Vector3.UP * .18, 3)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	var car := hit.get("collider") as Car
	if not car or car.get_meta(&"model_id", "") != "mesa_suntrail" or car.is_queued_for_deletion() \
			or not car.freeze or car._occupied or not car.can_toggle_door():
		return null
	var local := car.to_local(feet)
	if absf(local.y - FLOOR) > .12 or absf(local.x) > .98 or local.z < -3.49 or local.z > 2.50:
		return null
	if hit.normal.dot(car.global_basis.y) < .95 or absf(car.to_local(hit.position).y - FLOOR) > .025:
		return null
	return car


static func inside(player: CharacterBody3D, vehicle: Node3D) -> bool:
	return is_instance_valid(vehicle) and vehicle == _floor_vehicle(player)


func _family_home(car: Car) -> bool:
	return not _session.outing or (car == _session.outing._base and _session.outing._near_base())


func _parcel(car: Car) -> Dictionary:
	var commerce: RefCounted = _hub.get_ref().inventory_provider()
	return commerce.cargo_inspection(car) if commerce else {}


func nearby(_feet: Vector3) -> Array:
	var targets := []
	var car := _floor_vehicle(_session.player)
	if not car:
		return targets
	var family := _family_home(car)
	if not _cabin or not is_instance_valid(_cabin.car) or _cabin.car != car:
		_cabin = Cabin.new(car)
		if family:
			_fridge.mount(car)
	for mark in _cabin.marks:
		# A second coach from the transport menu is not the family's home.
		if not family and mark.feature in ["vault", "magnets"]:
			continue
		var target := mark.duplicate()
		target.point = car.to_global(mark.local)
		if mark.feature == "magnets":
			# Keep aim and line of sight on the cards, put E below their lettering.
			target.screen_pin = true
		if mark.feature == "bed":
			# The box rests on the bunk. Keep the existing bed mark intact
			# for the first frame after unloading, replacement or cancellation.
			var parcel := _parcel(car)
			if not parcel.is_empty():
				target.id += "." + parcel.load
				target.feature = "parcel"
				target.title = parcel.title
				target.hint = "Осмотреть заказ"
				target.quick = "inspect"
				target.load = parcel.load
				target.point = parcel.point
				target.local = car.to_local(parcel.point)
		if mark.feature == "light":
			target.hint = "Выключить свет" if _cabin.lamps[mark.slot].visible else "Включить свет"
		targets.append(target)
	return targets


func _available(target: Dictionary) -> bool:
	if not _cabin or not is_instance_valid(target.owner) or _cabin.car != target.owner \
			or not inside(_session.player, target.owner):
		return false
	if target.feature in ["vault", "magnets"] and not _family_home(_cabin.car):
		return false
	if target.feature in ["bed", "parcel"] and target.get("load", "") != _parcel(_cabin.car).get("load", ""):
		return false
	var point := _cabin.car.to_global(target.local)
	var delta: Vector3 = point - _session.player.global_position
	return point.distance_squared_to(target.point) < .01 and delta.slide(Vector3.UP).length() <= target.reach \
			and _hub.get_ref().can_see(point, _cabin.car)


func opened(target: Dictionary) -> void:
	if target.feature == "vault" and _available(target):
		_open_box = _cabin
		_open_box.lid(true)


func closed(_target: Dictionary) -> void:
	_hours = false
	if _open_box:
		_open_box.lid(false)
		_open_box = null


func back(_target: Dictionary) -> bool:
	var previous := _hours
	_hours = false
	return previous


func subtitle(target: Dictionary) -> String:
	match target.feature:
		"vault": return _vault.subtitle()
		"magnets": return _fridge.subtitle()
		"parcel": return _parcel(target.owner).get("recipient", "")
		"bed": return "Сейчас %s. Выберите время подъёма." % Clock.format_time(_session.time_minutes)
		_: return "Mesa Suntrail 27"


func actions(target: Dictionary) -> Array:
	match target.feature:
		"vault": return _vault.actions()
		"magnets": return _fridge.actions()
		"parcel": return [{"id": "inspect", "label": target.hint, "detail": "Цветы для доставки"}]
		"bed": return _wake_times()
		"light":
			var all_on := _cabin.lamps.all(func(light): return light.visible)
			var list := [{"id": "switch", "label": target.hint},
					{"id": "all", "label": "Погасить оба плафона" if all_on else "Включить оба плафона"}]
			if _cabin.porch:
				var lit := _cabin.porch.visible
				list.append({"id": "porch", "label": "Выключить свет у двери" if lit else "Включить свет у двери"})
			return list
		"closet":
			var list := [{"id": "outfit", "label": "Надеть следующий комплект"}]
			if _session.outing and _session.has_method(&"open_wardrobe"):
				list.append({"id": "wardrobe", "label": "Открыть гардероб"})
			return list
		"kettle":
			var mug: bool = _hub.get_ref().inventory_provider().has_mug()
			return [{"id": "tea", "label": "Чай в кружке Lirio" if mug else "Заварить чай",
					"detail": "Бег на 10%% быстрее · %d с" % (Goods.MUG_TEA_SECONDS if mug else TEA_SECONDS)}]
	return []


func perform(target: Dictionary, action: Dictionary, amount: int) -> Dictionary:
	if not _available(target):
		return {"ok": false, "message": "Вернитесь в салон припаркованного автодома."}
	match target.feature:
		"vault": return _vault.transfer(action, amount)
		"magnets": return _fridge.choose(action)
		"parcel": return {"message": _parcel(target.owner).message, "speaker": true}
		"bed":
			if action.id == "hours":
				_hours = true
				return {"stay": true}
			return _rest(action.hour)
		"light":
			match action.id:
				"switch":
					var lamp := _cabin.lamps[target.slot]
					lamp.visible = not lamp.visible
				"all":
					var all_on := _cabin.lamps.all(func(light): return light.visible)
					for lamp in _cabin.lamps:
						lamp.visible = not all_on
				"porch": _cabin.porch.visible = not _cabin.porch.visible
			return {}
		"closet":
			if action.id == "wardrobe":
				if not _session.outing or not _session.has_method(&"open_wardrobe"):
					return {"ok": false, "message": "На плане доступна смена комплекта."}
				_session.call_deferred(&"open_wardrobe")
				return {}
			_session.player._avatar.next_outfit()
			return {"message": "Вы переоделись."}
		"kettle":
			_cabin.brew()
			var mug: bool = _hub.get_ref().inventory_provider().has_mug()
			var bonus := maxf(Goods.MUG_TEA_SECONDS if mug else TEA_SECONDS, _session.player.sprint_bonus_left)
			_session.player.sprint_bonus_left = bonus
			_session.player._avatar.sip(mug)
			var ready := "Чай в кружке Lirio." if mug else "Чай готов."
			return {"message": "%s Бег на 10%% быстрее ещё %d с." % [ready, ceili(bonus)]}
	return {"ok": false, "message": "Предмет недоступен."}


func _wake_times() -> Array:
	if _session.outing and _session.outing.state.get("stage") == "pursuit":
		return [{"id": "wait", "label": "Отдохнуть", "disabled": "Сначала уйдите от погони"}]
	var now: int = _session.time_minutes
	var items := []
	for i in range(1, 25):
		var hour := (floori(now / 60.) + i) % 24
		if not _hours and hour not in [7, 12, 18, 23]:
			continue
		var minutes := hour * 60
		var length := posmod(minutes - now, Clock.MINUTES_PER_DAY)
		if length == 0:
			continue
		var detail := "Через %d мин" % length if length < 60 else "Через %d ч %02d мин" % [floori(length / 60.), length % 60]
		items.append({"id": "wake.%d" % hour, "hour": hour,
				"label": "До " + Clock.format_time(minutes), "detail": detail})
	if not _hours:
		items.append({"id": "hours", "label": "Выбрать другой час"})
	return items


func _rest(hour: int) -> Dictionary:
	if hour < 0 or hour > 23 or (_session.outing and _session.outing.state.get("stage") == "pursuit"):
		return {"ok": false, "message": "Сейчас нельзя отдохнуть."}
	# Only the district clock changes. No time, mission checkpoint or
	# editor setting is written back by resting here.
	_session.set_time_minutes(hour * 60)
	var shade := ColorRect.new()
	shade.color = Color("#171311")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_session.ui._root.add_child(shade)
	_session.ui._root.move_child(shade, 0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wake := shade.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	wake.tween_property(shade, "modulate:a", 0., .6).set_delay(.1)
	wake.tween_callback(shade.queue_free)
	return {"message": "Вы отдохнули. Сейчас %s." % Clock.format_time(_session.time_minutes)}
