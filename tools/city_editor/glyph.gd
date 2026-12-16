extends Control

var glyph := ""
var tint := Color("#cbd2d5")


func _init(symbol := "", color := Color("#cbd2d5")) -> void:
	glyph = symbol
	tint = color
	custom_minimum_size = Vector2(22, 22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _line(coords: Array, width := 1.65) -> void:
	var path := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		path.append(Vector2(coords[i], coords[i + 1]))
	draw_polyline(path, tint, width, true)


func _draw() -> void:
	var scale_ := minf(size.x, size.y) / 24
	draw_set_transform((size - Vector2.ONE * 24 * scale_) * .5, 0, Vector2.ONE * scale_)
	match glyph:
		"brand":
			_line([2,18,8,7,13,16,17,9,22,18,2,18], 1.9)
			_line([5,21,20,21], 1.3)
		"select": _line([6,3,18.5,13,12.8,13.3,15.2,19.5,12,21,9.3,14.4,6,18,6,3])
		"place":
			_line([3.5,8,11,4,18,8,11,12,3.5,8,3.5,16,11,20,11,12])
			_line([18,8,18,11]); _line([16,16,23,16]); _line([19.5,12.5,19.5,19.5])
		"move":
			_line([12,3,12,21]); _line([3,12,21,12]); _line([9,6,12,3,15,6]); _line([9,18,12,21,15,18])
			_line([6,9,3,12,6,15]); _line([18,9,21,12,18,15])
		"rotate":
			draw_arc(Vector2(12,12), 7.6, -.73, 4.65, 24, tint, 1.65, true)
			_line([14,3,18.9,6.6,18.3,1.8])
		"curve":
			draw_arc(Vector2(5,5), 14, 0, PI/2, 20, tint, 1.8, true)
			draw_rect(Rect2(3.2,17,3.6,3.6),tint); draw_rect(Rect2(17.2,3.2,3.6,3.6),tint)
		"pave", "paving":
			_line([2,14,10,5,22,9,14,19,2,14])
			_line([6,10,18,14])
			_line([8,16,12,12,16,7])
		"terrain":
			_line([2,19,9,5,14,14,17,9,22,19,2,19])
			_line([6.5,10,9,11.5,11.5,10])
		"plantings":
			_line([12,21,12,4,5,14,8,14,4,18,20,18,16,14,19,14,12,4])
		"routes":
			for point: Vector2 in [Vector2(5,18), Vector2(19,6)]:
				draw_circle(point, 2.5, tint, false, 1.8, true)
			_line([7.5,18,17,18,20,15,17,12,7,12,4,9,7,6,16.5,6])
		"inspector":
			for i in 3:
				var y := 6 + i * 6
				var x := 15 if i == 1 else 9
				_line([3,y,x-2,y]); _line([x+2,y,21,y])
				draw_circle(Vector2(x,y), 2, tint, false, 1.65, true)
		"road":
			_line([3,21,8,3]); _line([21,21,16,3])
			_line([12,4,12,10]); _line([12,14,12,20])
		"view":
			_line([2,12,7,7,12,6,17,7,22,12,17,17,12,18,7,17,2,12])
			draw_circle(Vector2(12,12), 2.8, tint, false, 1.65, true)
		"sun":
			draw_circle(Vector2(12,12), 4, tint, false, 1.5, true)
			for i in 8:
				var d := Vector2.RIGHT.rotated(i * PI / 4)
				draw_line(Vector2(12,12)+d*7, Vector2(12,12)+d*9, tint, 1.4, true)
		"walk":
			draw_circle(Vector2(14,4.4), 2, tint)
			_line([8,20.5,12,14,15.6,20.5]); _line([12,14,13,8,16,11,19,12]); _line([7,13,9,9,13,8])
		"flight": _line([3,11,21,4,14.5,21,11.1,13.4,3,11,21,4])
		"undo": _line([8,5,3.5,9.5,8,14]); _line([4,9.5,14,9.5,18,11,19.5,14.2,18.5,18])
		"redo": _line([16,5,20.5,9.5,16,14]); _line([20,9.5,10,9.5,6,11,4.5,14.2,5.5,18])
		"close": _line([7,7,17,17]); _line([17,7,7,17])
		"panels":
			draw_rect(Rect2(3.5,5,17,14),tint,false,1.5,true)
			_line([9,5,9,19])
