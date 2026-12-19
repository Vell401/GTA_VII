extends Node3D

## Lives with the pausable session, outside the district detached for ports.
const Sounds := preload("res://scripts/audio/sounds.gd")
const Harbor := preload("res://locations/juniper_quay/harbor_profile.gd")
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Traffic := preload("res://scripts/audio/traffic_audio.gd")
const MAX_TRAFFIC := 6
var _beds: Dictionary[String, AudioStreamPlayer] = {}
var _basins: Array = []
var _shore := 0.0
var _roof := false
var _sample_at := 0.0
var _bird_at := 4.0
var _flyby_at := 16.0
var _traffic: Dictionary[Actor, Traffic] = {}
var _reverb: AudioEffectReverb
var _filter: AudioEffectLowPassFilter
var _rng := RandomNumberGenerator.new()


func configure(plan) -> void:
	_basins = plan.harbor_poses()
	for row: Dictionary in plan.objects:
		if row.id == "paloma_civic_fountain":
			var fountain := Sounds.source(self, "fountain", 23.0, 3.8)
			fountain.position = row.pose.origin + Vector3.UP
			fountain.volume_db = -13.0
			fountain.play()
	var world := AudioServer.get_bus_index(Sounds.WORLD)
	var cabin := AudioServer.get_bus_index(Sounds.CABIN)
	if world >= 0:
		_reverb = AudioServer.get_bus_effect(world, 0)
	if cabin >= 0:
		_filter = AudioServer.get_bus_effect(cabin, 0)


func _exit_tree() -> void:
	if _reverb:
		_reverb.wet = 0.0
	if _filter:
		_filter.cutoff_hz = 20000


func _bed(id: String, gain: float, blend: float) -> void:
	if not _beds.has(id):
		if gain < .001:
			return
		_beds[id] = Sounds.voice(self, id)
	var player := _beds[id]
	if gain > .001 and not player.playing:
		player.play()
	Sounds.blend(player, gain, 1.0, blend)
	if gain < .001 and player.volume_linear < .001 and player.playing:
		player.stop()


func mix(delta: float, player, district, port: String, evening: bool) -> void:
	var at: Vector3 = player.global_position
	var in_seat := is_instance_valid(player.vehicle)
	var inside: bool = in_seat and player.first_person
	var open_seat: bool = inside and player.vehicle.get_meta(&"model_id", "") in Sounds.Profiles.OPEN_SEATS
	var enclosed := inside and not open_seat
	var airport := port == "aircraft"
	var blend := 1.0 - exp(-3.9 * delta)
	_sample_at -= delta
	if _sample_at <= 0.0:
		_sample_at = .12
		_shore = _coast(at) if port.is_empty() else (0.0 if airport else 1.0)
		var start := at + Vector3.UP * 1.86
		_roof = port.is_empty() and not get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(start, start + Vector3.UP * 8, 1)).is_empty()
		_select_traffic(district.motion if port.is_empty() else null, player.camera.global_position)
	var outside := (.32 if enclosed else (.64 if in_seat else 1.0)) * (.34 if _roof else 1.0)
	_cabin_filter(inside, blend, open_seat)
	if _reverb:
		_reverb.wet = lerpf(_reverb.wet, .28 if _roof else 0.0, blend)
	var city := 0.0 if airport else outside * (1.0 - .66 * _shore)
	_bed("district", city * (.047 if evening else .11), blend)
	_bed("evening", .058 * city if evening else 0.0, blend)
	_bed("surf", .099 * outside * _shore, blend)
	_bed("waterline", .076 * outside * _shore, blend)
	_bed("airfield", .12 * outside if airport else 0.0, blend)
	_bird_at -= delta
	if _bird_at < 0:
		_bird_at = _rng.randf_range(10, 23)
		if not evening and not airport and not _roof and not in_seat:
			var id := "bird" if _shore < .4 else ("gull" if _rng.randf() > .5 else "gull2")
			var offset := Vector3(_rng.randf_range(-6, 6), 4, _rng.randf_range(-6, 6))
			Sounds.nearby(self, at + offset, id, -19, 25.0)
	if airport and not in_seat:
		_flyby_at -= delta
		if _flyby_at <= 0.0:
			_flyby_at = _rng.randf_range(58, 112)
			var jet := Sounds.source(self, "overhead", 260, 37)
			jet.position = at + Vector3(-138, 47, -38)
			jet.volume_db = -15
			jet.finished.connect(jet.queue_free)
			jet.play()
			jet.create_tween().tween_property(jet, "position", at + Vector3(138, 47, -38), jet.stream.get_length())
	_move_traffic(delta, enclosed, player.camera.global_position)


func _cabin_filter(inside: bool, blend: float, open_seat := false) -> void:
	if _filter:
		# Travel the same number of octaves in either camera direction.
		var target := (10500.0 if open_seat else 2800.0) if inside else 20000.0
		_filter.cutoff_hz = exp(lerpf(log(_filter.cutoff_hz), log(target), blend))


func _coast(at: Vector3) -> float:
	var nearest := 50.0
	for pose: Transform3D in _basins:
		var local := pose.affine_inverse() * at
		if not Harbor.BOUNDS.grow(50.0).has_point(local):
			continue
		var point := Vector2(local.x, local.z)
		var ring := Harbor.ring()
		if Geometry2D.is_point_in_polygon(point, ring):
			return 1.0
		for i in ring.size():
			var edge := Geometry2D.get_closest_point_to_segment(point, ring[i - 1], ring[i])
			nearest = minf(nearest, point.distance_to(edge))
	return 1.0 - smoothstep(2.0, 49.0, nearest)


func _select_traffic(motion: Node3D, eye: Vector3) -> void:
	var chosen: Array[Actor] = []
	if is_instance_valid(motion):
		for actor: Actor in motion.actors:
			if actor.active and actor.mode != "walk" and actor.at.distance_squared_to(eye) < 52.0 * 52.0:
				chosen.append(actor)
		chosen.sort_custom(func(a: Actor, b: Actor) -> bool:
			return a.at.distance_squared_to(eye) < b.at.distance_squared_to(eye))
		chosen.resize(mini(MAX_TRAFFIC, chosen.size()))
	for actor in _traffic.keys():
		if actor not in chosen:
			_traffic[actor].queue_free()
			_traffic.erase(actor)
	for actor in chosen:
		if not _traffic.has(actor):
			var id := Sounds.Profiles.for_model(actor.id)
			if id.is_empty():
				continue
			var emitter := Traffic.new()
			add_child(emitter)
			emitter.configure(actor, id, _rng)
			_traffic[actor] = emitter


func _move_traffic(delta: float, inside: bool, eye: Vector3) -> void:
	for actor in _traffic:
		_traffic[actor].follow(actor, eye, delta, inside)
