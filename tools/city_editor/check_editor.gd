extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const SCENE := preload("res://scenes/city_editor.tscn")
const OUTPUT := "res://.godot/city-editor-qa"
var app: Editor
var errors: Array[String] = []
var checks := 0
var capture := false
var output := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)
		push_error(message)


func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1440, 900)
	output = OUTPUT.path_join("headless" if DisplayServer.get_name() == "headless" else RenderingServer.get_current_rendering_method())
	DirAccess.make_dir_recursive_absolute(output)
	app = SCENE.instantiate()
	app.remember_panels = false
	root.add_child(app)
	await _settle()
	_check(ProjectSettings.get_setting("application/run/main_scene") == SCENE.resource_path, "F5 opens the city editor")
	_check(app.doc.title == Editor.Document.Starter.TITLE and app.doc.layout.pieces.size() > 10 and app.doc.objects.size() > 35,
			"Marea opens with individually editable road sections and objects")
	var file: PopupMenu = app.shell.menu.file
	var actions: Array = []
	for i in file.item_count:
		if not file.is_item_separator(i):
			actions.append(file.get_item_metadata(i))
	_check(actions == ["new", "starter", "northspan_example", "open", "save", "save_as", "export"], "File menu offers the sample districts and document actions")
	_check(app.viewport.size == Vector2i(root.get_visible_rect().size), "Preview renders at native root viewport size")
	_check(app.shell.header.size.y == 32 and app.shell.theme.default_font_size == 12, "32 px header and 12 px menu")
	_check(app.shell.docks[0].visible and not app.shell.docks[1].visible, "Inspector starts closed")
	if capture: await _capture("district")
	app.command("walk")
	await _settle()
	var eye := app.camera.global_position
	_check(app.navigation.walking and absf(eye.y - 1.80) < .07 and eye.z > 8 and eye.z < 10.77,
			"First walk from the startup view lands on the shop street sidewalk")
	app.command("flight")
	_check(not app.navigation.walking and app.camera.is_current(), "Flight returns control to the editor camera")
	app.navigation.frame_from(Editor.START_EYE, Editor.START_FOCUS)
	await _panels()
	await _editing()
	await _files()
	if capture: await _views()
	_lighting_edits()
	print("CITY_EDITOR_UI_CHECK ", JSON.stringify({"checks": checks, "errors": errors,
			"window": [app.viewport.size.x, app.viewport.size.y], "header": app.shell.header.size.y,
			"catalog": app.doc.catalog.entries().size(), "renderer": RenderingServer.get_current_rendering_method()}))
	app.free()
	quit(0 if errors.is_empty() else 1)


func _lighting_edits() -> void:
	const GROUP := &"road_kit_lamp"
	var doc := app.doc
	var lamps := app.lighting
	doc.new_empty()
	doc.presentation.lit_storefronts = true
	var pole := doc.add_object("marina_streetlamp", Vector3.ZERO)
	var shop := doc.add_object("citrus_market", Vector3(15, 0, 0))
	var near := func() -> Array[Node]: return lamps.nearby_road_lamps(Vector3.ZERO, 12, GROUP)
	_check(near.call().size() == 1 and not app._storefronts.is_empty(), "Manual lamp and shop in a new plan")
	var grid := lamps._lamp_cells[GROUP]
	var displays := app._storefront_inputs
	_check(doc.add_object("palisade_bench", Vector3(24, 0, 3)) >= 0 and doc.undo() and doc.redo()
			and lamps._lamp_cells.get(GROUP) == grid and is_same(displays, app._storefront_inputs),
			"Furniture edits preserve the lamp grid and shop inputs")
	_check(doc.save_json(output + "/missing-parent/sub/lamp.json") != OK and doc.dirty
			and lamps._lamp_cells.get(GROUP) == grid and is_same(displays, app._storefront_inputs),
			"A failed save preserves live lighting")
	_check(doc.set_transform("object", pole, Vector3(420, 0, 0), 0) and near.call().is_empty()
			and doc.undo() and near.call().size() == 1 and is_same(displays, app._storefront_inputs),
			"Moving a lamp updates only its grid")
	var original := app._storefronts
	grid = lamps._lamp_cells[GROUP]
	_check(doc.set_object_scale(shop, 1.3) and original != app._storefronts and doc.undo()
			and original == app._storefronts and lamps._lamp_cells.get(GROUP) == grid,
			"Scaling a shop updates its fixtures without replacing the lamp grid")
	_check(doc.set_traffic_options(711, .65) and not lamps._lamp_cells.has(GROUP),
			"Refreshing motion invalidates platform markers")
	var first := near.call()[0] as Node
	_check(doc.bind_stage(app.get_node("%Authored"), app.ground, app.motion) == OK
			and not is_instance_valid(first)
			and near.call() == [doc.node_for("object", pole).get_node("MarinaLens")],
			"Rebinding the same document replaces its marker references")
	var road := doc.add_road("street_tunnel_straight_32", Vector3.ZERO)
	var day := func() -> Array[Node]: return lamps.nearby_road_lamps(Vector3.ZERO, 12, &"road_kit_day_lamp")
	_check(not day.call().is_empty() and doc.set_transform("road", road, Vector3(480, 0, 0), 0)
			and day.call().is_empty() and doc.undo() and not day.call().is_empty()
			and doc.remove("road", road) and day.call().is_empty(), "Moving or removing a tunnel updates daylight lamps")
	_check(doc.new_empty() == OK and near.call().is_empty() and app._storefronts.is_empty(),
			"New plans release lamps and shop displays")


func _settle() -> void:
	await physics_frame
	await physics_frame
	await process_frame


func _event(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = pos
	e.global_position = pos
	e.pressed = down
	root.push_input(e, true)


func _move(pos: Vector2, from: Vector2, held := false) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = pos - from
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e, true)


func _click(pos: Vector2) -> void:
	_move(pos, pos)
	_event(pos, true)
	_event(pos, false)


func _key(code: Key, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.ctrl_pressed = ctrl
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)


func _menu(key: String, id: String) -> void:
	var popup: PopupMenu = app.shell.menu[key]
	for i in popup.item_count:
		if popup.get_item_metadata(i) == id:
			popup.index_pressed.emit(i)
			return
	_check(false, "Menu command " + id)


func _panels() -> void:
	_check(not app.panels.hierarchy.get_root(), "The closed scene tab builds no rows")
	_menu("panels", "toggle_scene")
	_menu("panels", "toggle_inspector")
	await process_frame
	_check(app.shell.active == ["scene", "inspector"], "Scene and explicit inspector in separate docks")
	_scene_rows()
	var right: HBoxContainer = app.shell.strips[1]
	_click((right.get_child(-1) as Control).get_global_rect().get_center())
	_check(not app.shell.opened.inspector and app.shell.opened.scene, "Close inspector with its cross")
	_key(KEY_TAB)
	_check(not app.shell.docks[0].visible and not app.shell.header.visible, "Clean view hides opened panels and header")
	_key(KEY_TAB)
	_check(app.shell.active[0] == "scene" and app.shell.docks[0].visible, "Leaving clean view restores tabs")
	_menu("panels", "toggle_scene")
	_check(app.shell.active[0] == "catalog", "Closing scene reveals catalog")
	await _planning_panels()
	_menu("file", "new")
	_check(app.doc.entries().is_empty(), "File menu creates an empty plan")
	_menu("panels", "toggle_scene")
	_check(app.panels.hierarchy.get_root().get_child_count() == 0, "Replace a document while its scene tab is hidden")
	_menu("panels", "toggle_scene")


func _scene_rows() -> void:
	var tree := app.panels.hierarchy
	var count := 0
	var closed := 0
	for group in tree.get_root().get_children():
		var expected := int(group.get_text(1))
		if group.collapsed and expected > 1:
			closed += 1
			_check(group.get_child_count() == 1, "Closed group reserves only its expansion arrow")
		group.collapsed = false
		_check(group.get_child_count() == expected, "Expanding creates the exact number of rows")
		for row in group.get_children():
			var data: Dictionary = row.get_metadata(0)
			var item := app.doc.entry(data.kind, data.index)
			_check(row.get_text(0) == item.name and group.get_text(0) == item.category, "Match row title and index")
			count += 1
	_check(count == app.doc.entries().size() and closed > 0, "Every placement belongs to one group")
	app.doc.select("object", 0)
	var selected := tree.get_selected()
	_check(selected and selected.get_metadata(0) == app.doc.selection, "Highlight a scene selection")
	app.panels.refresh_scene()
	_check(is_instance_valid(selected) and tree.get_selected() == selected, "Reuse rows on a refresh")
	var search := app.panels.find_scene
	search.text = "impossible_id_0"
	search.text_changed.emit(search.text)
	_check(not tree.get_selected() and not tree.get_root().get_child_count(), "Filtering hides a selected entry")
	search.text = ""
	search.text_changed.emit(search.text)
	_check(tree.get_selected().get_metadata(0) == app.doc.selection, "Clearing search restores the selection")
	app.doc.clear_selection()


func _planning_panels() -> void:
	var dock: PanelContainer = app.shell.docks[1]
	var strip: HBoxContainer = app.shell.strips[1]
	var ids := ["inspector", "road", "paving", "terrain", "plantings", "routes", "view"]
	for id: String in ids:
		_menu("panels", "toggle_" + id)
		if id in app.placement.planners:
			_check(app.placement.mode == id, "Opening panel activates " + id)
	await _settle()
	_check(app.placement.mode == "select" and strip.get_child_count() == 8, "Switching to View stops the tool and keeps all seven tabs")
	for id: String in app.placement.planners:
		var shortcut := str(Editor.Shell.TOOLS.keys().find(id) + 1)
		var button: Button = app.shell.tool_buttons[id]
		_check(button.tooltip_text.contains(shortcut) and button.tooltip_text.contains(Editor.Shell.PANELS[id]),
				"Toolbar names the command and shortcut for " + id)
		_menu("tools", id)
		await _settle()
		var pane: Control = app.shell.panes[id]
		var tab := strip.get_child(ids.find(id)) as Button
		var text_width := tab.get_theme_font("font").get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_check(pane.is_visible_in_tree() and app.placement.mode == id and button.button_pressed
				and app.placement.planner.size == app.canvas.size, "Menu, overlay and panel agree for " + id)
		_check(dock.size.x == 258 and dock.get_global_rect().encloses(strip.get_global_rect())
				and dock.get_global_rect().encloses(pane.get_global_rect()) and tab.size.x >= text_width + 8,
				"Seven tabs and active caption fit the 258 px dock for " + id)
	_click((strip.get_child(ids.find("terrain")) as Control).get_global_rect().get_center())
	await _settle()
	_check(app.placement.mode == "terrain", "Tab icon switches tools")
	_click((strip.get_child(-1) as Control).get_global_rect().get_center())
	_check(not app.shell.opened.terrain and app.placement.mode == "select" and not app.placement.planners.terrain.visible,
			"Close a planning tool with its cross")
	for id: String in ids:
		app.shell.set_panel(id, false)


func _editing() -> void:
	app.navigation.frame_from(Vector3(15, 23, 24), Vector3.ZERO)
	await _settle()
	app.panels.find_asset.text = "palisade_bench"
	app.panels.find_asset.text_changed.emit("palisade_bench")
	var row := app.panels.catalog.get_root().get_first_child().get_first_child()
	row.select(0)
	_check(app.placement.mode == "place" and app.placement.asset == "palisade_bench", "Catalog search selects a placeable asset")
	var curb := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(.35, .3, 2)
	shape.shape = box_shape
	curb.add_child(shape)
	curb.position = Vector3(3.38, .15, 0)
	app.stage.add_child(curb)
	await _settle()
	var curb_pixel := app.outline.screen(Vector3(3.38, .30, 0))
	_check(app.placement.surface(curb_pixel).y > .29 and app.placement._object_position(curb_pixel).distance_to(Vector3(3, 0, 0)) < .01,
			"After grid snapping the base rests on the actual surface")
	curb.free()
	var centre := app.canvas.size * .5
	_click(centre)
	await _settle()
	_check(app.doc.objects.size() == 1, "Left click places one real object")
	if app.doc.objects.is_empty(): return
	app.placement.hover(centre)
	_check(not app.placement._ghost.visible, "Placed object is visible without a ghost at the same cursor")
	_key(KEY_1)
	var box := app.doc.bounds_for("object", 0)
	_click(app.outline.screen(box.get_center()))
	_check(app.doc.selection == {"kind":"object", "index":0} and not app.shell.opened.inspector, "Ray selection keeps the inspector closed")
	_key(KEY_3)
	var start := app.outline.gizmo_origin()
	var length := app.outline.axis_size()
	var pixel := app.outline.screen(start + Vector3.RIGHT * length * .82)
	var end := app.outline.screen(start + Vector3.RIGHT * length * 1.65)
	_move(pixel, pixel)
	_event(pixel, true)
	_move(end, pixel, true)
	_event(end, false)
	var moved := app.doc.entry("object", 0)
	_check(moved.position.x >= 1 and absf(moved.position.z) < .02, "Gizmo drag moves along world X")
	_key(KEY_Z, true)
	_check(app.doc.objects.size() == 1 and app.doc.entry("object", 0).position.length() < .02, "A complete drag has one undo step")
	_key(KEY_Y, true)
	_key(KEY_4)
	var pivot := app.outline.gizmo_origin()
	length = app.outline.axis_size()
	pixel = app.outline.screen(pivot + Vector3.RIGHT * length)
	end = app.outline.screen(pivot + Vector3.BACK * length)
	_move(pixel, pixel)
	_event(pixel, true)
	_move(end, pixel, true)
	_event(end, false)
	_check(absf(absf(app.doc.entry("object", 0).yaw) - 90) < 1, "Dragging the rotation ring updates the real pivot")
	_menu("panels", "toggle_inspector")
	app.panels.fields["Поворот, °"].value = 35
	app.panels.fields["Масштаб"].value = 1.25
	_check(is_equal_approx(app.doc.entry("object", 0).yaw, 35) and app.doc.entry("object", 0).scale_num == 1.25, "Inspector updates pose and scale")
	_key(KEY_D, true)
	_check(app.doc.objects.size() == 2, "Duplicate selection")
	_key(KEY_DELETE)
	_check(app.doc.objects.size() == 1, "Delete selection")
	_menu("file", "new")
	_check(app.confirm.visible and app.doc.objects.size() == 1, "Dirty plan is protected")
	app.confirm.hide()
	_key(KEY_5)
	_check(app.roads.active and app.roads.curve_mode, "Free curves available from toolbar")
	_key(KEY_1)
	_key(KEY_L)
	_check(app.lighting.evening and app.panels.controls.evening.button_pressed, "Day and evening synchronized")
	_key(KEY_L)


func _files() -> void:
	var path := ProjectSettings.globalize_path(output.path_join("ui-district.json"))
	var scene := output.path_join("ui-district.tscn")
	_key(KEY_S, true)
	_check(app.files.visible and app.files.file_mode == FileDialog.FILE_MODE_SAVE_FILE, "Save dialog for new document")
	app.files.hide()
	app.files.file_selected.emit(path)
	_check(not app.doc.dirty and app.doc.file_path == path and FileAccess.file_exists(path), "Save creates a reusable JSON plan")
	_menu("file", "export")
	app.files.hide()
	app.files.file_selected.emit(ProjectSettings.globalize_path(scene))
	_check(ResourceLoader.load(scene, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) is PackedScene, "Export yields a Godot scene")
	_menu("file", "new")
	_menu("file", "open")
	_check(app.files.visible and app.files.file_mode == FileDialog.FILE_MODE_OPEN_FILE, "Open existing plan dialog")
	app.files.hide()
	app.files.file_selected.emit(path)
	_check(app.doc.objects.size() == 1 and is_equal_approx(app.doc.entry("object", 0).get("scale_num", 0), 1.25), "Reopening restores the actual edit")
	_menu("file", "northspan_example")
	_check(app.doc.title == "Улицы и каналы Northspan" and app.doc.file_path.is_empty(), "Road sample opens as a new document")
	await _settle()


func _views() -> void:
	for id: String in ["inspector", "road", "view", "scene"]:
		app.shell.set_panel(id, false)
	app.panels.find_asset.clear()
	app.panels.find_asset.text_changed.emit("")
	app.command("starter")
	app.doc.select("object", 0)
	app.command("inspector")
	app.command("move")
	await _capture("inspector")
	app.command("select")
	app.doc.clear_selection()
	app.shell.set_panel("inspector", false)
	await _settle()
	app.command("walk")
	_check(app.navigation.walking, "Walk into the actual district")
	app._status_until = 0
	app._show_hint()
	await _capture("walk")
	app.command("flight")
	app.navigation.frame_from(Editor.START_EYE, Editor.START_FOCUS)
	app.command("evening")
	await _capture("district-evening")


func _capture(id: String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.get_width() == app.viewport.size.x, "Native screenshot " + id)
	if frame:
		_check(frame.save_jpg(output.path_join(id + ".jpg"), .94) == OK, "Write screenshot " + id)
