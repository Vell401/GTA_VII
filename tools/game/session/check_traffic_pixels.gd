extends SceneTree

## GPU regression. Run with --script res://tools/game/session/check_traffic_pixels.gd
## on Forward+ or Compatibility. A fixed subviewport isolates the readback from
## window size and scaling. Advance the real traffic batches once per image.
const Motion := preload("res://scripts/mobility/city_motion.gd")
const Actor := Motion.Actor
const SIZE := Vector2i(960, 540)
const WARMUP := 12
const STREET_RANGE := 245.0
const RETURN_POINT := Vector3(0, 0, -24)

var _view: SubViewport
var _camera: Camera3D
var _motion: Motion
var _other := Actor.new()
var _car := Actor.new()
var _errors: Array[String] = []
var _cases := {}
var _where := ""


func _initialize() -> void:
	_run.call_deferred()


func _error(reason: String) -> void:
	if _errors.size() < 8:
		var message := _where + " " + reason
		_errors.append(message)
		push_error(message)


func _setup() -> void:
	_view = SubViewport.new()
	_view.world_3d = World3D.new()
	_view.size = SIZE
	_view.use_taa = RenderingServer.get_current_rendering_method() == "forward_plus"
	_view.msaa_3d = Viewport.MSAA_2X
	_view.use_occlusion_culling = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_camera = Camera3D.new()
	_view.add_child(_camera)
	_camera.fov = 62.0
	_camera.near = .05
	_camera.far = 7000.0
	_camera.position = Vector3(0, 1.8, 0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .54
	_camera.environment = env

	_motion = Motion.new()
	_view.add_child(_motion)
	_motion._camera = _camera
	_motion._fleet = Motion.Fleet.new()
	_motion.add_child(_motion._fleet)
	var path := Actor.Course.new({"mode": "car", "loop": false, "signals": [],
			"points": PackedVector3Array([Vector3(-100, 0, 0), Vector3(100, 0, 0)]),
			"stops": PackedFloat32Array()})
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Reserve the earlier actor first, but admit it after the tracked car.
	for actor: Actor in [_other, _car]:
		actor.vehicle_size("mistral")
		actor.configure(path, rng, 0, 1, false)
		actor.number = _motion.actors.size()
		actor.forward = Vector3.RIGHT
		_motion.actors.append(actor)
		_motion._fleet.reserve(actor)
		_motion._fleet._paint[actor] = Color(.03, .07, .16) if actor == _car else Color(.6, .04, .02)
	_other.at = Vector3(-7, 0, -23)
	_car.active = true
	_car.at = Vector3(0, 0, -30)


func _wall() -> void:
	# The panel and the occluder end on the same vertical line at x = 0.
	var wall := MeshInstance3D.new()
	var panel := QuadMesh.new()
	panel.size = Vector2(30, 26)
	wall.mesh = panel
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall.material_override = mat
	wall.position = Vector3(-15, 1, -10)
	_view.add_child(wall)
	var occluder := OccluderInstance3D.new()
	var quad := QuadOccluder3D.new()
	quad.size = panel.size
	occluder.occluder = quad
	wall.add_child(occluder)


func _frame() -> void:
	_motion._view()
	_motion._draw(1.0 / 60.0)
	await RenderingServer.frame_post_draw


func _position(kind: String, i: int) -> bool:
	_other.active = false
	_camera.position.z = 0.0
	match kind:
		"slots":
			_other.active = i % 4 < 2
			_car.at = Vector3(4, 0, -26)
		"swap":
			# Admit the neighbour first. Retiring it compacts the tracked
			# body into slot zero one frame before crossing the LOD band.
			_other.active = i < 5
			_car.active = i > 0
			_car.at = Vector3(4, 0, -66 if i >= 6 and i < 10 else -26)
			return _car.active
		"lod":
			_car.at = Vector3(0, 0, -_car.half_length * (21.0 + 1.6 * sin(i * .27)))
		"limit":
			_car.at = Vector3(0, 0, -STREET_RANGE)
			_camera.position.z = .12 if i % 2 else -.12
		"margin":
			# Leave the retained band, then approach from outside. Admission
			# starts as the nose crosses the limit, before the centre does.
			var enter := STREET_RANGE + _car.half_length
			var leave := enter + Motion.RANGE_MARGIN
			var step := floori(i / 3.0)
			_car.at.z = -[leave - .5, leave + .5, enter + .5, enter - .5][step]
			return step == 0 or step == 3
		"return":
			_car.at = RETURN_POINT
			if i % 3 == 0:
				_car.at.x = -400.0
				return false
		"wall":
			_car.at = Vector3(-7.0 + i * .16, 0, -20)
	return true


func _check_slot(expected: bool, slot: int) -> void:
	var group := _motion._fleet._models.get(_car.id) as Motion.Fleet.Model
	if not group or not group.body:
		_error("Missing car model")
		return
	var batch := group.body if _car.detailed else group.distant
	var mesh := batch.mesh
	var count := group.body.mesh.visible_instance_count + group.distant.mesh.visible_instance_count
	if _car.presented != expected or count != int(expected) + int(_other.active):
		_error("Wrong number of submitted cars or incorrect range state")
	if not expected:
		return
	if mesh.visible_instance_count <= slot or batch.actors.find(_car) != slot:
		_error("Tracked car lost its slot")
		return
	var pose := mesh.get_instance_transform(slot)
	if not pose.is_equal_approx(Transform3D(Basis.looking_at(_car.forward), _car.at)):
		_error("Wrong car in the tracked slot")
	if absf(mesh.get_instance_custom_data(slot).r - _motion._fleet._paint[_car].r) > .01:
		_error("Wrong paint in the tracked slot")
	if not mesh.custom_aabb.grow(.02).encloses(pose * mesh.mesh.get_aabb()):
		_error("Car outside the submitted AABB")


func _footprint(at: Vector3) -> Rect2i:
	# The actor is broadside throughout. Project the expected silhouette
	# independently of the submitted transform, even on a missing frame.
	var corner := _camera.unproject_position(at + Vector3(-_car.half_length, _car.height, 0))
	var end := _camera.unproject_position(at + Vector3.RIGHT * _car.half_length)
	return Rect2i(Vector2i(corner.floor()), Vector2i(end.ceil() - corner.floor()))


func _pixels(image: Image, region: Rect2i) -> int:
	# A newly visible car can be only a few pixels high. Count blended
	# samples with at least 10% contrast against the white background.
	var count := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if image.get_pixel(x, y).get_luminance() < .90:
				count += 1
	return count


func _sample(kind: String, frames: int) -> void:
	var visible := 0
	var hidden := 0
	var switches := 0
	var minimum := SIZE.x * SIZE.y
	for i in frames:
		_where = "%s[%d]" % [kind, i]
		var expected := _position(kind, i)
		var detailed := _car.detailed
		await _frame()
		_check_slot(expected, 1 if kind == "swap" and _other.active else 0)
		if kind == "swap" and expected and _car.detailed != (i < 6 or i >= 10):
			_error("Wrong LOD after slot compaction")
		switches += int(_car.detailed != detailed)
		var image := _view.get_texture().get_image()
		if not image or image.get_size() != SIZE:
			_error("Invalid subviewport readback")
			return
		var at := RETURN_POINT if kind == "return" else _car.at
		var rect := _footprint(at)
		if kind == "wall":
			# Allow a few pixels for the antialiased edge. Check the hidden
			# side even while the nose is already visible on the right.
			var edge := roundi(SIZE.x * .5)
			var behind := rect.intersection(Rect2i(0, 0, edge - 3, SIZE.y))
			if behind.has_area() and _pixels(image, behind) > 0:
				_error("Car visible through the wall")
			var clear := rect.intersection(Rect2i(edge, 0, edge, SIZE.y))
			if clear.size.x < rect.size.x * .2:
				hidden += 1
				continue
			rect = clear
		var pixels := _pixels(image, rect)
		# Reject a lone wheel or a TAA remnant. The projected car occupies
		# most of this rectangle, even at the street visibility limit.
		var fraction := .18 if rect.size.y <= 4 else .25
		var threshold := maxi(2, floori(rect.get_area() * fraction))
		if expected:
			visible += 1
			minimum = mini(minimum, pixels)
			if pixels < threshold:
				_error("Missing car, %d foreground pixels, expected >= %d" % [pixels, threshold])
		elif pixels >= threshold:
			_error("Retired car still visible")
	if not visible or (kind == "lod" and switches < 4) or (kind == "wall" and not hidden):
		_error("Scenario did not cover the expected transitions")
	_cases[kind] = {"frames": frames, "visible": visible, "min_pixels": minimum, "lod_switches": switches}


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("TRAFFIC_PIXELS_CHECK requires a GPU renderer")
		quit(1)
		return
	_setup()
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	if not _view.use_occlusion_culling or (forward and not _view.use_taa):
		_error("Requested visibility settings unavailable")
	for i in WARMUP:
		await _frame()
	await _sample("near", 12)
	await _sample("slots", 48)
	await _sample("lod", 60)
	await _sample("limit", 30)
	await _sample("margin", 12)
	await _sample("return", 18)
	await _sample("swap", 14)
	_wall()
	await _sample("wall", 75)
	print("TRAFFIC_PIXELS_CHECK ", JSON.stringify({"gpu": RenderingServer.get_video_adapter_name(),
			"renderer": RenderingServer.get_current_rendering_method(), "size": str(_view.size),
			"taa": _view.use_taa, "occlusion": _view.use_occlusion_culling, "warmup": WARMUP,
			"cases": _cases, "errors": _errors}))
	_view.free()
	quit(0 if _errors.is_empty() else 1)
