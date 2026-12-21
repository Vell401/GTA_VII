extends Node3D

const Cast := preload("res://scripts/life/walker_batches.gd")
const Reaction := preload("res://scripts/life/reaction.gd")
const COLORS := [
	Color("#cc5943"), Color("#efb64d"), Color("#279989"), Color("#6287b7"), Color("#efe6ce"),
	Color("#8e639b"), Color("#204b61"), Color("#aaa64e"), Color("#ac3d58"), Color("#5da9bf"),
]
const SKINS := [Color("#ebc3a2"), Color("#cd9c73"), Color("#a36f52"), Color("#805740"), Color("#f0cbb0")]
const HAIR := [Color("#382d2a"), Color("#555043"), Color("#946b45"), Color("#e0c58f")]
const PANTS := [Color("#2b414b"), Color("#5e676a"), Color("#665749"), Color("#a39b85")]
const STANCE := 0.62
const STRIDE := 1.16
const Steps := preload("res://scripts/game/player/footsteps.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const CLOSE_ENTER := 29.0
const CLOSE_EXIT := 34.0
const HIP_REST := Cast.HIP_REST
const CHEST_REST := Cast.CHEST_REST
const HEAD_REST := Cast.HEAD_REST


class Walker extends Cast.Appearance:
	var detailed := false
	var available_lane: float
	var at: Vector3
	var heading: Vector3
	var stride_phase: float
	var last_contact := -1
	var gait: float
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

	# Route walkers supply speed in metres per second. Free walks have
	# already blended the pause into the gait value.
	func submit(point: Vector3, along_route: Vector3, distance: float, pace: float, dist_sq: float,
			nearby: Array[Walker], distant: Cast.Distant, incident: Reaction = null, on_route := true) -> void:
		reaction = incident if incident and incident.active else null
		if reaction and reaction.locked:
			pace = 0.0
		var cycle := phase + distance * TAU / (STRIDE * scale)
		var motion := smoothstep(0.0, .85, pace) if on_route else pace
		var limit := CLOSE_EXIT if detailed else CLOSE_ENTER
		detailed = (dist_sq < limit * limit or reaction != null) and nearby.size() < Cast.POSE_CAPACITY
		if detailed:
			at = point
			heading = along_route
			stride_phase = cycle
			gait = motion
			eye_distance_sq = dist_sq
			nearby.append(self)
		else:
			close_up = false
			detour = 0.0
			draw_distant(distant, transform_at(point, along_route), cycle, motion, dist_sq < 65.0 * 65.0)

	func transform_at(point: Vector3, along_route: Vector3) -> Transform3D:
		var yaw := Basis(Vector3.UP, atan2(-along_route.x, -along_route.z))
		return Transform3D(yaw.scaled_local(Vector3(width, 1.0, 1.0) * scale), point)


var explorer: CharacterBody3D
var _viewer: Node3D
var _controlled := false
var _people: Array[Walker] = []
var _nearby: Array[Walker] = []
var _portraits: Array[Walker] = []
var _batches := Cast.new()
var _time := 0.0
var _frame := 0
var _foot_ray := PhysicsRayQueryParameters3D.new()
var _ignored := RID()


var surface_height: Callable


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
				var variation := posmod(hash([person.phase, person.pause]), 8)
				if variation < 2:
					var dye := person.top
					var complexion := person.skin
					person.wear(Cast.Look.COURIER if variation == 0 else Cast.Look.MARKET)
					if person.hair_style != 0:
						person.top = person.top.lerp(dye, .61)
						person.skin = person.skin.lerp(complexion, .5)
					person.width = lerpf(1.0, person.width, .6)
					person.scale = lerpf(1.02 if variation == 0 else .92, person.scale, .5)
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
	for person in _people:
		if person.reaction:
			person.reaction.release_native()


func _draw_people(step_time: float) -> void:
	var eye := _viewer.global_position if is_instance_valid(_viewer) else explorer.global_position
	var radius := clampf(218.0 + (eye.y - 18.0) * 1.75, 218.0, 395.0)
	_batches.begin()
	_nearby.clear()
	_draw_routes(eye, radius, step_time)
	finish_walkers(eye, step_time)


func _draw_routes(eye: Vector3, radius: float, _step_time: float) -> void:
	for person in _people:
		var clock := _time + person.pause
		var cycle := fposmod(clock, 24.0)
		var has_pause := person.pause >= 10.0 and person.pause <= 16.0
		var hold := clampf(cycle - 10.0, 0.0, 2.0) + floorf(clock / 24.0) * 2.0
		var travel := _time - hold if has_pause else _time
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
		var gait := 0.0 if person.idle else 1.0
		if has_pause:
			gait *= 1.0 - smoothstep(9.55, 10.0, cycle) * (1.0 - smoothstep(12.0, 12.55, cycle))
		person.submit(p, along, travel * person.speed, gait, dist_sq, _nearby, _batches.distant, null, false)


func begin_walkers(delta: float) -> void:
	_time += delta
	_batches.begin()
	_nearby.clear()


func draw_walker(index: int, at: Vector3, heading: Vector3, metres: float, speed: float,
		dist_sq: float, reaction: Reaction = null) -> void:
	_people[index].submit(at, heading, metres, speed, dist_sq, _nearby, _batches.distant, reaction)


## Rank only candidates inside the short range. Keep the existing pose
## order intact for contacts, shoe traces and the crowd avoidance solver.
func _choose_portraits() -> void:
	_portraits.clear()
	for person in _nearby:
		var limit := 64.0 if person.close_up else 36.0
		person.close_up = false
		if person.eye_distance_sq > limit:
			continue
		var slot := _portraits.size()
		while slot > 0 and _portraits[slot - 1].eye_distance_sq > person.eye_distance_sq:
			slot -= 1
		if slot < Cast.CLOSE_LIMIT:
			_portraits.insert(slot, person)
			if _portraits.size() > Cast.CLOSE_LIMIT:
				_portraits.pop_back()
	for person in _portraits:
		person.close_up = true


func finish_walkers(eye: Vector3, step_time: float) -> void:
	_choose_portraits()
	var space := get_world_3d().direct_space_state
	# Each pair of soles queries the same space with the same exclusion.
	var ignored := explorer.get_rid() if is_instance_valid(explorer) else RID()
	if ignored != _ignored:
		_ignored = ignored
		_foot_ray.exclude = [ignored] if ignored.is_valid() else []
	var audible := is_instance_valid(explorer) and explorer.has_method(&"board") and explorer.get("vehicle") == null
	var budget := 3
	for person in _nearby:
		var at := person.at
		if not _controlled and not person.idle and (person.eye_distance_sq < 225.0 or person.detour != 0.0):
			at = _make_room(person, at, person.heading.cross(Vector3.UP), eye, space, step_time)
		var pose := person.transform_at(at, person.heading)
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
			Sounds.nearby(host, host.to_local(to_global(at)), id, Steps.PASSER_DB, 8.0)
			budget -= 1
		person.last_contact = contact
		_pose_walker(person, pose, person.stride_phase, person.gait, space, not person.reaction and person.eye_distance_sq < 625.0)
		if person.reaction:
			person.reaction.pose(_batches, global_transform * pose, space, pose, person.eye_distance_sq)
		_batches.draw(person, pose, person.stride_phase, person.gait, true, true)
	_batches.finish()


func near_count() -> int:
	return _batches.near_count


func _pose_walker(person: Walker, pose: Transform3D, phase: float, gait: float,
		space: PhysicsDirectSpaceState3D, check_floor: bool) -> void:
	var row := _batches.near_count
	var left_ankle: Vector3
	var right_ankle: Vector3
	var shoe_pitch := Vector2.ZERO
	var weight_shift := 0.017 * sin(phase + 0.16) * gait + 0.015 * sin(person.phase) * (1.0 - gait)
	var hip_y := 0.906 - 0.014 * cos(phase * 2.0) * gait
	var breathe := 0.004 * sin(person.phase + _time * 1.8)
	for i in 2:
		var side := float(i * 2 - 1)
		var cycle := fposmod(phase / TAU + 0.5 * i, 1.0)
		var step := _footfall(cycle) * gait
		var rest := side * 0.067 * (1.0 - gait)
		var at := Vector3(side * (0.092 + 0.023 * (1.0 - gait)), 0.105 + step.y, 0.018 + step.x + rest)
		shoe_pitch[i] = _shoe_angle(cycle) * gait
		var pitch := shoe_pitch[i]
		var contact := 0.09 if pitch > 0.0 else -0.17
		at.y += maxf(0.0, contact * sin(pitch) - 0.100 * (1.0 - cos(pitch)))
		if person.seated:
			at.z -= 0.365
		if check_floor:
			var sole := pose * Vector3(at.x, 0.0, at.z - 0.046 + pitch * 0.11)
			var floor_hit := _support(space, sole)
			if not floor_hit.is_empty():
				at.y += clampf((floor_hit.position.y - sole.y) / person.scale, -0.33, 0.26)
				_batches.shoe_contact(floor_hit.position, floor_hit.normal, pose.basis.z, person.scale, step.y)
		if i == 0:
			left_ankle = at
		else:
			right_ankle = at
		# Keep the hip within reach of both planted soles, including the heel roll.
		var horizontal := Vector2(weight_shift + side * 0.09 - at.x, 0.006 - at.z)
		hip_y = minf(hip_y, at.y + sqrt(maxf(0.0, 0.803 * 0.803 - horizontal.length_squared())))
	if person.seated:
		hip_y = 0.478
	var pelvis := Vector3(weight_shift, hip_y, 0.006)
	var hip_rotation := Quaternion(Vector3.UP, -0.067 * sin(phase + 0.6) * gait)
	hip_rotation *= Quaternion(Vector3.FORWARD, 0.035 * sin(phase) * gait + weight_shift * 0.40)
	var chest := pelvis + hip_rotation * (CHEST_REST - HIP_REST) + Vector3.UP * breathe
	var counter := 0.113 * sin(phase + 0.6) * gait
	var chest_rotation := Quaternion(Vector3.UP, counter)
	chest_rotation *= Quaternion(Vector3.RIGHT, -0.046 * gait - (0.070 if person.seated else 0.0))
	chest_rotation *= Quaternion(Vector3.FORWARD, -weight_shift * 0.78)
	var head := chest + chest_rotation * (HEAD_REST - CHEST_REST)
	var glance := 0.14 * sin(_time * 0.71 + person.phase * 1.8)
	var look := Quaternion(Vector3.UP, glance + counter * 0.32)
	var nod := -0.014 * cos(phase * 2.0) * gait
	if person.activity == 5:
		nod -= 0.21
	look *= Quaternion(Vector3.RIGHT, nod)
	_batches.joint(row, 0, HIP_REST, pelvis, hip_rotation)
	_batches.joint(row, 1, CHEST_REST, chest, chest_rotation)
	_batches.joint(row, 2, HEAD_REST, head, look)
	for i in 2:
		var side := float(i * 2 - 1)
		var hip_rest := Vector3(side * 0.09, 0.906, 0.006)
		var knee_rest := Vector3(side * 0.095, 0.50, -0.022)
		var ankle_rest := Vector3(side * 0.09, 0.105, 0.018)
		var hip := pelvis + hip_rotation * (hip_rest - HIP_REST)
		var ankle := left_ankle if i == 0 else right_ankle
		var knee := Cast.bend(hip, ankle, Vector3(side * 0.065, 0, -1), 0.407, 0.397)
		var leg := 7 + i * 3
		_bone_segment(row, leg, hip_rest, knee_rest, hip, knee)
		_bone_segment(row, leg + 1, knee_rest, ankle_rest, knee, ankle)
		_batches.joint(row, leg + 2, ankle_rest, ankle, Quaternion(Vector3.RIGHT, shoe_pitch[i]))
		var shoulder_rest := Vector3(side * 0.193, 1.372, 0.001)
		var elbow_rest := Vector3(side * 0.254, 1.123, 0.010)
		var hand_rest := Vector3(side * 0.286, 0.880, -0.025)
		var shoulder := chest + chest_rotation * (shoulder_rest - CHEST_REST)
		var swing := cos(phase + PI * i + 0.25) * gait
		var carrying := person.look == Cast.Look.MARKET and i == 0
		if carrying:
			swing *= .28
		var upper_angle := -0.072 - 0.43 * swing
		var fore_angle := 0.21 - 0.39 * swing + 0.060 * gait
		if carrying:
			# The loaded basket hangs close to vertical under the hand.
			upper_angle *= .55
			fore_angle *= .34
		elif person.look == Cast.Look.COURIER:
			fore_angle += .23 * gait
		elif person.look == Cast.Look.CREW:
			upper_angle *= .80
		var elbow := shoulder + Basis(Vector3.RIGHT, upper_angle) * (elbow_rest - shoulder_rest)
		var hand := elbow + Basis(Vector3.RIGHT, fore_angle) * (hand_rest - elbow_rest)
		# Bring the relaxed arms closer to the body than the garment modelling pose.
		elbow.x -= side * 0.018
		hand.x -= side * (0.027 + 0.012 * maxf(0.0, -swing))
		if person.look == Cast.Look.CREW or person.look == Cast.Look.MARKET:
			elbow.x += side * .025
			hand.x += side * .037
		if person.seated:
			hand += Vector3(-side * 0.025, 0.11, -0.19)
		var gesture := 0.0
		if person.idle and i == 1:
			gesture = 0.5 + 0.5 * sin(person.phase + _time * (1.45 if person.activity == 2 else 1.05))
			hand = _idle_hand(hand, person.activity, gesture)
		if person.activity == 4:
			hand = head + look * Vector3(side * 0.068, 0.052, -0.145)
		if person.idle or person.seated:
			var reach := hand - shoulder
			hand = shoulder + reach.limit_length(0.498)
			elbow = Cast.bend(shoulder, hand, Vector3(side * 0.53, -0.85, 0.55), 0.256, 0.248)
		var arm := 3 + i * 2
		_bone_segment(row, arm, shoulder_rest, elbow_rest, shoulder, elbow)
		_bone_segment(row, arm + 1, elbow_rest, hand_rest, elbow, hand)
		if i == 1 and person.prop >= 0:
			var held := hand + Vector3(-0.027, -0.033, -0.044)
			var angle := Quaternion.IDENTITY
			if person.prop == 0:
				angle = Quaternion(Vector3.RIGHT, -0.48 * smoothstep(0.60, 0.99, gesture))
			elif person.prop == 1:
				held = head + look * Vector3(0, 0.069, -0.167)
				angle = look
			else:
				angle = Quaternion(Vector3.RIGHT, -0.33)
			_batches.joint(row, 13, Vector3.ZERO, held, angle)


func _bone_segment(row: int, joint_id: int, a: Vector3, b: Vector3, start: Vector3, end: Vector3) -> void:
	var turn := Quaternion((b - a).normalized(), (end - start).normalized())
	_batches.joint(row, joint_id, a, start, turn)


static func _shoe_angle(cycle: float) -> float:
	if cycle < STANCE:
		var support := cycle / STANCE
		return 0.25 * (1.0 - smoothstep(0.0, 0.23, support)) - 0.53 * smoothstep(0.67, 1.0, support)
	var swing := (cycle - STANCE) / (1.0 - STANCE)
	return lerpf(-0.53, 0.25, smoothstep(0.0, 0.88, swing))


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
	var reach := STRIDE * STANCE * 0.5
	if phase < STANCE:
		return Vector2((phase / STANCE * 2.0 - 1.0) * reach, 0.0)
	var swing := (phase - STANCE) / (1.0 - STANCE)
	return Vector2(lerpf(reach, -reach, smoothstep(0.0, 1.0, swing)), 0.080 * sin(swing * PI))


static func _idle_hand(rest: Vector3, activity: int, gesture: float) -> Vector3:
	match activity:
		1:
			return rest + Vector3(-0.02, 0.16 + gesture * 0.035, -0.19)
		2:
			var sip := smoothstep(0.54, 0.94, gesture)
			return rest + Vector3(-0.10 * sip, 0.16 + 0.46 * sip, -0.10 - 0.10 * sip)
		5:
			return rest + Vector3(-0.035, 0.24 + gesture * 0.045, -0.16)
		_:
			return rest + Vector3(0.06 + gesture * 0.05, 0.21 + gesture * 0.11, -0.11 - gesture * 0.14)
