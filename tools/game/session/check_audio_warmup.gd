extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const Warmup := Session.AudioWarmup
const Actor := preload("res://scripts/mobility/motion_actor.gd")
var _errors: Array[String] = []


class Requests extends Warmup:
	var models: Array[String] = []

	func _request(_id: String) -> void:
		pass

	func _vehicle(model: String, driver: bool) -> void:
		models.append(("driver/" if driver else "traffic/") + model)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_errors.append(label)
		push_error(label)


func _run() -> void:
	var district := Session.District.new()
	district.add_child(district.ground)
	district.motion = Session.District.CityMotion.new()
	district.add_child(district.motion)
	for mode in ["walk", "bus", "rail", "bus"]:
		var actor := Actor.new()
		actor.mode = mode
		actor.id = Actor.BUS if mode == "bus" else (Actor.TRAIN if mode == "rail" else "")
		district.motion.actors.append(actor)
	for style in ["asphalt", "stone", "clover", "worn_path"]:
		district.plan.surfaces.append({"id": style})
	district.plan.objects.append({"id": Session.District.Catalog.BERTH_ID})
	var prepared := Warmup.new(district)
	var ids := prepared._pending.keys()
	for id in ["step_concrete0", "step_stone3", "step_lawn1", "step_path2", "step_wood0",
			"step_sandal2", "step_business3", "motor_rail", "track", "load_bus", "exhaust_freight", "passby"]:
		_check(id in ids, "Missing " + id)
	for id in ["step_gravel0", "step_brick2", "step_clover0", "step_asphalt0", "pull_bus",
			"motor_sport", "intake_freight", "ev_approach", "rubber", "surf"]:
		_check(id not in ids, "Unneeded " + id)
	prepared.finish()
	_check(prepared._pending.is_empty() and prepared._clips.size() == ids.size(), "Complete load")
	_check(prepared._clips.has(Sounds.clip("motor_bus")), "Playback reused the prepared stream")
	_check(not Sounds._cache.has("step_wood0"), "Unplayed clips stay out of the shared cache")
	prepared = Warmup.new(district)
	prepared._vehicle("kestrel", false)
	_check(prepared._pending.has("motor_hot") and prepared._pending.has("exhaust_turbo")
			and not prepared._pending.has("hot_key"), "Traffic requests the Kestrel running sound only")
	_check(not prepared._pending.has("limiter_kestrel"), "Traffic skips the player's limiter")
	prepared._vehicle("kestrel", true)
	prepared._vehicle("sunline_taxi", false)
	_check(not prepared._pending.has("key_sunline_taxi") and not prepared._pending.has("depart_sunline_taxi"),
			"Traffic omits driver-specific ignition and launch")
	prepared._vehicle("sunline_taxi", true)
	_check(prepared._pending.has("key_sunline_taxi") and prepared._pending.has("depart_sunline_taxi")
			and not prepared._pending.has("key") and not prepared._pending.has("depart_four"),
			"Taxi requests its own start pair without loading the family default")
	_check(prepared._pending.has("limiter_kestrel"), "Kestrel prepares its limiter before entry")
	for id in ["hot_key", "load_hot", "pull_hot", "intake_turbo", "launch_turbo", "depart_turbo",
			"spill", "vent", "road_car"]:
		_check(prepared._pending.has(id), "Kestrel ready for loading " + id)
	for model in ["arcflash", "corona", "alta_rally"]:
		prepared._vehicle(model, true)
	for id in ["ev_approach", "intake_twelve", "coast_sport", "super_key", "exhaust_boxer",
			"intake_boxer", "coast_deep", "rally_key", "vent", "contactor", "launch_boxer",
			"launch_twelve", "depart_boxer", "depart_twelve"]:
		_check(prepared._pending.has(id), "Driver sound ready for loading " + id)
	prepared.finish()
	_check(prepared._pending.is_empty(), "Finish vehicle requests")
	prepared = null
	var factory := Session.Fleet.new()
	for distance in [18.0, 7.0, 12.0]:
		var car := factory.create(Actor.BUS, Transform3D(Basis.IDENTITY, Vector3.RIGHT * distance))
		district.parked.append(car)
		district.add_child(car)
	var probe := Requests.new(district)
	_check(probe.models == ["traffic/" + Actor.BUS, "traffic/" + Actor.TRAIN, "driver/" + Actor.BUS],
			"One request per model and role, including models shared with the traffic fleet")
	_check(probe._nearest == district.parked[1], "All copies take part in the nearest-car selection")
	district.free()
	_check(not ResourceLoader.has_cached(Sounds.clip_path("step_wood0")), "Release unused clips")

	var plan := Session.Document.new()
	plan.layout.pieces.append({"id": "avenue_straight_32", "pose": Transform3D.IDENTITY})
	plan.layout.rebuild_ports()
	plan.objects.append({"id": "juniper", "pose": Transform3D(Basis.IDENTITY, Vector3(12, .02, 1.8))})
	plan.objects.append({"id": "mistral", "pose": Transform3D(Basis.IDENTITY, Vector3(24, .02, -1.8))})
	await _play(plan)
	await _play(plan)
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("AUDIO_WARMUP_CHECK ", JSON.stringify({"clips": ids.size(), "errors": _errors}))
	quit(0 if _errors.is_empty() else 1)


func _parked(car: Session.Fleet.Car) -> void:
	_check(car.freeze and not car.is_physics_processing() and not car.is_processing(), "Parked physics idle")
	for voice: AudioStreamPlayer in car.find_children("*", "AudioStreamPlayer", true, false):
		_check(not voice.playing and not voice.stream_paused, "Parked voices idle")


func _play(plan: Session.Document) -> void:
	var session := Session.new()
	root.add_child(session)
	var result := session.start(plan, false)
	_check(result == OK, "Start district")
	var released: WeakRef
	if result == OK:
		_check(session._audio_warmup._pending.is_empty(), "No requests left at resume")
		var marks := session.district.get_node_or_null(^"SkidMarks") as MultiMeshInstance3D
		if marks:
			_check(marks.multimesh and marks.multimesh.visible_instance_count == 0,
					"Tyre strips are allocated before driving without marking the pavement")
		_check(session.district.parked.size() == 2, "Playable cars")
		for id in ["district", "step_concrete1", "road_car", "rubber", "key", "pull_sedan", "coast_light",
				"shift", "launch_four", "intake_four", "exhaust_four", "key_mistral", "depart_mistral"]:
			_check(ResourceLoader.has_cached(Sounds.clip_path(id)), "Ready at resume " + id)
		if session.district.parked.size() == 2:
			var cars := session.district.parked.duplicate()
			var home := session.district.home.origin
			cars.sort_custom(func(a, b): return a.position.distance_squared_to(home) < b.position.distance_squared_to(home))
			var car := cars[0] as Session.Fleet.Car
			var other := cars[1] as Session.Fleet.Car
			_check(car._audio != null and other._audio == null, "Only the closest car has voices")
			for i in 3:
				await physics_frame
			_parked(car)
			var original := car._audio
			released = weakref(original._motor)
			_check(session.player.board(car), "Board prepared car")
			for i in 35:
				await physics_frame
			_check(car._audio == original and car._audio._motor.playing, "Start prepared voices")
			_check(session.player.try_exit(), "Exit to the road")
			await process_frame
			_parked(car)
			_check(session.player.board(car) and car._audio == original, "Board again without replacing voices")
			_check(session.select_vehicle(other.get_meta(&"model_id")), "Select other car")
			await process_frame
			_parked(car)
			_check(session.player.vehicle == other, "Second car selected")
			session.pause_game()
			session.request_return()
			await process_frame
			_parked(other)
	session.free()
	if released:
		_check(not released.get_ref(), "Voices leave with their car")
	_check(not paused, "Return to running host")
