extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const SCENE := preload("res://scenes/city_editor.tscn")
const BENCH := Vector3(412, 0, 85)
const EDITOR_MINUTES := 21 * 60 + 17
var app: Editor
var errors: Array[String] = []
var checks := 0
var _pose: Transform3D
var _title: String
var _object: Node3D
var _capture_dir := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(2560, 1440)
	app = SCENE.instantiate()
	app.remember_panels = false
	root.add_child(app)
	await _settle()
	_check(app.viewport.size == root.size, "Native editor preview")
	var game: PopupMenu = app.shell.menu.game
	_check(game.item_count == 2 and game.get_item_text(0) == "Играть" and game.get_item_text(1) == "Играть на плане",
			"Game offers Marea and the current plan")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await _capture_tour()
		print("GAME_LAUNCHER_PREVIEW ", JSON.stringify({"output": _capture_dir, "size": str(root.size), "errors": errors}))
		app.free()
		quit(0 if errors.is_empty() else 1)
		return
	var settings: PopupMenu = app.shell.menu.settings
	_check(settings.is_item_checkable(0) and not settings.is_item_checked(0)
			and not app.shell.fps_counter.visible, "FPS counter is off by default")
	settings.index_pressed.emit(0)
	_check(settings.is_item_checked(0) and app.shell.fps_counter.is_visible_in_tree()
			and app.shell.fps_counter.text.ends_with(" FPS"), "Enable FPS from editor settings")
	app.command("new")
	app.doc.add_object("palisade_bench", BENCH)
	app.doc.set_transform("object", 0, BENCH + Vector3.RIGHT, 30)
	app.doc.undo()
	app.doc.select("object", 0)
	app.command("frame")
	app.command("move")
	app.command("inspector")
	app.set_time_minutes(EDITOR_MINUTES)
	await _settle()
	_pose = app.camera.global_transform
	_title = root.title
	_object = app.doc.node_for("object", 0)
	await _play("play")
	await _play("play_plan")
	await _catalog()
	await _workshop()
	await _visit("district")
	await _visit("villa")
	await _play("play_plan", true)
	_key(KEY_Y, true)
	_check(app.doc.entry("object", 0).position == BENCH + Vector3.RIGHT, "Redo after returning")
	_key(KEY_Z, true)
	_check(app.doc.entry("object", 0).position == BENCH, "Undo after returning")
	print("GAME_LAUNCHER_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	app.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	quit(0 if errors.is_empty() else 1)


func _settle() -> void:
	await process_frame
	await process_frame


func _key(code: Key, ctrl := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.ctrl_pressed = ctrl
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func _click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	_check(root.get_visible_rect().has_point(point), "Visible button " + button.name)
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	var mouse := InputEventMouseButton.new()
	mouse.position = point
	mouse.global_position = point
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	mouse.pressed = false
	root.push_input(mouse, true)


func _open(id: String) -> Node:
	app.canvas.grab_focus()
	var menu: PopupMenu = app.shell.menu.game if id in ["play", "play_plan"] else app.shell.menu.tools
	_click(menu.get_parent())
	await process_frame
	_check(menu.visible, "Open menu for " + id)
	for i in menu.item_count:
		if menu.get_item_metadata(i) == id:
			menu.set_focused_item(i)
			_key(KEY_ENTER)
			break
	await _settle()
	var active := app.modes.current
	if not active:
		_check(false, "Could not open %s. %s" % [id, app.shell.status.text])
		return null
	_check(active.get_parent() == root and root.get_child_count() == 2, "Same root for " + id)
	_check(not app.visible and not app.can_process() and not app.navigation.can_process()
			and app.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Suspend editor during " + id)
	_key(KEY_DELETE)
	_key(KEY_Z, true)
	_check(app.doc.dirty and app.doc.objects.size() == 1 and not app.files.visible, "No leaked editing shortcuts in " + id)
	return active


func _returned(id: String) -> void:
	await _settle()
	_check(app.modes.current == null and root.get_child_count() == 1 and app.visible and app.can_process() and not paused,
			"Clean return from " + id)
	_check(root.title == _title and root.content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED
			and app.viewport.size == root.size and app.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"Restore native window and preview after " + id)
	_check(app.camera.global_transform.is_equal_approx(_pose) and app.camera.is_current()
			and app.placement.mode == "move" and app.shell.opened.inspector, "Restore camera and tools after " + id)
	_check(app.doc.dirty and app.doc.can_undo() and app.doc.can_redo() and app.doc.file_path.is_empty()
			and app.doc.selection == {"kind": "object", "index": 0} and app.doc.node_for("object", 0) == _object,
			"Keep live unsaved selection and history after " + id)
	_check(app.evening and app.lighting.evening and app.shell.mode_buttons.sun.button_pressed
			and app.time_minutes == EDITOR_MINUTES and app.panels.time_slider.slider.value == EDITOR_MINUTES,
			"Restore the editor's exact time after " + id)
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and root.gui_get_focus_owner() == app.canvas, "Restore focus after " + id)


func _play(id: String, close_window := false) -> void:
	var settings: PopupMenu = app.shell.menu.settings
	var show_fps := settings.is_item_checked(0)
	var game := await _open(id)
	if not game: return
	_check(game.ui.fps_counter.is_visible_in_tree() == show_fps and game.ui.fps_toggle.button_pressed == show_fps,
			"Game inherits editor FPS setting")
	_check(game.district.plan != app.doc and game.district.get_world_3d() != app.stage.get_world_3d()
			and game.player.camera == root.get_camera_3d(), "Isolated game world and camera")
	if id == "play":
		_check(game.district.plan.title == Editor.Document.Starter.TITLE
				and game.district.find_car("mesa_suntrail") != null, "Default start uses Marea and its motorhome")
	else:
		_check(game.district.plan.objects == app.doc.objects and game.player.position.distance_to(BENCH) < 20.0,
				"Play on the current unsaved plan")
	_check(game.lighting.evening and game.time_minutes == EDITOR_MINUTES and not paused,
			"Game inherits the editor's exact time in " + id)
	_check(game.ui.minimap.is_visible_in_tree() and not game.ui.minimap.expanded,
			"Start with the corner map in " + id)
	_key(KEY_L)
	_check(not game.lighting.evening and app.evening and app.time_minutes == EDITOR_MINUTES,
			"Game lighting is independent")
	_key(KEY_TAB)
	_check(game.ui.transport_menu.visible and not app.shell.focus_view and paused, "Transport menu owns Tab")
	_key(KEY_ESCAPE)
	_check(not game.ui.transport_menu.visible and not paused, "Escape resumes from transport menu")
	_key(KEY_ESCAPE)
	await _settle()
	_check(game.ui.pause_menu.visible and paused and game.ui.return_button.text == "В редактор", "Escape offers return")
	_click(game.ui.fps_toggle)
	_check(paused and game.ui.fps_toggle.button_pressed != show_fps and game.ui.fps_counter.is_visible_in_tree() != show_fps,
			"Toggle FPS while paused")
	if close_window:
		root.close_requested.emit()
		await _settle()
		_check(app.visible and app.confirm.visible and app.doc.dirty and not paused, "Protect unsaved city on window close during pause")
		app.confirm.hide()
	else:
		_click(game.ui.return_button)
	await _returned(id)
	_check(settings.is_item_checked(0) != show_fps and app.shell.fps_counter.is_visible_in_tree() != show_fps,
			"Keep pause menu FPS setting after " + id)


func _catalog() -> void:
	var browser := await _open("catalog_3d")
	if not browser: return
	_check(browser.get_node("%AssetList").item_count > 0, "Catalog is populated")
	browser.get_node("%Search").grab_focus()
	_key(KEY_ESCAPE)
	await process_frame
	_check(is_instance_valid(browser), "Escape from search stays in catalog")
	_key(KEY_ESCAPE)
	await _returned("catalog")


func _workshop() -> void:
	var roads := await _open("workshop")
	if not roads: return
	_key(KEY_B)
	_check(roads.drawing.active, "Drawing shortcuts stay in workshop")
	_key(KEY_ESCAPE)
	_check(not roads.drawing.active, "Escape stops drawing first")
	_key(KEY_V)
	_check(roads.get_node("%Fly").button_pressed, "Fly shortcut")
	_key(KEY_ESCAPE)
	_check(not roads.get_node("%Fly").button_pressed, "Escape stops flight first")
	_click(roads.get_node("%ModelCatalog"))
	await _settle()
	_check(roads.model_catalog.visible and roads.model_catalog.is_embedded(), "Workshop catalog stays in the same window")
	roads.model_catalog.close_requested.emit()
	_click(roads.get_node("%New"))
	_key(KEY_ENTER)
	await _settle()
	_check(roads.layout.pieces.size() == 1, "Edit separate road plan")
	_key(KEY_ESCAPE)
	await _settle()
	_check(is_instance_valid(app.modes._road_confirm) and app.modes._road_confirm.visible, "Protect unsaved road edits")
	if not is_instance_valid(roads): return
	app.modes._road_confirm.hide()
	_key(KEY_S, true)
	_check(roads.files.visible and not app.files.visible, "Save targets workshop")
	roads.files.hide()
	roads.files.file_selected.emit(ProjectSettings.globalize_path("res://.godot/launcher-road-test.json"))
	await _settle()
	_click(roads.find_child("BackToEditor", true, false))
	await _returned("workshop")


func _visit(id: String) -> void:
	var location := await _open(id)
	if not location: return
	_check(location.lighting.evening and root.get_camera_3d() != null, "Start visit with editor lighting in " + id)
	_key(KEY_L)
	_check(not location.lighting.evening and app.evening, "Independent lighting in " + id)
	if id == "district":
		_key(KEY_2)
		_check(location.explorer.position.x < -90.0, "District shortcuts")
		_key(KEY_ESCAPE)
	else:
		_click(location.find_child("BackToEditor", true, false))
	await _returned(id)


func _capture_tour() -> void:
	_capture_dir = "res://.godot/game-launcher/" + RenderingServer.get_current_rendering_method()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_capture_dir))
	var pose := app.camera.global_transform
	await _capture("01-editor")
	var tools: PopupMenu = app.shell.menu.tools
	_click(tools.get_parent())
	await _capture("02-tools")
	_check(tools.visible, "Tools popup in editor")
	tools.hide()
	await _settle()
	var menu: PopupMenu = app.shell.menu.game
	_click(menu.get_parent())
	await _capture("03-game-menu")
	_check(menu.visible, "Game popup in editor")
	menu.set_focused_item(0)
	_key(KEY_ENTER)
	await _settle()
	var game := app.modes.current
	if not game:
		_check(false, "Start game from preview menu")
		return
	await _capture("04-marea")
	_key(KEY_ESCAPE)
	await _capture("05-pause")
	_check(game.ui.pause_menu.visible, "Show return button on pause")
	_click(game.ui.return_button)
	await _settle()
	_check(app.visible and not paused and pose.is_equal_approx(app.camera.global_transform), "Return to initial editor view")
	await _capture("06-return")


func _capture(id: String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame and frame.get_size() == root.size and frame.save_jpg(_capture_dir.path_join(id + ".jpg"), .96) == OK,
			"Save native frame " + id)
