extends SceneTree

## Full island integration test. Run separately because it instantiates all
## 939 sections and walks the actual stair geometry in the physics world.
const Session := preload("res://scripts/game/session.gd")
const Doc := preload("res://tools/city_editor/document.gd")
const PLAN := "res://locations/luma_bay/island.json"
const STEP := 1.0 / 60.0
const SIDEWALK := 0.135
var game: Session
var errors: Array[String] = []
var samples := 0
var paths := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var doc := Doc.new()
	if doc.load_json(PLAN) != OK:
		push_error(doc.load_problem)
		quit(1)
		return
	game = Session.new()
	root.add_child(game)
	if game.start(doc, false) != OK:
		push_error("Cannot enter Centro")
		game.free()
		quit(1)
		return
	for tick in 8:
		await physics_frame
	var player := game.player
	var start := Doc.Layout.point(doc.presentation.pedestrian_start.at)
	var district := game.district
	var motion := district.motion
	print("CENTRO_START ", player.position, " plants ", district.plan._planting_node.count)
	_check(player.is_on_floor() and player.position.distance_to(start) < .15, "Walk from Suncrest Square")
	_check(motion.rail_services.size() == 2, "Two scheduled trains")
	var actors := {}
	for actor in motion.actors:
		actors[actor.mode] = actors.get(actor.mode, 0) + 1
	_check(actors.get("car", 0) >= 1 and actors.get("bus", 0) >= 1 and actors.get("walk", 0) >= 1,
			"Resolve the traffic circuits and station walks")
	# Probe the static scene between ticks. Traffic obeys its own signal test.
	_scan(doc.presentation.walkers)
	_station(district.plan.node_for("road", 888), district.plan.node_for("road", 64))
	_return_trip("Pool", [_at(185, -107), _at(185, -119.7), _at(242, -119.7),
			_at(242, -138), _at(185, -138), _at(185, -107)])
	_return_trip("Shops", [_at(140, -6.1), _at(174, -5.95), _at(206, -6.4),
			_at(236, -6.2), _at(265, -6.4), _at(303, -6.8)])
	_check(game.select_vehicle("juniper") and game.player.vehicle != null
			and game.player.vehicle.global_position.distance_to(start) < 80, "Drive from the avenue near the bank")
	print("CENTRO_CHECK ", JSON.stringify({"actors": actors, "walks": paths, "samples": samples, "errors": errors}))
	game.free()
	quit(0 if errors.is_empty() else 1)


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, SIDEWALK, z)


func _station(station: Node3D, junction: Node3D) -> void:
	var paths_to_track: Array = Doc.Layout.Parts.PARTS.avenue_monorail_station.platform_paths
	for side in paths_to_track.size():
		for east: bool in [true, false]:
			var path := PackedVector3Array()
			for xyz in paths_to_track[side]:
				var p := Doc.Layout.point(xyz)
				if east:
					p.x = 96.0 - p.x
				path.append(station.to_global(p))
			path.reverse()
			if east:
				# Use the eastern zebra crossing, away from the pier line.
				for p in [station.to_global(Vector3(95.6, .15, 9.72)),
						junction.to_global(Vector3(-24, .15, 9.72)),
						junction.to_global(Vector3(-14.715, .15, 9.72)),
						junction.to_global(Vector3(-14.715, .15, -9.72)), _at(305, -105),
						_at(242, -105), _at(242, -148), _at(217, -148), _at(214, -154.65),
						Vector3(214, .475, -158.7)]:
					path.append(p)
			else:
				path.resize(path.size() - 1)
				for p in [_at(205.25, -69.8), _at(205.1, -58), _at(205.5, -37),
						_at(204, -23), _at(204, -6), _at(193, -6), _at(193, -8)]:
					path.append(p)
			_return_trip("Platform %d %s" % [side + 1, "east" if east else "west"], path)


func _return_trip(label: String, points: PackedVector3Array) -> void:
	_walk(label, points)
	points.reverse()
	_walk(label + " return", points)


func _walk(label: String, points: PackedVector3Array) -> void:
	var player := game.player
	player.spawn_at(points[0] + Vector3.UP * .025, points[1] + Vector3.UP * 1.65)
	for i in range(1, points.size()):
		var target := points[i]
		var budget := ceili((target.distance_to(player.position) + 1.0) / STEP)
		for tick in budget:
			var direction := (target - player.position).slide(Vector3.UP)
			if direction.length() < .042:
				break
			player._move(direction.normalized(), false, STEP)
		if not player.is_on_floor() or player.position.distance_to(target) > .155:
			_check(false, "%s blocked at %s toward %s" % [label, player.position, target])
			return
	paths += 1


func _scan(rows: Array) -> void:
	var space := game.player.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = .36
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 3
	query.exclude = [game.player.get_rid()]
	for i in rows.size():
		var row: Dictionary = rows[i]
		var blocked := false
		for j in row.points.size() - 1:
			var a := Doc.Layout.point(row.points[j])
			var b := Doc.Layout.point(row.points[j + 1])
			var right := a.direction_to(b).cross(Vector3.UP)
			var steps := ceili(a.distance_to(b) / .28)
			for k in steps + 1:
				for offset in [0.0, row.lane, -row.lane]:
					var p: Vector3 = a.lerp(b, float(k) / steps) + right * offset
					query.transform.origin = p + Vector3.UP * .941
					var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
							p + Vector3.UP * .43, p + Vector3.DOWN * 1.1, 1, query.exclude))
					samples += 1
					if not blocked and (floor_hit.is_empty() or absf(floor_hit.position.y - p.y) > .045
							or not space.intersect_shape(query, 1).is_empty()):
						blocked = true
						_check(false, "Pedestrian corridor %d at %s" % [i, p])
