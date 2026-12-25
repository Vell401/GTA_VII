extends SceneTree

const Map := preload("res://scripts/game/session/minimap.gd")
const S := Map.S
const Navigation := Map.Navigation
const Document := Map.Data.Document
const Marea := preload("res://scripts/game/session/marea.gd")

var checks := 0
var failed: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed.append(message)
		push_error(message)


func _run() -> void:
	_routes()
	_decks()
	_marea()
	await _controls()
	if not OS.has_feature("web"):
		await _background()
	print("MAP_NAVIGATION_CHECK ", JSON.stringify({"checks": checks, "errors": failed}))
	quit(0 if failed.is_empty() else 1)


func _routes() -> void:
	var doc := Document.new()
	var start := Vector3(1, .15, 9.05)
	for i in 5:
		doc.add_road("avenue_straight_32", Vector3(i * 32, 0, 0))
	doc.add_road("avenue_straight_32", Vector3(192, 0, 0))
	var nav := Navigation.new(doc.layout, start)
	nav.track(Vector3(3, .15, 9), "walk", false, .016)
	_check(not nav._network and nav.points.is_empty(), "No destination builds no graph")
	nav.set_waypoint(Vector2(155, 9))
	var loaded := nav._network
	var before := nav.metres
	_check(not nav.points.is_empty() and absf(before - 152.0) < 1.0, "Pedestrian access follows the pavement")
	_check(nav.trail(20).size() < nav.trail(INF).size(), "Minimap limits work to the visible route")
	var query := nav._last_search
	for i in range(120):
		nav.track(Vector3(3 + .05 * i, .15, 9), "walk", false, 1.0 / 60)
	_check(nav._last_search == query and nav.metres < before - 5, "Progress trims route without new A* searches")
	nav.track(Vector3(40, 0, 5.2), "car", false, .05)
	_check(nav._network == loaded and not nav.points.is_empty()
			and absf(nav.points[0].z - 5.2) < .05, "Driving uses the outside lane of the same network")
	nav.track(Vector3(96, 0, 5.2), "car", false, .05)
	_check(nav.metres < 66.0 and nav.metres > 60.0, "Reset or long jump immediately updates remaining metres")
	nav.track(Vector3(96, 0, -5.2), "car", false, .5)
	_check(nav.points.is_empty(), "No false route driving away on the disconnected opposing lane")
	nav.track(Vector3(96, 0, 5.2), "car", false, .01)
	nav.track(Vector3(96, 0, 5.2), "car", false, .5)
	_check(not nav.points.is_empty(), "Rejoin the network even when stopped during the retry delay")
	nav.set_waypoint(Vector2(206, 3))
	_check(nav.points.is_empty() and nav.metres > 109.0, "Disconnected road keeps bearing and direct distance only")
	nav.set_waypoint(Vector2(140, 5.2))
	nav.set_objective(Vector3(121, .15, 9.1), "Цель")
	_check(nav.destination.x == 121 and nav.waypoint.x == 140, "Objective takes priority without destroying the pin")
	var active := nav._last_search
	nav.track(Vector3(98, 0, 5.2), "car", false, .1)
	nav.set_objective(Vector3(121, .15, 9.1), "Другая подпись")
	_check(nav.caption == "Другая подпись" and nav._last_search == active, "Caption changes reuse route")
	nav.set_waypoint(Vector2(150, 5.2))
	nav.set_objective(Vector3.INF, "")
	_check(nav.destination.x == 150 and not nav.points.is_empty(), "Return to the latest personal pin")
	nav.track(Vector3(125, 20, 1.8), "", false, .1)
	_check(nav.points.is_empty() and nav._network == loaded, "Flight has no road directions")
	nav.set_waypoint(Vector2.INF)
	_check(nav.points.is_empty() and not nav.destination.is_finite(), "Clear personal route")
	var empty := Navigation.new(Document.Layout.new(), start)
	empty.set_waypoint(Vector2(96, 9))
	_check(empty.points.is_empty() and is_finite(empty.metres), "Empty document supports manual bearings")


func _decks() -> void:
	var doc := Document.new()
	var start := Vector3(-29, .02, 5.2)
	doc.add_road("avenue_diamond_interchange", Vector3.ZERO)
	var nav := Navigation.new(doc.layout, start)
	nav.track(start, "car", false, .016)
	nav.set_objective(Vector3(30, 0, 5.2), "Под мостом")
	_check(nav.points.size() > 1 and nav.metres < 61 and nav.points[-1].y < .1, "Lower deck without switching levels")
	nav.track(Vector3(-5.2, 8, 5.2), "car", false, .5)
	_check(nav.points.is_empty() or nav.points[0].y > 7.9, "Position overhead never counts as progress below")
	nav.set_objective(Vector3(-5.2, 8, 60), "Верхняя дорога")
	_check(nav.points.size() > 1 and nav.points[-1].y > 7.9 and nav.metres < 57, "Track the raised deck")
	nav.set_objective(Vector3(-5.2, 0, 5.2), "Под мостом")
	_check(nav.metres > 7.9, "Same XZ on another level is not arrival")


func _marea() -> void:
	var plan := Document.new()
	Marea.build(plan)
	var start := Vector3(-38, .15, -9.14)
	var nav := Navigation.new(plan.layout, start)
	nav.set_objective(Vector3(10.3, .15, 34.6), "Side B Records")
	var metres := nav.metres
	_check(nav.points.size() > 5 and metres > start.distance_to(nav.objective) + 5.0
			and metres < 150.0, "Use sidewalks and crosswalks to reach Side B Records")
	nav.track(Vector3(-39, 0, 1.82), "car", false, 0)
	_check(not nav.points.is_empty() and nav.points[-1].distance_to(nav.objective) < 9,
			"Continue driving to the curb at Side B Records")


func _controls() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2560, 1440)
	root.add_child(viewport)
	var overlay := Control.new()
	overlay.theme = S.theme()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.add_child(overlay)
	overlay.size = Vector2(1280, 720)
	overlay.scale = Vector2.ONE * 2
	var map := Map.new()
	overlay.add_child(map)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var doc := Document.new()
	Marea.build(doc)
	var actor := Map.Player.new()
	root.add_child(actor)
	var start := Vector3(-38, .15, -9.14)
	actor.position = start
	map.configure(doc, start)
	await process_frame
	actor.position = start
	map.track(actor, null, 0)
	map.expanded = true
	await process_frame
	var pin := Vector2(70, 9)
	_click(viewport, map, pin)
	_check(map.navigation.waypoint.distance_to(pin) < .01, "Right click places a pin in a scaled map")
	_click(viewport, map, Vector2(65, -168), MOUSE_BUTTON_WHEEL_UP)
	var other := Vector2(10.3, 34.6)
	_click(viewport, map, other)
	_check(map.navigation.waypoint.distance_to(other) < .01, "Moving the pin after zoom follows the cursor")
	_click(viewport, map, other)
	_check(not map.navigation.destination.is_finite(), "Right click on marker removes it")
	_click(viewport, map, pin)
	map.set_patrol(Vector3(0, 0, 63))
	map.set_objective(Vector3(-10, .15, -70), "Кинотеатр")
	await process_frame
	_check(map.navigation.mission and map.navigation.waypoint.distance_to(pin) < .01, "Personal and mission pins coexist")
	map.expanded = false
	var zone := Map.Ports.new()
	root.add_child(zone)
	map.track(actor, zone, .1)
	_check(not map.navigation.destination.is_finite() and map.navigation.points.is_empty(), "City markers stay out of ports")
	map.set_waypoint(Vector2(10, -230))
	_check(map.navigation.destination.y == -230 and map.navigation.points.is_empty(), "Local port waypoint")
	map.track(actor, null, .1)
	_check(map.navigation.mission and map.navigation.destination == Vector2(-10, -70), "Restore city objective after transfer")
	map.clear_objective()
	map.clear_patrol()
	_check(map.navigation.destination.distance_to(pin) < .01 and not map._patrol.is_finite(), "Resume personal pin")
	map.clear_waypoint()
	_check(not map.navigation.destination.is_finite(), "Delete from menu clears the pin")
	map.configure(Document.new(), Vector3.ZERO)
	_check(not map.navigation._network and not map.navigation.destination.is_finite(), "Reconfiguring discards old world")
	zone.free()
	actor.free()
	viewport.free()


func _settle(nav: Navigation) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while nav.pending() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not nav.pending(), "Background directions completed")


func _background() -> void:
	var plan := Document.new()
	for i in Navigation.Network.PARALLEL_SECTIONS:
		plan.layout.pieces.append({"id": "avenue_straight_32",
				"pose": Transform3D(Basis.IDENTITY, Vector3(32 * i, 0, 0))})
	plan.layout.rebuild_ports()
	var start := Vector3(3, .15, 9.0)
	var network := Navigation.Network.new()
	network.build(plan.layout)
	var reference := Navigation.new(plan.layout, start, network)
	reference.set_waypoint(Vector2(1600, 9))
	var map := Map.new()
	map.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(map)
	map.configure(plan, start, network)
	var nav := map.navigation
	map.expanded = true
	paused = true
	map.set_waypoint(Vector2(155, 9))
	var first := nav._task
	map.set_waypoint(Vector2(640, 9))
	map.set_waypoint(Vector2(1600, 9))
	_check(nav.pending() and nav._task == first and nav.points.is_empty(), "Coalesce clicks while paused")
	await _settle(nav)
	_check(not reference.points.is_empty() and nav.points == reference.points and nav.metres == reference.metres,
			"Only the latest pin is displayed, with the original route and distance")
	_check(not map.is_processing(), "No polling when idle")
	map.set_waypoint(Vector2(470, 9))
	map.clear_waypoint()
	await _settle(nav)
	_check(nav.points.is_empty() and nav.metres == 0.0, "A removed pin cannot reappear")
	map.set_waypoint(Vector2(1600, 9))
	var reset := Vector3(700, .15, 9)
	nav.track(reset, "walk", false, .016)
	await _settle(nav)
	_check(not nav.points.is_empty() and nav.points[0].distance_to(reset) < 1.0,
			"Teleport while paused starts a fresh search without another movement event")
	paused = false
	map.set_waypoint(Vector2(920, 9))
	var lane := Vector3(72, 0, 5.2)
	nav.track(lane, "car", false, .016)
	await _settle(nav)
	_check(not nav.points.is_empty() and nav.points[0].distance_to(lane) < 1.0, "Switch from sidewalk to lane mid-search")
	map.set_waypoint(Vector2(760, 5.2))
	nav.track(Vector3(420, 20, 5.2), "car", false, .016)
	await _settle(nav)
	_check(nav.points.is_empty(), "A teleport cannot publish the old street")
	nav.track(lane, "car", false, .016)
	map.set_waypoint(Vector2(160, 5.2))
	_check(nav.pending(), "Request still outstanding at exit")
	var stage := Node3D.new()
	root.add_child(stage)
	_check(plan.bind_stage(stage) == OK, "Construct real road lighting for a cold map")
	var lighting := plan._content.get_node("RoadLighting") as Navigation.Layout.RoadLights
	map.configure(plan, start)
	_check(not nav.pending() and not network._graphs.has("car"), "Do not extend the borrowed graph cache")
	nav = map.navigation
	var routes := nav._network as Navigation.PlayRoutes
	_check(not routes._lights.is_empty() and is_same(routes._lights, lighting.pending_placements),
			"Reuse the current light survey when no walking graph is available")
	await process_frame
	_check(not routes._lights.is_empty() and lighting.pending_placements.is_empty(),
			"Only the map retains the survey until the first walking query")
	_check(nav._network._graphs.is_empty() and nav._network._sections.is_empty(),
			"A traffic-free plan defers its graph and track samples")
	map.set_waypoint(Vector2(1600, 9))
	await _settle(nav)
	_check(nav.points == reference.points and nav.metres == reference.metres, "Cold cache uses the same lamp offsets")
	nav.track(lane, "car", false, .016)
	map.set_waypoint(Vector2(80, 5.2))
	await _settle(nav)
	_check(not nav.points.is_empty() and nav.points[0].distance_to(lane) < 1.0, "Build the missing vehicle graph")
	_check(routes._lights.is_empty() and routes._pieces.is_empty() and routes._sections.is_empty()
			and routes._joints.is_empty(), "Release build inputs after both graphs are ready")
	map.configure(plan, start, routes)
	nav = map.navigation
	_check(nav._network._graphs == routes._graphs and nav._network._sections.is_empty(),
			"Reuse two warm graphs without rebuilding tracks")
	map.set_waypoint(Vector2(190, 5.2))
	map.free()
	plan.bind_stage(null)
	stage.free()
	_check(not nav.pending(), "Closing the map joins the outstanding request")


func _click(viewport: SubViewport, map: Map, at: Vector2, button := MOUSE_BUTTON_RIGHT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = map._clip.get_global_transform() * map.project(at)
	event.global_position = event.position
	viewport.push_input(event, true)
	event.pressed = false
	viewport.push_input(event, true)
