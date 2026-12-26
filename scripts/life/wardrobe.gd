extends Control

## An in-game fitting room and the entry scene of the standalone pack.
## _draft never aliases the equipped profile or a persisted slot.
signal closed
signal applied(data: Dictionary)

const Styles := preload("res://scripts/life/style_book.gd")
const FittingRoom := preload("res://scripts/life/fitting_room.gd")
const UI := preload("res://scripts/life/studio_style.gd")
const OVERLOOK := preload("res://assets/people/terrace.jpg")
const BACKDROP := preload("res://scripts/life/studio_backdrop.gdshader")
const THUMBNAILS := "res://assets/people/lineup.jpg"
const LOCALS := "res://assets/people/residents.jpg"
const TABS := ["Внешность", "Волосы", "Одежда"]
const LIGHTS := ["Закат", "День", "Вечер"]
const MUTED := Color("#fff1d952")
const RULE := Color("#fce9d23d")
const PANEL := Color("#1a1510a8")
const WIDTH := 395.
var book := Styles.new()
var draft := Styles.DEFAULT.duplicate()
var in_game := false
var file_path := Styles.FILE
var equipped := {}
var studio := FittingRoom.new()
var _back := ShaderMaterial.new()
var _background := TextureRect.new()
var _canvas := Control.new()
var _column := Control.new()
var _rows := Control.new()
var _toolbar := Control.new()
var _top := Control.new()
var _gallery := Control.new()
var _residents := false
var _slot := 0
var _mode := 0
var _tab := 0
var _title: Button
var _number: Label
var _note: Label
var _tabs: Array[Button] = []
var _slots: Array[Button] = []
var _zoom: Button
var _walk: Button
var _face: Button
var _sun: Button
var _photo_button: Button
var _file: FileDialog
var _photo: Image
var _previous_zoom := 0.
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	draft = book.restore(file_path)
	_slot = book.active
	if not equipped.is_empty():
		draft = Styles.validated(equipped)
	_build()
	_refresh()
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if size.x < 2. or size.y < 2.:
		return
	var factor := minf(size.x/1120.,size.y/720.)
	var viewport := size/factor
	_canvas.scale = Vector2.ONE*factor
	_canvas.size = viewport
	_column.position = Vector2(clampf(viewport.x*.052,43.,108.),(viewport.y-720.)*.5).round()
	var x := _column.position.x + WIDTH + 28.
	var mid := lerpf(x,viewport.x,.48)
	studio.position = Vector2(x-133.,0.)
	studio.size = Vector2(viewport.x-x+266.,viewport.y)
	studio.sync_resolution()
	_top.position = Vector2(viewport.x-533.,25.)
	_toolbar.position = Vector2(mid-_toolbar.size.x*.5,viewport.y-63.).round()
	_gallery.position = ((viewport-_gallery.size)*.5).round()
	_back.set_shader_parameter("aspect",size.aspect())


func _build() -> void:
	add_child(_background)
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.texture = OVERLOOK
	_back.shader = BACKDROP
	_background.material = _back
	add_child(_canvas)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(studio)
	studio.zoom_changed.connect(_zoomed)
	UI.place(_canvas,_column,0,0,WIDTH,720)
	_column.name = "Settings"
	var brand := UI.label(_column,"LUMA BAY",18,UI.PAPER)
	var face := FontVariation.new()
	face.base_font = get_theme_font("display","Pacific")
	face.spacing_glyph = 7
	brand.add_theme_font_override("font",face)
	brand.position = Vector2(0,27)
	var heading := UI.label(_column,"Гардероб",59,UI.PAPER)
	_serif(heading)
	heading.position = Vector2(-2,46)
	_number = UI.label(_column,"",15,UI.SUN)
	_number.position = Vector2(0,134)
	var catalog := _btn(_column,"Все образы",258,120,137,37,_open_gallery,16)
	_pill(catalog,false)
	_btn(_column,"‹",0,160,40,47,_cycle.bind("look",-1),35)
	_title = _btn(_column,"",42,157,WIDTH-84,53,_open_gallery,35)
	_serif(_title)
	_btn(_column,"›",WIDTH-40,160,40,47,_cycle.bind("look",1),35)
	UI.rule(_column,0,217,WIDTH,1,RULE)
	for i in TABS.size():
		var tab := _btn(_column,TABS[i],i*132,228,129,38,_select_tab.bind(i),18)
		_tabs.append(tab)
	UI.place(_column,_rows,0,280,WIDTH,269)
	UI.rule(_column,0,559,WIDTH,1,RULE)
	_caption(_column,"Слоты",0,574,80,30,17)
	for i in Styles.SLOTS:
		var b := _btn(_column,str(i+1),83+i*42,572,35,34,_select_slot.bind(i),17)
		_slots.append(b)
	var reset := _btn(_column,"Сбросить",279,572,116,34,_reset,16)
	reset.tooltip_text = "Вернуть исходные цвета, причёску и пропорции"
	_note = _caption(_column,"",0,611,WIDTH,25,15)
	var apply := _btn(_column,"Применить",0,647,180,45,_accept,19)
	_pill(apply,true)
	var shuffle := _btn(_column,"Подобрать",191,647,118,45,_random,17)
	_pill(shuffle,false)
	var cancel := _btn(_column,"Назад" if in_game else "Отмена",315,647,85,45,_cancel,17)
	cancel.tooltip_text = "Esc"
	UI.place(_canvas,_top,0,0,509,39)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := _btn(_top,"Копировать",1,0,119,37,_copy,16)
	copy.tooltip_text = "Скопировать код образа"
	_pill(copy,false)
	var paste := _btn(_top,"Вставить",126,0,94,37,_paste,16)
	paste.tooltip_text = "Примерить образ по коду из буфера обмена"
	_pill(paste,false)
	_sun = _btn(_top,"Свет  ·  Закат",226,0,155,37,_lighting,16)
	_pill(_sun,false)
	_photo_button = _btn(_top,"Снимок",387,0,106,37,_take_photo,16)
	_photo_button.tooltip_text = "P  ·  PNG без фона и интерфейса"
	_pill(_photo_button,false)
	UI.place(_canvas,_toolbar,0,0,623,40)
	var left := _btn(_toolbar,"↶",0,0,41,38,_rotate.bind(-1),23)
	_zoom = _btn(_toolbar,"Портрет",47,0,126,38,_toggle_zoom,16)
	_walk = _btn(_toolbar,"Шаг",179,0,94,38,_walking,16)
	var greet := _btn(_toolbar,"Приветствие",279,0,139,38,studio.greet,16)
	_face = _btn(_toolbar,FittingRoom.EXPRESSIONS[0],424,0,152,38,_expression,16)
	_face.tooltip_text = "M  ·  Выражение лица для примерки и снимка"
	var right := _btn(_toolbar,"↷",582,0,41,38,_rotate.bind(1),23)
	for item in [left,_zoom,_walk,greet,_face,right]:
		_pill(item,false)
	left.tooltip_text = "Повернуть влево. Модель можно вращать мышью"
	right.tooltip_text = "Повернуть вправо"
	_sun.tooltip_text = "Менять освещение только в гардеробе"
	_zoom.tooltip_text = "Колесо мыши или двойной щелчок"
	_gallery.visible = false
	UI.place(_canvas,_gallery,0,0,1080,668)
	_gallery.name = "AllLooks"


func _serif(node: Control) -> void:
	node.add_theme_font_override("font",get_theme_font("display","Pacific"))


func _btn(parent: Control, text: String, x: float, y: float, w: float, h: float, action: Callable, px := 18) -> Button:
	var button := UI.button(parent,text,action,px)
	button.position = Vector2(x,y)
	button.size = Vector2(w,h)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	return button


func _pill(button: Button, selected: bool) -> void:
	button.add_theme_stylebox_override("normal",UI.box(UI.SUN if selected else PANEL,5,
			UI.SUN if selected else RULE))
	button.add_theme_stylebox_override("hover",UI.box(Color("#ffd28b") if selected else UI.INK,5,UI.SUN))
	button.add_theme_stylebox_override("pressed",UI.box(UI.SUN,5))
	button.add_theme_color_override("font_color",UI.INK if selected else UI.PAPER)
	button.add_theme_color_override("font_hover_color",UI.INK if selected else UI.SUN)
	button.add_theme_color_override("font_pressed_color",UI.INK)
	button.add_theme_color_override("font_shadow_color",Color.TRANSPARENT if selected else Color("#10090680"))


func _caption(parent: Control,text: String,x: int,y: int,w: int,h: int,px := 17) -> Label:
	var label := UI.label(parent,text,px,UI.SALT)
	label.position = Vector2(x,y)
	label.size = Vector2(w,h)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _selector(field: String,y: int) -> void:
	_caption(_rows,Styles.LABELS[field],0,y,162,39)
	_btn(_rows,"‹",165,y-2,33,40,_cycle.bind(field,-1),26)
	var name_label := _btn(_rows,Styles.label(field,draft[field]),199,y,160,38,_cycle.bind(field,1),17)
	name_label.tooltip_text = "Следующий вариант"
	_btn(_rows,"›",362,y-2,33,40,_cycle.bind(field,1),26)
	UI.rule(_rows,0,y+40,WIDTH,1,RULE)


func _swatches(field: String, y: int) -> void:
	_caption(_rows,Styles.LABELS[field],0,y,250,23,16)
	var palette: Array = Styles.PALETTES[field]
	var original := Styles.original_color(draft.look,field)
	for i in palette.size():
		var tone := original if not i else Color(palette[i])
		var b := _btn(_rows,"",i*36,y+25,31,31,_choose.bind(field,i))
		b.tooltip_text = "Исходный" if i == 0 else "#"+tone.to_html(false).to_upper()
		b.add_theme_stylebox_override("normal",_disc(tone,i == draft[field]))
		b.add_theme_stylebox_override("hover",_disc(tone,true))
		b.add_theme_stylebox_override("pressed",_disc(tone,true))
		if i == 0:
			var dot := UI.rule(b,13,13,5,5,Color("#35241f") if tone.get_luminance() > .5 else Color.WHITE)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _disc(tone: Color, marked: bool) -> StyleBoxFlat:
	var box := UI.box(tone,17,UI.PAPER if marked else MUTED)
	box.set_border_width_all(3 if marked else 1)
	if marked:
		box.shadow_color = Color("#120f0a99")
		box.shadow_size = 3
	return box


func _refresh() -> void:
	var resident := Styles.resident_index(draft)
	if resident >= 0:
		_title.text = Styles.RESIDENTS[resident][0]
		_number.text = "ЖИТЕЛИ    %02d   /   %02d" % [resident+1,Styles.RESIDENTS.size()]
	else:
		_title.text = Styles.TITLES[draft.look]
		_number.text = "ОБРАЗ    %02d   /   %02d" % [Styles.ORDER.find(draft.look)+1,Styles.ORDER.size()]
	for i in _tabs.size():
		var selected := _tab == i
		var b := _tabs[i]
		b.add_theme_color_override("font_color",UI.SUN if selected else UI.SALT)
		var underline := UI.box(Color.TRANSPARENT,0)
		underline.border_color = UI.SUN
		underline.border_width_bottom = 2 if selected else 0
		b.add_theme_stylebox_override("normal",underline)
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	if _tab == 0:
		_selector("shape",0)
		_selector("detail",43)
		_selector("build",86)
		_swatches("skin",139)
		_swatches("eyes",205)
	elif _tab == 1:
		_swatches("hair",0)
		var choices := Styles.hair_choices(draft.look)
		var count := ceili(choices.size()*.5)
		var row_h := mini(37,194/count)
		for j in choices.size():
			var id: int = choices[j]
			var b := _btn(_rows,Styles.HAIR_NAMES[id],(j/count)*201,68+(j%count)*row_h,
				193,row_h-3,_choose.bind("haircut",id),16)
			_pill(b,id==draft.haircut)
	else:
		for i in Styles.FIELDS[2].size():
			_swatches(Styles.FIELDS[2][i],i*67)
	for i in _slots.size():
		_slots[i].text = str(i+1)
		_slots[i].tooltip_text = ("Пустой слот %d" % (i+1)) if book.slots[i].is_empty() else Styles.TITLES[book.slots[i].look]
		_pill(_slots[i],i==_slot)
	_note.text = "Слот %d   ·   Сохранить при применении" % (_slot+1)
	studio.display(draft)


func _cycle(field: String, direction: int) -> void:
	if field == "look":
		var resident := Styles.resident_index(draft)
		if resident >= 0:
			_pick_resident(posmod(resident+direction,Styles.RESIDENTS.size()))
			return
	var choices := Styles.options(field,draft.look)
	var i := posmod(choices.find(draft[field])+direction,choices.size())
	_choose(field,choices[i])


func _choose(field: String,index: int) -> void:
	if field == "look":
		draft = Styles.fresh(index)
	else:
		draft[field] = index
	_refresh()


func _select_tab(index: int) -> void:
	_tab = index
	studio.set_close(index != 2)
	_refresh()


func _select_slot(index: int) -> void:
	_slot = index
	if not book.slots[index].is_empty():
		draft = book.slots[index].duplicate()
	_refresh()


func _reset() -> void:
	draft = Styles.fresh(draft.look)
	_refresh()


func _random() -> void:
	Styles.randomize_style(draft,_rng)
	_refresh()


func _copy() -> void:
	var text := Styles.code(draft)
	DisplayServer.clipboard_set(text)
	_note.text = "Код скопирован   ·   "+text


func _paste() -> void:
	var data := Styles.parse_code(DisplayServer.clipboard_get())
	if data.is_empty():
		_note.text = "Скопируйте код образа, начинающийся с LB1"
		return
	draft = data
	_refresh()
	_note.text = "Образ по коду   ·   Примените для сохранения"


func _cancel() -> void:
	if _gallery.visible:
		_show_catalog(false)
	elif in_game:
		closed.emit()
	else:
		draft = book.restore(file_path)
		_slot = book.active
		_refresh()
		_note.text = "Изменения отменены"


func _accept() -> void:
	var error := book.save(_slot,draft)
	if error:
		match error:
			ERR_BUSY: _note.text = "Слот изменился. Откройте гардероб заново."
			ERR_ALREADY_IN_USE: _note.text = "Идёт запись в другом окне. Повторите попытку позже."
			ERR_FILE_CORRUPT: _note.text = "Файл образов повреждён. Запись отменена."
			_: _note.text = "Сохранение не удалось  ·  "+error_string(error)
		return
	_refresh()
	_note.text = "Образ сохранён в слоте %d" % (_slot+1)
	applied.emit(draft.duplicate())


func _rotate(direction: int) -> void:
	studio.yaw += direction*PI/4.


func _toggle_zoom() -> void:
	studio.set_close(not studio.close)


func _zoomed(close: bool) -> void:
	_zoom.text = "В полный рост" if close else "Портрет"


func _walking() -> void:
	studio.walking = not studio.walking
	_walk.text = "Стоп" if studio.walking else "Шаг"
	if studio.walking:
		studio.set_close(false)


func _expression() -> void:
	studio.set_expression(studio.expression+1)
	_face.text = FittingRoom.EXPRESSIONS[studio.expression]
	_pill(_face,studio.expression!=0)
	studio.set_close(true)


func _take_photo() -> void:
	if _photo_button.disabled:
		return
	_photo_button.disabled = true
	var name_hint := Styles.code(draft)+("-portrait" if studio.close else "-body")+".png"
	_photo = await studio.snapshot()
	if not _photo or _photo.is_empty():
		_note.text = "Не удалось получить изображение"
		_photo = null
		_photo_button.disabled = false
		return
	if not _file:
		_setup_photo_dialog(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES))
	_file.current_file = name_hint
	_file.popup_centered_ratio(.66)


func _setup_photo_dialog(folder: String, native := true) -> void:
	_file = FileDialog.new()
	_file.title = "Сохранить снимок без фона"
	_file.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_file.access = FileDialog.ACCESS_FILESYSTEM
	_file.use_native_dialog = native
	_file.add_filter("*.png","PNG")
	_file.file_selected.connect(_save_photo)
	_file.canceled.connect(_cancel_photo)
	add_child(_file)
	if DirAccess.dir_exists_absolute(folder):
		_file.current_dir = folder


func _save_photo(path: String) -> void:
	if _photo:
		var result := _photo.save_png(path)
		_note.text = "Снимок сохранён  ·  PNG  %d × %d" % [_photo.get_width(),_photo.get_height()] \
				if result == OK else "Сбой сохранения  ·  "+error_string(result)
	_cancel_photo()


func _cancel_photo() -> void:
	_photo = null
	_photo_button.disabled = false


func _lighting() -> void:
	_mode = (_mode+1)%3
	_sun.text = "Свет  ·  "+LIGHTS[_mode]
	studio.light(_mode)
	_back.set_shader_parameter("light_mode",_mode)


func _process(_delta: float) -> void:
	if _previous_zoom != studio._zoom:
		_previous_zoom = studio._zoom
		_back.set_shader_parameter("focus",studio._zoom)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey):
		return
	if _file and _file.visible:
		return
	# Keep modal shortcuts away from the session's pause, map and journal.
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if code == KEY_ESCAPE or code == KEY_K:
		_cancel()
		return
	if _gallery.visible:
		if code in [KEY_TAB, KEY_LEFT, KEY_RIGHT]:
			_show_page(not _residents)
		return
	match code:
		KEY_LEFT: _cycle("look",-1)
		KEY_RIGHT: _cycle("look",1)
		KEY_TAB: _select_tab((_tab+1)%TABS.size())
		KEY_Q: _rotate(-1)
		KEY_E: _rotate(1)
		KEY_L: _lighting()
		KEY_M: _expression()
		KEY_P: _take_photo()
		KEY_SPACE: studio.greet()
		KEY_Z: _toggle_zoom()
		KEY_R: _random()
		KEY_ENTER, KEY_KP_ENTER: _accept()
		KEY_1,KEY_2,KEY_3,KEY_4: _select_slot(code-KEY_1)


func _show_catalog(show_it: bool) -> void:
	_gallery.visible = show_it
	_column.visible = not show_it
	_toolbar.visible = not show_it
	_top.visible = not show_it
	studio.visible = not show_it


func _pick(id: int) -> void:
	_show_catalog(false)
	_choose("look",id)


func _pick_resident(id: int) -> void:
	_show_catalog(false)
	draft = Styles.resident(id)
	_refresh()


func _open_gallery() -> void:
	_show_page(Styles.resident_index(draft) >= 0)


func _show_page(residents: bool) -> void:
	_residents = residents
	for child in _gallery.get_children():
		_gallery.remove_child(child)
		child.queue_free()
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",UI.box(Color("#15120ff7"),10,RULE))
	UI.place(_gallery,panel,0,0,1080,668)
	var label := _caption(_gallery,"Все образы",34,14,350,53,39)
	_serif(label)
	_pill(_btn(_gallery,"Базовые   17",482,22,157,37,_show_page.bind(false),17),not residents)
	_pill(_btn(_gallery,"Жители   18",650,22,157,37,_show_page.bind(true),17),residents)
	_pill(_btn(_gallery,"Назад   Esc",898,22,148,37,_show_catalog.bind(false),17),false)
	var sheet: Texture2D
	var path := LOCALS if residents else THUMBNAILS
	if ResourceLoader.exists(path):
		sheet = load(path)
	var active := Styles.resident_index(draft) if residents else int(draft.look)
	for i in (Styles.RESIDENTS.size() if residents else Styles.ORDER.size()):
		var id: int = i if residents else Styles.ORDER[i]
		var action := _pick_resident.bind(id) if residents else _pick.bind(id)
		var b := _btn(_gallery,"",30+(i%6)*171,82+(i/6)*191,160,179,action)
		var bg := UI.box(Color("#49372b"),6,UI.SUN if id==active else MUTED)
		bg.set_border_width_all(2 if id==active else 1)
		b.add_theme_stylebox_override("normal", bg)
		b.add_theme_stylebox_override("hover",UI.box(UI.SUN,6))
		if sheet:
			var icon := TextureRect.new()
			var tile := AtlasTexture.new()
			tile.atlas = sheet
			tile.region = Rect2((id%6)*256,(id/6)*240,256,240)
			icon.texture = tile
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(b,icon,3,3,154,144)
		var title: String = Styles.RESIDENTS[id][0] if residents else Styles.TITLES[id]
		var caption := _caption(b,title,0,146,160,31,17)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
		b.mouse_entered.connect(func(): caption.add_theme_color_override("font_color",UI.INK))
		b.mouse_exited.connect(func(): caption.add_theme_color_override("font_color",UI.PAPER))
	_show_catalog(true)
	if residents:
		return
	var random_pick := _btn(_gallery,"",885,464,160,179,_surprise)
	_pill(random_pick,false)
	var dice := _caption(random_pick,"?",0,16,160,98,79)
	_serif(dice)
	dice.add_theme_color_override("font_color",UI.SUN)
	dice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var random_text := _caption(random_pick,"Случайный",0,120,160,36)
	random_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _surprise() -> void:
	_show_catalog(false)
	var next := Styles.ORDER.find(draft.look) + _rng.randi_range(1,Styles.ORDER.size()-1)
	_choose("look",Styles.ORDER[next%Styles.ORDER.size()])
	_random()
