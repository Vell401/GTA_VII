extends SceneTree

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Lights := Layout.RoadLights
const Cache := preload("res://scripts/roads/fixture_cache.gd")

var checks := 0
var errors: Array[String] = []
var surveys := 0


func _initialize() -> void:
	_codec()
	var file := "res://.godot/fixture-cache-check-%d-%d.bin" % [OS.get_process_id(), Time.get_ticks_usec()]
	_replay(file)
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)
	print("FIXTURE_CACHE_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _codec() -> void:
	var pose := Basis(Vector3.UP, .173)
	var base := Vector3(1234.56, -2.13, -203.4)
	var lights: Array[Dictionary] = [
		{"piece": 1, "kind": "road", "base": base, "width": 3.0, "outward": pose.z,
				"boulevard": false, "scale": .66, "axes": pose.scaled(Vector3.ONE * .66), "level": .15, "tilt": -1.0},
		{"piece": 2, "kind": "rail_road", "base": base, "width": 10.77, "outward": pose.z,
				"boulevard": true, "scale": 1.0, "axes": pose, "level": .15, "tilt": .231234567891},
		{"piece": 3, "base": base, "kind": "tunnel", "height": 5.12, "beam": Vector3.DOWN},
		{"piece": 4, "base": base, "kind": "tunnel", "ceiling": 5.4, "outward": pose.z},
		{"piece": 5, "base": base, "kind": "tunnel", "ceiling": 5.6, "outward": pose.z, "axes": pose},
	]
	var raw := Cache.encode(lights)
	_check(Cache.decode(raw, 6) == lights, "Exact poles, lens height, strip and overhead axes")
	_check(Cache.decode(raw, 5).is_empty(), "Reject an invalid piece index")
	_check(Cache.decode(raw.slice(0, -1), 6).is_empty(), "Reject a truncated row")
	for field in [0, 1, 2, 3, 6, 9, 18, 19, 20, 21]:
		var broken := raw.duplicate()
		broken.encode_double(field * 8, NAN)
		_check(Cache.decode(broken, 6).is_empty(), "Reject non-finite field %d" % field)
	lights[0].kind = "unknown"
	_check(Cache.encode(lights).is_empty(), "Never drop an unknown fixture")


func _survey(pieces: Array, routes_for: Callable) -> Array[Dictionary]:
	surveys += 1
	return Lights._placements(pieces, routes_for)


func _replay(path: String) -> void:
	var cache := Cache.new()
	var pieces: Array[Dictionary] = []
	for id in ["street_straight_32", "avenue_straight_32", "street_tunnel_straight_32", "alley_straight_24"]:
		pieces.append({"id": id, "pose": Transform3D(Basis.IDENTITY, Vector3(0, 0, 80 * pieces.size()))})
	_check(not Cache.enabled(pieces.size()), "Keep small roads off disk")
	var script: GDScript = Lights
	if not script.get_script_constant_map().has("LightingSurvey"):
		var result := cache.resolve(pieces, Layout.routes_for, _survey, path)
		_check(result == Lights.placements(pieces, Layout.routes_for) and surveys == 1
				and not FileAccess.file_exists(path), "A layout without a deck survey uses the live calculation")
		return
	var piece := {"id": "drawn", "pose": Transform3D(Basis.IDENTITY, Vector3(-105, 0, 86)),
			"curve": {"profile": "street", "a": [24, 0], "b": [48, 9], "end": [72, 2, 12]}}
	pieces.append(piece)
	var curves: Array[Layout.RoadCurve] = [Layout.alignment(piece)]
	_check(cache.signature(pieces, Layout.routes_for).is_empty(), "Never restore a deck before it exists")
	var drawn: GDScript = Cache.Drawn
	drawn.call(&"prepare_geometry", curves)
	var inputs := cache.signature(pieces, Layout.routes_for)
	_check(inputs.size() == Cache.HEADER, "Fingerprint a completed road plan")
	_check(cache.signature(pieces, func(row): return Layout.routes_for(row)).is_empty(),
			"Custom route providers cannot claim the built-in layout")
	var direct := cache.resolve(pieces, Layout.routes_for, _survey, path)
	_check(not direct.is_empty() and surveys == 1 and FileAccess.file_exists(path), "Capture a complete survey")
	var replay := cache.resolve(pieces.duplicate(true), Layout.routes_for, _survey, path)
	_check(replay == direct and surveys == 1 and not is_same(replay, direct), "Restore a fresh survey on a play copy")
	replay[0].base = Vector3.INF
	_check(cache.resolve(pieces, Layout.routes_for, _survey, path) == direct and surveys == 1,
			"Neither a reader nor a previous call can mutate the saved survey")
	var edited := pieces.duplicate(true)
	edited.reverse()
	_check(cache.signature(edited, Layout.routes_for) != inputs, "Retain the road order")
	edited = pieces.duplicate(true)
	edited[-1].curve.end[1] = 2.01
	_check(cache.signature(edited, Layout.routes_for) != inputs, "A new grade invalidates the layout")
	edited = pieces.duplicate(true)
	edited[0].pose.origin.x += .01
	var moved := cache.resolve(edited, Layout.routes_for, _survey, path)
	_check(surveys == 2 and moved != direct and moved == Lights._placements(edited, Layout.routes_for),
			"An edited pose rebuilds the exact current positions")
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if not file:
		_check(false, "Open the completed file for the damage test")
		return
	file.seek(Cache.HEADER + 7)
	var byte := file.get_8()
	file.seek(Cache.HEADER + 7)
	file.store_8(byte ^ 1)
	file.close()
	_check(cache.resolve(edited, Layout.routes_for, _survey, path) == moved and surveys == 3,
			"A damaged record falls back to the current geometry")
	_check(cache.resolve(edited, Layout.routes_for, _survey, path) == moved and surveys == 3,
			"Publish a fresh record after restoring the damage")
