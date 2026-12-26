extends "res://tools/game/interactions/journey/journey.gd"

## godot --headless --path . --fixed-fps 60 --script res://tools/game/interactions/journey/measure_actions.gd -- --map=marea
## --map=small or --map=island uses a private plan. Timings are descriptive,
## never a frame-rate requirement. Use locations/luma_bay/checks/benchmark.gd
## for the cost of the full frame, renderer and editor.
const Focus := Session.Interactions.Focus
const ISLAND := "res://locations/luma_bay/island.json"
const DT := 1. / 60.
const WARM := 60
const SAMPLES := 300

var district := "marea"
var hub: Session.Interactions
var counter: Dictionary
var stages := {}
var scenarios := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			district = arg.trim_prefix("--map=")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	if _check(district in ["small", "marea", "island"] and Engine.physics_ticks_per_second == 60,
			"Choose small, marea or island at 60 Hz") and _build():
		await _ticks(WARM)
		_tap(KEY_V)
		await _street()
		await _conversation()
		await _order()
		await _drive()
		_check(scenarios == 8, "All eight controller scenarios completed")
	await _finish("INTERACTION_PERF", {"map": district, "scenarios": scenarios, "stages_ms": stages})


func _build() -> bool:
	var mark := Time.get_ticks_usec()
	var plan: Session.Document
	if district == "island":
		plan = Session.Document.new()
		if not _check(plan.load_json(ISLAND) == OK, "Load the full island"):
			return false
	elif district == "small":
		plan = Session.Document.new()
		plan.add_road("street_straight_32", Vector3.ZERO)
		plan.presentation.walkers = [{"points": [[2, .15, 5.4], [30, .15, 5.4]], "lane": .2, "count": 4}]
		plan.add_object("citrus_market", Vector3(4, 0, -16), 180)
		plan.add_object("redwood_corner", Vector3(26, 0, -16), 180)
		plan.add_object("paper_nautilus", Vector3(24, 0, 19))
		plan.add_object("aster_wayfinder", Vector3(30, 0, 9))
		plan.add_object("juniper_stop_post", Vector3(32, 0, 9))
		plan.add_object("paseo_refill", Vector3(34, 0, 9))
	stages.plan = (Time.get_ticks_usec() - mark) * .001
	mark = Time.get_ticks_usec()
	_isolate(Session.new())
	root.add_child(game)
	if not _check(game.start(plan, false) == OK and game.interactions, "Start " + district):
		return false
	stages.session = (Time.get_ticks_usec() - mark) * .001
	var city := game.district
	if not _check(city.motion and city.motion._contacts and city.motion._contacts.promenade
			and (district != "island" or city.motion.rail_services.size() == 2), "Complete play copy with pedestrians"):
		return false
	hub = game.interactions
	for mark_at: Dictionary in hub.inventory_provider().work_places():
		if mark_at.work == "breakfast":
			for shop in hub.targets("Магазин"):
				if shop.point == mark_at.point:
					counter = shop
					break
	print("INTERACTION_SETUP ", JSON.stringify({"map": district, "godot": Engine.get_version_info().string,
			"renderer": DisplayServer.get_name(), "method": RenderingServer.get_current_rendering_method(),
			"gpu": RenderingServer.get_video_adapter_name(), "actor_count": city.motion.actors.size(),
			"cpu": OS.get_processor_name(), "resolution": str(root.size), "hz": Engine.physics_ticks_per_second,
			"warmup": WARM, "stages_ms": stages, "roads": city.plan.layout.pieces.size(),
			"objects": city.plan.objects.size(), "walkers": city.motion._contacts.promenade.walkers.size(),
			"targets": hub._focus.places.size(), "indexed_cells": hub._focus._cells.size()}))
	return _check(counter.get("model") == "citrus_market", "Real breakfast offer on this map")


static func _summary(values: PackedInt64Array) -> Dictionary:
	var count := values.size()
	if not count:
		return {}
	var total := 0
	for value in values:
		total += value
	values.sort()
	return {"n": count, "mean": snappedf(float(total) / count, .01), "p50": values[ceili(.5 * count) - 1],
			"p95": values[ceili(.95 * count) - 1], "max": values[-1]}


func _density(feet: Vector3) -> int:
	return hub._focus._cells.get(Focus._cell(feet), []).size()


func _measure(label: String, count := SAMPLES, move := false, warm := WARM) -> void:
	await _ticks(warm)
	await process_frame
	var picking := menu.visible
	var start := game.player.global_position
	var scans := PackedInt64Array()
	var idle := PackedInt64Array()
	var draw := PackedInt64Array()
	var total := PackedInt64Array()
	var hits := 0
	var cells := 0
	var peak := 0
	var speaking := 0
	# Dispatch only the interaction part of Session's two callbacks here.
	# The normal player, contact solver, traffic and crowd continue to tick.
	# Time only controller calls, excluding sampling and engine frame waits.
	game.set_physics_process(false)
	game.set_process.call_deferred(false)
	if move:
		_key(KEY_W, true)
	var frame := Engine.get_physics_frames()
	for i in count:
		await physics_frame
		if menu.visible != picking or paused != picking:
			break
		var before := hub._next_scan
		var mark := Time.get_ticks_usec()
		if picking:
			hub.validate_menu(DT)
		else:
			hub.advance(DT)
		var cost := Time.get_ticks_usec() - mark
		# A scan resets the actual timer. Do not force one on every tick.
		if hub._next_scan > before:
			scans.append(cost)
		else:
			idle.append(cost)
		await process_frame
		if not picking:
			mark = Time.get_ticks_usec()
			hub.track(DT)
			var overlay := Time.get_ticks_usec() - mark
			draw.append(overlay)
			cost += overlay
		total.append(cost)
		hits += int(not hub.current.is_empty())
		speaking += int(not hub.prompt.speaker.is_empty())
		peak = maxi(peak, hub._near.size())
		cells += _density(game.player.global_position)
	if move:
		_key(KEY_W, false)
	game.set_process.call_deferred(true)
	game.set_physics_process(true)
	var ticks := Engine.get_physics_frames() - frame
	var distance := game.player.global_position.distance_to(start)
	_check(total.size() == count and ticks == count and scans.size() > 0 and idle.size() > 0,
			label + " needs --fixed-fps 60, both scans and intervening ticks")
	if move:
		_check(distance > 1., "Movement reached the simulation in " + label)
	if label == "reply":
		_check(speaking == count, "The reply stayed live for the full sample")
	if label in ["counter", "dense"]:
		_check(hits > 0, "A nearby target was in view during " + label)
	var nearest := INF
	for target in hub._focus.places:
		nearest = minf(nearest, start.distance_to(target.point))
	print("INTERACTION_SERIES ", JSON.stringify({"map": district, "scenario": label, "paused_menu": picking,
			"warmup": warm, "ticks": ticks, "origin": str(start), "moved_m": snappedf(distance, .01),
			"counter_m": snappedf((start - counter.point).slide(Vector3.UP).length(), .01),
			"nearest_static_m": snappedf(nearest, .01),
			"cell_targets_mean": snappedf(float(cells) / count, .01), "peak_choices": peak,
			"ticks_with_focus": hits, "speaker_ticks": speaking, "scan_us": _summary(scans),
			"idle_us": _summary(idle), "track_us": _summary(draw), "total_us": _summary(total)}))
	scenarios += 1


func _street() -> void:
	var lane: Array = game.district.plan.presentation.walkers[0].points
	var start := Session.Document.Layout.point(lane[0])
	var heading := start.direction_to(Session.Document.Layout.point(lane[1]))
	game.player.spawn_at(start + heading * 2. + Vector3.UP * .03, start + heading * 12. + Vector3.UP * 1.65)
	await _measure("walk", SAMPLES, true)
	# Try the densest cells first, outside the timed interval.
	var ranked := hub.targets().filter(func(target): return target.has("approach"))
	ranked.sort_custom(func(a, b): return _density(a.approach) > _density(b.approach))
	for row: Dictionary in ranked.slice(0, 24):
		game.player.spawn_at(row.approach + Vector3.UP * .04, row.point)
		await _ticks(12)
		if game.player.can_interact() and not hub.current.is_empty():
			await _measure("dense")
			break
	# Pick a real patch of ground away from the order and all static points.
	var space := game.player.get_world_3d().direct_space_state
	for i in 48:
		var at: Vector3 = counter.approach + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48.) * 28.
		if _density(at):
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at - Vector3.UP, 1))
		if hit.is_empty() or hit.normal.y < .96 or absf(hit.position.y - at.y) > .3:
			continue
		game.player.spawn_at(hit.position + Vector3.UP * .04, counter.point)
		await _ticks(12)
		if game.player.can_interact() and hub.current.is_empty():
			await _measure("far")
			break


func _conversation() -> void:
	var motion := game.district.motion
	for actor in motion._contacts.promenade.walkers.slice(0, 16):
		var at := motion.to_global(actor.at)
		game.player.spawn_at(at - actor.forward * 1.45 + Vector3.UP * .02, at + Vector3.UP * 1.53)
		await _ticks(12)
		if hub.current.get("actor") != actor:
			continue
		_tap(KEY_E)
		if not _check(not paused and not hub.prompt.speaker.is_empty(), "A real pedestrian replies"):
			return
		await _measure("reply", 90, false, 6)
		_key(KEY_E, true)
		await _ticks(25)
		_key(KEY_E, false)
		if _check(menu.visible and _has("greet"), "Hold E for a conversation"):
			await _measure("dialog_menu")
			_tap(KEY_ESCAPE)
		return
	_check(false, "No physical pedestrian in reach")


func _order() -> void:
	game.player.spawn_at(counter.approach + Vector3.UP * .03, counter.point)
	await _measure("counter")
	if not await _open(counter) or not _select("work.start"):
		return
	_tap(KEY_ENTER)
	if not _check(menu.visible and menu.page == Menu.Page.CONFIRM, "Offer shown before acceptance"):
		return
	await _measure("offer_menu")
	# This one-shot input includes the real menu, order update and any save
	# and navigation work performed synchronously on the main thread.
	var mark := Time.get_ticks_usec()
	_tap(KEY_ENTER)
	var elapsed := Time.get_ticks_usec() - mark
	var next: Array = hub.inventory_provider().work_places()
	_check(not paused and next.size() == 1 and next[0].active and next[0].work == "breakfast",
			"Accept a reachable order at the counter")
	print("INTERACTION_ACCEPT ", JSON.stringify({"map": district, "input_us": elapsed,
			"campaign": game.outing != null, "order": "breakfast"}))


func _drive() -> void:
	game.return_home()
	if not _check(game.select_vehicle("juniper"), "Drive Juniper on this map"):
		return
	await _measure("drive", 120, true)
	_check(hub.current.get("driving", false), "Driver actions take precedence on the road")
