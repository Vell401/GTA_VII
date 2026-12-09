extends Control

const Parts := preload("res://scripts/roads/road_parts.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const INK := Color("#172529")
const CLEAR := Color("#82e9ce")
const PENDING := Color("#9fcbe2")
const BLOCKED := Color("#ff8b79")
const HANDLE := Color("#ffd086")
const MUTED := Color("#90a1a5")
const PICK_RADIUS := 11.0

var camera: Camera3D
var stage: Node3D
var ports: Array[Dictionary] = []
var accepts_port: Callable
var hovered := -1
var guides := PackedVector3Array()
var tint := CLEAR
var _mesh_root: Node3D
var _fixed: Node3D
var _fixed_id := ""
var _strip: MeshInstance3D
var _material := StandardMaterial3D.new()
var _paths: Array[PackedVector3Array] = []
var _tips := PackedVector3Array()
var _path_pose := Transform3D.IDENTITY
var _near_plane := Plane()


func setup(stage_node: Node3D, view: Camera3D, canvas: Control, port_filter: Callable) -> void:
	stage = stage_node
	camera = view
	accepts_port = port_filter
	name = "RoadOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	canvas.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mesh_root = Node3D.new()
	_mesh_root.name = "RoadPreview"
	stage.add_child(_mesh_root)
	_strip = MeshInstance3D.new()
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_root.add_child(_strip)
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_strip.material_override = _material
	set_tint(CLEAR)
	clear_preview()


func _exit_tree() -> void:
	if is_instance_valid(_mesh_root) and not _mesh_root.is_queued_for_deletion():
		_mesh_root.queue_free()


func set_tint(color: Color) -> void:
	tint = color
	_material.albedo_color = Color(color, .32)
	queue_redraw()


func clear_preview() -> void:
	_mesh_root.hide()
	_strip.hide()
	if is_instance_valid(_fixed):
		_fixed.hide()
	_paths.clear()
	_tips.clear()
	guides.clear()
	hovered = -1
	queue_redraw()


func show_section(id: String, pose: Transform3D) -> void:
	if id != _fixed_id:
		if is_instance_valid(_fixed):
			_fixed.free()
		_fixed = Node3D.new()
		_mesh_root.add_child(_fixed)
		_fixed_id = id
		# Copy render instances only. The cursor preview never takes part in picking,
		# collision, lighting or the document's saved scene.
		var source := Layout.instantiate_piece(id)
		_copy_meshes(source, _fixed, Transform3D.IDENTITY)
		source.free()
	Layout.Foundations.apply(_fixed, id, pose.origin.y, _material)
	_mesh_root.transform = pose
	_mesh_root.show()
	_strip.hide()
	_fixed.show()
	_path_pose = pose
	for route: Dictionary in Parts.PARTS[id].get("routes", []):
		var trace := PackedVector3Array()
		for p: Array in route.points:
			trace.append(Layout.point(p))
		_paths.append(trace)
	for port: Dictionary in Parts.PARTS[id].ports:
		_tips.append(Layout.point(port.at))


func _copy_meshes(node: Node, target: Node3D, pose: Transform3D) -> void:
	if node is MeshInstance3D and node.mesh:
		var copy := MeshInstance3D.new()
		copy.mesh = node.mesh
		copy.transform = pose
		copy.material_override = _material
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		target.add_child(copy)
	for child in node.get_children():
		_copy_meshes(child, target, pose * child.transform if child is Node3D else pose)


func show_curve(curve: RoadCurve, start: Vector3) -> void:
	if not curve.sampled or curve.length <= 0.0:
		return
	var limits: Array = Parts.PARTS[curve.template_id].bounds
	var left: float = -limits[1][2] if curve.backwards else limits[0][2]
	var right: float = -limits[0][2] if curve.backwards else limits[1][2]
	var edge_left := PackedVector3Array()
	var edge_right := PackedVector3Array()
	var centre := PackedVector3Array()
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count := clampi(ceili(curve.length / 2.5), 4, 320)
	for i in range(count + 1):
		var section := curve.frame_at(curve.length * i / count)
		var p := section.origin + Vector3.UP * .12
		centre.append(p)
		edge_left.append(p + section.basis.z * left)
		edge_right.append(p + section.basis.z * right)
		mesh.surface_add_vertex(edge_left[-1])
		mesh.surface_add_vertex(edge_right[-1])
	mesh.surface_end()
	_path_pose = Transform3D(Basis.IDENTITY, start)
	_mesh_root.transform = _path_pose
	_strip.mesh = mesh
	_mesh_root.show()
	_strip.show()
	_paths.append(edge_left)
	_paths.append(edge_right)
	_paths.append(centre)


## Both a full-window camera and a SubViewport embedded in a panel are supported.
func screen_at(point: Vector3) -> Vector2:
	var pixel := camera.unproject_position(stage.to_global(point))
	if camera.get_viewport() == get_viewport():
		return get_global_transform_with_canvas().affine_inverse() * pixel
	return pixel * size / camera.get_viewport().get_visible_rect().size.max(Vector2.ONE)


func viewport_at(local: Vector2) -> Vector2:
	if camera.get_viewport() == get_viewport():
		return get_global_transform_with_canvas() * local
	return local * camera.get_viewport().get_visible_rect().size / size.max(Vector2.ONE)


func pick_port(pos: Vector2) -> int:
	var nearest := -1
	var limit := PICK_RADIUS * PICK_RADIUS
	var depth := INF
	for i in ports.size():
		var point: Vector3 = ports[i].pose.origin
		var world := stage.to_global(point)
		if not camera.is_position_in_frustum(world):
			continue
		var pixel := screen_at(point)
		if not Rect2(Vector2.ZERO, size).has_point(pixel):
			continue
		var d := pixel.distance_squared_to(pos)
		var eye_distance := camera.global_position.distance_squared_to(world)
		if d < limit or (is_equal_approx(d, limit) and eye_distance < depth):
			nearest = i
			limit = d
			depth = eye_distance
	return nearest


func _draw() -> void:
	if not is_instance_valid(camera) or not camera.is_inside_tree() or not is_instance_valid(stage):
		return
	_near_plane = camera.get_frustum()[0]
	for path in _paths:
		_draw_trace(path)
	for p in _tips:
		var at := _path_pose * p
		if camera.is_position_in_frustum(stage.to_global(at)):
			draw_circle(screen_at(at), 3.1, tint, false, 1.4, true)
	for i in guides.size():
		var at := guides[i]
		if i:
			_world_line(guides[i - 1], at, HANDLE, 1.3, true)
		if camera.is_position_in_frustum(stage.to_global(at)):
			var pixel := screen_at(at)
			draw_circle(pixel, 4.5, INK, true, -1, true)
			draw_circle(pixel, 3.3, HANDLE, false, 1.7, true)
	for i in ports.size():
		if i != hovered:
			_draw_port(i)
	if hovered >= 0 and hovered < ports.size():
		_draw_port(hovered)


func _draw_trace(path: PackedVector3Array) -> void:
	if path.size() < 2:
		return
	var projected := PackedVector2Array()
	for p in path:
		var at := _path_pose * p
		if _near_plane.is_point_over(stage.to_global(at)):
			# Only a path crossing the camera plane needs individual clipped edges.
			for i in range(1, path.size()):
				_world_line(_path_pose * path[i - 1], _path_pose * path[i], Color(tint, .93), 1.6)
			return
		projected.append(screen_at(at))
	draw_polyline(projected, Color(tint, .93), 1.6, true)


func _draw_port(index: int) -> void:
	var port := ports[index]
	var pose: Transform3D = port.pose
	if not camera.is_position_in_frustum(stage.to_global(pose.origin)):
		return
	var p := screen_at(pose.origin)
	if not Rect2(Vector2.ZERO, size).grow(15.0).has_point(p):
		return
	var active := index == hovered
	var compatible: bool = accepts_port.call(port)
	var color := (HANDLE if compatible else BLOCKED) if active else (CLEAR if compatible else MUTED)
	var radius := 7.0 if active else 4.7
	var tip := pose.origin + pose.basis.x
	if not camera.is_position_behind(stage.to_global(tip)):
		var end := p + p.direction_to(screen_at(tip)) * (radius + 7.0)
		draw_line(p, end, INK, 3.4, true)
		draw_line(p, end, color, 1.6, true)
	draw_circle(p, radius + 1.2, INK, true, -1, true)
	draw_circle(p, radius, color, false, 1.9, true)
	if active:
		draw_circle(p, 2.0, color, true, -1, true)


func _world_line(a: Vector3, b: Vector3, color: Color, width: float, dashed := false) -> void:
	# Clip the segment before perspective division. This also keeps construction
	# dashes finite when a long alignment runs past a low, oblique camera.
	var world_a := stage.to_global(a)
	var world_b := stage.to_global(b)
	var behind_a := _near_plane.is_point_over(world_a)
	var behind_b := _near_plane.is_point_over(world_b)
	if behind_a and behind_b:
		return
	if behind_a != behind_b:
		var cut: Variant = _near_plane.intersects_segment(world_a, world_b)
		if not cut is Vector3:
			return
		if behind_a:
			a = stage.to_local(cut)
		else:
			b = stage.to_local(cut)
	var first := screen_at(a)
	var last := screen_at(b)
	if not first.is_finite() or not last.is_finite():
		return
	if dashed:
		var delta := last - first
		var enter := 0.0
		var exit := 1.0
		for axis in 2:
			if is_zero_approx(delta[axis]):
				if first[axis] < 0 or first[axis] > size[axis]:
					return
				continue
			var u := -first[axis] / delta[axis]
			var v := (size[axis] - first[axis]) / delta[axis]
			enter = maxf(enter, minf(u, v))
			exit = minf(exit, maxf(u, v))
		if exit > enter:
			draw_dashed_line(first + delta * enter, first + delta * exit, color, width, 6.0, true)
	elif first.distance_squared_to(last) > .01:
		draw_line(first, last, color, width, true)
