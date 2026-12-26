extends RefCounted

const Parts := preload("res://scripts/roads/road_parts.gd")
const Architecture := preload("res://scripts/buildings/architecture_library.gd")
const Furniture := preload("res://scripts/streetscape/street_library.gd")
const Streetscape := preload("res://scripts/streetscape/streetscape_builder.gd")
const Vehicles := preload("res://scripts/vehicles/vehicle_library.gd")
const Vessels := preload("res://scripts/vessels/vessel_library.gd")
const Aircraft := preload("res://scripts/aircraft/aircraft_library.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")
const ParkedVehicle := preload("res://tools/city_editor/parked_vehicle.gd")
const HarborProfile := preload("res://locations/juniper_quay/harbor_profile.gd")
const Foothills := preload("res://locations/juniper_quay/foothills.gd")

## Canopies and other visual-only details can be clicked without blocking the player.
const PICK_LAYER := 1 << 19
const PLANTS := {
	"palm": ["palm", 0, "Финиковая пальма"], "fan_palm": ["palm", 2, "Веерная пальма"],
	"tall_palm": ["palm", 1, "Высокая финиковая пальма"], "live_oak": ["tree", 0, "Калифорнийский дуб"],
	"jacaranda": ["tree", 1, "Жакаранда"], "shore_pine": ["pine", 0, "Береговая сосна"],
	"agave": ["agave", 1, "Цветущая агава"], "coastal_shrub": ["shrub", 0, "Прибрежный кустарник"],
	"dune_grass": ["dune_grass", 0, "Дюнная трава"],
	"sycamore": ["sycamore", 0, "Платан"], "eucalyptus": ["eucalyptus", 0, "Эвкалипт"],
	"italian_cypress": ["italian_cypress", 0, "Кипарис"], "magnolia": ["magnolia", 0, "Магнолия"],
}
const PAVING_ID := "marea_court_paving"
const PAVING_SIZE := Vector3(24, .28, 16)
const LAWN_ID := "marea_lawn"
const LAWN_SIZE := Vector3(32, .20, 32)
const APRON_ID := "marea_passage_paving"
const LOTS := {PAVING_ID: PAVING_SIZE, LAWN_ID: LAWN_SIZE, APRON_ID: Vector3(8, .28, 16)}
const TRAIN_ID := "ocean_line_train"
const TRAIN_PATH := "res://locations/ocean_line/train.tscn"
# Include the guide rollers below the railhead as well as both cab noses.
const TRAIN_BOUNDS := AABB(Vector3(-1.48, -.895, -15.02), Vector3(2.96, 4.55, 30.04))
const WATER_ID := "juniper_harbor_water"
const FOOTHILLS_ID := "juniper_foothills"
const QUAY_EDGE_ID := "juniper_quay_edge"
const BERTH_ID := "juniper_berth"
const WOODEN_PIERS := [BERTH_ID, "pelican_quay_pier", "pelican_yard_pier"]
const BATHHOUSE_BASE_ID := "juniper_bathhouse_base"
const MOORING_ID := "juniper_mooring_line"
const AIRFIELD_ID := "juniper_airfield"
const ESTATE_ID := "casa_de_la_garza"

var _by_id: Dictionary[String, Dictionary] = {}
var _ordered: Array[Dictionary] = []
var _meshes: Dictionary[String, Mesh] = {}
var _bounds: Dictionary[String, AABB] = {}


func _init() -> void:
	for id: String in Parts.PARTS:
		var part: Dictionary = Parts.PARTS[id]
		_register(id, part.title, "road", "Дороги", part.category, part.path)
	for model: Dictionary in Architecture.MODELS:
		# The road edition of Northspan also has sockets and its own light fittings.
		var id: String = model.id
		var path := "res://assets/architecture/%s.glb" % id
		if _by_id.has(id):
			id = "architecture/" + id
		_register(id, model.title, "architecture", "Архитектура", model.category, path)
	for id: String in Furniture.MODELS:
		var model: Dictionary = Furniture.MODELS[id]
		var item := _register(id, model.title, "streetscape", "Благоустройство",
				model.category, "res://assets/streetscape/%s.glb" % id)
		item["snap_x"] = model.get("snap_x", 0.0)
	_register(PAVING_ID, "Мощёный участок · 24 × 16 м", "streetscape", "Благоустройство", "Покрытия", "")
	_register(APRON_ID, "Подход к пассажу · 8 × 16 м", "streetscape", "Благоустройство", "Покрытия", "")
	_register(LAWN_ID, "Газон сквера · 32 × 32 м", "streetscape", "Благоустройство", "Покрытия", "")
	for id: String in PLANTS:
		_register(id, PLANTS[id][2], "vegetation", "Растительность", "Прибрежная флора", "")
	for model: Dictionary in Vehicles.MODELS:
		var item := _register(model.id, model.name, "vehicle", "Транспорт", "Автомобили", model.source)
		item["size"] = Vector3(model.width, model.height, model.length)
	for id: String in Vessels.MODELS:
		_register_transport(id, Vessels.MODELS[id], "vessel")
	for id: String in Aircraft.MODELS:
		_register_transport(id, Aircraft.MODELS[id], "aircraft")
	_register(TRAIN_ID, "Поезд Ocean Line · Монорельс", "rail", "Транспорт", "Рельсовый транспорт", TRAIN_PATH)
	_bounds[TRAIN_ID] = TRAIN_BOUNDS
	_register(AIRFIELD_ID, "Аэродром Джунипер · ВПП 09/27", "streetscape", "Благоустройство", "Аэродром",
			"res://locations/luma_bay/airfield/juniper_airfield.tscn")
	_bounds[AIRFIELD_ID] = AABB(Vector3(-656, -.06, -106), Vector3(1312, 5.26, 212))
	_register(ESTATE_ID, "Вилла Каса-де-ла-Гарса", "location", "Архитектура", "Усадьба",
			"res://locations/casa_de_la_garza/island.tscn")
	_bounds[ESTATE_ID] = AABB(Vector3(-43, -8, -37), Vector3(86, 28, 93))
	_register(WATER_ID, "Акватория причала Juniper", "streetscape", "Благоустройство", "Берег",
			"res://locations/juniper_quay/harbor_water.tscn")
	_bounds[WATER_ID] = HarborProfile.BOUNDS
	_register(FOOTHILLS_ID, "Прибрежные холмы Juniper", "streetscape", "Благоустройство", "Берег",
			"res://locations/juniper_quay/foothills.tscn")
	_bounds[FOOTHILLS_ID] = Foothills.BOUNDS
	_register(QUAY_EDGE_ID, "Подпорная стенка причала Juniper · 24 м", "streetscape", "Благоустройство", "Берег",
			"res://locations/juniper_quay/quay_edge.tscn")
	_register(BERTH_ID, "Настил причала Juniper · 8 × 16 м", "streetscape", "Благоустройство", "Берег",
			"res://locations/juniper_quay/berth.tscn")
	_register("pelican_quay_pier", "Пассажирский пирс Pelican Quay · 8 × 48 м", "streetscape", "Благоустройство", "Берег",
			"res://locations/luma_bay/pier/pelican_quay_pier.tscn")
	_register("pelican_yard_pier", "Парусный причал Калеты · 8 × 48 м", "streetscape", "Благоустройство", "Берег",
			"res://locations/luma_bay/pier/pelican_yard_pier.tscn")
	_register(BATHHOUSE_BASE_ID, "Цоколь купальни Palisade", "streetscape", "Благоустройство", "Берег",
			"res://locations/juniper_quay/bathhouse_base.tscn")
	_bounds[BATHHOUSE_BASE_ID] = AABB(Vector3(-24.92, -3.2, -11.22), Vector3(49.84, 3.22, 27.5))
	_register(MOORING_ID, "Швартов причала Juniper", "streetscape", "Благоустройство", "Берег",
			"res://locations/juniper_quay/mooring_line.tscn")
	_bounds[MOORING_ID] = AABB(Vector3(-.02, -.16, -.02), Vector3(1.04, .18, .04))
	_register("juniper_recreation_court", "Уличная площадка Juniper", "streetscape", "Благоустройство", "Отдых",
			"res://locations/juniper_quay/recreation_court.tscn")
	_bounds["juniper_recreation_court"] = AABB(Vector3(-7.8, -.24, -9.8), Vector3(15.6, 4.15, 19.6))
	_register("juniper_courtyard_canopy", "Навес двора Juniper", "streetscape", "Благоустройство", "Отдых",
			"res://locations/juniper_quay/courtyard_canopy.tscn")
	_bounds["juniper_courtyard_canopy"] = AABB(Vector3(-4.6, 0, -2.08), Vector3(9.2, 3.14, 4.16))


func _register_transport(id: String, model: Dictionary, group: String) -> void:
	var title: String = model.title
	if model.has("role"):
		title += " · " + str(model.role)
	var item := _register(id, title, group, "Транспорт", model.category, model.path)
	var low: Array = model.bounds[0]
	var high: Array = model.bounds[1]
	var minimum := Vector3(low[0], low[1], low[2])
	var size := Vector3(high[0], high[1], high[2]) - minimum
	item["size"] = size
	_bounds[id] = AABB(minimum, size)


func _register(id: String, title: String, group: String, category: String,
		subcategory: String, path: String) -> Dictionary:
	var item := {"id": id, "name": title, "kind": "road" if group == "road" else "object",
			"group": group, "category": category, "subcategory": subcategory, "path": path}
	_by_id[id] = item
	_ordered.append(item)
	return item


func entries() -> Array[Dictionary]:
	return _ordered


func entry(id: String) -> Dictionary:
	return _by_id.get(id, {})


static func scene_template(path: String, scenes: Dictionary[String, PackedScene]) -> PackedScene:
	var packed: PackedScene = scenes.get(path)
	if not packed:
		packed = ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed:
			scenes[path] = packed
	return packed


func instantiate_object(id: String, editor_pick := false, scenes: Dictionary[String, PackedScene] = {}) -> Node3D:
	var item := entry(id)
	if item.is_empty() or item.kind != "object":
		return null
	var object: Node3D
	if PLANTS.has(id):
		object = _make_plant(id, editor_pick)
	elif LOTS.has(id):
		object = _make_lot(id)
	else:
		var packed := scene_template(item.path, scenes)
		if not packed:
			return null
		object = packed.instantiate() as Node3D
		if item.group == "vehicle":
			# The original GLB contains the painted body and all four mounted wheels.
			object.set_script(ParkedVehicle)
			object.set("model_id", id)
			if not object.has_node("ParkedBody"):
				var size: Vector3 = item.size
				_add_box(object, "ParkedBody", size * Vector3(.94, .88, .95), Vector3.UP * size.y * .5)
		elif id == "marina_streetlamp":
			var lens := Marker3D.new()
			var spec: Dictionary = Streetscape.Furniture.LOCAL_LIGHTS[id]
			lens.name = "MarinaLens"
			lens.position = spec.lens
			lens.set_meta(&"fixture", "marina")
			lens.set_meta(&"beam", (spec.beam as Vector3).normalized())
			lens.add_to_group(&"road_kit_lamp", true)
			object.add_child(lens)
		elif editor_pick and id not in [WATER_ID, FOOTHILLS_ID, ESTATE_ID] and object.find_children("*", "CollisionShape3D", true, false).is_empty():
			var box := bounds(id, object)
			_add_box(object, "EditorPick", box.size, box.get_center(), PICK_LAYER)
	return object


func _make_plant(id: String, editor_pick: bool) -> MeshInstance3D:
	var spec: Array = PLANTS[id]
	if not _meshes.has(id):
		_meshes[id] = Streetscape.new()._model(spec[0], spec[1]).mesh
	var plant := MeshInstance3D.new()
	plant.mesh = _meshes[id]
	var box := plant.get_aabb()
	if Streetscape.is_canopy(spec[0]):
		var trunk := CylinderShape3D.new()
		trunk.height = box.size.y * .64
		trunk.radius = Streetscape.trunk_radius(spec[0])
		_add_shape(plant, "Trunk", trunk, Vector3.UP * trunk.height * .5, 1)
	if editor_pick:
		var crown := box
		if Streetscape.is_canopy(spec[0]):
			crown.position.y += box.size.y * .54
			crown.size.y = box.size.y * .46
		_add_box(plant, "EditorPick", crown.size, crown.get_center(), PICK_LAYER)
	return plant


static func lawn_row(pose: Transform3D) -> Dictionary:
	var half_size := LAWN_SIZE * .5
	var row := Paving.make("lawn", "rect", PackedVector3Array([
			Vector3(-half_size.x, 0, -half_size.z), Vector3(half_size.x, 0, half_size.z)]))
	row.pose = pose
	return row


func _make_lot(id: String) -> Node3D:
	var size: Vector3 = LOTS[id]
	var pad := Node3D.new()
	if id == LAWN_ID:
		var row := lawn_row(Transform3D.IDENTITY)
		if not _meshes.has(id): _meshes[id] = Paving.mesh_for(row, size.y, true)
		var lawn := Paving.LawnSurface.new()
		lawn.name = "Surface"
		lawn.mesh = _meshes[id]
		lawn.configure(row, [])
		pad.add_child(lawn)
		_add_box(pad, "Foundation", size, Vector3.DOWN * size.y * .5)
		return pad
	if not _meshes.has(id):
		var slab := BoxMesh.new()
		slab.size = size
		var material := ShaderMaterial.new()
		material.shader = preload("res://tools/city_editor/lot_surface.gdshader")
		material.set_shader_parameter("diffuse_map", Surfaces.PAVING)
		material.set_shader_parameter("normal_map", Surfaces.PAVING_NORMAL)
		material.set_shader_parameter("tint", Color("#cec4aa"))
		slab.material = material
		_meshes[id] = slab
	var surface := MeshInstance3D.new()
	surface.name = "Surface"
	surface.mesh = _meshes[id]
	surface.position.y = -size.y * .5
	pad.add_child(surface)
	_add_box(pad, "Foundation", size, surface.position)
	return pad


static func _add_box(parent: Node3D, title: String, size: Vector3, center: Vector3, layer := 1) -> void:
	var box := BoxShape3D.new()
	box.size = size.max(Vector3.ONE * .04)
	_add_shape(parent, title, box, center, layer)


static func _add_shape(parent: Node3D, title: String, shape: Shape3D, center: Vector3, layer: int) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	collision.position = center
	body.add_child(collision)
	parent.add_child(body)


## Imported subscenes keep their original owners. Serialize only the supplemental
## vehicle collider, tree trunk, pavement and light marker with the containing scene.
static func assign_owners(instance: Node, scene_root: Node) -> void:
	for child in instance.get_children():
		if child.owner == null:
			child.owner = scene_root
			assign_owners(child, scene_root)


func bounds(id: String, instance: Node3D = null) -> AABB:
	if _bounds.has(id):
		return _bounds[id]
	var temporary := instance == null
	if temporary:
		instance = instantiate_object(id)
	if not instance:
		return AABB()
	var extents: Array[AABB] = []
	_collect_bounds(instance, Transform3D.IDENTITY, extents)
	var box := AABB()
	for i in extents.size():
		box = extents[i] if i == 0 else box.merge(extents[i])
	_bounds[id] = box
	if temporary:
		instance.free()
	return box


static func _collect_bounds(node: Node3D, relative: Transform3D, result: Array[AABB]) -> void:
	if node is MeshInstance3D and node.mesh:
		result.append(relative * node.get_aabb())
	for child in node.get_children():
		if child is Node3D:
			_collect_bounds(child, relative * child.transform, result)
