extends SceneTree

const District := preload("res://scripts/game/session/district.gd")
const Details := preload("res://scripts/game/cars/parked_details.gd")
const Lamps := preload("res://scripts/game/interactions/vehicles/lamps.gd")
const Fleet := preload("res://scripts/game/session/fleet.gd")
const Parked := preload("res://tools/city_editor/parked_vehicle.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fleet := Fleet.new()
	var catalog := Catalog.new()
	var pose := Transform3D(Basis(Vector3.UP, .48), Vector3(30, 2, 14))
	for spec: Dictionary in Parked.VehicleCatalog.Library.MODELS:
		var model := Parked.VehicleCatalog.model(spec.id)
		var editor := catalog.instantiate_object(spec.id)
		editor.transform = pose
		root.add_child(editor)
		var live := fleet.create(spec.id, pose) as Fleet.Car
		var shapes := live.find_children("*", "CollisionShape3D", true, false)
		Parked.attach_distance(live, spec.id)
		root.add_child(live)
		_check(live._wheels.is_empty() and not live._sweep and live._rig.wheels.size() == 4,
				spec.id + " has all four visible wheels before the suspension is needed")
		_check(shapes.size() > 0 and live.find_children("*", "CollisionShape3D", true, false) == shapes
				and live._rig._hull.shape is ConvexPolygonShape3D, spec.id + " keeps the driving rig")
		_parked(fleet, live, model)
		_verify(editor, model)
		_verify(live, model)
		_check(live.get_node("Distant").mesh == editor.find_child("Distant", true, false).mesh,
				spec.id + " shares the authored distance mesh between modes")
		if spec.id in ["juniper", "mesa_suntrail"]:
			_switches(live, fleet)
		_check(live.wheels.size() == 4 and live._sweep.shape == live._rig._hull.shape
				and live.get_rid() in live._sweep.exclude, spec.id + " provides the full wheel and hull queries on demand")
		live.free()
		editor.free()
	await _staging(fleet)
	_streaming(fleet)
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("PARKED_LOD_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _verify(car: Node3D, model: Dictionary) -> void:
	var far := car.find_child("Distant", true, false) as MeshInstance3D
	_check(far and far.mesh == model.distant and far.global_transform.is_equal_approx(car.global_transform)
			and far.visible and far.visibility_parent.is_empty(), model.id + " matches the road origin")
	if not far:
		return
	_check(far.visibility_range_begin - far.visibility_range_begin_margin > 50.0
			and far.visibility_range_end == 0.0,
			model.id + " clear of the driving camera and visible across the island")
	var wheels := 0
	var bodies := 0
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if part == far:
			continue
		_check(part.get_node_or_null(part.visibility_parent) == far, model.id + " switches " + String(part.name))
		if part.mesh == model.wheel:
			wheels += 1
		if part.mesh == model.body:
			bodies += 1
	_check(wheels == 4 and bodies == 1, model.id + " one near car")


func _switches(car: Fleet.Car, fleet: Fleet) -> void:
	var id := String(car.get_meta(&"model_id"))
	var twin := fleet.create(id, car.transform.translated(Vector3.RIGHT * 18.0)) as Fleet.Car
	Parked.attach_distance(twin, id)
	root.add_child(twin)
	var far := car.get_node(^"Distant") as MeshInstance3D
	var other := twin.get_node(^"Distant") as MeshInstance3D
	var shared := far.get_active_material(0) as ShaderMaterial
	var rig := car._rig
	var parked_hull := twin._rig._hull
	var disabled := parked_hull.disabled
	_check(parked_hull != rig._hull and parked_hull.shape == rig._hull.shape and car.get_rid() != twin.get_rid(),
			id + " shares only the convex geometry")
	twin.reset_at(twin.global_transform)
	var state := Lamps.Switches.new(car)
	state.mode = Lamps.ON
	state.hazards = true
	state.tick(0.0, true)
	var lit := far.get_active_material(0) as ShaderMaterial
	_check(lit != shared and lit.shader == shared.shader and lit.get_shader_parameter("manual_lamps") == Lamps.ON
			and other.get_active_material(0) == shared and not other.get_surface_override_material(0),
			id + " switches a single distance model and retains its paint and glass shader")
	var lens: Variant = lit.get_shader_parameter("flash_lenses")
	_check(lens is Vector4 and lens != Vector4.ZERO and (id != "juniper" or (lens.z == 7 and lens.w == 8)),
			id + " flashes the lenses present on the proxy")
	state.tick(.4)
	_check(far.get_active_material(0) == lit and lit.get_shader_parameter("flash_lenses") == Vector4.ZERO
			and lit.get_shader_parameter("manual_lamps") == Lamps.ON, id + " retains the beam between pulses")
	_check(car._wheels.is_empty() and twin._wheels.is_empty(), id + " lights and parking resets leave tyres idle")
	if car.has_door():
		car.prepare_audio()
		_check(car.freeze and car._wheels.size() == 4 and not twin._sweep,
				id + " prepares only the selected vehicle for audio")
	car.set_driver(true)
	_check(car._wheels.size() == 4 and not car.freeze and twin._wheels.is_empty()
			and parked_hull.disabled == disabled, id + " seating a driver leaves the twin parked")
	car.set_first_person(true)
	state.tick(.4)
	_check(rig._body.get_active_material(rig._trim) == rig._moving and far.get_active_material(0) == lit
			and lit.get_shader_parameter("flash_lenses") == lens, id + " keeps both levels in sync while driving")
	car.set_driver(false)
	state.tick(0.0)
	state.mode = Lamps.AUTO
	state.hazards = false
	_check(not state.tick(0.0, true) and far.get_active_material(0) == shared and not far.get_surface_override_material(0)
			and not rig._body.get_surface_override_material(rig._trim) and other.get_active_material(0) == shared,
			id + " restores both shared materials on auto")
	for i in rig._body.mesh.get_surface_count():
		_check(rig._body.get_active_material(i) == twin._rig._body.get_active_material(i),
				id + " leaves near paint, trim and cockpit glass unchanged")
	twin.receive_traffic_impulse(Vector3.RIGHT * twin.mass * .1, twin.global_position)
	_check(twin.freeze and twin._wheels.is_empty() and not twin._sweep, id + " a tap needs no suspension")
	twin.receive_traffic_impulse(Vector3.RIGHT * twin.mass, twin.global_position)
	if twin.has_door():
		_check(twin.freeze and twin._wheels.is_empty(), "Keep the walkable coach fixed after impact")
	else:
		_check(not twin.freeze and twin._wheels.size() == 4 and car._sweep != twin._sweep
				and twin.get_rid() in twin._sweep.exclude and car.get_rid() not in twin._sweep.exclude,
				id + " a displaced car wakes with its own suspension and query")
	twin.free()


func _parked(fleet: Fleet, live: Fleet.Car, model: Dictionary) -> void:
	var car := fleet.create(model.id, live.transform, true) as Fleet.Car
	Parked.attach_distance(car, model.id)
	root.add_child(car)
	var hull := car._rig._hull
	var body := car.get_rid()
	var proxy := car.get_node(^"Distant") as MeshInstance3D
	_check(hull.shape == live._rig._hull.shape and hull.disabled == live._rig._hull.disabled
			and car.access_points() == live.access_points() and car.camera_info() == live.camera_info()
			and proxy.mesh == model.distant, model.id + " keeps the exact hull, doors, seat and distant mesh")
	if model.has("parts"):
		_check(car.has_door() and not car.release_parked_details(), model.id + " keeps the walkable cabin")
		_verify(car, model)
	else:
		car.reset_at(car.global_transform)
		_check(not car._rig.visuals and car._rig.wheels.is_empty() and car._wheels.is_empty()
				and proxy.visibility_range_begin == 0., model.id + " parked with the distance mesh alone")
		car._rig.restore()
		_verify(car, model)
		var old: WeakRef = weakref(car._rig.visuals)
		_check(car.release_parked_details() and not old.get_ref() and proxy.visibility_range_begin == 0.
				and car.get_rid() == body and car._rig._hull == hull, model.id + " unloads only the near meshes")
		var details := Details.new([car], null)
		var reach := proxy.visibility_range_end
		var focal := 540. / tan(deg_to_rad(31.))
		var pixels := proxy.mesh.get_aabb().size * focal / maxf(1., reach)
		_check(reach >= 900. and pixels.y <= 1.5 and maxf(pixels.x, pixels.z) <= 4.5
				and proxy.visibility_range_end_margin > 0. and reach - proxy.visibility_range_end_margin > Details.RELEASE,
				model.id + " keeps its parked silhouette until it occupies only a few pixels")
		details.free()
	car.free()


func _streaming(fleet: Fleet) -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	var far := Vector3(900, 0, 0)
	var car := fleet.create("juniper", Transform3D(Basis.IDENTITY, far), true) as Fleet.Car
	stage.add_child(car)
	var details := Details.new([car], camera)
	stage.add_child(details)
	details.set_process(false)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	_check(not car._rig.visuals, "the initial home position leaves distant cars light")
	var proxy := car._rig.proxy
	var reach := proxy.visibility_range_end
	var margin := proxy.visibility_range_end_margin
	details.update_at(far, Vector3.ZERO, false)
	_check(car._rig.visuals != null, "a camera cut loads the near body immediately")
	_check(proxy.visibility_range_end == 0. and proxy.visibility_range_end_margin == 0.,
			"an assembled body and wheels have just their normal shared switch")
	details.update_at(Vector3.ZERO, far, false)
	_check(car._rig.visuals != null, "a remote camera keeps the player's local cars")
	details.update_at(Vector3.ZERO, Vector3.ZERO, false)
	_check(not car._rig.visuals, "leaving both views releases the body")
	_check(proxy.visibility_range_end == reach and proxy.visibility_range_end_margin == margin and reach > 0.,
			"the parked cutoff returns after leaving both views")
	paused = true
	car.global_position = Vector3.RIGHT * 18
	paused = false
	details.update_at(Vector3.ZERO, Vector3.ZERO, false)
	_check(car._rig.visuals != null, "a relocated car loads even with a stationary observer")
	stage.position = far
	details.update_at(Vector3.ZERO, Vector3.ZERO, false)
	_check(not car._rig.visuals, "moving the parent updates the parked cells")
	var switches := Lamps.Switches.new(car)
	switches.mode = Lamps.ON
	switches.tick(0., true)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	_check(car._rig.visuals and car._rig.proxy.get_surface_override_material(0), "manual lamps stay visible")
	_check(proxy.visibility_range_end == 0., "the parked cutoff never hides a manually lit car")
	switches.mode = Lamps.AUTO
	switches.tick(0., true)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	_check(not car._rig.visuals and not car._rig.proxy.get_surface_override_material(0), "AUTO permits unloading")
	_check(proxy.visibility_range_end == reach, "automatic lights restore the parked cutoff")
	var cargo := Node3D.new()
	car._rig._sprung.add_child(cargo)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	_check(is_instance_valid(cargo) and cargo.is_inside_tree(), "a delivery remains attached")
	_check(proxy.visibility_range_end == 0., "mounting cargo also restores the full range")
	cargo.free()
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	car.receive_traffic_impulse(Vector3.RIGHT * car.mass, car.global_position)
	_check(not car.freeze and car._wheels.size() == 4 and not car._rig.visuals and not car._wheels[0].wheel,
			"a distant impact wakes the suspension without creating meshes in the solver")
	car.set_driver(true)
	car.set_first_person(true)
	var voice: WeakRef = weakref(car._audio._motor)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	_check(car._rig.visuals and car._audio and car._wheels[0].wheel == car._rig.wheels[0],
			"boarding restores the occupied rig, wheel poses and audio")
	stage.remove_child(car)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	stage.add_child(car)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	_check(car._rig.visuals and proxy.visibility_range_end == 0. and details._near.get(0) == car,
			"an occupied car stays unrestricted when it returns to the parked grid")
	car.set_driver(false)
	details.update_at(Vector3.ZERO, Vector3.ZERO, true)
	_check(not car._rig.visuals and not car._audio and not voice.get_ref(), "distant parking releases the voices")
	_check(proxy.visibility_range_end == reach, "an empty car reverts to the same parked range")
	car.set_driver(true)
	_check(car._audio and car._rig.visuals and car.wheels[0].wheel == car._rig.wheels[0], "reboarding after release")
	car.set_driver(false)
	stage.free()


func _staging(fleet: Fleet) -> void:
	var district := District.new()
	root.add_child(district)
	district.add_child(district.ground)
	district.set_process(false)
	var plan := district.plan
	plan.details = District.Details.new(plan.catalog, plan._facades, District.BuildingLod.new(true))
	district.add_child(plan.details)
	# Exercise the large-plan path without loading an island. A raised deck
	# supports all models. Two displays must retain the catalog car instead.
	var deck := StaticBody3D.new()
	var pad := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var length := (Parked.VehicleCatalog.Library.MODELS.size() + 6) * 20.
	box.size = Vector3(length, 2, 24)
	pad.shape = box
	deck.add_child(pad)
	deck.position = Vector3(length * .5 - 10, 1.5, 0)
	district.add_child(deck)
	for spec: Dictionary in Parked.VehicleCatalog.Library.MODELS:
		var at := Vector3(plan.objects.size() * 20, 2.52, 0)
		plan.objects.append({"id": spec.id, "pose": Transform3D(Basis(Vector3.UP, .4), at)})
	var displays := plan.objects.size()
	plan.objects.append({"id": "juniper", "pose": Transform3D(Basis.IDENTITY, Vector3(length - 80., 9, 0))})
	plan.objects.append({"id": "harbor_van", "pose": Transform3D(Basis.IDENTITY, Vector3(length - 40., 2.52, 0)), "scale": 1.3})
	_check(plan.bind_stage(district) == OK, "stage the physical parking survey")
	await physics_frame
	var catalog := Catalog.new()
	for i in plan.objects.size():
		var row := plan.objects[i]
		var car := plan.node_for("object", i)
		var model := fleet.entries[row.id]
		var supported := district._drive_here(i, model, [])
		_check(supported == (i < displays) and car.get_meta(&"editor_index") == i
				and car.transform == District.Document._render_pose(row), row.id + " keeps its position and support")
		if i >= displays:
			var order := car.get_index()
			_check(district._add_transfer(i, model), row.id + " registers a transfer")
			car = plan.node_for("object", i)
			_check(car is Parked and car.model_id == row.id and car.get_index() == order
					and car.get_meta(&"editor_index") == i and car.transform == District.Document._render_pose(row)
					and district.transfer_at(row.pose.origin) == row.id, row.id + " display restores the original placement")
			var top: Vector3 = row.pose.origin + 4.0 * Vector3.UP
			var ray := PhysicsRayQueryParameters3D.create(top, row.pose.origin, 1)
			var hit := district.get_world_3d().direct_space_state.intersect_ray(ray)
			_check(hit.get("collider") == car.get_node(^"ParkedBody"), row.id + " live display hull before the next tick")
			_verify(car, Parked.VehicleCatalog.model(row.id))
		elif Parked.VehicleCatalog.model(row.id).has("parts"):
			_check(car is Parked and car.find_child("Interior", true, false) != null, "keep authored coach collision")
		else:
			var sample := catalog.instantiate_object(row.id)
			sample.position.y = -100.
			root.add_child(sample)
			var original := sample.get_node(^"ParkedBody/Shape") as CollisionShape3D
			var shape := car.get_node(^"ParkedBody/Shape") as CollisionShape3D
			var body := shape.get_parent() as StaticBody3D
			_check(car is District.PlayPlan.ParkingSlot and car.find_children("*", "VisualInstance3D", true, false).is_empty()
					and shape.shape.size == original.shape.size and shape.transform == original.transform
					and body.collision_layer == 1 and body.collision_mask == 0, row.id + " only the original survey box")
			_check(plan.local_bounds("object", i) == catalog.bounds(row.id, sample), row.id + " exact planting obstacle")
			sample.free()
			var live := fleet.create(row.id, row.pose, true) as Fleet.Car
			plan.fit_vehicle(i, live)
			_check(not is_instance_valid(car) and plan.node_for("object", i) == live
					and live._rig._hull.shape is ConvexPolygonShape3D and live.get_meta(&"model_id") == row.id
					and live.global_transform == row.pose, row.id + " replaces the survey box with the live hull")
	district.free()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)
