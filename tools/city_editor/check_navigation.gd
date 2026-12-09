extends SceneTree

## Physical and input regression for the city editor's canvas, camera and first-person tools.
const Navigation := preload("res://tools/city_editor/navigation.gd")
const PIXELS := Vector2i(1100, 700)

class EditorShortcuts extends Node:
	var seen: Array[Key] = []

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed:
			seen.append(event.physical_keycode)

var stage := Node3D.new()
var camera := Camera3D.new()
var canvas := Control.new()
var nav := Navigation.new()
var shortcuts := EditorShortcuts.new()
var failures: PackedStringArray = []
var modes: Array[bool] = []
var anchor_error := 0.0
var street_height := 0.0
var plan_height := 0.0
var wall_travel := 0.0
var jump_rise := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.size = PIXELS
	view.own_world_3d = true
	root.add_child(view)
	view.add_child(stage)
	stage.add_child(camera)
	root.add_child(canvas)
	canvas.size = PIXELS * .8 # Deliberately different from the rendered resolution.
	root.add_child(shortcuts)
	root.add_child(nav)
	_box(Vector3(0, -.5, 0), Vector3(12000, 1, 12000))
	_box(Vector3(75, 3.75, -45), Vector3(40, .5, 40))
	nav.walking_changed.connect(func(on: bool) -> void: modes.append(on))
	nav.setup(stage, camera, canvas)
	await _frames(3)
	await _zoom_and_pan()
	await _keyboard_and_focus()
	await _walk()
	print("CITY_EDITOR_NAVIGATION_CHECK ", JSON.stringify({"surface_anchor_error_px": snappedf(anchor_error, .001),
			"street_eye_m": snappedf(street_height, .001), "city_eye_m": snappedf(plan_height, .1),
			"walk_until_wall_m": snappedf(wall_travel, .001), "jump_rise_m": snappedf(jump_rise, .001),
			"walking_transitions": modes, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _zoom_and_pan() -> void:
	var start_eye := Vector3(54, 52, 68)
	var start_target := Vector3(-5, 4, -8)
	nav.frame_from(start_eye, start_target)
	await _frames(3)
	_require(camera.global_position.is_equal_approx(start_eye) and is_equal_approx(camera.fov, 52.0),
			"Authored opening camera position and lens")
	_require(camera.unproject_position(start_target).distance_to(Vector2(PIXELS) * .5) < .02,
			"Authored opening target is the orbit pivot")
	var site := Vector3(-210, 0, 136)
	nav.frame(site, 180)
	var point := canvas.size * Vector2(.64, .62)
	var pixel := point * Vector2(PIXELS) / canvas.size
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	var anchor := origin - ray * (origin.y / ray.y)
	var initial := camera.global_position
	_require(nav.handle_view(_button(MOUSE_BUTTON_WHEEL_UP, point)), "Wheel input was not accepted")
	_require(camera.global_position.is_equal_approx(initial), "Wheel teleported instead of starting a smooth zoom")
	await _frames(45)
	anchor_error = camera.unproject_position(anchor).distance_to(pixel)
	_require(anchor_error < .1, "The surface under the wheel moved across the screen")
	_require(camera.global_position.distance_to(anchor) < initial.distance_to(anchor) * .81, "Wheel did not approach the surface")

	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(31, -14)
	motion.position = point + motion.relative
	motion.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	nav.handle_view(_button(MOUSE_BUTTON_MIDDLE, point))
	_require(nav.handle_view(motion), "Middle drag was not handled")
	nav.handle_view(_button(MOUSE_BUTTON_MIDDLE, motion.position, false))
	var dragged_pixel := motion.position * Vector2(PIXELS) / canvas.size
	_require(camera.unproject_position(anchor).distance_to(dragged_pixel) < .15, "Middle drag lost its ground point")

	var initial_basis := camera.global_basis
	nav.handle_view(_button(MOUSE_BUTTON_RIGHT, point))
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	motion.relative = Vector2(80, 14)
	nav.handle_view(motion)
	nav.handle_view(_button(MOUSE_BUTTON_RIGHT, point, false))
	_require(not camera.global_basis.is_equal_approx(initial_basis), "Right drag did not orbit")
	_require(not nav.handle_view(_button(MOUSE_BUTTON_LEFT, point)), "Navigation intercepted placement")

	nav.frame(site, 180.0)
	for i in 56:
		nav.handle_view(_button(MOUSE_BUTTON_WHEEL_UP, canvas.size * .5))
	await _frames(80)
	street_height = camera.global_position.y
	_require(absf(street_height - Navigation.EYE_HEIGHT) < .04, "The closest wheel view missed eye height")
	for i in 56:
		nav.handle_view(_button(MOUSE_BUTTON_WHEEL_DOWN, canvas.size * .5))
	await _frames(90)
	plan_height = camera.global_position.y
	for x: float in [-2600, 2600]:
		for z: float in [-1790, 1790]:
			_require(camera.is_position_in_frustum(site + Vector3(x, 0, z)), "Full-city zoom clipped a map corner")


func _keyboard_and_focus() -> void:
	nav.frame(Vector3(-210, 0, 136), 65)
	var initial := camera.global_position
	_key(KEY_W)
	_key(KEY_E)
	await _frames(15)
	_key(KEY_W, false)
	_key(KEY_E, false)
	var moved := camera.global_position - initial
	_require(Vector2(moved.x, moved.z).length() > 2.5 and moved.y > 2.5, "W/E did not translate the flight camera")
	var idle := camera.global_transform
	await _frames(5)
	_require(camera.global_transform.is_equal_approx(idle), "Released navigation keys kept moving")

	var search := LineEdit.new()
	root.add_child(search)
	search.grab_focus()
	_key(KEY_S)
	await _frames(12)
	_key(KEY_S, false)
	_require(camera.global_transform.is_equal_approx(idle), "A text field moved the camera")
	search.free()
	_key(KEY_W)
	nav.set_enabled(false)
	_require(not nav.handle_view(_button(MOUSE_BUTTON_WHEEL_UP, canvas.size * .5)), "A modal dialog passed through the wheel")
	await _frames(6)
	nav.set_enabled(true)
	await _frames(6)
	_key(KEY_W, false)
	_require(camera.global_transform.is_equal_approx(idle), "A held key resumed after a modal dialog")


func _walk() -> void:
	var deck := Vector3(75, 4, -45)
	nav.frame(deck, 75.0)
	var forward := -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	_box(deck + forward * 3.5 + Vector3.UP * 1.65, Vector3(8, 3.3, .4), atan2(-forward.x, -forward.z))
	await _frames(3)
	_require(nav.set_walking(true), "Could not land on the upper deck")
	await _frames(18)
	var eye := camera.global_position
	_require(eye.distance_to(deck + Vector3.UP * Navigation.EYE_HEIGHT) < .07, "Capsule missed the elevated deck")
	shortcuts.seen.clear()
	_key(KEY_R)
	_key(KEY_R, false)
	_key(KEY_L)
	_key(KEY_L, false)
	_key(KEY_S, true, true)
	_key(KEY_S, false, true)
	_key(KEY_W)
	await _frames(80)
	_key(KEY_W, false)
	_require(shortcuts.seen == [KEY_R, KEY_L, KEY_S], "Walking intercepted tool, lighting or file shortcuts")
	wall_travel = (camera.global_position - eye).dot(forward)
	_require(wall_travel > 2.8 and wall_travel < 3.05, "W failed to stop the capsule at the wall")
	_key(KEY_SPACE)
	var highest := camera.global_position.y
	for i in 55:
		await physics_frame
		highest = maxf(highest, camera.global_position.y)
	_key(KEY_SPACE, false)
	jump_rise = highest - eye.y
	_require(jump_rise > .85 and absf(eye.y - camera.global_position.y) < .02, "Jump did not rise and land")

	var look := InputEventMouseMotion.new()
	look.relative = Vector2(32, -40)
	look.screen_relative = look.relative
	var before_look := camera.global_basis
	root.push_input(look)
	root.push_input(look)
	_require(not camera.global_basis.is_equal_approx(before_look), "First-person mouse did not look around")
	_key(KEY_S)
	nav.set_walk_tools(true)
	var editing_pose := camera.global_transform
	_key(KEY_A)
	_key(KEY_ESCAPE)
	root.push_input(look)
	await _frames(10)
	_require(nav.walking and camera.global_transform.is_equal_approx(editing_pose), "The tools did not keep the pedestrian still")
	_require(not nav.handle_view(_button(MOUSE_BUTTON_LEFT, Vector2.ZERO)), "First-person tools could not place on the canvas")
	_key(KEY_A, false)
	_key(KEY_S, false)
	_key(KEY_ESCAPE, false)
	nav.set_walk_tools(false)
	nav.set_enabled(false)
	root.focus_exited.emit()
	_key(KEY_W)
	await _frames(5)
	root.focus_entered.emit()
	nav.set_enabled(true)
	await _frames(5)
	_require(nav.walking and camera.global_transform.is_equal_approx(editing_pose), "Modal input leaked into walking")
	_key(KEY_W, false)
	_key(KEY_ESCAPE)
	await _frames(6)
	_require(not nav.walking and camera.global_transform.is_equal_approx(editing_pose), "Escape moved the view while returning to the editor")
	_key(KEY_ESCAPE, false)

	nav.frame(Vector3(deck.x, 0, deck.z), 2.4)
	_require(nav.set_walking(true), "Could not walk beneath the deck")
	await _frames(15)
	_require(absf(camera.global_position.y - Navigation.EYE_HEIGHT) < .02, "Landing under the deck selected its roof")
	nav.set_walking(false)
	nav.frame(Vector3(105000, 0, 108000), 16.0)
	_require(not nav.set_walking(true) and not nav.walking, "Walking started without a floor")
	_require(modes == [true, false, true, false], "Mode signals did not match successful transitions")


func _box(center: Vector3, size_: Vector3, yaw := 0.0) -> void:
	var solid := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size_
	var collider := CollisionShape3D.new()
	collider.shape = shape
	solid.add_child(collider)
	solid.position = center
	solid.rotation.y = yaw
	stage.add_child(solid)


func _button(index: MouseButton, local: Vector2, down := true) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.position = local
	event.pressed = down
	return event


func _key(code: Key, down := true, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.ctrl_pressed = ctrl
	root.push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _require(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
