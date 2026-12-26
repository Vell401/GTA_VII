extends SceneTree

## The close and distant café cast is decorative. All of these tests use
## real furniture poses, never a second collision shape for a diner.
const Terraces := preload("res://locations/luma_bay/terraces.gd")
const Guests := Terraces.Guests
const Document := Terraces.Document
const Ground := Terraces.Ground
const GLASSES := [Vector4(-.314, .854, -.114, .055), Vector4(.297, .94, -.168, .052),
		Vector4(-.111, 1.06, -.195, .044), Vector4(.076, .94, -.230, .10)]
var errors: Array[String] = []
var samples := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.make_current()
	var ground := Ground.new()
	stage.add_child(ground)
	ground._field = Ground.Terrain.new()
	ground._field.island = PackedVector2Array([Vector2(120, -100), Vector2(300, -100), Vector2(300, 30)])
	var doc := Document.new()
	doc.presentation = {"districts": [{"name": "Сентро"}], "traffic": true}
	var at := Vector3(250.7, .137, -18.32)
	var item := doc.add_object("azahar_trattoria", at, 180.)
	var other := doc.add_object("centro_cafe_terrace", Vector3(253.3, .137, -38.32), 176.)
	_check(doc.bind_stage(stage, ground) == OK, "Bind both café designs")
	Terraces.refresh(ground, doc)
	camera.position = at + Vector3(0, 1.65, 3.)
	camera.look_at(at + Vector3.UP)
	await _settle()
	var layer := ground.get_node_or_null("CentroTerraces")
	var cast := ground.get_node_or_null("CentroTerraces/CafeGuests") as Guests
	if cast and cast.tables.size() == 2:
		var n := cast.near_count()
		_check(n >= 3 and n <= 6, "One to three visitors per occupied table")
		_check(cast.find_children("*", "CollisionObject3D", true, false).is_empty(), "Keep the serving aisle open")
		var first := doc.node_for("object", item)
		var pose := first.transform
		first.position += Vector3.RIGHT * .45
		await _settle()
		_check(cast.near_count() < n, "No floating party during a drag")
		first.transform = pose
		await _settle()
		_check(cast.near_count() == n, "Releasing a cancelled drag restores the party")
		var before := _roster(cast)
		doc.set_traffic(false)
		Terraces.refresh(ground, doc)
		_check(not cast.visible, "Hide diners with traffic")
		doc.presentation.walkers = [{"points": [[245, .137, -20], [245, .137, -10]], "count": 1, "lane": .25}]
		Terraces.refresh(ground, doc)
		_check(cast.visible, "Authored island walks keep the cafés open with automatic traffic off")
		doc.add_object("palisade_bench", at + Vector3.LEFT * 10.)
		Terraces.refresh(ground, doc)
		_check(cast.visible and cast == layer._visitors, "Unrelated edits keep the batch")
		_cycle(cast)
		doc.set_object_scale(other, .65)
		Terraces.refresh(ground, doc)
		_check(layer._visitors.tables.size() == 1, "Do not seat adults on scaled-down furniture")
		doc.undo()
		Terraces.refresh(ground, doc)
		_check(_roster(layer._visitors) == before, "Undo preserves outfits and social groups")
		doc.remove("object", other)
		doc.remove("object", item)
		Terraces.refresh(ground, doc)
		_check(not layer.has_node("CafeGuests"), "No guests once the last table is gone")
	else:
		_check(false, "Café cast missing")
	stage.free()
	print("CAFE_GUESTS ", JSON.stringify({"poses": samples, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _settle() -> void:
	for tick in 14:
		await physics_frame


func _roster(cast: Guests) -> Array:
	var ids := []
	for guest in cast._people:
		ids.append([guest.at, guest.look, guest.top, guest.haircut, guest.activity])
	return ids


## Stepped samples of a complete sip and conversation cycle. Test both
## extremes of the body scale on each of the three chair angles.
func _cycle(cast: Guests) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 177
	for activity: int in [1, 2, 3, 5]:
		for chair: Vector3 in Guests.CHAIRS:
			var person := cast._guest(rng, Guests.Cast.Look.BRETON, Transform3D.IDENTITY, chair, activity)
			person.close_up = true
			person.express(1., 0.)
			_check(person.prop < 0 or person.jaw == 0., "Sip and phone gestures leave the mouth at rest")
			for build: float in [.965, 1.032]:
				person.scale = build
				person.seat_height = .459 / build
				person.table_height = .765 / build
				var placement := person.transform_at(person.at, person.heading)
				for step in 4:
					person.phase = step * PI * .5
					for tick in range(0, 480, 4):
						cast._pose_clock = tick / 60.
						cast._batches.begin()
						cast._pose_walker(person, placement, person.phase, 0., null, false)
						samples += 1
						if not _clear(cast._batches, placement, person):
							_check(false, "Chair %s activity %d at step %d frame %d" % [chair, activity, step, tick])
							return


func _clear(rig: Guests.Cast, pose: Transform3D, guest: Guests.Walker) -> bool:
	var pelvis := pose * rig.posed_point(0, Guests.HIP_REST)
	if absf(pelvis.y - .459 - .078 * guest.scale) > .002:
		return false
	for i in 2:
		var foot := 9 + i * 3
		var arm := 4 + i * 2
		var side := float(i * 2 - 1)
		var toe := pose * rig.posed_point(foot, Vector3(.09 * side, .010, -.179))
		if absf(toe.y) > .012 or Vector2(toe.x, toe.z).length() < .269:
			return false
		var wrist := pose * rig.posed_point(arm, Vector3(.286 * side, .880, -.025))
		var finger := pose * rig.posed_point(arm, Vector3(.30 * side, .766, -.031))
		for point: Vector3 in [wrist, wrist.lerp(finger, .5), finger]:
			if not _clear_top(point, .047):
				return false
	return guest.prop < 0 or _clear_top(pose * rig.posed_point(13, Vector3.ZERO), .066)


func _clear_top(point: Vector3, padding: float) -> bool:
	var p := Vector2(point.x, point.z)
	if point.y < .705 - padding:
		return true
	if point.y < .765 + padding and p.length() < .445 + padding:
		return false
	for glass: Vector4 in GLASSES:
		if point.y < glass.y + padding and p.distance_to(Vector2(glass.x, glass.z)) < glass.w + .038:
			return false
	return true
