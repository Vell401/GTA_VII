extends SceneTree

## Compare foreground and worker queries on the same warmed island graphs.
## The wait for a route is separate from the time spent on the main thread.
const Navigation := preload("res://scripts/game/session/map_navigation.gd")
const Document := preload("res://tools/city_editor/document.gd")
const PLAN := "res://locations/luma_bay/island.json"
const SAMPLES := 17
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var doc := Document.new()
	if doc.load_json(PLAN) != OK:
		push_error(doc.load_problem)
		quit(1)
		return
	var network := Navigation.Network.new()
	network.build(doc.layout, doc.objects)
	for mode in ["car", "walk"]:
		network._graph(mode)
	_compare(doc, network, "car", Vector3(219.6058, .041406, -90.40491))
	_compare(doc, network, "walk", Vector3(230, .134775, -107.6))
	print("ISLAND_NAVIGATION ", JSON.stringify({"cpu": OS.get_processor_name(),
			"godot": Engine.get_version_info().string, "display": DisplayServer.get_name(), "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _compare(doc: Document, network: Navigation.Network, mode: String, start: Vector3) -> void:
	var graph := network._graph(mode)
	var count := graph._star.get_point_count()
	if count < SAMPLES:
		errors.append("Missing island paths for " + mode)
		return
	var nav := Navigation.new(doc.layout, start, network, true)
	var reference := Navigation.new(doc.layout, start, network)
	reference.track(start, mode, false, 0.0)
	nav.track(start, mode, false, 0.0)
	var sync := PackedInt64Array()
	var submit := PackedInt64Array()
	var apply := PackedInt64Array()
	var elapsed := PackedInt64Array()
	var reachable := 0
	# Include a short local route and sample the rest of the graph by
	# insertion order. Some islands of pavement have no connecting path.
	for i in SAMPLES:
		var pin := Vector2(84, -90)
		if i > 0:
			var id := floori((i - .5) * count / (SAMPLES - 1))
			var at := graph._star.get_point_position(id)
			pin = Vector2(at.x, at.z)
		# Alternate the first query to limit the effect of cache warmth.
		for trial in 2:
			var before := Time.get_ticks_usec()
			if trial == i % 2:
				reference.set_waypoint(pin)
				sync.append(Time.get_ticks_usec() - before)
				continue
			nav.set_waypoint(pin)
			submit.append(Time.get_ticks_usec() - before)
			if not nav.pending():
				errors.append("Expected a worker for " + mode)
				nav.close()
				return
			while nav.pending():
				OS.delay_msec(1)
				var poll := Time.get_ticks_usec()
				if nav.poll():
					apply.append(Time.get_ticks_usec() - poll)
			elapsed.append(Time.get_ticks_usec() - before)
		if nav.points != reference.points or nav._chain != reference._chain or nav.metres != reference.metres:
			errors.append("%s route %d differs" % [mode, i])
		reachable += int(not nav.points.is_empty())
	nav.close()
	if reachable == 0:
		errors.append("No reachable destinations for " + mode)
	sync.sort()
	submit.sort()
	apply.sort()
	elapsed.sort()
	var middle := SAMPLES >> 1
	print("ISLAND_DIRECTIONS ", JSON.stringify({"mode": mode, "nodes": count, "samples": SAMPLES,
			"reachable": reachable, "sync_median_us": sync[middle], "sync_max_us": sync[-1],
			"submit_median_us": submit[middle], "apply_median_us": apply[middle],
			"submit_max_us": submit[-1], "apply_max_us": apply[-1], "elapsed_median_us": elapsed[middle]}))
