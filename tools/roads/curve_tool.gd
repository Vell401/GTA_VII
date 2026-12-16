extends RefCounted

const Layout := preload("res://scripts/roads/kit_layout.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
const Overlay := preload("res://tools/roads/port_overlay.gd")
var ui: Variant
var active := false
var step := 0
var start := Vector3.ZERO
var handle := Vector3.ZERO
var origin_port := {}
var profile := "avenue"
var backwards := false
var course := {}
var candidate: RoadCurve
var hovered_socket := -1
var last_cursor := Vector2.ZERO
var _failed := ""


func setup(workshop: Control) -> void:
	ui = workshop
	for key: String in RoadCurve.TEMPLATES:
		ui.get_node("%DrawProfile").add_item(RoadCurve.TEMPLATES[key][0])
	ui.get_node("%Draw").toggled.connect(set_active)
	ui.get_node("%DrawProfile").item_selected.connect(_profile_changed)
	ui.get_node("%DrawRise").value_changed.connect(func(_value: float) -> void: motion(last_cursor))
	ui.get_node("%DrawBack").pressed.connect(back)
	ui.get_node("%DrawFinish").pressed.connect(commit)


func set_active(on: bool) -> void:
	active = on
	ui.get_node("%Draw").set_pressed_no_signal(on)
	ui.get_node("%DrawTools").visible = on
	for key: String in ["Category", "Palette", "Detail", "Rotate", "Place", "OnGrid"]:
		ui.get_node("%" + key).visible = not on
	ui.get_node("%PortName").get_parent().visible = not on
	if on:
		ui.get_node("%Top").button_pressed = true
		ui._top_view(true)
		ui._select_piece(-1)
	reset()
	ui._update_preview()
	ui._status("ЛКМ — поставить точку   ·   ПКМ — на шаг назад   ·   Esc — к секциям" if on else ui.HINT)


func reset() -> void:
	step = 0
	origin_port = {}
	course = {}
	candidate = null
	_failed = ""
	ui.overlay.centre.clear()
	ui.overlay.ribbon.clear()
	ui.overlay.guides.clear()
	ui.overlay.queue_redraw()
	if active:
		refresh()


func refresh() -> void:
	if is_instance_valid(ui._ghost):
		ui._ghost.hide()
	ui.get_node("%DrawGuide").text = [
		"1. Щёлкни по началу на плане или по свободному стыку.",
		"2. Укажи точку, к которой должен вести изгиб. Для прямой поставь её между началом и концом.",
		"3. Щёлкни по концу участка или по свободному стыку. Положение курсора меняет форму дороги."
	][step]
	ui.get_node("%DrawBack").disabled = step == 0
	ui.get_node("%DrawFinish").disabled = step != 2 or not candidate or not _failed.is_empty()
	var measure: String = _failed
	if measure.is_empty() and candidate and candidate.length > 0:
		var r := "прямая" if candidate.radius > 9999 else "радиус от %.1f м" % candidate.radius
		measure = "%.1f м   ·   %s\nПерепад  %+.2f м" % [candidate.length, r, candidate.rise]
	ui.get_node("%DrawMeasure").text = measure


func _profile_changed(index: int) -> void:
	profile = RoadCurve.TEMPLATES.keys()[index]
	ui.get_node("%DrawRise").editable = profile != "canal"
	reset()


func back() -> void:
	if step < 2:
		reset()
		return
	step = 1
	course = {}
	candidate = null
	motion(last_cursor)


func _plane(pos: Vector2, height: float) -> Variant:
	var pixel: Vector2 = ui.overlay.viewport_point(pos)
	return Plane(Vector3.UP, height).intersects_ray(ui.camera.project_ray_origin(pixel), ui.camera.project_ray_normal(pixel))


func _start_at(at: Vector3, socket: Dictionary) -> void:
	start = at
	origin_port = socket
	backwards = false
	if not socket.is_empty():
		var preferred := {"avenue": "avenue", "street": "street", "path": "path", "park": "park", "alley": "alley", "canal": "canal",
				"street_tunnel": "tunnel", "avenue_rail_start": "rail", "avenue_rail_end": "rail"}
		var template_id: String = RoadCurve.TEMPLATES[profile][1]
		if not Layout.mates(socket, Parts.PARTS[template_id].ports[0]) and not Layout.mates(socket, Parts.PARTS[template_id].ports[1]):
			if not preferred.has(socket.profile):
				ui._status("Продолжите набережную секцией из каталога.")
				return
			profile = preferred[socket.profile]
			ui.get_node("%DrawRise").editable = profile != "canal"
			ui.get_node("%DrawProfile").select(RoadCurve.TEMPLATES.keys().find(profile))
		template_id = RoadCurve.TEMPLATES[profile][1]
		backwards = not Layout.mates(socket, Parts.PARTS[template_id].ports[0])
	step = 1
	candidate = null
	course = {}
	_failed = ""
	motion(last_cursor)


func click(pos: Vector2) -> void:
	last_cursor = pos
	var hit: int = ui.overlay.pick_port(pos)
	var socket: Dictionary = ui.layout.open_ports[hit] if hit >= 0 else {}
	if step == 0:
		var at: Variant = socket.pose.origin if hit >= 0 else _plane(pos, 0.0)
		if at is Vector3:
			_start_at(at, socket)
	elif step == 1:
		var at: Variant = _plane(pos, start.y)
		if at is Vector3 and at.distance_to(start) >= 1.0:
			handle = at
			step = 2
			motion(pos)
	else:
		motion(pos)
		commit()


func motion(pos: Vector2) -> void:
	if not active:
		return
	last_cursor = pos
	var overlay: Overlay = ui.overlay
	overlay.ribbon.clear()
	overlay.centre.clear()
	overlay.guides.clear()
	_failed = ""
	if step == 0:
		refresh()
		overlay.queue_redraw()
		return
	overlay.guides.append(start)
	var height: float = start.y + (ui.get_node("%DrawRise").value if step == 2 and profile != "canal" else 0.0)
	var at: Variant = _plane(pos, height)
	if not at is Vector3:
		candidate = null
		refresh()
		overlay.queue_redraw()
		return
	if step == 1:
		overlay.guides.append(at)
	else:
		hovered_socket = ui.overlay.pick_port(pos)
		var socket: Dictionary = ui.layout.open_ports[hovered_socket] if hovered_socket >= 0 else {}
		var finish: Vector3 = socket.pose.origin if hovered_socket >= 0 else at
		var h := Vector2(handle.x - start.x, handle.z - start.z)
		var e := Vector2(finish.x - start.x, finish.z - start.z)
		var first := h.normalized()
		if not origin_port.is_empty():
			var axis: Vector3 = origin_port.pose.basis.x
			first = Vector2(axis.x, axis.z)
		var last := (e - h).normalized()
		if not socket.is_empty():
			var axis: Vector3 = -socket.pose.basis.x
			last = Vector2(axis.x, axis.z)
		var a := first * (h.length() * 2.0 / 3.0)
		var b := e - last * (h.distance_to(e) * 2.0 / 3.0)
		course = {"profile": profile, "a": [a.x, a.y], "b": [b.x, b.y],
				"end": [e.x, finish.y - start.y, e.y], "reverse": backwards}
		course.ground = -start.y
		candidate = RoadCurve.new(course)
		_failed = candidate.error
		if not socket.is_empty():
			var id: String = RoadCurve.TEMPLATES[profile][1]
			if not Layout.mates(socket, Parts.PARTS[id].ports[0 if backwards else 1]):
				_failed = "Конечный стык имеет другой профиль."
		if candidate.sampled:
			var count := clampi(ceili(candidate.length / 2.5), 4, 320)
			var bounds: Array = Parts.PARTS[candidate.template_id].bounds
			var left: float = -bounds[1][2] if backwards else bounds[0][2]
			var right: float = -bounds[0][2] if backwards else bounds[1][2]
			for i in range(count + 1):
				var f := candidate.frame_at(candidate.length * i / count)
				var p := start + f.origin
				overlay.centre.append(p)
				overlay.ribbon.append(p + f.basis.z * left)
				overlay.ribbon.append(p + f.basis.z * right)
		overlay.curve_valid = _failed.is_empty()
		overlay.guides.append(handle)
		overlay.guides.append(finish)
	refresh()
	overlay.queue_redraw()


func commit() -> void:
	if step != 2 or not candidate or not _failed.is_empty():
		return
	var pose := Transform3D(Basis.IDENTITY, start)
	if ui._overlap.conflicts("drawn", pose, ui.layout.pieces, course):
		_failed = "Участок перекрывает другую дорогу. Смести конец или измени высоту."
		ui.overlay.curve_valid = false
		ui.overlay.queue_redraw()
		refresh()
		return
	ui._checkpoint()
	var index: int = ui.layout.add_piece("drawn", pose, course)
	var next: int = ui.layout.find_open(index, 1)
	reset()
	ui.target = next
	ui._refresh()
	if next >= 0:
		var port: Dictionary = ui.layout.open_ports[next]
		_start_at(port.pose.origin, port)
	ui._status("Участок проложен. Продолжи от конца или нажми ПКМ для нового начала.")
