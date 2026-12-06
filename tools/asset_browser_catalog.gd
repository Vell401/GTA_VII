extends RefCounted

const Traffic := preload("res://scripts/life/traffic.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Buildings := preload("res://scripts/buildings/building_builder.gd")
const Architecture := preload("res://scripts/buildings/architecture_library.gd")
const StreetLibrary := preload("res://scripts/streetscape/street_library.gd")
const Streetscape := preload("res://scripts/streetscape/streetscape_builder.gd")
const Outer := preload("res://scripts/districts/outer_landmarks.gd")
const Luxury := preload("res://scripts/districts/luxury_district.gd")
const Waterfront := preload("res://scripts/districts/waterfront.gd")
const Bluff := preload("res://scripts/districts/lomas_bluff.gd")
const BayLaunch := preload("res://scripts/life/bay_launch.gd")
const Fleet := preload("res://scripts/life/bay_fleet.gd")
const OceanLine := preload("res://scripts/transit/ocean_line.gd")
const Pieces := preload("res://scripts/world/landmarks.gd").Pieces

enum Group { ALL, VEHICLES, BUILDINGS, STREET, PLANTS, TRANSIT, PLACES, ARCHITECTURE, STREETSCAPE }

const GROUPS := [
	"Все объекты", "Автомобили", "Здания", "Уличные предметы",
	"Растения", "Суда и монорельс", "Достопримечательности", "Архитектура Luma Bay",
	"Благоустройство Luma Bay",
]
const BUILDING_NAMES := {
	"tower": "Высотка", "house": "Дом", "midrise": "Городское здание", "warehouse": "Склад",
}
const PLANTS := ["palm", "tree", "pine", "shrub", "agave", "dune_grass"]
const PROP_NAMES := {
	"palm": "Пальма", "tree": "Лиственное дерево", "pine": "Береговая сосна",
	"shrub": "Кустарник", "agave": "Агава", "dune_grass": "Дюнная трава",
	"bicycle": "Велосипед", "lantern": "Уличный фонарь", "boulevard_lamp": "Фонарь бульвара",
	"traffic_light": "Светофор", "stop_sign": "Знак STOP", "speed_sign": "Ограничение скорости",
	"direction_sign": "Дорожный указатель", "street_sign": "Табличка улицы", "wayfinding": "Указатель района",
	"bench": "Скамья", "bollard": "Столбик", "bus_stop": "Остановка", "fountain": "Фонтан",
	"planter": "Кашпо", "hydrant": "Гидрант", "bin": "Урна", "bike_rack": "Велопарковка",
	"lifeguard_tower": "Будка спасателей",
}


static func collect() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for model in Traffic.catalog():
		var id: String = model.id
		var scene := model.get("scene") as PackedScene
		var source := scene.resource_path if scene else "res://scripts/life/traffic.gd"
		entries.append(_entry(Group.VEHICLES, id, model.get("name", id.capitalize()), source,
			build_vehicle.bind(model), str(model.get("category", ""))))

	for model: Dictionary in Architecture.MODELS:
		var source := "res://assets/architecture/%s.glb" % model.id
		entries.append(_entry(Group.ARCHITECTURE, model.id, model.title, source,
			_imported_scene.bind(source), model.category))

	for id: String in StreetLibrary.MODELS:
		var model: Dictionary = StreetLibrary.MODELS[id]
		var source := "res://assets/streetscape/%s.glb" % id
		var entry := _entry(Group.STREETSCAPE, id, model.title, source,
				_imported_scene.bind(source), model.category)
		entry["snap_x"] = model.get("snap_x", 0.0)
		entries.append(entry)

	var layout := Layout.generate()
	Outer.prepare(layout)
	Luxury.prepare(layout)
	Waterfront.prepare(layout)
	Layout.plant_aster_avenue(layout.props)
	Bluff.plant_rim(layout, Terrain.surface_at, Terrain.coast_distance, Luxury._occupied)

	var extra := Buildings.supplemental_lots(layout.lots)
	for lot: Dictionary in layout.lots + extra.infill + extra.row_connectors:
		var id: String = lot.id
		var kind: String = lot.kind
		var family: String = BUILDING_NAMES.get(kind, kind)
		var title := id if " " in id else "%s · %s" % [family, id]
		entries.append(_entry(Group.BUILDINGS, id, title, "res://scripts/buildings/building_builder.gd",
			_building.bind(lot), "%s · вариант %02d" % [family, int(lot.variant) + 1]))

	var prop_samples := {}
	for prop: Dictionary in layout.props:
		var kind: String = prop.kind
		if StreetLibrary.MODELS.has(kind):
			continue
		var variant := posmod(int(prop.get("variant", 0)), 4) if kind in Streetscape.VARIANTS else 0
		var id := "%s/%d" % [kind, variant]
		if not prop_samples.has(id):
			prop_samples[id] = prop
	for id: String in prop_samples:
		var prop: Dictionary = prop_samples[id]
		var kind: String = prop.kind
		var title: String = PROP_NAMES.get(kind, kind.capitalize())
		if kind in Streetscape.VARIANTS:
			title += " · %d" % (posmod(int(prop.get("variant", 0)), 4) + 1)
		var group := Group.PLANTS if kind in PLANTS else Group.STREET
		entries.append(_entry(group, id, title, "res://scripts/streetscape/streetscape_builder.gd",
			_street_prop.bind(prop), str(prop.get("text", ""))))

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


static func build_vehicle(parent: Node3D, model: Dictionary) -> void:
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = model.body
	parent.add_child(body)
	for mount: Vector3 in model.wheel_positions:
		var wheel := MeshInstance3D.new()
		wheel.mesh = model.wheel
		wheel.position = mount
		parent.add_child(wheel)


static func _building(parent: Node3D, lot: Dictionary) -> void:
	Buildings.build(parent, [lot], null, false)


static func _imported_scene(parent: Node3D, source: String) -> void:
	var scene := load(source) as PackedScene
	if scene:
		parent.add_child(scene.instantiate())


static func _street_prop(parent: Node3D, prop: Dictionary) -> void:
	var placement := prop.duplicate()
	placement.position = Vector3.ZERO
	placement.rotation = 0.0
	Streetscape.build(parent, [placement])


static func _add_places_and_transport(entries: Array[Dictionary]) -> void:
	const SHIPS := "res://scripts/life/bay_fleet.gd"
	const LAUNCH := "res://scripts/life/bay_launch.gd"
	const MONORAIL := "res://scripts/transit/ocean_line.gd"
	entries.append(_entry(Group.TRANSIT, "harbor_launch", "Портовый катер", LAUNCH, _harbor_launch))
	entries.append(_entry(Group.TRANSIT, "bay_ferry", "Паром залива", SHIPS, Fleet.ferry))
	entries.append(_entry(Group.TRANSIT, "madrigal", "Контейнеровоз Madrigal", SHIPS,
		Fleet.feeder.bind("MadrigalRoadstead", "MADRIGAL", 3)))
	entries.append(_entry(Group.TRANSIT, "juniper_sound", "Контейнеровоз Juniper Sound", SHIPS,
		Fleet.feeder.bind("JuniperSound", "JUNIPER SOUND", 8)))
	entries.append(_entry(Group.TRANSIT, "ocean_line", "Поезд Ocean Line", MONORAIL, _train))
	const WHEEL := "res://scripts/districts/paloma_wheel.gd"
	const ESTATE := "res://scripts/estates/hero_estate.gd"
	entries.append(_entry(Group.PLACES, "paloma_wheel", "Колесо Палома", WHEEL, _place.bind(WHEEL)))
	entries.append(_entry(Group.PLACES, "casa_de_la_garza", "Каса-де-ла-Гарса", ESTATE, _place.bind(ESTATE)))


static func _harbor_launch(parent: Node3D) -> void:
	var pieces := Pieces.new(parent, "LumaHarborLaunch")
	BayLaunch._build_hull(pieces)
	BayLaunch._build_cabins(pieces)
	pieces.finish()


static func _train(parent: Node3D) -> void:
	var line := OceanLine.new()
	line._spawn_train(1.0, 0, 1)
	var train := line.get_child(0) as Node3D
	line.remove_child(train)
	line.free()
	train.transform = Transform3D.IDENTITY
	parent.add_child(train)


static func _place(parent: Node3D, source: String) -> void:
	var builder := load(source) as GDScript
	if builder:
		parent.add_child(builder.new())
