extends Control

signal district_clicked(index: int)
signal station_clicked(index: int)
signal place_clicked(index: int)

const Terrain := preload("res://scripts/world/terrain.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const OceanLine := preload("res://scripts/transit/ocean_line.gd")
const ROUTE_COLOR := Color("#6fe0cf")
const EXTENT := Vector2(Terrain.EAST - Terrain.WEST, Terrain.SOUTH - Terrain.NORTH)
const OFFSET := Vector2(Terrain.WEST, Terrain.NORTH)

var elevation: Texture2D
var routes: Array = []
var places: Array = []
var explorer: CharacterBody3D
var interactive := false


class PlayerMarker extends Control:
	var map: Control
	var point := Vector2.INF
	var facing := Vector2.UP

	func _process(_delta: float) -> void:
		if not is_visible_in_tree() or not map.explorer:
			return
		var player: CharacterBody3D = map.explorer
		var eye := player.global_position
		var pin: Vector2 = map._to_canvas(Vector2(eye.x, eye.z), map._area())
		var heading := -player.global_basis.z
		var along := Vector2(heading.x, heading.z).normalized()
		if point.distance_squared_to(pin) >= 0.04 or facing.distance_squared_to(along) >= 0.0001:
			point = pin
			facing = along
			queue_redraw()

	func _draw() -> void:
		if not point.is_finite():
			return
		var side := facing.orthogonal()
		draw_circle(point, 7.0 if map.interactive else 5.0, Color("#193a43"))
		draw_colored_polygon(PackedVector2Array([point + facing * 10, point - facing * 4 + side * 4,
				point - facing * 4 - side * 4]), Color.WHITE)


static func make_elevation_texture() -> Texture2D:
	const PIXELS := Vector2i(320, 220)
	var image := Image.create_empty(PIXELS.x, PIXELS.y, false, Image.FORMAT_RGB8)
	for z in PIXELS.y:
		for x in PIXELS.x:
			var point := OFFSET + Vector2(x / float(PIXELS.x), z / float(PIXELS.y)) * EXTENT
			var altitude := Terrain.height_at(point.x, point.y)
			var color := Color("#163742").lerp(Color("#286068"), smoothstep(-30.0, 0.3, altitude))
			if altitude > 0.3:
				color = Color("#d0c5a5").lerp(Color("#456d63"), smoothstep(0.3, 35.0, altitude))
				color = color.lerp(Color("#89a375"), smoothstep(40.0, 140.0, altitude))
				if altitude > 25.0 and fmod(altitude, 12.0) < 1.1:
					color = color.lightened(0.10)
			image.set_pixel(x, z, color)
	return ImageTexture.create_from_image(image)


func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_PASS if interactive else Control.MOUSE_FILTER_IGNORE
	var marker := PlayerMarker.new()
	marker.map = self
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marker)
	marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	if elevation == null:
		return
	var area := _area()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#153039"))
	draw_texture_rect(elevation, area, false)
	for road: Dictionary in routes:
		var kind: String = road.kind
		if not interactive and kind in ["street", "service", "trail"]:
			continue
		var line := PackedVector2Array()
		for point: Vector3 in road.points:
			line.append(_to_canvas(Vector2(point.x, point.z), area))
		var color := Color("#aab7a2")
		var width := 0.85
		match kind:
			"highway", "ramp":
				color = Color("#f0bd80")
				width = 2.5 if interactive else 1.5
			"avenue":
				color = Color("#d9d4b8")
				width = 1.5 if interactive else 1.0
			"trail", "promenade":
				color = Color("#97c4af")
				width = 1.35 if interactive else 1.0
		draw_polyline(line, color, width, true)
	var pier := PackedVector2Array([
		_to_canvas(Vector2(-60, -1053), area),
		_to_canvas(Vector2(-60, -1447), area),
		_to_canvas(Vector2(-31, -1447), area),
	])
	draw_polyline(pier, Color("#c7b28d"), 1.8 if interactive else 1.0, true)
	var west := _to_canvas(Vector2(OceanLine.START_X, OceanLine.CENTER_Z), area)
	var east := _to_canvas(Vector2(OceanLine.END_X, OceanLine.CENTER_Z), area)
	draw_line(west, east, Color("#214c50"), 5.3 if interactive else 2.4, true)
	draw_line(west, east, ROUTE_COLOR, 2.3 if interactive else 1.15, true)
	for i in OceanLine.STOPS.size():
		var station := _to_canvas(OceanLine.stop_location(i), area)
		draw_circle(station, 7.0 if interactive else 3.2, Color("#25545b"))
		draw_circle(station, 4.6 if interactive else 1.85, ROUTE_COLOR)
	for place: Dictionary in places:
		var pin := _to_canvas(place.at, area)
		var edge := 6.5 if interactive else 3.1
		if place.get("home", false):
			var house := PackedVector2Array()
			for corner: Vector2 in [Vector2(0, -1.35), Vector2(1.3, -0.15), Vector2(0.9, -0.15),
					Vector2(0.9, 0.95), Vector2(-0.9, 0.95), Vector2(-0.9, -0.15), Vector2(-1.3, -0.15)]:
				house.append(pin + corner * edge)
			draw_colored_polygon(house, place.color)
		else:
			draw_colored_polygon(PackedVector2Array([pin + Vector2.UP * edge, pin + Vector2.RIGHT * edge,
					pin + Vector2.DOWN * edge, pin + Vector2.LEFT * edge]), place.color)
	for i in Layout.DISTRICTS.size():
		var district: Dictionary = Layout.DISTRICTS[i]
		var center := _to_canvas(district.at, area)
		draw_circle(center, 12.0 if interactive else 4.0, Color("#1a3b46"))
		draw_circle(center, 10.0 if interactive else 2.75, district.color)
		if interactive:
			draw_string(ThemeDB.fallback_font, center + Vector2(-4.2, 4.7), str(i + 1),
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color("#173740"))
	draw_string(ThemeDB.fallback_font, area.position + Vector2(9, 19), "N", HORIZONTAL_ALIGNMENT_LEFT,
			-1.0, 13, Color("#f2dfbe"))


func _gui_input(event: InputEvent) -> void:
	if not interactive or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var spot := _find_marker(event.position)
	if spot.x == 0:
		district_clicked.emit(spot.y)
	elif spot.x == 1:
		station_clicked.emit(spot.y)
	elif spot.x == 2:
		place_clicked.emit(spot.y)
	else:
		return
	accept_event()


func _get_tooltip(at_position: Vector2) -> String:
	var spot := _find_marker(at_position)
	match spot.x:
		0:
			return Layout.DISTRICTS[spot.y].name
		1:
			return "Монорельс · " + OceanLine.STOPS[spot.y].name
		2:
			return places[spot.y].name
	return ""


func _find_marker(at_position: Vector2) -> Vector2i:
	var area := _area()
	for i in OceanLine.STOPS.size():
		if at_position.distance_to(_to_canvas(OceanLine.stop_location(i), area)) <= 9.0:
			return Vector2i(1, i)
	for i in Layout.DISTRICTS.size():
		if at_position.distance_to(_to_canvas(Layout.DISTRICTS[i].at, area)) <= 13.0:
			return Vector2i(0, i)
	for i in places.size():
		if at_position.distance_to(_to_canvas(places[i].at, area)) <= 9.0:
			return Vector2i(2, i)
	return Vector2i(-1, -1)


func _area() -> Rect2:
	var fit := minf(size.x / EXTENT.x, size.y / EXTENT.y)
	var image_size := EXTENT * fit
	return Rect2((size - image_size) * 0.5, image_size)


func _to_canvas(point: Vector2, area: Rect2) -> Vector2:
	return area.position + (point - OFFSET) / EXTENT * area.size
