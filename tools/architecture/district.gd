extends Node3D

## The Aster Link frontage from the architectural previews and its adjoining exhibition streets.
const Terrain := preload("res://scripts/world/terrain.gd")
const Roads := preload("res://scripts/roads/road_builder.gd")
const Street := preload("res://scripts/streetscape/streetscape_builder.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Walkers := preload("res://scripts/life/pedestrians.gd")
const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")
const BrowserCatalog := preload("res://tools/asset_browser_catalog.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Buildings := preload("res://scripts/buildings/building_builder.gd")

const Architecture := preload("res://scripts/buildings/architecture_library.gd")
const Explorer := preload("res://scripts/player/explorer.gd")

# Centre X, centre Z and yaw in degrees. Frontages on the south sidewalk face across the street.
const FRONTAGES := {
	"seafoam_cycles": Vector3(-32.8, 16.4, 0), "aliso_court": Vector3(-18.1, 17.0, 0),
	"citrus_market": Vector3(-2.2, 17.3, 0), "side_b_records": Vector3(12.4, 18.7, 0),
	"solstice_cinema": Vector3(32.8, 26.4, 0), "paper_nautilus": Vector3(53.8, 19.8, 0),
	"cypress_firehouse": Vector3(91, 20.1, 0), "civic_tide_library": Vector3(122, 23.3, 0),
	"manta_diner": Vector3(-6, -19.3, 180), "point_relay_garage": Vector3(40, -28, 180),
	"bayglass_florist": Vector3(88, -18.5, 180), "windward_motel": Vector3(117, -23.8, 180),
	"aster_skywalk": Vector3(154, 0, 90), "twin_gate": Vector3(310, 120, 10),
	"marina_rotunda": Vector3(170, -60, 170), "suncrest_exchange": Vector3(156, 80, 0),
	"strand_flatiron": Vector3(230, -41, 135),
	"terrace_court": Vector3(96, 93, 65), "tidal_spire": Vector3(257, 36, 15),
	"cabrillo_station": Vector3(205, 20.5, 0), "kestrel_house": Vector3(233, 18.1, 0),
}
const CARS := {
	"pacifica_wagon": Vector3(-2.4, 6.35, -90), "caprietta": Vector3(20.8, 6.35, -90),
	"harbor_van": Vector3(51, 6.32, -90), "sunline_taxi": Vector3(35, -6.32, 90),
	"agave_lx": Vector3(94, 6.34, -90), "juniper": Vector3(7, -6.32, 90),
	"nacre_barchetta": Vector3(-6, -2.2, 90), "baylink_shuttle": Vector3(116, 2.4, -90),
	"breakwater_pickup": Vector3(180, 6.35, -90), "corona": Vector3(131, -2.6, 90),
	"vela_spider": Vector3(103, 6.35, -90), "sundial": Vector3(171, 2.6, -90),
}


# These two engineering works need their own sites outside the frontage rows.
const ENGINEERING := {
	"northspan_crossing": Vector3(-355, 149, 0),
	"golden_stack": Vector3(-600, 116, 0),
}

var photo_mode := false
var collection := Node3D.new()
var explorer := Explorer.new()
var lighting := Lighting.new()


func _ready() -> void:
	if not photo_mode:
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		_fit_window()
	add_child(lighting)
	Terrain.build(self)
	var layout := Layout.generate()
	var skyline: Array = []
	for lot: Dictionary in layout.lots:
		var at: Vector3 = lot.position
		if (at.x > 365 or at.z > 178) and at.x > -100 and at.x < 970 and at.z > -250 and at.z < 630:
			skyline.append(lot)
	Buildings.build(self, skyline, null, false)
	var roads := [
		{"id": "display_avenue", "kind": "street", "width": 15, "sidewalk": 4.9, "lanes": 2,
			"points": PackedVector3Array([Vector3(-160, 0, 0), Vector3(290, 0, 0)])},
		{"id": "display_cross", "kind": "street", "width": 10, "sidewalk": 2.5,
			"points": PackedVector3Array([Vector3(72, 0, -110), Vector3(72, 0, 130)])},
	]
	for side: int in [-1, 1]:
		roads.append({"id": "link_walk_%d" % side, "kind": "promenade", "width": 19,
				"points": PackedVector3Array([Vector3(154, 0, side * 11), Vector3(154, 0, side * 27)])})
	if not photo_mode:
		roads[0].points[0] = Vector3(-490, 0, 0)
		roads.append(_street("tower_street", Vector2(-490, -96), Vector2(72, -96)))
		roads.append(_street("harbor_street", Vector2(-503, 116), Vector2(72, 116)))
		roads.append(_street("west_cross", Vector2(-244, -110), Vector2(-244, 139)))
		roads.append(_bridge_approach("northspan_east", PackedVector2Array([
				Vector2(-275.2, 140.86), Vector2(-256, 135.2), Vector2(-229, 128),
				Vector2(-210, 122), Vector2(-195, 116)])))
		roads.append(_bridge_approach("northspan_west", PackedVector2Array([
				Vector2(-434.8, 152.77), Vector2(-458, 156.5), Vector2(-473, 157),
				Vector2(-484, 152), Vector2(-489, 144), Vector2(-487, 134),
				Vector2(-480, 125), Vector2(-467, 116)])))
	Roads.build(self, roads, Terrain.surface_at)
	collection.name = "Architecture"
	add_child(collection)
	for id: String in FRONTAGES:
		_place_building(id, FRONTAGES[id])
	if not photo_mode:
		_add_west_district()
	for model: Dictionary in Vehicles.named(CARS.keys()):
		var instance := Node3D.new()
		BrowserCatalog.build_vehicle(instance, model)
		_place(self, instance, CARS[model.id], .13)

	var props: Array[Dictionary] = []
	for side: int in [-1, 1]:
		var z := side * 8.15
		for i in 16:
			var x := -57.0 + i * 19.0 + (7.0 if side < 0 else 0.0)
			if absf(x - 72.0) < 9.0 or absf(x - 154.0) < 8.0:
				continue
			props.append({"kind": "palm" if i % 3 != 1 else "tree", "position": _ground(x, z, .28),
				"variant": i % 4, "rotation": i * 1.24, "scale": .90 + (i % 3) * .10})
			if i % 2 == 0:
				props.append({"kind": "boulevard_lamp", "position": _ground(x + 4.5, z, .28),
					"rotation": 0.0 if side > 0 else PI})
	for detail: Array in [["bicycle", 7.1, 8.3], ["hydrant", -9.5, 8.0],
			["bench", 47.6, 8.65], ["traffic_light", 66.0, 8.1], ["bin", 42.6, 8.15]]:
		props.append({"kind": detail[0], "position": _ground(detail[1], detail[2], .28)})
	if not photo_mode:
		_add_street_furniture(props)
	Street.build(self, props)

	add_child(explorer)
	if photo_mode:
		explorer.set_physics_process(false)
		explorer.set_process_unhandled_input(false)
		explorer.camera.far = 4000
		photo_view(false)
	else:
		explorer.lighting_toggled.connect(lighting.toggle_evening)
		explorer.district_selected.connect(_visit)
		_show_controls()
		_visit(0)
	var people := Walkers.new()
	add_child(people)
	people.setup({"roads": roads, "leisure_routes": [
		PackedVector2Array([Vector2(-45, 9.6), Vector2(63, 9.6)]),
		PackedVector2Array([Vector2(-45, -10.0), Vector2(63, -10.0)]),
		PackedVector2Array([Vector2(82, 9.8), Vector2(189, 9.8)]),
		PackedVector2Array([Vector2(82, -10.0), Vector2(189, -10.0)]),
	]}, explorer)
	lighting.follow(explorer.camera, Street.street_lights(props), null)
	if not photo_mode:
		print("ARCHITECTURE_DISTRICT models=%d window=%s" % [collection.get_child_count(), get_window().size])


func _ground(x: float, z: float, lift: float) -> Vector3:
	return Vector3(x, Terrain.surface_at(x, z) + lift, z)


func _fit_window() -> void:
	preload("res://tools/preview_window.gd").fit(get_window(), "--tour-resolution=")


func _place(parent: Node3D, instance: Node3D, site: Vector3, lift: float) -> void:
	instance.position = _ground(site.x, site.y, lift)
	instance.rotation.y = deg_to_rad(site.z)
	parent.add_child(instance)


func _street(id: String, from: Vector2, to: Vector2) -> Dictionary:
	return {"id": id, "kind": "street", "width": 15, "sidewalk": 4.9, "lanes": 2,
			"points": PackedVector3Array([Vector3(from.x, 0, from.y), Vector3(to.x, 0, to.y)])}


func _bridge_approach(id: String, route: PackedVector2Array) -> Dictionary:
	var length := 0.0
	for i in range(1, route.size()):
		length += route[i].distance_to(route[i - 1])
	# Both ends of the cambered Northspan deck meet their abutments 9.65 m above its datum.
	var site: Vector3 = ENGINEERING.northspan_crossing
	var top := Terrain.surface_at(site.x, site.y) + .28 + 9.70
	var distance := 0.0
	var points := PackedVector3Array()
	for i in route.size():
		if i > 0:
			distance += route[i].distance_to(route[i - 1])
		var point := route[i]
		var rise := (top - Terrain.surface_at(point.x, point.y) - Roads.DECK - .018) * (1.0 - distance / length)
		points.append(Vector3(point.x, maxf(0, rise), point.y))
	return {"id": id, "kind": "ramp", "width": 14.4, "sidewalk": 3.2, "lanes": 4, "points": points}


func _building(id: String) -> Node3D:
	var path := "res://assets/roads/northspan_crossing.tscn" if id == "northspan_crossing" else "res://assets/architecture/%s.glb" % id
	var scene := load(path) as PackedScene
	var instance := scene.instantiate() as Node3D
	instance.name = id
	return instance


func _place_building(id: String, site: Vector3) -> void:
	_place(collection, _building(id), site, .28)


func _add_west_district() -> void:
	for id: String in ENGINEERING:
		_place_building(id, ENGINEERING[id])
	_frontage_row("Жильё", 0, -46, 1, 2.8)
	_frontage_row("Магазин", 0, -46, -1, 2.8)
	_frontage_row("Общественное здание", 0, -259, 0, 5.0)
	_frontage_row("Высотка", -96, -45, 0, 8.0)
	_frontage_row("Инфраструктура", 116, -10, 0, 5.0)


func _frontage_row(category: String, street_z: float, east_edge: float, side: int, gap: float) -> void:
	var south := east_edge
	var north := east_edge
	for entry: Dictionary in Architecture.MODELS:
		var id: String = entry.id
		if entry.category != category or FRONTAGES.has(id) or ENGINEERING.has(id):
			continue
		# On a two-sided street, use the shorter row. Measure the rotated facade before moving it.
		var faces_north := side > 0 or (side == 0 and south >= north)
		var instance := _building(id)
		instance.rotation.y = 0.0 if faces_north else PI
		collection.add_child(instance)
		var visual := instance as MeshInstance3D
		if not visual:
			visual = instance.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
		var bounds := visual.global_transform * visual.get_aabb()
		var x := (south if faces_north else north) - bounds.end.x
		var curb := street_z + (12.6 if faces_north else -12.6)
		var z := curb - (bounds.position.z if faces_north else bounds.end.z)
		instance.position = Vector3(x, Terrain.surface_at(x, curb) + .28, z)
		if faces_north:
			south = x + bounds.position.x - gap
		else:
			north = x + bounds.position.x - gap


func _add_street_furniture(props: Array[Dictionary]) -> void:
	for z: float in [0, -96, 116]:
		for side: int in [-1, 1]:
			for i in 12:
				var x := -57.0 - i * 32.0 + side * 4.0
				if absf(x + 244.0) < 14 or (z == 0 and x > -75):
					continue
				var verge := z + side * 8.3
				props.append({"kind": "palm" if i % 3 == 0 else "tree", "position": _ground(x, verge, .28),
						"variant": i % 4, "scale": .85, "rotation": i * .65})
				if i % 2 == 0:
					props.append({"kind": "marina_streetlamp", "position": _ground(x - 5.5, verge, .28),
							"rotation": 0.0 if side > 0 else PI})
	for detail: Array in [["palisade_bench", -97.0, 8.7], ["mission_recycling_bin", -99.5, 8.6],
			["ocean_bus_shelter", -169.0, 10.4], ["paseo_refill", -142.0, -10.0]]:
		props.append({"kind": detail[0], "position": _ground(detail[1], detail[2], .28)})


func photo_view(skyline: bool) -> void:
	if skyline:
		explorer.camera.fov = 64
		explorer.reveal(_ground(94, -4.5, 2.3 + Explorer.EYE_HEIGHT), _ground(174, 2.5, 12.5))
	else:
		explorer.camera.fov = 58
		explorer.reveal(_ground(-24.6, -9.6, .28 + Explorer.EYE_HEIGHT), _ground(16, 15, 6.2))


func _visit(index: int) -> void:
	match index:
		0: explorer.reveal(_ground(-44, -7, 9.5), _ground(27, 15.0, 5.3))
		1: explorer.reveal(_ground(-94, -7, 7.5), _ground(-142, 18, 3.8))
		2: explorer.reveal(_ground(-5, -290, 101), _ground(-130, -96, 66))
		3: explorer.reveal(_ground(-233, 108, 25), _ground(-331, 145, 15))


func _show_controls() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var hint := Label.new()
	hint.position = Vector2(18, 12)
	hint.text = "1  Бульвар Aster Link     2  Жилая улица     3  Башни     4  Инфраструктура\nWASD  Полёт     Q / E  Высота     F  Пешком / полёт     L  Освещение     Tab  Скрыть подсказку"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color("#203036"))
	hud.add_child(hint)
	explorer.hud_toggled.connect(func() -> void: hud.visible = not hud.visible)
