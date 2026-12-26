extends SceneTree

## Route selection stays independent of the episode and order stores.
const Map := preload("res://scripts/game/session/minimap.gd")
const Navigation := Map.Navigation
const Document := Map.Data.Document
const Marea := preload("res://scripts/game/session/marea.gd")
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	_priority()
	_floors()
	if not OS.has_feature("web"):
		await _background()
	print("MAP_PRIORITY_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _priority() -> void:
	var plan := Document.new()
	Marea.build(plan)
	var map := Map.new()
	var start := Vector3(-38, .15, -9.14)
	var shop := Vector3(10.3, .15, 34.6)
	var case := Vector3(-10, .15, -70)
	map.configure(plan, start)
	var nav := map.navigation
	map.set_waypoint(Vector2(70, 9))
	nav.set_shift(shop, "Забрать")
	_check(nav.goal == shop and not nav.mission and nav.on_shift and nav.points.size() > 5
			and map._route_color() == Map.SHIFT, "The order leads to the shop by sidewalk")
	nav.track(Vector3(-39, 0, 1.82), "car", false, 0)
	_check(not nav.points.is_empty() and nav.points[-1].distance_to(shop) < 9,
			"Continue an order by car on the same road network")
	nav.track(start, "walk", false, 0)
	map.set_objective(case, "Дело")
	_check(nav.goal == case and nav.mission and nav.on_shift and map._route_color() == Map.MISSION
			and nav.waypoint == Vector2(70, 9), "The episode has priority over the order and personal pin")
	var query := nav._last_search
	nav.track(start + Vector3.RIGHT, "walk", false, .1)
	var path := nav.points
	var doorstep := Vector3(44, .15, 9.1)
	map.set_place(doorstep, "Вход")
	nav.set_shift(doorstep, "Доставить")
	_check(nav._last_search == query and not path.is_empty() and nav.points == path,
			"Edits to both lower priorities reuse the episode route")
	map.clear_objective()
	_check(nav.goal == doorstep and nav.on_shift and not nav.mission and nav.shift_caption == "Доставить",
			"Leaving the episode reveals the latest delivery")
	nav.track(start + Vector3.RIGHT * 2, "walk", false, .1)
	query = nav._last_search
	nav.set_shift(doorstep, "Сдать заказ")
	nav.set_shift(Vector3.INF, "")
	_check(nav._last_search == query and not nav.on_shift and nav.goal == doorstep
			and nav.waypoint_title == "Вход" and map._route_color() == Map.PIN,
			"Changing the source or label at the same entrance needs no search")
	nav.set_shift(shop, "Доставить")
	map.clear_waypoint()
	_check(nav.goal == shop and not nav.manual().is_finite(), "Delete affects only the personal pin")
	map.set_place(doorstep, "Вход")
	nav.track(Vector3.ZERO, "", true, 0)
	map.set_waypoint(Vector2(17, 26))
	map.set_place(shop, "Город")
	nav.set_shift(case, "Снять вывеску")
	_check(nav.manual() == Vector2(17, 26) and not nav.on_shift and nav.points.is_empty()
			and nav.waypoint_title == "Вход", "A flight has its own bearing without city directions")
	nav.track(start, "walk", false, 0)
	_check(nav.goal == case and nav.on_shift and not nav.points.is_empty(), "Restore the delivery on landing")
	nav.set_shift(Vector3.INF, "")
	_check(nav.goal == doorstep and not nav.points.is_empty(), "Cancelling restores the exact personal address")
	map.free()


func _floors() -> void:
	var plan := Document.new()
	# Coincident carriageways make a height-blind snap unambiguous in the
	# test: the two destinations differ only in Y and there is no ramp.
	for level in [0, 8]:
		for i in 2:
			plan.layout.pieces.append({"id": "avenue_straight_32",
					"pose": Transform3D(Basis.IDENTITY, Vector3(i * 32, level, 0))})
	plan.layout.rebuild_ports()
	var start := Vector3(3, 8, 5.2)
	var under := Vector3(3, 0, 5.2)
	var map := Map.new()
	map.configure(plan, under)
	var nav := map.navigation
	nav.track(under, "car", false, 0)
	map.set_place(Vector3(59, 0, 5.2), "Нижняя дорога")
	_check(nav.points.size() > 1 and nav.points[-1].y < .1 and nav.metres < 57, "Route along the lower deck")
	nav.track(start, "car", false, 0)
	_check(nav.points.is_empty(), "Never join two parallel decks at an imaginary ramp")
	map.set_place(under, "Под мостом")
	_check(nav.goal == under and nav.metres >= 7.9 and nav.replaces_pin(start)
			and not nav.replaces_pin(under), "Confirm an address change directly above another floor")
	nav.set_shift(Vector3(59, 8, 5.2), "Над мостом")
	_check(nav.points.size() > 1 and nav.points[-1].y > 7.9 and nav.metres < 57, "Route to the raised deck")
	nav.set_shift(under, "Под мостом")
	_check(nav.metres >= 7.9 and (nav.points.is_empty() or nav.points[-1].y < .1),
			"Never count the upper road as delivery underneath")
	nav.set_shift(Vector3.INF, "")
	map.set_waypoint(Map.Data.xz(under))
	_check(nav.metres == 0 and nav.waypoint_title.is_empty(), "A free click discards the old floor and label")
	map.free()


func _background() -> void:
	var plan := Document.new()
	for i in Navigation.Network.PARALLEL_SECTIONS:
		plan.layout.pieces.append({"id": "avenue_straight_32",
				"pose": Transform3D(Basis.IDENTITY, Vector3(32 * i, 0, 0))})
	plan.layout.rebuild_ports()
	var nav := Navigation.new(plan.layout, Vector3(3, .15, 9), null, true)
	nav.set_objective(Vector3(81, .15, 9), "Дело")
	var task := nav._task
	nav.set_waypoint(Vector2(93, 9))
	nav.set_shift(Vector3(128, .15, 9), "Взять заказ")
	_check(nav.pending() and nav._task == task and not nav._superseded, "Do not interrupt a higher priority query")
	nav.set_objective(Vector3.INF, "")
	nav.set_shift(Vector3(410, .15, 9), "Новый адрес")
	nav.track(Vector3(48, 0, 5.2), "car", false, .02)
	_check(nav._task == task and nav._superseded, "Coalesce changes of destination and mode")
	var until := Time.get_ticks_msec() + 10000
	while nav.pending() and Time.get_ticks_msec() < until:
		nav.poll()
		await process_frame
	_check(not nav.pending() and nav.points.size() >= 2 and absf(nav.points[0].z - 5.2) < .1
			and absf(nav.points[-1].x - 410) < 3, "Only publish the latest route by car")
	nav.close()
