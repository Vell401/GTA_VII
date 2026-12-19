extends SceneTree

const Signals := preload("res://scripts/mobility/traffic_signals.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Sections := preload("res://scripts/mobility/route_sections.gd")
const OUTPUT := "res://.godot/road-kit-qa/signals"
var errors: Array[String] = []
var car_gap := INF
var walk_gap := INF


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var catalog := Catalog.new()
	var mast := catalog.instantiate_object("pacific_mast_signal") as Signals
	_check(is_instance_valid(mast), "Pacific is a working signal in the editor catalog")
	if mast:
		root.add_child(mast)
		_check(mast._windows.size() == 6, "All six optical surfaces are driven")
		_clock(mast)
		mast.free()
	var plan := Layout.new()
	for id in ["street_t", "avenue_t", "avenue_street_t", "avenue_cross", "street_cross", "street_y"]:
		var i := plan.pieces.size()
		plan.add_piece(id, Transform3D(Basis(Vector3.UP, i * .47), Vector3(i * 92, 3, 0)))
	DirAccess.make_dir_recursive_absolute(OUTPUT.get_base_dir())
	_check(plan.save_plan(OUTPUT + ".json") == OK, "Save an editable road plan")
	var restored := Layout.new()
	_check(restored.load_plan(OUTPUT + ".json") == OK, "Read all rotated junctions")
	var stage := Node3D.new()
	for i in 2:
		restored.rebuild_fixtures(stage)
		_check(stage.get_node("TrafficSignals").get_child_count() == 17, "Stable rebuild, no Y signals")
	root.add_child(stage)
	_shared_clock(stage.get_node("TrafficSignals"))
	restored.pieces.clear()
	restored.rebuild_fixtures(stage)
	_check(not stage.has_node("TrafficSignals"), "No orphan signals after clearing the roads")
	stage.free()
	_check(plan.export_scene(OUTPUT + ".tscn") == OK, "Export signal nodes with road geometry")
	var packed := ResourceLoader.load(OUTPUT + ".tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed:
		var scene := packed.instantiate() as Node3D
		scene.rotation.y = .79
		root.add_child(scene)
		await physics_frame
		await physics_frame
		_installed(plan, scene)
		scene.free()
	else:
		_check(false, "Reload exported junctions")
	print("CITY_TRAFFIC_SIGNALS_CHECK ", JSON.stringify({"car_gap": car_gap, "walk_gap": walk_gap, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _shared_clock(clock: Signals.PhaseClock) -> void:
	var materials := {}
	for time in [0, 12000, 15000, 16000, 28000, 31000, 32000]:
		clock.advance(time)
		for mast: Signals in clock.get_children():
			_check(not mast.is_processing(), "Installed mast uses the network clock")
			for window in mast._windows:
				var lens: ShaderMaterial = window.mesh.get_active_material(window.slot)
				var key := Vector2i(mast.phase, window.color)
				_check(materials.get_or_add(key, lens) == lens and
						lens.get_shader_parameter("lit") == (window.color == Signals.aspect(mast.phase, time)),
						"Shared light matches traffic permission at %d" % time)
	_check(materials.size() == 6, "Exactly three lenses per phase")


func _clock(mast: Signals) -> void:
	for phase in 2:
		for time in [0, 11999, 12000, 14999, 15000, 15999, 16000, 31999, 32000]:
			var now: int = time + phase * 16000
			var expected := Signals.Aspect.GREEN if time % 32000 < 12000 else (
					Signals.Aspect.AMBER if time < 15000 else Signals.Aspect.RED)
			var current := Signals.aspect(phase, now)
			_check(current == expected, "Aspect at %d" % now)
			_check(Signals.allows(phase, now) == (expected == Signals.Aspect.GREEN), "Actor timing")
			_check(Signals.allows(-1, now) and not (Signals.allows(0, now) and Signals.allows(1, now)), "Phase exclusion")
			mast._show(current)
			for window in mast._windows:
				var lens: ShaderMaterial = window.mesh.get_active_material(window.slot)
				_check(lens.get_shader_parameter("lit") == (window.color == current), "Active lens")


func _installed(plan: Layout, scene: Node3D) -> void:
	var seen := {}
	var fixtures := scene.get_node("TrafficSignals")
	var space := scene.get_world_3d().direct_space_state
	for mast: Signals in fixtures.get_children():
		var index: int = mast.get_meta("road_piece")
		var slot: int = mast.get_meta("signal_port")
		var piece := plan.pieces[index]
		var port: Dictionary = Layout.ports_for(piece)[slot]
		var out := Vector3(port.out[0], 0, port.out[1])
		var local: Transform3D = piece.pose.affine_inverse() * mast.transform
		var narrow: bool = port.profile == "street"
		seen[Vector2i(index, slot)] = true
		_check(piece.id != "street_y" and -local.basis.z.dot(out) > .9999, "Driver-facing signal")
		_check(mast.phase == int(absf(out.z) > .9), "Phase relative to local junction axes")
		_check(mast.single_lane == narrow and mast._windows.size() == (3 if narrow else 6), "Lane span")
		_check(mast.find_child("Extension", true, false).visible != narrow, "Correct extension after export")
		var right := -out.cross(Vector3.UP)
		var offset := right.dot(local.origin)
		_check(absf(offset - 2.70 - (1.80 if narrow else 5.20)) < .26, "First head above incoming lane")
		if not narrow:
			_check(absf(offset - 6.10 - 1.80) < .26, "Second head above incoming lane")
		for x in [-.20, .20]:
			for z in [-.20, .20]:
				var point := mast.to_global(Vector3(x, 0, z))
				var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .3, point - Vector3.UP * .3)
				ray.exclude = [mast.get_node("StreetCollision").get_rid()]
				var hit := space.intersect_ray(ray)
				_check(not hit.is_empty() and absf(point.y - hit.position.y) < .04, "Base in pavement")
		for lamp: Node3D in scene.get_node("RoadLighting/Fixtures").get_children():
			_check(lamp.position.distance_to(mast.position) > 1.8, "Signal separated from street lighting")
		for track in Sections.new(piece).tracks:
			var points: PackedVector3Array = track.points
			for k in range(1, points.size()):
				var p := Geometry3D.get_closest_point_to_segment(local.origin, points[k - 1], points[k])
				var gap := Vector2(p.x - local.origin.x, p.z - local.origin.z).length()
				if track.mask == Sections.WALK:
					walk_gap = minf(walk_gap, gap)
				else:
					car_gap = minf(car_gap, gap)
	_check(seen.size() == 17 and fixtures.get_child_count() == 17, "One signal for each controlled approach")
	_check(walk_gap > .61 and car_gap > 1.4, "Pedestrian and turning vehicle clearance")
