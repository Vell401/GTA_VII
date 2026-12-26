extends Sprite3D

## One small print across the top of the original Mesa freezer. The two
## existing postcards, door seal and pull remain clear. Paint only when
## the names or counts change, even on a map with several parked coaches.
const Icons := preload("res://scripts/game/interactions/map/icons.gd")
const Places := preload("res://scripts/game/interactions/map/places.gd")
const Shifts := preload("res://scripts/game/campaign/shifts.gd")
const JOBS := [Shifts.BREAKFAST, Shifts.PRESS, Shifts.FLOWERS]
const HEADINGS := ["ЗАВТРАК", "ГАЗЕТА", "ЦВЕТЫ"]
const GLAZES := [Color("#ffc760"), Color("#78dace"), Color("#f4938d")]
const PAPER := Color("#ffefd1")
const INK := Color("#21373a")
const WIDTH := 152

var stamps: Array[Dictionary] = []
var _viewport := SubViewport.new()
var _paper := Node2D.new()


func _init() -> void:
	name = "ShiftMagnets"
	position = Vector3(.466, 2.335, 2.01)
	rotation.y = -PI / 2
	pixel_size = .000742
	double_sided = false
	shaded = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 3.8
	_viewport.size = Vector2i(WIDTH * 6, 138)
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_paper.scale = Vector2.ONE * 2
	_viewport.add_child(_paper)
	_paper.draw.connect(_print_cards)
	texture = _viewport.get_texture()


func update_cards(memories: Dictionary, offers: Array[Dictionary]) -> void:
	var next: Array[Dictionary] = []
	for work in JOBS:
		var earned: Dictionary = memories.get(work, {})
		var title: String = earned.get("title", "")
		if earned.is_empty():
			for offer in offers:
				if offer.work == work:
					title = offer.title
					break
		next.append({"title": title, "count": earned.get("count", 0)})
	if stamps == next:
		return
	stamps = next
	_paper.queue_redraw()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _print_cards() -> void:
	var rim := StyleBoxFlat.new()
	rim.set_corner_radius_all(7)
	rim.set_border_width_all(2)
	rim.border_color = INK
	rim.shadow_color = Color("#641d1715")
	rim.shadow_offset = Vector2(1, 2)
	rim.shadow_size = 2
	for i in stamps.size():
		var card := stamps[i]
		if card.title.is_empty() and not card.count:
			continue
		var x := i * WIDTH
		rim.bg_color = GLAZES[i] if card.count else PAPER
		_paper.draw_style_box(rim, Rect2(x + 3, 4, WIDTH - 6, 59))
		_paper.draw_line(Vector2(x + 46, 31), Vector2(x + 139, 31), INK, 1.)
		var heading: String = HEADINGS[i]
		if card.count:
			heading += "  ×%d" % card.count
		_text(heading, Vector2(x + 46, 24), 13)
		var title: String = card.title.trim_prefix("Рыбный рынок ")
		_text(title if title else "Лума-Бэй", Vector2(x + 46, 50), 15)
		Icons.draw(_paper, Vector2(x + 24, 33), Places.WORK[JOBS[i]], card.count > 0)


func _text(line: String, at: Vector2, size: int) -> void:
	var font := ThemeDB.fallback_font
	while size > 7 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 94.:
		size -= 1
	_paper.draw_string(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, 94, size, INK)
