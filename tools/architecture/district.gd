extends Node3D

## The Aster Link frontage from the architectural previews and its adjoining exhibition streets.
const Roads := preload("res://scripts/roads/city_road_network.gd")
const RoadKit := preload("res://scripts/roads/kit_layout.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")
const Architecture := preload("res://scripts/buildings/architecture_library.gd")
const Explorer := preload("res://scripts/player/visitor.gd")
const GROUNDS := Rect2(-795, -345, 1325, 665)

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
	"northspan_crossing": Vector3(-385, 232, 0),
	"golden_stack": Vector3(-670, 124, 0),
}
# West of the cross street, the two housing rows face one another on Tower Street.
const WEST_APARTMENTS := [
	"nopal_corner", "bayshore_flats", "mariposa_walkup", "azahar_dingbat", "canal_gardens", "corte_mirto",
]
const WEST_HOUSES := ["mesa_starter", "loma_block_house", "silt_creek_house", "delta_singlewide"]
# Clear the bridge approach at x = -283 and keep the three open workshops together.
const HARBOR_WORKSHOPS := [
	"alondra_airworks", "rivet_truck_works", "redwood_joinery", "toro_salvage", "pelago_boatyard",
	"intermodal_stack",
]
const HARBOR_PLANTS := [
	"cinder_steam_plant", "costa_bottling", "frostline_cold_store", "arroyo_batch_plant", "gaviota_grain",
]
const SKYLINE := {
	"bellweather_tower": Vector3(366, -71, -18), "caldera_commons": Vector3(436, -120, 25),
	"oceanic_labs": Vector3(397, 12, 9), "vermilion_tower": Vector3(476, 62, -23),
	"pacific_plaza": Vector3(414, 135, 14), "paloma_pyramid": Vector3(354, 205, -8),
	"suncrest_exchange": Vector3(231, 236, 35),
}

var photo_mode := false
var collection := Node3D.new()
var explorer := Explorer.new()
var lighting := Lighting.new()
var network := {}
var emitters: Array[Dictionary] = []
var parcels := Node3D.new()
var parcel_finish: StandardMaterial3D


func _ready() -> void:
	if not photo_mode:
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		_fit_window()
	add_child(lighting)
	_foundation()
	parcels.name = "FrontagePaving"
	add_child(parcels)
	parcel_finish = Roads.Profile.material(Roads.Profile.SIDEWALK).duplicate()
	parcel_finish.uv1_triplanar = true
	parcel_finish.uv1_world_triplanar = true
	parcel_finish.uv1_scale = Vector3.ONE * .35
	var roads := [
		{"id": "display_avenue", "kind": "avenue", "width": 14.46, "sidewalk": 5.17, "lanes": 4,
			"points": PackedVector3Array([Vector3(-490, 0, 0), Vector3(290, 0, 0)])},
		{"id": "display_cross", "kind": "street", "width": 10, "sidewalk": 2.5,
			"points": PackedVector3Array([Vector3(72, 0, -110), Vector3(72, 0, 130)])},
	]
	for side: int in [-1, 1]:
		roads.append({"id": "link_walk_%d" % side, "kind": "promenade", "width": 19,
				"points": PackedVector3Array([Vector3(154, 0, side * 11), Vector3(154, 0, side * 27)])})
	roads.append(_street("tower_street", Vector2(-490, -96), Vector2(72, -96)))
	roads.append(_street("harbor_street", Vector2(-466, 116), Vector2(72, 116)))
	roads.append(_street("west_cross", Vector2(-244, -110), Vector2(-244, 139)))
	roads.append_array(bridge_approaches())
	network = Roads.build(self, roads, _grade)
	collection.name = "Architecture"
	add_child(collection)
	for id: String in FRONTAGES:
		_place_building(id, FRONTAGES[id])
	_add_west_district()
	var skyline := Node3D.new()
	skyline.name = "Skyline"
	add_child(skyline)
	for id: String in SKYLINE:
		_place(skyline, _building(id), SKYLINE[id], 0)
	for model: Dictionary in Vehicles.named(CARS.keys()):
		var instance := Node3D.new()
		Vehicles.instantiate_model(instance, model)
		var site: Vector3 = CARS[model.id]
		_place(self, instance, site, Roads.Profile.EDGE_LEVEL + Roads.Profile.CROWN * (1.0 - absf(site.y) / 7.23))

	for side: int in [-1, 1]:
		var z := side * 8.55
		for i in 15:
			var x := -57.0 + i * 19.0 + (7.0 if side < 0 else 0.0)
			if absf(x - 72.0) < 17.0 or absf(x - 154.0) < 10.0:
				continue
			if i % 3 != 1:
				_furniture("cabrillo_planter", x, z, 0)
			if i % 2 == 0:
				_furniture("marina_streetlamp", x + 4.5, z, 0 if side > 0 else PI)
	for detail: Array in [["valencia_bike_rack", 7.1, 8.5], ["mirador_hydrant", -9.5, 8.0],
			["palisade_bench", 47.6, 8.65], ["mission_recycling_bin", 42.6, 8.15]]:
		_furniture(detail[0], detail[1], detail[2], 0)
	_add_street_furniture()

	explorer.bounds = GROUNDS
	explorer.viewpoint_count = 5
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
	lighting.follow(explorer.camera, emitters, null)
	if not photo_mode:
		print("ARCHITECTURE_DISTRICT models=%d window=%s" % [collection.get_child_count(), get_window().size])


static func _grade(_x: float, _z: float) -> float:
	return 0.0


static func _ground(x: float, z: float, lift: float) -> Vector3:
	return Vector3(x, lift, z)


func _foundation() -> void:
	var body := StaticBody3D.new()
	body.name = "ExhibitionGround"
	var center := GROUNDS.get_center()
	body.position = Vector3(center.x, -.4, center.y)
	add_child(body)
	var box := BoxMesh.new()
	box.size = Vector3(GROUNDS.size.x, .8, GROUNDS.size.y)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color("#aba38e")
	sand.roughness = .98
	var model := MeshInstance3D.new()
	model.mesh = box
	model.material_override = sand
	body.add_child(model)
	var shape := BoxShape3D.new()
	shape.size = box.size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


func _fit_window() -> void:
	preload("res://tools/preview_window.gd").fit(get_window(), "--tour-resolution=")


func _place(parent: Node3D, instance: Node3D, site: Vector3, lift: float) -> void:
	instance.position = _ground(site.x, site.y, lift)
	instance.rotation.y = deg_to_rad(site.z)
	parent.add_child(instance)


func _street(id: String, from: Vector2, to: Vector2) -> Dictionary:
	return {"id": id, "kind": "street", "width": 15, "sidewalk": 4.9, "lanes": 2,
			"points": PackedVector3Array([Vector3(from.x, 0, from.y), Vector3(to.x, 0, to.y)])}


func bridge_approaches() -> Array[Dictionary]:
	return [
		_bridge_approach("northspan_east", 1, PackedVector2Array([
				Vector2(-260, 204), Vector2(-256, 190), Vector2(-258, 176), Vector2(-269, 164),
				Vector2(-280, 150), Vector2(-283, 135), Vector2(-283, 116)])),
		_bridge_approach("northspan_west", 0, PackedVector2Array([
				Vector2(-514, 240), Vector2(-530, 231), Vector2(-539, 215), Vector2(-540, 195),
				Vector2(-535, 173), Vector2(-523, 146), Vector2(-509, 128), Vector2(-493, 117),
				Vector2(-482, 116), Vector2(-466, 116)])),
	]


func _bridge_approach(id: String, slot: int, link: PackedVector2Array) -> Dictionary:
	var site: Vector3 = ENGINEERING.northspan_crossing
	var bridge := Transform3D(Basis(Vector3.UP, deg_to_rad(site.z)), _ground(site.x, site.y, 0))
	var port := bridge * RoadKit.local_port("northspan_crossing", slot)
	var datum := Vector2(port.origin.x, port.origin.z)
	var tangent := Vector2(port.basis.x.x, port.basis.x.z)
	var route := PackedVector2Array([datum, datum + tangent * 32.0])
	route.append_array(link)
	var length := 0.0
	for i in range(1, route.size()):
		length += route[i].distance_to(route[i - 1])
	var distance := 0.0
	var points := PackedVector3Array()
	for i in route.size():
		if i > 0:
			distance += route[i].distance_to(route[i - 1])
		var point := route[i]
		var rise := (port.origin.y - Roads.Profile.EDGE_LEVEL) * (1.0 - distance / length)
		points.append(Vector3(point.x, maxf(0, rise), point.y))
	return {"id": id, "kind": "ramp", "width": 14.46, "sidewalk": 3.54, "lanes": 4, "points": points, "start_port": port}


func _building(id: String) -> Node3D:
	var path := "res://assets/roads/northspan_crossing.tscn" if id == "northspan_crossing" else "res://assets/architecture/%s.glb" % id
	var scene := load(path) as PackedScene
	var instance := scene.instantiate() as Node3D
	instance.name = id
	return instance


func _place_building(id: String, site: Vector3) -> void:
	var instance := _building(id)
	var frontage := id != "aster_skywalk" and absf(site.y) < 33.0
	_place(collection, instance, site, .28 if frontage else 0)
	if frontage:
		_pave_frontage(instance, 0.0, 1 if site.y > 0 else -1)


func _add_west_district() -> void:
	for id: String in ENGINEERING:
		_place_building(id, ENGINEERING[id])
	_place_row(WEST_APARTMENTS, -96, -259, 1, 2.2)
	_place_row(WEST_HOUSES, -96, -264, -1, 5.5)
	_place_row(HARBOR_WORKSHOPS, 116, -301, 1, 5.0)
	_place_row(HARBOR_PLANTS, 116, -261, -1, 5.0)
	_frontage_row("Жильё", 0, -46, 1, 2.8)
	_frontage_row("Магазин", 0, -46, -1, 2.8)
	_frontage_row("Общественное здание", 0, -259, 0, 5.0)
	_frontage_row("Высотка", -96, -45, 0, 8.0)
	# Reserve the incline beside Cabrillo, clear of West Cross. Its entrance
	# landing sits 16 cm above the origin and must meet the sidewalk.
	_place_row(["vista_funicular"], 116, 40, -1, 5.0, .16)
	_frontage_row("Инфраструктура", 116, -10, 0, 5.0)


func _frontage_row(category: String, street_z: float, east_edge: float, side: int, gap: float) -> void:
	var ids: Array[String] = []
	for entry: Dictionary in Architecture.MODELS:
		if entry.category == category and not collection.has_node(NodePath(entry.id)):
			ids.append(entry.id)
	_place_row(ids, street_z, east_edge, side, gap)


func _place_row(ids: Array, street_z: float, east_edge: float, side: int, gap: float, landing := 0.) -> void:
	var south := east_edge
	var north := east_edge
	for id: String in ids:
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
		instance.position = Vector3(x, Roads.Profile.WALK_LEVEL - landing, z)
		_pave_frontage(instance, street_z, 1 if faces_north else -1)
		if faces_north:
			south = x + bounds.position.x - gap
		else:
			north = x + bounds.position.x - gap


func _pave_frontage(building: Node3D, street_z: float, side: int) -> void:
	# The property and pavement share a datum from the kerb to the building's
	# own doorstep. Leave the cross streets open through each exhibition row.
	var visual := building as MeshInstance3D
	if not visual:
		visual = building.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	var box := visual.global_transform * visual.get_aabb()
	var west := box.position.x
	var east := box.end.x
	for crossing: Vector2 in [Vector2(-244, 12.4), Vector2(72, 7.5)]:
		if box.get_center().x <= crossing.x:
			east = minf(east, crossing.x - crossing.y)
		else:
			west = maxf(west, crossing.x + crossing.y)
	var front := street_z + side * 12.4
	var back := box.end.z if side > 0 else box.position.z
	if east <= west or (back - front) * side <= 0:
		return
	var top := Roads.Profile.WALK_LEVEL - .01
	var slab := StaticBody3D.new()
	slab.name = building.name
	slab.position = Vector3((west + east) * .5, top * .5, (front + back) * .5)
	parcels.add_child(slab, true)
	var paving := BoxMesh.new()
	paving.size = Vector3(east - west, top, absf(back - front))
	var model := MeshInstance3D.new()
	model.mesh = paving
	model.material_override = parcel_finish
	slab.add_child(model)
	var shape := BoxShape3D.new()
	shape.size = paving.size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	slab.add_child(collision)


func _furniture(id: String, x: float, z: float, yaw: float) -> void:
	var scene := load("res://assets/streetscape/%s.glb" % id) as PackedScene
	var item := scene.instantiate() as Node3D
	item.position = _ground(x, z, Roads.Profile.WALK_LEVEL)
	item.rotation.y = yaw
	add_child(item, true)
	if id == "marina_streetlamp":
		emitters.append({"at": item.to_global(Vector3(0, 3.50, -.39)),
			"beam": item.basis * Vector3(0, -1, -.28), "scale": 1.0, "boulevard": false})


func _add_street_furniture() -> void:
	for z: float in [0, -96, 116]:
		for side: int in [-1, 1]:
			for i in 12:
				var x := -57.0 - i * 32.0 + side * 4.0
				if absf(x + 244.0) < 14 or (z == 0 and x > -75):
					continue
				var verge := z + side * 8.3
				if i % 3 == 0:
					_furniture("cabrillo_planter", x, verge, 0)
				if i % 2 == 0:
					_furniture("marina_streetlamp", x - 5.5, verge, 0 if side > 0 else PI)
	for detail: Array in [["palisade_bench", -97.0, 8.7], ["mission_recycling_bin", -99.5, 8.6],
			["ocean_bus_shelter", -169.0, 10.4], ["paseo_refill", -142.0, -10.0]]:
		_furniture(detail[0], detail[1], detail[2], 0)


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
		1: explorer.reveal(_ground(-347, -94, 6.3), _ground(-301, -96, 4.2))
		2: explorer.reveal(_ground(-5, -290, 101), _ground(-130, -96, 66))
		3: explorer.reveal(_ground(-235, 181, 32), _ground(-355, 230, 15))
		4: explorer.reveal(_ground(-296, 112, 6.2), _ground(-337, 127, 3.9))


func _show_controls() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var hint := Label.new()
	hint.position = Vector2(18, 12)
	hint.text = "1  Бульвар Aster Link     2  Жилая улица     3  Башни     4  Инфраструктура     5  Промзона\nWASD  Полёт     Q / E  Высота     F  Пешком / полёт     L  Освещение     Tab  Скрыть подсказку"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color("#203036"))
	hud.add_child(hint)
	explorer.hud_toggled.connect(func() -> void: hud.visible = not hud.visible)
