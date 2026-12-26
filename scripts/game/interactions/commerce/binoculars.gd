extends Control

## The normal camera still follows head motion and performs its collision
## sweep. Adjust its lens for rendering only, after the walking physics tick.
const FOV := 29.0
const DURATION := 15.0
var _player: CharacterBody3D
var _first_person: bool
var _initial_fov: float
var _remaining := DURATION


func _init(player: CharacterBody3D) -> void:
	name = "Binoculars"
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	process_physics_priority = 50
	_player = player
	_first_person = _player.first_person
	_initial_fov = _player.camera.fov


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if not _first_person:
		_player.toggle_view()
	_player.camera.fov = FOV
	resized.connect(queue_redraw)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or get_tree().paused:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key == KEY_V:
		# Expire the lens before the player's camera switch can consume V.
		get_viewport().set_input_as_handled()
		_remaining = 0.0


func _physics_process(delta: float) -> void:
	_remaining -= delta
	if _remaining <= 0 or get_tree().paused or not _player.enabled or not _player.first_person or _player.vehicle:
		_restore()
		queue_free()
		return
	_player.camera.fov = FOV


func _restore() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	if not _first_person and _player.first_person:
		_player.toggle_view()
	if is_equal_approx(_player.camera.fov, FOV):
		_player.camera.fov = _initial_fov
	_player = null


func _exit_tree() -> void:
	_restore()


func _draw() -> void:
	var center := size * .5
	var lens := minf(size.x * .34, size.y * .48)
	var shade := Color("#07131599")
	var ink := Color("#fff3cdce")
	# The silhouette follows the outside arcs of two overlapping lenses.
	for side in [-1, 1]:
		var half := PackedVector2Array([center + Vector2(0, side * center.y),
				center + Vector2(center.x, side * center.y), center + Vector2(center.x, 0)])
		for i in 97:
			var angle := PI * i / 96.0
			var x := cos(angle) * 1.48
			var y := sqrt(maxf(0, 1.0 - pow(absf(x) - .48, 2.0)))
			half.append(center + Vector2(x, side * y) * lens)
		half.append(center - Vector2(center.x, 0))
		half.append(center + Vector2(-center.x, side * center.y))
		draw_colored_polygon(half, shade)
	draw_circle(center, 3.0, ink, false, 1.0, true)
	for axis: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + axis * 10, center + axis * 56, ink, 1, true)
		for tick: int in [24, 40, 56]:
			var at := center + axis * tick
			var normal := axis.orthogonal() * (5 if tick == 40 else 3)
			draw_line(at - normal, at + normal, ink, 1, true)
