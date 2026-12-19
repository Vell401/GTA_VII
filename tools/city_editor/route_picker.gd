extends RefCounted

## Keep the road graph in world space while the camera moves. Only project
## samples on short stretches of road that can improve the current hit.
const CELL := 24.0
const RADIUS := 15.0
const STRETCH := 16
const GROUP := 12
const BLOCK := 16
const INDEX_MASK := 0xffffffff

var _lines: Array[PackedVector3Array] = []
var _ranges: Array[Vector3i] = []
var _bounds: Array[AABB] = []
var _groups: Array[AABB] = []
var _blocks: Array[AABB] = []
var _last_pixel := Vector2.INF
var _point := Vector3.INF
var _best := INF
var _order := -Vector3i.ONE
var _hint := Vector3i(-1, 0, 0)
var _cell := Vector2i.ZERO
var _canvas := Rect2()
var _viewport := Vector2.ZERO
var _clip_x := Vector4.ZERO
var _clip_y := Vector4.ZERO
var _clip_w := Vector4.ZERO
var _left := Plane()
var _right := Plane()
var _top := Plane()
var _bottom := Plane()


func clear() -> void:
	_hint.x = -1
	_lines = []
	_ranges.clear()
	_bounds.clear()
	_groups.clear()
	_blocks.clear()
	invalidate()


func invalidate() -> void:
	_last_pixel = Vector2.INF
	_point = Vector3.INF


func _index(lines: Array[PackedVector3Array]) -> void:
	clear()
	_lines = lines
	var ranges: Array[Vector3i] = []
	var boxes: Array[AABB] = []
	var order := PackedInt64Array()
	for id in lines.size():
		var line := lines[id]
		for start in range(0, line.size(), STRETCH):
			var end := mini(start + STRETCH, line.size())
			# A node 30 px away may win because its segment passes under the
			# cursor. Bound both neighbours, including across chunk boundaries.
			var box := AABB(line[maxi(start - 1, 0)], Vector3.ZERO)
			for i in range(start, mini(end + 1, line.size())):
				box = box.expand(line[i])
			# Sort 12 m cells in 16 × 16 tiles to keep neighbouring stretches
			# together. The low 32 bits retain the unique source index.
			var center := box.get_center()
			var x := floori(center.x / 12.0)
			var z := floori(center.z / 12.0)
			var tile := ((x >> 4) << 12) | ((z >> 4) & 0xfff)
			order.append((tile << 40) | ((x & 15) << 36) | ((z & 15) << 32) | ranges.size())
			ranges.append(Vector3i(id, start, end))
			boxes.append(box)
	order.sort()
	for key in order:
		var i := key & INDEX_MASK
		_ranges.append(ranges[i])
		_bounds.append(boxes[i])
	_merge(_bounds, _groups, GROUP)
	_merge(_groups, _blocks, BLOCK)


static func _merge(source: Array[AABB], result: Array[AABB], count: int) -> void:
	for start in range(0, source.size(), count):
		var box := source[start]
		for i in range(start + 1, mini(start + count, source.size())):
			box = box.merge(source[i])
		result.append(box)


func pick(lines: Array[PackedVector3Array], camera: Camera3D, size: Vector2, pixel: Vector2) -> Vector3:
	if not is_same(lines, _lines):
		_index(lines)
	if pixel == _last_pixel:
		return _point
	_last_pixel = pixel
	_point = Vector3.INF
	if _blocks.is_empty() or size.x <= 0.0 or size.y <= 0.0 or not pixel.is_finite():
		return _point
	_best = RADIUS * RADIUS
	_order = -Vector3i.ONE
	_cell = Vector2i((pixel / CELL).floor())
	_canvas = Rect2(Vector2.ZERO, size).grow(CELL)
	_viewport = camera.get_viewport().get_visible_rect().size
	var clip := camera.get_camera_projection() * Projection(camera.get_camera_transform().affine_inverse())
	_clip_x = Vector4(clip.x.x, clip.y.x, clip.z.x, clip.w.x)
	_clip_y = Vector4(clip.x.y, clip.y.y, clip.z.y, clip.w.y)
	_clip_w = Vector4(clip.x.w, clip.y.w, clip.z.w, clip.w.w)
	# Reproject the last winning sample to seed a tighter search. Its old
	# screen position and score are invalid after any camera change.
	if _hint.x >= 0:
		_search(camera, size, _hint)
	_window(size)
	for key in _candidates(camera, size):
		var block := key & INDEX_MASK
		if not _intersects(_blocks[block]):
			continue
		for group in range(block * BLOCK, mini((block + 1) * BLOCK, _groups.size())):
			if not _intersects(_groups[group]):
				continue
			for i in range(group * GROUP, mini((group + 1) * GROUP, _bounds.size())):
				if not _intersects(_bounds[i]):
					continue
				var before := _best
				_search(camera, size, _ranges[i])
				if _best < before:
					_window(size)
	return _point


## Above the horizon the farthest streets often project closest to the
## cursor. Visiting those first quickly narrows the search.
func _candidates(camera: Camera3D, size: Vector2) -> PackedInt64Array:
	var order := PackedInt64Array()
	var eye := camera.global_position
	for i in _blocks.size():
		if _intersects(_blocks[i]):
			var distance := eye.distance_to(_blocks[i].get_center())
			order.append((int(distance) << 32) | i)
	order.sort()
	if camera.project_ray_normal(_last_pixel * _viewport / size).y > 0.0:
		order.reverse()
	return order


## The four clip-space inequalities also work for orthographic views. Pad
## the broad phase for float rounding. Final tests use the camera's own
## projection and exactly the same order of operations as the overlay.
func _window(size: Vector2) -> void:
	var half := Vector2.ONE * (sqrt(_best) + 0.03)
	var lo := (_last_pixel - half) * 2.0 / size - Vector2.ONE
	var hi := (_last_pixel + half) * 2.0 / size - Vector2.ONE
	_left = _plane(_clip_x - _clip_w * lo.x)
	_right = _plane(_clip_w * hi.x - _clip_x)
	_top = _plane(-_clip_y - _clip_w * lo.y)
	_bottom = _plane(_clip_y + _clip_w * hi.y)


static func _plane(row: Vector4) -> Plane:
	var plane := Plane(Vector3(row.x, row.y, row.z), -row.w).normalized()
	plane.d -= 0.005
	return plane


func _intersects(box: AABB) -> bool:
	return _top.distance_to(box.get_support(_top.normal)) >= 0.0 \
			and _bottom.distance_to(box.get_support(_bottom.normal)) >= 0.0 \
			and _left.distance_to(box.get_support(_left.normal)) >= 0.0 \
			and _right.distance_to(box.get_support(_right.normal)) >= 0.0


func _screen(camera: Camera3D, size: Vector2, point: Vector3) -> Vector2:
	if camera.is_position_behind(point):
		return Vector2.INF
	return camera.unproject_position(point) * size / _viewport


func _search(camera: Camera3D, size: Vector2, span: Vector3i) -> void:
	var line := _lines[span.x]
	var start := span.y
	var end := span.z
	var current := _screen(camera, size, line[start - 1]) if start > 0 else Vector2.INF
	var next := _screen(camera, size, line[start])
	for i in range(start, end):
		var previous := current
		current = next
		next = _screen(camera, size, line[i + 1]) if i + 1 < line.size() else Vector2.INF
		if not current.is_finite() or not _canvas.has_point(current):
			continue
		var offset := Vector2i((current / CELL).floor()) - _cell
		if absi(offset.x) > 1 or absi(offset.y) > 1:
			continue
		var distance := _last_pixel.distance_squared_to(current)
		if distance * 0.001 > _best:
			continue
		var cost := distance
		if previous.is_finite():
			var p := Geometry2D.get_closest_point_to_segment(_last_pixel, current, previous)
			cost = minf(cost, _last_pixel.distance_squared_to(p))
		if next.is_finite():
			var p := Geometry2D.get_closest_point_to_segment(_last_pixel, current, next)
			cost = minf(cost, _last_pixel.distance_squared_to(p))
		cost += distance * 0.001
		if cost > _best:
			continue
		# Preserve the old grid's x, y, line and vertex order on exact ties,
		# even when the previous winner or a different block was tested first.
		var order := Vector3i((offset.x + 1) * 3 + offset.y + 1, span.x, i)
		if cost == _best and order >= _order:
			continue
		_best = cost
		_order = order
		_point = line[i]
		_hint = Vector3i(span.x, i, i + 1)
