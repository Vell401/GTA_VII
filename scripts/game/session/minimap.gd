extends Control

## Both views share a north-up chart. Transform the scenery and the live
## markers separately so turning or walking doesn't rebuild any road geometry.
const S := preload("res://scripts/game/session/style.gd")
const Data := preload("res://scripts/game/session/map_data.gd")
const Chart := preload("res://scripts/game/session/map_chart.gd")
const Navigation := preload("res://scripts/game/session/map_navigation.gd")
const Directory := preload("res://scripts/game/interactions/map/directory.gd")
const BusRoute := preload("res://scripts/game/interactions/rides/route.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Ports := Data.Ports
const HUD_SIZE := Vector2(224, 162)
const INK := Color("#12191c")
const KEY := Color("#131917e8")
const PIN := Color("#69d7ff")
const MISSION := Color("#ffb75a")
const SHIFT := Directory.Icons.WORK

var data: Data
var navigation: Navigation
var location := Vector2.ZERO
var heading := 0.0
var expanded := false:
	set(value):
		if expanded != value:
			expanded = value
			mouse_filter = MOUSE_FILTER_STOP if expanded else MOUSE_FILTER_IGNORE
			_dragging = false
			if expanded and navigation:
				_places.open(_session, navigation, _work_places)
			else:
				_places.close()
			_layout()

var _city: Data
var _catalog: Data.Catalog
var _session: Node
var _shop: RefCounted
var _work_places: Array[Dictionary] = []
var _places := Directory.new()
var _bus := BusRoute.new()
var _port_id := 0
var _patrol := Vector2.INF
var _airborne := false
var _title: Label
var _clip := Control.new()
var _chart := Chart.new()
var _pins := Node2D.new()
var _center := Vector2.ZERO
var _zoom := 1.0
var _fit := 1.0
var _span := 240.0
var _dragging := false
var _press := Vector2.INF
var _border := S.box(INK, 6, Color("#f3debcba"))
var _shortcut := S.box(KEY, 3, Color("#f3debc99"))


func _init() -> void:
	name = "Minimap"
	mouse_filter = MOUSE_FILTER_IGNORE
	_clip.mouse_filter = MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	add_child(_clip)
	_clip.add_child(_chart)
	_clip.add_child(_pins)
	add_child(_places)
	_places.preview.connect(_preview)
	_places.pin.connect(set_place)
	_title = S.label(self, "", 20, S.SALT)
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.position = Vector2(199, 0)
	_pins.draw.connect(_draw_markers)
	resized.connect(_layout)
	_border.shadow_color = Color("#070d1099")
	_border.shadow_size = 5


## During play on a private copy, the editor has the matching cached
## network. Traffic simulation workers only consume resolved itineraries.
func network_for(source: Data.Document, motion: Data.Document.CityMotion) -> Navigation.Network:
	if source and is_instance_valid(source.preview_motion) and not source.preview_motion.itineraries.is_empty():
		motion = source.preview_motion
	if not is_instance_valid(motion) or motion._plan._road_key.is_empty():
		return null
	return motion._plan.network


func configure(plan: Data.Document, start: Vector3, network: Navigation.Network = null) -> void:
	if navigation:
		navigation.close()
	_catalog = plan.catalog
	_city = Data.new(plan.title, start)
	_city.collect_plan(plan)
	_chart.configure(_city)
	var fixtures: Array[Dictionary] = []
	if is_instance_valid(plan._content):
		var lights := plan._content.get_node_or_null(^"RoadLighting") as Navigation.Layout.RoadLights
		if lights:
			fixtures = lights.pending_placements
	navigation = Navigation.new(plan.layout, start, network, is_inside_tree(), fixtures)
	if _session:
		bind_interactions(null)
	set_process(false)
	_port_id = 0
	_patrol = Vector2.INF
	_airborne = false
	data = _city
	location = data.home
	_layout()


## Offers are snapshots of the current play copy. Only a change of order
## (or a new session) needs a fresh list, even when resuming a saved shift.
func bind_interactions(session: Node) -> void:
	if _shop:
		_shop.work_changed.disconnect(_sync_work)
	_session = session
	_shop = session.interactions.inventory_provider() if session else null
	if _shop:
		_shop.work_changed.connect(_sync_work)
	_sync_work()


func _sync_work() -> void:
	_work_places.clear()
	if _shop:
		_work_places = _shop.work_places()
	var at := Vector3.INF
	var caption := ""
	for place in _work_places:
		if place.active:
			at = place.approach
			caption = place.caption
			break
	navigation.set_shift(at, caption)
	if expanded:
		_places.open(_session, navigation, _work_places)
		_layout()
	_refresh_navigation()


func _exit_tree() -> void:
	set_process(false)
	if navigation:
		navigation.close()


## The expanded map is interactive while the district is paused.
func _process(_delta: float) -> void:
	if navigation and navigation.poll():
		_refresh_navigation()


func set_objective(at: Vector3, caption: String) -> void:
	if navigation and (at != navigation.objective or caption != navigation.caption):
		navigation.set_objective(at, caption)
		_refresh_navigation()


func clear_objective() -> void:
	set_objective(Vector3.INF, "")


func set_waypoint(at: Vector2) -> void:
	if navigation:
		navigation.set_waypoint(at)
		_refresh_navigation()


func set_place(at: Vector3, title: String) -> void:
	if navigation and not navigation.in_port and at.is_finite():
		navigation.set_waypoint(Data.xz(at), at.y, title)
		_refresh_navigation()


func waypoint_hint() -> String:
	if navigation.on_shift and navigation.mission:
		return "Метка сохранена. Сначала завершите дело и заказ."
	if navigation.on_shift:
		return "Метка сохранена. Маршрут появится после заказа."
	if navigation.mission:
		return "Метка сохранена. Маршрут появится после дела."
	return "Метка на карте. Нажмите M, чтобы увидеть путь."


func clear_waypoint() -> void:
	set_waypoint(Vector2.INF)


func set_patrol(at: Vector3) -> void:
	if _patrol != Data.xz(at):
		_patrol = Data.xz(at)
		_pins.queue_redraw()


func clear_patrol() -> void:
	set_patrol(Vector3.INF)


func _refresh_navigation() -> void:
	set_process(navigation.pending())
	if _places.visible:
		_places.queue_redraw()
	_pins.queue_redraw()
	queue_redraw()


func hud_rect() -> Rect2:
	return Rect2(Vector2(26, size.y - HUD_SIZE.y - 24), HUD_SIZE)


func track(player: Player, ports: Ports, delta: float) -> void:
	var vehicle := player.vehicle
	var target := vehicle.global_position if vehicle else player.global_position
	var at := Data.xz(target)
	if not at.is_finite():
		return
	var port_id := ports.get_instance_id() if ports else 0
	var changed := port_id != _port_id
	if changed:
		_port_id = port_id
		data = _city
		if ports:
			data = Data.new("", target)
			data.collect_port(ports, _catalog)
			if navigation.in_port:
				navigation.set_waypoint(Vector2.INF)
	_airborne = vehicle is Ports.Air
	if _bus.sync(_session):
		_pins.queue_redraw()
		queue_redraw()
	var mode := "car" if vehicle else "walk"
	if ports or _airborne or vehicle is Ports.Boat or vehicle is Ports.Line.Train or vehicle is BusRoute.Service.Passenger:
		mode = ""
	if navigation.track(target, mode, ports != null, delta):
		_refresh_navigation()
	var course := -player.camera.heading
	var span := 240.0
	if vehicle:
		var speed: float = vehicle.speed_kmh()
		if vehicle is Ports.Line.Train:
			# Camera heading follows the active cab even on a return trip.
			span = 440.0 + speed * 2.5
		else:
			var nose := Data.xz(-vehicle.global_basis.z)
			course = Vector2.UP.angle_to(nose) if nose.length_squared() > .001 else heading
			if vehicle is Ports.Air:
				span = minf(4300.0, 500.0 + speed * 3.2 + vehicle.flight_info().altitude * 3.0)
			elif vehicle is Ports.Boat:
				span = 340.0 + speed * 3.0
			else:
				span = 265.0 + speed * 2.1
	if delta > 0.0 and not changed and location.distance_to(at) < 20.0:
		span = lerpf(_span, span, 1.0 - exp(-3.5 * delta))
		course = lerp_angle(heading, course, 1.0 - exp(-22.0 * delta))
	if not changed and location == at and is_equal_approx(heading, course) and absf(_span - span) < .02:
		return
	location = at
	heading = course
	_span = span
	if expanded:
		if changed:
			_places.open(_session, navigation, _work_places)
			_layout()
		return
	_follow()


func _layout() -> void:
	if not data or not size.x or not size.y:
		return
	var rect := Rect2(0, 66, size.x, size.y - 122) if expanded else hud_rect().grow(-3.0)
	if _places.visible:
		rect.size.x -= Directory.WIDTH
		_places.position = Vector2(rect.end.x, rect.position.y)
		_places.size = Vector2(Directory.WIDTH, rect.size.y)
	_clip.position = rect.position
	_clip.size = rect.size
	_title.visible = expanded
	queue_redraw()
	if expanded:
		_title.text = data.title.replace("\n", " ").replace("\r", " ").strip_edges()
		_title.size = Vector2(size.x - (645 if not data.layers[Data.Layer.RAIL].is_empty() else 490), 66)
		var area := data.bounds.expand(location)
		_fit = _fit_area(area, 40)
		_zoom = _fit
		# A harbour may be several times larger than the connected street grid.
		# Keep islands together, but favour the playable streets in a single district.
		if _bus.leg:
			_title.text = "Baylink → %s   ·   %d м" % [_bus.leg.destination.title, roundi(_bus.remaining)]
			area = _bus.bounds.expand(location)
			_zoom = maxf(_fit, _fit_area(area, 72))
		elif not data.ocean and data.districts.size() < 2 and data.streets.has_area() and not data.layers[Data.Layer.WATER].is_empty():
			area = data.streets.expand(location)
			_zoom = _fit_area(area, 18)
		_center = area.get_center()
		_present()
	else:
		_follow()


func _fit_area(area: Rect2, margin: float) -> float:
	var fit := (_clip.size - Vector2.ONE * margin * 2.0) / area.size.max(Vector2(160, 120))
	return minf(fit.x, fit.y)


func _follow() -> void:
	_center = location
	_zoom = _clip.size.x / _span
	_present()


func _present() -> void:
	_chart.present(data, _center, _clip.size, _zoom)
	_pins.queue_redraw()


func center_on_player() -> void:
	_center = location
	_present()


func _preview(at: Vector3) -> void:
	var area := Rect2(location, Vector2.ZERO).expand(Data.xz(at))
	_center = area.get_center()
	_zoom = maxf(_fit, _fit_area(area, 76))
	_present()


func _gui_input(event: InputEvent) -> void:
	if not expanded:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press = event.position
			elif _dragging and _places.visible and _press.distance_to(event.position) <= 3:
				if _places.pick_marker(event.position - _clip.position):
					_dragging = false
					accept_event()
					return
			_dragging = event.pressed and _clip.get_rect().has_point(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not _clip.get_rect().has_point(event.position):
				return
			var cursor: Vector2 = event.position - _clip.position
			var waypoint := navigation.manual()
			if waypoint.is_finite() and (project(waypoint).distance_to(cursor) <= 12.0 or (
					not navigation.mission and not navigation.on_shift
					and _clear_actor(project(waypoint)).distance_to(cursor) <= 12.0)):
				clear_waypoint()
			else:
				set_waypoint(_center + (cursor - _clip.size * .5) / _zoom)
			accept_event()
			return
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if not _clip.get_rect().has_point(event.position):
				return
			var anchor: Vector2 = event.position - _clip.get_rect().get_center()
			var factor := 1.28 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.28
			var next := clampf(_zoom * factor, _fit, 10.0)
			_center += anchor * (1.0 / _zoom - 1.0 / next)
			_zoom = next
			if is_equal_approx(_zoom, _fit):
				_center = data.bounds.expand(location).get_center()
	elif event is InputEventMouseMotion and _dragging:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_dragging = false
			return
		if _press.distance_to(event.position) > 3:
			_press = Vector2.INF
		_center -= event.relative / _zoom
	else:
		return
	var area := data.bounds.expand(location)
	_center = _center.clamp(area.position, area.end)
	_present()
	accept_event()


func _draw() -> void:
	if not data:
		return
	if not expanded:
		draw_style_box(_border, hud_rect())
		if not _airborne:
			_status(self, Rect2(hud_rect().position - Vector2(0, 31), Vector2(HUD_SIZE.x, 28)))
		return
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var font := get_theme_default_font()
	var serif := get_theme_font("display", "Pacific")
	draw_string(serif, Vector2(34, 45), "Карта", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, S.PAPER)
	draw_line(Vector2(155, 33), Vector2(181, 33), S.SUN, 2.0)
	_arrow(self, Vector2(size.x - 104, 34), 0.0, .85)
	draw_string(font, Vector2(size.x - 85, 40), "Вы", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, S.PAPER)
	_flag(self, Vector2(size.x - 231, 34))
	draw_string(font, Vector2(size.x - 210, 40), "Старт", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, S.PAPER)
	if not data.layers[Data.Layer.RAIL].is_empty():
		_station(self, Vector2(size.x - 392, 34))
		draw_string(font, Vector2(size.x - 374, 40), "Ocean Line", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, S.PAPER)
	var y := size.y - 28
	_command(Vector2(34, y), "ЛКМ", "Перемещение", 50)
	_command(Vector2(236, y), "Колесо", "Масштаб", 70)
	_command(Vector2(425, y), "Пробел", "К игроку", 72)
	_command(Vector2(615, y), "ПКМ", "Поставить метку", 50)
	if navigation.manual().is_finite():
		_command(Vector2(844, y), "Del", "Снять метку", 38)
	_command(Vector2(size.x - 162, y), "M", "Закрыть", 30)


func _command(at: Vector2, key: String, label: String, width: float) -> void:
	draw_style_box(_shortcut, Rect2(at - Vector2(0, 13), Vector2(width, 26)))
	var base := at + Vector2.DOWN * 5
	draw_string(get_theme_default_font(), base, key, HORIZONTAL_ALIGNMENT_CENTER, width, 15, S.PAPER)
	draw_string(get_theme_default_font(), base + Vector2(width + 10, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, S.SALT)


func project(point: Vector2) -> Vector2:
	return _clip.size * .5 + (point - _center) * _zoom


func _route_color() -> Color:
	if navigation.mission:
		return MISSION
	return SHIFT if navigation.on_shift else PIN


func _show_status() -> bool:
	if not navigation.destination.is_finite():
		return false
	if expanded or navigation.mode != "walk":
		return true
	if navigation.metres < 1.5:
		return false
	# Only the live photo step needs room for its viewfinder. Keep the
	# selected story route and the return trip to the publisher visible.
	return navigation.mission or not navigation.on_shift or _work_places.is_empty() \
			or not _work_places[0].get("viewfinder", false) \
			or navigation.origin.distance_squared_to(navigation.shift) > 81


func _status(canvas: CanvasItem, box: Rect2) -> void:
	var service := _bus.leg != null and not expanded
	if not service and not _show_status():
		return
	var color := _bus.color if service else _route_color()
	var font := get_theme_default_font()
	var pixels := 13 if box.size.x < 200 else 15
	var line := Vector2(0, roundf((box.size.y + font.get_ascent(pixels) - font.get_descent(pixels)) * .5))
	var name_ := "Пешком" if navigation.mode == "walk" else "На машине"
	if navigation.points.is_empty():
		name_ = "Поиск" if navigation.pending() and not navigation.in_port and not navigation.mode.is_empty() else "По прямой"
	if expanded:
		var kind := "Дело" if navigation.mission else ("Заказ" if navigation.on_shift else "Метка")
		name_ = kind + "  ·  " + name_
	if service:
		name_ = "Baylink"
	var m := _bus.remaining if service else navigation.metres
	var length := "%d м" % roundi(m) if m < 999.5 else ("%.1f км" % (m * .001)).replace(".", ",")
	canvas.draw_style_box(_shortcut, box)
	canvas.draw_circle(box.position + Vector2(11, box.size.y * .5), 3.5, color, true, -1, true)
	canvas.draw_string(font, box.position + line + Vector2(21, 0), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, S.PAPER)
	canvas.draw_string(font, box.position + line, length, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 10, pixels, color)


func _draw_route() -> void:
	var line := navigation.trail(INF if expanded else _span)
	if line.size() < 2:
		return
	var completed := line[-1] == Data.xz(navigation.points[-1])
	var world_to_view := Transform2D(0.0, Vector2.ONE * _zoom, 0.0, project(Vector2.ZERO))
	line = world_to_view * line
	var color := _route_color()
	var width := 4.0 if expanded else 3.0
	_pins.draw_polyline(line, INK, width + 2.5, true)
	_pins.draw_polyline(line, color, width, true)
	# Footprints and front doors may sit beyond the last point on the road.
	# Draw the last access separately from the verified route.
	var end := project(navigation.destination)
	if completed and line[-1].distance_to(end) >= 9:
		_pins.draw_dashed_line(line[-1], end, color, 2.0, 4.0, true, true)


func _clear_actor(point: Vector2) -> Vector2:
	var actor := project(location)
	var delta := point - actor
	var gap := 33.0 if expanded else 24.0
	if delta.length_squared() >= gap * gap:
		return point
	var direction := Vector2.UP if delta.is_zero_approx() else delta.normalized()
	var shifted := actor + direction * gap
	return shifted if Rect2(Vector2.ZERO, _clip.size).grow(-14).has_point(shifted) else point


## Outside the viewport, keep the bearing visible and move the pin a
## further ten pixels inwards to make room for its directional chevron.
func _marker_at(at: Vector2, color: Color) -> Vector2:
	var point := project(at)
	var center := _clip.size * .5
	var vector := point - center
	var limit := (center - Vector2(16, 16)) / vector.abs().max(Vector2(.001, .001))
	var fraction := minf(limit.x, limit.y)
	if fraction < 1:
		var tip := center + vector * fraction
		var dir := vector.normalized()
		var wing := dir.orthogonal() * 5.5
		var arrow := PackedVector2Array([tip + wing, tip + dir * 8, tip - wing])
		_pins.draw_polyline(arrow, INK, 5, true)
		_pins.draw_polyline(arrow, color, 2.8, true)
		point = tip - dir * 11
	else:
		var shifted := _clear_actor(point)
		if shifted != point:
			_pins.draw_line(point, shifted, INK, 4, true)
			_pins.draw_line(point, shifted, color, 1.8, true)
			point = shifted
	return point


func _draw_pin(at: Vector2, color: Color, title: String, occupied: Array[Rect2]) -> void:
	if color == MISSION:
		var diamond := PackedVector2Array([at + Vector2.UP * 10, at + Vector2.RIGHT * 10,
				at + Vector2.DOWN * 10, at + Vector2.LEFT * 10, at + Vector2.UP * 10])
		_pins.draw_colored_polygon(diamond.slice(0, 4), INK)
		_pins.draw_polyline(diamond, INK, 5, true)
		_pins.draw_polyline(diamond, color, 2.5, true)
	elif color == SHIFT:
		_pins.draw_circle(at, 11.0, INK, true, -1, true)
		_pins.draw_rect(Rect2(at - Vector2(3, 7), Vector2(6, 4)), color, false, 1.6, true)
		_pins.draw_rect(Rect2(at - Vector2(7, 4), Vector2(14, 10)), color)
		_pins.draw_line(at + Vector2(-7, 0), at + Vector2(7, 0), INK, 1.5)
	else:
		_pins.draw_circle(at, 9.0, INK, true, -1, true)
		_pins.draw_circle(at, 6.5, color, false, 2.5, true)
	_pins.draw_circle(at, 1.5 if color == SHIFT else 2.5, color, true, -1, true)
	occupied.append(Rect2(at, Vector2.ZERO).grow(12))
	if expanded:
		for offset: float in [-23, 23]:
			if _label(occupied, at + Vector2(0, offset), title, 15, color):
				break


func _draw_markers() -> void:
	if not data:
		return
	var frame := Rect2(Vector2.ZERO, _clip.size)
	var actor := project(location)
	var home := project(data.home)
	var compass := Vector2(_clip.size.x - 22, 23)
	var occupied: Array[Rect2] = [Rect2(actor, Vector2.ZERO).grow(21), Rect2(compass, Vector2.ZERO).grow(18)]
	if _bus.leg:
		_bus.draw_line(_pins, Transform2D(0.0, Vector2.ONE * _zoom, 0.0, project(Vector2.ZERO)))
	_draw_route()
	for stop in data.stations:
		var p := project(stop)
		if frame.has_point(p):
			_station(_pins, p)
			occupied.append(Rect2(p, Vector2.ZERO).grow(9))
	if actor.distance_to(home) > 26:
		if not expanded and not frame.grow(-14).has_point(home):
			var d := home - actor
			var limit := (frame.size * .5 - Vector2(14, 14)) / d.abs().max(Vector2(.001, .001))
			home = actor + d * minf(limit.x, limit.y)
		if frame.has_point(home):
			_flag(_pins, home)
			occupied.append(Rect2(home, Vector2.ZERO).grow(13))
	var status := Rect2(10, 10, 264, 29)
	if expanded and navigation.destination.is_finite():
		occupied.append(status)
	if _patrol.is_finite() and not _port_id:
		var beacon := _marker_at(_patrol, Color("#ff7668"))
		_pins.draw_circle(beacon, 9.0, INK, true, -1, true)
		_pins.draw_arc(beacon, 5, -PI * .5, PI * .5, 10, Color("#fb5b55"), 5, true)
		_pins.draw_arc(beacon, 5, PI * .5, PI * 1.5, 10, Color("#62a5ff"), 5, true)
		occupied.append(Rect2(beacon, Vector2.ZERO).grow(10))
		if expanded:
			_label(occupied, beacon + Vector2(0, 21), "Патруль", 14, S.PAPER)
	var pin := navigation.manual()
	var title := "Метка" if navigation.in_port or navigation.waypoint_title.is_empty() else navigation.waypoint_title
	if navigation.mission:
		_draw_pin(_marker_at(navigation.destination, MISSION), MISSION, navigation.caption, occupied)
	if navigation.on_shift:
		if not navigation.mission:
			_draw_pin(_marker_at(navigation.destination, SHIFT), SHIFT, navigation.shift_caption, occupied)
		elif expanded:
			_secondary(Data.xz(navigation.shift), SHIFT, navigation.shift_caption, occupied)
	if pin.is_finite():
		if not navigation.mission and not navigation.on_shift:
			_draw_pin(_marker_at(pin, PIN), PIN, title, occupied)
		elif expanded:
			_secondary(pin, PIN, title, occupied)
	if _bus.leg:
		_bus.draw_stop(_pins, project(_bus.landing), frame, expanded, occupied, _label)
	if expanded:
		occupied.append(Rect2(0, _clip.size.y - 36, 152, 36))
		if _places.visible:
			var projection := Transform2D(0.0, Vector2.ONE * _zoom, 0.0, project(Vector2.ZERO))
			_places.draw_markers(_pins, projection, frame, occupied, _label)
		for runway: Data.Feature in data.layers[Data.Layer.RUNWAY]:
			var middle := Vector2(runway.bounds.position.x, runway.bounds.get_center().y)
			_label(occupied, project(middle) - Vector2(66, 0), runway.label, 14, S.PAPER)
		for at in data.districts:
			_label(occupied, project(at), data.districts[at].to_upper(), 16, S.PAPER)
		for at in data.stations:
			_label(occupied, project(at) - Vector2(0, 23), data.stations[at], 14, S.TEAL)
		# A town may reuse the same prefab several times in one block.
		var shown := {}
		var threshold := 76 if _places.visible else 42
		for roof: Data.Feature in data.layers[Data.Layer.ROOF]:
			if roof.bounds.size.length() * _zoom <= threshold or shown.has(roof.label):
				continue
			if _label(occupied, project(roof.bounds.get_center()), roof.label, 14, S.SALT, 32):
				shown[roof.label] = true
	_arrow(_pins, actor, heading, 1.30 if expanded else 1.0)
	_compass(compass)
	_ruler()
	if expanded:
		_status(_pins, status)
	elif _airborne:
		_status(_pins, Rect2(5, 5, 161, 24))
	if not expanded:
		var key := frame.end - Vector2(30, 26)
		var cap := Rect2(key, Vector2(23, 19))
		var offers: bool = not _port_id and not _airborne and not navigation.destination.is_finite() \
				and not _work_places.is_empty() and is_instance_valid(_session) and _session.outing \
				and _session.outing.store.balance() == 0
		if offers:
			cap = cap.grow_side(SIDE_LEFT, 86)
		_pins.draw_style_box(_shortcut, cap)
		if offers:
			_pins.draw_string(get_theme_default_font(), cap.position + Vector2(6, 14), "Подработки",
					HORIZONTAL_ALIGNMENT_LEFT, 80, 13, SHIFT)
		_pins.draw_string(get_theme_default_font(), key + Vector2(0, 14), "M", HORIZONTAL_ALIGNMENT_CENTER, 23, 13, S.PAPER)


func _secondary(point: Vector2, color: Color, title: String, occupied: Array[Rect2]) -> void:
	var at := project(point)
	var marker := Rect2(at, Vector2.ZERO).grow(12)
	if not Rect2(Vector2.ZERO, _clip.size).encloses(marker):
		return
	for previous in occupied:
		if previous.intersects(marker):
			return
	_draw_pin(at, color, title, occupied)


func _label(used: Array[Rect2], center: Vector2, title: String, pixels: int, tint: Color, gap := 6.0) -> bool:
	if not Rect2(Vector2.ZERO, _clip.size).has_point(center):
		return false
	var font := get_theme_default_font()
	var extent := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels)
	var box := Rect2((center - extent * .5).round(), extent)
	if not Rect2(Vector2.ZERO, _clip.size).grow(-8).encloses(box):
		return false
	for previous in used:
		if box.intersects(previous):
			return false
	used.append(box.grow(gap))
	var base := box.position + Vector2.DOWN * font.get_ascent(pixels)
	_pins.draw_string_outline(font, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 5, INK)
	_pins.draw_string(font, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)
	return true


func _ruler() -> void:
	var metres := Chart.interval((130.0 if expanded else 56.0) / _zoom)
	var label := "%d м" % roundi(metres) if metres < 1000 else "%d км" % roundi(metres / 1000)
	var a := Vector2(10, _clip.size.y - 10)
	var b := a + Vector2.RIGHT * roundf(metres * _zoom)
	var line := PackedVector2Array([a + Vector2.UP * 4, a, b, b + Vector2.UP * 4])
	_pins.draw_polyline(line, INK, 4)
	_pins.draw_polyline(line, S.PAPER, 1.5)
	var pos := a + Vector2(0, -7)
	var font := get_theme_default_font()
	var pixels := 15 if expanded else 12
	_pins.draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 4, INK)
	_pins.draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, S.PAPER)


func _compass(at: Vector2) -> void:
	_pins.draw_circle(at, 15, KEY, true, -1, true)
	_pins.draw_circle(at, 15, S.LINE, false, 1.0, true)
	_pins.draw_colored_polygon([at + Vector2(0, -12), at + Vector2(4, -5), at + Vector2(-4, -5)], S.SUN)
	_pins.draw_string(get_theme_default_font(), at + Vector2(-9, 9), "N", HORIZONTAL_ALIGNMENT_CENTER, 18, 13, S.PAPER)


static func _arrow(canvas: CanvasItem, at: Vector2, yaw: float, factor: float) -> void:
	var frame := Transform2D(yaw, Vector2.ONE * factor, 0.0, at)
	var arrow := frame * PackedVector2Array([Vector2(0, -12), Vector2(9, 9), Vector2(0, 5), Vector2(-9, 9)])
	canvas.draw_colored_polygon(arrow, S.SUN)
	canvas.draw_colored_polygon([arrow[0], arrow[2], arrow[3]], Color("#ffe4a3"))
	arrow.append(arrow[0])
	canvas.draw_polyline(arrow, INK, 2.3, true)


static func _flag(canvas: CanvasItem, at: Vector2) -> void:
	canvas.draw_circle(at, 10, INK, true, -1, true)
	canvas.draw_line(at + Vector2(-3, -6), at + Vector2(-3, 6), S.PAPER, 1.5, true)
	canvas.draw_rect(Rect2(at + Vector2(-3, -5), Vector2(8, 6)), S.PAPER)


static func _station(canvas: CanvasItem, at: Vector2) -> void:
	canvas.draw_circle(at, 6, INK, true, -1, true)
	canvas.draw_circle(at, 4, S.TEAL, true, -1, true)
	canvas.draw_circle(at, 1.8, INK, true, -1, true)
