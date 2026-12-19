extends RefCounted

const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")
const Vessels := preload("res://scripts/vessels/vessel_library.gd")
const Aircraft := preload("res://scripts/aircraft/aircraft_library.gd")
const Architecture := preload("res://scripts/buildings/architecture_library.gd")
const StreetLibrary := preload("res://scripts/streetscape/street_library.gd")
const Streetscape := preload("res://scripts/streetscape/streetscape_builder.gd")
enum Group { ALL, VEHICLES, BUILDINGS, STREET, PLANTS, TRANSIT, PLACES, ARCHITECTURE, STREETSCAPE, AIRCRAFT }

const GROUPS := [
	"Все объекты", "Автомобили", "Здания", "Уличные предметы",
	"Растения", "Суда и монорельс", "Достопримечательности", "Архитектура Luma Bay",
	"Благоустройство Luma Bay", "Авиация",
]
const PLANT_NAMES := {
	"palm": "Пальма", "tree": "Лиственное дерево", "pine": "Береговая сосна",
	"shrub": "Кустарник", "agave": "Агава", "dune_grass": "Дюнная трава",
	"sycamore": "Платан", "eucalyptus": "Эвкалипт", "italian_cypress": "Кипарис", "magnolia": "Магнолия",
}
# Look below the lintels into the workshops and broadside at the suspended boat.
const ARCHITECTURE_VIEWS := {
	"alondra_airworks": Vector2(166, 6),
	"rivet_truck_works": Vector2(161, 8),
	"redwood_joinery": Vector2(152, 8),
	"pelago_boatyard": Vector2(125, 10),
}


static func collect() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for model in Vehicles.catalog():
		var id: String = model.id
		var scene := model.get("scene") as PackedScene
		var source := scene.resource_path if scene else "res://scripts/vehicles/vehicle_catalog.gd"
		entries.append(_entry(Group.VEHICLES, id, model.get("name", id.capitalize()), source,
			Vehicles.instantiate_model.bind(model), str(model.get("category", ""))))

	for id: String in Vessels.MODELS:
		var model: Dictionary = Vessels.MODELS[id]
		entries.append(_entry(Group.TRANSIT, id, model.title, model.path,
				_imported_scene.bind(model.path), model.category))

	for id: String in Aircraft.MODELS:
		var model: Dictionary = Aircraft.MODELS[id]
		entries.append(_entry(Group.AIRCRAFT, id, "%s · %s" % [model.title, model.role], model.path,
				_imported_scene.bind(model.path), model.category))

	for model: Dictionary in Architecture.MODELS:
		var source := "res://assets/architecture/%s.glb" % model.id
		var entry := _entry(Group.ARCHITECTURE, model.id, model.title, source,
				_imported_scene.bind(source), model.category)
		if ARCHITECTURE_VIEWS.has(model.id):
			entry.view_angles = ARCHITECTURE_VIEWS[model.id]
		entries.append(entry)

	for id: String in StreetLibrary.MODELS:
		var model: Dictionary = StreetLibrary.MODELS[id]
		var source := "res://assets/streetscape/%s.glb" % id
		var entry := _entry(Group.STREETSCAPE, id, model.title, source,
				_imported_scene.bind(source), model.category)
		entry["snap_x"] = model.get("snap_x", 0.0)
		entries.append(entry)

	for kind: String in Streetscape.PLANTS:
		var source := Streetscape.plant_source(kind)
		for variant in Streetscape.PLANT_VARIANT_COUNT:
			var title := "%s · %d" % [PLANT_NAMES.get(kind, kind.capitalize()), variant + 1]
			entries.append(_entry(Group.PLANTS, "%s/%d" % [kind, variant], title, source, _plant.bind(kind, variant)))

	_add_places_and_transport(entries)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.group != b.group:
			return a.group < b.group
		return String(a.title).naturalnocasecmp_to(b.title) < 0)
	return entries


static func _entry(group: int, id: String, title: String, source: String, assemble: Callable,
		details := "") -> Dictionary:
	return {
		"group": group,
		"id": id,
		"title": title,
		"source": source,
		"details": details,
		"assemble": assemble,
		"search": ("%s %s %s %s" % [title, id, details, GROUPS[group]]).to_lower(),
	}


static func _imported_scene(parent: Node3D, source: String) -> void:
	var scene := load(source) as PackedScene
	if scene:
		parent.add_child(scene.instantiate())


static func _plant(parent: Node3D, kind: String, variant: int) -> void:
	Streetscape.build(parent, [{"kind": kind, "variant": variant, "position": Vector3.ZERO}])


static func _train(parent: Node3D) -> void:
	var train := (load("res://locations/ocean_line/train.tscn") as PackedScene).instantiate()
	train.prepare_preview()
	parent.add_child(train)


static func _add_places_and_transport(entries: Array[Dictionary]) -> void:
	# The scene operates the doors and signs. Inspect the size of the underlying GLB.
	var train := _entry(Group.TRANSIT, "ocean_line", "Поезд Ocean Line",
			"res://locations/ocean_line/ocean_line_train.glb", _train, "Монорельс")
	train.search += " ocean_line_train"
	train.view_angles = Vector2(125.0, 12.0)
	entries.append(train)
	const MODELS := [
		[Group.TRANSIT, "harbor_launch", "Портовый катер", "harbor_fleet/harbor_launch"],
		[Group.TRANSIT, "bay_ferry", "Паром залива", "harbor_fleet/bay_ferry"],
		[Group.TRANSIT, "madrigal", "Контейнеровоз Madrigal", "harbor_fleet/madrigal"],
		[Group.TRANSIT, "juniper_sound", "Контейнеровоз Juniper Sound", "harbor_fleet/juniper_sound"],
		[Group.PLACES, "paloma_wheel", "Колесо Палома", "paloma_wheel/wheel"],
		[Group.PLACES, "casa_de_la_garza", "Каса-де-ла-Гарса", "casa_de_la_garza/villa"],
		[Group.PLACES, "las_terrazas", "Пентхаус Las Terrazas", "las_terrazas/penthouse"],
		[Group.PLACES, "mirador_observatory", "Обсерватория Мирадор", "mirador_observatory/observatory"],
	]
	for model: Array in MODELS:
		var source := "res://locations/%s.tscn" % model[3]
		var entry := _entry(model[0], model[1], model[2], source, _imported_scene.bind(source))
		# Face the terraced glazing and the wheel instead of the service wall and axle.
		match model[1]:
			"las_terrazas": entry.view_angles = Vector2(26, 18)
			"paloma_wheel": entry.view_angles = Vector2(82, 14)
			"casa_de_la_garza": entry.view_angles = Vector2(38, 29)
		if model[1] in ["mirador_observatory", "casa_de_la_garza", "las_terrazas"]:
			entry.ground_y = 0.0
		entries.append(entry)
