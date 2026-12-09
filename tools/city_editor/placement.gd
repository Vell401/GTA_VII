extends RefCounted

const Document := preload("res://tools/city_editor/document.gd")
const Outline := preload("res://tools/city_editor/selection_overlay.gd")
const RoadTool := preload("res://tools/city_editor/road_tool.gd")
const PavingTool := preload("res://tools/city_editor/paving_tool.gd")
signal feedback(message: String)
signal focus_requested

var doc: Document
var stage: Node3D
var camera: Camera3D
var overlay: Outline
var road: RoadTool
var paving: PavingTool
var mode := "select"
var asset := ""
var snap := true
var grid_step := 1.0
var _ghost: Node3D
var _tint := StandardMaterial3D.new()
var _yaw := 0.0
var _drag := {}
var _placed_at := Vector2.INF
var _placed_view := Transform3D.IDENTITY


func setup(document: Document, world: Node3D, cam: Camera3D, outline: Outline, roads: RoadTool) -> void:
	doc = document
	stage = world
	camera = cam
	overlay = outline
	road = roads
	paving = PavingTool.new()
	overlay.add_child(paving)
	paving.setup(doc, overlay)
	paving.feedback.connect(func(message: String) -> void: feedback.emit(message))
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.albedo_color = Color(.46, .92, .78, .43)


func choose(id: String) -> void:
	if asset != id:
		clear_ghost()
		_yaw = 0.0
	asset = id
	set_mode("place")


func set_mode(id: String) -> void:
	finish_drag(false)
	mode = id
	paving.set_active(mode == "pave")
	_placed_at = Vector2.INF
	overlay.mode = mode
	overlay.queue_redraw()
	var is_road: bool = mode == "place" and doc.catalog.entry(asset).get("kind") == "road"
	if mode == "curve":
		road.set_curve(road.profile)
	elif is_road:
		road.select_part(asset)
	else:
		road.set_tool(false)
	if mode != "place" or is_road or asset.is_empty():
		clear_ghost()
	elif not is_instance_valid(_ghost):
		_ghost = doc.catalog.instantiate_object(asset)
		if _ghost:
			_ghost.name = "ObjectPreview"
			_prepare_ghost(_ghost)
			_ghost.hide()
			stage.add_child(_ghost)


func _prepare_ghost(node: Node) -> void:
	if node is CollisionObject3D:
		node.collision_layer = 0
		node.collision_mask = 0
	if node is GeometryInstance3D:
		node.material_override = _tint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is Light3D:
		node.visible = false
	for group: StringName in node.get_groups():
		if group in [&"road_kit_lamp", &"road_kit_day_lamp"]:
			node.remove_from_group(group)
	for child in node.get_children():
		_prepare_ghost(child)


func clear_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.free()
	_ghost = null


func _pixel(cursor: Vector2) -> Vector2:
	return cursor * camera.get_viewport().get_visible_rect().size / overlay.size.max(Vector2.ONE)


func hit(cursor: Vector2, mask: int) -> Dictionary:
	var pixel := _pixel(cursor)
	var origin := camera.project_ray_origin(pixel)
	var target := origin + camera.project_ray_normal(pixel) * camera.far
	var query := PhysicsRayQueryParameters3D.create(origin, target, mask)
	return stage.get_world_3d().direct_space_state.intersect_ray(query)


func surface(cursor: Vector2) -> Vector3:
	var result := hit(cursor, 1)
	if result.is_empty():
		return Vector3.INF
	return _hit_position(result)


func _hit_position(result: Dictionary) -> Vector3:
	var point: Vector3 = result.position
	if result.collider.has_meta("editor_ground"):
		point.y = 0.0
	return point


func _snapped(point: Vector3) -> Vector3:
	if not snap:
		return point
	return Vector3(snappedf(point.x, grid_step), point.y, snappedf(point.z, grid_step))


func _object_position(cursor: Vector2) -> Vector3:
	var result := hit(cursor, 1)
	if result.is_empty(): return Vector3.INF
	var point := _hit_position(result)
	var snapped := _snapped(point)
	if point.is_equal_approx(snapped) or result.normal.y < .35:
		return snapped
	# After horizontal snapping, find the actual sidewalk, sloping ground or deck at the new X/Z.
	var reach := clampf(point.distance_to(snapped) + .4, .45, 10)
	var ray := PhysicsRayQueryParameters3D.create(snapped + Vector3.UP * reach, snapped - Vector3.UP * reach, 1)
	var floor_hit := stage.get_world_3d().direct_space_state.intersect_ray(ray)
	return _hit_position(floor_hit) if not floor_hit.is_empty() else Vector3.INF


func hover(cursor: Vector2) -> void:
	if not _drag.is_empty():
		_update_drag(cursor)
	elif mode == "pave":
		paving.hover(cursor, snap, grid_step)
	elif road.active:
		road.move(surface(cursor), cursor)
	elif is_instance_valid(_ghost):
		if _placed_at.is_finite() and cursor.distance_squared_to(_placed_at) < 4.0:
			var pose := camera.global_transform
			if pose.origin.distance_squared_to(_placed_view.origin) < .0016 and pose.basis.z.dot(_placed_view.basis.z) > .999995:
				_ghost.hide()
				return
		_placed_at = Vector2.INF
		var point := _object_position(cursor)
		_ghost.visible = point.is_finite()
		if _ghost.visible:
			_ghost.position = point
			_ghost.rotation.y = deg_to_rad(_yaw)


func leave() -> void:
	if mode == "pave": paving.leave()
	if is_instance_valid(_ghost):
		_ghost.hide()
	road.leave()


func click(cursor: Vector2, pressed: bool, twice := false) -> void:
	if mode == "pave":
		paving.hover(cursor, snap, grid_step)
		paving.click(cursor, pressed)
		return
	if not pressed:
		if not _drag.is_empty():
			_update_drag(cursor)
			finish_drag(true)
		return
	if road.active:
		road.drop(surface(cursor), cursor)
		return
	if mode == "place":
		if is_instance_valid(_ghost):
			hover(cursor)
			if _ghost.visible and doc.add_object(asset, _ghost.position, _yaw) >= 0:
				_placed_at = cursor
				_placed_view = camera.global_transform
				_ghost.hide()
		return
	var axis := overlay.axis_at(cursor)
	var gizmo := axis >= 0 or (mode == "rotate" and overlay.ring_at(cursor))
	if not gizmo:
		var result := hit(cursor, 1 | Document.Catalog.PICK_LAYER)
		var picked := doc.identify_node(result.get("collider"))
		if picked.is_empty():
			doc.clear_selection()
			return
		doc.select(picked.kind, picked.index)
	if twice and mode == "select":
		focus_requested.emit()
	elif mode in ["move", "rotate"] and not doc.selection.is_empty():
		_begin_drag(cursor, axis)


func rotate_piece() -> void:
	if mode == "pave": return
	if road.active:
		road.rotate()
	elif is_instance_valid(_ghost):
		_placed_at = Vector2.INF
		_yaw = wrapf(_yaw + 15.0, -180.0, 180.0)
		_ghost.rotation.y = deg_to_rad(_yaw)
	elif not doc.selection.is_empty():
		var s := doc.selection
		var item := doc.entry(s.kind, s.index)
		doc.set_transform(s.kind, s.index, item.position, item.yaw + 15.0)


func _plane_hit(cursor: Vector2, height: float) -> Variant:
	var pixel := _pixel(cursor)
	return Plane(Vector3.UP, height).intersects_ray(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))


func _begin_drag(cursor: Vector2, axis: int) -> void:
	var s := doc.selection
	var item := doc.entry(s.kind, s.index)
	var node := doc.node_for(s.kind, s.index)
	_drag = {"kind": s.kind, "index": s.index, "node": node, "initial": node.transform,
			"position": item.position, "yaw": item.yaw, "cursor": cursor, "axis": axis,
			"plane": _plane_hit(cursor, item.position.y), "next": item.position, "angle": item.yaw}
	if axis >= 0:
		var origin := overlay.gizmo_origin()
		var length := overlay.axis_size()
		var delta := overlay.screen(origin + Outline.AXES[axis] * length) - overlay.screen(origin)
		_drag.axis_rate = delta * length / maxf(delta.length_squared(), .001)


func _update_drag(cursor: Vector2) -> void:
	if not is_instance_valid(_drag.node):
		_drag.clear()
		return
	var delta: Vector2 = cursor - _drag.cursor
	if delta.length_squared() < 4 and _drag.next == _drag.position and _drag.angle == _drag.yaw:
		return
	var position: Vector3 = _drag.position
	var yaw: float = _drag.yaw
	if mode == "rotate":
		var point: Variant = _plane_hit(cursor, position.y)
		if point is Vector3 and _drag.plane is Vector3 and position.distance_to(_drag.plane) > .5:
			var start: Vector3 = _drag.plane - position
			yaw += rad_to_deg(start.signed_angle_to(point - position, Vector3.UP))
		else:
			yaw += delta.x * .55
		if Input.is_key_pressed(KEY_SHIFT):
			yaw = snappedf(yaw, 15)
	elif _drag.axis >= 0:
		var displacement := delta.dot(_drag.axis_rate)
		if snap:
			displacement = snappedf(displacement, grid_step)
		position += Outline.AXES[_drag.axis] * displacement
	else:
		var point: Variant = _plane_hit(cursor, position.y)
		if point is Vector3 and _drag.plane is Vector3:
			var offset: Vector3 = point - _drag.plane
			position += _snapped(offset)
	var node: Node3D = _drag.node
	node.position = position
	node.rotation.y = deg_to_rad(yaw)
	_drag.next = position
	_drag.angle = yaw
	overlay.queue_redraw()


func is_dragging() -> bool:
	return not _drag.is_empty() or (is_instance_valid(paving) and paving.dragging())


func finish_drag(commit: bool) -> void:
	if is_instance_valid(paving) and paving.dragging():
		paving.finish_handle(not commit)
	if _drag.is_empty():
		return
	var edit := _drag
	_drag = {}
	if not is_instance_valid(edit.node):
		return
	edit.node.transform = edit.initial
	if commit and not doc.set_transform(edit.kind, edit.index, edit.next, edit.angle):
		feedback.emit("Не удалось применить положение объекта.")
	overlay.queue_redraw()
