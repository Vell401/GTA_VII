extends RefCounted

## Survey one parked Suntrail in coach space. The GLB anchors belong to
## the furnishing, not to the parking bay. They move with the vehicle.
const Car := preload("res://scripts/game/cars/car.gd")
var car: Car
var marks: Array[Dictionary] = []
var lamps: Array[OmniLight3D] = []
var porch: SpotLight3D
var _lid: Node3D
var _swing: Tween
var _spout: Vector3


func _init(vehicle: Car) -> void:
	car = vehicle
	_lid = car.find_child("CashBoxLid", true, false)
	if _lid:
		var latch := car.to_local(_lid.global_position) + Vector3(.04, -.10, 0)
		_mark("vault", "Семейный сейф", "Открыть сейф", latch, 1.37)
	var bed := car.find_child("Bed", true, false) as Node3D
	if bed:
		_mark("bed", "Спальное место", "Отдохнуть", car.to_local(bed.global_position) + Vector3(0, .07, -.46), 1.75)
	var kitchen := car.find_child("Kitchen", true, false) as Node3D
	if kitchen:
		var counter := car.to_local(kitchen.global_position)
		_spout = counter + Vector3(-.018, .247, .475)
		_mark("kettle", "Чайник", "Заварить чай", counter + Vector3(-.018, .26, .646), 1.44, "tea")
		# Above the two postcards on the freezer, facing the narrow aisle.
		_mark("magnets", "Магниты на память", "Посмотреть заказы", Vector3(.441, 2.26, 1.98), 1.02)
	# Handle on the full-height cupboard facing the fridge.
	_mark("closet", "Шкаф", "Сменить одежду", Vector3(-.506, 1.61, 2.03), 1.22, "outfit")
	var room := car.find_child("Interior", true, false)
	if room:
		for node in room.get_children():
			if node is OmniLight3D:
				var slot := lamps.size()
				lamps.append(node)
				var title := "Свет над столом" if slot == 0 else "Свет у кровати"
				_mark("light", title, "", car.to_local(node.global_position) + Vector3.UP * .135, 1.42, "switch")
				marks[-1].slot = slot
			elif node is SpotLight3D:
				porch = node


func _mark(feature: String, title: String, hint: String, local: Vector3, reach: float, quick := "") -> void:
	marks.append({"id": "mesa.%d.%s.%d" % [car.get_instance_id(), feature, marks.size()],
			"kind": "Автодом", "owner": car, "title": title, "hint": hint, "local": local,
			"reach": reach, "feature": feature, "quick": quick})


func lid(open: bool) -> void:
	if not is_instance_valid(_lid):
		return
	if _swing and _swing.is_valid():
		_swing.kill()
	# The top hinge is independent of the animated entry door and steps.
	# Its movement remains visible while the transaction menu is open.
	_swing = _lid.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_swing.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_swing.tween_property(_lid, "rotation:z", deg_to_rad(83.) if open else 0., .33)


func brew() -> void:
	if car.has_node("KettleSteam"):
		return
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1., .98, .93, .34), Color(1., .98, .93, 0.)])
	var soft := GradientTexture2D.new()
	soft.width = 32
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(.5, .5)
	soft.fill_to = Vector2(1., .5)
	soft.gradient = gradient
	var material := StandardMaterial3D.new()
	material.albedo_texture = soft
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1., 1., 1., .46)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var puff := QuadMesh.new()
	puff.size = Vector2(.064, .14)
	puff.material = material
	var steam := CPUParticles3D.new()
	steam.name = "KettleSteam"
	steam.mesh = puff
	steam.one_shot = true
	steam.amount = 32
	steam.local_coords = true
	# A narrow wisp follows the angled spout, spreading out as it fades.
	steam.direction = Vector3(0, .92, -.39)
	steam.gravity = Vector3(.03, .06, .04)
	steam.spread = 5.
	steam.lifetime = 1.4
	steam.initial_velocity_min = .21
	steam.initial_velocity_max = .28
	var expansion := Curve.new()
	expansion.max_value = 1.7
	expansion.add_point(Vector2(0, .31))
	expansion.add_point(Vector2(.37, .82))
	expansion.add_point(Vector2(1., 1.64))
	steam.scale_amount_curve = expansion
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0., .08, .39, .87, 1.])
	fade.colors = PackedColorArray([Color(1,1,1,0), Color(1,1,1,.35), Color(1,1,1,.21),
			Color(1,1,1,.02), Color(1,1,1,0)])
	steam.color_ramp = fade
	steam.position = _spout + Vector3(0, .009, -.008)
	steam.finished.connect(steam.queue_free)
	car.add_child(steam)
