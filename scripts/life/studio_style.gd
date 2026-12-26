extends RefCounted

## Standalone subset of the Luma Bay menu style. No references to the city
## editor's controls, vehicles, display settings or application theme.
const PAPER := Color("#fff4df")
const SALT := Color("#e5d9c9")
const INK := Color("#181310")
const SUN := Color("#ffb653")


static func theme() -> Theme:
	var sheet := Theme.new()
	var text := SystemFont.new()
	text.font_names = PackedStringArray(["Segoe UI","Noto Sans","Arial"])
	sheet.default_font = text
	sheet.default_font_size = 20
	var display := SystemFont.new()
	display.font_names = PackedStringArray(["Times New Roman","Liberation Serif","Noto Serif","Georgia"])
	sheet.set_font("display","Pacific",display)
	for type in ["Button","Label"]:
		sheet.set_color("font_color",type,PAPER)
		sheet.set_color("font_shadow_color",type,Color("#10090680"))
		sheet.set_constant("shadow_offset_x",type,0)
		sheet.set_constant("shadow_offset_y",type,1)
	for state in ["normal","pressed","hover","disabled","focus","hover_pressed"]:
		sheet.set_stylebox(state,"Button",StyleBoxEmpty.new())
		if state != "normal":
			sheet.set_color("font_"+state+"_color","Button",SUN)
	return sheet


static func place(parent: Control, child: Control, x: float, y: float, w: float, h: float) -> void:
	parent.add_child(child)
	child.position = Vector2(x,y)
	child.size = Vector2(w,h)


static func rule(parent: Control,x: float,y: float,w: float,h: float,color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = color
	place(parent,rect,x,y,w,h)
	return rect


static func button(parent: Control,text: String,callback: Callable,px: int) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size",px)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn


static func label(parent: Control,text: String,px: int,color: Color) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",color)
	parent.add_child(item)
	return item


static func box(fill: Color,radius: int,line := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = line
	style.set_border_width_all(int(line.a > 0.))
	return style
