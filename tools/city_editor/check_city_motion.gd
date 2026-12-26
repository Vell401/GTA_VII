extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const Preview := preload("res://tools/city_editor/preview_walkers.gd")
const Motion := preload("res://scripts/mobility/city_motion.gd")
const Actor := Motion.Actor
const Lamps := preload("res://scripts/mobility/traffic_signals.gd")
const Layout := Document.Layout

class PassingProbe extends Preview.Crowd:
	var detours := 0

	func _make_room(_person: Walker, at: Vector3, _right: Vector3, _player: Vector3,
			_space: PhysicsDirectSpaceState3D, _step: float) -> Vector3:
		detours += 1
		return at + Vector3.RIGHT


## Drive the real editor callbacks manually so the next submission can be
## interrupted by a camera change, a document edit or a second physics tick.
class EditorProbe extends Motion:
	var synchronous := 0

	func _physics_process(_dt: float) -> void:
		pass

	func _process(_dt: float) -> void:
		pass

	func _step(delta: float, msec: int) -> void:
		synchronous += 1
		super._step(delta, msec)

	func tick(delta: float) -> void:
		super._physics_process(delta)
		_editor_walkers._crowd._physics_process(delta)

	func submit() -> void:
		super._process(1.0 / 165.0)


var doc := Document.new()
var motion := Motion.new()
var camera := Camera3D.new()
var player := CharacterBody3D.new()
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)


func _run() -> void:
	root.add_child(camera)
	root.add_child(player)
	root.add_child(motion)
	camera.look_at_from_position(Vector3(38, 45, 70), Vector3(38, 0, 0))
	player.position = Vector3(20, 0, 42)
	_routes()
	_signals()
	_obstacles()
	_indexed_preview()
	_transit()
	_driveway()
	_automatic()
	_old_preview()
	_controlled_pose()
	_promenade()
	_dense_promenade()
	_long_walk_heading()
	_paints()
	_fleet_visibility()
	_diverging_slots()
	_empty()
	await _distance_walks()
	await _editor_preview()
	print("CITY_MOTION checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)


func _apply(routes: Array) -> void:
	_expect(doc.replace_layer("routes", routes), "Store valid authored routes")
	motion.refresh(doc, camera, player)


func _empty() -> void:
	doc.new_empty()
	motion.refresh(doc, camera, player)
	_expect(motion.actors.is_empty() and motion.get_child_count() == 0 and not motion.is_physics_processing(),
			"No residual actors, meshes, lights or simulation after clearing the plan")


func _simulate(seconds: float, msec := 0) -> void:
	for i in roundi(seconds * 30):
		motion._step(1.0 / 30.0, msec)
	motion._draw(1.0 / 30.0)


func _routes() -> void:
	for i in 3:
		doc.add_road("street_straight_32", Vector3(i * 32, 0, 0))
	_apply([{"mode": "walk", "points": [[0, 5.4], [94, 5.4]], "count": 3},
			{"mode": "car", "points": [[0, 1.8], [94, 1.8]], "count": 2},
			{"mode": "bus", "points": [[0, -1.8], [94, -1.8]]}])
	_expect(motion.actors.size() == 5, "Counts, no background and no actor for an impossible direction")
	_expect(motion.find_children("*", "CollisionObject3D", true, false).is_empty(), "Editor picking stays clear")
	if motion.actors.size() != 5:
		return
	var walker := motion.actors[0]
	var car := motion.actors[3]
	var a := walker.at
	var b := car.at
	var graph: Object = motion._plan.network._graphs.car
	camera.position.x += 8
	motion.refresh(doc, camera, player)
	_simulate(.7)
	_expect(walker.at.x > a.x + .4 and car.at.x > b.x + 2.0 and car.forward.x > .99,
			"Walking and driving follow the selected direction")
	_expect(motion.actors[0] == walker and motion._plan.network._graphs.car == graph, "Camera preserves actors and AStar")
	_expect(motion.headlight_candidates(camera.position, Vector3.ZERO, 200, 1).size() == 1, "Headlight limit")
	var wheels := motion._fleet._models[car.id].wheels.mesh
	camera.position = car.at + Vector3(0, 3, 5)
	motion._view()
	motion._draw(.1)
	_expect(wheels.visible_instance_count >= 4 and motion._crowd.near_count() > 0, "Near wheels and pedestrian rigs")
	var axle := car.wheel_roll()
	_simulate(.1)
	_expect(not car.wheel_roll().is_equal_approx(axle), "Wheels rotate with distance")
	camera.position.x = 8000
	motion._draw(.1)
	motion._physics_process(.02)
	_expect(motion._crowd.near_count() == 0, "Far camera releases pedestrian poses")
	for batch: MultiMeshInstance3D in motion._crowd.get_children():
		_expect(batch.multimesh.visible_instance_count == 0, "No offsite pedestrians in " + batch.name)
	# Traffic wheels use interpolated transforms, published at render time.
	motion._process(.01)
	_expect(wheels.visible_instance_count == 0, "Far camera releases wheels after presentation")
	camera.look_at_from_position(Vector3(38, 45, 70), Vector3(38, 0, 0))
	doc.remove("road", 1)
	motion.refresh(doc, camera, player)
	_expect(motion.actors.is_empty() and motion.get_child_count() == 0, "Discard broken paths")
	doc.undo()
	motion.refresh(doc, camera, player)
	_expect(motion.actors.size() == 5, "Undo reconnects lanes")
	_export()
	_empty()


func _export() -> void:
	var file := "res://.godot/check-motion-%d.tscn" % OS.get_process_id()
	var error := doc.export_scene(file)
	_expect(error == OK, "Export district with baked routes")
	if error:
		return
	var scene := ResourceLoader.load(file, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var district := scene.instantiate()
	root.add_child(district)
	var live := district.get_node_or_null("CityMotion") as Motion
	_expect(live and live.actors.size() == 5 and not live._player, "Scene plays without the editor or a visitor")
	if live and live.actors.size() == 5:
		var actor := live.actors[0]
		var start := actor.at
		live._physics_process(.05)
		_expect(actor.at.distance_to(start) > .02, "Instantiated scene advances")
	district.free()


func _signals() -> void:
	doc.add_road("street_cross", Vector3.ZERO)
	var pose := Transform3D.IDENTITY
	# Select the west socket by its actual position, independent of catalogue order.
	for i in 4:
		if Layout.point(Layout.ports_for(doc.layout.pieces[0])[i].at).x < -1:
			pose = Layout.snap("street_straight_32", 1, doc.layout.port_at(0, i))
	doc.layout.add_piece("street_straight_32", pose)
	_apply([{"mode": "car", "points": [[-45, 1.8], [15, 1.8]]}])
	_expect(Lamps.allows(0, 0) and not Lamps.allows(1, 0) and not Lamps.allows(0, 16000)
			and Lamps.allows(1, 16000), "Two local signal phases")
	var car := motion.actors[0]
	_simulate(6, 16000)
	var line: float = car.path.signals[0].distance
	_expect(car.speed < .01 and absf(line - car.along - car.half_length - .25) < .02, "Nose stops at red")
	_simulate(2.5, 0)
	_expect(car.along > line and car.speed > 2.0, "Accelerate through green")
	_apply([{"mode": "walk", "points": [[-23, 5.4], [-15, -5.4]]}])
	var person := motion.actors[0]
	_simulate(6, 0)
	_expect(person.speed < .01 and person.at.z >= 5.0 and person.along < person.path.signals[0].distance, "Wait on the near kerb")
	_simulate(5, 16000)
	_expect(not person.crossing.is_empty() and person.at.z < 4.0, "Green allows a walk across")
	_simulate(12, 0)
	_expect(person.direction < 0 and person.at.z < -5.0 and person.speed < .01, "Opposite kerb on return")
	_empty()


func _indexed_preview() -> void:
	var city := Document.new()
	var plan := Motion.Plan.new()
	city.add_road("street_parking_48", Vector3.ZERO)
	city.add_road("street_bus_bay", Vector3(48, 0, 0))
	city.replace_layer("routes", [{"mode": "car", "points": [[0, 1.8], [48, 1.8]]}])
	for i in 512:
		city.objects.append({"id": "palisade_bench", "pose": Transform3D.IDENTITY})
	city.objects.append({"id": "caprietta", "pose": Transform3D.IDENTITY})
	city.objects.append(city.layout.roadside_objects()[0])
	city.objects.append({"id": "juniper_stop_post", "pose": Transform3D(Basis.IDENTITY, Vector3(10, 0, 4))})
	var refresh := plan.update.bind(city)
	_expect(city.refresh_preview(refresh) and plan.parked.size() == 7 and plan.parked[0].index == 512
			and plan.parked[1].index == 513 and plan.parked[2].index == -1, "Preserve order and prefer the placed car")
	_expect(plan._road_key[-1] == PackedVector3Array([Vector3(10, 0, 4)]), "Keep built-in stops on their section")
	city.remove("object", 0)
	_expect(city.refresh_preview(refresh) and plan.parked[0].index == 511, "Shift parking after deletion")
	city.undo()
	_expect(city.refresh_preview(refresh) and plan.parked[0].index == 512, "Undo restores parking indices")
	city.objects[0].id = Document.Catalog.WATER_ID
	city.objects[512].pose.origin.x = 2
	_expect(city.harbor_poses().size() == 1 and plan.update(city) and plan.parked[0].pose.origin.x == 2,
			"Public queries must see direct edits after a preview")


func _obstacles() -> void:
	for i in 4:
		doc.add_road("street_straight_32", Vector3(i * 32, 0, 0))
	doc.objects.append({"id": "juniper", "pose": Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(100, 0, 1.8))})
	_apply([{"mode": "car", "points": [[0, 1.8], [128, 1.8]], "count": 2}])
	var tail := motion.actors[0]
	var lead := motion.actors[1]
	tail.cruise = 13
	lead.cruise = 2
	lead.speed = 2
	player.position = Vector3(86, 0, 1.8)
	var clear := true
	for i in 420:
		motion._step(1.0 / 30.0, 0)
		clear = clear and not tail.overlaps(lead, 0) and not lead.overlaps(motion._observer, 0)
	_expect(clear and tail.speed < .05 and lead.speed < .05 and lead.at.x < 85, "Faster follower brakes behind the player queue")
	player.position = Vector3(0, 0, 30)
	_simulate(10)
	_expect(lead.at.x > 90 and lead.at.x < 96 and not lead.overlaps(motion._parked[0], 0), "Queue restarts and respects the parked car")
	_empty()


func _transit() -> void:
	var original := camera.transform
	camera.position = Vector3(-650, 360, -2450)
	doc.add_road("street_bus_bay", Vector3.ZERO)
	_apply([{"mode": "bus", "points": [[0, 1.8], [56, 1.8]]}])
	var bus := motion.actors[0]
	var reserved := motion._fleet._models.get(bus.id) as Motion.Fleet.Model
	_expect(reserved and reserved.body.mesh.visible_instance_count == 0
			and reserved.distant.mesh.visible_instance_count == 0 and reserved.wheels.mesh.visible_instance_count == 0,
			"Prepare the scheduled bus during loading without showing it offsite")
	camera.transform = original
	motion._view()
	motion._draw(0.0)
	_expect(reserved and motion._fleet._models[bus.id] == reserved and bus.presented,
			"The first approach reuses the bus batches")
	var visited := false
	for i in 480:
		motion._step(1.0 / 30.0, 0)
		if bus.dwell > 1 and bus.at.z > 5.0 and bus.speed < .01:
			visited = true
	_expect(visited and bus.id == "baylink_shuttle" and bus.along > bus.path.stations[1] + 3, "Baylink serves the bay and departs")
	_empty()
	doc.add_road("avenue_monorail_entry", Vector3.ZERO)
	for id: String in ["avenue_monorail_straight_32", "avenue_monorail_exit"]:
		var port := doc.layout.port_at(doc.layout.pieces.size() - 1, 1)
		doc.layout.add_piece(id, Layout.snap(id, 0, port))
	camera.position = Vector3(-650, 360, -2450)
	_apply([{"mode": "rail", "points": [[12, 11.5, 13.2], [48, 11.5, 13.2], [84, 11.5, 13.2]]}])
	var train := motion.actors[0]
	var ready := motion._trains.get(train) as Motion.Train
	_expect(ready and not ready.visible and ready.model != null, "Prepare a hidden train before its first approach")
	camera.transform = original
	motion._view()
	motion._draw(0.0)
	var model := motion._trains[train]
	_expect(ready == model and model.visible, "The same train becomes visible in range")
	_expect(train.id == "ocean_line_train" and is_equal_approx(model.position.y, 11.427)
			and model.find_child("LeadShell", true, false) != null, "Ocean Line on Northspan guideway")
	var served := false
	var returned := false
	for i in 900:
		motion._step(1.0 / 30.0, 0)
		if train.dwell > 1.0 and absf(train.at.x - 48.0) < .1:
			served = true
		if train.direction == -1 and train.speed > .5:
			returned = true
	_expect(served and returned and train.metres > 43, "Stop at the authored station and reverse before buffers")
	_empty()


func _driveway() -> void:
	doc.add_road("street_driveway_32", Vector3.ZERO)
	doc.set_traffic(true)
	_apply([{"mode": "bus", "points": [[0, 1.8], [32, 1.8]]},
			{"mode": "walk", "points": [[0, 5.4], [32, 5.4]]}])
	var service: PackedVector3Array = motion.itineraries[0].points
	var clear := true
	for route in motion.itineraries:
		if route.mode == "car" and route.get("automatic", false) and not route.loop:
			for point in route.points:
				if service.has(point):
					clear = false
	_expect(clear, "No extra one-way traffic retiring on a scheduled service")
	_expect(not motion.actors[1].path.crossings.is_empty(), "Pedestrians reserve the driveway apron")
	_empty()


func _automatic() -> void:
	doc.new_starter()
	motion.refresh(doc, camera, player)
	var bus: Actor
	var car: Actor
	for actor in motion.actors:
		if actor.mode == "bus" and actor.path.loop:
			bus = actor
		elif actor.mode == "car" and actor.path.loop:
			car = actor
	_expect(bus and car and motion._crowd, "Marea has repeatable traffic and pedestrians")
	if bus and car:
		var clear := true
		for i in 1200:
			motion._step(.1, i * 100)
			clear = clear and not bus.overlaps(car, 0)
		_expect(clear and bus.metres > bus.path.length and car.metres > 100, "Marea circulates for two signal cycles and longer")
	doc.set_traffic(false)
	motion.refresh(doc, camera, player)
	_expect(motion.get_child_count() == 0, "Disabling automatic service clears the starter")
	_empty()


func _old_preview() -> void:
	camera.position = Vector3(38, 1.65, 72)
	var old := Preview.new()
	root.add_child(old)
	old.refresh([{"points": [[36, 0, 68], [40, 0, 68]], "count": 3}], player, camera)
	_expect(old._crowd.near_count() == 3 and old._crowd.is_physics_processing(), "Original walk preview still runs independently")
	old.free()


func _controlled_pose() -> void:
	var cast := PassingProbe.new()
	root.add_child(cast)
	cast.setup_controlled(1, player)
	for distance: float in [1.0, 60.0, 1.0]:
		cast.begin_walkers(.1)
		cast.draw_walker(0, Vector3.ZERO, Vector3.FORWARD, 2.0, 0.0, distance * distance)
		cast.finish_walkers(Vector3.RIGHT * distance, .1)
	_expect(cast.detours == 0 and cast.near_count() == 1 and cast._people[0].gait == 0.0,
			"No second passing offset at the close rig or after a camera change")
	cast.free()


func _promenade() -> void:
	var preview := Preview.new()
	root.add_child(preview)
	var rows := [{"points": [[28, 0, 68], [48, 0, 68]], "count": 1, "lane": .44}]
	preview.refresh(rows, player, camera, 31, 1.0)
	var actor := preview._crowd.walkers[0]
	var start := actor.at
	var top := preview._crowd._people[0].top
	preview.refresh(rows.duplicate(true), player, camera, 31, 1.0)
	_expect(actor == preview._crowd.walkers[0], "Preview keeps progress when options are unchanged")
	preview.refresh(rows, player, camera, 32, 1.0)
	_expect(preview._crowd.walkers[0].at != start, "Changing the preview seed redistributes walkers")
	preview.refresh(rows, player, camera, 32, 0.0)
	actor = preview._crowd.walkers[0]
	_expect(actor.at.z == 68.0 and actor.cruise == 1.36, "Variation alone refreshes the old walk")
	preview.refresh(rows, player, camera, 31, 1.0)
	actor = preview._crowd.walkers[0]
	var person := preview._crowd._people[0]
	_expect(actor.at == start and person.top == top, "The same preview seed restores both position and outfit")
	var near := actor.at.z
	var far := actor.at.z
	var initial := actor.direction
	var turning := false
	var reversed := false
	var planted := true
	for i in 1800:
		var before := actor.at
		var phase := person.stride_phase
		var stopped := actor.finished
		preview._crowd._physics_process(1.0 / 60.0)
		near = minf(near, actor.at.z)
		far = maxf(far, actor.at.z)
		if stopped and actor.finished:
			turning = turning or absf(person.heading.x) < .7
			planted = planted and actor.at == before and person.stride_phase == phase and person.gait == 0.0
		reversed = reversed or actor.direction != initial
	_expect(near >= 67.56 and far <= 68.44 and far - near > .035, "Legacy walks drift inside the authored width")
	_expect(turning and planted and reversed, "Turn in place without advancing the stride")
	# Force a mid-walk pause while a lateral detour is already in progress.
	actor.place(10.0)
	actor.finished = false
	actor.dwell = 0.0
	person.pause = 1.0
	person.phase = 0.0
	person.detour = .2
	preview._crowd.offsets[0] = Vector3.BACK * .2
	preview._crowd._time = 10.1
	preview._crowd._draw_people(1.0 / 30.0)
	var waiting := person.at
	var stride := person.stride_phase
	for i in 60:
		preview._crowd._physics_process(1.0 / 60.0)
	_expect(person.at == waiting and person.stride_phase == stride and person.gait == 0.0
			and preview._crowd.offsets[0] == Vector3.BACK * .2, "A waiting walker keeps both feet and the passing offset still")
	preview.free()


func _paints() -> void:
	var fleet := Motion.Fleet.new()
	for id: String in ["mistral", "sunline_taxi", Actor.BUS]:
		var paints := {}
		for i in 16:
			var actor := Actor.new()
			actor.vehicle_size(id)
			actor.variant_key = i
			fleet.reserve(actor)
			paints[fleet._paint[actor]] = true
			if i == 0:
				var copy := Actor.new()
				copy.vehicle_size(id)
				copy.variant_key = actor.variant_key
				fleet.reserve(copy)
				_expect(fleet._paint[actor] == fleet._paint[copy], "Same traffic enamel after a restart")
		if id == "mistral":
			_expect(paints.size() > 2, "Independent civilian finishes on a shared model")
		else:
			var original: Color = fleet.Catalog.model(id).paint
			_expect(paints.size() == 1 and paints.has(original.srgb_to_linear()), "Preserve the " + id + " livery")
	fleet.free()


func _fleet_visibility() -> void:
	var city := Motion.new()
	root.add_child(city)
	city._fleet = Motion.Fleet.new()
	city.add_child(city._fleet)
	city._camera = camera
	camera.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.8, 0))
	var road := Motion.Course.new({"mode": "car", "loop": false, "signals": [], "stops": PackedFloat32Array(),
			"points": PackedVector3Array([Vector3.LEFT * 100, Vector3.RIGHT * 100])})
	var a := Actor.new()
	var b := Actor.new()
	for actor: Actor in [a, b]:
		actor.vehicle_size("mistral")
		actor.path = road
		actor.mode = "car"
		actor.forward = Vector3.RIGHT
		actor.at = Vector3.FORWARD * 20
		city.actors.append(actor)
		city._fleet.reserve(actor)
	b.active = true
	city._view()
	city._draw(0.0)
	var model := city._fleet._models[b.id]
	a.at.x = -7.0
	var stable := true
	for tick in 16:
		a.active = tick % 2 == 0
		city._draw(1.0 / 60)
		stable = stable and model.body.actors[0] == b and model.body.mesh.visible_instance_count == 1 + int(a.active)
		stable = stable and model.wheels.mesh.visible_instance_count == model.body.mesh.visible_instance_count * 4
	_expect(stable, "A newly visible car cannot push a neighbour into another motion-vector slot")
	b.braking = true
	city._draw(1.0 / 60)
	b.braking = false
	for ratio: float in [21, 22.1, 21, 19.9]:
		b.at.z = -b.half_length * ratio
		city._draw(1.0 / 60)
		_expect(model.body.mesh.visible_instance_count + model.distant.mesh.visible_instance_count == 1
				and model.wheels.mesh.visible_instance_count == 4 * int(b.detailed)
				and b.brake_light_left > 0.0 and not b.braking, "Exactly one body and continuous brake light through LOD")
	b.at.z = -245
	b.forward = Vector3(1, .05, -.6).normalized()
	stable = true
	for tick in 30:
		camera.position.z = .12 if tick % 2 else -.12
		city._view()
		city._draw(1.0 / 60)
		var pose := Transform3D(Basis.looking_at(b.forward), b.at)
		stable = stable and model.distant.mesh.visible_instance_count == 1
		stable = stable and model.distant._bounds.grow(.001).encloses(pose * model.distant.mesh.mesh.get_aabb())
	_expect(stable and b.brake_light_left == 0.0, "Keep the whole vehicle visible across distance jitter and release its lights")
	camera.position.z = 50
	city._view()
	city._draw(1.0 / 60)
	_expect(not b.presented and model.distant.mesh.visible_instance_count == 0, "Retire a distant vehicle beyond the exit range")
	camera.position.z = b.at.z + city._radius + b.half_length + 1.0
	city._view()
	city._draw(1.0 / 60)
	_expect(not b.presented, "Do not give a hidden car the exit margin")
	camera.position.z -= 1.5
	city._view()
	city._draw(1.0 / 60)
	_expect(b.presented and model.distant.mesh.visible_instance_count == 1, "Restore the car when its nose enters")
	camera.position.z += 1.5
	city._view()
	city._draw(1.0 / 60)
	_expect(b.presented, "Keep the exit margin after crossing the visibility boundary")
	camera.position.z = 50
	city._view()
	city._draw(1.0 / 60)
	city.set_physics_process(true)
	var before := b.at
	camera.position.z = b.at.z + 24
	city._process(.005)
	_expect(model.body.mesh.visible_instance_count == 1 and model.distant.mesh.visible_instance_count == 0
			and b.at == before, "Camera cut restores detail before the next physics step without moving traffic")
	var frame := camera.get_viewport().get_visible_rect().size
	var edge := camera.project_position(Vector2(frame.x, frame.y * .5), 24)
	# At wide aspect ratios the rear of the centreline may still be visible.
	# Use the tangent to the frustum so all three axis samples lie outside.
	b.forward = (edge - camera.global_position).normalized()
	b.at = edge + Vector3.RIGHT * .3 - Vector3.UP * b.height * .5
	_expect(not camera.is_position_in_frustum(edge + Vector3.RIGHT * .3) and city._in_view(b),
			"A visible flank keeps a completed trip in the scene until the whole vehicle leaves the frame")
	city.free()


func _diverging_slots() -> void:
	var holder := Node3D.new()
	var shape := BoxMesh.new()
	var batch := Motion.Fleet.Batch.new(holder, "Pair", shape, 2)
	# The second fill fits in the envelope of the first. Moving the first
	# slot still fits there. The second slot then forces a new envelope.
	for offset: float in [6.0, 4.0]:
		batch.put(Transform3D(Basis.IDENTITY, Vector3.LEFT * offset), Color.WHITE)
		batch.put(Transform3D(Basis.IDENTITY, Vector3.RIGHT * offset), Color.WHITE)
		batch.finish()
	var left := Transform3D(Basis.IDENTITY, Vector3.LEFT * 6.5)
	var right := Transform3D(Basis.IDENTITY, Vector3.RIGHT * 9.0)
	batch.move(0, left)
	batch.move(1, right)
	var box := batch.mesh.custom_aabb
	_expect(box.encloses(left * shape.get_aabb()) and box.encloses(right * shape.get_aabb()),
			"Extending the batch for one interpolated car must retain its neighbour")
	holder.free()


func _long_walk_heading() -> void:
	# Include a ramp far from the origin, a sharp bend and a reversal.
	var line := PackedVector3Array([Vector3(3118, .15, -2321), Vector3(3197, 1.65, -2340),
			Vector3(3197, 1.65, -2398), Vector3(3197, 1.65, -2340)])
	var route := {"mode": "walk", "loop": false, "points": line,
			"signals": [], "stops": PackedFloat32Array()}
	var path := Motion.Course.new(route)
	var reference := Motion.Course.new(route)
	reference._long_walk = false
	var matched := path._long_walk
	for i in 401:
		var s := path.length * i / 400.0
		matched = matched and path.heading(s, 1.08) == reference.heading(s, 1.08)
	for s in path._metres:
		for offset: float in [-1.83, -1.08, 0, 1.08, 1.83]:
			matched = matched and path.heading(s + offset, 1.08) == reference.heading(s + offset, 1.08)
	_expect(matched, "Heading agrees with separate samples on long walks, bends, endpoints and U-turns")
	route.points = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK])
	_expect(not Motion.Course.new(route)._long_walk, "Short path segments keep the bend sampler")


func _dense_promenade() -> void:
	# Four groups with a partial last group. A cut across the map must
	# reveal the same actors even after several missed predictions.
	const DT := 1.0 / 60.0
	var rows := []
	for line in 21:
		var x := 610.0 * (line % 3)
		var z := 8.0 * (line / 3)
		rows.append({"points": [[x, 0, z], [x + 80, 0, z], [x + 80, 0, z + 4]], "count": 10})
	var serial := Preview.new()
	var grouped := Preview.new()
	var saved := camera.position
	camera.position = Vector3(12, 1.8, 0)
	for preview: Preview in [serial, grouped]:
		root.add_child(preview)
		preview.refresh(rows, player, camera)
		preview._crowd.set_physics_process(false)
		var walker := preview._crowd.walkers[0]
		walker.finished = true
		walker.dwell = .01
		walker.place(walker.last)
	var a := serial._crowd
	var b := grouped._crowd
	a._workers = 0
	a.route_bounds.clear()
	var motion_ok := true
	var groups_ok := true
	var starts := a.walkers[-1].metres
	for tick in 18:
		var cut := 610 * (tick / 6)
		camera.position = Vector3(cut + 10 + tick, 1.8, 9)
		for crowd: Preview.Promenade in [a, b]:
			if tick % 4 == 2:
				crowd.prepared_frame = crowd._frame + 2
				for actor: Actor in crowd.walkers:
					var dt := DT * 2.0 * crowd.pace_at(actor, crowd._time + DT + DT)
					if dt > 0.0:
						actor.advance(dt, 0, [])
			crowd._physics_process(DT)
			crowd._physics_process(DT)
		for i in a.walkers.size():
			var left := a.walkers[i]
			var right := b.walkers[i]
			motion_ok = motion_ok and left.at == right.at and left.direction == right.direction \
					and left.forward == right.forward and left.metres == right.metres and left.speed == right.speed
		for i in a._batches._all.size():
			var before := a._batches._all[i]
			var after := b._batches._all[i]
			groups_ok = groups_ok and before.used == after.used and before.anchors == after.anchors
	_expect(motion_ok and b.walkers[-1].metres > starts, "Advance every distant walker exactly once")
	_expect(groups_ok and b._candidates.size() == 70, "Reuse route bounds without dropping a visible walker")
	camera.position = saved
	serial.free()
	grouped.free()


func _distance_walks() -> void:
	const PERIOD := Preview.DistanceSteps.Walks.INTERVAL
	# Both endpoints of the second walk lie well outside the camera.
	var rows := [{"points": [[0, 0, 6], [90, 0, 6]], "count": 1},
			{"points": [[-900, 0, 190], [900, 0, 190]], "count": 1}]
	for i in 17:
		var x := 900 + i * 640
		rows.append({"points": [[x, 0, 0], [x, 0, 260]], "count": 30})
	rows[2].points = [[900, 0, 0], [900, 0, 200], [960, 0, 200]]
	rows[3].points = [[1540, 0, 0], [1540, 2, 4], [1543, 2, 4], [1543, 5, 16]]
	var saved := camera.position
	camera.position = Vector3.UP * 1.8
	var preview := Preview.new()
	root.add_child(preview)
	preview.refresh(rows, player, camera, 517, 0.0)
	var crowd := preview._crowd
	var schedule := crowd.distance_steps
	_expect(schedule != null, "Enable distance scheduling for a real 512-person preview")
	if not schedule:
		preview.free()
		camera.position = saved
		return
	var turn := crowd.walkers[0]
	turn.direction = 1
	turn.place(turn.last)
	turn.finished = true
	turn.dwell = .01
	crowd.walkers[1].place(900.0)
	var far := crowd.walkers[2]
	far.direction = 1
	far.place(130.0)
	far.speed = far.cruise
	var corner := crowd.walkers[PERIOD]
	corner.direction = 1
	corner.place(199.91)
	corner.speed = corner.cruise
	var reference := Motion.MotionStep._clone(corner)
	for i in PERIOD:
		reference.advance(1.0 / 30.0, 0, [])
	var visits := PackedInt32Array()
	var elapsed := PackedFloat64Array()
	visits.resize(crowd.walkers.size())
	elapsed.resize(crowd.walkers.size())
	var time := 0.0
	for tick in PERIOD + 2:
		if tick == PERIOD:
			_expect(visits[0] == PERIOD and visits[1] == PERIOD and visits.count(1) == visits.size() - 2,
					"Update both visible walks each time and each distant walker once per period")
			_expect(turn.direction == -1 and turn.along < turn.last, "A nearby walker completes the turn")
			_expect(corner.at == reference.at and corner.metres == reference.metres,
					"Keep stride distance through a hidden right-angle bend")
			paused = true
			await physics_frame
			await physics_frame
			paused = false
			_expect(is_equal_approx(crowd._time, time) and schedule._clock == time, "Pausing accrues no walker time")
			var displaced := crowd.walkers[-1]
			displaced.physical = true
			var local := schedule.roster(crowd, camera.position, far.at, 218.0, 0.0)
			_expect(local.has(far) and local.has(displaced) and not local.has(turn),
					"Follow the observer and recovering walkers independently of the camera")
			displaced.physical = false
			camera.position = far.at + Vector3.UP * 1.8
		# A slow final frame forces every pending interval to be consumed.
		var step := .1 if tick == PERIOD + 1 else 1.0 / 30.0
		crowd._physics_process(step * .5)
		crowd._physics_process(step * .5)
		time += step
		for actor in crowd._step.actors:
			visits[actor.number] += 1
			elapsed[actor.number] += crowd._step.intervals[actor.number]
		if tick == PERIOD:
			_expect(crowd._nearby.has(crowd._people[2]) and absf(far.along - 130.0 - far.cruise * time) < 1e-6,
					"Camera cut shows the caught-up position immediately")
	var correct := true
	for seconds in elapsed:
		correct = correct and absf(seconds - time) < 1e-8
	_expect(correct, "No lost or repeated time on a full update")
	preview.refresh(rows, player, camera, 518, 1.0)
	_expect(not is_instance_valid(crowd) and preview._crowd.distance_steps != schedule
			and preview._crowd.distance_steps._clock == 0.0, "A replacement crowd starts with no pending time")
	_check_walk_window(preview._crowd)
	_check_catchup(preview._crowd)
	preview.free()
	camera.position = saved


func _check_walk_window(crowd: Preview.Promenade) -> void:
	var schedule := Preview.DistanceSteps.Walks.new()
	var actor := crowd.walkers[2]
	var area := crowd.route_bounds[2]
	var eye := Vector3(area.end.x + 299., 2., area.get_center().y)
	var away := Vector3(-800, 0, 0)
	schedule.roster(crowd, eye, away, 218., 0.)
	_expect(not schedule._slots[0].has(actor), "A hidden route does not need every walking step")
	# Consume both allowances, then expand the radius by two more metres.
	schedule.roster(crowd, eye - Vector3.RIGHT * 40., away, 258., 0.)
	_expect(schedule._eye == Vector2(eye.x, eye.z) and not schedule._slots[0].has(actor),
			"Keep the current ring just outside the simultaneous pan and zoom limit")
	schedule.roster(crowd, eye - Vector3.RIGHT * 40., away, 260., 0.)
	_expect(schedule._slots[0].has(actor), "Reveal the route when panning and gaining altitude together")
	var observer := Vector3(area.end.x + 78., 0., area.get_center().y)
	var local := schedule.roster(crowd, away, observer, 218., 0.)
	_expect(local.has(actor), "Keep a contact candidate over the entire observer movement allowance")


func _check_catchup(crowd: Preview.Promenade) -> void:
	const DT := 1. / 30.
	crowd._controlled = true
	var turn := crowd.walkers[2]
	turn.direction = 1
	turn.place(turn.last)
	turn.finished = true
	turn.speed = 0.0
	turn.dwell = .038
	var pause := crowd.walkers[3]
	pause.speed = pause._pace()
	crowd._people[3].pause = 1.0
	crowd._people[3].phase = 2.3
	var stairs := crowd.walkers[32]
	stairs.direction = 1
	stairs.place(3.92)
	stairs.speed = stairs._pace()
	crowd._people[32].pause = 25.
	var expected := [Motion.MotionStep._clone(turn), Motion.MotionStep._clone(pause), Motion.MotionStep._clone(stairs)]
	for tick in Preview.DistanceSteps.Walks.INTERVAL * 3 + 1:
		var dt: float = [DT, .021, .039, .017, .032][tick % 5]
		crowd._time += dt
		crowd._advance_group(Vector3.ZERO, 218.0, dt)
		for actor: Actor in expected:
			var pace := crowd.pace_for(actor)
			if pace > 0.0:
				actor.advance(dt * pace, 0, [])
	# The camera and player cut to this walk on the contact-only tick.
	var roster := crowd.distance_steps.roster(crowd, turn.at, turn.at, 218.0, 0.0)
	_expect(roster.has(turn) and turn.direction == -1 and turn.at.distance_to(expected[0].at) < .001,
			"A newly local walker has already turned and accelerated")
	_expect(roster.has(pause) and pause.at.distance_to(expected[1].at) < .01,
			"Entering a pause between visits preserves sub-centimetre position")
	roster = crowd.distance_steps.roster(crowd, stairs.at, stairs.at, 218., 0.)
	_expect(roster.has(stairs) and stairs.at.distance_to(expected[2].at) < .01
			and absf(stairs.metres - expected[2].metres) < .01, "Keep distance and stride over a stair landing")


func _editor_preview() -> void:
	const DT := 1.0 / 60.0
	var preview := Preview.new()
	root.add_child(preview)
	var rows := [{"points": [[-90, 0, 0], [90, 0, 0]], "count": 12}]
	preview.refresh(rows, player, camera)
	preview._crowd.set_physics_process(false)
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	capsule.disabled = true
	player.add_child(capsule)
	var city := EditorProbe.new()
	root.add_child(city)
	city.enable_editor_preview(preview)
	var ring := PackedVector3Array([Vector3(-100, 0, -80), Vector3(100, 0, -80),
			Vector3(100, 0, 80), Vector3(-100, 0, 80), Vector3(-100, 0, -80)])
	city.refresh(Document.new(), camera, player, [{"mode": "car", "loop": true, "points": ring,
			"signals": [], "stops": PackedFloat32Array(), "count": Motion.PREVIEW_MIN_ACTORS}])
	if not city._editor_walkers:
		_expect(not city._can_prepare(), "Low-core hosts keep the synchronous path")
		city.free()
		capsule.free()
		preview.free()
		return
	var witness := city.actors[0]
	city.tick(DT)
	city.submit()
	var job := city._prediction
	_expect(job != null and job._task >= 0, "A large orbit view prepares its next tick")
	if job and job._task >= 0:
		while not WorkerThreadPool.is_task_completed(job._task):
			await process_frame
		var expected := job._routes[0].at
		var distance := job._walkers[0].metres
		camera.position += Vector3(36, 20, -35)
		city.tick(DT)
		_expect(witness == city.actors[0] and witness.at == expected and city._eye == camera.position
				and preview._crowd.walkers[0].metres == distance, "Publish one step and draw from the latest camera")
		city.submit()
		capsule.disabled = false
		var previous := city.synchronous
		city.tick(DT)
		_expect(city.synchronous == previous + 1 and city._observer.mode == "player",
				"Walking immediately restores live contacts")
		capsule.disabled = true
		city.submit()
		city.process_mode = Node.PROCESS_MODE_DISABLED
		_expect(job._task == -1, "Opening a play session drains outstanding editor work")
		city.process_mode = Node.PROCESS_MODE_INHERIT
		city.tick(DT)
		city.submit()
		preview.refresh(rows, player, camera, 81)
		preview._crowd.set_physics_process(false)
		previous = city.synchronous
		city.tick(DT)
		_expect(city.synchronous == previous + 1, "A replacement promenade cannot receive the old cast's poses")
		city.submit()
		city._clear()
		_expect(job._task == -1 and city.actors.is_empty(), "Deleting routes joins the worker before clearing actors")
	city.free()
	capsule.free()
	preview.free()
