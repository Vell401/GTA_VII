extends Node3D

const Cast := preload("res://scripts/life/walker_batches.gd")
const Reaction := preload("res://scripts/life/reaction.gd")
const Attention := preload("res://scripts/life/attention.gd")
const COLORS := [
	Color("#cc5943"), Color("#efb64d"), Color("#279989"), Color("#6287b7"), Color("#efe6ce"),
	Color("#8e639b"), Color("#204b61"), Color("#aaa64e"), Color("#ac3d58"), Color("#5da9bf"),
]
const SKINS := [Color("#ebc3a2"), Color("#cd9c73"), Color("#a36f52"), Color("#805740"), Color("#f0cbb0")]
const HAIR := [Color("#382d2a"), Color("#555043"), Color("#946b45"), Color("#e0c58f")]
const PANTS := [Color("#2b414b"), Color("#5e676a"), Color("#665749"), Color("#a39b85")]
const STANCE := 0.62
const STRIDE := 1.16
# In-place cycles. The route owns translation. The same stride sets the
# phase per metre and the reverse travel of a planted sole (see far_leg).
const WALK_STRIDES: Array[float] = [STRIDE, 1.11, 1.18, 1.09, 1.19, 1.02, STRIDE, STRIDE, STRIDE, STRIDE, STRIDE,
		1.09,1.21,1.10,1.24,1.13,1.07]
const STREET_CUTS := [Cast.Look.COURIER,Cast.Look.MARKET,Cast.Look.BARISTA,Cast.Look.SKATER,
		Cast.Look.MARINER,Cast.Look.RUNNER,Cast.Look.PHOTOGRAPHER,Cast.Look.VISITOR]
const STREET_SCALE := [1.02,.92,.95,1.01,1.043,.97,.99,1.]
const Steps := preload("res://scripts/game/player/footsteps.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const MAX_DRAW_RADIUS := 395.0
const CLOSE_ENTER := 29.0
const CLOSE_EXIT := 34.0
const SOLE_FADE := 13.0
const SOLE_EXIT := 16.0
const HIP_REST := Cast.HIP_REST
const CHEST_REST := Cast.CHEST_REST
const HEAD_REST := Cast.HEAD_REST
# Mirror the right-hand rest chain at pose time. Reuse the unit vectors
# instead of reconstructing and normalizing eight identical bones per frame.
const HIP := Vector3(.090, .906, .006)
const KNEE := Vector3(.095, .500, -.022)
const ANKLE := Vector3(.090, .105, .018)
const SHOULDER := Vector3(.193, 1.372, .001)
const ELBOW := Vector3(.254, 1.123, .010)
const WRIST := Vector3(.286, .880, -.025)
static var _thigh_axis := (KNEE - HIP).normalized()
static var _shin_axis := (ANKLE - KNEE).normalized()
static var _arm_axis := (ELBOW - SHOULDER).normalized()
static var _forearm_axis := (WRIST - ELBOW).normalized()


class Pending:
	var far: Array[Walker] = []
	var rows := PackedInt32Array()


class Walker extends Cast.Appearance:
	var detailed := false
	var seat_height := .4
	var table_height := 0.0
	var available_lane: float
	var at: Vector3
	var heading: Vector3
	var stride_phase: float
	var last_contact := -1
	var gait: float
	var drive := -1.0
	var arm_drive := 0.0
	var effort := .5
	var eye_distance_sq: float
	var path: Curve3D
	var length: float
	var along: float
	var speed: float
	var scale: float
	var phase: float
	var width: float
	var lane: float
	var detour := 0.0
	var pause: float
	var hair_style: int
	var reaction: Reaction
	var attention: Attention
	var last_glance := -INF
	var torso_turn := 0.
	var _facing := Vector3.INF
	var _last_width := 0.0
	var _last_scale := 0.0
	var _basis := Basis.IDENTITY

	# Route walkers supply speed in metres per second. Free walks have
	# already blended the pause into the gait value.
	func submit(point: Vector3, along_route: Vector3, distance: float, pace: float, dist_sq: float,
			nearby: Array[Walker], distant: Cast.Distant, incident: Reaction = null, on_route := true,
			later: Pending = null) -> void:
		reaction = incident if incident and incident.active else null
		if reaction and reaction.locked:
			pace = 0.0
		var cycle: float = phase + distance * TAU / (WALK_STRIDES[look] * scale)
		var motion := smoothstep(0.0, .85, pace) if on_route else pace
		var limit := CLOSE_EXIT if detailed else CLOSE_ENTER
		detailed = (dist_sq < limit * limit or reaction != null) and nearby.size() < Cast.POSE_CAPACITY
		if detailed or later:
			at = point
			heading = along_route
			stride_phase = cycle
			gait = motion
			eye_distance_sq = dist_sq
		if detailed:
			effort = smoothstep(.72, 1.76, pace if on_route else speed)
			nearby.append(self)
		else:
			close_up = false
			drive = -1.0
			detour = 0.0
			if later:
				later.far.append(self)
			else:
				draw_distant(distant, transform_at(point, along_route), cycle, motion, dist_sq < 65.0 * 65.0)

	func transform_at(point: Vector3, along_route: Vector3) -> Transform3D:
		if _facing != along_route or _last_width != width or _last_scale != scale:
			_facing = along_route
			_last_width = width
			_last_scale = scale
			var yaw := Basis(Vector3.UP, atan2(-along_route.x, -along_route.z))
			_basis = yaw.scaled_local(Vector3(width, 1., 1.) * scale)
		return Transform3D(_basis, point)


var explorer: CharacterBody3D
var _viewer: Node3D
var _controlled := false
var _people: Array[Walker] = []
var _nearby: Array[Walker] = []
var _portraits: Array[Walker] = []
var _batches := Cast.new()
var _buffer := Pending.new()
var _pending: Pending
var _pose_clock := 0.0
var _last_draw := -2
var _catch_up := -2
var _time := 0.0
var _frame := 0
var _foot_ray := PhysicsRayQueryParameters3D.new()
var _ignored := RID()
var _glancing: Walker
var _heard_car := false
var _glance_aim := Vector2.ZERO
var _next_glance := 0.0


var surface_height: Callable
var camera_fade: Callable


func setup(routes: Array[Dictionary], player: CharacterBody3D, ground_height := Callable(),
		viewer: Node3D = null, seed_value := 104551, actor_keys := PackedInt64Array()) -> Dictionary:
	name = "PedestrianLife"
	explorer = player
	_viewer = viewer
	surface_height = ground_height
	_dress(routes, seed_value, actor_keys)
	_draw_people(0.0)
	return {"walkers": _people.size(), "routes": routes.size(), "outfits": COLORS.size()}


## CityMotion already resolves passing at every distance. Only the wardrobe,
## gait and foot placement are shared with free walks.
func setup_controlled(count: int, player: CharacterBody3D, seed_value := 517,
		actor_keys := PackedInt64Array()) -> void:
	set_physics_process(false)
	_controlled = true
	explorer = player
	_dress([{"count": count, "curve": null, "length": 1.0}], seed_value, actor_keys)


func _dress(routes: Array[Dictionary], seed_value := 104551, actor_keys := PackedInt64Array()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for route: Dictionary in routes:
		var first_cut := 0
		for i in int(route.count):
			# A controlled walker keeps their look when other routes change.
			if _people.size() < actor_keys.size():
				rng.seed = hash([seed_value, actor_keys[_people.size()], "outfit"])
			var person := Walker.new()
			person.path = route.curve
			person.length = route.length
			var progress := (i + rng.randf_range(0.12, 0.88)) / float(route.count)
			progress = clampf(progress + sin(progress * TAU * 3.0) * 0.034, 0.0, 0.999)
			person.along = float(route.length) * progress
			if rng.randf() > 0.5:
				person.along = person.length * 2.0 - person.along
			person.speed = rng.randf_range(0.82, 1.63)
			person.idle = route.get("idle", false)
			person.width = rng.randf_range(0.83, 1.17)
			var lane_width: float = route.get("lane", 0.49)
			person.lane = rng.randf_range(-lane_width, lane_width) if not person.idle else 0.0
			person.available_lane = lane_width
			person.pause = rng.randf_range(0.0, 25.0)
			person.scale = rng.randf_range(0.88, 1.11)
			person.phase = rng.randf_range(0.0, TAU)
			person.top = COLORS[rng.randi_range(0, COLORS.size() - 1)]
			person.lower = PANTS[rng.randi_range(0, PANTS.size() - 1)]
			person.skin = SKINS[rng.randi_range(0, SKINS.size() - 1)]
			person.hair = HAIR[rng.randi_range(0, HAIR.size() - 1)]
			person.bag = rng.randi_range(0, 2) if rng.randf() < 0.37 else 0
			person.hair_style = rng.randi_range(0, 3)
			person.workwear = route.get("workwear", false)
			person.outfit = rng.randi_range(0, 2)
			person.activity = route.get("activity", rng.randi_range(1, 3)) if person.idle else 0
			person.outfit = route.get("outfit", person.outfit)
			person.top = route.get("top", person.top)
			person.seated = route.get("seated", false)
			if not person.workwear and actor_keys.is_empty() and not person.idle and not route.has("outfit"):
				# Neighbours can arrive together on short walks. Rotate three
				# garment cuts from an independently seeded starting look.
				if i % 3 == 0:
					first_cut = person.outfit
				person.outfit = (first_cut + i % 3) % 3
			person.index = _people.size()
			person.look = person.outfit
			person.haircut = person.hair_style
			# Select the specialty silhouettes without shifting the random
			# sequence used for route progress, speeds and gestures.
			if person.workwear:
				person.wear(Cast.Look.CREW)
				person.top = [person.top, Color("#a5ad6a"), Color("#cfa65b")][i % 3]
				person.outfit = 0
			elif not person.idle and not route.has("outfit") and not route.has("top"):
				var key := hash([person.phase, person.pause])
				var variation := posmod(key,20)
				if variation < STREET_CUTS.size():
					var dye := person.top
					var complexion := person.skin
					person.wear(STREET_CUTS[variation])
					if person.hair_style != 0:
						person.top = person.top.lerp(dye, .64 if person.hair_style == 1 else .42)
						person.skin = person.skin.lerp(complexion, .37)
						person.lower = person.lower.lerp(PANTS[posmod(key>>9, PANTS.size())], .34)
					person.width = lerpf(1.0, person.width, .46)
					person.scale = lerpf(STREET_SCALE[variation],person.scale,.44)
				# Use the stable route identity for the head and the hair.
				# Reordering other streets must not re-roll someone's face.
				person.head_shape = posmod(key>>5,6)
				person.skin_detail = [0,0,1,3,0,0][posmod(key>>10,6)]
				person.iris = [Color("#745035"),Color("#563e2d"),Color("#537269"),
						Color("#535e6e")][posmod(key>>12,4)]
			if person.idle:
				person.prop = {2: 0, 4: 1, 5: 2}.get(person.activity, -1)
			_people.append(person)
	_batches.setup(self, _people)


func _physics_process(delta: float) -> void:
	_time += delta
	_frame += 1
	if _frame % 2 == 0 and not _people.is_empty():
		_draw_people(delta * 2.0)


func _exit_tree() -> void:
	# A play session can detach this same crowd and reattach it later.
	# Settle the last submitted pose, without leaving a callback on the old tree.
	if get_tree().process_frame.is_connected(_publish):
		get_tree().process_frame.disconnect(_publish)
		_publish()
	_last_draw = -2
	_catch_up = -2
	for person in _people:
		if person.reaction:
			person.reaction.release_native()


func _draw_people(step_time: float) -> void:
	var eye := _viewer.global_position if is_instance_valid(_viewer) else explorer.global_position
	var radius := clampf(218.0 + (eye.y - 18.0) * 1.75, 218.0, MAX_DRAW_RADIUS)
	_begin_frame(step_time)
	_draw_routes(eye, radius, step_time)
	finish_walkers(eye, step_time)


func _draw_routes(eye: Vector3, radius: float, _step_time: float) -> void:
	for person in _people:
		var clock := _time + person.pause
		var cycle := fposmod(clock, 24.0)
		var has_pause := person.pause >= 10.0 and person.pause <= 16.0
		var travel := _time
		var gait := 0.0 if person.idle else 1.0
		if has_pause and not person.idle:
			# Integrate the same speed envelope that drives the feet. Preserve
			# the two seconds of lost travel per 24 s, including after a cut.
			travel -= floorf(clock / 24.0) * 2.0 + _ramp(cycle-10., .45) - _ramp(cycle-12., .55)
			gait = 1.0 - smoothstep(9.775, 10.225, cycle) + smoothstep(11.725, 12.275, cycle)
		var offset := 0.0 if person.idle else fposmod(person.along + travel * person.speed, person.length * 2.0)
		var mirror := offset > person.length
		var d := person.length * 2.0 - offset if mirror else offset
		var p := person.path.sample_baked(d)
		if Vector2(p.x - eye.x, p.z - eye.z).length_squared() > radius * radius:
			continue
		var before := person.path.sample_baked(maxf(d - 0.7, 0.0))
		var tangent := person.path.sample_baked(minf(d + 0.7, person.length)) - before
		var along := Vector3(tangent.x, 0, tangent.z).normalized()
		if person.lane != 0.0:
			var shifted := p + along.cross(Vector3.UP) * person.lane
			if surface_height.is_valid():
				shifted.y += clampf(float(surface_height.call(shifted.x, shifted.z)) - float(surface_height.call(p.x, p.z)), -.22, .22)
			p = shifted
		if mirror:
			along = -along
		var dist_sq := p.distance_squared_to(eye)
		person.submit(p, along, travel * person.speed, gait, dist_sq, _nearby, _batches.distant, null, false, _pending)


## Integral of smoothstep over a window centred on zero.
static func _ramp(t: float, width: float) -> float:
	if t >= .5 * width:
		return t
	var u := maxf(0.0, t / width + .5)
	return width * u*u*u * (1.0 - .5*u)


func begin_walkers(delta: float) -> void:
	_time += delta
	_begin_frame(delta)


func _begin_frame(delta: float) -> void:
	_batches.begin()
	_nearby.clear()
	_pose_clock = _time
	if delta <= 0.0 or _people.size() < 128 or not Engine.is_in_physics_frame() \
			or not is_inside_tree() or is_physics_interpolated_and_enabled():
		_pending = null
		return
	# Ordinary frames incur no queue. Start on the second submission
	# and retain for one frame so sustained catch-up needs only one fill.
	var frame := Engine.get_process_frames()
	if _last_draw == frame:
		_catch_up = frame + 1
	_last_draw = frame
	if frame <= _catch_up:
		_pending = _buffer
		_pending.far.clear()
		_pending.rows.clear()
		if not get_tree().process_frame.is_connected(_publish):
			get_tree().process_frame.connect(_publish, CONNECT_ONE_SHOT)
	else:
		_pending = null


func _publish() -> void:
	if not _pending:
		return
	var count := _batches.near_count
	for row in _pending.rows:
		_batches.near_count = row
		var person := _nearby[row]
		_pose_walker(person, Transform3D.IDENTITY, person.stride_phase, person.gait, null, false)
	_batches.near_count = count
	var distant := _batches.distant
	for person in _pending.far:
		person.draw_distant(distant, person.transform_at(person.at, person.heading),
				person.stride_phase, person.gait, person.eye_distance_sq < 65.0 * 65.0)
	_batches.finish()
	_pending = null


func draw_walker(index: int, at: Vector3, heading: Vector3, metres: float, speed: float,
		dist_sq: float, reaction: Reaction = null) -> void:
	_people[index].submit(at, heading, metres, speed, dist_sq, _nearby, _batches.distant, reaction, true, _pending)


## Rank only candidates inside the short range. Keep the existing pose
## order intact for contacts, shoe traces and the crowd avoidance solver.
func _choose_portraits() -> void:
	_portraits.clear()
	for person in _nearby:
		var limit := 64.0 if person.close_up else 36.0
		person.close_up = false
		if person.eye_distance_sq > limit and not person.attention:
			continue
		var slot := _portraits.size()
		while slot > 0 and not _portraits[slot - 1].attention \
				and (person.attention or _portraits[slot - 1].eye_distance_sq > person.eye_distance_sq):
			slot -= 1
		if slot < Cast.CLOSE_LIMIT:
			_portraits.insert(slot, person)
			if _portraits.size() > Cast.CLOSE_LIMIT:
				_portraits.pop_back()
	for person in _portraits:
		person.close_up = true


## One brief look per encounter. Sample the player's position once so a
## passing stranger never tracks a camera orbit or a turn behind their back.
func _notice_player(player: Vector3) -> void:
	for person in _portraits:
		if person.gait < .56 or person.idle or person.seated or person.prop >= 0 or person.reaction \
				or (person.look >= Cast.Look.LEA and person.look <= Cast.Look.GARAGE) \
				or person.phase > 4.65 or _time-person.last_glance < 12.:
			continue
		var delta := player - person.at
		var ahead := delta.dot(person.heading)
		if absf(delta.y) > .72 or ahead < .78 or ahead > 3.55:
			continue
		var across := delta.dot(person.heading.cross(Vector3.UP)) - person.detour
		if absf(across) > minf(1.76, ahead):
			continue
		var distance := sqrt(ahead*ahead + across*across)
		var rise := delta.y + 1.65 - 1.578 * person.scale
		# Only test the first eligible walker, once per encounter. A
		# nearby wall or a shop window must break eye contact.
		var origin := person.at + Vector3.UP * (1.578 * person.scale)
		var sight := PhysicsRayQueryParameters3D.create(to_global(origin),
				to_global(player + Vector3.UP * 1.65), 3, [explorer.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			_next_glance = _time + .5
			return
		_glance_aim = Vector2(atan2(-across, ahead), clampf(atan2(rise, distance), -.26, .26))
		_glancing = person
		person.last_glance = _time
		_next_glance = _time + 2.7 + .13 * person.phase
		break


## A short glance towards a passing horn, independent of route steering.
## Reuse the normal gaze animation and sample only the local walking batch.
func notice_horn(at: Vector3, source: RID) -> bool:
	if _glancing or _time < _next_glance:
		return false
	var origin := to_local(at)
	var best := 9.5 * 9.5
	var witness: Walker
	for person in _nearby:
		if person.attention or person.reaction or person.idle or person.seated or \
				person.look in [Cast.Look.LEA, Cast.Look.NIKO] or _time - person.last_glance < 3.0:
			continue
		var delta := origin - person.at
		var gap := delta.length_squared()
		if absf(delta.y) <= 1.6 and delta.dot(person.heading) > -.18 and gap < best:
			witness = person
			best = gap
	if not witness:
		return false
	var head := witness.at + Vector3.UP * 1.58 * witness.scale
	var sight := PhysicsRayQueryParameters3D.create(to_global(head), at, 3, [source])
	if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
		return false
	var offset := origin - head
	var side := offset.dot(witness.heading.cross(Vector3.UP))
	var yaw := atan2(-side, offset.dot(witness.heading))
	_glance_aim = Vector2(clampf(yaw, -1.32, 1.32), clampf(atan2(offset.y, sqrt(best)), -.36, .20))
	_glancing = witness
	_heard_car = true
	witness.last_glance = _time
	_next_glance = _time + 2.5
	return true


func finish_walkers(eye: Vector3, step_time: float) -> void:
	_choose_portraits()
	var space := get_world_3d().direct_space_state
	# Each pair of soles queries the same space with the same exclusion.
	var ignored := explorer.get_rid() if is_instance_valid(explorer) else RID()
	if ignored != _ignored:
		_ignored = ignored
		_foot_ray.exclude = [ignored] if ignored.is_valid() else []
	var player := is_instance_valid(explorer) and explorer.is_inside_tree()
	var playable := player and explorer.has_method(&"board")
	var on_foot := player and (not playable or explorer.get("vehicle") == null)
	var audible := playable and on_foot
	var check_view := playable and on_foot and camera_fade.is_valid()
	if (not on_foot and not _heard_car) or (_glancing and _time-_glancing.last_glance > 1.35):
		_glancing = null
		_heard_car = false
	if on_foot and _time >= _next_glance and not _portraits.is_empty():
		_notice_player(to_local(explorer.global_position))
	var budget := 3
	for person in _nearby:
		# Route contacts may arrest a walker in one tick. Settle the stance
		# first, then let the shoulders and hands finish the last swing.
		if not _controlled or person.drive < 0.0 or person.reaction or step_time <= 0.0:
			person.drive = person.gait
			person.arm_drive = person.gait
		elif person.drive != person.gait or person.arm_drive != person.drive:
			person.drive = move_toward(person.drive, person.gait, step_time * 3.9)
			person.arm_drive = lerpf(person.arm_drive, person.drive, minf(1., step_time * 9.5))
			person.gait = person.drive
		if _controlled and person.drive > 0.0 and person.drive < 1.0:
			person.gait = smoothstep(0., 1., person.drive)
		var at := person.at
		if not _controlled and not person.idle and (person.eye_distance_sq < 225.0 or person.detour != 0.0):
			at = _make_room(person, at, person.heading.cross(Vector3.UP), eye, space, step_time)
		var heading := person.heading
		if person.attention:
			if not on_foot or person.reaction:
				person.attention = null
			else:
				var eyes := to_local(explorer.global_position) - at + Vector3.UP * (1.65 - 1.578 * person.scale)
				heading = person.attention.turn(heading, eyes, step_time)
				if person.attention.finished:
					person.attention = null
		var pose := person.transform_at(at, heading)
		var contact := floori(person.stride_phase / PI)
		if person.reaction and person.reaction.take_landing() and budget > 0 and person.eye_distance_sq < 144.0 \
				and is_instance_valid(explorer) and explorer.has_method(&"board"):
			var host := get_parent_node_3d()
			if host:
				Sounds.nearby(host, host.to_local(to_global(at)), "land" + str(person.index % 3), Steps.LAND_DB, 12.0)
				budget -= 1
		if audible and budget > 0 and person.eye_distance_sq < 64.0 and person.gait > .38 and contact == person.last_contact + 1 and person.last_contact >= 0:
			var style := Steps.surface(self, to_global(at))
			if style in ["brick", "stone", "concrete"]:
				style = ["business", "sandal", "concrete"][person.index % 3]
			var id := "step_" + style + str((person.index + contact) % 4)
			var host := get_parent_node_3d()
			if host:
				Sounds.nearby(host, host.to_local(to_global(at)), id, Steps.PASSER_DB, 8.0)
				budget -= 1
		person.last_contact = contact
		if person.close_up:
			person.express(_time, person.gait, 1.0 if person.reaction else 0.0)
		# Keep all ray tests, wrist followers, gestures and falls in physics.
		# Plain mid-distance gaits have no such state between draws.
		if _pending and person.eye_distance_sq > 18.0 * 18.0 and not person.reaction \
				and not person.attention and not person.close_up and person != _glancing:
			_pending.rows.append(_batches.near_count)
		else:
			_pose_walker(person, pose, person.stride_phase, person.gait, space,
					not person.reaction and person.eye_distance_sq < SOLE_EXIT * SOLE_EXIT)
		if person.reaction:
			person.reaction.pose(_batches, global_transform * pose, space, pose, person.eye_distance_sq)
		elif person.attention:
			person.attention.pose(_batches, person)
		person.camera_fade = -1.
		if check_view and person.eye_distance_sq < 9.0 and not person.attention and not person.reaction:
			person.camera_fade = camera_fade.call(person, eye, pose, _batches)
		_batches.draw(person, pose, person.stride_phase, person.gait, true, true)
	if not _pending:
		_batches.finish()


func near_count() -> int:
	return _batches.near_count


func _pose_walker(person: Walker, pose: Transform3D, phase: float, gait: float,
		space: PhysicsDirectSpaceState3D, check_floor: bool) -> void:
	var row := _batches.near_count
	var left_ankle: Vector3
	var right_ankle: Vector3
	var shoe_pitch := Vector2.ZERO
	var seed := sin(person.phase)
	var rest := 1.0 - gait
	var effort := person.effort
	var loaded := person.look == Cast.Look.MARKET
	var courier := person.look == Cast.Look.COURIER
	var crew := person.look == Cast.Look.CREW
	var step_scale := gait * (WALK_STRIDES[person.look] / STRIDE)
	var walking := person.arm_drive
	var clock := _pose_clock * (1.0 + .086 * seed) + person.phase
	var breath := sin(clock * 1.62)
	var settle := sin(clock * .591 + person.phase)
	settle *= 1.42 - .42 * settle * settle
	var gesture := _idle_beat(person.activity, clock) if person.idle else 0.0
	# Left heel strike is phase zero. The weight crosses towards -X as
	# support passes to that leg, with the opposite side of the pelvis lower.
	var sn := sin(phase)
	var cs := cos(phase)
	var support := .22 * cs - .976 * sn
	var reach := .96 * cs + .28 * sn
	var sway := support * gait
	var weight_shift := (.029 + .004*seed) * sway + (.041*settle + .009*seed) * rest
	if loaded:
		weight_shift += .010 + .004*sway
	elif courier:
		weight_shift -= .006*sway + .007*rest
	elif crew:
		weight_shift += .011*rest
	if person.seated:
		weight_shift *= .26
	var hip_rotation := Quaternion.from_euler(Vector3(0, -.088*reach*gait + .063*seed*rest,
			.040*sway + .049*settle*rest))
	var hip_axis := hip_rotation * Vector3(.090, 0, 0)
	var bounce := cos(phase * 2.0 - .47)
	var hip_y := lerpf(.897, .878 - (.015 + .004*effort)*bounce, gait)
	var hip_z := .006 - .016*gait
	var stance := (.056 + .024*seed) * rest
	if rest > 0.0 and not person.idle:
		# Finish on the current leading foot even when braking mid-cycle.
		stance *= clampf(2.2 * reach, -1., 1.)
	var width := .081 + .034*rest + (.011 if crew else -.009 if courier else 0.)
	var toe_out := .056 + .058*rest + .018*seed
	var toe_x := sin(toe_out)
	var toe_z := cos(toe_out)
	var clearance := (.86 + .24*effort)*step_scale
	# Blend into the route height before dropping the two ground rays
	# and transparent sole cards. Keep the same heel roll at every range.
	var support_weight := 1. - smoothstep(SOLE_FADE*SOLE_FADE, SOLE_EXIT*SOLE_EXIT, person.eye_distance_sq)
	for i in 2:
		var side := float(i * 2 - 1)
		var cycle := fposmod(phase / TAU + 0.5 * i, 1.0)
		var sample := _foot_sample(cycle)
		var height := sample.y * clearance
		if rest > 0.0:
			height += .14 * rest * gait * maxf(0., -side*support)
		var at := Vector3(side*width, .105 + height, .018 + sample.x*step_scale + side*stance)
		var pitch := sample.z * gait
		shoe_pitch[i] = pitch
		# Roll the ankle about the fixed heel or toe, including the fore-aft
		# arc. This keeps the leading leg inside reach at heel strike.
		if pitch != 0.:
			var contact := .09 if pitch > 0.0 else -.17
			var tilt := sin(pitch)
			var lift := 1.0 - cos(pitch)
			at.y += contact * tilt - .100 * lift
			var advance := .100 * tilt + contact * lift
			at.x -= side * toe_x * advance
			at.z += toe_z * advance
		if person.table_height > 0.0:
			# Tuck the shoes in between the chair legs and the pedestal.
			at.z = -.225 + .009 * side + .006 * seed
			at.x = .089 * side
		elif person.seated:
			at.z -= .365
		if check_floor:
			var sole := pose * Vector3(at.x, 0.0, at.z - .046 + pitch * .11)
			var floor_hit := _support(space, sole)
			if not floor_hit.is_empty():
				at.y += support_weight * clampf((floor_hit.position.y - sole.y) / person.scale, -.33, .26)
				_batches.shoe_contact(floor_hit.position, floor_hit.normal, pose.basis.z, person.scale, height, support_weight)
		if i == 0:
			left_ankle = at
		else:
			right_ankle = at
		var span := Vector2(weight_shift + side*hip_axis.x - at.x, hip_z + side*hip_axis.z - at.z)
		hip_y = minf(hip_y, at.y - side*hip_axis.y + sqrt(maxf(0., .803*.803 - span.length_squared())))
	if person.seated:
		hip_y = person.seat_height + .078
	var pelvis := Vector3(weight_shift, hip_y, hip_z)
	var chest := pelvis + hip_rotation * (CHEST_REST - HIP_REST)
	chest.y += .004 * breath
	# Let the ribcage follow a step a fraction later than the hips. Carrying
	# the basket loads one shoulder and restrains the turn of the chest.
	var counter := (.078 if loaded else .108 + .020*effort) * (.90*cs + .43*sn) * walking
	counter += (.084*seed - .051*settle + .061*gesture) * rest
	counter += person.torso_turn
	var lean := -.024 - (.032 + .036*effort) * gait + .008*breath
	lean += .092 * (walking - gait)
	if person.seated:
		lean -= .094
	elif loaded:
		lean -= .041
	elif courier:
		lean -= .046*gait
	elif crew:
		lean += .024*gait
	elif person.look == Cast.Look.RUNNER:
		lean -= .054*gait
	elif person.look == Cast.Look.MARINER:
		lean -= .033
	elif person.look == Cast.Look.SKATER:
		lean -= .039
		counter += .078*rest
	elif person.look == Cast.Look.VISITOR:
		lean += .046
	var roll := .031 * sway + .067 * settle * rest - (.034 if loaded else 0.)
	var chest_rotation := Quaternion.from_euler(Vector3(lean, counter, -roll))
	var head := chest + chest_rotation * (HEAD_REST - CHEST_REST)
	var look := _head_turn(person, clock, counter, roll, bounce, breath, gesture)
	if person.close_up:
		person.hair_lag = Vector2(.0046*sway + .0013*breath,.0058*bounce*gait+.00095*settle)
	_batches.joint(row, 0, HIP_REST, pelvis, hip_rotation)
	_batches.joint(row, 1, CHEST_REST, chest, chest_rotation)
	_batches.joint(row, 2, HEAD_REST, head, look)
	for i in 2:
		var side := float(i * 2 - 1)
		var mirror := Vector3(side, 1., 1.)
		var hip := pelvis + side * hip_axis
		var ankle := left_ankle if i == 0 else right_ankle
		var knee := Cast.bend(hip, ankle, Vector3(side * (.074 + .08*rest), 0, -1), .407, .397)
		var leg := 7 + i * 3
		_batches.joint(row, leg, HIP*mirror, hip, Quaternion(_thigh_axis*mirror, hip.direction_to(knee)))
		_batches.joint(row, leg+1, KNEE*mirror, knee, Quaternion(_shin_axis*mirror, knee.direction_to(ankle)))
		var foot := Quaternion.from_euler(Vector3(shoe_pitch[i], -side*toe_out, 0))
		_batches.joint(row, leg + 2, ANKLE*mirror, ankle, foot)
		_pose_arm(person, row, side, chest, chest_rotation, head, look, reach, sn, settle, breath, gesture)


## Short glances with a hold between them. The head cancels most of the
## shoulder rotation and follows a raised cup, camera or phone.
func _head_turn(person: Walker, clock: float, counter: float, roll: float,
		bounce: float, breath: float, gesture: float) -> Quaternion:
	var scan := fposmod(clock + person.phase, 10.8)
	var glance := 0.0
	if scan > .90 and scan < 3.08:
		glance = .24 * (smoothstep(.90, 1.36, scan) - smoothstep(2.40, 3.08, scan))
	elif scan > 6.11 and scan < 7.73:
		glance = -.18 * (smoothstep(6.11, 6.46, scan) - smoothstep(7.10, 7.73, scan))
	var yaw := glance + .20*counter
	var pitch := -.022 + .013*breath - .015*bounce*person.gait
	var bank := .20*roll + .021*breath
	if person == _glancing and not person.reaction and not person.idle and not person.attention:
		var t := _time - person.last_glance
		# The eyes lead the turn. Compensate for neck rotation in head space,
		# then return to the path before resuming the ambient glances.
		var acquire := smoothstep(.085, .31, t)
		var follow := acquire * (1.-smoothstep(.42,.79,t))
		yaw -= glance * (acquire - smoothstep(.96,1.35,t))
		yaw = lerpf(yaw, .67*_glance_aim.x, follow)
		pitch = lerpf(pitch, .62*_glance_aim.y, follow)
		if person.close_up:
			var focus := smoothstep(.016,.097,t) * (1.-smoothstep(.37,.54,t))
			var residual := Vector2(yaw-_glance_aim.x, _glance_aim.y-pitch)
			person.eyes = person.eyes.lerp(residual.limit_length(.32), focus)
			person.brow += .18*focus
			person.inner_brow -= .11*focus
			if not _heard_car:
				person.smile += .155*follow
				person.corner += .23*follow*signf(_glance_aim.x)
			person.squint += .175*follow
	elif person.idle:
		if person.close_up:
			# Eyes on a viewfinder, a closed mouth around the cup, or a
			# reading fixation on the phone. Follow the prop's own timing.
			match person.activity:
				2:
					person.purse = lerpf(person.purse, .88, gesture)
					person.smile *= 1.-gesture
					person.eyes.y -= .12*gesture
				4:
					person.squint += .52*gesture
					person.brow -= .33*gesture
					person.eyes *= 1.-.94*gesture
				5:
					person.eyes.x *= .48
					person.inner_brow -= .22
					person.purse -= .26*gesture
		match person.activity:
			2:
				yaw *= 1.0 - gesture
				pitch += .082*gesture
			4:
				yaw *= .52
				pitch += .048*gesture
			5:
				yaw = -.18 + .04*breath
				pitch = -.38 + .043*gesture
			_:
				bank += .052*gesture
				pitch -= .065*gesture
	return Quaternion.from_euler(Vector3(pitch, yaw, -bank))


func _pose_arm(person: Walker, row: int, side: float, chest: Vector3, torso: Quaternion,
		head: Vector3, look: Quaternion, reach: float, sn: float, settle: float,
		breath: float, gesture: float) -> void:
	var right := side > 0.
	var mirror := Vector3(side, 1., 1.)
	var shoulder_rest := SHOULDER * mirror
	var elbow_rest := ELBOW * mirror
	var shoulder := chest + torso * (shoulder_rest - CHEST_REST)
	var basket := person.look == Cast.Look.MARKET and not right
	var courier := person.look == Cast.Look.COURIER
	var crew := person.look == Cast.Look.CREW
	var wide := crew or person.look == Cast.Look.MARKET or person.look == Cast.Look.VISITOR
	var rest := 1.0 - person.arm_drive
	var swing := -side * person.arm_drive * reach
	var amplitude := (.235 + .137*person.effort) * (.79 if wide else 1.09 if courier else 1.0)
	var trailing := .85 * swing - side * .31 * sn * person.arm_drive
	# Subtle scapular travel before the wrist reaches the end of its arc.
	shoulder.y += .005*absf(swing) + (.0028*breath-.003*side*settle)*rest
	shoulder.z += .009*swing
	var flex := (.10 + .062*side + .040*settle) * rest
	var upper := -.093 - amplitude*swing - flex
	var fore := .18 + .083*person.effort - amplitude*trailing + 1.62*flex
	if basket:
		shoulder.y -= .009
		upper = -.076 - .121*swing
		# The loaded basket lags the shoulder and pulls the wrist down.
		fore = -.061 - .052*trailing + .025*sn*person.arm_drive
	elif courier:
		fore += .227 + .059*maxf(0., -trailing)
	elif person.look == Cast.Look.RUNNER:
		upper -= .19 * person.arm_drive
		fore += .62 * person.arm_drive
	elif person.look == Cast.Look.PHOTOGRAPHER:
		fore += .09 + .055*rest
	elif person.look == Cast.Look.SKATER:
		fore += .12
	elif crew:
		fore += .07
	# The elbow leads on the return and the wrist swings in towards the
	# centre as it passes the thigh. Keep space beside wide cargo pockets.
	var spread := (.066 if wide else .045) + .008*side*settle
	var elbow := shoulder + Vector3(side*spread,-.249,.009).rotated(Vector3.RIGHT, upper)
	var inset := .031 if wide else .012
	var hand := elbow + Vector3(side*(inset + .019*minf(0., swing)), -.243, -.035).rotated(Vector3.RIGHT, fore)
	var twist := side * (.15 + .12*trailing + .064*breath)
	var bend := 0.0
	var hint := Vector3(side*.56, -.88, .53)
	if person.seated:
		hand = chest + torso * Vector3(side*.141, -.107, -.295)
		bend = 1.0
	elif courier and right:
		# Keep the messenger's palm on the webbing as the chest twists.
		hand = chest + torso * Vector3(.140, .128 + .007*breath, -.140)
		hint = torso * Vector3(.49, -1., .03)
		twist = -.30
		bend = 1.0
	elif not right and rest > .001 and (crew or person.look == Cast.Look.NIKO):
		# Rest a hand at the hip with the elbow back. Keep the palm just
		# outside the pocket instead of pulling it through the shirt flap.
		var pocket := Vector3(-.243,-.117,-.136) if crew else Vector3(-.212,-.159,-.095)
		hand = hand.lerp(chest + torso * pocket, rest)
		hint = Vector3(-.56, -.59, .98)
		twist -= .28*rest
		bend = rest
	if person.idle and right:
		match person.activity:
			1:
				var accent := chest + torso * Vector3(.182-.044*gesture, -.099+.096*gesture, -.248-.060*gesture)
				if person.look == Cast.Look.NIKO:
					hand = hand.lerp(accent, .70*gesture)
					hint.x = .33
				else:
					hand = accent
				twist = -.37 - .55 * gesture
			2:
				var lower := chest + torso * Vector3(.180, -.014, -.238)
				hand = lower.lerp(head + look * Vector3(.095, -.046, -.175), gesture)
				hand.z -= .066 * gesture * (1.-gesture) * 4.
				# Lead with the elbow as the cup rises. A fixed pole passes
				# through the shoulder-wrist axis at the top of the sip.
				hint = hint.lerp(Vector3(.48, -.72, -.90), gesture)
				twist = -.23
			5:
				hand = chest + torso * Vector3(.119, .073 + .033*gesture, -.281)
				twist = -.34
			_:
				hand = chest + torso * Vector3(.221+.110*gesture, -.077+.159*gesture, -.230-.077*gesture)
				twist = -.32 - .62*gesture
		bend = 1.0
		if person.table_height > 0.0:
			# Lift the cup or phone above the rim before bringing it to
			# the face. An empty hand can gesture above the lap instead.
			if person.prop >= 0:
				hand.y = maxf(hand.y, person.table_height + .142)
			elif person.activity == 1:
				hand = chest + torso * Vector3(.175 + .055*gesture, .135 + .095*gesture, -.236 - .061*gesture)
			else:
				hand = chest + torso * Vector3(.157, -.123 + .023*gesture, -.25 - .014*gesture)
			# Draw back from the tumbler until the hand clears its straw.
			if person.activity != 3:
				var clear := smoothstep(.22, .31, hand.y - person.table_height)
				hand.z = maxf(hand.z, -.18 - .18 * clear)
	if person.activity == 4:
		hand = head + look * Vector3(side*.094, .035, -.143)
		hint = Vector3(side*.87, -.77, .08)
		twist = -side*.29
		bend = 1.0
	if bend > 0.0:
		hand = shoulder + (hand - shoulder).limit_length(.498)
		elbow = elbow.lerp(Cast.bend(shoulder, hand, hint, .256, .248), bend)
	var arm := 5 if right else 3
	_batches.joint(row, arm, shoulder_rest, shoulder, Quaternion(_arm_axis*mirror, shoulder.direction_to(elbow)))
	var direction := elbow.direction_to(hand)
	var forearm := Quaternion(_forearm_axis*mirror, direction)
	if person.close_up:
		forearm = Quaternion(direction, twist) * forearm
	_batches.joint(row, arm+1, elbow_rest, elbow, forearm)
	if right and person.prop >= 0:
		var held := hand + Vector3(-.027, -.033, -.044)
		var angle := Quaternion.IDENTITY
		if person.prop == 0:
			held = held.lerp(hand + look * Vector3(-.077, .053, -.002), gesture)
			angle = angle.slerp(look * Quaternion(Vector3.RIGHT, .42), gesture)
		elif person.prop == 1:
			held = head + look * Vector3(0, .069, -.167)
			angle = look
		else:
			angle = Quaternion(Vector3.RIGHT, -.33)
		_batches.joint(row, 13, Vector3.ZERO, held, angle)


func _bone_segment(row: int, joint_id: int, a: Vector3, b: Vector3, start: Vector3, end: Vector3,
		twist := 0.0) -> void:
	var axis := (end - start).normalized()
	var turn := Quaternion((b - a).normalized(), axis)
	if twist != 0.0:
		turn = Quaternion(axis, twist) * turn
	_batches.joint(row, joint_id, a, start, turn)


static func _shoe_angle(cycle: float) -> float:
	return _foot_sample(cycle).z


func _make_room(person: Walker, at: Vector3, right: Vector3, player: Vector3,
		space: PhysicsDirectSpaceState3D, step_time: float) -> Vector3:
	var relative := at - player
	var gap := Vector2(relative.x, relative.z).length()
	var target := _passing_offset(person, right)
	if gap < 4.25 and absf(relative.y) < 0.92:
		var lateral := relative.dot(right)
		var preferred := signf(lateral) if absf(lateral) > 0.16 else 1.0
		var remaining := maxf(0.0, 1.48 - absf(lateral))
		var player_space := preferred * remaining * (1.0 - smoothstep(1.40, 4.25, gap))
		if absf(player_space) > absf(target):
			target = player_space
	var width := move_toward(person.detour, target, step_time * 4.15)
	if absf(width) < 0.008:
		person.detour = 0.0
		return at
	var candidate := at + right * width
	var obstacle := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.78, candidate + Vector3.UP * 0.78)
	if is_instance_valid(explorer):
		obstacle.exclude = [explorer.get_rid()]
	var floor := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 0.37, candidate - Vector3.UP * 0.33)
	floor.exclude = obstacle.exclude
	var support := space.intersect_ray(floor)
	if support.is_empty() or not space.intersect_ray(obstacle).is_empty():
		person.detour = 0.0
		return at
	person.detour = width
	candidate.y = support.position.y
	return candidate


func _passing_offset(person: Walker, right: Vector3) -> float:
	# All walkers in a meeting use the same lateral axis. This also accommodates
	# a faster walker overtaking as someone approaches in the opposite direction.
	var axis := right
	if axis.x < -0.001 or (absf(axis.x) <= 0.001 and axis.z < 0.0):
		axis = -axis
	var handedness := right.dot(axis)
	var center := 0.0
	var weight := 1.0
	var left := 0.0
	var right_span := 0.0
	for neighbor in _nearby:
		if neighbor == person:
			continue
		var delta := neighbor.at - person.at
		if delta.length_squared() > 10.9 or absf(delta.y) > 0.56:
			continue
		var along := absf(delta.dot(person.heading))
		if not neighbor.idle and neighbor.heading.dot(person.heading) > 0.5 and along > 1.18:
			continue
		var across := delta.dot(axis)
		var clearance := 0.29 * (person.scale * person.width + neighbor.scale * neighbor.width) + 0.047
		if absf(across) > clearance + 0.22:
			continue
		var approach := 1.0 - smoothstep(0.83, 3.25, along)
		approach *= 1.0 - smoothstep(clearance * 0.76, clearance + 0.22, absf(across))
		weight += approach
		center += across * approach
		var preferred := across + 0.38 * (neighbor.heading.cross(Vector3.UP).dot(axis) - handedness)
		var span := approach * clearance * (2.0 if neighbor.idle else 1.0)
		if preferred < -0.005 or (absf(preferred) <= 0.005 and neighbor.index < person.index):
			left += span
		else:
			right_span += span
	var limit := minf(0.88, person.available_lane * 1.74)
	return clampf((center / weight + 0.5 * (left - right_span)) * handedness, -limit, limit)


func _support(space: PhysicsDirectSpaceState3D, sole: Vector3) -> Dictionary:
	_foot_ray.from = sole + Vector3.UP * 0.44
	_foot_ray.to = sole + Vector3.DOWN * 0.52
	var ground := space.intersect_ray(_foot_ray)
	if ground.is_empty() or ground.normal.y < 0.70:
		return {}
	return ground


static func _footfall(phase: float) -> Vector2:
	var sample := _foot_sample(phase)
	return Vector2(sample.x, sample.y)


## Distance, lift and pitch share a normalized phase and a single stance test.
static func _foot_sample(phase: float) -> Vector3:
	var travel := STRIDE * (phase - .5*STANCE)
	if phase < STANCE:
		var support := phase / STANCE
		var pitch := .25*(1.-smoothstep(0., .23, support)) - .53*smoothstep(.67, 1., support)
		return Vector3(travel, 0., pitch)
	var swing := (phase - STANCE) / (1.0 - STANCE)
	# Subtract one stride during swing. Smoothstep leaves ground velocity
	# unchanged at both ends, and the squared arc has no vertical kick.
	var arc := swing * (1.-swing)
	var lift := 1.20 * arc*arc * (1.27-.54*swing)
	return Vector3(travel - STRIDE*smoothstep(0.,1.,swing), lift, -.53+.78*smoothstep(0.,.88,swing))


static func _idle_beat(activity: int, clock: float) -> float:
	if activity == 2:
		var sip := fposmod(clock, 7.8)
		return smoothstep(2.3, 3.27, sip) - smoothstep(4.01, 5.13, sip)
	var t := fposmod(clock, 5.4)
	var accent := smoothstep(.44, .96, t) - smoothstep(1.13, 1.85, t)
	return accent + .62 * (smoothstep(2.31, 2.73, t) - smoothstep(2.87, 3.71, t))
