extends Control

var camera: Camera3D
var ports: Array[Dictionary] = []
var selected := -1
var show_ports := true
var ribbon := PackedVector3Array()
var centre := PackedVector3Array()
var guides := PackedVector3Array()
var curve_valid := true


func screen_point(world: Vector3) -> Vector2:
	return camera.unproject_position(world) * size / camera.get_viewport().get_visible_rect().size


func viewport_point(local: Vector2) -> Vector2:
	return local * camera.get_viewport().get_visible_rect().size / size.max(Vector2.ONE)


func _draw() -> void:
	if not is_instance_valid(camera):
		return
	var color := Color("#9ae4cc") if curve_valid else Color("#ff906e")
	if ribbon.size() >= 4:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for i in range(0, ribbon.size(), 2):
			left.append(screen_point(ribbon[i]))
			right.append(screen_point(ribbon[i + 1]))
		for i in range(1, left.size()):
			# The inner edge can fold while the cursor is still inside a tight bend.
			# Individual triangles also work when a segment is seen exactly edge-on.
			for tri: PackedVector2Array in [PackedVector2Array([left[i - 1], left[i], right[i]]),
					PackedVector2Array([left[i - 1], right[i], right[i - 1]])]:
				if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > .02:
					draw_primitive(tri, PackedColorArray([Color(color, .32)]), PackedVector2Array())
		draw_polyline(left, color, 1.8, true)
		draw_polyline(right, color, 1.8, true)
	if centre.size() >= 2:
		var line := PackedVector2Array()
		for p in centre:
			line.append(screen_point(p))
		draw_polyline(line, color, 1.2, true)
	for i in guides.size():
		var here := screen_point(guides[i])
		if i > 0:
			draw_dashed_line(screen_point(guides[i - 1]), here, Color("#f3cf96"), 1.4, 6, true)
		draw_circle(here, 4.0, Color("#ffcc7c"), true, -1, true)
	if not show_ports:
		return
	for i in ports.size():
		var pose: Transform3D = ports[i].pose
		var target := pose.origin + Vector3.UP * .25
		if camera.is_position_behind(target):
			continue
		var p := screen_point(target)
		var direction := (screen_point(target + pose.basis.x) - p).normalized()
		var active := i == selected
		var tint := Color("#ffc66b") if active else Color("#b0e8d9")
		var radius := 7.0 if active else 5.0
		draw_line(p, p + direction * (radius + 9), Color("#203337"), 4, true)
		draw_line(p, p + direction * (radius + 9), tint, 2, true)
		draw_circle(p, radius + 1.5, Color("#203337"), true, -1, true)
		draw_circle(p, radius, tint, false, 2, true)
		if active:
			draw_circle(p, 2, tint, true, -1, true)


func pick_port(pos: Vector2) -> int:
	var best := -1
	var distance := 16.0
	for i in ports.size():
		var target: Vector3 = ports[i].pose.origin + Vector3.UP * .25
		if not camera.is_position_behind(target):
			var d := screen_point(target).distance_to(pos)
			if d < distance:
				best = i
				distance = d
	return best
