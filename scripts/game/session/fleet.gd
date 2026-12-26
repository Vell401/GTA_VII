extends RefCounted

## Shared by the garage, district placements and the vehicle factory. Opening
## a list reads dimensions and names only. Meshes load on preview or spawn.
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const Car := preload("res://scripts/game/cars/car.gd")
const Aircraft := preload("res://scripts/game/transit/aircraft.gd")
const Boat := preload("res://scripts/game/transit/boat.gd")
const Train := preload("res://scripts/game/transit/train.gd")
const GROUPS := {"vehicle": "Автомобили", "vessel": "Суда", "aircraft": "Авиация", "rail": "Поезд"}
const CAR_TYPES := {
	"compact": "Компактный", "sedan": "Седан", "hatchback": "Хетчбэк", "wagon": "Универсал",
	"sport": "Спорткар", "supercar": "Суперкар", "suv": "Внедорожник", "classic": "Классика",
	"transit": "Автобус", "van": "Фургон", "pickup": "Пикап", "camper": "Автодом",
	"utility": "Грузовой", "taxi": "Такси", "service": "Служебный",
}

var entries: Dictionary[String, Dictionary] = {}


func _init() -> void:
	for car: Dictionary in Catalog.Vehicles.MODELS:
		var size := Vector3(car.width, car.height, car.length)
		var bounds := AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size)
		_add(car.id, "vehicle", car.name.get_slice(" · ", 0), CAR_TYPES[car.category], car.source, bounds)
	_import(Catalog.Vessels.MODELS, "vessel")
	_import(Boat.EXTRA_VESSELS, "vessel")
	_import(Catalog.Aircraft.MODELS, "aircraft")
	_add(Catalog.TRAIN_ID, "rail", "Ocean Line", "Монорельс", Catalog.TRAIN_PATH, Catalog.TRAIN_BOUNDS)


func _import(models: Dictionary, group: String) -> void:
	for id: String in models:
		var item: Dictionary = models[id]
		var low := Layout.point(item.bounds[0])
		var high := Layout.point(item.bounds[1])
		_add(id, group, item.title, item.category, item.path, AABB(low, high - low))


func _add(id: String, group: String, title: String, kind: String, path: String, bounds: AABB) -> void:
	entries[id] = {"id": id, "group": group, "title": title, "kind": kind, "path": path, "bounds": bounds}


func create(id: String, pose: Transform3D, parked := false) -> Node3D:
	var record := entries[id]
	var vehicle: Node3D
	match record.group:
		"vehicle": vehicle = Car.new()
		"vessel": vehicle = Boat.new()
		"aircraft": vehicle = Aircraft.new()
		"rail": vehicle = Train.new()
	vehicle.name = id
	if parked and vehicle is Car:
		vehicle.configure(id, true)
	else:
		vehicle.configure(id)
	vehicle.add_to_group(&"game_transport")
	vehicle.set_meta(&"model_id", id)
	vehicle.set_meta(&"title", record.title)
	vehicle.set_meta(&"spawn", pose)
	vehicle.transform = pose
	return vehicle
