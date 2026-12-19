extends SceneTree

## Exercise a live editor viewport without resizing the user's window.
const Editor := preload("res://tools/city_editor/city_editor.gd")
var _app: Editor
var _preview: ViewportTexture
var _screen: Vector2i
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors.append(message)
		push_error(message)


func _settle() -> void:
	for i in 12:
		await process_frame


func _restored(size: Vector2i) -> void:
	await _settle()
	_check(not _app.modes.current and _app.visible and _app.can_process(), "Return to the editor")
	_check(root.size == _screen and _app.viewport.size == size, "Restore preview resolution")
	_check(_app.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Resume rendering")
	_check(_app.camera.is_current() and _app.viewport.get_texture() == _preview, "Keep camera and texture")
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := _preview.get_image()
	_check(frame and frame.get_size() == size, "Render at the restored size")
	if not frame:
		return
	var first := frame.get_pixel(0, 0)
	for y in range(0, frame.get_height(), 32):
		for x in range(0, frame.get_width(), 32):
			if first != frame.get_pixel(x, y):
				return
	_check(false, "Preview is blank after return")


func _run() -> void:
	_app = (load("res://scenes/city_editor.tscn") as PackedScene).instantiate()
	_app.remember_panels = false
	root.add_child(_app)
	_app.doc.new_empty()
	_app.doc.add_object("paper_nautilus", Vector3.ZERO)
	_app.navigation.frame_from(Vector3(12, 6, -28), Vector3(0, 4, 0))
	await _settle()
	_screen = root.size
	_preview = _app.viewport.get_texture()
	var canvas := _app.canvas.size
	var original := _app.viewport.size
	for resize in [false, true]:
		_app.modes.open("play_plan")
		await _settle()
		var game := _app.modes.current
		_check(game != null, "Start a playable plan")
		if not game:
			break
		_check(_app.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
				and _app.viewport.size == Vector2i(2, 2), "Release hidden render targets")
		var hud: Vector2 = game.ui.minimap.size
		if resize:
			_app.canvas.size = (canvas - Vector2(80, 48)).max(Vector2(32, 32))
			await _settle()
		_check(_app.viewport.size == Vector2i(2, 2) and root.size == _screen
				and game.ui.minimap.size == hud, "Leave the game viewport and HUD unchanged")
		game.request_return()
		await _restored(Vector2i(_app.canvas.size.round()) if resize else original)
	_app.canvas.size = canvas
	# A missing object forces Session.start to fail after suspension.
	_app.doc.objects.append({"id": "missing_preview_asset", "pose": Transform3D.IDENTITY})
	_app.modes.open("play_plan")
	_app.doc.objects.pop_back()
	await _restored(original)
	_preview = null
	_app.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("PREVIEW_RESUME_CHECK ", JSON.stringify({"size": str(original), "errors": _errors}))
	quit(0 if _errors.is_empty() else 1)
