extends Control

const Paving := preload("res://scripts/world/paving_patch.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Outline := preload("res://tools/city_editor/selection_overlay.gd")

signal changed
signal feedback(message: String)

var style := "concrete"
var form := "rect"
var height := Paving.DEFAULT_Y
var width := 2.0
var points := PackedVector3Array()
var edit_index := -1
var _doc: Document
var _outline: Outline
var _cursor := Vector3.INF
var _handle := -1
var _handle_start := Vector3.ZERO
var _rect_frame := Transform3D.IDENTITY
var _guides: Array[Dictionary] = []
var _guides_dirty := true


func setup(document: Document, outline: Outline) -> void:
	_doc = document
	_outline = outline
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	_doc.changed.connect(func() -> void:
		_guides_dirty = true
		if edit_index >= 0: clear())


func set_active(on: bool) -> void:
	if on == visible: return
	visible = on
	clear()


func clear() -> void:
	points.clear()
	edit_index = -1
	_handle = -1
	_rect_frame = Transform3D.IDENTITY
	_cursor = Vector3.INF
	_guides_dirty = true
	changed.emit()
	queue_redraw()


func configure(next_style: String, next_form: String, next_height: float, next_width: float) -> void:
	if form != next_form:
		clear()
	form = next_form
	style = next_style
	height = next_height
	width = next_width
	if form != "points":
		for i in points.size():
			points[i].y = height
	changed.emit()
	queue_redraw()


func edit(index: int) -> void:
	clear()
	var row: Dictionary = _doc.surfaces[index]
	style = row.id
	form = row.form
	var pose: Transform3D = row.pose
	points = pose * row.controls
	if form == "rect": _rect_frame = pose
	if form == "strip":
		width = row.width
	height = points[0].y
	edit_index = index
	changed.emit()
	queue_redraw()


func hint() -> String:
	if edit_index >= 0: return "Потяни точку контура. Enter — применить, Esc — отменить."
	match form:
		"rect": return "Укажи первый угол." if points.is_empty() else "Укажи противоположный угол."
		"strip": return "ЛКМ — точка оси, Enter — уложить полосу, Esc — на точку назад."
		_: return "ЛКМ — точка контура. Замкни контур или нажми Enter. Esc — на точку назад."


func _add_guide(line: PackedVector3Array) -> void:
	var box := AABB(line[0], Vector3.ZERO)
	for p in line:
		box = box.expand(p)
	_guides.append({"bounds": box.grow(.7), "line": line})


func _rebuild_guides() -> void:
	_guides.clear()
	for i in _doc.surfaces.size():
		if i == edit_index: continue
		var row: Dictionary = _doc.surfaces[i]
		var pose: Transform3D = row.pose
		var boundary: PackedVector3Array = pose * row.ring
		boundary.append(boundary[0])
		_add_guide(boundary)
	for road: Dictionary in _doc.layout.pieces:
		for route: Dictionary in Layout.routes_for(road):
			if route.kind == "tunnel" or not route.has("half_width"): continue
			var axis := PackedVector3Array()
			for coord: Array in route.points:
				axis.append(Layout.point(coord))
			if axis.size() < 2: continue
			var widths: Array = route.get("widths", [])
			for side: int in [-1, 1]:
				var lip := PackedVector3Array()
				for i in axis.size():
					var direction := Paving.xz(axis[mini(i + 1, axis.size() - 1)] - axis[maxi(i - 1, 0)]).normalized()
					var half: float = widths[i] if widths.size() == axis.size() else route.half_width
					var offset := Vector3(-direction.y * half * side, Paving.DEFAULT_Y, direction.x * half * side)
					lip.append(road.pose * (axis[i] + offset))
				_add_guide(lip)
	_guides_dirty = false


func snap_point(point: Vector3, grid: float) -> Vector3:
	if _guides_dirty: _rebuild_guides()
	var query := Paving.xz(point)
	var snapped := Vector2(snappedf(point.x, grid), snappedf(point.z, grid))
	var result := snapped
	var best := clampf(grid * .45, .16, .60)
	for guide in _guides:
		if not (guide.bounds as AABB).has_point(point): continue
		var line: PackedVector3Array = guide.line
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			if absf(point.y - clampf(point.y, minf(a.y, b.y), maxf(a.y, b.y))) > .65: continue
			var p := Geometry2D.get_closest_point_to_segment(query, Paving.xz(a), Paving.xz(b))
			# Preserve a grid-aligned station along the edge where it fits.
			var station := Geometry2D.get_closest_point_to_segment(snapped, Paving.xz(a), Paving.xz(b))
			var distance := query.distance_to(p)
			if distance < best:
				best = distance
				p = station if station.distance_to(p) <= grid * .55 else p
				if p.distance_to(Paving.xz(a)) < .12: p = Paving.xz(a)
				elif p.distance_to(Paving.xz(b)) < .12: p = Paving.xz(b)
				result = p
	return Vector3(result.x, point.y, result.y)


func hover(pixel: Vector2, snap: bool, grid: float) -> void:
	var camera: Camera3D = _outline.camera
	var view_pixel := pixel * camera.get_viewport().get_visible_rect().size / size.max(Vector2.ONE)
	var y := points[_handle].y if _handle >= 0 and form == "points" else height
	var hit: Variant = Plane(Vector3.UP, y).intersects_ray(camera.project_ray_origin(view_pixel), camera.project_ray_normal(view_pixel))
	var next := Vector3.INF
	if hit is Vector3:
		next = snap_point(hit, grid) if snap else hit
	if next != _cursor or _handle >= 0:
		_cursor = next
		if _handle >= 0 and _cursor.is_finite(): points[_handle] = _cursor
	queue_redraw()


func leave() -> void:
	_cursor = Vector3.INF
	queue_redraw()


func dragging() -> bool:
	return _handle >= 0


func finish_handle(cancel: bool) -> void:
	if cancel and _handle >= 0: points[_handle] = _handle_start
	_handle = -1
	queue_redraw()


func click(pixel: Vector2, pressed: bool) -> void:
	if not pressed:
		finish_handle(false)
		return
	if edit_index >= 0:
		var distance := 12.0
		for i in points.size():
			if _outline.camera.is_position_behind(points[i]): continue
			var d := pixel.distance_to(_outline.screen(points[i]))
			if d <= distance:
				_handle = i
				_handle_start = points[i]
				distance = d
		return
	if not _cursor.is_finite(): return
	if form == "points" and points.size() >= 3 and not _outline.camera.is_position_behind(points[0]):
		if pixel.distance_to(_outline.screen(points[0])) <= 9:
			finish()
			return
	if not points.is_empty() and Paving.xz(points[-1]).distance_to(Paving.xz(_cursor)) < .01: return
	if points.size() >= Paving.MAX_POINTS:
		feedback.emit("Достигнут предел точек на одном участке.")
		return
	points.append(_cursor)
	if form == "rect" and points.size() == 2:
		if not finish(): points.resize(1)
	else:
		changed.emit()
	queue_redraw()


func _draft_record(draft: PackedVector3Array) -> Dictionary:
	if edit_index < 0 or form != "rect":
		return Paving.make(style, form, draft, width)
	var row := Paving.make(style, form, _rect_frame.affine_inverse() * draft, width)
	if not row.is_empty():
		row.pose = _rect_frame * row.pose
	return row


func finish() -> bool:
	var row := _draft_record(points)
	if row.is_empty():
		feedback.emit("Проверь размеры и контур. Граница участка должна замыкаться без самопересечений.")
		return false
	if not _doc.put_surface(row, edit_index):
		feedback.emit("Участки перекрываются на одной отметке. Подведи контур к общей кромке.")
		return false
	clear()
	return true


func back() -> bool:
	if edit_index >= 0:
		clear()
		return true
	if points.is_empty(): return false
	points.resize(points.size() - 1)
	changed.emit()
	queue_redraw()
	return true


func _screen_line(world: PackedVector3Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for p in world:
		if _outline.camera.is_position_behind(p): return PackedVector2Array()
		line.append(_outline.screen(p))
	return line


func _draw() -> void:
	if not visible or not _outline: return
	var draft := points.duplicate()
	if edit_index < 0 and _cursor.is_finite() and (draft.is_empty() or not draft[-1].is_equal_approx(_cursor)):
		draft.append(_cursor)
	var ink := Color("#8be0c3")
	var row := _draft_record(draft)
	if not row.is_empty():
		var pose: Transform3D = row.pose
		var ring := _screen_line(pose * row.ring)
		if ring.size() >= 3:
			var fill: Color = Paving.Styles.STYLES[style].color
			var indices: PackedInt32Array = row.indices
			for i in range(0, indices.size(), 3):
				draw_colored_polygon(PackedVector2Array([ring[indices[i]], ring[indices[i + 1]], ring[indices[i + 2]]]), Color(fill, .38))
			ring.append(ring[0])
			draw_polyline(ring, ink, 2, true)
	var line := _screen_line(draft)
	if line.size() >= 2 and (row.is_empty() or form == "strip"):
		draw_polyline(line, ink, 1.5, true)
	for p in line:
		draw_circle(p, 4.0, Color("#243231"), true, -1, true)
		draw_circle(p, 2.6, ink, true, -1, true)
