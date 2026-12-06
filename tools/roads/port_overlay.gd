extends Control

var camera: Camera3D
var ports: Array[Dictionary] = []
var selected := -1


func screen_point(world: Vector3) -> Vector2:
	return camera.unproject_position(world) * size / camera.get_viewport().get_visible_rect().size


func viewport_point(local: Vector2) -> Vector2:
	return local * camera.get_viewport().get_visible_rect().size / size.max(Vector2.ONE)


func _draw() -> void:
	if not is_instance_valid(camera):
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
