extends RefCounted

const Viewpoints := preload("res://tools/city_editor/viewpoints.gd")
const UI := preload("res://tools/city_editor/ui_style.gd")
const Facades := preload("res://scripts/buildings/facade_finishes.gd")
const Shell := preload("res://tools/city_editor/shell.gd")
const TimeSlider := preload("res://scripts/world/time_slider.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")
const PavingTool := preload("res://tools/city_editor/paving_tool.gd")
signal action(id: String)
signal asset_chosen(id: String)
signal scene_chosen(kind: String, index: int)
signal transform_edited(position: Vector3, yaw: float, scale_num: float)
signal curve_settings(profile: String, rise: float)
signal display_setting(key: String, value: Variant)
signal paving_settings(style: String, form: String, height: float, width: float)

var doc: Variant
var shell: Shell
var catalog: Tree
var hierarchy: Tree
var find_asset: LineEdit
var find_scene: LineEdit
var selected_asset := ""
var asset_info: Label
var route_info: Label
var route_profile: OptionButton
var paving_style: OptionButton
var paving_form: OptionButton
var paving_form_label: Label
var paving_height: SpinBox
var paving_width: SpinBox
var paving_info: Label
var paving_finish: Button
var paving_start: Button
var _trail_width := 1.0
var _strip_width := 2.0
var _showing_trail := false
var surface_fields: VBoxContainer
var selected_style: OptionButton
var facade: OptionButton
var rise: SpinBox
var fields := {}
var inspector_body: VBoxContainer
var item_title: Label
var item_id: Label
var scale_row: Control
var controls := {}
var time_slider := TimeSlider.new(UI.GOLD, UI.QUIET)
var viewpoints: Viewpoints
var _sync := false
var _scene := preload("res://tools/city_editor/scene_list.gd").new()
var _catalog_states := {}
var _catalog_filter := ""


func setup(chrome: Shell, document: Variant) -> void:
	shell = chrome
	doc = document
	var body: VBoxContainer = shell.panes.catalog
	find_asset = _search(body, "Поиск по названию или ID")
	catalog = _tree(body)
	asset_info = _text(body, "Выбери модель для установки.", 11, UI.QUIET)
	find_asset.text_changed.connect(func(_value: String) -> void: refresh_catalog())
	catalog.item_selected.connect(_asset_selected)
	catalog.item_activated.connect(_asset_selected)
	body = shell.panes.scene
	find_scene = _search(body, "Найти на сцене")
	hierarchy = _tree(body)
	find_scene.text_changed.connect(func(_value: String) -> void: refresh_scene())
	hierarchy.visibility_changed.connect(refresh_scene)
	hierarchy.item_collapsed.connect(_scene.expanded)
	hierarchy.item_selected.connect(_scene_selected)
	hierarchy.item_activated.connect(func() -> void: action.emit("frame"))
	_action_button(body, "Свойства выделенного", "inspector")
	_inspector()
	_roads()
	_paving()
	_view()
	refresh_catalog()
	refresh_scene()
	show_selection()


static func _text(parent: Control, value: String, size: int = 12, color: Color = UI.TEXT) -> Label:
	var label := UI.label(value, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _action_button(parent: Control, value: String, id: String) -> Button:
	var b := UI.button(value)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void: action.emit(id))
	parent.add_child(b)
	return b


static func _search(parent: Control, placeholder: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.clear_button_enabled = true
	parent.add_child(edit)
	return edit


static func _tree(parent: Control) -> Tree:
	var t := Tree.new()
	t.hide_root = true
	t.columns = 2
	t.set_column_expand(0, true)
	t.set_column_expand(1, false)
	t.set_column_custom_minimum_width(1, 25)
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.allow_reselect = true
	parent.add_child(t)
	return t


func _group(tree: Tree, parent: TreeItem, name_: String, key: String, expand: bool) -> TreeItem:
	var g := tree.create_item(parent)
	g.set_text(0, name_)
	g.set_custom_color(0, UI.ACCENT)
	g.set_custom_color(1, UI.QUIET)
	g.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)
	g.set_selectable(0, false)
	g.set_selectable(1, false)
	g.set_metadata(1, key)
	g.collapsed = not expand
	return g


func _expanded(tree: Tree) -> Dictionary:
	var states := {}
	if tree.get_root():
		for g in tree.get_root().get_children():
			states[g.get_metadata(1)] = not g.collapsed
	return states


func refresh_catalog() -> void:
	_sync = true
	if _catalog_filter.is_empty() and catalog.get_root():
		for family in catalog.get_root().get_children():
			_catalog_states[family.get_metadata(1)] = not family.collapsed
			for section in family.get_children():
				if section.get_child_count():
					_catalog_states[section.get_metadata(1)] = not section.collapsed
	catalog.clear()
	var root := catalog.create_item()
	var groups := {}
	var sections := {}
	var counts := {}
	var selected: TreeItem
	var query := find_asset.text.strip_edges().to_lower().replace("ё", "е")
	_catalog_filter = query
	for item: Dictionary in doc.catalog.entries():
		var id: String = item.id
		var category: String = item.category
		var searchable := ("%s %s %s %s" % [item.name, id, item.get("subcategory", ""), category]).to_lower()
		if not query.is_empty() and not searchable.replace("ё", "е").contains(query):
			continue
		if not groups.has(category):
			groups[category] = _group(catalog, root, category, category, not query.is_empty() or _catalog_states.get(category, category in ["Дороги", "Архитектура"]))
			counts[category] = 0
		counts[category] += 1
		var parent: TreeItem = groups[category]
		if query.is_empty() and item.group in ["road", "architecture", "streetscape", "vessel", "aircraft"]:
			var section_key := category + "/" + str(item.subcategory)
			if not sections.has(section_key):
				var section := _group(catalog, parent, item.subcategory, section_key, _catalog_states.get(section_key, item.subcategory == "Прямые"))
				section.set_custom_color(0, UI.TEXT)
				sections[section_key] = section
			parent = sections[section_key]
		var row := catalog.create_item(parent)
		row.set_text(0, item.name)
		row.set_metadata(0, id)
		row.set_selectable(1, false)
		row.set_tooltip_text(0, "%s\n%s" % [item.name, id])
		if id == selected_asset:
			selected = row
	for group: String in groups:
		groups[group].set_text(1, str(counts[group]))
	for section: TreeItem in sections.values():
		section.set_text(1, str(section.get_child_count()))
	if selected:
		selected.select(0)
	_sync = false


func _asset_selected() -> void:
	if _sync or not catalog.get_selected():
		return
	var id: Variant = catalog.get_selected().get_metadata(0)
	if id is String:
		selected_asset = id
		var entry: Dictionary = doc.catalog.entry(id)
		asset_info.text = "%s   ·   ЛКМ на карте — поставить" % entry.get("subcategory", entry.category)
		if entry.group == "architecture":
			asset_info.text = "ЛКМ · Поставить    Shift · К улице или въезду"
		asset_chosen.emit(id)


func refresh_scene() -> void:
	if not hierarchy.is_visible_in_tree():
		return
	_sync = true
	var query := find_scene.text.strip_edges().to_lower()
	if _scene.update(doc, query):
		var states := _expanded(hierarchy)
		hierarchy.clear()
		var root := hierarchy.create_item()
		for category: String in _scene.groups:
			var expand: bool = not query.is_empty() or states.get(category, category == "Архитектура")
			_scene.attach(_group(hierarchy, root, category, category, expand), category)
	_scene.select(hierarchy, doc.selection)
	_sync = false


func _scene_selected() -> void:
	if _sync or not hierarchy.get_selected():
		return
	var selected: Variant = hierarchy.get_selected().get_metadata(0)
	if selected is Dictionary:
		scene_chosen.emit(selected.kind, selected.index)


func _inspector() -> void:
	var box: VBoxContainer = shell.panes.inspector
	item_title = _text(box, "На сцене ничего не выделено.", 14)
	item_id = _text(box, "", 11, UI.QUIET)
	inspector_body = VBoxContainer.new()
	inspector_body.add_theme_constant_override("separation", 6)
	box.add_child(inspector_body)
	inspector_body.add_child(UI.rule())
	_text(inspector_body, "Положение, м", 11, UI.QUIET)
	for axis: String in ["X","Y","Z","Поворот, °","Масштаб"]:
		var spin := _number_field(inspector_body, axis, .05 if axis == "Масштаб" else -10000.0,
				100.0 if axis == "Масштаб" else 10000.0, 1.0 if axis == "Поворот, °" else .05)
		fields[axis] = spin
		spin.value_changed.connect(func(_number: float) -> void: _change_transform())
	scale_row = fields["Масштаб"].get_parent()
	facade = OptionButton.new()
	facade.tooltip_text = "Окраска стен выбранного здания"
	facade.add_item("Фасад · Исходный")
	facade.set_item_metadata(0, "")
	for coat: String in Facades.NAMES:
		facade.add_item("Фасад · " + Facades.NAMES[coat])
		facade.set_item_metadata(facade.item_count - 1, coat)
	facade.item_selected.connect(func(_i: int) -> void:
		if not _sync and doc.selection.get("kind") == "object":
			if not doc.set_object_facade(doc.selection.index, facade.get_selected_metadata()):
				show_selection())
	inspector_body.add_child(facade)
	surface_fields = VBoxContainer.new()
	inspector_body.add_child(surface_fields)
	_text(surface_fields, "Материал покрытия", 11, UI.QUIET)
	selected_style = _styles(surface_fields)
	selected_style.item_selected.connect(func(_i: int) -> void:
		if not _sync and doc.selection.get("kind") == "surface":
			doc.set_surface_style(doc.selection.index, selected_style.get_selected_metadata()))
	_action_button(surface_fields, "Изменить точки", "edit_paving")
	inspector_body.add_child(UI.rule())
	_action_button(inspector_body, "К выделению     F", "frame")
	_action_button(inspector_body, "Дублировать     Ctrl+D", "duplicate")
	_action_button(inspector_body, "Удалить     Delete", "delete")


static func _number_field(body: Control, caption: String, low: float, high: float, step_: float) -> SpinBox:
	var row := HBoxContainer.new()
	body.add_child(row)
	row.add_child(UI.label(caption))
	row.add_child(UI.spacer())
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step_
	spin.custom_minimum_size.x = 104
	row.add_child(spin)
	return spin


func show_selection() -> void:
	_sync = true
	var s: Dictionary = doc.selection
	var got: Dictionary = {} if s.is_empty() else doc.entry(s.kind,s.index)
	inspector_body.visible = not got.is_empty()
	item_id.visible = not got.is_empty()
	facade.visible = s.get("kind") == "object" and Facades.WALLS.has(got.get("id"))
	if facade.visible:
		_choose(facade, doc.objects[s.index].get("facade", ""))
	if got.is_empty():
		item_title.text = "На сцене ничего не выделено."
	else:
		item_title.text = got.name
		item_id.text = got.id
		var p: Vector3 = got.position
		fields.X.set_value_no_signal(p.x)
		fields.Y.set_value_no_signal(p.y)
		fields.Z.set_value_no_signal(p.z)
		fields["Поворот, °"].set_value_no_signal(got.yaw)
		fields["Масштаб"].set_value_no_signal(got.get("scale_num",1.0))
		scale_row.visible = s.kind == "object"
		surface_fields.visible = s.kind == "surface"
		if surface_fields.visible:
			_choose(selected_style, got.id)
			selected_style.disabled = got.id == Paving.Styles.TRAIL
			for i in selected_style.item_count:
				if selected_style.get_item_metadata(i) == Paving.Styles.TRAIL:
					selected_style.set_item_disabled(i, not selected_style.disabled)
	if hierarchy.is_visible_in_tree():
		_scene.select(hierarchy, s)
	_sync = false


func _change_transform() -> void:
	if not _sync and not doc.selection.is_empty():
		transform_edited.emit(Vector3(fields.X.value,fields.Y.value,fields.Z.value),fields["Поворот, °"].value,fields["Масштаб"].value)


func _roads() -> void:
	var box: VBoxContainer = shell.panes.road
	_text(box, "Профиль кривой", 11, UI.QUIET)
	route_profile = OptionButton.new()
	route_profile.fit_to_longest_item = false
	box.add_child(route_profile)
	for id: String in RoadCurve.TEMPLATES:
		route_profile.add_item(RoadCurve.TEMPLATES[id][0])
		route_profile.set_item_metadata(route_profile.item_count - 1, id)
	rise = _number_field(box, "Перепад, м", -48, 48, .25)
	route_profile.item_selected.connect(func(_i: int) -> void: _set_curve_values())
	rise.value_changed.connect(func(_v: float) -> void: _set_curve_values())
	_action_button(box, "Рисовать по точкам     5", "curve")
	box.add_child(UI.rule())
	_action_button(box, "Повернуть / сменить конец     R", "rotate_part")
	_action_button(box, "На точку назад     Esc", "back")
	route_info = _text(box, "", 12, UI.QUIET)


func _set_curve_values() -> void:
	var profile: String = route_profile.get_selected_metadata()
	rise.editable = profile != "canal"
	curve_settings.emit(profile, rise.value if rise.editable else 0.0)


static func _styles(parent: Control) -> OptionButton:
	var menu := OptionButton.new()
	menu.fit_to_longest_item = false
	parent.add_child(menu)
	for id: String in Paving.Styles.STYLES:
		var style: Dictionary = Paving.Styles.STYLES[id]
		var chip := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
		chip.fill(style.color)
		menu.add_icon_item(ImageTexture.create_from_image(chip), style.name)
		menu.set_item_metadata(menu.item_count - 1, id)
	return menu


static func _choose(menu: OptionButton, id: String) -> void:
	for i in menu.item_count:
		if menu.get_item_metadata(i) == id:
			menu.select(i)
			return


func _paving() -> void:
	var box: VBoxContainer = shell.panes.paving
	_text(box, "Материал", 11, UI.QUIET)
	paving_style = _styles(box)
	paving_form_label = _text(box, "Форма", 11, UI.QUIET)
	paving_form = OptionButton.new()
	box.add_child(paving_form)
	var names := {"rect": "Прямоугольник", "points": "Свободный контур", "strip": "Полоса вдоль линии"}
	for id: String in names:
		paving_form.add_item(names[id])
		paving_form.set_item_metadata(paving_form.item_count - 1, id)
	paving_height = _number_field(box, "Отметка Y, м", -1000, 1000, .01)
	paving_height.set_value_no_signal(Paving.DEFAULT_Y)
	paving_width = _number_field(box, "Ширина, м", Paving.MIN_WIDTH, Paving.MAX_WIDTH, .01)
	paving_width.set_value_no_signal(2.0)
	paving_width.get_parent().hide()
	paving_style.item_selected.connect(func(_i: int) -> void:
		_paving_values()
		if paving_style.get_selected_metadata() == Paving.Styles.TRAIL: action.emit("pave"))
	paving_form.item_selected.connect(func(_i: int) -> void: _paving_values())
	for spin: SpinBox in [paving_height, paving_width]:
		spin.value_changed.connect(func(_v: float) -> void: _paving_values())
	paving_start = _action_button(box, "Уложить покрытие     6", "pave")
	paving_finish = _action_button(box, "Завершить     Enter", "finish_paving")
	paving_finish.disabled = true
	paving_info = _text(box, "Выбери форму и укажи её на карте.", 12, UI.QUIET)
	box.add_child(UI.rule())
	_action_button(box, "Открыть пример двора", "paving_example")


func _paving_values() -> void:
	var style: String = paving_style.get_selected_metadata()
	var trail := style == Paving.Styles.TRAIL
	if trail != _showing_trail:
		if trail:
			_strip_width = paving_width.value
			paving_width.set_value_no_signal(_trail_width)
		else:
			_trail_width = paving_width.value
			paving_width.set_value_no_signal(_strip_width)
	_showing_trail = trail
	if trail: _choose(paving_form, "strip")
	var form: String = paving_form.get_selected_metadata()
	paving_width.get_parent().visible = form == "strip"
	paving_settings.emit(style, form, paving_height.value, paving_width.value)


func show_paving(tool: PavingTool) -> void:
	_choose(paving_style, tool.style)
	_choose(paving_form, tool.form)
	paving_width.set_value_no_signal(tool.width)
	paving_height.set_value_no_signal(tool.height)
	_showing_trail = tool.style == Paving.Styles.TRAIL
	paving_form.disabled = _showing_trail
	paving_form.visible = not _showing_trail
	paving_form_label.visible = not _showing_trail
	paving_start.text = "Рисовать тропу     6" if _showing_trail else "Уложить покрытие     6"
	paving_height.get_parent().visible = not _showing_trail
	paving_width.get_parent().visible = tool.form == "strip"
	paving_finish.disabled = not tool.visible or tool.points.size() < (3 if tool.form == "points" else 2)
	paving_info.text = tool.hint() if tool.visible else "Выбери форму и укажи её на карте."


func _view() -> void:
	var box: VBoxContainer = shell.panes.view
	box.add_child(time_slider)
	viewpoints = Viewpoints.new()
	box.add_child(viewpoints)
	for key: String in ["evening","grid","snap"]:
		var b := CheckButton.new()
		b.text = {"grid":"Сетка площадки","snap":"Привязка к сетке","evening":"Вечерний свет"}[key]
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = key != "evening"
		b.toggled.connect(func(on: bool) -> void: display_setting.emit(key,on))
		box.add_child(b)
		controls[key] = b
		if key == "evening":
			box.add_child(UI.rule())
	var step := _number_field(box, "Шаг сетки, м", .25, 16, .25)
	step.set_value_no_signal(1.0)
	step.value_changed.connect(func(v: float) -> void: display_setting.emit("step",v))
	controls.step = step
	box.add_child(UI.rule())
	_action_button(box, "Показать весь план     Home", "fit")
	_action_button(box, "К выделению     F", "frame")
	_action_button(box, "Скрыть интерфейс     Tab", "focus_view")
	box.add_child(UI.rule())
	_text(box, "WASD — движение, Q / E — высота. Колесо приближает к карте. ПКМ вращает вид, СКМ сдвигает его.", 12, UI.QUIET)
