extends RefCounted

const INK := Color("#0c202a")
const PAPER := Color("#fff9eb")
const SALT := Color("#bdd3da")
const TEAL := Color("#72e2cd")
const SUN := Color("#ffb569")
const FIELD := Color("#213d48")
const GLASS := Color("#0a202bee")
const LINE := Color("#b5e3eb26")
const CLEAR := Color.TRANSPARENT


class Mark extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center := Vector2(20, size.y / 2.0)
		var arc := PackedVector2Array()
		for i in 25:
			arc.append(center + Vector2.LEFT.rotated(i * PI / 24) * 17)
		draw_colored_polygon(arc, SUN)
		for j in 3:
			var start := center + Vector2(-17 + j * 2, 4 + j * 4)
			var end := center + Vector2(17 - j * 2, 4 + j * 4)
			var cut := start.lerp(end, 0.30 + j * 0.2)
			draw_line(start, cut, TEAL, 2.0, true)
			draw_line(cut + Vector2.RIGHT * 3, end, TEAL, 2.0, true)


static func theme() -> Theme:
	var result := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial"])
	font.font_weight = 500
	result.default_font = font
	result.default_font_size = 16
	result.set_color("font_color", "Label", PAPER)
	return result


static func box(fill: Color, radius := 8, line := CLEAR, x := 0, y := 0) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = fill
	panel.set_corner_radius_all(radius)
	if line.a > 0.0:
		panel.set_border_width_all(1)
		panel.border_color = line
	panel.content_margin_left = x
	panel.content_margin_right = x
	panel.content_margin_top = y
	panel.content_margin_bottom = y
	return panel


static func panel(parent: Control, fill: Color, x: int, y: int, radius := 10, line := LINE) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", box(fill, radius, line, x, y))
	parent.add_child(node)
	return node


static func label(parent: Control, text: String, size := 16, color := PAPER, bold := false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	if bold:
		var variation := FontVariation.new()
		variation.variation_embolden = 0.6
		node.add_theme_font_override("font", variation)
	parent.add_child(node)
	return node


static func row(parent: Control, gap := 10) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node


static func column(parent: Control, gap := 10) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	parent.add_child(node)
	return node


static func space(parent: Control) -> void:
	var filler := Control.new()
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(filler)


static func keycap(parent: Control, text: String, highlighted := false) -> void:
	var chip := panel(parent, TEAL if highlighted else Color("#ffffff14"), 7, 2, 5,
		CLEAR if highlighted else Color("#ffffff60"))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var glyph := label(chip, text, 15 if highlighted else 13, INK if highlighted else PAPER, true)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.custom_minimum_size.x = 11


static func button(parent: Control, text: String, callback: Callable, accent := false) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size.y = 44
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_size_override("font_size", 17)
	node.add_theme_stylebox_override("normal", box(TEAL if accent else FIELD, 7, CLEAR, 14, 7))
	node.add_theme_stylebox_override("hover", box(Color("#a2f5de") if accent else Color("#315766"), 7, CLEAR, 14, 7))
	node.add_theme_stylebox_override("pressed", box(Color("#54c6b5") if accent else Color("#2a4d5b"), 7, CLEAR, 14, 7))
	node.add_theme_stylebox_override("focus", box(CLEAR, 7, SUN))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, INK if accent else PAPER)
	if callback.is_valid():
		node.pressed.connect(callback)
	parent.add_child(node)
	return node


static func fade(parent: Control, from: Color, to: Color, vertical := false) -> TextureRect:
	var shade := TextureRect.new()
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([from, to])
	texture.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return shade


static func place(parent: Control, child: Control, x: float, y: float, w: float, h: float) -> void:
	parent.add_child(child)
	child.position = Vector2(x, y)
	child.size = Vector2(w, h)


static func rule(parent: Control, x: float, y: float, w: float, h := 1.0, color := LINE) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = color
	place(parent, rect, x, y, w, h)
	return rect


static func shortcut(parent: Control, text: String, x: float, y: float, width: float) -> void:
	var key := label(parent, text, 14)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_theme_stylebox_override("normal", box(Color("#1a140f38"), 3, LINE))
	key.position = Vector2(x, y)
	key.size = Vector2(width, 25)
