extends Node3D

const Terrain := preload("res://scripts/world/terrain.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Landmarks := preload("res://scripts/world/landmarks.gd")
const Buildings := preload("res://scripts/buildings/building_builder.gd")
const Roads := preload("res://scripts/roads/road_builder.gd")
const Streetscape := preload("res://scripts/streetscape/streetscape_builder.gd")
const Explorer := preload("res://scripts/player/explorer.gd")
const Hud := preload("res://scripts/ui/map_hud.gd")
const Waterfront := preload("res://scripts/districts/waterfront.gd")
const Neighborhoods := preload("res://scripts/districts/neighborhoods.gd")
const AsterGarden := preload("res://scripts/districts/aster_garden.gd")
const StrandDunes := preload("res://scripts/districts/strand_dunes.gd")
const Outer := preload("res://scripts/districts/outer_landmarks.gd")
const PalomaWheel := preload("res://scripts/districts/paloma_wheel.gd")
const OceanLine := preload("res://scripts/transit/ocean_line.gd")
const Traffic := preload("res://scripts/life/traffic.gd")
const Pedestrians := preload("res://scripts/life/pedestrians.gd")
const BayLaunch := preload("res://scripts/life/bay_launch.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const EstateSite := preload("res://scripts/world/estate_site.gd")
const LomasBluff := preload("res://scripts/districts/lomas_bluff.gd")
const LuxuryDistrict := preload("res://scripts/districts/luxury_district.gd")
const HeroEstate := preload("res://scripts/estates/hero_estate.gd")
const CityStreamer := preload("res://scripts/world/city_streamer.gd")
const SKY_SHADER := preload("res://shaders/coastal_sky.gdshader")
const SUN := Surfaces.SUN

var _layout: Dictionary
var _stats: Dictionary
var _explorer: CharacterBody3D
var _hud: CanvasLayer
var _transit: Node3D
var _traffic: Node3D
var _pedestrians: Node3D
var _places: Array
var _estate: Node3D
var _streamer := CityStreamer.new()


func _ready() -> void:
	var started := Time.get_ticks_msec()
	_atmosphere()
	_layout = Layout.generate()
	Outer.prepare(_layout)
	LuxuryDistrict.prepare(_layout)
	_layout["home_garage"] = EstateSite.garage_bay()
	_stats["terrain"] = Terrain.build(self)
	Waterfront.prepare(_layout)
	Layout.plant_aster_avenue(_layout.props)
	LomasBluff.plant_rim(_layout, Terrain.surface_at, Terrain.coast_distance, LuxuryDistrict._occupied)
	_stats["roads"] = Roads.build(self, _layout.roads, Terrain.surface_at)
	add_child(_streamer)
	_stats["buildings"] = Buildings.build(self, _layout.lots, _streamer)
	_stats["streetscape"] = Streetscape.build(self, _layout.props, _streamer)
	Landmarks.build(self, _layout)
	_stats["waterfront"] = Waterfront.build(self, _layout)
	Terrain.set_mooring_contacts(self, _stats.waterfront.moored_hulls)
	_stats.waterfront.erase("moored_hulls")
	_layout["leisure_routes"] = _stats.waterfront.leisure_routes + AsterGarden.build(self) + StrandDunes.build(self)
	_stats["neighborhoods"] = Neighborhoods.build(self, _layout)
	_stats["outer"] = Outer.build(self, _layout)
	_stats["lomas"] = LuxuryDistrict.build(self, _layout)
	_layout.leisure_routes.append_array(_stats.lomas.leisure_routes)
	_estate = HeroEstate.new()
	_estate.position = EstateSite.ORIGIN
	add_child(_estate)
	_places = _stats.outer.pois.duplicate()
	_places.append_array([
		{"name": "Колесо Палома", "at": PalomaWheel.VISITOR_POINT, "height": PalomaWheel.deck_height(),
			"color": Color("#ffc18a")},
		{"name": "Рынок Палома", "at": Vector2(53, -1007), "color": Color("#ffc18a")},
		{"name": "Площадь Тайд-Корт", "at": Vector2(820, -1008), "color": Color("#ffdba8")},
		{"name": "Марина Джунипер", "at": Vector2(1190, -989), "color": Color("#9adecf")},
		{"name": "Сад Астер", "at": Vector2(76.8, -744.2), "color": Color("#bfdfa0")},
		{"name": "Смотровая у дюн", "at": Vector2(683.0, -1193.0), "color": Color("#ffdba8")},
	])
	_places.append_array(_stats.lomas.pois)
	_places.append({"name": "Каса-де-ла-Гарса · дом героя", "at": EstateSite.GATE,
			"height": EstateSite.GRADE, "color": Color("#ffcf72"), "home": true})
	add_child(PalomaWheel.new())
	add_child(BayLaunch.new())
	_transit = OceanLine.new()
	add_child(_transit)
	_stats["transit"] = _transit.report()
	_explorer = Explorer.new()
	add_child(_explorer)
	_explorer.reveal(Vector3(554, 103, -1514), Vector3(-88, 42, -1015))
	_traffic = Traffic.new()
	add_child(_traffic)
	_stats["traffic"] = _traffic.setup(_layout, _explorer, _streamer)
	_streamer.follow(_explorer)
	_pedestrians = Pedestrians.new()
	add_child(_pedestrians)
	_stats["pedestrians"] = _pedestrians.setup(_layout, _explorer)
	_hud = Hud.new()
	_hud.explorer = _explorer
	_hud.transit = _transit
	_hud.estate = _estate
	_hud.roads = _layout.roads
	_hud.places = _places
	add_child(_hud)
	_explorer.map_toggled.connect(_hud.toggle_overview)
	_explorer.hud_toggled.connect(_hud.toggle_hud)
	_explorer.district_selected.connect(_visit)
	_explorer.interaction_requested.connect(_interact)
	_hud.overview_closed.connect(_hud.toggle_overview)
	_hud.district_selected.connect(_visit)
	_hud.station_selected.connect(_visit_station)
	_hud.place_selected.connect(_visit_place)
	_stats["build_ms"] = Time.get_ticks_msec() - started
	print("LUMA_BAY ", JSON.stringify(_stats))
	var args := OS.get_cmdline_user_args()
	if "--verify-map" in args:
		_verify.call_deferred()
	for arg in args:
		if arg.begins_with("--capture-map="):
			_capture.call_deferred(arg.trim_prefix("--capture-map="), args)


func _atmosphere() -> void:
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	get_viewport().use_taa = forward_plus
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("panorama", Surfaces.SKY)
	sky_material.set_shader_parameter("yaw", Surfaces.SKY_OFFSET)
	sky_material.set_shader_parameter("sun_vector", SUN)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("#c1cee4")
	settings.ambient_light_sky_contribution = 0.29
	settings.ambient_light_energy = 0.47 if forward_plus else 0.43
	settings.tonemap_mode = Environment.TONE_MAPPER_ACES
	settings.tonemap_exposure = 0.86
	settings.adjustment_enabled = true
	settings.adjustment_contrast = 1.035
	settings.adjustment_saturation = 1.045
	settings.fog_enabled = true
	settings.fog_light_color = Color("#b0c9df")
	settings.fog_light_energy = 0.79
	settings.fog_density = 0.00019
	settings.fog_sun_scatter = 0.12
	settings.fog_sky_affect = 0.025
	settings.ssao_enabled = forward_plus
	settings.ssao_radius = 1.45
	settings.ssao_intensity = 1.52
	settings.ssil_enabled = forward_plus
	settings.ssil_radius = 4.4
	settings.ssil_intensity = 0.35
	var atmosphere := WorldEnvironment.new()
	atmosphere.name = "CoastalAtmosphere"
	atmosphere.environment = settings
	add_child(atmosphere)
	var sun := DirectionalLight3D.new()
	sun.name = "AfternoonSun"
	sun.light_color = Color("#ffdfb8")
	sun.light_energy = 1.83 if forward_plus else 1.10
	sun.light_angular_distance = 0.54
	sun.light_specular = 0.46 if forward_plus else 0.35
	sun.directional_shadow_max_distance = 680.0
	sun.directional_shadow_split_1 = 0.045
	sun.directional_shadow_split_2 = 0.16
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_enabled = true
	add_child(sun)
	sun.look_at_from_position(SUN * 120.0, Vector3.ZERO)


func _visit(index: int) -> void:
	if index < 0 or index >= Layout.DISTRICTS.size():
		return
	_transit.release_rider()
	_explorer.visit(Layout.DISTRICTS[index])
	_close_overview()


func _visit_station(index: int) -> void:
	if index < 0 or index >= OceanLine.STOPS.size():
		return
	_transit.release_rider()
	var side: float = _transit.approach_side(index)
	var at := OceanLine.entrance(index, side) + Vector3.UP * 0.12
	_explorer.land_at(at, at + Vector3(7, 3.3, -2))
	_close_overview()


func _visit_place(index: int) -> void:
	if index < 0 or index >= _places.size():
		return
	_transit.release_rider()
	var place: Dictionary = _places[index]
	var point: Vector2 = place.at
	var height: float = place.get("height", Terrain.height_at(point.x, point.y))
	var center := Vector3(point.x, height, point.y)
	var focus: Vector3 = place.get("look_at", center + Vector3(0, 1.7, -9))
	if place.get("home", false):
		var floor_y := _surface_y(point, height + 1.5)
		if is_finite(floor_y):
			center.y = floor_y
		_explorer.land_at(center + Vector3.UP * 0.08, focus)
	elif _explorer.flying:
		_explorer.reveal(center + Vector3(26, 19, 48), place.get("look_at", center + Vector3(0, 3.5, -12)))
	else:
		var surface := _surface_y(point, height + 2.4)
		if is_finite(surface):
			center.y = surface
		_explorer.land_at(center + Vector3.UP * 0.12, focus)
	_close_overview()


func _interact() -> void:
	if not _explorer.riding and _estate.interact(_explorer):
		return
	_transit.interact(_explorer)


func _close_overview() -> void:
	if _hud.overview:
		_hud.toggle_overview()


func _verify() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var errors: Array[String] = []
	var towers := {}
	var houses := {}
	var road_length_km := 0.0
	for lot: Dictionary in _layout.lots:
		if lot.kind == "tower":
			towers[lot.variant] = true
		if lot.kind == "house":
			houses[lot.variant] = true
	for road: Dictionary in _layout.roads:
		var dry := true
		for i in range(1, road.points.size()):
			var a: Vector3 = road.points[i - 1]
			var b: Vector3 = road.points[i]
			var length := a.distance_to(b)
			road_length_km += length / 1000.0
			var pieces := maxi(1, ceili(length / 12.0))
			for j in range(pieces + 1):
				var road_point := a.lerp(b, j / float(pieces))
				if Terrain.height_at(road_point.x, road_point.z) + road_point.y < Terrain.SEA_LEVEL:
					dry = false
		if not dry:
			errors.append("Submerged centerline on " + road.id)
	if towers.size() < 10 or houses.size() < 30:
		errors.append("Building catalog is below the target.")
	if _stats.streetscape.skipped != 0:
		errors.append("Unknown streetscape type in the layout.")
	if _stats.roads.supports < 2:
		errors.append("The interchange has no elevated supports.")
	var height := Terrain.height_at(1380, 990)
	var upper := _surface_y(Vector2(1380, 990), height + 24.0)
	var lower := _surface_y(Vector2(1380, 990), height + 6.0)
	if not is_finite(upper) or not is_finite(lower) or upper - lower < 8.0:
		errors.append("Interchange layers do not have the expected collision clearance.")
	var vista_height := Terrain.height_at(-740, 990)
	var vista_upper := _surface_y(Vector2(-740, 990), vista_height + 22.0)
	var vista_lower := _surface_y(Vector2(-740, 990), vista_height + 5.0)
	if not is_finite(vista_upper) or not is_finite(vista_lower) or vista_upper - vista_lower < 7.0:
		errors.append("Vista Junction layers do not have the expected collision clearance.")
	var near_curb := Vector2(110.35, -752.2)
	var on_walk := Vector2(112.88, -752.2)
	var curb_ground := Terrain.surface_at(near_curb.x, near_curb.y)
	var walk_ground := Terrain.surface_at(on_walk.x, on_walk.y)
	var curb_rise := _surface_y(near_curb, curb_ground + 1.0) - curb_ground
	var walk_rise := _surface_y(on_walk, walk_ground + 1.0) - walk_ground
	if not is_finite(curb_rise) or not is_finite(walk_rise) or curb_rise < 0.145 or walk_rise - curb_rise < 0.072:
		errors.append("The Paloma crossing ramp does not have walkable grade collision.")
	for block: Vector2 in Layout.ASTER_MEDIANS:
		var z := (block.x + block.y) * 0.5
		var median_ground := Terrain.surface_at(100.0, z)
		var median := _surface_y(Vector2(100.0, z), median_ground + 0.56) - median_ground
		if not is_finite(median) or median < 0.35:
			errors.append("Missing Aster median collision at z=%s." % z)
		for x: float in [97.15, 102.85]:
			var lane_ground := Terrain.surface_at(x, z)
			var lane := _surface_y(Vector2(x, z), lane_ground + 0.28) - lane_ground
			if not is_finite(lane) or lane < 0.12 or lane > 0.23:
				errors.append("Obstructed Aster travel lane at x=%s, z=%s." % [x, z])
	var pier := _surface_y(Vector2(-60, -1370), 40.0)
	if not is_finite(pier) or pier <= Terrain.SEA_LEVEL:
		errors.append("Pier deck has no collision over the water.")
	var quay := _surface_y(Vector2(1649, -969), 24.0)
	if not is_finite(quay) or quay <= Terrain.SEA_LEVEL:
		errors.append("The cargo quay is below the waterline.")
	var tower := _surface_y(Vector2(-470, -677), 250.0)
	if not is_finite(tower) or tower - Terrain.height_at(-470, -677) < 70.0:
		errors.append("Atlas Exchange has no tower collision.")
	for district: Dictionary in Layout.DISTRICTS:
		if not is_finite(_surface_y(district.at, 300.0)):
			errors.append("No collision in " + district.en)
	for index in OceanLine.STOPS.size():
		for side in [-1, 1]:
			var platform := OceanLine.platform(index, side)
			var floor := _surface_y(Vector2(platform.x, platform.z), platform.y + 0.8)
			if not is_finite(floor) or absf(floor - OceanLine.PLATFORM_Y) > 0.18:
				errors.append("Missing platform collision at " + OceanLine.STOPS[index].en)
	var wheel_floor := _surface_y(PalomaWheel.VISITOR_POINT, PalomaWheel.deck_height() + 2.0)
	if not is_finite(wheel_floor) or absf(wheel_floor - PalomaWheel.deck_height()) > 0.12:
		errors.append("The Paloma Wheel deck has no collision over the water.")
	if _stats.transit.trains != 2 or _stats.traffic.models != 7:
		errors.append("Transit or street traffic catalog failed to build.")
	if _stats.pedestrians.walkers == 0 or _stats.traffic.active_cars == 0:
		errors.append("There are no moving pedestrians or road vehicles.")
	var world_area := (Terrain.EAST - Terrain.WEST) * (Terrain.SOUTH - Terrain.NORTH) / 1e6
	_streamer.warm_at(_explorer.camera.global_position)
	var stream: Dictionary = _streamer.report()
	if stream.active_instances <= 0 or stream.active_instances >= stream.total_instances or stream.queue_cells != 0:
		errors.append("Streaming did not settle on a local subset at the starting camera.")
	var studio := Vector2(EstateSite.ORIGIN.x, EstateSite.ORIGIN.z - 5.0)
	var lower_room := _surface_y(studio, EstateSite.ORIGIN.y - 3.8)
	if not is_finite(lower_room) or absf(lower_room - (EstateSite.ORIGIN.y - 4.8)) > 0.1:
		errors.append("The hillside intersects the studio floor beneath the pool.")
	var gate_height := _surface_y(EstateSite.GATE, EstateSite.GRADE + 1.4)
	if not is_finite(gate_height) or absf(gate_height - EstateSite.GRADE) > 0.45:
		errors.append("The home marker has no foot-level arrival at the gate.")
	var home: Dictionary = _estate.report()
	if _stats.lomas.penthouses == 0 or _stats.lomas.villas == 0 or home.rooms.size() < 7 or _stats.traffic.get("garage_car", "") == "":
		errors.append("The Lomas residences or the player's garage did not finish loading.")
	print("MAP_CHECK ", JSON.stringify({
		"area_km2": world_area, "land_km2": _stats.terrain.land_km2,
		"unique_towers": towers.size(), "unique_houses": houses.size(),
		"road_km": snappedf(road_length_km, 0.01), "districts": Layout.DISTRICTS.size(),
		"bayline_clearance_m": snappedf(upper - lower, 0.01),
		"vista_clearance_m": snappedf(vista_upper - vista_lower, 0.01),
		"monorail_stations": _stats.transit.stations, "landmark_markers": _places.size(),
		"car_models": _stats.traffic.models, "lomas_villas": _stats.lomas.villas,
		"lomas_penthouses": _stats.lomas.penthouses, "hero_estate": home.name, "estate_rooms": home.rooms.size(),
		"garage_car": _stats.traffic.get("garage_car", ""), "studio_floor_y": snappedf(lower_room, 0.01),
		"streaming": stream, "errors": errors}))
	get_tree().quit(0 if errors.is_empty() else 1)


func _surface_y(point: Vector2, height: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x, height, point.y),
			Vector3(point.x, -100.0, point.y))
	ray.exclude = [_explorer.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else float(hit.position.y)


func _capture(path: String, args: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Map capture requires a rendering display driver.")
		get_tree().quit(1)
		return
	_explorer.set_physics_process(false)
	if "--overview" in args:
		_hud.toggle_overview()
	elif "--with-hud" not in args:
		_hud.toggle_hud()
	if "--street" in args:
		_explorer.reveal(Vector3(81, 11.6, -756), Vector3(-22, 44, -492))
	if "--harbor" in args:
		_explorer.reveal(Vector3(1522, 54, -757), Vector3(1630, 11, -926))
	if "--hills" in args:
		_explorer.reveal(Vector3(-1543, 119, 497), Vector3(-983, 58, 510))
	if "--interchange" in args:
		_explorer.reveal(Vector3(1716, 207, 1356), Vector3(1376, 9, 994))
	if "--aerial" in args:
		_explorer.reveal(Vector3(-2215, 1510, -1805), Vector3(82, 0, 16))
	_streamer.warm_at(_explorer.camera.global_position)
	for i in range(9):
		await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	var error := shot.save_png(path)
	if error != OK:
		push_error("Could not save map capture: " + error_string(error))
	get_tree().quit(error)
