extends RefCounted

## Exercise real traffic slots across near/far switches, camera cuts and
## the range boundary on the loaded island. GPU readbacks are deliberately
## outside the frame-time sample. This checks submissions, not occlusion.
const Motion := preload("res://scripts/mobility/city_motion.gd")
const Actor := Motion.Actor
const VIEW := Vector3(184, 3, -90)
var _errors: Array[String] = []
var _bodies := 0
var _close := 0
var _far := 0
var _changes := 0
var _boundary := 0
var _previous: Dictionary[Actor, Vector3] = {}
var _interpolated := 0


func _error(message: String) -> void:
	if _errors.size() < 5:
		_errors.append(message)
		push_error(message)


func _subject(motion: Motion) -> Actor:
	var target: Actor
	var best := INF
	for actor in motion.actors:
		if actor.active and actor.mode == "car" and actor.path.loop and not actor.finished:
			var d := actor.at.distance_squared_to(VIEW)
			if d < best:
				best = d
				target = actor
	return target


func verify(motion: Motion, camera: Camera3D, label: String) -> bool:
	var target := _subject(motion)
	if not target:
		_error("No circulating car near the monorail")
		return false
	var original := camera.global_transform
	var last := target.detailed
	var forward := target.forward.slide(Vector3.UP).normalized()
	var tree := motion.get_tree()
	var record := _before_tick.bind(motion)
	tree.physics_frame.connect(record)
	await tree.physics_frame
	await tree.process_frame
	# Include a few metres of camera elevation while keeping the range at
	# street level. The tracking vehicle moves normally throughout the run.
	const FRAMES := 180
	for i in FRAMES:
		var distance := target.half_length * (21.0 + 4.0 * sin(i * .15))
		if i >= 80 and i < 140:
			distance = 245.0 + (.12 if i % 2 else -.12)
		elif i >= 140:
			distance = 14.0 if i % 4 < 2 else 98.0
		var eye := target.at - forward * distance + Vector3.UP * 3.0
		camera.global_position = motion.to_global(eye)
		camera.look_at(motion.to_global(target.at + Vector3.UP * .7))
		await RenderingServer.frame_post_draw
		_check_fleet(motion)
		if not target.presented:
			_error("Tracked car missing at frame %d" % i)
		if target.detailed != last:
			_changes += 1
			last = target.detailed
		if i >= 80 and i < 140 and target.presented:
			_boundary += 1
		await motion.get_tree().process_frame
	tree.physics_frame.disconnect(record)
	camera.global_transform = original
	if not _close or not _far or _changes < 5 or _boundary != 60:
		_error("Travel did not exercise both LODs and the full boundary sweep")
	print("ISLAND_TRAFFIC ", JSON.stringify({"view": label, "frames": FRAMES,
			"body_samples": _bodies, "near": _close, "far": _far, "lod_transitions": _changes,
			"boundary_present": _boundary, "interpolated": _interpolated, "errors": _errors}))
	return _errors.is_empty()


## Independently capture the start of the actual simulation step. Slot
## indices cannot identify a car across admissions or detail switches.
func _before_tick(motion: Motion) -> void:
	_previous.clear()
	for actor in motion.actors:
		if actor.active and actor.presented and actor.mode in Actor.ROAD_VEHICLES:
			_previous[actor] = actor.at


func _expected_position(fleet: Motion.Fleet, actor: Actor) -> Vector3:
	var sample: Motion.Fleet.Sample = fleet._samples[actor]
	if sample.after.origin.distance_squared_to(actor.at) > .0001:
		_error("Stale physical position for %s" % actor.id)
	if not sample.continuous:
		return actor.at
	if not _previous.has(actor) or sample.before.origin.distance_squared_to(_previous[actor]) > .0001:
		_error("Wrong previous position for %s" % actor.id)
		return actor.at
	_interpolated += 1
	return _previous[actor].lerp(actor.at, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))


func _check_fleet(motion: Motion) -> void:
	var seen := {}
	for model: Motion.Fleet.Model in motion._fleet._models.values():
		if not model.body:
			continue
		if model.wheels.mesh.visible_instance_count != model.body.actors.size() * model.mounts.size():
			_error("Wheel and near body counts differ")
		for batch: Motion.Fleet.Batch in [model.body, model.distant]:
			var mesh := batch.mesh
			if mesh.visible_instance_count != batch.actors.size():
				_error("Visible instance count differs from the slot table")
				continue
			var box := mesh.custom_aabb.grow(.02)
			for j in batch.actors.size():
				var actor := batch.actors[j]
				var pose := mesh.get_instance_transform(j)
				if seen.has(actor) or not actor.active or not actor.presented or actor.detailed != (batch == model.body):
					_error("Duplicate or stale body for %s" % actor.id)
				var expected := _expected_position(motion._fleet, actor)
				if pose.origin.distance_squared_to(expected) > .0001 or not box.encloses(pose * mesh.mesh.get_aabb()):
					_error("Body outside its assigned pose or AABB for %s" % actor.id)
				seen[actor] = true
				_bodies += 1
				_close += int(actor.detailed)
				_far += int(not actor.detailed)
	for actor in motion.actors:
		if actor.active and actor.mode in Actor.ROAD_VEHICLES and motion._eye.distance_to(actor.at) < motion._radius:
			if not seen.has(actor):
				_error("Missing car inside the visible range for %s" % actor.id)
