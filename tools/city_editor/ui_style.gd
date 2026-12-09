extends RefCounted

const TEXT := Color("#edf0f1")
const QUIET := Color("#a6afb6")
const LINE := Color("#3d454c")
const ACCENT := Color("#9cdbce")
const GOLD := Color("#f1bd76")
const PANEL := Color("#20262bf7")
const HEADER := Color("#191e22")
const FIELD := Color("#151b20")


static func box(color: Color, radius := 0, border := Color.TRANSPARENT, horizontal := 0, vertical := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(0 if border.a == 0 else 1)
	s.content_margin_left = horizontal
	s.content_margin_right = horizontal
	s.content_margin_top = vertical
	s.content_margin_bottom = vertical
	return s


static func editor_theme() -> Theme:
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Inter", "Segoe UI", "Arial"])
	t.default_font = font
	t.default_font_size = 12
	var blank := box(Color.TRANSPARENT, 3, Color.TRANSPARENT, 6, 2)
	var hover := box(Color("#343d43"), 3, Color.TRANSPARENT, 6, 2)
	var pressed := box(Color("#354a49"), 3, Color.TRANSPARENT, 6, 2)
	for type: String in ["Button", "MenuButton", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", type, blank)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, blank)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_pressed_color", type, ACCENT)
		t.set_color("font_disabled_color", type, Color("#6f777c"))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 7, LINE, 0, 0))
	t.set_stylebox("panel", "PopupMenu", box(HEADER, 6, LINE, 6, 6))
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_stylebox("hover", "PopupMenu", hover)
	t.set_stylebox("normal", "LineEdit", box(FIELD, 4, LINE, 9, 5))
	t.set_stylebox("focus", "LineEdit", box(FIELD, 4, ACCENT.darkened(.22), 9, 5))
	t.set_color("font_placeholder_color", "LineEdit", QUIET)
	t.set_stylebox("panel", "Tree", box(Color.TRANSPARENT))
	t.set_stylebox("selected", "Tree", box(Color("#34504c"), 3))
	t.set_stylebox("selected_focus", "Tree", box(Color("#34504c"), 3))
	t.set_constant("v_separation", "Tree", 5)
	t.set_constant("item_margin", "Tree", 13)
	t.set_color("font_color", "Label", TEXT)
	return t


static func label(value: String, size := 12, color := TEXT) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(value: String, tip := "") -> Button:
	var b := Button.new()
	b.text = value
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	return b


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func margins(child: Control, horizontal: int, vertical: int) -> MarginContainer:
	var m := MarginContainer.new()
	for edge: String in ["left","right"]:
		m.add_theme_constant_override("margin_" + edge, horizontal)
	for edge: String in ["top","bottom"]:
		m.add_theme_constant_override("margin_" + edge, vertical)
	m.add_child(child)
	return m


static func rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line
