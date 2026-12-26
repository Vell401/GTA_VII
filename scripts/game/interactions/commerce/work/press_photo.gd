extends Control

## Face centre, width and height in metres from the lettering in each design.
## The four corners and the centre must all be visible at shutter time. The
## assignment stores the visited address, never an image of the viewport.
const PANELS := {
	"bayglass_florist": [Vector3(1.65, 3.055, -5.08), 2.65, .395],
	"sienna_tailor": [Vector3(-2.70, 3.84, -5.76), 1.97, .23],
	"seafoam_cycles": [Vector3(2.52, 3.477, -4.09), 5.85, .435],
	"poppy_surf": [Vector3(-2.49, 3.128, -4.59), 3.74, .329],
	"sunset_laundrette": [Vector3(-2.52, 3.55, -4.77), 5.57, .528],
	"tidal_fishmarket": [Vector3(0, 4.20, -5.26), 3.94, .64],
}
const S := preload("res://scripts/game/session/style.gd")
const FRAME := Rect2(.11, .26, .78, .45)
var _host: Node
var _site: Dictionary
var _note: Label
var _next := 0.0
var _ready_to_shoot := false


static func site(shop: Dictionary) -> Dictionary:
	var spec: Array = PANELS[shop.model]
	var node: Node3D = shop.owner
	var pose := node.global_transform
	var at: Vector3 = pose * spec[0]
	var front := -pose.basis.z.normalized()
	var probes: Array[Vector3] = [at]
	for dx in [-.5, .5]:
		for dy in [-.5, .5]:
			probes.append(at + pose.basis * Vector3(dx * spec[1], dy * spec[2], 0))
	var width: float = spec[1] * pose.basis.x.length()
	var distance := clampf(width * .68, 3.0, 4.4)
	var space := node.get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	var standing := CapsuleShape3D.new()
	standing.radius = .36
	standing.height = 1.80
	room.shape = standing
	room.collision_mask = 1
	# Find a level spot on the forecourt without sending the player down
	# the kerb. Trees and lamp posts can require a small lateral step.
	for offset: float in [0, -.54, .54, -1.05, 1.05]:
		for step: float in [0, -.38, .36]:
			var feet := at + front * (distance + step) + pose.basis.x * offset
			feet.y = pose.origin.y
			var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .25, feet - Vector3.UP * .08, 1)
			var floor_hit := space.intersect_ray(ray)
			if floor_hit.is_empty() or floor_hit.normal.y < .9:
				continue
			feet = floor_hit.position
			room.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * .94)
			if not space.intersect_shape(room, 1).is_empty():
				continue
			if not _clear(space, feet + Vector3.UP * 1.65, probes):
				continue
			# The prompt sits below the print, within normal reach in height.
			var point := Vector3(at.x, pose.origin.y + 2.44, at.z) + front * .18
			if not _clear(space, feet + Vector3.UP * 1.65, [point]):
				continue
			return {"point": point, "aim": at, "front": front, "approach": feet,
					"owner": node, "probes": probes}
	return {}


static func _clear(space: PhysicsDirectSpaceState3D, eye: Vector3, probes: Array[Vector3]) -> bool:
	for mark in probes:
		var ray := PhysicsRayQueryParameters3D.create(eye, mark, 1)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and hit.position.distance_to(mark) > .09:
			return false
	return true


func _init(session: Node, location: Dictionary) -> void:
	_host = session
	_site = location
	name = "PressPhoto"
	mouse_filter = MOUSE_FILTER_IGNORE
	_note = S.label(self, "", 17, S.PAPER)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_stylebox_override("normal", S.box(Color("#101a1bea"), 4, S.CLEAR, 12, 6))
	_note.mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func advice() -> String:
	var player = _host.player
	var eye: Vector3 = player.global_position
	var gap: Vector3 = (eye - _site.aim).slide(Vector3.UP)
	if gap.length() > 6.4 or gap.normalized().dot(_site.front) < .6:
		return "Встаньте на тротуаре перед вывеской."
	if not is_instance_valid(_site.owner) or not _site.owner.is_inside_tree():
		return "Вывеска недоступна."
	var camera: Camera3D = player.camera
	var screen := camera.get_viewport().get_visible_rect().size
	if camera.is_position_behind(_site.aim):
		return "Повернитесь к вывеске."
	var center := camera.unproject_position(_site.aim) / screen
	if absf(center.x - .5) > .13 or absf(center.y - .5) > .14:
		return "Наведите центр кадра на вывеску."
	for mark: Vector3 in _site.probes:
		if not FRAME.has_point(camera.unproject_position(mark) / screen):
			return "Поместите вывеску целиком в рамку."
		if not _host.interactions.can_see(mark, _site.owner):
			return "Что-то закрывает вывеску. Отойдите в сторону."
	return ""


func _process(delta: float) -> void:
	var hub = _host.interactions
	if not _host.player.enabled or _host.ports or _host.player.vehicle \
			or hub.prompt.reply.visible or (not hub.current.is_empty() and hub.current.get("custom_prompt") != self) \
			or _host.player.global_position.distance_squared_to(_site.approach) > 81:
		hide()
		_next = 0.0
		return
	_next -= delta
	if _next > 0:
		return
	_next = .08
	var hint := advice()
	_ready_to_shoot = hint.is_empty()
	if _ready_to_shoot and hub.current.is_empty():
		hide()
		return
	_note.text = "E   Снять вывеску" if _ready_to_shoot else hint
	_note.reset_size()
	_note.position = Vector2((size.x - _note.size.x) * .5, size.y * .76).round()
	show()
	queue_redraw()


func _draw() -> void:
	var ink := Color("#89efd0") if _ready_to_shoot else S.PAPER
	var box := Rect2(FRAME.position * size, FRAME.size * size)
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := box.get_center() + box.size * Vector2(x, y) * .5
			var line := PackedVector2Array([corner - Vector2(x * 35, 0), corner, corner - Vector2(0, y * 24)])
			draw_polyline(line, Color("#0c0a08a6"), 5, true)
			draw_polyline(line, ink, 2, true)
	draw_circle(size * .5, 5, ink, false, 1.5, true)
