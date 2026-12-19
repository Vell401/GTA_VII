extends Control

## Both views share a north-up chart. Transform the scenery and the live
## markers separately so turning or walking doesn't rebuild any road geometry.
const S := preload("res://scripts/game/session/style.gd")
const Data := preload("res://scripts/game/session/map_data.gd")
const Chart := preload("res://scripts/game/session/map_chart.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Ports := Data.Ports
const HUD_SIZE := Vector2(224, 162)
const INK := Color("#12191c")
const KEY := Color("#131917e8")

var data: Data
var location := Vector2.ZERO
var heading := 0.0
var expanded := false:
	set(value):
		if expanded != value:
			expanded = value
			mouse_filter = MOUSE_FILTER_STOP if expanded else MOUSE_FILTER_IGNORE
			_dragging = false
			_layout()

var _city: Data
var _catalog: Data.Catalog
var _port_id := 0
var _title: Label
var _clip := Control.new()
var _chart := Chart.new()
var _pins := Node2D.new()
var _center := Vector2.ZERO
var _zoom := 1.0
var _fit := 1.0
var _span := 240.0
var _dragging := false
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


func configure(plan: Data.Document, start: Vector3) -> void:
	_catalog = plan.catalog
	_city = Data.new(plan.title, start)
	_city.collect_plan(plan)
	_chart.configure(_city)
	_port_id = 0
	data = _city
	location = data.home
	_layout()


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
	_follow()


func _layout() -> void:
	if not data or not size.x or not size.y:
		return
	var rect := Rect2(0, 66, size.x, size.y - 122) if expanded else hud_rect().grow(-3.0)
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
		if not data.ocean and data.districts.size() < 2 and data.streets.has_area() and not data.layers[Data.Layer.WATER].is_empty():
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


func _gui_input(event: InputEvent) -> void:
	if not expanded:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and _clip.get_rect().has_point(event.position)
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
	_command(Vector2(size.x - 162, y), "M", "Закрыть", 30)


func _command(at: Vector2, key: String, label: String, width: float) -> void:
	draw_style_box(_shortcut, Rect2(at - Vector2(0, 13), Vector2(width, 26)))
	var base := at + Vector2.DOWN * 5
	draw_string(get_theme_default_font(), base, key, HORIZONTAL_ALIGNMENT_CENTER, width, 15, S.PAPER)
	draw_string(get_theme_default_font(), base + Vector2(width + 10, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, S.SALT)


func project(point: Vector2) -> Vector2:
	return _clip.size * .5 + (point - _center) * _zoom


func _draw_markers() -> void:
	if not data:
		return
	var frame := Rect2(Vector2.ZERO, _clip.size)
	var actor := project(location)
	var home := project(data.home)
	var compass := Vector2(_clip.size.x - 22, 23)
	var occupied: Array[Rect2] = [Rect2(actor, Vector2.ZERO).grow(21), Rect2(compass, Vector2.ZERO).grow(18)]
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
	if expanded:
		occupied.append(Rect2(0, _clip.size.y - 36, 152, 36))
		for runway: Data.Feature in data.layers[Data.Layer.RUNWAY]:
			var middle := Vector2(runway.bounds.position.x, runway.bounds.get_center().y)
			_label(occupied, project(middle) - Vector2(66, 0), runway.label, 14, S.PAPER)
		for at in data.districts:
			_label(occupied, project(at), data.districts[at].to_upper(), 16, S.PAPER)
		for at in data.stations:
			_label(occupied, project(at) - Vector2(0, 23), data.stations[at], 14, S.TEAL)
		# A town may reuse the same prefab several times in one block.
		var shown := {}
		for roof: Data.Feature in data.layers[Data.Layer.ROOF]:
			if roof.bounds.size.length() * _zoom <= 42 or shown.has(roof.label):
				continue
			if _label(occupied, project(roof.bounds.get_center()), roof.label, 14, S.SALT, 32):
				shown[roof.label] = true
	_arrow(_pins, actor, heading, 1.30 if expanded else 1.0)
	_compass(compass)
	_ruler()
	if not expanded:
		var key := frame.end - Vector2(30, 26)
		_pins.draw_style_box(_shortcut, Rect2(key, Vector2(23, 19)))
		_pins.draw_string(get_theme_default_font(), key + Vector2(0, 14), "M", HORIZONTAL_ALIGNMENT_CENTER, 23, 13, S.PAPER)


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
