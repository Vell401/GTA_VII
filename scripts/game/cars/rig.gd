extends RefCounted

signal assembled

const Parked := preload("res://tools/city_editor/parked_vehicle.gd")
const Catalogue := preload("res://scripts/vehicles/vehicle_catalog.gd")
const Trim := preload("res://scripts/vehicles/coachwork.gdshader")
const Driving := preload("res://scripts/game/cars/driving.gdshader")
const Motion := preload("res://scripts/game/vehicle_motion.gd")

var camera: Dictionary
var entries: Array[Vector3] = []
var aisle: Array[Vector3] = []
var wheels: Array[MeshInstance3D] = []
var visuals: Node3D
var hub: Vector3
var half_size: Vector3
var _hull := CollisionShape3D.new()
var _parked: Array[CollisionShape3D] = []
var door: Motion
var _ramp: CollisionShape3D
var _leaf: CollisionShape3D
var _owner: RigidBody3D
var _model: Dictionary
var proxy: MeshInstance3D
# Direct consumers (lamps, cargo and the seated driver) may access a car
# between camera updates. The same assembly path handles those requests.
var _body: MeshInstance3D:
	get:
		if not _body:
			restore()
		return _body
var _sprung: Node3D:
	get:
		if not _sprung:
			restore()
		return _sprung
var _bump_stop: Vector3
var _seat: Vector3
var _driven := false
var _trim := -1
var _glass := -1
var _paint := -1
var _moving: ShaderMaterial:
	get:
		if not _moving:
			restore()
		return _moving
var _lining := ShaderMaterial.new()
# Collision nodes retain their own transforms and disabled flags.
# The convex points depend only on an immutable catalogue specification.
static var _hulls: Dictionary[String, ConvexPolygonShape3D] = {}
static var _hubs: Dictionary[String, Vector3] = {}
static var _clear: StandardMaterial3D


func _init(car: RigidBody3D, model: Dictionary, parked := false) -> void:
	for i in model.body.get_surface_count():
		var material := model.body.surface_get_material(i) as ShaderMaterial
		if material.shader == Trim:
			_trim = i
		if material.shader == preload("res://scripts/vehicles/enamel.gdshader"):
			_paint = i
		if material.shader == preload("res://scripts/vehicles/cabin_glass.gdshader") or \
				material.shader == preload("res://scripts/vehicles/open_windscreen.gdshader"):
			_glass = i
	hub = _wheel_hub(model)
	if parked and not model.has("parts"):
		_owner = car
		_model = model
		proxy = Parked.add_distance(car, model)
	else:
		_assemble(car, model)
	var height: float = model.height
	var length: float = model.length
	var side := .5 * float(model.width) + .76
	var eye := hub + Vector3(0, .30, .35)
	if model.id == "salt_flat":
		eye.y -= .044
	elif model.id in ["arcflash", "corona", "meridian_gt"]:
		eye.y -= .022
	match model.id:
		"mesa_suntrail":
			_bind_coach(car)
			eye = car.find_child("DriverSeat", true, false).position + Vector3(0, .68, 0)
		"baylink_shuttle":
			eye.y = 1.59
			entries.append(Vector3(side, 0, -2.96))
			entries.append(Vector3(side, 0, .93))
		_:
			entries.append(Vector3(-side, 0, eye.z))
			entries.append(Vector3(side, 0, eye.z))
	# All parts of the furnished vehicle share a parent. Its wheels were
	# reparented to the car above and the parked colliders stay with the hull.
	if not proxy:
		_sprung = _body.get_parent_node_3d() if door else _body
	_bump_stop = model.get("wheel_travel", Vector3.ONE * (model.radius * .27))
	_bump_stop += Vector3.ONE * model.radius
	_seat = eye
	camera = {
		"eye": eye,
		"target": Vector3(0, height * .60, -.08 * length),
		"distance": 3.65 + length * .63,
		"height": 1.22 + height * .96,
	}
	if door:
		# Include the long rear overhang and keep the bumper above the HUD.
		camera.distance += 1.7
		camera.target.z = 0.0
	_add_hull(car, model)


func _assemble(car: RigidBody3D, model: Dictionary) -> void:
	# Only the body and wheels can be sampled between physics ticks. The
	# hull and the coach's walkable cabin stay in the physics hierarchy.
	var parent: Node3D = car
	if not model.has("parts"):
		visuals = Node3D.new()
		visuals.name = "BodyAndWheels"
		car.add_child(visuals)
		parent = visuals
	Catalogue.instantiate_model(parent, model)
	for mesh: MeshInstance3D in parent.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == model.body:
			_body = mesh
		elif mesh.mesh == model.wheel:
			if mesh.get_parent() != parent:
				mesh.owner = null
				mesh.reparent(parent, false)
			mesh.position = model.wheel_positions[wheels.size()]
			wheels.append(mesh)
	_moving = ShaderMaterial.new()
	_moving.shader = Driving
	_moving.set_shader_parameter("hub", hub)
	_moving.set_shader_parameter("paint", model.paint.srgb_to_linear())
	_lining.shader = preload("res://scripts/game/cars/lining.gdshader")
	_lining.set_shader_parameter("paint", model.paint.srgb_to_linear())


func restore() -> void:
	if not proxy or visuals:
		return
	_assemble(_owner, _model)
	_sprung = _body
	Parked.bind_near(visuals, proxy, _model)
	if visuals.is_inside_tree():
		visuals.reset_physics_interpolation()
	assembled.emit()


func can_release() -> bool:
	if not proxy or not visuals or _driven:
		return false
	# A live cargo box or a driver owns children of this exact body.
	# Custom lamp surfaces must survive every flash until AUTO returns.
	return _body.get_child_count() == 0 and not _body.get_surface_override_material(_trim) \
			and not proxy.get_surface_override_material(0)


func release() -> void:
	proxy.visibility_range_begin = 0.0
	proxy.visibility_range_begin_margin = 0.0
	wheels.clear()
	visuals.free()
	visuals = null
	_body = null
	_sprung = null
	_moving = null


func _bind_coach(car: RigidBody3D) -> void:
	door = Motion.new(car.find_child("AnimationPlayer", true, false), &"OpenDoor")
	entries.append(car.find_child("EntryOutside", true, false).position)
	var inside: Vector3 = car.find_child("EntryInside", true, false).position
	var seat: Vector3 = car.find_child("DriverSeat", true, false).position
	aisle.append(inside)
	aisle.append(Vector3(0, inside.y, seat.z))
	# The imported static bodies include a ramp, tyres, a furnished floor and
	# a separate door box in hinge space. Transfer all of them to the frozen
	# vehicle in its local frame, before it is placed or rotated in the district.
	for body: StaticBody3D in car.find_children("*", "StaticBody3D", true, false):
		var relative := body.transform
		var parent := body.get_parent_node_3d()
		var leaf := parent.name == &"EntryDoor"
		while parent != car:
			relative = parent.transform * relative
			parent = parent.get_parent_node_3d()
		for shape: CollisionShape3D in body.get_children():
			shape.owner = null
			shape.transform = relative * shape.transform
			shape.reparent(car, false)
			if leaf:
				_leaf = shape
				door.bind(shape, &"EntryDoor")
			elif not is_zero_approx(shape.rotation.z):
				_ramp = shape
			else:
				_parked.append(shape)
		body.free()
	_hull.disabled = true
	door.reset(1.0)


func occupy(active: bool) -> void:
	_driven = active
	_body.set_surface_override_material(_trim, _moving if active else null)
	if door:
		door.target = 0. if active else 1.
		_hull.disabled = not active
		for shape in _parked:
			shape.disabled = active
		_update_ramp()


func move_door(delta: float) -> void:
	door.advance(delta)
	_update_ramp()


func reset_door(occupied: bool) -> void:
	door.reset(0. if occupied else 1.)
	_update_ramp()


func _update_ramp() -> void:
	# The walkable slope must never carry weight during suspension travel.
	_ramp.disabled = not _hull.disabled or door.amount < .99
	# Once flush, the driving hull covers the door. Its separate box would
	# otherwise snag barriers when the side panel is already sliding on them.
	_leaf.disabled = not _hull.disabled and door.amount == 0.


func cockpit(enabled: bool) -> void:
	if not _clear:
		_clear = StandardMaterial3D.new()
		_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_clear.cull_mode = BaseMaterial3D.CULL_DISABLED
		_clear.albedo_color = Color(.46, .71, .78, .032)
		_clear.roughness = .24
	_body.set_surface_override_material(_glass, _clear if enabled else null)
	_body.set_surface_override_material(_paint, _lining if enabled else null)
	_moving.set_shader_parameter("cockpit", enabled)


func _bump_lift() -> float:
	# Let the sprung body meet the bump stops. Leave the rolling contact,
	# wheel spin, rigid hull and the walkable boarding ramp undisturbed.
	if not _driven or (door and (door.amount > 0. or door.target > 0.)):
		return 0.
	var lift := 0.
	for wheel in wheels:
		var stop := _bump_stop.z
		if wheel.position.z < 0.:
			# Axle direction is independent of spin. A turned shoulder
			# reaches the outer lip sooner than the straight tread.
			var turn := smoothstep(0., .174, absf(wheel.basis.x.z))
			stop = lerpf(_bump_stop.x, _bump_stop.y, turn)
		lift = maxf(lift, wheel.position.y - stop)
	return lift


func instruments(steering: float, braking: bool, reverse: bool) -> void:
	if proxy and not visuals:
		return
	# A fresh tick, dismount or teleport supersedes the last visible pose.
	if visuals:
		visuals.transform = Transform3D.IDENTITY
	var lift := _bump_lift()
	if not is_equal_approx(lift, _sprung.position.y):
		_sprung.position.y = lift
		camera.eye = _seat + Vector3.UP * lift
	_moving.set_shader_parameter("turn", -steering * 1.65)
	_moving.set_shader_parameter("braking", braking)
	_moving.set_shader_parameter("reversing", reverse)


func _wheel_hub(spec: Dictionary) -> Vector3:
	# fittings.py places the driver's two hands on the rim. Trim palette
	# column 14 is skin, and its foremost vertices are the two knuckles.
	# Read these once per GLB so bespoke seat rows follow future rebakes.
	if spec.id == "mesa_suntrail":
		return Vector3(-.76, 1.535, -3.166)
	if _hubs.has(spec.id):
		return _hubs[spec.id]
	var arrays: Array = spec.body.surface_get_arrays(_trim)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var skin := PackedVector3Array()
	var front := INF
	for i in uv.size():
		if floori(uv[i].x * 32) == 14:
			skin.append(positions[i])
			front = minf(front, positions[i].z)
	if skin.is_empty():
		return Vector3(-spec.width * .22, spec.height * .63, -.65)
	var hands := AABB()
	hands.position = Vector3(INF, INF, INF)
	for point in skin:
		if point.z < front + .007:
			hands = hands.expand(point) if hands.position.is_finite() else AABB(point, Vector3.ZERO)
	var center := hands.get_center()
	var pivot := Vector3(center.x, center.y - .059, front + .042)
	_hubs[spec.id] = pivot
	return pivot


func _add_hull(car: RigidBody3D, model: Dictionary) -> void:
	# Bevel the lower front and rear lips so road joins hit the suspension
	# before the bumper. The single convex body can also land on its roof.
	var w := .49 * float(model.width)
	var h := float(model.height)
	var l := .494 * float(model.length)
	half_size = Vector3(w, 0, l)
	if not _hulls.has(model.id):
		_hulls[model.id] = _make_hull(model, car.center_of_mass.y, w, h, l)
	_hull.shape = _hulls[model.id]
	_hull.name = "Hull"
	car.add_child(_hull)


static func _make_hull(model: Dictionary, belt: float, w: float, h: float, l: float) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	var floor_y := clampf(model.radius * .57, .15, .26)
	var tall := h > 2.0
	var deck := h * (.64 if tall else .57)
	# Round the bumper into the wing. A narrow post can slide around the
	# corner, while the widest part of the panel takes the hit near the CoM.
	var corner := minf(w * .55, .54)
	var reach := minf(l * .34, .68)
	var points := PackedVector3Array()
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			points.append(Vector3(x * w * .94, floor_y, z * (l - reach)))
			points.append(Vector3(x * (w - corner), floor_y + .10, z * (l - .02)))
			points.append(Vector3(x * (w - .02), deck, z * (l - reach)))
			points.append(Vector3(x * (w - corner), deck, z * (l - .02)))
			for i in 4:
				var angle := i * PI / 6.
				var side: float = x * (w - corner * (1. - cos(angle)))
				var end_z: float = z * (l - reach * (1. - sin(angle)))
				points.append(Vector3(side, belt, end_z))
			var end := (l - .32) if tall else l * .47
			points.append(Vector3(x * w * (.86 if tall else .77), h * .97, z * end))
	shape.points = points
	return shape
