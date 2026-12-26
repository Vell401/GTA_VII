extends Node

## The editor keeps its document and its own World3D. A temporary sibling takes the window.
signal quit_requested
signal editor_restored

const Document := preload("res://tools/city_editor/document.gd")
const SESSION := "res://scripts/game/session.gd"
const SCENES := {
	"catalog_3d": "res://scenes/asset_browser.tscn",
	"workshop": "res://scenes/road_workshop.tscn",
	"district": "res://scenes/architecture_district.tscn",
	"villa": "res://locations/casa_de_la_garza/visit.tscn",
}
const UI := preload("res://tools/city_editor/ui_style.gd")

@onready var editor = get_parent()
var current: Node
var _id := ""
var _focus: Control
var _title := ""
var _scale_mode := Window.CONTENT_SCALE_MODE_DISABLED
var _aspect := Window.CONTENT_SCALE_ASPECT_IGNORE
var _taa := false
var _preview_size: Vector2i
var _canvas_size: Vector2
var _road_snapshot: Array = []
var _road_confirm: ConfirmationDialog
var _pending_quit := false


func _ready() -> void:
	# Only the host stays active when the editor is disabled or the game pauses the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_unhandled_key_input(false)
	get_window().close_requested.connect(_close_window)


func open(id: String, play_source: Document = null) -> void:
	if current or editor.files.visible or editor.confirm.visible:
		return
	var game := id in ["play", "play_plan"]
	if game:
		var script := load(SESSION) as Script if ResourceLoader.exists(SESSION) else null
		if script and script.can_instantiate():
			current = script.new()
	else:
		var packed := load(SCENES[id]) as PackedScene
		if packed:
			current = packed.instantiate()
	if not current:
		editor.notice("Не удалось открыть режим. Проверьте файлы проекта.")
		return
	_id = id
	var window := get_window()
	_focus = window.gui_get_focus_owner()
	window.gui_release_focus()
	_title = window.title
	_scale_mode = window.content_scale_mode
	_aspect = window.content_scale_aspect
	_taa = window.use_taa
	_preview_size = editor.viewport.size
	_canvas_size = editor.canvas.size
	editor.placement.finish_drag(false)
	editor.navigation.set_enabled(false)
	editor.hide()
	editor.process_mode = Node.PROCESS_MODE_DISABLED
	editor.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Release the hidden colour, depth and history buffers while keeping
	# the live world, camera and ViewportTexture attached to the editor.
	editor.viewport.size = Vector2i(2, 2)
	window.title = "Luma Bay"
	if game:
		current.connect("return_requested", _leave)
	else:
		# Standalone tool scenes are designed for the project's 1440 × 900 canvas.
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		if id == "catalog_3d":
			current._evening = editor.evening
	window.add_child(current)
	if game:
		var source: Document = play_source if play_source else editor.doc
		var error: Error = current.start(source if id == "play_plan" else null, editor.evening,
				editor.shell.fps_counter, editor.time_minutes)
		if error != OK:
			_restore()
			editor.notice("Не удалось запустить игру. %s" % error_string(error))
	else:
		_prepare_tool()
		set_process_unhandled_key_input(true)


func _prepare_tool() -> void:
	var back := UI.button("В редактор", "Вернуться к открытому плану   ·   Esc")
	back.name = "BackToEditor"
	back.pressed.connect(_leave)
	match _id:
		"catalog_3d":
			current.get_node("Margin/Layout/Header").add_child(back)
		"workshop":
			var row := current.get_node("Layout/Header/Row")
			row.get_node("Title").clip_text = true
			row.add_child(back)
			row.move_child(back, 0)
			var catalog: Window = current.model_catalog
			catalog.force_native = false
			catalog.exclusive = true
			catalog.visibility_changed.connect(func() -> void:
				if catalog.visible: catalog.move_to_center())
			_remember_roads()
			current.connect("plan_synced", _remember_roads)
			if current.get_node("%Evening").button_pressed != editor.evening:
				current.get_node("%Evening").button_pressed = editor.evening
		"villa", "district":
			var visitor := current.get_node("Visitor")
			if current.lighting.evening != editor.evening:
				visitor.lighting_toggled.emit()
			var layer := CanvasLayer.new()
			current.add_child(layer)
			layer.add_child(back)
			back.theme = editor.shell.theme
			back.text = "В редактор   ·   Esc освобождает курсор"
			back.add_theme_stylebox_override("normal", UI.box(UI.HEADER, 5, UI.LINE, 12, 8))
			back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
			visitor.hud_toggled.connect(func() -> void: layer.visible = not layer.visible)


func _remember_roads() -> void:
	_road_snapshot = current.layout.pieces.duplicate(true)


func _unhandled_key_input(event: InputEvent) -> void:
	# Let the workshop end flight/drawing first and the visitor release a captured mouse.
	if not event.pressed or event.echo or (event.keycode != KEY_ESCAPE and event.physical_keycode != KEY_ESCAPE):
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	get_viewport().set_input_as_handled()
	_leave()


func _close_window() -> void:
	if current:
		_leave(true)
	else:
		quit_requested.emit()


func _leave(quit := false) -> void:
	if _id == "workshop" and current.layout.pieces != _road_snapshot:
		if is_instance_valid(_road_confirm) and _road_confirm.visible:
			return
		current.get_node("%Fly").button_pressed = false
		_pending_quit = quit
		if not is_instance_valid(_road_confirm):
			_road_confirm = ConfirmationDialog.new()
			_road_confirm.title = "План дорожной мастерской"
			_road_confirm.dialog_text = "Выйти из мастерской без сохранения изменений в плане дорог?"
			_road_confirm.ok_button_text = "Выйти без сохранения"
			_road_confirm.get_cancel_button().text = "Остаться"
			_road_confirm.confirmed.connect(func() -> void: _restore.call_deferred(_pending_quit))
			current.add_child(_road_confirm)
		_road_confirm.popup_centered()
	else:
		# Never free a scene inside its own input or button signal.
		_restore.call_deferred(quit)


func _restore(quit := false) -> void:
	if not current:
		return
	set_process_unhandled_key_input(false)
	if current.is_ancestor_of(editor.shell.fps_counter):
		editor.shell.place_fps()
	current.free()
	current = null
	_id = ""
	_road_snapshot.clear()
	get_tree().paused = false
	var window := get_window()
	window.title = _title
	window.content_scale_mode = _scale_mode
	window.content_scale_aspect = _aspect
	window.use_taa = _taa
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	editor.process_mode = Node.PROCESS_MODE_INHERIT
	editor.lighting.set_time_minutes(editor.time_minutes)
	if editor.canvas.size == _canvas_size:
		editor.viewport.size = _preview_size
	else:
		editor._resize_preview()
	editor.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	editor.show()
	editor.navigation.set_enabled(true)
	if is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()
	_focus = null
	if quit:
		quit_requested.emit()
	else:
		editor_restored.emit()
