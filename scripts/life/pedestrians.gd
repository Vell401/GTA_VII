extends Node3D

const Paths := preload("res://scripts/life/street_routes.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const COLORS := [
	Color("#b8664c"), Color("#e5be68"), Color("#518f89"), Color("#8391a9"), Color("#dfd9c7"),
	Color("#756286"), Color("#24535c"), Color("#aea46f"), Color("#a35459"), Color("#7299a0"),
]
const SKINS := [Color("#ebc3a2"), Color("#cd9c73"), Color("#a36f52"), Color("#805740"), Color("#f0cbb0")]
const HAIR := [Color("#382d2a"), Color("#555043"), Color("#946b45"), Color("#e0c58f")]
const PANTS := [Color("#2b414b"), Color("#5e676a"), Color("#665749"), Color("#a39b85")]
const STANCE := 0.62
const STRIDE := 1.16
const SHOE_HEIGHT := 0.106
const OUTFIT_CUTS := [Vector3(0.47, 0.53, 0.31), Vector3(0.415, 0.48, 0.265), Vector3(0.49, 0.60, 0.34)]
const SHOES := [Color("#374549"), Color("#9c8066"), Color("#e8e1cb")]


class Walker:
	var path: Curve3D
	var length: float
	var along: float
	var speed: float
	var scale: float
	var phase: float
	var top: Color
	var lower: Color
	var skin: Color
	var hair: Color
	var bag: int
	var idle: bool
	var width: float
	var lane: float
	var detour := 0.0
	var pause: float
	var hair_style: int
	var workwear: bool
	var outfit: int
	var activity: int
	var seated: bool


var explorer: CharacterBody3D
var _people: Array[Walker] = []
var _outfit: MultiMesh
var _limb: MultiMesh
var _hair: MultiMesh
var _face_mesh: MultiMesh
var _foot: MultiMesh
var _hands: MultiMesh
var _time := 0.0
var _frame := 0


func setup(layout: Dictionary, player: CharacterBody3D) -> Dictionary:
	name = "PedestrianLife"
	explorer = player
	var routes := Paths.walking(layout.roads, layout.leisure_routes)
	var rng := RandomNumberGenerator.new()
	rng.seed = 104551
	for route: Dictionary in routes:
		for i in int(route.count):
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
			if person.workwear:
				person.top = [Color("#de9850"), Color("#a5ad6a"), Color("#cfa65b")][i % 3]
				person.lower = Color("#40545b")
				person.outfit = 0
			_people.append(person)
	var head := SphereMesh.new()
	head.radius = 0.5
	head.height = 1.0
	head.radial_segments = 10
	head.rings = 5
	var feet := SphereMesh.new()
	feet.radius = 0.5
	feet.height = 1.0
	feet.radial_segments = 8
	feet.rings = 4
	_outfit = _make_batch(_coat_mesh(), _people.size() * 2, "CoatsAndBags", true)
	_limb = _make_batch(_limb_mesh(), _people.size() * 9, "Limbs")
	_face_mesh = _make_batch(head, _people.size() * 10, "HeadsAndHair")
	_hair = _make_batch(_scalp_mesh(), _people.size(), "Hair")
	_foot = _make_batch(feet, _people.size() * 2, "Shoes")
	_hands = _make_batch(head.duplicate(), _people.size() * 3, "HandsAndAccessories")
	_draw_people(0.0)
	return {"walkers": _people.size(), "routes": routes.size(), "outfits": COLORS.size()}


func _physics_process(delta: float) -> void:
	_time += delta
	_frame += 1
	if _frame % 2 == 0 and not _people.is_empty():
		_draw_people(delta * 2.0)


func _draw_people(step_time: float) -> void:
	var eye := explorer.global_position
	var radius := clampf(218.0 + (eye.y - 18.0) * 1.75, 218.0, 395.0)
	var people_count := 0
	var torsos := 0
	var faces := 0
	var hands := 0
	var space := get_world_3d().direct_space_state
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
		if Vector2(p.x, p.z).distance_squared_to(Vector2(eye.x, eye.z)) > radius * radius:
			continue
		var before := person.path.sample_baked(maxf(d - 0.7, 0.0))
		var tangent := person.path.sample_baked(minf(d + 0.7, person.length)) - before
		var along := Vector3(tangent.x, 0, tangent.z).normalized()
		if person.lane != 0.0:
			var shifted := p + along.cross(Vector3.UP) * person.lane
			shifted.y += clampf(Terrain.surface_at(shifted.x, shifted.z) - Terrain.surface_at(p.x, p.z), -0.22, 0.22)
			p = shifted
		if mirror:
			along = -along
		if not person.idle and step_time > 0.0:
			p = _make_room(person, p, along.cross(Vector3.UP), eye, space, step_time)
		var direction := atan2(-along.x, -along.z)
		var phase := person.phase + travel * person.speed * TAU / (STRIDE * person.scale)
		var gait := 0.0 if person.idle else 1.0
		if has_pause:
			gait *= 1.0 - smoothstep(9.55, 10.0, cycle) * (1.0 - smoothstep(12.0, 12.55, cycle))
		var bob := 0.005 * sin(_time * 2.0 + person.phase) + gait * 0.015 * sin(phase * 2.0)
		var posture := bob - (0.445 if person.seated else 0.0)
		var pose := Transform3D(Basis(Vector3.UP, direction).scaled_local(Vector3.ONE * person.scale), p)
		var foot_support := Vector2.ZERO
		if p.distance_squared_to(eye) < 625.0:
			for i in 2:
				var local_step := _footfall(fposmod(phase / TAU + 0.5 * i, 1.0)) * gait
				var side := float(i * 2 - 1)
				var foot := Vector3(side * (0.102 + 0.027 * (1.0 - gait)), 0,
					local_step.x + side * 0.082 * (1.0 - gait) - (0.36 if person.seated else 0.0))
				foot_support[i] = _support(space, pose, foot)
			if not person.seated:
				var floor_shift := minf(foot_support.x, foot_support.y)
				pose.origin.y += floor_shift * person.scale
				foot_support -= Vector2.ONE * floor_shift
		var twist := sin(phase) * gait * 0.105
		var torso_pose := pose * Transform3D(Basis(Vector3.UP, twist), Vector3.ZERO)
		var cut: Vector3 = OUTFIT_CUTS[person.outfit]
		cut.x *= person.width
		_piece(_outfit, torsos, torso_pose, Vector3(0, 1.42 - cut.y * 0.5 + posture, 0), cut, person.top)
		_outfit.set_instance_custom_data(torsos, Color(3.0 if person.workwear else float(person.outfit), person.bag, 0, 1))
		torsos += 1
		if person.bag > 0 and not person.workwear:
			var bag_at := Vector3(0, 1.22 + posture, 0.185) if person.bag == 1 else Vector3(0.21, 0.94 + posture, 0.035)
			var bag_size := Vector3(0.29, 0.36, 0.17) if person.bag == 1 else Vector3(0.19, 0.27, 0.22)
			_piece(_outfit, torsos, torso_pose, bag_at, bag_size,
				[Color("#524738"), Color("#3d6261"), Color("#a56d4a")][posmod(int(person.phase * 17.0), 3)])
			_outfit.set_instance_custom_data(torsos, Color(4, 0, 0, 1))
			torsos += 1
		_piece(_hair, people_count, torso_pose, Vector3(0, 1.587 + posture, -0.012), Vector3.ONE, person.hair)
		faces = _head(pose, person, posture, faces, p.distance_squared_to(eye) < 225.0)
		var pelvis := people_count * 9
		_join(_limb, pelvis, pose, Vector3(-0.105, 0.938 + posture, 0.0),
			Vector3(0.105, 0.938 + posture, 0.0), 0.196, person.lower)
		for i in range(2):
			var sign_value := float(i * 2 - 1)
			var X := sign_value * 0.102
			var leg_phase := fposmod((phase + PI * i) / TAU, 1.0)
			var step := _footfall(leg_phase) * gait
			var rest := Vector3(sign_value * 0.027, 0, sign_value * 0.082) * (1.0 - gait)
			var foot_at := Vector3(X, 0.107 + step.y, step.x) + rest
			if person.seated:
				foot_at.z -= 0.36
			foot_at.y += foot_support[i]
			var hip := Vector3(X + 0.021 * (1.0 - gait), 0.91 + posture, 0)
			var knee := _knee(hip, foot_at)
			if person.seated:
				knee = Vector3(foot_at.x, 0.46 + bob, -0.46)
			var arm_x := sign_value * person.width
			var shoulder := Vector3(arm_x * 0.189, 1.36 + posture, -arm_x * 0.19 * twist)
			var elbow := Vector3(arm_x * 0.224, 1.10 + posture, 0.025 - step.x * 0.38 + shoulder.z)
			var hand := Vector3(arm_x * 0.215, 0.89 + posture, -step.x * 0.70 - 0.060 + shoulder.z)
			if person.seated:
				hand += Vector3(0, 0.10, -0.21)
			if person.idle and i == 1:
				var gesture := 0.5 + 0.5 * sin(person.phase + _time * (1.45 if person.activity == 2 else 1.05))
				hand = _idle_hand(hand, person.activity, gesture)
				elbow = _gesture_elbow(shoulder, hand)
			if person.idle and person.activity == 4:
				hand = Vector3(sign_value * 0.072, 1.53 + bob, -0.164)
				elbow = _gesture_elbow(shoulder, hand)
			var limb := pelvis + 1 + i * 4
			_join(_limb, limb, pose, hip, knee, 0.144, person.lower)
			_join(_limb, limb + 1, pose, knee, foot_at, 0.113, person.skin if person.outfit == 1 else person.lower)
			_join(_limb, limb + 2, pose, shoulder, elbow, 0.103, person.top)
			_join(_limb, limb + 3, pose, elbow, hand, 0.075, person.top if person.outfit == 2 else person.skin)
			_piece(_hands, hands, pose, hand + (hand - elbow).normalized() * 0.039,
				Vector3(0.074, 0.086, 0.063), person.skin)
			hands += 1
			if person.idle and i == 1 and person.activity == 2:
				_piece(_hands, hands, pose, hand + Vector3(0.003, 0.026, -0.054),
					Vector3(0.073, 0.13, 0.071), Color("#ddcdab"))
				hands += 1
			if person.idle and i == 1 and person.activity == 4:
				_piece(_hands, hands, pose, Vector3(0, 1.568 + bob, -0.201),
					Vector3(0.153, 0.075, 0.109), Color("#263b42"))
				hands += 1
			if person.idle and i == 1 and person.activity == 5:
				_piece(_hands, hands, pose, hand + Vector3(0, 0.032, -0.047),
					Vector3(0.069, 0.116, 0.029), Color("#263b42"))
				hands += 1
			_piece(_foot, people_count * 2 + i, pose, foot_at - Vector3(0, 0.054, 0.044),
					Vector3(0.131, SHOE_HEIGHT, 0.248), SHOES[person.outfit])
		people_count += 1
	_outfit.visible_instance_count = torsos
	_limb.visible_instance_count = people_count * 9
	_face_mesh.visible_instance_count = faces
	_hair.visible_instance_count = people_count
	_foot.visible_instance_count = people_count * 2
	_hands.visible_instance_count = hands


func _make_room(person: Walker, at: Vector3, right: Vector3, player: Vector3,
		space: PhysicsDirectSpaceState3D, step_time: float) -> Vector3:
	var relative := at - player
	var gap := Vector2(relative.x, relative.z).length()
	var target := 0.0
	if gap < 4.25 and absf(relative.y) < 0.92:
		var lateral := relative.dot(right)
		var preferred := signf(lateral) if absf(lateral) > 0.16 else 1.0
		var remaining := maxf(0.0, 1.48 - absf(lateral))
		target = preferred * remaining * (1.0 - smoothstep(1.40, 4.25, gap))
	var width := move_toward(person.detour, target, step_time * 4.15)
	if absf(width) < 0.008:
		person.detour = 0.0
		return at
	var candidate := at + right * width
	var obstacle := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.78, candidate + Vector3.UP * 0.78)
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


func _support(space: PhysicsDirectSpaceState3D, pose: Transform3D, foot: Vector3) -> float:
	var sole := pose * Vector3(foot.x, 0.0, foot.z - 0.044)
	var query := PhysicsRayQueryParameters3D.create(sole + Vector3.UP * 0.44, sole + Vector3.DOWN * 0.52)
	query.exclude = [explorer.get_rid()]
	var ground := space.intersect_ray(query)
	if ground.is_empty() or ground.normal.y < 0.70:
		return 0.0
	var error := float(ground.position.y) - sole.y
	return clampf(error / pose.basis.y.length(), -0.33, 0.26)


static func _footfall(phase: float) -> Vector2:
	var reach := STRIDE * STANCE * 0.5
	if phase < STANCE:
		return Vector2((phase / STANCE * 2.0 - 1.0) * reach, 0.0)
	var swing := (phase - STANCE) / (1.0 - STANCE)
	return Vector2(lerpf(reach, -reach, smoothstep(0.0, 1.0, swing)), 0.080 * sin(swing * PI))


static func _knee(hip: Vector3, ankle: Vector3) -> Vector3:
	var reach := ankle - hip
	var along := reach.normalized()
	var forward := Vector3(0, -along.z, along.y)
	var bend := minf(0.152, sqrt(maxf(0.0, 0.413 * 0.413 - reach.length_squared() * 0.25)))
	return (hip + ankle) * 0.5 + forward * bend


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


static func _gesture_elbow(shoulder: Vector3, wrist: Vector3) -> Vector3:
	var along := wrist - shoulder
	var down := Vector3(0.30, -0.88, 0.31)
	var axis := along.normalized()
	var bend := (down - axis * down.dot(axis)).normalized()
	var radius := sqrt(maxf(0.0, 0.236 * 0.236 - along.length_squared() * 0.25))
	return (shoulder + wrist) * 0.5 + bend * radius


func _head(pose: Transform3D, person: Walker, bob: float, first: int, detailed: bool) -> int:
	_piece(_face_mesh, first, pose, Vector3(0, 1.587 + bob, -0.012), Vector3(0.218, 0.267, 0.206), person.skin)
	_piece(_face_mesh, first + 1, pose, Vector3(0, 1.443 + bob, 0.008), Vector3(0.125, 0.162, 0.133), person.skin)
	var next := first + 2
	if person.workwear:
		_piece(_face_mesh, next, pose, Vector3(0, 1.706 + bob, 0), Vector3(0.254, 0.118, 0.268),
			Color("#e3bb62"))
		_piece(_face_mesh, next + 1, pose, Vector3(0, 1.67 + bob, -0.035), Vector3(0.267, 0.041, 0.30),
			Color("#f2c878"))
		next += 2
	elif person.hair_style in [1, 3]:
		var hair_size := Vector3(0.216, 0.20, 0.106) if person.hair_style == 1 else Vector3(0.11, 0.24, 0.13)
		_piece(_face_mesh, next, pose, Vector3(0, 1.58 + bob, 0.089), hair_size, person.hair)
		next += 1
	if person.hair_style == 2 and not person.workwear:
		_piece(_face_mesh, next, pose, Vector3(-0.038, 1.70 + bob, 0.046),
			Vector3(0.21, 0.112, 0.209), person.hair.lightened(0.08))
		next += 1
	if detailed:
		_piece(_face_mesh, next, pose, Vector3(0, 1.586 + bob, -0.114),
			Vector3(0.054, 0.060, 0.057), person.skin)
		next += 1
		_piece(_face_mesh, next, pose, Vector3(0, 1.552 + bob, -0.105),
			Vector3(0.063, 0.009, 0.012), person.skin.darkened(0.31))
		next += 1
		for x: float in [-0.047, 0.047]:
			_piece(_face_mesh, next, pose, Vector3(signf(x) * 0.103, 1.59 + bob, 0.002),
				Vector3(0.036, 0.055, 0.034), person.skin)
			next += 1
			_piece(_face_mesh, next, pose, Vector3(x, 1.618 + bob, -0.103),
				Vector3(0.031, 0.017, 0.019), person.hair.darkened(0.38))
			next += 1
	return next


func _make_batch(mesh: Mesh, capacity: int, title: String, patterned := false) -> MultiMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.84
	var batch := MultiMesh.new()
	batch.mesh = mesh
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = patterned
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-2400, -4, -1820), Vector3(4850, 390, 3500))
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	if patterned:
		var fabric := ShaderMaterial.new()
		fabric.shader = preload("res://scripts/life/garment.gdshader")
		node.material_override = fabric
	else:
		node.material_override = material
	add_child(node)
	return batch


# Each segment tapers towards the wrist or ankle; the thicker proximal end
# overlaps the preceding joint during a bend. Dimensions match _join().
static func _limb_mesh() -> ArrayMesh:
	var profile := [Vector2(-1.5, 0.09), Vector2(-1.34, 0.41), Vector2(-0.88, 0.53),
		Vector2(-0.26, 0.51), Vector2(0.48, 0.43), Vector2(1.16, 0.34), Vector2(1.45, 0.27), Vector2(1.5, 0.08)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size() - 1):
		for facet in 12:
			for uv: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
					Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var slice: Vector2 = profile[row + uv.y]
				var angle := TAU * (facet + uv.x) / 12.0
				tool.set_normal(Vector3(cos(angle), 0.12 * slice.x, sin(angle)).normalized())
				tool.add_vertex(Vector3(cos(angle) * slice.y, slice.x, sin(angle) * slice.y * 0.93))
	return tool.commit()


static func _scalp_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 5:
		for facet in 16:
			for uv: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
					Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var angle := TAU * (facet + uv.x) / 16.0
				var front := -sin(angle)
				var hairline := lerpf(1.98, 1.04, smoothstep(-0.80, 0.83, front))
				hairline += 0.13 * cos(angle * 3.0 + 0.65)
				var pitch := lerpf(hairline, 0.006, (row + uv.y) / 5.0)
				var n := Vector3(cos(angle) * sin(pitch), cos(pitch), sin(angle) * sin(pitch))
				tool.set_normal(n)
				tool.add_vertex(n * Vector3(0.116, 0.148, 0.113) + Vector3(0, 0.005, 0.002))
	return tool.commit()


static func _coat_mesh() -> ArrayMesh:
	var rings := [
		Vector3(0.39, -0.5, 0.37), Vector3(0.435, -0.38, 0.44), Vector3(0.37, -0.12, 0.43),
		Vector3(0.46, 0.20, 0.49), Vector3(0.47, 0.35, 0.41), Vector3(0.25, 0.47, 0.29), Vector3(0.18, 0.5, 0.235),
	]
	var coat := SurfaceTool.new()
	coat.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(1, rings.size()):
		for facet in 10:
			var angle := float(facet) * TAU / 10.0
			var next := float(facet + 1) * TAU / 10.0
			var low: Vector3 = rings[ring - 1]
			var high: Vector3 = rings[ring]
			var a := Vector3(low.x * cos(angle), low.y, low.z * sin(angle))
			var b := Vector3(low.x * cos(next), low.y, low.z * sin(next))
			var c := Vector3(high.x * cos(next), high.y, high.z * sin(next))
			var d := Vector3(high.x * cos(angle), high.y, high.z * sin(angle))
			for point in [a, b, d, d, b, c]:
				coat.add_vertex(point)
			if ring == 1:
				for point in [Vector3(0, low.y, 0), b, a]:
					coat.add_vertex(point)
			elif ring == rings.size() - 1:
				for point in [Vector3(0, high.y, 0), d, c]:
					coat.add_vertex(point)
	coat.generate_normals()
	return coat.commit()


static func _piece(batch: MultiMesh, index: int, pose: Transform3D, p: Vector3, size: Vector3, color: Color) -> void:
	batch.set_instance_transform(index, pose * Transform3D(Basis.IDENTITY.scaled_local(size), p))
	batch.set_instance_color(index, color)


static func _join(batch: MultiMesh, index: int, pose: Transform3D, a: Vector3, b: Vector3,
		diameter: float, color: Color) -> void:
	var length := a.distance_to(b)
	var rot := Quaternion(Vector3.UP, (b - a).normalized())
	var basis := Basis(rot).scaled_local(Vector3(diameter, (length + diameter * 0.83) / 3.0, diameter))
	batch.set_instance_transform(index, pose * Transform3D(basis, (a + b) * 0.5))
	batch.set_instance_color(index, color)
