extends SceneTree

## Physical routes through the junctions, the ramp, the underpass and the park.
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Overlap := preload("res://tools/roads/road_overlap.gd")
const Foundations := preload("res://scripts/roads/kit_foundations.gd")
const RADIUS := 224.0 / PI
const BRANCH_ARM := 82.0 - RADIUS

var layout := Layout.new()
var space: PhysicsDirectSpaceState3D
var vehicle := PhysicsShapeQueryParameters3D.new()
var walker := PhysicsShapeQueryParameters3D.new()
var errors: Array[String] = []
var failed := 0
var wheel_probes := 0
var vehicle_positions := 0
var walking_positions := 0
var min_clearance := INF
var ramp_grade := 0.0
var placement_checks := 0
var foundation_levels := {}


func _initialize() -> void:
	_run.call_deferred()


func _require(ok: bool, message: String, at: Vector3) -> void:
	if ok:
		return
	failed += 1
	if errors.size() < 15:
		errors.append("%s at %s" % [message, at])
		push_error(errors[-1])


func _join(id: String, from_piece: int, from_slot: int, new_slot := 0) -> int:
	var target := layout.port_at(from_piece, from_slot)
	var pose := Layout.snap(id, new_slot, target)
	var piece := layout.add_piece(id, pose)
	_require(layout.find_open(from_piece, from_slot) < 0 and layout.find_open(piece, new_slot) < 0,
			"Both snapped sockets close on " + id, pose.origin)
	return piece


func _run() -> void:
	_check_placement()
	_check_legacy_sockets()
	var stack := layout.add_piece("stack_interchange", Transform3D.IDENTITY)
	_join("street_straight_32", stack, 0, 1)
	_join("street_straight_32", stack, 1)
	_join("viaduct_span_32", stack, 2, 1)
	_join("viaduct_span_32", stack, 3)

	var climb := layout.add_piece("viaduct_rise_8", Transform3D(Basis.IDENTITY, Vector3(180, 0, -40)))
	_join("viaduct_span_32", climb, 1)
	_join("street_straight_32", climb, 0, 1)

	var access := layout.add_piece("street_path_access", Transform3D(Basis(Vector3.UP, .32), Vector3(50, 0, 185)))
	var passage := _join("path_block_passage", access, 2)
	var tee := _join("path_t", passage, 1, 2)
	var threshold := _join("path_to_park", tee, 0)
	var fork := _join("park_fork", threshold, 1, 1)
	var park_bend := _join("park_curve_45", fork, 0)
	var park_run := _join("park_straight_24", fork, 2)
	var side_run := _join("path_straight_16", tee, 1)
	var path_bend := _join("path_curve_45", side_run, 1)
	var beyond_park_bend := _join("park_straight_24", park_bend, 1)
	var beyond_path_bend := _join("path_straight_16", path_bend, 1)

	var model := layout.scene_root()
	if not model:
		push_error("Road layout did not instantiate")
		quit(1)
		return
	root.add_child(model)
	await physics_frame
	await physics_frame
	space = model.get_world_3d().direct_space_state
	var body := BoxShape3D.new()
	body.size = Vector3(4.80, 2.30, 2.10)
	vehicle.shape = body
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.80
	capsule.radius = .36
	walker.shape = capsule

	for lane: float in [-1.85, 1.85]:
		for x in range(-118, 56, 2):
			_drive(Vector3(x, 0, 0), Vector3.RIGHT, lane)
		for z in range(-55, 118, 2):
			_drive(Vector3(0, 8, z), Vector3.BACK, lane)
		_drive_transfer(lane)
		for s in range(-8, 144, 2):
			_drive(Vector3(180 + s, _level(s), -40), Vector3(1, _slope(s), 0), lane)
	_check_underpass(body)
	_check_shoulder_join()
	body.size = Vector3(4.80, 2.30, 2.10)
	await _check_slips()

	_walk_segment(access, Vector3(4, 0, 5.2), Vector3(16, 0, 5.2))
	_walk_segment(access, Vector3(16, 0, 5.2), Vector3(16, 0, 12.4))
	for offset: float in [-.75, .75]:
		_walk_segment(passage, Vector3(0, 0, offset), Vector3(24, 0, offset))
	_walk_segment(tee, Vector3(-10, 0, 0), Vector3(10, 0, 0))
	_walk_segment(tee, Vector3.ZERO, Vector3(0, 0, 10))
	_walk_segment(side_run, Vector3.ZERO, Vector3(16, 0, 0))
	_walk_bend(path_bend, 12.0)
	_walk_segment(beyond_path_bend, Vector3.ZERO, Vector3(4, 0, 0))
	_walk_segment(threshold, Vector3.ZERO, Vector3(12, 0, 0))
	_walk_segment(fork, Vector3(-14, 0, 0), Vector3.ZERO)
	for direction: float in [-1, 1]:
		var angle := direction * deg_to_rad(36.0)
		_walk_segment(fork, Vector3.ZERO, 14 * Vector3(cos(angle), 0, sin(angle)))
	_walk_bend(park_bend, 16.0)
	_walk_segment(beyond_park_bend, Vector3.ZERO, Vector3(4, 0, 0))
	_walk_segment(park_run, Vector3.ZERO, Vector3(23.75, 0, 0))
	await _exported_foundations()

	print("ROAD_INTERCHANGE_CHECK ", JSON.stringify({"wheel_rays": wheel_probes, "body_positions": vehicle_positions,
			"pedestrian_positions": walking_positions, "min_underpass_clearance_m": snappedf(min_clearance, .001),
			"max_ramp_grade_percent": snappedf(100 * ramp_grade, .01), "placement_checks": placement_checks,
			"exported_footings_y": foundation_levels, "errors": errors, "failed": failed}))
	quit(0 if failed == 0 else 1)


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))


func _check_legacy_sockets() -> void:
	var old := Layout.new()
	for id in ["stack_interchange", "diamond_interchange", "clover_interchange", "trumpet_interchange"]:
		old.add_piece(id, Transform3D(Basis(Vector3.UP, .42), Vector3(old.pieces.size() * 700, 0, 0)))
	var sockets: Array[Vector3] = []
	var old_lengths := [[112, 32, 32, 112], [208, 208, 96, 96], [268, 268, 268, 268], [200, 200, 200]]
	for port in old.open_ports:
		var pose: Transform3D = old.pieces[port.piece].pose
		var level := Vector3.UP * float(port.pose.origin.y)
		sockets.append(pose.origin + level + port.pose.basis.x * float(old_lengths[port.piece][port.slot]))
	old.upgrade_plan(2)
	old.rebuild_ports()
	_require(old.open_ports.size() == sockets.size(), "Legacy tangent left a gap", Vector3.ZERO)
	for port in old.open_ports:
		var at: Vector3 = port.pose.origin
		_require(sockets.any(func(p: Vector3) -> bool: return p.distance_to(at) < .002),
				"Legacy socket moved", at)
	var count := old.pieces.size()
	old.upgrade_plan(Layout.SAVE_VERSION)
	_require(old.pieces.size() == count, "Do not extend a v3 layout twice", Vector3.ZERO)


func _check_slips() -> void:
	for id in ["diamond_interchange", "clover_interchange", "trumpet_interchange"]:
		var part := Layout.instantiate_piece(id)
		part.position.x = -750
		root.add_child(part)
		await physics_frame
		await physics_frame
		for route: Dictionary in Layout.Parts.PARTS[id].movement:
			if not route.oneway:
				continue
			for i in range(1, route.points.size()):
				var a := Layout.point(route.points[i - 1])
				var b := Layout.point(route.points[i])
				var axis := a.lerp(b, .5)
				var tangent := b - a
				var right := Vector3(-tangent.z, 0, tangent.x).normalized()
				var world := axis + part.position
				_drive(world, tangent, 0.0)
				if axis.y > .45 and axis.y < 7.55:
					for side in [-1, 1]:
						_floor_point(world + right * side * (float(route.half_width) + .55), .035)
		part.free()


func _check_placement() -> void:
	var overlap := Overlap.new()
	for yaw: float in [0.0, .51]:
		var placed := Transform3D(Basis(Vector3.UP, yaw), Vector3(85, 0, -27))
		for case: Array in [
			["street_straight_32", 16.0, 8.0, false, "Street passes through the free span"],
			["street_straight_32", 3.5, 8.0, true, "Street on the pier"],
			["street_straight_32", 10.1, 8.0, true, "Sidewalk clips the corner of the pier"],
			["street_straight_32", 3.5, 16.0, true, "Street intersects extended pier at grade"],
			["street_straight_32", 16.0, 16.0, false, "Street passes the raised span away from its pier"],
			["street_straight_32", 16.0, 5.55, true, "Box girder leaves insufficient vehicle headroom"],
			["path_straight_16", 16.0, 5.55, false, "Pedestrian passage fits below the girder"],
			["park_straight_24", 16.0, 3.45, true, "Park trail below pedestrian headroom"],
			["drawn", 16.0, 5.55, false, "Drawn park passage has sufficient headroom"],
			["drawn", 16.0, 3.45, true, "Low soffit above a drawn park passage"],
		]:
			var high := {"id": "viaduct_span_32", "pose": placed * Transform3D(Basis.IDENTITY, Vector3(0, case[2], 0))}
			var ground := {"id": case[0], "pose": placed * Transform3D(Basis(Vector3.UP, -PI / 2),
					Vector3(case[1], 0, -8))}
			if ground.id == "drawn":
				ground.curve = {"profile": "park", "a": [5, .15], "b": [11, -.15], "end": [16, 0, 0]}
			_placement_order(overlap, high, ground, case[3], case[4])
			_placement_order(overlap, ground, high, case[3], case[4])

		var first := {"id": "viaduct_span_32", "pose": placed * Transform3D(Basis.IDENTITY, Vector3(0, 8, 0))}
		var second := {"id": "viaduct_span_32", "pose": first.pose.translated_local(Vector3(32, 0, 0))}
		_placement_order(overlap, first, second, false, "Span socket remains open")

		var stack := {"id": "stack_interchange", "pose": placed}
		for z: float in [20, 36]:
			var cross_street := {"id": "street_straight_32", "pose": placed.translated_local(Vector3(-16, 0, z))}
			_placement_order(overlap, stack, cross_street, z == 20, "Street beneath assembled interchange")
			_placement_order(overlap, cross_street, stack, z == 20, "Interchange above existing street")


func _placement_order(overlap: Overlap, first: Dictionary, second: Dictionary, blocked: bool, label: String) -> void:
	var existing: Array[Dictionary] = [first]
	var result := overlap.conflicts(second.id, second.pose, existing, second.get("curve", {}))
	_require(result == blocked, label + " with " + first.id + " already placed", second.pose.origin)
	placement_checks += 1


func _exported_foundations() -> void:
	var raised := Layout.new()
	var base := Transform3D(Basis.IDENTITY, Vector3(-340, 0, -160))
	raised.add_piece("viaduct_rise_8", base)
	for id: String in ["viaduct_rise_8", "viaduct_span_32", "viaduct_rise_8"]:
		raised.add_piece(id, Layout.snap(id, 0, raised.port_at(raised.pieces.size() - 1, 1)))
	raised.add_piece("avenue_ramp_4", base.translated(Vector3(0, 12, -32)))
	var dir_ := "res://.godot/road-kit-qa"
	DirAccess.make_dir_recursive_absolute(dir_)
	var path := dir_ + "/high-viaduct.tscn"
	_require(raised.export_scene(path) == OK, "Export stacked viaduct", base.origin)
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not packed:
		_require(false, "Reload stacked viaduct", base.origin)
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await physics_frame
	await physics_frame
	_require(not scene.get_child(0).has_node("PierFoundations"), "Standard approach needs no extension", base.origin)
	for row: Array in [[1, "rise_8_to_16", Vector3(48, 0, 0)], [2, "span_at_16", Vector3(3.5, 0, 0)],
			[3, "rise_16_to_24", Vector3(48, 0, 0)], [4, "avenue_12_to_16", Vector3(36, 0, 3.65)]]:
		var part := scene.get_child(row[0]) as Node3D
		var foot := part.global_transform * Vector3(row[2])
		foot.y = -.45
		var mesh := part.get_node_or_null("PierFoundations") as MeshInstance3D
		_require(mesh != null and part.scene_file_path.ends_with(".glb"), "Export includes original model and extended piers", foot)
		var hit := _ray(foot + Vector3.DOWN * .30, foot + Vector3.UP * .30)
		_require(not hit.is_empty() and absf(hit.position.y - foot.y) < .003, "Physical footing reaches ground", foot)
		_require(not _ray(foot + Vector3(3, 1.65, 0), foot + Vector3(-3, 1.65, 0)).is_empty(), "Shaft has solid sides at grade", foot)
		if mesh and not hit.is_empty():
			var visual := (mesh.global_transform * mesh.get_aabb()).position.y
			_require(absf(visual - foot.y) < .003, "Visual footing reaches ground", foot)
			foundation_levels[row[1]] = [snappedf(visual, .001), snappedf(hit.position.y, .001)]
	scene.free()

	var ghost := Layout.instantiate_piece("viaduct_span_32")
	var tint := StandardMaterial3D.new()
	Foundations.apply(ghost, "viaduct_span_32", 16, tint)
	var visual := ghost.get_node_or_null("PierFoundations")
	Foundations.apply(ghost, "viaduct_span_32", 16, tint)
	_require(visual != null and visual == ghost.get_node_or_null("PierFoundations")
			and visual.find_children("*", "CollisionShape3D", true, false).is_empty(), "Ghost extension stays visual", Vector3.UP * 16)
	Foundations.apply(ghost, "viaduct_span_32", 8, tint)
	_require(not ghost.has_node("PierFoundations"), "Standard span retains original shaft", Vector3.UP * 8)
	ghost.free()


func _floor_point(at: Vector3, tolerance: float) -> Vector3:
	var hit := _ray(at + .33 * Vector3.UP, at - .33 * Vector3.UP)
	_require(not hit.is_empty() and absf(hit.position.y - at.y) < tolerance and hit.normal.y > .80,
			"Missing floor or unexpected step", at)
	return at if hit.is_empty() else hit.position


func _drive(axis: Vector3, tangent: Vector3, lane: float) -> void:
	var forward := tangent.normalized()
	var right := Vector3(-forward.z, 0, forward.x).normalized()
	var up := right.cross(forward).normalized()
	var road := axis + right * lane + Vector3.UP * .0275
	for wheelbase: float in [-1.44, 1.44]:
		for track: float in [-.83, .83]:
			_floor_point(road + forward * wheelbase + right * track, .065)
			wheel_probes += 1
	var height: float = vehicle.shape.size.y
	vehicle.transform = Transform3D(Basis(forward, up, right), road + up * (.22 + height * .5))
	_require(space.intersect_shape(vehicle, 1).is_empty(), "Vehicle body obstructed", road)
	vehicle_positions += 1


func _level(s: float) -> float:
	var x := clampf(s - 4.0, 0.0, 120.0)
	if x < 12:
		return x * x / 324.0
	if x > 108:
		return 8.0 - (120.0 - x) ** 2 / 324.0
	return (x - 6.0) * (8.0 / 108.0)


func _slope(s: float) -> float:
	return (_level(s + .05) - _level(s - .05)) * 10


func _turn(center: Vector3, lane: float) -> void:
	# Eight-metre turn from the inbound through lane into the perpendicular arm.
	for i in 17:
		var a := PI * .5 * i / 16
		var at := center + 8.0 * Vector3(-1 + sin(a), 0, 1 - cos(a))
		_drive(at, Vector3(cos(a), 0, sin(a)), lane)


func _compact_level(s: float) -> float:
	var x := clampf(s - 2, 0, 108)
	if x < 6:
		return x * x / 153.0
	if x > 102:
		return 8.0 - (108.0 - x) ** 2 / 153.0
	return (x - 3.0) * (8.0 / 102.0)


func _drive_transfer(lane: float) -> void:
	var bottom := Vector3(-82, 0, 0)
	var top := Vector3(0, 8, 82)
	_turn(bottom, lane)
	for i in 8:
		_drive(bottom + Vector3.BACK * lerpf(8, BRANCH_ARM, i / 7.0), Vector3.BACK, lane)
	var last_floor := Vector3.ZERO
	for s in 113:
		var a := s / RADIUS
		var axis := Vector3(-82 + RADIUS * (1 - cos(a)), _compact_level(s), BRANCH_ARM + RADIUS * sin(a))
		var grade_at := (_compact_level(s + .05) - _compact_level(s - .05)) * 10
		_drive(axis, Vector3(sin(a), grade_at, cos(a)), lane)
		var floor_at := _floor_point(axis + Vector3.UP * .055, .025)
		if s > 0:
			var run := Vector2(floor_at.x - last_floor.x, floor_at.z - last_floor.z).length()
			var grade := absf(floor_at.y - last_floor.y) / run
			ramp_grade = maxf(ramp_grade, grade)
			_require(grade < .080, "Ramp grade exceeds 8 percent", axis)
		last_floor = floor_at
	for i in 8:
		_drive(top + Vector3.LEFT * lerpf(BRANCH_ARM, 8, i / 7.0), Vector3.RIGHT, lane)
	_turn(top, lane)


func _check_shoulder_join() -> void:
	for side in [-1, 1]:
		for i in range(-4, 33):
			var s := i * .1
			var y := .15 * clampf(1.0 - s / 2.4, 0, 1)
			_floor_point(Vector3(-96 + s, y, side * 5.2), .008)
			# Consecutive viaduct sections must stay flush on the same station.
			_floor_point(Vector3(side * 5.2, 8, 96 - s), .008)


func _check_underpass(body: BoxShape3D) -> void:
	body.size = Vector3(7.5, 4.50, 2.45)
	for lane: float in [-1.85, 1.85]:
		for x in range(-15, 16):
			_drive(Vector3(x, 0, 0), Vector3.RIGHT, lane)
	for x: float in [-1.75, 0, 1.75]:
		for z: float in [-5.20, -1.85, 0, 1.85, 5.20]:
			var at := Vector3(x, .01, z)
			var ground := _floor_point(at, .16)
			var roof := _ray(ground + Vector3.UP * .12, ground + Vector3.UP * 8.0)
			_require(not roof.is_empty(), "Missing viaduct soffit", at)
			if not roof.is_empty():
				var clearance: float = roof.position.y - ground.y
				min_clearance = minf(min_clearance, clearance)
				_require(clearance > 6.48 and clearance < 6.68, "Underpass clearance changed", at)
	for z: float in [-20, 20]:
		var at := Vector3(0, 1.4, z)
		_require(not _ray(at + 3 * Vector3.LEFT, at + 3 * Vector3.RIGHT).is_empty(), "Missing pier", at)


func _walk_segment(piece: int, a: Vector3, b: Vector3) -> void:
	var pose: Transform3D = layout.pieces[piece].pose
	var steps := ceili(a.distance_to(b) / .70)
	var prev := Vector3.ZERO
	for i in range(steps + 1):
		var expected := pose * a.lerp(b, float(i) / steps) + Vector3.UP * .15
		var ground := _floor_point(expected, .025)
		var center := ground + Vector3.UP * .94
		walker.transform = Transform3D(Basis.IDENTITY, center)
		_require(space.intersect_shape(walker, 1).is_empty(), "Pedestrian capsule blocked", expected)
		if i > 0:
			walker.transform.origin = prev
			walker.motion = center - prev
			var fraction := space.cast_motion(walker)
			_require(fraction.size() == 2 and fraction[0] > .999, "Pedestrian passage obstructed", expected)
			walker.motion = Vector3.ZERO
		prev = center
		walking_positions += 1


func _walk_bend(piece: int, length_m: float) -> void:
	var radius := length_m / (PI / 4.0)
	var a := Vector3.ZERO
	for i in range(1, 17):
		var angle := PI / 4 * i / 16.0
		var b := radius * Vector3(sin(angle), 0, 1 - cos(angle))
		_walk_segment(piece, a, b)
		a = b
