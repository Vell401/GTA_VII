extends Node2D

## Triangulate the chart once per district. Keep strokes in world space with
## their join directions and adjust their screen widths in the vertex shader.
const Data := preload("res://scripts/game/session/map_data.gd")
const Layer := Data.Layer
const S := preload("res://scripts/game/session/style.gd")
const STROKES := preload("res://scripts/game/session/map_chart.gdshader")
const LAND := Color("#202c31")
const SEA := Color("#124e63")
const COAST := Color("#4c9fa7")
const EDGE := Color("#121c22")
const AVENUE := Color("#f0debd")
const STREET := Color("#c1c5b7")


class Batch:
	var points := PackedVector2Array()
	var normals := PackedVector2Array()
	var tints := PackedColorArray()
	var sizes := PackedFloat32Array()
	var joins := PackedFloat32Array()
	var indices := PackedInt32Array()

	# Width packs metres, the two HUD-pixel clamps and extra pixels for
	# the outer road casing. Joins also carry a short overlap at each end.
	func _point(at: Vector2, normal: Vector2, ink: Color, width: Vector4,
			cap: Vector2, min_zoom: float, side: float) -> void:
		points.append(at)
		normals.append(normal)
		tints.append(ink)
		sizes.append(width.x)
		sizes.append(width.y)
		sizes.append(width.z)
		sizes.append(width.w)
		joins.append(cap.x)
		joins.append(cap.y)
		joins.append(min_zoom)
		joins.append(side)

	func fill(path: PackedVector2Array, ink: Color, min_zoom := 0.0) -> void:
		var offset := points.size()
		for index: int in Geometry2D.triangulate_polygon(path):
			indices.append(index + offset)
		for p in path:
			_point(p, Vector2.ZERO, ink, Vector4.ZERO, Vector2.ZERO, min_zoom, 0.0)

	func stroke(path: PackedVector2Array, ink: Color, width: Vector4,
			min_zoom := 0.0, closed := false, overlap := 0.0) -> void:
		if path.size() < 2:
			return
		var first := points.size()
		var last := path.size() - 1
		var before := path[last].direction_to(path[0]) if closed else path[0].direction_to(path[1])
		for i in path.size():
			var after := before
			if i < last:
				after = path[i].direction_to(path[i + 1])
			elif closed:
				after = path[i].direction_to(path[0])
			# Limit the miter at a sharp turn without splitting the stroke.
			var normal := (before + after).orthogonal() / maxf(0.25, 1.0 + before.dot(after))
			var cap := Vector2.ZERO
			if i == 0:
				cap = -after * overlap
			elif i == last:
				cap = before * overlap
			_point(path[i], normal, ink, width, cap, min_zoom, 1.0)
			_point(path[i], -normal, ink, width, cap, min_zoom, -1.0)
			before = after
			if i < last or closed:
				var a := first + 2 * i
				var b := a + 2 if i < last else first
				indices.append(a)
				indices.append(a + 1)
				indices.append(b)
				indices.append(b)
				indices.append(a + 1)
				indices.append(b + 1)

	func commit() -> ArrayMesh:
		if indices.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = normals
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_CUSTOM0] = sizes
		arrays[Mesh.ARRAY_CUSTOM1] = joins
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		var flags := Mesh.ARRAY_FLAG_USE_2D_VERTICES | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
				| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		return mesh


class Drawing:
	var source: Data
	var terrain: ArrayMesh
	var surfaces: ArrayMesh
	var structures: ArrayMesh

	func _init(data: Data) -> void:
		source = data
		var ground := Batch.new()
		for layer in [Layer.ISLAND, Layer.WATER]:
			for shape: Data.Feature in data.layers[layer]:
				if shape.width > 0.0:
					ground.stroke(shape.points, SEA, Vector4(shape.width, 0, 1e6, 0))
				else:
					ground.fill(shape.points, LAND if layer == Layer.ISLAND else SEA)
					ground.stroke(shape.points, COAST, Vector4(0, 1.6, 1.6, 0), 0.0, true)
		terrain = ground.commit()
		var plots := Batch.new()
		for shape: Data.Feature in data.layers[Layer.PAVING]:
			plots.fill(shape.points, Color("#3d4241"))
		for shape: Data.Feature in data.layers[Layer.PARK]:
			plots.fill(shape.points, Color("#386051"))
		for shape: Data.Feature in data.layers[Layer.PATH]:
			plots.stroke(shape.points, Color("#89a699"), Vector4(shape.width * 0.66, 0.9, 1e6, 0))
		surfaces = plots.commit()
		var city := Batch.new()
		for shape: Data.Feature in data.layers[Layer.ROOF]:
			var min_zoom := 1.5 / maxf(.001, shape.bounds.size[shape.bounds.size.min_axis_index()])
			city.fill(shape.points, Color("#796f62"), min_zoom)
			city.stroke(shape.points, Color("#ae9880"), Vector4(0, 1, 1, 0), min_zoom, true)
		# Draw each deck's casings before its carriageways, preserving
		# continuous intersections, bridge order and the monorail on top.
		for layer in [Layer.TUNNEL, Layer.ROAD, Layer.BRIDGE, Layer.RAIL]:
			for casing in [true, false]:
				for shape: Data.Feature in data.layers[layer]:
					if shape.width == 0.0:
						if not casing:
							city.fill(shape.points, STREET)
						continue
					var ink := AVENUE if shape.width > 10.0 else STREET
					var width := Vector4(shape.width, 1.2, 1e6, 2.5 if casing else 0.0)
					if layer == Layer.RAIL:
						ink = S.TEAL
						width.y = 2.2
						width.z = 6.0
					elif layer == Layer.TUNNEL:
						ink = Color("#8f928a")
					city.stroke(shape.points, EDGE if casing else ink, width, 0.0, false, 0.55)
					if not casing and ink == AVENUE:
						city.stroke(shape.points, Color("#b09e7c"), Vector4(0, 1, 1, 0),
								9.0 / shape.width, false, 0.55)
		structures = city.commit()


var _city: Drawing
var _drawing: Drawing
var _material := ShaderMaterial.new()
var _terrain := MeshInstance2D.new()
var _survey := Node2D.new()
var _surfaces := MeshInstance2D.new()
var _airfield := Node2D.new()
var _structures := MeshInstance2D.new()
var _area := Rect2()
var _unit := 1.0
var _project := Transform2D.IDENTITY
var _zoom := 0.0


func _init() -> void:
	oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_DISABLED
	_material.shader = STROKES
	# Native canvas primitives (grid and runway markings) don't supply
	# the two custom vertex channels used by the chart's strokes.
	for layer in [_terrain, _survey, _surfaces, _airfield, _structures]:
		add_child(layer)
		if layer is MeshInstance2D:
			layer.material = _material
	_survey.draw.connect(_grid)
	_airfield.draw.connect(_runways)


## Keep the city's buffers while visiting the harbour or airfield. Release
## each temporary chart when returning, even after repeated transfers.
func configure(city: Data) -> void:
	_city = Drawing.new(city)


func present(data: Data, center: Vector2, frame: Vector2, zoom: float) -> void:
	if zoom <= 0.0:
		return
	var view := Rect2(center - frame * .5 / zoom, frame / zoom)
	var changed := not _drawing or _drawing.source != data
	if changed:
		_drawing = _city if _city and _city.source == data else Drawing.new(data)
		_terrain.mesh = _drawing.terrain
		_surfaces.mesh = _drawing.surfaces
		_structures.mesh = _drawing.structures
	# Only the backdrop, survey grid and runway marks use this overscan.
	if changed or not _area.encloses(view) or absf(zoom / _unit - 1.0) > .25:
		_area = view.grow(100.0 / zoom)
		_unit = zoom
		_project = Transform2D.IDENTITY.scaled(Vector2.ONE * _unit)
		_terrain.transform = _project
		_surfaces.transform = _project
		_structures.transform = _project
		_survey.queue_redraw()
		_airfield.queue_redraw()
		queue_redraw()
	if zoom != _zoom:
		_zoom = zoom
		_material.set_shader_parameter("map_zoom", zoom)
	scale = Vector2.ONE * (zoom / _unit)
	position = frame * .5 - center * zoom


func _draw() -> void:
	if _drawing:
		draw_rect(_project * _area, SEA if _drawing.source.ocean else LAND)


func _runways() -> void:
	if _drawing:
		for runway: Data.Feature in _drawing.source.layers[Layer.RUNWAY]:
			if runway.bounds.intersects(_area):
				_runway(_project * runway.points)


static func interval(max_metres: float) -> float:
	var order := pow(10.0, floorf(log(max_metres) / log(10.0)))
	return order * (5 if max_metres >= 5 * order else (2 if max_metres >= 2 * order else 1))


func _runway(points: PackedVector2Array) -> void:
	_airfield.draw_colored_polygon(points, Color("#7d817c"))
	var width := points[0].distance_to(points[1])
	for i in 2:
		_airfield.draw_line(points[i], points[3 - i], S.PAPER, 1.0, true)
	if width >= 4:
		var a := points[0].lerp(points[1], .5)
		var b := points[2].lerp(points[3], .5)
		_airfield.draw_dashed_line(a, b, S.PAPER, 1.5, clampf(15 * _unit, 3, 18))
		for i in [0, 2]:
			var edge := points[i].direction_to(points[(i + 3) % 4])
			var delta := edge * width * .4
			_airfield.draw_line(points[i] + delta, points[i + 1] + delta, S.PAPER, 2.0, true)


func _grid() -> void:
	# Keep distance and motion legible on a blank plan and in open water.
	var frame := _project * _area
	var stride := interval(100.0 / _unit) * _unit
	var ink := Color("#ccdfd611")
	var first := (frame.position / stride).ceil() * stride
	for i in ceili(frame.size.x / stride):
		var x := first.x + i * stride
		_survey.draw_line(Vector2(x, frame.position.y), Vector2(x, frame.end.y), ink, .8)
	for i in ceili(frame.size.y / stride):
		var y := first.y + i * stride
		_survey.draw_line(Vector2(frame.position.x, y), Vector2(frame.end.x, y), ink, .8)
