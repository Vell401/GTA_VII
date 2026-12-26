extends Control

const Paving := preload("res://scripts/world/paving_patch.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Outline := preload("res://tools/city_editor/selection_overlay.gd")
const SnapGrid := preload("res://tools/city_editor/snap_grid.gd")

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
var _patches: SnapGrid
var _streets: SnapGrid
var _curbs: Dictionary[Transform3D, Dictionary] = {}
var _surface_revision := -1
var _road_revision := -1
var _brushing := false
var _swept := false
var _over_lawn := false
var _stroke_start := 0


func setup(document: Document, outline: Outline) -> void:
	_doc = document
	_outline = outline
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	_doc.changed.connect(func() -> void:
		_sync_guides()
		if edit_index >= 0: clear())
	_sync_guides()


func set_active(on: bool) -> void:
	if on == visible: return
	visible = on
	clear()


func clear() -> void:
	points.clear()
	edit_index = -1
	_handle = -1
	_brushing = false
	_swept = false
	_rect_frame = Transform3D.IDENTITY
	_cursor = Vector3.INF
	changed.emit()
	queue_redraw()


func configure(next_style: String, next_form: String, next_height: float, next_width: float) -> void:
	if next_style == Paving.Styles.TRAIL: next_form = "strip"
	if form != next_form or (style != next_style and Paving.Styles.TRAIL in [style, next_style]):
		clear()
	form = next_form
	style = next_style
	height = next_height
	width = next_width
	if form != "points" and style != Paving.Styles.TRAIL:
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
	if style == Paving.Styles.TRAIL:
		return "Проведи по газону с зажатой ЛКМ. Можно также указать точки и нажать Enter."
	match form:
		"rect": return "Укажи первый угол." if points.is_empty() else "Укажи противоположный угол."
		"strip": return "ЛКМ — точка оси, Enter — уложить полосу, Esc — на точку назад."
		_: return "ЛКМ — точка контура. Замкни контур или нажми Enter. Esc — на точку назад."


func _guide(line: PackedVector3Array, patch := -1) -> Dictionary:
	var box := AABB(line[0], Vector3.ZERO)
	for p in line:
		box = box.expand(p)
	return {"bounds": box.grow(.7), "line": line, "patch": patch}


func _sync_guides() -> void:
	if _surface_revision != _doc.surface_revision:
		var edit := _doc.surface_change
		if _surface_revision < 0 or _surface_revision + 1 != _doc.surface_revision \
				or edit.is_empty() or not _update_patch(edit):
			_rebuild_patches()
		_surface_revision = _doc.surface_revision
	if _road_revision != _doc.road_revision:
		_rebuild_streets()
		_road_revision = _doc.road_revision


func _rebuild_patches() -> void:
	_patches = SnapGrid.new()
	for i in _doc.surfaces.size():
		_add_patch(i)


func _add_patch(index: int, ordered := false) -> void:
	var row := _doc.surfaces[index]
	if row.id == Paving.Styles.TRAIL:
		return
	var boundary: PackedVector3Array = row.pose * row.ring
	boundary.append(boundary[0])
	var guide := _guide(boundary, index)
	_patches.insert(guide, guide.bounds, _earlier if ordered else Callable())


static func _earlier(a: Dictionary, b: Dictionary) -> bool:
	return a.patch < b.patch


func _update_patch(edit: Dictionary) -> bool:
	var index: int = edit.index
	var before: Dictionary = edit.before
	# A middle insertion/deletion renumbers every later guide.
	if edit.removed and index != _doc.surfaces.size():
		return false
	if before.is_empty() and index != _doc.surfaces.size() - 1:
		return false
	if not before.is_empty() and before.id != Paving.Styles.TRAIL:
		if not edit.removed:
			var after := _doc.surfaces[index]
			if after.id != Paving.Styles.TRAIL and before.pose == after.pose and before.ring == after.ring:
				return true
		# The old first vertex is inside its padded guide, even for a concave outline.
		var previous := {}
		for guide in _patches.near(before.pose * before.ring[0]):
			if guide.patch == index:
				previous = guide
				break
		if previous.is_empty() or not _patches.remove(previous, previous.bounds):
			return false
	if not edit.removed:
		_add_patch(index, index < _doc.surfaces.size() - 1)
	return true


func _rebuild_streets() -> void:
	_streets = SnapGrid.new()
	var previous := _curbs
	_curbs = {}
	for road: Dictionary in _doc.layout.pieces:
		# Document replaces an edited row. Reuse unchanged kerbs even
		# if another section was inserted or removed before this one.
		var cached: Dictionary = previous.get(road.pose, {})
		if not is_same(cached.get("road"), road):
			cached = {"road": road, "guides": _road_guides(road)}
		_curbs[road.pose] = cached
		for guide: Dictionary in cached.guides:
			_streets.insert(guide, guide.bounds)


func _road_guides(road: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for route: Dictionary in Layout.routes_for(road):
		if route.kind == "tunnel" or not route.has("half_width"): continue
		var axis := PackedVector3Array()
		for coord: Array in route.points:
			axis.append(Layout.point(coord))
		if axis.size() < 2: continue
		for side: int in [-1, 1]:
			var widths: Array = Layout.side_widths(route, side)
			var lip := PackedVector3Array()
			for i in axis.size():
				var direction := Paving.xz(axis[mini(i + 1, axis.size() - 1)] - axis[maxi(i - 1, 0)]).normalized()
				var half: float = widths[i] if widths.size() == axis.size() else route.half_width
				var offset := Vector3(-direction.y * half * side, Paving.DEFAULT_Y, direction.x * half * side)
				lip.append(road.pose * (axis[i] + offset))
			result.append(_guide(lip))
	return result


func snap_point(point: Vector3, grid: float) -> Vector3:
	var query := Paving.xz(point)
	var snapped := Vector2(snappedf(point.x, grid), snappedf(point.z, grid))
	var result := snapped
	var best := clampf(grid * .45, .16, .60)
	for guide in _patches.near(point) + _streets.near(point):
		if edit_index >= 0 and guide.patch == edit_index: continue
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


func hover(pixel: Vector2, snap: bool, grid: float, brush_position := Vector3.INF, on_lawn := false) -> void:
	if style == Paving.Styles.TRAIL:
		_over_lawn = on_lawn
		_cursor = brush_position
		if _cursor.is_finite():
			if _handle >= 0: points[_handle] = _cursor
			elif _brushing and not points.is_empty() and Paving.xz(points[-1]).distance_to(Paving.xz(_cursor)) >= clampf(width * .20, .14, .45):
				_swept = true
				_sample_stroke(_cursor)
		queue_redraw()
		return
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
	return _handle >= 0 or _brushing


func finish_handle(cancel: bool) -> void:
	if _brushing:
		_brushing = false
		if cancel:
			points.resize(_stroke_start)
			changed.emit()
		elif _swept:
			if _cursor.is_finite(): _sample_stroke(_cursor)
			finish()
		_swept = false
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
	if style == Paving.Styles.TRAIL:
		if points.is_empty() and not _over_lawn:
			feedback.emit("Начни тропу на городском или клеверном газоне.")
			return
		if points.size() >= Paving.MAX_POINTS:
			feedback.emit("Достигнут предел точек. Нажми Enter, чтобы завершить тропу.")
			return
		_stroke_start = points.size()
		_brushing = true
		_swept = false
		if points.is_empty() or Paving.xz(points[-1]).distance_to(Paving.xz(_cursor)) > .01:
			points.append(_cursor)
		changed.emit()
		queue_redraw()
		return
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


func _sample_stroke(at: Vector3) -> void:
	if points[-1].distance_squared_to(at) <= .0001: return
	# Collapse tiny deviations while keeping the fixed points of earlier clicks.
	if points.size() > _stroke_start + 1:
		var a := points[-2]
		var b := points[-1]
		var near := Geometry3D.get_closest_point_to_segment(b, a, at)
		if near.distance_to(b) < clampf(width * .055, .025, .09) and (b - a).dot(at - b) >= 0:
			points[-1] = at
			return
	if points.size() < Paving.MAX_POINTS:
		points.append(at)
		changed.emit()
	elif _stroke_start < points.size() - 2:
		# Keep responding at the tip of a long stroke. Merge its least distinct bend.
		var merge := _stroke_start + 1
		var best := INF
		for i in range(merge, points.size() - 1):
			var q := Geometry3D.get_closest_point_to_segment(points[i], points[i - 1], points[i + 1])
			var error := q.distance_squared_to(points[i])
			if error < best:
				best = error
				merge = i
		points.remove_at(merge)
		points.append(at)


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
		feedback.emit("Задай хотя бы две разные точки тропы." if style == Paving.Styles.TRAIL else
				"Проверь размеры и контур. Граница участка должна замыкаться без самопересечений.")
		return false
	if not _doc.put_surface(row, edit_index):
		feedback.emit("Участки перекрываются на одной отметке. Подведи контур к общей кромке.")
		return false
	clear()
	return true


func back() -> bool:
	if _brushing:
		finish_handle(true)
		return true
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
	if style == Paving.Styles.TRAIL:
		_draw_trail(draft)
		return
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


func _draw_trail(axis: PackedVector3Array) -> void:
	var radius := width * .5
	var fill := Color("#b99866a8")
	for i in range(1, axis.size()):
		var d := axis[i] - axis[i - 1]
		var side := Vector3(-d.z, 0, d.x).normalized() * radius
		if side.is_zero_approx(): continue
		var quad := _screen_line(PackedVector3Array([axis[i - 1] + side, axis[i] + side,
				axis[i] - side, axis[i - 1] - side]))
		if quad.size() == 4: draw_colored_polygon(quad, fill)
	var line := _screen_line(axis)
	if line.size() >= 2: draw_polyline(line, Color("#f0d7b0"), 1.5, true)
	if edit_index >= 0:
		for p in line: draw_circle(p, 3.5, Color("#f0d7b0"))
	if _cursor.is_finite():
		var circle := PackedVector3Array()
		for j in 25:
			var angle := TAU * j / 24.0
			circle.append(_cursor + Vector3(cos(angle), 0, sin(angle)) * radius)
		var lip := _screen_line(circle)
		if lip.size() >= 2: draw_polyline(lip, Color.WHITE if _over_lawn else Color.GRAY, 1.5, true)
