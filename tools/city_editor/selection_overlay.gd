extends Control

const GOLD := Color("#edbf78")
const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
const COLORS := [Color("#eb9589"), Color("#91d8a2"), Color("#89b9e8")]
const EDGES := [[0,1],[0,2],[0,4],[1,3],[1,5],[2,3],[2,6],[3,7],[4,5],[4,6],[5,7],[6,7]]
var camera: Camera3D
var selected: Node3D
var bounds := AABB()
var mode := "select"
var reticle := false
var show_selection := true


func setup(cam: Camera3D) -> void:
	camera = cam
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func screen(p: Vector3) -> Vector2:
	return camera.unproject_position(p) * size / camera.get_viewport().get_visible_rect().size


func gizmo_origin() -> Vector3:
	if mode == "rotate":
		return selected.global_position
	return selected.global_transform * Vector3(bounds.get_center().x, bounds.position.y + minf(bounds.size.y * .45, 2.3), bounds.get_center().z)


func axis_size() -> float:
	var distance := -camera.to_local(gizmo_origin()).z
	return clampf(distance * 2.0 * tan(deg_to_rad(camera.fov * .5)) * 73.0 / maxf(size.y, 1), .18, 240)


func axis_at(pos: Vector2) -> int:
	if mode != "move" or not is_instance_valid(selected) or camera.is_position_behind(gizmo_origin()):
		return -1
	var origin := gizmo_origin()
	var start := screen(origin)
	var best := -1
	var distance := 9.0
	for i in 3:
		var tip := screen(origin + AXES[i] * axis_size())
		if tip.distance_to(start) < 12:
			continue
		var p := Geometry2D.get_closest_point_to_segment(pos, start.lerp(tip,.2), tip)
		if p.distance_to(pos) < distance:
			distance = p.distance_to(pos)
			best = i
	return best


func ring_at(pos: Vector2) -> bool:
	if mode != "rotate" or not is_instance_valid(selected) or camera.is_position_behind(gizmo_origin()):
		return false
	var origin := gizmo_origin()
	var radius := axis_size()
	var last := origin + Vector3.RIGHT * radius
	for i in range(1, 49):
		var p := origin + Vector3(cos(i * TAU / 48), 0, sin(i * TAU / 48)) * radius
		if not camera.is_position_behind(last) and not camera.is_position_behind(p):
			if pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, screen(last), screen(p))) < 9:
				return true
		last = p
	return false


func _draw() -> void:
	if reticle:
		draw_circle(size * .5, 2.5, Color("#162127"), true, -1, true)
		draw_circle(size * .5, 1.4, Color.WHITE, true, -1, true)
	if not show_selection or not camera or not is_instance_valid(selected) or not selected.is_inside_tree():
		return
	if selected.has_meta(&"trail_axis"):
		var axis: PackedVector3Array = selected.global_transform * selected.get_meta(&"trail_axis")
		for i in range(1, axis.size()): _selection_line(axis[i - 1], axis[i], 2.4)
	else:
		var points := PackedVector3Array()
		for i in 8: points.append(selected.global_transform * bounds.get_endpoint(i))
		for edge: Array in EDGES: _selection_line(points[edge[0]], points[edge[1]], 1.25)
	if mode not in ["move","rotate"]:
		return
	var origin := gizmo_origin()
	if camera.is_position_behind(origin):
		return
	var anchor := screen(origin)
	var length := axis_size()
	if mode == "move":
		for i in 3:
			var tip := screen(origin + AXES[i] * length)
			var d := anchor.direction_to(tip)
			draw_line(anchor,tip,Color("#263136"),4.0,true)
			draw_line(anchor,tip,COLORS[i],2.2,true)
			if tip.distance_to(anchor) > 10:
				draw_primitive(PackedVector2Array([tip,tip-d*8+d.orthogonal()*3.5,tip-d*8-d.orthogonal()*3.5]),PackedColorArray([COLORS[i]]),PackedVector2Array())
	else:
		var ring := PackedVector2Array()
		for i in 65:
			var at := origin + Vector3(cos(i * TAU / 64),0,sin(i * TAU / 64)) * length
			if camera.is_position_behind(at):
				return
			ring.append(screen(at))
		draw_polyline(ring,GOLD,2.1,true)
	draw_circle(anchor,3.8,Color("#faf1d9"),true,-1,true)


func _selection_line(a: Vector3, b: Vector3, thickness: float) -> void:
	# Clip at the near plane when the camera is inside a bounds box or above a trail.
	var da := -camera.to_local(a).z - camera.near * 1.01
	var db := -camera.to_local(b).z - camera.near * 1.01
	if maxf(da, db) <= 0: return
	if minf(da, db) <= 0:
		var hit := a.lerp(b, da / (da - db))
		if da <= 0: a = hit
		else: b = hit
	draw_line(screen(a), screen(b), Color(GOLD,.79), thickness, true)
