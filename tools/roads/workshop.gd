extends Control

signal plan_synced

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Overlay := preload("res://tools/roads/port_overlay.gd")
const Overlap := preload("res://tools/roads/road_overlap.gd")
const CurveTool := preload("res://tools/roads/curve_tool.gd")
const Ground := preload("res://scripts/roads/portal_ground.gd")
const Shoreline := preload("res://scripts/roads/shoreline.gd")
const Foundations := preload("res://scripts/roads/kit_foundations.gd")
const ICONS := preload("res://assets/roads/plan_icons.png")
const HINT := "ЛКМ по кругу — выбрать стык   ·   ЛКМ с движением — обзор   ·   СКМ — сдвиг   ·   Колесо — масштаб"
const HISTORY_LIMIT := 48
const VIEWS := [["Монорельс", "avenue_monorail_straight_32"], ["Портал", "street_tunnel_portal"],
		["В тоннеле", "street_tunnel_straight_32"], ["Пешеходный пассаж", "path_block_passage"],
		["Парк", "park_fork"], ["Развязка", "stack_interchange"], ["Под эстакадой", "stack_interchange"]]
enum FileAction { OPEN, SAVE, EXPORT }

@onready var palette: ItemList = %Palette
@onready var category: OptionButton = %Category
@onready var overlay: Overlay = %PortOverlay
@onready var camera: Camera3D = %Camera
@onready var stage: Node3D = %Stage
@onready var files: FileDialog = %Files
@onready var model_catalog: Window = %ModelCatalogWindow

var layout := Layout.new()
var part_id := "avenue_straight_32"
var target := -1
var input_slot := 0
var _first_yaw := 0.0
var _valid_slots: Array[int] = []
var _placed := Node3D.new()
var _overlap := Overlap.new()
var drawing := CurveTool.new()
var _floor_mesh: PlaneMesh
var _cuts := []
var _grid_mode := false
var _grid_at := Vector3.ZERO
var _grid_level_edited := false
var _selected_piece := -1
var _highlight := StandardMaterial3D.new()
var _ghost: Node3D
var _ghost_id := ""
var _tint := StandardMaterial3D.new()
var _lighting := Lighting.new()
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _file_action := FileAction.OPEN
var _draft_path := ""
var _focus := Vector3.ZERO
var _yaw := deg_to_rad(-20)
var _pitch := deg_to_rad(37)
var _span := 120.0
var _orbit_perspective := false
var _pressed_at := Vector2.ZERO
var _dragging := false
var _flying := false
var _at_landmark := false
var _fly_pitch := 0.0
var _fly_yaw := 0.0


func _ready() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	preload("res://tools/preview_window.gd").fit(get_window(), "--workshop-resolution=")
	stage.add_child(_lighting)
	_lighting.follow(camera, [], null)
	_placed.name = "Pieces"
	stage.add_child(_placed)
	_floor_mesh = stage.get_node("Floor").mesh
	overlay.camera = camera
	%Preview.texture = camera.get_viewport().get_texture()
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.albedo_color = Color(.43, .9, .74, .40)
	_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight.albedo_color = Color(.97, .73, .32, .25)
	set_process(false)
	%Evening.set_pressed_no_signal(_lighting.evening)
	%Evening.toggled.connect(_lighting.set_evening)
	model_catalog.force_native = DisplayServer.get_name() != "headless"
	model_catalog.close_requested.connect(_close_catalog)
	%ModelCatalog.pressed.connect(_open_catalog)
	%New.pressed.connect(_new_plan)
	%Example.pressed.connect(_restore_example)
	%NetworkExample.pressed.connect(_network_example)
	%Open.pressed.connect(_file_dialog.bind(FileAction.OPEN))
	%Save.pressed.connect(_file_dialog.bind(FileAction.SAVE))
	%Export.pressed.connect(_file_dialog.bind(FileAction.EXPORT))
	files.file_selected.connect(_file_selected)
	%Undo.pressed.connect(_history.bind(false))
	%Redo.pressed.connect(_history.bind(true))
	%Delete.pressed.connect(_remove_selected)
	%OnGrid.toggled.connect(_set_grid)
	%GridHeight.value_changed.connect(func(value: float) -> void:
		_grid_at.y = value
		_grid_level_edited = true
		_update_preview())
	%GridYaw.value_changed.connect(func(value: float) -> void:
		_first_yaw = deg_to_rad(value)
		_update_preview())
	%Fly.toggled.connect(_set_flight)
	%PreviousPort.pressed.connect(_cycle_target.bind(-1))
	%NextPort.pressed.connect(_cycle_target.bind(1))
	%Rotate.pressed.connect(_rotate_input)
	%Place.pressed.connect(place)
	%Fit.pressed.connect(frame_all)
	%FramePort.pressed.connect(frame_port)
	%Top.toggled.connect(_top_view)
	overlay.gui_input.connect(_view_input)
	overlay.resized.connect(_resize_preview)
	get_window().size_changed.connect(_resize_preview)
	_resize_preview()
	category.add_item("Все секции")
	var groups := []
	for part: Dictionary in Parts.PARTS.values():
		if not groups.has(part.category):
			groups.append(part.category)
			category.add_item(part.category)
	category.item_selected.connect(_filter)
	palette.item_selected.connect(_select_row)
	palette.item_activated.connect(func(_row: int) -> void: place())
	drawing.setup(self)
	%Landmark.item_selected.connect(_landmark)
	_seed_network()
	_filter(0)
	_refresh()
	_status(HINT)
	_network_view.call_deferred()


func _open_catalog() -> void:
	if model_catalog.visible:
		model_catalog.grab_focus()
		return
	if not model_catalog.get_child_count():
		var browser := load("res://scenes/asset_browser.tscn") as PackedScene
		model_catalog.add_child(browser.instantiate())
	if _flying:
		_set_flight(false)
	if model_catalog.force_native:
		model_catalog.popup_centered_clamped(model_catalog.size, .92)
	else:
		model_catalog.show()


func _close_catalog() -> void:
	model_catalog.hide()
	if model_catalog.force_native:
		get_window().grab_focus()
	%ModelCatalog.grab_focus()


func _filter(group: int) -> void:
	palette.clear()
	for id: String in Parts.PARTS:
		var part: Dictionary = Parts.PARTS[id]
		if group > 0 and category.get_item_text(group) != part.category:
			continue
		var icon := AtlasTexture.new()
		icon.atlas = ICONS
		var n: int = part.icon
		icon.region = Rect2((n % 4) * 64, floori(n / 4.0) * 42, 64, 42)
		var row := palette.add_item(part.title, icon)
		palette.set_item_metadata(row, id)
		palette.set_item_tooltip(row, "%s\n%s" % [part.title, id])
	var selected := 0
	for row in palette.item_count:
		if palette.get_item_metadata(row) == part_id:
			selected = row
	palette.select(selected)
	_select_row(selected)


func _select_row(row: int) -> void:
	part_id = palette.get_item_metadata(row)
	if (layout.pieces.is_empty() or _grid_mode) and not _grid_level_edited:
		_grid_at.y = _default_level()
	input_slot = 0
	_status(HINT)
	_update_preview()


func _snapshot() -> Dictionary:
	return {"pieces": layout.pieces.duplicate(), "target": target, "yaw": _first_yaw, "path": _draft_path,
			"grid": _grid_mode, "at": _grid_at, "level_edited": _grid_level_edited}


func _checkpoint() -> void:
	_undo.append(_snapshot())
	if _undo.size() > HISTORY_LIMIT:
		_undo.pop_front()
	_redo.clear()


func _history(forward: bool) -> void:
	var source := _redo if forward else _undo
	var other := _undo if forward else _redo
	if source.is_empty():
		return
	drawing.reset()
	other.append(_snapshot())
	var saved: Dictionary = source.pop_back()
	layout.pieces.assign(saved.pieces)
	layout.rebuild_ports()
	target = saved.target
	_first_yaw = saved.yaw
	_draft_path = saved.path
	_grid_mode = saved.grid
	_grid_at = saved.at
	_grid_level_edited = saved.level_edited
	_select_piece(-1)
	_refresh()
	_status("Действие повторено" if forward else "Действие отменено")


func _new_plan() -> void:
	_checkpoint()
	drawing.reset()
	layout.pieces.clear()
	layout.rebuild_ports()
	_first_yaw = 0.0
	_grid_mode = false
	_grid_level_edited = false
	_grid_at = Vector3(0, _default_level(), 0)
	_select_piece(-1)
	_draft_path = ""
	target = -1
	_refresh()
	frame_all()
	_status("Выбери первую секцию и нажми Enter.")


func _outward_slot(id: String, x: float, z: float) -> int:
	var direction := Vector3(x, 0, z)
	var best := 0
	for i in Parts.PARTS[id].ports.size():
		if Layout.local_port(id, i).basis.x.dot(direction) > Layout.local_port(id, best).basis.x.dot(direction):
			best = i
	return best


func _example_link(parent: int, outlet: int, id: String, inlet: int = 0) -> int:
	return layout.add_piece(id, Layout.snap(id, inlet, layout.port_at(parent, outlet)))


func _seed_example() -> void:
	layout.pieces.clear()
	var start := "avenue_street_t"
	layout.add_piece(start, Transform3D.IDENTITY)
	var bend := _example_link(0, _outward_slot(start, -1, 0), "avenue_curve_right_45")
	var entry := _example_link(bend, 1, "avenue_straight_16")
	var side := _example_link(0, _outward_slot(start, 0, 1), "street_straight_32")
	_example_link(side, 1, "street_turnaround")
	var lower := _example_link(0, _outward_slot(start, 1, 0), "avenue_ramp_4")
	var upper := _example_link(lower, 1, "avenue_ramp_4")
	var approach := _example_link(upper, 1, "northspan_approach")
	_example_link(approach, 1, "northspan_crossing")
	target = layout.find_open(entry, 1)


func _restore_example() -> void:
	_checkpoint()
	drawing.set_active(false)
	_draft_path = ""
	_grid_mode = false
	_select_piece(-1)
	_seed_example()
	_refresh()
	_example_view()
	_status("Пример собран. Выбери свободный конец дороги, чтобы продолжить.")


func _draw_example(parent: int, outlet: int, profile: String, a: Array, b: Array, end: Array) -> int:
	var port := layout.port_at(parent, outlet)
	return layout.add_piece("drawn", port.pose, {"profile": profile, "a": a, "b": b, "end": end})


func _seed_network() -> void:
	layout.pieces.clear()
	layout.add_piece("avenue_street_t", Transform3D.IDENTITY)
	var west := _outward_slot("avenue_street_t", -1, 0)
	var entry := _example_link(0, west, "avenue_monorail_entry")
	var rail := _example_link(entry, 1, "avenue_monorail_straight_32")
	rail = _draw_example(rail, 1, "rail", [24, 0], [46, 18], [72, 0, 23])
	_example_link(rail, 1, "avenue_monorail_exit")
	var east := _outward_slot("avenue_street_t", 1, 0)
	# Reverse the access section to put the pedestrian precinct opposite the interchange.
	var access := _example_link(0, east, "avenue_path_access", 1)
	var walk := _example_link(access, 2, "path_block_passage")
	var threshold := _example_link(walk, 1, "path_to_park")
	var trail := _draw_example(threshold, 1, "park", [8, 0], [17, -10], [30, 0, -13])
	var fork := _example_link(trail, 1, "park_fork", 1)
	_example_link(fork, 0, "park_curve_45")
	_example_link(fork, 2, "park_straight_24")
	var narrow := _example_link(access, 0, "avenue_to_street")
	var portal := _example_link(narrow, 1, "street_tunnel_portal")
	var bore := _example_link(portal, 1, "street_tunnel_straight_32")
	var curve := _draw_example(bore, 1, "tunnel", [24, 0], [43, 14], [62, 0, 24])
	_example_link(curve, 1, "street_tunnel_portal", 1)
	var south := _outward_slot("avenue_street_t", 0, 1)
	var block := _example_link(0, south, "street_straight_32")
	var stack := _example_link(block, 1, "stack_interchange", _outward_slot("stack_interchange", -1, 0))
	var top := _outward_slot("stack_interchange", 0, 1)
	var span_ := _example_link(stack, top, "viaduct_span_32")
	_example_link(span_, 1, "viaduct_rise_8", 1)
	target = layout.find_open(4, 1)


func _network_example() -> void:
	_checkpoint()
	drawing.set_active(false)
	_select_piece(-1)
	_grid_mode = false
	_draft_path = ""
	_seed_network()
	_refresh()
	_network_view()
	_status("Транспортный узел собран. Меню «К объекту» открывает виды с дороги и из тоннеля.")


func _network_view() -> void:
	%Top.set_pressed_no_signal(false)
	_orbit_perspective = true
	_focus = Vector3(0, 1, 15)
	var direction := Vector3(-61, 43, -78)
	_yaw = atan2(direction.x, direction.z)
	_pitch = asin(direction.normalized().y)
	_span = 111
	_camera_update()


func _landmark(item: int) -> void:
	if item < 1:
		return
	var piece: int = %Landmark.get_item_metadata(item)
	var label: String = %Landmark.get_item_text(item)
	if drawing.active:
		drawing.set_active(false)
	var record := layout.pieces[piece]
	var id: String = record.id
	var eye := Vector3(-14, 14, -24)
	var aim := Vector3(15, 2, 1)
	if id == "street_tunnel_straight_32":
		eye = Vector3(2, 1.8, 1.75)
		aim = Vector3(30, 1.65, 1.1)
	elif id == "street_tunnel_portal":
		eye = Vector3(66, -2.80, 1.77)
		aim = eye + Vector3(.99634, -.08423, -.01449) * 55.0
	elif id == "path_block_passage":
		eye = Vector3(-4, 1.8, -.75)
		aim = Vector3(20, 1.6, .2)
	elif label == "Под эстакадой":
		eye = Vector3(-24, 1.8, 1.8)
		aim = Vector3(28, 1.7, 1.8)
	elif id == "stack_interchange":
		var bb := Layout.bounds_for(record)
		aim = bb.get_center()
		eye = aim + Vector3(-.72, .6, .94) * maxf(bb.size.x, bb.size.z) * .8
	elif id == "park_fork":
		eye = Vector3(-18, 8, 12)
		aim = Vector3(0, .3, 0)
	elif id == "avenue_monorail_straight_32":
		eye = Vector3(-14, 8.0, -13)
		aim = Vector3(28, 4.5, 6)
	var offset: Vector3 = record.pose.basis * (eye - aim)
	_focus = record.pose * aim
	_yaw = atan2(offset.x, offset.z)
	_pitch = asin(offset.normalized().y)
	_orbit_perspective = true
	%Top.set_pressed_no_signal(false)
	_span = offset.length() * 2.0 * tan(deg_to_rad(31))
	if _flying:
		_set_flight(false)
	_at_landmark = true
	overlay.show_ports = false
	if is_instance_valid(_ghost):
		_ghost.hide()
	_camera_update()
	%Landmark.select(0)
	_status("%s   ·   V — продолжить облёт отсюда   ·   Esc — вернуться к сборке" % label)


func _leave_landmark() -> void:
	if not _at_landmark:
		return
	_at_landmark = false
	overlay.show_ports = true
	overlay.queue_redraw()


func _refresh() -> void:
	var keep := 0
	while keep < mini(layout.pieces.size(), _placed.get_child_count()):
		var instance := _placed.get_child(keep) as Node3D
		var record := layout.pieces[keep]
		if instance.get_meta("road_id", "") != record.id or not instance.transform.is_equal_approx(record.pose) or (record.id == "drawn" and instance.get("course") != record.curve):
			break
		keep += 1
	while _placed.get_child_count() > keep:
		var old := _placed.get_child(-1)
		_placed.remove_child(old)
		old.queue_free()
	for i in range(keep, layout.pieces.size()):
		var record := layout.pieces[i]
		var instance := Layout.instantiate_piece(record.id, record.get("curve", {}), record.pose.origin.y)
		instance.set_meta("road_id", record.id)
		instance.transform = record.pose
		_placed.add_child(instance)
	layout.rebuild_fixtures(stage)
	var cuts := layout.ground_openings(stage.get_node("Floor").position.y)
	if cuts != _cuts:
		var floor_node := stage.get_node("Floor") as MeshInstance3D
		floor_node.mesh = Ground.build(cuts, _floor_mesh, Shoreline.banks(layout, []), floor_node.position.y)
		_cuts = cuts
	target = clampi(target, 0, layout.open_ports.size() - 1) if not layout.open_ports.is_empty() else -1
	overlay.ports = layout.open_ports
	%Stats.text = "Секций  %d     ·     Стыков  %d" % [layout.pieces.size(), layout.open_ports.size()]
	%Undo.disabled = _undo.is_empty()
	%Redo.disabled = _redo.is_empty()
	%Export.disabled = layout.pieces.is_empty()
	%Fly.disabled = layout.pieces.is_empty()
	%Delete.disabled = _selected_piece < 0
	%OnGrid.set_pressed_no_signal(_grid_mode)
	%Landmark.clear()
	%Landmark.add_item("К объекту…")
	for view: Array in VIEWS:
		for i in layout.pieces.size():
			if layout.pieces[i].id == view[1]:
				%Landmark.add_item(view[0])
				%Landmark.set_item_metadata(%Landmark.item_count - 1, i)
				break
	%Landmark.disabled = %Landmark.item_count == 1
	_update_preview()


func _update_preview() -> void:
	_leave_landmark()
	if drawing.active:
		%GridLevels.hide()
		drawing.refresh()
		return
	var part: Dictionary = Parts.PARTS[part_id]
	_valid_slots.clear()
	var empty := layout.pieces.is_empty()
	var detached := empty or _grid_mode
	%GridLevels.visible = detached
	if detached:
		%GridHeight.set_value_no_signal(_grid_at.y)
		%GridYaw.set_value_no_signal(wrapf(rad_to_deg(_first_yaw), -180, 180))
	var selected: Dictionary = layout.open_ports[target] if target >= 0 else {}
	var widths: Array[String] = []
	for i in part.ports.size():
		var profile: String = part.ports[i].profile
		var width: String = Layout.PROFILE_NAMES.get(profile, profile)
		if not widths.has(width):
			widths.append(width)
		if detached or (not selected.is_empty() and Layout.mates(selected, part.ports[i])):
			_valid_slots.append(i)
	if input_slot not in _valid_slots and not _valid_slots.is_empty():
		input_slot = _valid_slots[0]
	var size_m := Layout.point(part.bounds[1]) - Layout.point(part.bounds[0])
	%Detail.text = "%s     ·     %.1f × %.1f м" % [" / ".join(widths), size_m.x, size_m.z]
	%PortName.text = "Начало на сетке" if detached else ("Свободных стыков нет" if selected.is_empty() else
			"Стык %d   ·   %s" % [target + 1, Layout.PROFILE_NAMES.get(selected.profile, selected.profile)])
	%PreviousPort.disabled = layout.open_ports.size() < 2
	%NextPort.disabled = %PreviousPort.disabled
	%FramePort.disabled = target < 0
	%Rotate.disabled = not detached and _valid_slots.size() < 2
	%Rotate.text = "Повернуть на 45°  ·  R" if detached else ("Другой конец секции  ·  R" if _valid_slots.size() != 1 else "Доступен один конец")
	%Place.disabled = _valid_slots.is_empty()
	%Place.text = "Поставить на сетку  ·  Enter" if detached else ("Пристыковать  ·  Enter" if not _valid_slots.is_empty() else "Нужен другой профиль")
	overlay.selected = -1 if detached else target
	overlay.queue_redraw()
	if part_id != _ghost_id:
		if is_instance_valid(_ghost):
			stage.remove_child(_ghost)
			_ghost.queue_free()
		_ghost = Layout.instantiate_piece(part_id)
		_ghost_id = part_id
		for body in _ghost.find_children("*", "StaticBody3D", true, false):
			body.free()
		for marker in _ghost.find_children("*", "Marker3D", true, false):
			if marker.is_in_group(&"road_kit_lamp"):
				marker.remove_from_group(&"road_kit_lamp")
		var meshes := _ghost.find_children("*", "MeshInstance3D", true, false)
		if _ghost is MeshInstance3D:
			meshes.append(_ghost)
		for mesh: MeshInstance3D in meshes:
			mesh.material_override = _tint
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(_ghost)
	_ghost.visible = not _flying and not _valid_slots.is_empty()
	if _ghost.visible:
		_ghost.transform = Transform3D(Basis(Vector3.UP, _first_yaw), _grid_at) if detached else Layout.snap(part_id, input_slot, selected)
		Foundations.apply(_ghost, part_id, _ghost.position.y, _tint)
		var blocked := _overlap.conflicts(part_id, _ghost.transform, layout.pieces)
		_tint.albedo_color = Color(.96, .29, .20, .48) if blocked else Color(.43, .9, .74, .40)
		if blocked:
			%Place.disabled = true
			%Place.text = "Дорога занята"


func _cycle_target(step: int) -> void:
	if not layout.open_ports.is_empty():
		_grid_mode = false
		%OnGrid.set_pressed_no_signal(false)
		target = posmod(target + step, layout.open_ports.size())
		_update_preview()


func _rotate_input() -> void:
	if layout.pieces.is_empty() or _grid_mode:
		_first_yaw = fposmod(_first_yaw + PI / 4, TAU)
	elif _valid_slots.size() > 1:
		input_slot = _valid_slots[(_valid_slots.find(input_slot) + 1) % _valid_slots.size()]
	_update_preview()


func place() -> void:
	if _flying or %Place.disabled or not is_instance_valid(_ghost) or not _ghost.visible:
		return
	_checkpoint()
	var index := layout.add_piece(part_id, _ghost.transform)
	_grid_mode = false
	_select_piece(-1)
	target = -1
	for slot in Parts.PARTS[part_id].ports.size():
		if slot != input_slot:
			target = layout.find_open(index, slot)
			if target >= 0:
				break
	_refresh()
	_status("Секция добавлена  ·  %s" % Parts.PARTS[part_id].title)


func _set_grid(active: bool) -> void:
	_grid_mode = active
	if active:
		_grid_level_edited = false
		_grid_at = Vector3(snappedf(_focus.x, 4), _default_level(), snappedf(_focus.z, 4))
		_status("Выбери начало на сетке. Высоту и направление можно задать рядом с кнопкой установки.")
	else:
		_status(HINT)
	_update_preview()


func _default_level() -> float:
	if part_id == "viaduct_span_32":
		return 8.0
	if part_id.begins_with("street_tunnel_") and part_id != "street_tunnel_portal":
		return -8.0
	return 0.0


func _grid_pick(pos: Vector2) -> void:
	if not _grid_mode and not _grid_level_edited:
		_grid_at.y = _default_level()
	var pixel := overlay.viewport_point(pos)
	var hit: Variant = Plane(Vector3.UP, _grid_at.y).intersects_ray(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
	if hit is Vector3:
		_grid_at = Vector3(snappedf(hit.x, 4), _grid_at.y, snappedf(hit.z, 4))
		_grid_mode = true
		%OnGrid.set_pressed_no_signal(true)
		_update_preview()


func _select_piece(index: int) -> void:
	for which in [_selected_piece, index]:
		if which < 0 or which >= _placed.get_child_count():
			continue
		var node := _placed.get_child(which)
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			meshes.append(node)
		for mesh: MeshInstance3D in meshes:
			mesh.material_overlay = _highlight if which == index else null
	_selected_piece = index
	%Delete.disabled = index < 0
	if index >= 0:
		_status("%s   ·   Delete — убрать эту секцию" % Layout.title_for(layout.pieces[index]))


func _pick_piece(pos: Vector2) -> void:
	var pixel := overlay.viewport_point(pos)
	var start := camera.project_ray_origin(pixel)
	var end := start + camera.project_ray_normal(pixel) * camera.far
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, end))
	var node := hit.get("collider") as Node
	while node and node.get_parent() != _placed:
		node = node.get_parent()
	_select_piece(node.get_index() if node else -1)


func _remove_selected() -> void:
	if _selected_piece < 0:
		return
	_checkpoint()
	var index := _selected_piece
	_select_piece(-1)
	layout.pieces.remove_at(index)
	layout.rebuild_ports()
	target = 0
	_refresh()
	_status("Секция убрана. Соседние стыки снова доступны.")


func _file_dialog(action: FileAction) -> void:
	_file_action = action
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE if action == FileAction.OPEN else FileDialog.FILE_MODE_SAVE_FILE
	files.filters = PackedStringArray(["*.tscn ; Сцена Godot"]) if action == FileAction.EXPORT else PackedStringArray(["*.json ; План дорог"])
	files.title = ["Открыть план дорог", "Сохранить план дорог", "Экспортировать сцену Godot"][action]
	var base := ProjectSettings.globalize_path("res://scenes" if action == FileAction.EXPORT and OS.has_feature("editor") else "user://")
	files.current_dir = _draft_path.get_base_dir() if not _draft_path.is_empty() and action != FileAction.EXPORT else base
	files.current_file = "road_network.tscn" if action == FileAction.EXPORT else ("road_plan.json" if _draft_path.is_empty() else _draft_path.get_file())
	files.popup_centered_ratio(.66)


func _file_selected(path: String) -> void:
	var error: Error
	match _file_action:
		FileAction.OPEN:
			var previous := _snapshot()
			error = layout.load_plan(path)
			if error == OK:
				drawing.reset()
				_undo.append(previous)
				if _undo.size() > HISTORY_LIMIT:
					_undo.pop_front()
				_redo.clear()
				target = 0
				_draft_path = path
				_grid_mode = false
				_select_piece(-1)
				_refresh()
				frame_all()
		FileAction.SAVE:
			error = layout.save_plan(path)
			if error == OK:
				_draft_path = path
		FileAction.EXPORT:
			error = layout.export_scene(path)
	if error == OK and _file_action != FileAction.EXPORT:
		plan_synced.emit()
	_status(("%s  ·  %s" % [["План открыт", "План сохранён", "Сцена сохранена"][_file_action], path]) if error == OK else "Ошибка файла  ·  %s" % error_string(error))


func _status(message: String) -> void:
	%Status.text = message
	%Status.tooltip_text = message


func frame_all() -> void:
	if _at_landmark:
		_update_preview()
	_orbit_perspective = false
	if layout.pieces.is_empty():
		_focus = Vector3.ZERO
		_span = 60
	else:
		var right := Vector3(cos(_yaw), 0, -sin(_yaw))
		var up := Vector3(-sin(_yaw) * sin(_pitch), cos(_pitch), -cos(_yaw) * sin(_pitch))
		var low := Vector2(INF, INF)
		var high := -low
		var all := AABB()
		for i in layout.pieces.size():
			var piece := layout.pieces[i]
			var local := Layout.bounds_for(piece)
			var bounds: AABB = piece.pose * local
			all = bounds if i == 0 else all.merge(bounds)
			for j in 8:
				var p: Vector3 = piece.pose * local.get_endpoint(j)
				var sample := Vector2(p.dot(right), p.dot(up))
				low = low.min(sample)
				high = high.max(sample)
		_focus = all.get_center()
		var aspect := overlay.size.x / maxf(1, overlay.size.y)
		_span = maxf(high.y - low.y, (high.x - low.x) / maxf(.2, aspect)) * 1.15
	_camera_update()


func _example_view() -> void:
	_orbit_perspective = true
	%Top.set_pressed_no_signal(false)
	_focus = Vector3(-9, 2, 2)
	var offset := Vector3(-110, 59, 68) - _focus
	_yaw = atan2(offset.x, offset.z)
	_pitch = asin(offset.normalized().y)
	_span = offset.length() * 2 * tan(deg_to_rad(31))
	_camera_update()


func frame_port() -> void:
	if target >= 0:
		if _at_landmark:
			_update_preview()
		_focus = layout.open_ports[target].pose.origin
		_span = 52.0
		_camera_update()


func _resize_preview() -> void:
	var scale_factor := Vector2(get_window().size) / get_viewport_rect().size.max(Vector2.ONE)
	var pixels := Vector2i((overlay.size * scale_factor).round()).max(Vector2i.ONE)
	(camera.get_viewport() as SubViewport).size = pixels
	_camera_update()


func _camera_update() -> void:
	if not is_instance_valid(camera) or _flying:
		return
	_span = clampf(_span, 3.5, 5500.0)
	var direction := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var distance := _span * 1.7 + 60
	if _orbit_perspective:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 62
		distance = _span / (2 * tan(deg_to_rad(31)))
	else:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = _span
	camera.look_at_from_position(_focus + direction * distance, _focus)
	overlay.queue_redraw()


func _top_view(active: bool) -> void:
	if _at_landmark:
		_update_preview()
	_orbit_perspective = not active
	_pitch = deg_to_rad(89.9 if active else 37)
	_yaw = 0.0 if active else deg_to_rad(-20)
	_camera_update()


func _view_input(event: InputEvent) -> void:
	if _flying:
		return
	if _at_landmark and event is InputEventMouseButton and event.pressed:
		_update_preview()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressed_at = event.position
				_dragging = false
				if event.double_click and not _grid_mode and not drawing.active:
					var hit := overlay.pick_port(event.position)
					if hit >= 0:
						target = hit
						_update_preview()
						place()
						_dragging = true
			elif not _dragging:
				if drawing.active:
					drawing.click(event.position)
					return
				if event.alt_pressed or _grid_mode or layout.pieces.is_empty():
					_grid_pick(event.position)
					return
				var hit := overlay.pick_port(event.position)
				if hit >= 0:
					_select_piece(-1)
					target = hit
					_update_preview()
				else:
					_pick_piece(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and drawing.active:
			drawing.back()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_span *= .83 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / .83
			_camera_update()
			if drawing.active:
				drawing.motion(event.position)
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_dragging = _dragging or event.position.distance_to(_pressed_at) > 4
			if _dragging:
				%Top.set_pressed_no_signal(false)
				_yaw -= event.relative.x * .008
				_pitch = clampf(_pitch + event.relative.y * .006, deg_to_rad(4), deg_to_rad(89.9))
				_camera_update()
		elif event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var scale_per_pixel := _span / maxf(overlay.size.y, 1)
			var forward := Vector3(sin(_yaw), 0, cos(_yaw))
			_focus -= camera.global_basis.x * event.relative.x * scale_per_pixel
			_focus -= forward * event.relative.y * scale_per_pixel / maxf(.25, sin(_pitch))
			_camera_update()
		if drawing.active:
			drawing.motion(event.position)


func _input(event: InputEvent) -> void:
	if not is_node_ready() or files.visible:
		return
	if _flying:
		if event is InputEventMouseMotion:
			_fly_yaw -= event.screen_relative.x * .0024
			_fly_pitch = clampf(_fly_pitch - event.screen_relative.y * .0024, -1.52, 1.52)
			camera.rotation = Vector3(_fly_pitch, _fly_yaw, 0)
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_V]:
			_set_flight(false)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event.ctrl_pressed or event.meta_pressed:
		match event.physical_keycode:
			KEY_Z: _history(event.shift_pressed)
			KEY_Y: _history(true)
			KEY_S: _file_dialog(FileAction.SAVE)
			KEY_O: _file_dialog(FileAction.OPEN)
			_: return
	else:
		match event.physical_keycode:
			KEY_B: drawing.set_active(not drawing.active)
			KEY_ESCAPE:
				if drawing.active: drawing.set_active(false)
				elif _at_landmark:
					_update_preview()
					frame_all()
					_status(HINT)
				else: return
			KEY_R: _rotate_input()
			KEY_Q: _cycle_target(-1)
			KEY_E: _cycle_target(1)
			KEY_F: frame_port()
			KEY_V: _set_flight(true)
			KEY_DELETE: _remove_selected()
			KEY_ENTER, KEY_KP_ENTER:
				if drawing.active: drawing.commit()
				else: place()
			_: return
	get_viewport().set_input_as_handled()


func _set_flight(active: bool) -> void:
	if active and (layout.pieces.is_empty() or _flying):
		return
	_flying = active
	set_process(active)
	%Fly.set_pressed_no_signal(active)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE
	overlay.visible = not active
	if active:
		if drawing.active:
			drawing.set_active(false)
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 69
		if not _at_landmark:
			var port: Dictionary = layout.open_ports[target] if target >= 0 else layout.port_at(0, 0)
			var pose: Transform3D = port.pose
			var eye := pose * Vector3(-2, 1.70, 1.77)
			camera.look_at_from_position(eye, eye - pose.basis.x * 32)
		_leave_landmark()
		_fly_yaw = camera.rotation.y
		_fly_pitch = camera.rotation.x
		if is_instance_valid(_ghost):
			_ghost.hide()
		_status("Облёт   ·   WASD — движение   ·   E / Q — высота   ·   Shift — быстрее   ·   Esc — к сборке")
	else:
		_camera_update()
		_update_preview()
		_status(HINT)


func _process(delta: float) -> void:
	var direction := camera.basis.x * (float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)))
	direction += camera.basis.z * (float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	direction.y += float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var speed := 54.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 12.0
	camera.position += direction.normalized() * speed * delta


func _exit_tree() -> void:
	if _flying:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
