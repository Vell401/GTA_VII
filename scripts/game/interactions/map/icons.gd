extends RefCounted

## The same 16-unit symbols appear on the map and in its key.
const Kind := preload("res://scripts/game/interactions/map/places.gd").Kind
const INK := Color("#12191c")
const WORK := Color("#74edb5")


static func tint(kind: Kind) -> Color:
	match kind:
		Kind.BREAKFAST, Kind.PRESS, Kind.FLOWERS, Kind.TAXI: return WORK
		Kind.BANK, Kind.WATER: return Color("#8ae2ff")
		Kind.SHOP, Kind.SERVICE: return Color("#ffb8a0")
		Kind.HOME, Kind.BENCH: return Color("#ffd48b")
		_: return Color("#dad1ff")


static func draw(canvas: CanvasItem, at: Vector2, kind: Kind, selected := false) -> void:
	var accent := tint(kind)
	canvas.draw_circle(at, 15, INK, true, -1, true)
	canvas.draw_circle(at, 12.5, accent, selected, 1.5 if not selected else -1.0, true)
	var pen := INK if selected else accent
	canvas.draw_set_transform(at)
	match kind:
		Kind.BREAKFAST:
			canvas.draw_rect(Rect2(-7, -4, 14, 10), pen, false, 1.6, true)
			canvas.draw_rect(Rect2(-3, -7, 6, 3), pen, false, 1.6, true)
			canvas.draw_line(Vector2(-7, 0), Vector2(7, 0), pen, 1.6, true)
			canvas.draw_rect(Rect2(-1, -1, 2, 4), pen)
		Kind.PRESS:
			canvas.draw_polyline([Vector2(-7, -4), Vector2(-4, -4), Vector2(-2, -6), Vector2(2, -6),
					Vector2(4, -4), Vector2(7, -4), Vector2(7, 6), Vector2(-7, 6), Vector2(-7, -4)], pen, 1.6, true)
			canvas.draw_circle(Vector2(0, 1), 3, pen, false, 1.6, true)
		Kind.FLOWERS:
			canvas.draw_polyline([Vector2(-7, -1), Vector2(-5, 7), Vector2(5, 7), Vector2(7, -1),
					Vector2(-7, -1)], pen, 1.6, true)
			for x in [-5, 0, 5]:
				var bud := Vector2(x, -6 if x == 0 else -4)
				canvas.draw_line(Vector2(x * .5, -1), bud, pen, 1.3, true)
				canvas.draw_circle(bud, 2, pen, true, -1, true)
		Kind.TAXI:
			canvas.draw_rect(Rect2(-7, 0, 14, 5), pen, false, 1.5, true)
			canvas.draw_polyline([Vector2(-6, 0), Vector2(-4, -4), Vector2(4, -4), Vector2(6, 0)], pen, 1.5, true)
			canvas.draw_rect(Rect2(-2, -7, 4, 2), pen)
			for x in [-5, 5]:
				canvas.draw_rect(Rect2(x - 1, 5, 2, 2), pen)
				canvas.draw_circle(Vector2(x, 2.5), 1, pen, true, -1, true)
		Kind.BANK:
			canvas.draw_colored_polygon([Vector2(-8, -3), Vector2(0, -8), Vector2(8, -3)], pen)
			for x in [-5, 0, 5]:
				canvas.draw_line(Vector2(x, -2), Vector2(x, 4), pen, 2, true)
			canvas.draw_line(Vector2(-7, 6), Vector2(7, 6), pen, 2, true)
		Kind.SHOP:
			canvas.draw_rect(Rect2(-6, -3, 12, 10), pen, false, 1.6, true)
			canvas.draw_arc(Vector2(0, -3), 4, PI, TAU, 12, pen, 1.6, true)
		Kind.SERVICE:
			canvas.draw_arc(Vector2(0, -5), 2.2, PI, TAU * 1.25, 16, pen, 1.6, true)
			canvas.draw_polyline([Vector2(0, -3), Vector2(0, -1), Vector2(-8, 5),
					Vector2(8, 5), Vector2(0, -1)], pen, 1.6, true)
		Kind.HOME:
			canvas.draw_polyline([Vector2(-8, 0), Vector2(0, -7), Vector2(8, 0)], pen, 1.8, true)
			canvas.draw_polyline([Vector2(-5, -2), Vector2(-5, 6), Vector2(5, 6), Vector2(5, -2)], pen, 1.8, true)
			canvas.draw_rect(Rect2(-1.5, 1, 3, 5), pen)
		Kind.WATER:
			canvas.draw_polyline([Vector2(-5, 1), Vector2(0, -8), Vector2(5, 1)], pen, 1.6, true)
			canvas.draw_arc(Vector2(0, 1), 5, 0, PI, 12, pen, 1.6, true)
			canvas.draw_arc(Vector2(0, 1), 2, 1.6, PI, 6, pen, 1.2, true)
		Kind.BENCH:
			canvas.draw_rect(Rect2(-6, -5, 12, 4), pen)
			canvas.draw_line(Vector2(-8, 2), Vector2(8, 2), pen, 2, true)
			for x in [-5, 5]:
				canvas.draw_line(Vector2(x, 3), Vector2(x, 6), pen, 2, true)
		Kind.STOP:
			canvas.draw_rect(Rect2(-6, -7, 12, 12), pen, false, 1.6, true)
			canvas.draw_line(Vector2(-6, 0), Vector2(6, 0), pen, 1.6, true)
			for x in [-4, 4]:
				canvas.draw_circle(Vector2(x, 2.5), 1, pen)
				canvas.draw_rect(Rect2(x - 1, 5, 2, 3), pen)
		Kind.SIGN:
			canvas.draw_line(Vector2(0, -8), Vector2(0, 8), pen, 2, true)
			canvas.draw_colored_polygon([Vector2(-5, -6), Vector2(5, -6), Vector2(8, -4),
					Vector2(5, -2), Vector2(-5, -2)], pen)
			canvas.draw_colored_polygon([Vector2(5, 0), Vector2(-5, 0), Vector2(-8, 2),
					Vector2(-5, 4), Vector2(5, 4)], pen)
	canvas.draw_set_transform(Vector2.ZERO)
