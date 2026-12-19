extends Node2D

## Retain the 2D drawing commands for a neighbourhood larger than the frame.
## Movement normally only translates the canvas. Redraw for a new area or LOD.
const Data := preload("res://scripts/game/session/map_data.gd")
const Layer := Data.Layer
const S := preload("res://scripts/game/session/style.gd")
const LAND := Color("#202c31")
const SEA := Color("#124e63")
const COAST := Color("#4c9fa7")
const EDGE := Color("#121c22")
const AVENUE := Color("#f0debd")
const STREET := Color("#c1c5b7")

var _data: Data
var _area := Rect2()
var _unit := 1.0
var _project := Transform2D.IDENTITY


func _init() -> void:
	# The HUD oversamples text, but this layer has only vector geometry.
	# Inheriting that setting invalidates the whole chart on each change
	# in driving speed, even when present() only scales the cached canvas.
	oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_DISABLED


func present(data: Data, center: Vector2, frame: Vector2, zoom: float) -> void:
	var view := Rect2(center - frame * .5 / zoom, frame / zoom)
	if _data != data or not _area.encloses(view) or absf(zoom / _unit - 1.0) > .25:
		_data = data
		_area = view.grow(100.0 / zoom)
		_unit = zoom
		_project = Transform2D.IDENTITY.scaled(Vector2.ONE * _unit)
		queue_redraw()
	scale = Vector2.ONE * (zoom / _unit)
	position = frame * .5 - center * zoom


static func interval(max_metres: float) -> float:
	var order := pow(10.0, floorf(log(max_metres) / log(10.0)))
	return order * (5 if max_metres >= 5 * order else (2 if max_metres >= 2 * order else 1))


func _draw() -> void:
	if not _data:
		return
	var frame := _project * _area
	draw_rect(frame, SEA if _data.ocean else LAND)
	for layer in Layer.size():
		if layer == Layer.PAVING:
			_grid(frame)
		var visible_shapes: Array[Data.Feature] = []
		for shape: Data.Feature in _data.layers[layer]:
			if shape.bounds.intersects(_area):
				visible_shapes.append(shape)
		if layer >= Layer.TUNNEL:
			_roads(layer, visible_shapes)
			continue
		for shape in visible_shapes:
			var points := _project * shape.points
			match layer:
				Layer.ISLAND, Layer.WATER:
					if shape.width > 0.0:
						draw_polyline(points, SEA, shape.width * _unit, true)
					else:
						draw_colored_polygon(points, SEA if layer == Layer.WATER else LAND)
						points.append(points[0])
						draw_polyline(points, COAST, 1.6, true)
				Layer.PAVING:
					draw_colored_polygon(points, Color("#3d4241"))
				Layer.PARK:
					draw_colored_polygon(points, Color("#386051"))
				Layer.PATH:
					draw_polyline(points, Color("#89a699"), maxf(.9, shape.width * _unit * .66), true)
				Layer.RUNWAY:
					_runway(points)
				Layer.ROOF:
					var box := _project * shape.bounds
					if box.size[box.size.min_axis_index()] < 1.5:
						continue
					draw_colored_polygon(points, Color("#796f62"))
					points.append(points[0])
					draw_polyline(points, Color("#ae9880"), 1.0, true)


func _runway(points: PackedVector2Array) -> void:
	draw_colored_polygon(points, Color("#7d817c"))
	var width := points[0].distance_to(points[1])
	for i in 2:
		draw_line(points[i], points[3 - i], S.PAPER, 1.0, true)
	if width >= 4:
		var a := points[0].lerp(points[1], .5)
		var b := points[2].lerp(points[3], .5)
		draw_dashed_line(a, b, S.PAPER, 1.5, clampf(15 * _unit, 3, 18))
		for i in [0, 2]:
			var edge := points[i].direction_to(points[(i + 3) % 4])
			var delta := edge * width * .4
			draw_line(points[i] + delta, points[i + 1] + delta, S.PAPER, 2.0, true)


func _grid(frame: Rect2) -> void:
	# Keep distance and motion legible on a blank plan and in open water.
	var stride := interval(100.0 / _unit) * _unit
	var ink := Color("#ccdfd611")
	var first := (frame.position / stride).ceil() * stride
	for i in ceili(frame.size.x / stride):
		var x := first.x + i * stride
		draw_line(Vector2(x, frame.position.y), Vector2(x, frame.end.y), ink, .8)
	for i in ceili(frame.size.y / stride):
		var y := first.y + i * stride
		draw_line(Vector2(frame.position.x, y), Vector2(frame.end.x, y), ink, .8)


func _roads(layer: int, roads: Array[Data.Feature]) -> void:
	# Draw all casings first, keeping the surface continuous at junctions.
	for casing in [true, false]:
		for shape in roads:
			var points := _project * shape.points
			var width := shape.width * _unit
			var ink := AVENUE if shape.width > 10.0 else STREET
			if shape.width == 0.0:
				if not casing:
					draw_colored_polygon(points, STREET)
				continue
			if layer == Layer.RAIL:
				ink = S.TEAL
				width = clampf(width, 2.2, 6)
			elif layer == Layer.TUNNEL:
				ink = Color("#8f928a")
			width = maxf(1.2, width)
			# The short overlap closes subpixel gaps between adjacent tiles.
			points[0] += points[1].direction_to(points[0]) * .55
			points[-1] += points[-2].direction_to(points[-1]) * .55
			draw_polyline(points, EDGE if casing else ink, width + (2.5 if casing else 0.0), true)
			if not casing and width >= 9 and ink == AVENUE:
				draw_polyline(points, Color("#b09e7c"), 1.0, true)
