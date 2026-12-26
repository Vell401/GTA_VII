extends Control

const Document := preload("res://tools/city_editor/document.gd")
const Navigation := preload("res://tools/city_editor/navigation.gd")
const RoadTool := preload("res://tools/city_editor/road_tool.gd")
const TerrainTool := preload("res://tools/city_editor/terrain_tool.gd")
const PlantingsTool := preload("res://tools/city_editor/plantings_tool.gd")
const RoutesTool := preload("res://tools/city_editor/routes_tool.gd")
const CityMotion := preload("res://scripts/mobility/city_motion.gd")
const MenuSounds := preload("res://scripts/audio/menu_sounds.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const Outline := preload("res://tools/city_editor/selection_overlay.gd")
const Placement := preload("res://tools/city_editor/placement.gd")
const Shell := preload("res://tools/city_editor/shell.gd")
const ModeHost := preload("res://tools/city_editor/mode_host.gd")
const Panels := preload("res://tools/city_editor/panels.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Walkers := preload("res://tools/city_editor/preview_walkers.gd")
const StorefrontPreview := preload("res://tools/city_editor/storefront_preview.gd")
const RoadLod := preload("res://scripts/game/session/road_lod.gd")
const PreviewGeometry := preload("res://tools/city_editor/preview_geometry.gd")
const START_EYE := Vector3(54, 52, 68)
const START_FOCUS := Vector3(-16, .5, 9.6)
const ISLAND_EXAMPLE := "res://locations/luma_bay/island.json"
const PAVING_EXAMPLE := "res://tools/city_editor/examples/paving_court.json"
const NORTHSPAN_EXAMPLE := "res://tools/city_editor/examples/northspan.json"

@onready var viewport: SubViewport = %Viewport
@onready var stage: Node3D = %Stage
@onready var camera: Camera3D = %Camera
@onready var canvas: Control = %Canvas
@export var remember_panels := true
var doc := Document.new()
var navigation := Navigation.new()
var roads := RoadTool.new()
var ground := Ground.new()
var outline := Outline.new()
var placement := Placement.new()
var shell := Shell.new()
var modes := ModeHost.new()
var panels := Panels.new()
var lighting := Lighting.new()
var walkers := Walkers.new()
var motion := CityMotion.new()
var files := FileDialog.new()
var confirm := ConfirmationDialog.new()
var evening: bool:
	get: return lighting.evening
var time_minutes: int:
	get: return lighting.time_minutes
var _file_action := ""
var _pending := ""
var _road_revision := -1
var _road_lod := RoadLod.new()
var _geometry: PreviewGeometry
var _terrain_revision := -1
var _basins: Array[Transform3D] = []
var _storefronts: Array[Dictionary] = []
var _lamp_inputs := []
var _storefront_inputs := []
var _view_dirty := true
var _was_over_canvas := false
var _cursor := Vector2.ZERO
var _status_until := 0
var _quit_policy := true
var _sounds: MenuSounds


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		_sounds = MenuSounds.new()
		add_child(_sounds)
		doc.edit_applied.connect(func(_kind: String, action: String) -> void:
			_sounds.cue("undo" if action == "undo" else "place"))
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.content_scale_factor = 1.0
	preload("res://tools/preview_window.gd").fit(window, "--devtool-resolution=")
	%Preview.texture = viewport.get_texture()
	canvas.resized.connect(_resize_preview)
	_resize_preview()
	stage.add_child(ground)
	stage.add_child(lighting)
	lighting.selected_placement = func(): return outline.selected
	stage.add_child(motion)
	lighting.follow(camera, [], motion, _storefronts)
	doc.bind_stage(%Authored, ground, motion)
	add_child(navigation)
	navigation.setup(stage, camera, canvas)
	stage.add_child(walkers)
	motion.enable_editor_preview(walkers)
	add_child(roads)
	roads.setup(stage, camera, canvas, doc, ground)
	canvas.add_child(outline)
	outline.setup(camera)
	placement.setup(doc, stage, camera, outline, roads, ground)
	roads.set_grid(placement.snap, placement.grid_step)
	add_child(shell)
	shell.setup(remember_panels and not OS.get_cmdline_user_args().has("--editor-qa"))
	panels.setup(shell, doc)
	placement.planners = {"terrain": TerrainTool.new(), "plantings": PlantingsTool.new(), "routes": RoutesTool.new()}
	for id: String in placement.planners:
		var tool: Control = placement.planners[id]
		canvas.add_child(tool)
		tool.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tool.setup(self, shell.panes[id])
	_make_dialogs()
	add_child(modes)
	_connect_editor()
	if "--devtool-play-island" in OS.get_cmdline_user_args():
		_replace_plan("new")
		_play_island.call_deferred(ISLAND_EXAMPLE)
	elif "--devtool-island" in OS.get_cmdline_user_args():
		_file_result("island_example", ISLAND_EXAMPLE)
	else:
		_replace_plan("starter")
	shell.set_tool("select")
	_update_history()
	_show_hint()


## Start with one copy of the island. Only construct its editable nodes
## once the play world has been released, if the user returns to the editor.
func _play_island(path: String) -> void:
	if doc.dirty or modes.current:
		return
	var source := Document.new()
	var error := source.load_json(path, true)
	if error != OK:
		notice("Ошибка файла · %s · %s" % [path.get_file(), source.load_problem if not source.load_problem.is_empty() else error_string(error)])
		return
	var view: Dictionary = source.presentation.get("camera", {})
	if view.has("minutes") and time_minutes == Lighting.Clock.DAY_MINUTES:
		set_time_minutes(int(view.minutes))
	modes.open("play_plan", source)
	if modes.current:
		modes.editor_restored.connect(_file_result.bind("island_example", path), CONNECT_ONE_SHOT)


func _resize_preview() -> void:
	# ModeHost applies the final canvas size before the first resumed frame.
	if modes.current:
		return
	viewport.size = Vector2i(canvas.size.round()).max(Vector2i.ONE)
	_view_dirty = true


func _connect_editor() -> void:
	shell.command.connect(command)
	shell.focus_view_changed.connect(_clean_view)
	shell.panel_changed.connect(_panel_changed)
	panels.action.connect(command)
	panels.asset_chosen.connect(_choose_asset)
	panels.scene_chosen.connect(func(kind: String, index: int) -> void: doc.select(kind, index))
	panels.transform_edited.connect(_edit_fields)
	panels.curve_settings.connect(_curve_settings)
	panels.paving_settings.connect(placement.paving.configure)
	placement.paving.changed.connect(func() -> void:
		panels.show_paving(placement.paving)
		_view_dirty = true
		_show_hint())
	panels.display_setting.connect(_display_setting)
	panels.time_slider.time_changed.connect(set_time_minutes)
	panels.viewpoints.requested.connect(_visit_view)
	roads.commit_road.connect(func(id: String, pose: Transform3D, course: Dictionary) -> void:
		if doc.add_road_pose(id, pose, course) < 0: notice("Не удалось добавить участок дороги."))
	roads.hint_changed.connect(func(message: String) -> void:
		panels.route_info.text = message
		_show_hint())
	navigation.camera_moved.connect(_camera_moved)
	navigation.walking_changed.connect(_walking_changed)
	canvas.gui_input.connect(_canvas_input)
	canvas.mouse_entered.connect(func() -> void:
		_cursor = canvas.get_local_mouse_position()
		_view_dirty = true)
	canvas.mouse_exited.connect(_leave_canvas)
	placement.feedback.connect(notice)
	placement.focus_requested.connect(_frame_selection)
	doc.changed.connect(_document_changed)
	doc.stage_rebound.connect(_sync_lighting.bind(true))
	doc.selection_changed.connect(_selection_changed)
	doc.history_changed.connect(_update_history)
	get_window().focus_exited.connect(_suspend_edit)
	get_window().focus_entered.connect(func() -> void: _view_dirty = true)
	_quit_policy = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	modes.quit_requested.connect(_guard.bind("quit"))


func _panel_changed(id: String, opened: bool) -> void:
	_view_dirty = true
	if opened and id in placement.planners and shell.active[1] == id:
		if placement.mode != id: command(id)
	elif placement.planner and shell.active[1] != placement.mode:
		command("select")


func _leave_canvas() -> void:
	if navigation.walking and not navigation.walk_tools_open: return
	if placement.planner: placement.finish_drag(false)
	if not placement.is_dragging(): placement.leave()


func _suspend_edit() -> void:
	placement.finish_drag(false)
	placement.leave()
	if placement.planner: command("select")
	_view_dirty = true


func _refresh_preview() -> bool:
	ground.material.set_shader_parameter("coastal_ground", doc.presentation.get("coastal_ground", false))
	var basins := doc.harbor_poses()
	if _road_revision != doc.road_revision:
		_road_lod.refresh(doc)
	preload("res://locations/luma_bay/quay_paint.gd").refresh(ground, doc)
	if is_instance_valid(_geometry):
		_geometry.refresh(doc)
	elif doc.layout.pieces.size() >= RoadLod.LARGE_PLAN:
		_geometry = PreviewGeometry.new()
		_geometry.refresh(doc)
		doc._content.add_child(_geometry)
	if ground.set_estates(doc.estate_poses()) or _road_revision != doc.road_revision or _terrain_revision != doc.terrain_revision or _basins != basins:
		ground.refresh(doc.layout, basins, doc.terrain)
		_road_revision = doc.road_revision
		_terrain_revision = doc.terrain_revision
		_basins = basins
	return motion.refresh(doc, camera, navigation.walker)


func _document_changed() -> void:
	var motion_rebuilt := doc.refresh_preview(_refresh_preview)
	walkers.refresh(doc.presentation.get("walkers", []), navigation.walker, camera,
			doc.traffic_seed, doc.traffic_variation)
	_sync_lighting(motion_rebuilt)
	var display_name := doc.title
	if display_name == "Без названия" and not doc.file_path.is_empty():
		display_name = doc.file_path.get_file().get_basename()
	shell.title.text = ("%s  •" if doc.dirty else "%s") % display_name
	shell.title.tooltip_text = doc.file_path
	get_window().title = "%s — Редактор Luma Bay" % shell.title.text
	panels.viewpoints.configure(doc.presentation)
	panels.refresh_scene()
	_selection_changed()
	_view_dirty = true


func _sync_lighting(nodes_rebuilt: bool) -> void:
	var large := is_instance_valid(_geometry) or (
		is_instance_valid(doc._content) and doc.layout.pieces.size() >= RoadLod.LARGE_PLAN)
	var lamps := [doc.road_revision, doc.object_model_revisions.get("marina_streetlamp"), large]
	# Restarting transport can replace all platform markers even when
	# the number of stations and the road layout stay the same.
	if nodes_rebuilt or _lamp_inputs != lamps:
		_lamp_inputs = lamps
		lighting.configure_plan(large, true)
	var shops := [doc.road_revision, doc.presentation.get("lit_storefronts")]
	for id: String in StorefrontPreview.FIXTURES:
		shops.append(doc.object_model_revisions.get(id))
	if _storefront_inputs == shops:
		return
	_storefront_inputs = shops
	var storefronts := StorefrontPreview.fixtures(doc.layout.roadside_objects())
	if doc.presentation.get("lit_storefronts", false):
		storefronts.append_array(StorefrontPreview.fixtures(doc.objects))
	if _storefronts != storefronts:
		_storefronts = storefronts
		lighting.follow(camera, [], motion, _storefronts)


func _selection_changed() -> void:
	panels.show_selection()
	var s := doc.selection
	outline.selected = null if s.is_empty() else doc.node_for(s.kind, s.index)
	if is_instance_valid(_geometry):
		_geometry.select(outline.selected)
	outline.bounds = AABB() if s.is_empty() else doc.local_bounds(s.kind, s.index)
	outline.queue_redraw()


func _update_history() -> void:
	shell.set_history(doc.can_undo(), doc.can_redo())


func _choose_asset(id: String) -> void:
	if _sounds: _sounds.cue("browse")
	placement.choose(id)
	canvas.grab_focus()
	_tool_changed()


func _tool_changed() -> void:
	shell.set_tool(placement.mode)
	_status_until = 0
	_view_dirty = true
	_show_hint()


func _edit_fields(position_: Vector3, yaw: float, scale_num: float) -> void:
	var s := doc.selection
	if s.is_empty(): return
	placement.finish_drag(false)
	var data := doc.entry(s.kind, s.index)
	var ok := true
	if s.kind == "object" and not is_equal_approx(scale_num, data.scale_num):
		ok = doc.set_object_scale(s.index, scale_num)
	else:
		ok = doc.set_transform(s.kind, s.index, position_, yaw)
	if not ok:
		panels.show_selection()
		notice("Положение или размер недоступны.")


func _curve_settings(profile: String, rise: float) -> void:
	if profile != roads.profile:
		if placement.mode == "curve":
			roads.set_curve(profile)
		else:
			roads.profile = profile
	roads.set_rise(rise)
	_view_dirty = true


func _display_setting(key: String, value: Variant) -> void:
	match key:
		"grid": ground.material.set_shader_parameter("show_grid", value)
		"snap": placement.snap = value
		"step":
			placement.grid_step = value
			ground.material.set_shader_parameter("grid_step", value)
		"evening": _set_evening(value)
	if key in ["snap", "step"]:
		roads.set_grid(placement.snap, placement.grid_step)
	_view_dirty = true


func _set_evening(on: bool) -> void:
	set_time_minutes(Lighting.Clock.EVENING_MINUTES if on else Lighting.Clock.DAY_MINUTES)


func set_time_minutes(minutes: int) -> void:
	lighting.set_time_minutes(minutes)
	panels.time_slider.set_time_minutes(time_minutes)
	shell.mode_buttons.sun.set_pressed_no_signal(evening)
	panels.controls.evening.set_pressed_no_signal(evening)


func _replace_plan(id: String) -> void:
	placement.set_mode("select")
	navigation.set_walking(false)
	var error := doc.new_starter() if id == "starter" else doc.new_empty()
	if error != OK:
		notice("Не удалось открыть план. %s" % error_string(error))
		return
	if id == "starter":
		navigation.frame_from(START_EYE, START_FOCUS)
	else:
		navigation.frame(Vector3.ZERO, 85)
	set_time_minutes(time_minutes)
	_tool_changed()


func _frame_selection() -> void:
	var s := doc.selection
	if s.is_empty():
		notice("Сначала выбери объект на карте или во вкладке «Сцена».")
		return
	var box := doc.bounds_for(s.kind, s.index)
	navigation.frame(box.get_center(), maxf(4.0, box.size.length() * 1.30))


func _visit_view(eye: Vector3, focus: Vector3, title: String) -> void:
	navigation.frame_from(eye, focus)
	canvas.grab_focus()
	notice(title)


func _frame_all() -> void:
	var all := doc.entries()
	if all.is_empty():
		navigation.frame(Vector3.ZERO, 85)
		return
	var first: Dictionary = all[0]
	var box := doc.bounds_for(first.kind, first.index)
	for i in range(1, all.size()):
		box = box.merge(doc.bounds_for(all[i].kind, all[i].index))
	navigation.frame(box.get_center(), maxf(6, box.size.length() * 1.13))


func _camera_moved(position_: Vector3) -> void:
	shell.coords.text = "X  %.1f     Y  %.1f     Z  %.1f" % [position_.x, position_.y, position_.z]
	outline.queue_redraw()
	_view_dirty = true


func _walking_changed(on: bool) -> void:
	_suspend_edit()
	_status_until = 0
	shell.set_walking(on)
	if on: shell.set_focus_view(false)
	outline.reticle = on
	outline.queue_redraw()
	_view_dirty = true
	_show_hint()


func _clean_view(on: bool) -> void:
	_suspend_edit()
	outline.show_selection = not on
	outline.queue_redraw()
	roads.preview.visible = not on and roads.active
	outline.visible = not on
	_view_dirty = true


func _walk_tools(on: bool) -> void:
	_suspend_edit()
	navigation.set_walk_tools(on)
	shell.set_walk_tools(on)
	outline.reticle = not on
	outline.queue_redraw()
	_view_dirty = true
	_show_hint()


func _process(_delta: float) -> void:
	if _status_until and Time.get_ticks_msec() >= _status_until:
		_status_until = 0
		_show_hint()
	if files.visible or confirm.visible or shell.focus_view:
		return
	var reticle := navigation.walking and not navigation.walk_tools_open
	var over := reticle or get_viewport().gui_get_hovered_control() == canvas or placement.is_dragging()
	if _view_dirty or _was_over_canvas != over or (over and placement.planner):
		if over:
			placement.hover(canvas.size * .5 if reticle else _cursor)
		else:
			placement.leave()
		_view_dirty = false
	_was_over_canvas = over


func _canvas_input(event: InputEvent) -> void:
	if files.visible or confirm.visible: return
	if event is InputEventMouse:
		_cursor = event.position
	if navigation.handle_view(event):
		canvas.accept_event()
		return
	if shell.focus_view: return
	if event is InputEventMouseMotion:
		placement.hover(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: canvas.grab_focus()
		placement.click(event.position, event.pressed, event.double_click)
		canvas.accept_event()


func _input(event: InputEvent) -> void:
	if not is_node_ready() or files.visible or confirm.visible: return
	var reticle := navigation.walking and not navigation.walk_tools_open
	if reticle and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		placement.click(canvas.size * .5, event.pressed, event.double_click)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var action := ""
	if (event.ctrl_pressed or event.meta_pressed) and (not typing or key == KEY_S):
		if typing and key == KEY_S: get_viewport().gui_release_focus()
		match key:
			KEY_Z: action = "redo" if event.shift_pressed else "undo"
			KEY_Y: action = "redo"
			KEY_D: action = "duplicate"
			KEY_S: action = "save_as" if event.shift_pressed else "save"
			KEY_O: action = "open"
			KEY_N: action = "new"
	elif typing:
		if key == KEY_ESCAPE:
			get_viewport().gui_release_focus()
			get_viewport().set_input_as_handled()
		return
	elif not event.alt_pressed:
		match key:
			KEY_TAB: action = "focus_view"
			KEY_ESCAPE: action = "back"
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				action = Shell.TOOLS.keys()[key - KEY_1]
			KEY_ENTER, KEY_KP_ENTER:
				if placement.planner: action = "finish_plan"
				elif placement.mode == "pave": action = "finish_paving"
			KEY_R: action = "rotate_part"
			KEY_F: action = "frame"
			KEY_L: action = "evening"
			KEY_DELETE: action = "delete"
			KEY_HOME: action = "fit"
			KEY_PAGEUP, KEY_PAGEDOWN:
				if not navigation.walking and not placement.is_dragging() and panels.viewpoints.visible:
					panels.viewpoints.step(1 if key == KEY_PAGEDOWN else -1)
					get_viewport().set_input_as_handled()
	if not action.is_empty():
		if shell.focus_view and action not in ["focus_view", "back", "evening", "fit", "frame", "save", "save_as", "open", "new"]:
			return
		command(action)
		get_viewport().set_input_as_handled()


func command(id: String) -> void:
	if id.begins_with("toggle_"):
		var panel := id.trim_prefix("toggle_")
		shell.set_panel(panel, not shell.opened[panel])
		return
	if id in Shell.TOOLS:
		if id == "place" and placement.asset.is_empty():
			if navigation.walking and not navigation.walk_tools_open: _walk_tools(true)
			shell.set_panel("catalog", true)
			shell.set_tool(placement.mode)
			notice("Выбери модель в каталоге.")
			return
		var panel := "paving" if id == "pave" else id
		if id == "pave" or id in placement.planners:
			if navigation.walking and not navigation.walk_tools_open: _walk_tools(true)
		placement.set_mode(id)
		if (id == "pave" or placement.planner) and shell.active[1] != panel:
			shell.set_panel(panel, true)
		canvas.grab_focus()
		_tool_changed()
		return
	match id:
		"finish_plan":
			if placement.planner: placement.planner.finish()
		"finish_paving":
			if placement.mode == "pave": placement.paving.finish()
		"edit_paving":
			if doc.selection.get("kind") == "surface":
				command("pave")
				placement.paving.edit(doc.selection.index)
		"inspector": shell.set_panel("inspector", true)
		"walk":
			if navigation.walking and navigation.walk_tools_open:
				_walk_tools(false)
			elif not navigation.set_walking(true):
				shell.set_walking(false)
				notice("Для прогулки наведи камеру на доступную поверхность.")
		"flight":
			navigation.set_walking(false)
			shell.mode_buttons.flight.set_pressed_no_signal(true)
		"focus_view":
			if navigation.walking:
				_walk_tools(not navigation.walk_tools_open)
			else:
				shell.set_focus_view(not shell.focus_view)
		"evening": _set_evening(not evening)
		"time_of_day":
			shell.set_panel("view", true)
			panels.time_slider.slider.grab_focus.call_deferred()
		"show_fps": shell.fps_counter.set_enabled(not shell.fps_counter.visible)
		"back":
			if placement.planner:
				if not placement.planner.cancel(): command("select")
				else: _tool_changed()
			elif placement.is_dragging():
				placement.finish_drag(false)
			elif placement.mode == "pave" and placement.paving.back():
				_view_dirty = true
			elif roads.back():
				_view_dirty = true
			elif navigation.walking:
				if navigation.walk_tools_open: _walk_tools(false)
				else: navigation.set_walking(false)
			elif shell.focus_view: shell.set_focus_view(false)
			else:
				if placement.mode == "select": doc.clear_selection()
				else: command("select")
		"rotate_part":
			placement.rotate_piece()
			_view_dirty = true
		"frame": _frame_selection()
		"fit": _frame_all()
		"undo", "redo", "delete", "duplicate":
			placement.finish_drag(false)
			if id == "undo": doc.undo()
			elif id == "redo": doc.redo()
			elif not doc.selection.is_empty():
				var s := doc.selection
				if id == "delete": doc.remove(s.kind, s.index)
				else: doc.duplicate_selection(Vector3.BACK * (doc.bounds_for(s.kind, s.index).size.z + 1.0))
		"new", "starter", "open", "paving_example", "northspan_example": _guard(id)
		"save":
			if doc.file_path.is_empty(): _file_dialog("save_as")
			else: _file_result("save_as", doc.file_path)
		"save_as", "export": _file_dialog(id)
		"play", "play_plan", "catalog_3d", "workshop", "district", "villa":
			_suspend_edit()
			modes.open.call_deferred(id)


func notice(message: String) -> void:
	_status_until = Time.get_ticks_msec() + 4200
	shell.status.text = message


func _show_hint() -> void:
	if _status_until > Time.get_ticks_msec(): return
	if placement.planner:
		shell.status.text = placement.planner.hint()
	elif navigation.walking:
		shell.status.text = "Пешком   ·   Tab — вернуться к ходьбе" if navigation.walk_tools_open else "Пешком   ·   WASD — идти    Пробел — прыжок    Tab — инструменты    Esc — полёт"
	elif roads.active:
		shell.status.text = roads.hint
	elif placement.mode == "pave":
		shell.status.text = placement.paving.hint()
	else:
		shell.status.text = {"select":"ЛКМ — выбрать    Колесо — масштаб    ПКМ — обзор    WASD — движение    Q / E — высота",
				"place":"ЛКМ — поставить    R — повернуть    Esc — закончить",
				"move":"Тяни объект по плоскости или за цветную ось    Esc — отменить",
				"rotate":"Тяни объект или кольцо    Shift — шаг 15°    Esc — отменить"}.get(placement.mode, "")


func _make_dialogs() -> void:
	for window: Window in [files, confirm]:
		window.transient = true
		window.exclusive = true
		window.theme = shell.theme
		add_child(window)
		window.visibility_changed.connect(_modal_changed)
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.file_selected.connect(func(path: String) -> void: _file_result(_file_action, path))
	confirm.title = "Несохранённые изменения"
	confirm.dialog_text = "В плане есть изменения. Продолжить без сохранения?"
	confirm.ok_button_text = "Продолжить"
	confirm.get_cancel_button().text = "Отмена"
	confirm.confirmed.connect(func() -> void: _guarded_action.call_deferred(_pending))


func _modal_changed() -> void:
	navigation.set_enabled(not files.visible and not confirm.visible)
	_suspend_edit()


func _guard(id: String) -> void:
	if doc.dirty:
		_pending = id
		confirm.popup_centered(Vector2i(394, 130))
	else:
		_guarded_action(id)


func _guarded_action(id: String) -> void:
	match id:
		"quit": get_tree().quit()
		"open": _file_dialog(id)
		"paving_example": _file_result(id, PAVING_EXAMPLE)
		"northspan_example": _file_result(id, NORTHSPAN_EXAMPLE)
		"new", "starter": _replace_plan(id)


func _file_dialog(id: String) -> void:
	_file_action = id
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE if id == "open" else FileDialog.FILE_MODE_SAVE_FILE
	files.title = {"open":"Открыть план", "export":"Экспортировать сцену Godot", "save_as":"Сохранить план"}[id]
	files.filters = PackedStringArray(["*.tscn ; Сцена Godot"] if id == "export" else ["*.json ; План города или дорог"])
	var folder := doc.file_path.get_base_dir() if not doc.file_path.is_empty() else "user://"
	if id == "export": folder = "res://scenes"
	files.current_dir = ProjectSettings.globalize_path(folder)
	var basename := doc.file_path.get_file().get_basename() if not doc.file_path.is_empty() else "district"
	files.current_file = "" if id == "open" else basename + (".tscn" if id == "export" else ".json")
	files.popup_centered_clamped(Vector2i(680, 460), .9)


func _file_result(id: String, path: String) -> void:
	var error := OK
	var opening := id in ["open", "island_example", "paving_example", "northspan_example"]
	# Direct Ctrl+S on an existing plan bypasses the modal dialog. Roll back
	# a held brush before saving the committed document and notifying tools.
	placement.finish_drag(false)
	if opening:
		error = doc.load_json(path, id != "open")
		if error == OK:
			navigation.set_walking(false)
			command("select")
			var view: Dictionary = doc.presentation.get("camera", {})
			# A plan can propose light for its opening shot. Keep an existing
			# evening session or a time the visitor has set on the slider.
			if view.has("minutes") and time_minutes == Lighting.Clock.DAY_MINUTES:
				set_time_minutes(int(view.minutes))
			if view.is_empty():
				_frame_all()
			else:
				navigation.frame_from(Vector3(view.eye[0], view.eye[1], view.eye[2]),
						Vector3(view.focus[0], view.focus[1], view.focus[2]))
			if view.has("station"):
				_preview_arrivals(motion.actors, view.station)
	elif id == "export":
		if path.get_extension().is_empty(): path += ".tscn"
		error = doc.export_scene(ProjectSettings.localize_path(path))
	else:
		if path.get_extension().is_empty(): path += ".json"
		error = doc.save_json(path)
	if error == OK:
		var done: String = {"open":"Открыт план", "island_example":"Открыт пример", "paving_example":"Открыт пример", "northspan_example":"Открыт пример", "save_as":"Сохранён план", "export":"Сохранена сцена"}[id]
		if not opening and _sounds:
			_sounds.cue("save")
		notice("%s · %s" % [done, path.get_file()])
	else:
		var detail := doc.load_problem if opening else ""
		notice("Ошибка файла · %s · %s" % [path.get_file(), detail if not detail.is_empty() else error_string(error)])


## Let the trains enter the opening view on the two real approaches. Only
## the editor preview moves. Play and export keep the scheduled departure.
static func _preview_arrivals(actors: Array, station: String) -> void:
	for train in actors:
		if train.mode != "rail":
			continue
		var line = train.path
		var names: Variant = line.get("station_names")
		if names == null or not line.loop or line.stations.size() < 2:
			continue
		var stop: int = names.find(station)
		if stop < 0 or stop >= line.stations.size():
			continue
		var platform: float = line.stations[stop]
		var section := fposmod(platform - line.stations[stop - 1], line.length)
		var approach := minf(66.0, section * .4)
		train.place(platform - approach)
		train.dwell = 0.0
		train.speed = minf(8.0, train.cruise)


func _exit_tree() -> void:
	get_tree().auto_accept_quit = _quit_policy
