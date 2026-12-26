extends RefCounted

## One entry per car with a non-default switch or an active locator pulse.
## Parked cars otherwise keep the catalogue's shared trim and cost no ticks.
const Car := preload("res://scripts/game/cars/car.gd")
const PERIOD := .72
const AUTO := 0
const ON := 1
const OFF := -1


class Switches:
	var car: Car
	var mode := AUTO
	var hazards := false
	var flash := false
	var ping := 0.0
	var phase := 0.0
	var _occupied := false
	var _parked: ShaderMaterial
	var _distant: ShaderMaterial
	static var _palette: Dictionary[String, Vector4] = {}

	func _init(vehicle: Car) -> void:
		car = vehicle

	func _lenses(proxy: MeshInstance3D = null) -> Vector4:
		# The coach also has amber lettering and roof markers. Restrict the
		# palette search to the same corner regions used by signal_lenses.
		var id: String = car.get_meta(&"model_id")
		# A distance mesh can omit the amber inserts. Survey its own
		# front and rear lenses without replacing the near palette.
		if proxy:
			id += ".distant"
		if _palette.has(id):
			return _palette[id]
		var rig := car._rig
		var arrays := proxy.mesh.surface_get_arrays(0) if proxy else rig._body.mesh.surface_get_arrays(rig._trim)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var zone := Vector4(rig.half_size.x * .41, rig.half_size.z * .59, 7, 8)
		for i in uv.size():
			if floori(uv[i].x * 32) != 9:
				continue
			var at := points[i]
			if absf(at.x) < zone.x or absf(at.z) < zone.y or at.y > 1.82:
				continue
			if at.z < 0:
				zone.z = 9
			else:
				zone.w = 9
			if zone.z == 9 and zone.w == 9:
				break
		_palette[id] = zone
		return zone

	func _apply(material: ShaderMaterial, proxy: MeshInstance3D = null) -> void:
		material.set_shader_parameter("manual_lamps", mode)
		material.set_shader_parameter("flash_lenses", _lenses(proxy) if flash else Vector4.ZERO)

	func _proxy_lamps(active: bool) -> void:
		var proxy := car.get_node_or_null(^"Distant") as MeshInstance3D
		if not proxy:
			return
		# Its single surface also draws paint, tyres and opaque glass.
		# Keep its own shader and never modify the shared fleet material.
		if active:
			if not _distant:
				_distant = proxy.mesh.surface_get_material(0).duplicate()
				proxy.set_surface_override_material(0, _distant)
			_apply(_distant, proxy)
		elif _distant:
			proxy.set_surface_override_material(0, null)
			_distant = null

	func tick(delta: float, changed := false) -> bool:
		ping = maxf(0.0, ping - delta)
		phase = fposmod(phase + delta, PERIOD)
		var pulsing := hazards or ping > 0
		var lit := pulsing and phase < .34
		var active := mode != AUTO or pulsing
		if changed or not active or flash != lit or _occupied != car._occupied:
			flash = lit
			_occupied = car._occupied
			var rig := car._rig
			_apply(rig._moving)
			_proxy_lamps(active)
			if not _occupied:
				if active:
					if not _parked:
						_parked = rig._body.mesh.surface_get_material(rig._trim).duplicate()
					_apply(_parked)
				if changed or rig._body.get_surface_override_material(rig._trim) != _parked or not active:
					rig._body.set_surface_override_material(rig._trim, _parked if active else null)
		return active


class Indicators extends Control:
	var _mode := AUTO
	var _hazards := false
	var _lit := false

	func _ready() -> void:
		name = "HeadlightSwitches"
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		offset_top = -40
		offset_bottom = -7
		offset_left = -75
		hide()

	func update(state: Switches) -> void:
		visible = state != null and (state.hazards or state.mode != AUTO)
		if visible and (_mode != state.mode or _hazards != state.hazards or _lit != state.flash):
			_mode = state.mode
			_hazards = state.hazards
			_lit = state.flash
			queue_redraw()

	func _draw() -> void:
		var center := Vector2(57, 16)
		if _mode != AUTO:
			var here := center - Vector2(37, 0) if _hazards else center
			var glow := Color("#a5ffcd") if _mode == ON else Color("#ffce88")
			draw_circle(here, 16, Color("#18130ff0"))
			draw_arc(here, 8, -PI * .5, PI * .5, 16, glow, 1.8, true)
			draw_line(here + Vector2.UP * 8, here + Vector2.DOWN * 8, glow, 1.8, true)
			for y in [-5, 0, 5]:
				draw_line(here + Vector2(-3, y), here + Vector2(-10, y + 3), glow, 1.6, true)
			if _mode == OFF:
				draw_line(here + Vector2(-9, -9), here + Vector2(9, 9), glow, 2.2, true)
		if _hazards:
			var color := Color("#ff9a54") if _lit else Color("#a76a45")
			draw_circle(center, 16, Color("#18130ff0"))
			draw_polyline(PackedVector2Array([center + Vector2(0, -10), center + Vector2(10, 7),
					center + Vector2(-10, 7), center + Vector2(0, -10)]), color, 2.0, true)
			draw_line(center + Vector2(0, -4), center, color, 2.0, true)
			draw_circle(center + Vector2(0, 3.5), 1.15, color)


var _host: Node
var _states: Dictionary[int, Switches] = {}
var _expired: Array[int] = []
var _indicators := Indicators.new()


func _init(session: Node) -> void:
	_host = session
	session.ui.drive.add_child(_indicators)
	session.district.headlight_selector = _selected


func _selected(eye: Vector3, distance: float, daytime: bool) -> Array:
	# Driver first, then parked cars by distance. District fills any unused
	# slots with moving traffic at night, within the renderer's light limit.
	var cars := []
	var driver := _host.player.vehicle as Car
	for key in _states:
		var state := _states[key]
		if state.mode != ON or not is_instance_valid(state.car):
			continue
		var car := state.car
		if car != driver and car.is_inside_tree() and \
				eye.distance_squared_to(car.global_position) < distance * distance:
			cars.append(car)
	cars.sort_custom(func(a: Car, b: Car) -> bool:
		return eye.distance_squared_to(a.global_position) < eye.distance_squared_to(b.global_position))
	if driver:
		var current: Switches = _states.get(driver.get_instance_id())
		var mode := current.mode if current else AUTO
		if mode == ON or (mode == AUTO and not daytime):
			cars.push_front(driver)
	return cars


func _refresh() -> void:
	for key in _states:
		if _states[key].mode == ON:
			_host.lighting.refresh_headlights(true)
			return
	_host.lighting.refresh_headlights(false)


func advance(delta: float, driver: Car) -> void:
	for key in _states:
		var state := _states[key]
		if not is_instance_valid(state.car) or state.car.is_queued_for_deletion() or not state.tick(delta):
			_expired.append(key)
	if not _expired.is_empty():
		for key in _expired:
			_states.erase(key)
		_expired.clear()
		_refresh()
	_indicators.update(_states.get(driver.get_instance_id()) if driver else null)


func actions(car: Car) -> Array:
	var state: Switches = _states.get(car.get_instance_id())
	var mode := state.mode if state else AUTO
	var on: bool = mode == ON or (mode == AUTO and car._occupied and _host.lighting.evening)
	var blinking := state != null and state.hazards
	var rows := [{"id": "lights", "label": "Выключить фары" if on else "Включить фары",
			"detail": "Ближний свет   ·   Авто" if mode == AUTO else "Ближний свет   ·   Вручную",
			"mode": OFF if on else ON},
			{"id": "hazards", "label": "Выключить аварийку" if blinking else "Включить аварийку",
			"detail": "Работает и на стоянке"}]
	if mode != AUTO:
		rows.append({"id": "lights_auto", "label": "Вернуть автоматический свет",
				"detail": "Включается за рулём с наступлением сумерек", "mode": AUTO})
	return rows


func operate(car: Car, action: Dictionary) -> Dictionary:
	var key := car.get_instance_id()
	var state: Switches = _states.get(key)
	if not state:
		state = Switches.new(car)
		_states[key] = state
	var message := ""
	match action.id:
		"lights", "lights_auto":
			state.mode = action.mode
			message = "Ближний свет включён." if state.mode == ON else "Ближний свет выключен."
			if state.mode == AUTO:
				message = "Фары включатся автоматически в сумерках за рулём."
		"hazards":
			state.hazards = not state.hazards
			state.phase = 0.0
			state.ping = 0.0
			message = "Аварийка включена." if state.hazards else "Аварийка выключена."
		"locate":
			if not state.hazards:
				state.phase = 0.0
				state.ping = PERIOD * 2
	if not state.tick(0.0, true):
		_states.erase(key)
	_refresh()
	return {"message": message}
