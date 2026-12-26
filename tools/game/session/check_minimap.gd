extends SceneTree

const Map := preload("res://scripts/game/session/minimap.gd")
const Data := Map.Data
const Layer := Data.Layer
const Document := Data.Document
const START := Vector3(1530, 5, -840)

var checks := 0
var errors: Array[String] = []
var chart_draws := 0


class Jet extends Map.Ports.Air:
	var altitude := 0.0

	func flight_info() -> Dictionary:
		return {"altitude": altitude}


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var screen := SubViewport.new()
	screen.size = Vector2i(2560, 1440)
	root.add_child(screen)
	var overlay := Control.new()
	screen.add_child(overlay)
	overlay.size = Vector2(1280, 720)
	overlay.scale = Vector2.ONE * 2
	overlay.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var map := Map.new()
	overlay.add_child(map)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.configure(Document.new(), START)
	_check(map.data.bounds.get_center() == Data.xz(START), "Empty plan centres on spawn, not world zero")
	_check(map.project(Data.xz(START)) == map._clip.size * .5, "HUD centres the player")
	var plan := Document.new()
	plan.title = "Остров"
	plan.terrain.append({"op": "island", "points": [[1250, -1130], [1750, -1130], [1750, -610], [1250, -610]]})
	plan.presentation.districts = [{"name": "Порт", "at": [1550, -710]}]
	plan.add_road("avenue_cross", START)
	plan.add_road("avenue_straight_32", START + Vector3.RIGHT * 24)
	var pose := Transform3D(Basis(Vector3.UP, PI / 2), START + Vector3.FORWARD * 70)
	plan.add_road_pose("drawn", pose, {"profile": "street", "a": [13.255, 0],
			"b": [24, -10.745], "end": [24, 0, -24]})
	var house := plan.add_object("poppy_surf", START + Vector3(40, 0, 40), 90)
	plan.set_object_scale(house, 1.5)
	var water := plan.add_object(Data.Catalog.WATER_ID, START + Vector3.BACK * 132, 90)
	plan.set_object_scale(water, .2)
	map.configure(plan, START)
	var data := map.data
	_check(data.title == plan.title and plan.file_path.is_empty() and plan.dirty, "Read an unsaved plan")
	_check(data.ocean and data.layers[Layer.ISLAND][0].points.size() == 4 and
			data.districts[Vector2(1550, -710)] == "Порт", "Coast and authored district names")
	var roads := data.layers[Layer.ROAD]
	_check(roads.size() == 6 and roads[4].points[0] == roads[0].points[-1], "Straight joins intersection")
	for i in 4:
		_check(roads[i].points[0] == data.home, "Junction arm %d reaches centre" % i)
	_check(roads[5].points.size() > 2 and roads[5].points[-1].is_equal_approx(
			Data.xz(pose * Vector3(24, 0, -24))), "Rotated Bézier follows its control points")
	_check(is_equal_approx(roads[4].width, 14.46) and is_equal_approx(roads[5].width, 7.4),
			"Distinguish avenue and street carriageways from sidewalk widths")
	var roof: Data.Feature = data.layers[Layer.ROOF][0]
	_check(roof.bounds.size.is_equal_approx(Data.xz(plan.bounds_for("object", house).size)),
			"Scaled and rotated building footprint")
	var shore: Data.Feature = data.layers[Layer.WATER][0]
	var bank: Vector2 = Data.Catalog.HarborProfile.SHORE[0]
	var basin := plan.harbor_poses()[0]
	_check(shore.points[0].is_equal_approx(Data.xz(basin * Vector3(bank.x, 0, bank.y))), "Rotated basin")
	await _accelerate(map)
	await _tour(map)
	_view(map, screen)
	plan.terrain.clear()
	plan.title = "Квартал у западной набережной ".repeat(9)
	map.configure(plan, START)
	map.expanded = true
	_check(map._zoom > map._fit, "Prefer streets to a broad water basin on a small mainland plan")
	_check(map._title.get_rect().end.x < map.size.x - 250, "Long names leave room for the legend")
	var zoom_out := InputEventMouseButton.new()
	zoom_out.button_index = MOUSE_BUTTON_WHEEL_DOWN
	zoom_out.position = map._clip.get_rect().get_center()
	zoom_out.pressed = true
	for i in 12:
		map._gui_input(zoom_out)
	_check(map._zoom == map._fit and map._center.is_equal_approx(map.data.bounds.get_center()),
			"Zoom out to recover the entire coast")
	await process_frame
	map.expanded = false
	_track(map)
	screen.free()
	_sections()
	_airfield()
	print("MINIMAP_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _airfield() -> void:
	var plan := Document.new()
	var field := plan.add_object(Data.Catalog.AIRFIELD_ID, Vector3(-1180, 0, 1740))
	var data := Data.new("Juniper", Vector3.ZERO)
	data.collect_plan(plan)
	_check(data.layers[Layer.RUNWAY].size() == 1, "One runway on the city map")
	if data.layers[Layer.RUNWAY].is_empty():
		return
	var strip: Data.Feature = data.layers[Layer.RUNWAY][0]
	_check(strip.bounds == Rect2(-1790, 1765, 1220, 30) and
			is_equal_approx(strip.points[0].distance_to(strip.points[1]), 30), "Both thresholds face the runway")
	plan.set_transform("object", field, START, 90)
	plan.set_object_scale(field, .5)
	var moved := Data.new("Rotated", START)
	moved.collect_plan(plan)
	_check(moved.layers[Layer.RUNWAY][0].bounds.size.is_equal_approx(Vector2(15, 610)),
			"Scaled runway follows the airfield in the editor")


func _accelerate(map: Map) -> void:
	var chart := map._chart
	chart.draw.connect(func(): chart_draws += 1)
	await process_frame
	await process_frame
	var before := chart_draws
	var original := chart._area
	for step in range(1, 6):
		var center := map.location + Vector2.RIGHT * step
		chart.present(map.data, center, map._clip.size, map._zoom * (1.0 - .02 * step))
		await process_frame
		_check((chart.transform * (chart._project * center)).distance_to(map._clip.size * .5) < .01,
				"Chart tracks the driver during smooth zoom")
	_check(chart._area == original and chart_draws == before,
			"Zooming inside the cached area must not redraw the city")
	map._present()


## A long drive and a flight both cross the overscan and change the
## relative width of street markings. Retain the compiled paths throughout.
func _tour(map: Map) -> void:
	var chart := map._chart
	var city := chart._drawing
	var area := chart._area
	var roads := city.structures
	var coast := city.terrain
	var before := chart_draws
	var aligned := true
	var retained := true
	var width_tracks_zoom := true
	for i in 12:
		var center := map.location + Vector2(280 * i, -180 * i)
		var span := lerpf(265.0, 4300.0, i / 11.0)
		var zoom := map._clip.size.x / span
		chart.present(map.data, center, map._clip.size, zoom)
		await process_frame
		var offset := Vector2(50, -20)
		var expected := map._clip.size * .5 + offset * zoom
		var actual := chart.transform * (chart._project * (center + offset))
		aligned = aligned and actual.distance_to(expected) < .01
		retained = retained and chart._drawing == city and city.structures == roads and city.terrain == coast
		width_tracks_zoom = width_tracks_zoom and is_equal_approx(
				chart._structures.material.get_shader_parameter("map_zoom"), zoom)
	_check(chart._area != area and chart_draws > before, "Exercise chart redraws beyond the cached area")
	_check(retained and roads and coast, "Reuse coast and road meshes while driving and flying")
	_check(aligned and width_tracks_zoom, "Keep markers aligned and line widths tied to the current zoom")
	map._present()


func _view(map: Map, screen: SubViewport) -> void:
	var drawing := map._chart._drawing
	var arrow := map.project(map.location)
	var initial_zoom := map._zoom
	var road := map.data.home + Vector2(24, 0)
	var junction := map.project(road)
	_check(map.project(map.location + Vector2.UP).y < arrow.y and
			map.project(map.location + Vector2.RIGHT).x > arrow.x, "North is -Z and east is +X")
	_check(map.hud_rect().encloses(map._clip.get_rect()) and map._clip.clip_contents,
			"Clip the chart and its pins inside the HUD border")
	map.expanded = true
	var frame := Rect2(Vector2.ZERO, map._clip.size)
	_check(frame.has_point(map.project(map.data.bounds.position)) and
			frame.has_point(map.project(map.data.bounds.end)), "Overview fits the complete plan")
	var pin := Vector2(1550, -710)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var to_screen := map._clip.get_global_transform()
	wheel.position = to_screen * map.project(pin)
	wheel.global_position = wheel.position
	var previous := map._zoom
	screen.push_input(wheel, true)
	_check(map._zoom > previous and (to_screen * map.project(pin)).distance_to(
			wheel.position) < .02, "Wheel zoom retains the point under the cursor at 2560 x 1440")
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.pressed = true
	down.position = wheel.position
	down.global_position = down.position
	screen.push_input(down, true)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(-74, 38)
	drag.position = down.position + drag.relative
	drag.global_position = drag.position
	screen.push_input(drag, true)
	_check((to_screen * map.project(pin)).distance_to(drag.position) < .02,
			"Dragging shifts a known point in screen pixels at 2560 x 1440")
	down.pressed = false
	down.button_mask = 0
	down.position = drag.position
	down.global_position = down.position
	screen.push_input(down, true)
	for i in 14:
		screen.push_input(wheel, true)
	_check(map._zoom > initial_zoom * 5, "Close inspection of a street")
	map.center_on_player()
	_check(map.project(map.location) == frame.get_center(), "Recenter on player")
	map.expanded = false
	var actual := map._chart.transform * (map._chart._project * road)
	_check(is_equal_approx(map._zoom, initial_zoom) and actual.distance_to(junction) < .01,
			"Restored chart geometry aligns with the HUD after zooming in")
	_check(map.project(map.location) == arrow and map.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"Return to the original player position and release mouse input")
	_check(map._chart._drawing == drawing, "The expanded map uses the same vector geometry")


func _sections() -> void:
	var plan := Document.new()
	for id: String in Data.Layout.Parts.PARTS:
		plan.layout.pieces.append({"id": id, "pose": Transform3D.IDENTITY})
	var data := Data.new(plan.title, Vector3.ZERO)
	data.collect_plan(plan)
	for layer in [Layer.PATH, Layer.WATER, Layer.BRIDGE, Layer.TUNNEL, Layer.RAIL]:
		_check(not data.layers[layer].is_empty(), "Map includes " + Layer.keys()[layer])
	if Data.Layout.Parts.PARTS.has("avenue_monorail_station"):
		_check(data.stations.has(Vector2(48, 10.75)), "Platform sits between the two beams")


func _track(map: Map) -> void:
	var city := map.data
	var drawing := map._chart._drawing
	var player := Map.Player.new()
	var zone := Map.Ports.new()
	root.add_child(player)
	root.add_child(zone)
	player.camera.heading = -PI / 2
	map.track(player, zone, 0)
	_check(map.data.ocean and is_equal_approx(map.heading, PI / 2), "Read a port on foot, facing east")
	var port_chart: WeakRef = weakref(map._chart._drawing)
	_check(port_chart.get_ref() != drawing and map._chart._drawing.source == map.data,
			"Draw the port during a transfer")
	var jet := Jet.new()
	zone.add_child(jet)
	player.vehicle = jet
	jet.position = Vector3(20, 0, -75)
	map.track(player, zone, 0)
	var ground_zoom := map._zoom
	jet.altitude = 720.0
	jet.position = Vector3(74, jet.altitude, 650)
	jet.rotation.y = PI / 2
	map.track(player, zone, .01)
	_check(map._zoom < ground_zoom and map.location == Vector2(74, 650) and is_equal_approx(map.heading, -PI / 2),
			"Teleport to aircraft position, follow its nose and show more ground at altitude")
	player.vehicle = null
	player.position = START
	map.track(player, null, 0)
	_check(map.data == city and map.location == city.home, "Restore the original plan after a port")
	_check(map._chart._drawing == drawing and not port_chart.get_ref(),
			"Restore the compiled city buffers and release the temporary chart")
	zone.free()
	player.free()
