extends SceneTree

## Exercise the same projection, drafts, history and document as the tool
## without rendering unrelated buildings or populating the editor.
const Routes := preload("res://tools/city_editor/routes_tool.gd")
const Document := preload("res://tools/city_editor/document.gd")
const Outline := preload("res://tools/city_editor/selection_overlay.gd")
const Navigation := preload("res://tools/city_editor/navigation.gd")
const Placement := preload("res://tools/city_editor/placement.gd")
const UI := preload("res://tools/city_editor/ui_style.gd")

var doc := Document.new()
var navigation := Navigation.new()
var camera := Camera3D.new()
var outline := Outline.new()
var placement := Placement.new()
var tool := Routes.new()
var checks := 0
var failed := 0
var status := ""


func _initialize() -> void:
	_run.call_deferred()


func notice(value: String) -> void:
	status = value


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)


func _click(p: Vector3) -> void:
	var pixel := outline.screen(p)
	tool.hover(pixel)
	tool.click(pixel, true, false)
	tool.click(pixel, false, false)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(camera)
	world.add_child(navigation)
	var canvas := Control.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.theme = UI.editor_theme()
	canvas.add_child(outline)
	outline.setup(camera)
	placement.overlay = outline
	placement.camera = camera
	placement.stage = world
	navigation.setup(world, camera, canvas)
	navigation.frame_from(Vector3(48, 85, 24), Vector3(48, 0, 0))
	for i in 3:
		doc.add_road("street_straight_32", Vector3(i * 32, 0, 0))
	var panel := VBoxContainer.new()
	panel.size = Vector2(240, 560)
	canvas.add_child(panel)
	canvas.add_child(tool)
	tool.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tool.setup(self, panel)
	tool.set_active(true)
	await process_frame
	await process_frame
	_expect(panel.get_combined_minimum_size().x <= 240, "Route dock fits")
	tool._buttons.car.pressed.emit()
	_click(Vector3(6, .028, 1.8))
	tool.hover(outline.screen(Vector3(85, .028, 1.8)))
	_expect(tool._trial.get("ok", false), "Live preview before second click")
	_click(Vector3(85, .028, 1.8))
	_expect(not tool._apply.disabled and doc.routes.is_empty(), "Valid draft outside history")
	tool._loop.button_pressed = true
	_expect(tool._apply.disabled, "Impossible loop blocked")
	tool._loop.button_pressed = false
	tool._traffic.button_pressed = true
	_expect(doc.presentation.get("traffic", false) and tool._points.size() == 2, "Toggle preserves draft")
	tool._name.text = "Маяк"
	tool._count.value = 4
	tool.finish()
	_expect(doc.routes.size() == 1 and doc.routes[0].name == "Маяк" and doc.routes[0].count == 4, "Saved route")
	if doc.routes.is_empty():
		quit(1)
		return
	var saved := doc.routes[0].duplicate(true)
	tool._list.item_selected.emit(1)
	var a := outline.screen(Vector3(6, .028, 1.8))
	var b := outline.screen(Vector3(23, .028, 1.8))
	tool.click(a, true, false)
	tool.hover(b)
	_expect(tool.dragging() and tool._points[0][0] > 20, "Drag first anchor")
	_expect(tool.cancel() and doc.routes[0] == saved and tool._points == saved.points, "Drag rollback")
	tool.click(a, true, false)
	tool.hover(b)
	tool.click(b, false, false)
	tool._count.value = 2
	tool.finish()
	_expect(doc.routes.size() == 1 and doc.routes[0].count == 2 and doc.routes[0].points[0][0] > 20, "Replace one route")
	_expect(doc.undo() and doc.routes[0] == saved, "One-step undo")
	_expect(doc.remove("road", 1) and not tool._resolved[0].ok and tool._warning.visible, "Broken link visible")
	await process_frame
	_expect(doc.undo() and tool._resolved[0].ok and not tool._warning.visible, "Repair link")
	tool._list.item_selected.emit(1)
	tool._frame.pressed.emit()
	tool._remove.pressed.emit()
	_expect(doc.routes.is_empty() and doc.undo() and doc.routes[0] == saved, "Delete and restore route")
	tool.set_active(false)
	_expect(not tool.visible and not tool.dragging(), "Tool closes cleanly")
	_variants(world, saved)
	_check_bus_bay()
	panel.hide()
	var previous: WeakRef = weakref(tool._net)
	doc.new_empty()
	_expect(previous.get_ref() == null and tool._resolved.is_empty(),
			"Closed tool releases the old plan and its graphs immediately")
	panel.show()
	tool.set_active(true)
	_expect(tool._net.lines("car").is_empty(), "No old lanes when the panel reopens")
	tool.set_active(false)
	canvas.free()
	world.free()
	print("ROUTE_EDITOR checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)


func _variants(world: Node3D, car: Dictionary) -> void:
	var motion := Document.CityMotion.new()
	world.add_child(motion)
	doc.set_traffic(false)
	var walk := {"mode": "walk", "points": [[0, 5.4], [94, 5.4]], "count": 4}
	doc.replace_layer("routes", [walk, car])
	motion.refresh(doc, camera, null)
	var initial := _cast(motion)
	doc.replace_layer("routes", [car, walk])
	motion.refresh(doc, camera, null)
	_expect(initial.size() == 8 and initial == _cast(motion), "Route order leaves individual looks, pace and starts unchanged")
	doc.replace_layer("routes", [car, walk, walk])
	motion.refresh(doc, camera, null)
	_expect(_cast(motion).size() == 12, "Duplicate lines receive independent participants")
	doc.set_traffic_options(0, .62)
	motion.refresh(doc, camera, null)
	var alternate := _cast(motion)
	doc.set_traffic_options(2147483647, .62)
	motion.refresh(doc, camera, null)
	_expect(_cast(motion) != alternate and doc.routes == [car, walk, walk], "Different variant without editing anchors")
	doc.undo()
	motion.refresh(doc, camera, null)
	_expect(_cast(motion) == alternate, "Exact playback after a variant change and undo")
	doc.new_starter()
	motion.refresh(doc, camera, null)
	var graph: Object = motion._plan.network._graphs.car
	var lines := motion.itineraries
	doc.set_traffic_options(123, 1)
	motion.refresh(doc, camera, null)
	_expect(lines != motion.itineraries and graph == motion._plan.network._graphs.car,
			"Automatic paths change without rebuilding AStar")
	_check_shared_network(motion, graph)
	motion.free()


func _check_shared_network(motion: Document.CityMotion, car_graph: Object) -> void:
	doc.preview_motion = motion
	tool._revision = -1
	tool.set_active(true)
	var owner := motion._plan.network
	var stops := PackedVector3Array(tool._posts)
	_expect(tool._net != owner and tool._net._graphs.get("car") == car_graph,
			"Reuse graphs but keep an independent route editor cache")
	var other := Document.new()
	other.new_starter()
	_expect(not motion.preview_network(other, stops), "Reject a second document with the same roads")
	var moved := stops.duplicate()
	moved.append(Vector3(12, 0, 3))
	_expect(not motion.preview_network(doc, moved), "Reject stale stop locations")
	doc.add_road("street_straight_32", Vector3(900, 0, 0))
	_expect(not motion.preview_network(doc, stops) and owner._graphs.get("car") == car_graph
			and tool._net._graphs.get("car") != car_graph,
			"Editing before motion refresh does not invalidate the simulation graph")
	tool.set_active(false)
	doc.preview_motion = null


func _check_bus_bay() -> void:
	var bay := Document.new()
	bay.add_road("street_bus_bay", Vector3.ZERO)
	bay.set_traffic(true)
	var plan := Routes.Plan.new()
	plan.update(bay)
	var copy := plan.preview_network(bay, PackedVector3Array())
	_expect(copy and not copy.stations("bus").is_empty()
			and copy.stations("bus") == plan.network.stations("bus"),
			"A built-in stop is part of the road, not a separately placed post")


static func _cast(motion: Document.CityMotion) -> Dictionary:
	var result := {}
	var walker := 0
	for actor in motion.actors:
		var row := [actor.id, actor.at, actor.cruise, actor.direction]
		if actor.mode == "walk":
			var person := motion._crowd._people[walker]
			row.append_array([person.top, person.outfit, person.phase, person.scale])
			walker += 1
		result[actor.variant_key] = row
	return result
