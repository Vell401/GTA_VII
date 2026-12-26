extends Node3D

const Clock := preload("res://scripts/world/time_of_day.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const ShopfrontLighting := preload("res://scripts/world/shopfront_lighting.gd")
const MAX_LAMPS := 14
const LIGHTMAP_END := 72.0
const SHADOW_LAMPS := 4
const MAX_HEADLIGHTS := 6
const LAMP_DISTANCE := 195.0
const HEADLIGHT_DISTANCE := 78.0
const UPDATE_INTERVAL := 0.12
const KIT_FIXTURES := {
	"northspan": {"boulevard": true, "range": 21.0, "energy": 5.2, "angle": 66.0, "color": Color("#ffd6a2"), "height": 6.28, "footprint": 14.5},
	"boulevard": {"boulevard": true, "range": 29.0, "energy": 5.4, "angle": 66.0, "color": Color("#ffd299"), "height": 6.98, "footprint": 15.0},
	"marina": {"boulevard": false, "range": 14.0, "energy": 3.3, "angle": 61.0, "color": Color("#ffcd96"), "height": 3.64, "footprint": 10.6},
	"tunnel": {"boulevard": false, "range": 15.0, "energy": 4.0, "angle": 62.0, "color": Color("#ffead0"), "height": 4.0, "footprint": 10.8},
}

var evening := false
var time_minutes := Clock.DAY_MINUTES
var road_lamps_only := false
var _environment: Environment
var _sun: DirectionalLight3D
var _camera: Camera3D
var _traffic: Node3D
var _emitters: Array[Dictionary] = []
var _lamps: Array[SpotLight3D] = []
var _headlights: Array[SpotLight3D] = []
var _shops: ShopfrontLighting
var _headlight_cars: Array = []
var _day_headlights := false
var _beam_car: Node3D
var _beam_reach := 40.0
var _beam_opening := 0.0
var _beam_probe: PhysicsRayQueryParameters3D
var _forward_plus := false
var _until_update := 0.0
var _large_plan := false
var _overview := false
var selected_placement := Callable()
var _lamp_cells: Dictionary[StringName, LampGrid] = {}


func _ready() -> void:
	_forward_plus = RenderingServer.get_current_rendering_method() == "forward_plus"
	if road_lamps_only:
		name = "RoadLampPool"
		set_process(DisplayServer.get_name() != "headless")
		return
	name = "CoastalLighting"
	add_to_group(&"coastal_light_host")
	_notify_road_networks()
	_environment = Environment.new()
	_sun = DirectionalLight3D.new()
	_shops = ShopfrontLighting.new()
	_shops.name = "Shopfronts"
	add_child(_shops)
	get_viewport().use_taa = _forward_plus

	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://shaders/coastal_sky.gdshader")
	sky_material.set_shader_parameter("panorama", Surfaces.SKY)
	sky_material.set_shader_parameter("yaw", Surfaces.SKY_OFFSET)
	var sky := preload("res://scripts/world/sky_resource.gd").create()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_environment.adjustment_enabled = true
	_environment.adjustment_contrast = 1.035
	_environment.adjustment_saturation = 1.045
	_environment.fog_enabled = true
	_environment.ssao_enabled = _forward_plus
	_environment.ssao_radius = 1.45
	_environment.ssao_intensity = 1.52
	_environment.ssil_enabled = _forward_plus
	_environment.ssil_radius = 4.4
	_environment.ssil_intensity = 0.35
	_environment.glow_intensity = 0.28
	_environment.glow_hdr_threshold = 1.05
	var atmosphere := WorldEnvironment.new()
	atmosphere.name = "CoastalAtmosphere"
	atmosphere.environment = _environment
	add_child(atmosphere)

	_sun.name = "AfternoonSun"
	_sun.directional_shadow_split_2 = 0.16
	_sun.directional_shadow_split_3 = 0.42
	_sun.directional_shadow_blend_splits = true
	set_flight_shadows(false)
	add_child(_sun)
	set_process(DisplayServer.get_name() != "headless")
	set_evening("--evening" in OS.get_cmdline_user_args())


func _exit_tree() -> void:
	_lamp_cells.clear()
	if not road_lamps_only:
		_notify_road_networks()


func _notify_road_networks() -> void:
	get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED | SceneTree.GROUP_CALL_UNIQUE,
			&"road_kit_network", &"_sync_standalone")


func follow(camera: Camera3D, emitters: Array[Dictionary], traffic: Node3D,
		shop_lights: Array[Dictionary] = []) -> void:
	_camera = camera
	_emitters = emitters
	_traffic = traffic
	_shops.configure(shop_lights)
	if evening or _day_headlights or get_tree().has_group(&"road_kit_day_lamp"):
		_refresh_lamps()


## A manually lit car can enter a tunnel at noon. Use the same light pool
## and per-object budget as at night, without switching on the whole fleet.
func refresh_headlights(daytime: bool) -> void:
	_day_headlights = daytime
	_until_update = 0.0
	if not evening and not daytime:
		_headlight_cars.clear()
		for light in _headlights:
			light.hide()


func toggle_evening() -> void:
	set_evening(not evening)


## Call after loading a district and after live road or furniture edits.
## Two shadow maps avoid drawing the entire city in four overlapping passes.
## The editor's high camera still needs the far side of the district.
func configure_plan(large: bool, overview := false) -> void:
	_lamp_cells.clear()
	if _large_plan == large and _overview == overview:
		return
	_large_plan = large
	_overview = overview
	set_flight_shadows(false)


func set_flight_shadows(active: bool) -> void:
	# Keep the entire aircraft inside the near 48 m cascade from the chase
	# camera. Fade distant shadows over the last 80 m.
	_sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if active or _large_plan
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	_sun.directional_shadow_max_distance = 320.0 if active else 680.0
	_sun.directional_shadow_split_1 = 0.15 if active else 0.045
	if _large_plan and not active:
		_sun.directional_shadow_max_distance = 680.0 if _overview else 360.0
		_sun.directional_shadow_split_1 = 0.15 if _overview else 0.10
	_sun.directional_shadow_fade_start = 0.75 if active else 0.8
	# Keep the regular shadow filter and skip PCSS while piloting.
	_sun.light_angular_distance = 0.0 if active and _forward_plus else 0.54


func set_evening(active: bool) -> void:
	set_time_minutes(Clock.EVENING_MINUTES if active else Clock.DAY_MINUTES)


func set_time_minutes(minutes: int) -> void:
	time_minutes = clampi(minutes, 0, Clock.MINUTES_PER_DAY - 1)
	var active := Clock.is_evening(time_minutes)
	if not road_lamps_only:
		Clock.apply(time_minutes, _environment, _sun, _forward_plus)
		_environment.fog_light_color = Color("#5b6981") if active else Color("#b0c9df")
		_environment.fog_light_energy = 1.0 if active else 0.79
		_environment.fog_density = 0.00024 if active else 0.00019
		_environment.fog_sun_scatter = 0.0 if active else 0.12
		_environment.fog_sky_affect = 0.025
		_environment.glow_enabled = active and _forward_plus
	# Windows, road lightmaps and the selection of local lights only change
	# when crossing dusk or dawn, even while scrubbing through the whole day.
	if evening == active:
		return
	evening = active
	_until_update = 0.0
	if road_lamps_only:
		_refresh_lamps()
		return
	_notify_road_networks()
	if not evening:
		_shops.reset_lights()
		for lamp in _lamps:
			lamp.hide()
		for light in _headlights:
			light.hide()
		_headlight_cars.clear()
	if is_processing():
		_refresh_lamps()
		if evening and get_tree().paused and is_instance_valid(_camera):
			_shops.advance(ShopfrontLighting.FADE_SECONDS)
			_update_headlights()


func _process(delta: float) -> void:
	if road_lamps_only:
		_camera = get_viewport().get_camera_3d()
	if not is_instance_valid(_camera):
		return
	if not evening and not _day_headlights and not get_tree().has_group(&"road_kit_day_lamp"):
		if not _lamps.is_empty() and _lamps[0].visible:
			for lamp in _lamps:
				lamp.hide()
		return
	_until_update -= delta
	if _until_update <= 0.0 or (evening and _shops and _shops.outside_last_search(_camera.global_position)):
		_refresh_lamps()
	if evening and not road_lamps_only:
		_shops.advance(delta)
	if (evening or _day_headlights) and not road_lamps_only:
		_update_headlights()


## The editor's Marina markers used to be checked across the entire map.
## Keep their original order before the other cells so equal light scores
## still select the same fixtures. Only the active gizmo bypasses a revision.
class LampGrid:
	const CELL := 96.0
	var fixed: Dictionary[Vector2i, Array] = {}
	var marina: Array[Node3D] = []
	var by_cell: Dictionary[Vector2i, Array] = {}
	var positions: Array[Vector2i] = []
	var by_object: Dictionary[Node3D, int] = {}
	var loose: Array[int] = []
	var last := -1

	static func cell(point: Vector3) -> Vector2i:
		return Vector2i(floori(point.x / CELL), floori(point.z / CELL))

	func add(marker: Node3D, overview: bool, track_selection: bool) -> void:
		var key := cell(marker.global_position)
		if not overview or marker.get_meta(&"fixture", "") != "marina":
			fixed.get_or_add(key, []).append(marker)
			return
		var slot := marina.size()
		marina.append(marker)
		positions.append(key)
		var owner_node := marker.get_parent()
		if track_selection and owner_node is Node3D and marker.name == &"MarinaLens" \
				and owner_node.get_meta(&"editor_kind", "") == "object":
			by_object[owner_node as Node3D] = slot
		elif not owner_node.has_meta(&"road_piece"):
			# Standalone or custom markers can move independently of selection.
			loose.append(slot)
			return
		by_cell.get_or_add(key, []).append(slot)

	func relocate(slot: int) -> void:
		if slot < 0 or not is_instance_valid(marina[slot]) or not marina[slot].is_inside_tree():
			return
		var key := cell(marina[slot].global_position)
		var old := positions[slot]
		if old == key:
			return
		by_cell[old].erase(slot)
		if by_cell[old].is_empty():
			by_cell.erase(old)
		by_cell.get_or_add(key, []).append(slot)
		positions[slot] = key

	func query(eye: Vector3, radius: float, selected: Callable) -> Array[Node]:
		if not by_object.is_empty() and selected.is_valid():
			var owner_node: Variant = selected.call()
			var current: int = by_object.get(owner_node, -1) if is_instance_valid(owner_node) else -1
			# Cancelling a drag restores the previous transform without a
			# document edit, even if the user immediately selects another item.
			if current != last:
				relocate(last)
			relocate(current)
			last = current
		var local: Array[Node] = []
		var slots := loose.duplicate()
		for x in range(floori((eye.x - radius) / CELL), floori((eye.x + radius) / CELL) + 1):
			for z in range(floori((eye.z - radius) / CELL), floori((eye.z + radius) / CELL) + 1):
				var key := Vector2i(x, z)
				if fixed.has(key):
					local.append_array(fixed[key])
				if by_cell.has(key):
					slots.append_array(by_cell[key])
		if slots.is_empty():
			return local
		slots.sort()
		var nearby: Array[Node] = []
		for slot in slots:
			nearby.append(marina[slot])
		nearby.append_array(local)
		return nearby


func nearby_road_lamps(eye: Vector3, radius: float, group: StringName) -> Array[Node]:
	if not _lamp_cells.has(group):
		var grid := LampGrid.new()
		var world := get_world_3d()
		for marker: Node3D in get_tree().get_nodes_in_group(group):
			if marker.get_world_3d() == world:
				grid.add(marker, _overview, selected_placement.is_valid())
		_lamp_cells[group] = grid
	return _lamp_cells[group].query(eye, radius, selected_placement)


func _refresh_lamps() -> void:
	if not is_instance_valid(_camera) or not _camera.is_inside_tree() or _camera.get_world_3d() != get_world_3d():
		return
	_until_update = UPDATE_INTERVAL
	var eye := _camera.global_position
	if evening and _shops:
		_shops.select_near(eye, -_camera.global_basis.z)
	var focus := eye - _camera.global_basis.z * 26.0
	var sources: Array[Dictionary] = []
	if evening:
		sources = _emitters
	var kit_group := &"road_kit_lamp" if evening else &"road_kit_day_lamp"
	var near_kit := false
	var markers: Array[Node]
	if _large_plan and is_instance_valid(_traffic) and _traffic.is_inside_tree():
		markers = nearby_road_lamps(eye, LAMP_DISTANCE, kit_group)
	else:
		markers = get_tree().get_nodes_in_group(kit_group)
	for marker: Node3D in markers:
		if not is_instance_valid(marker) or not marker.is_inside_tree():
			continue
		if marker.get_world_3d() != get_world_3d() or not marker.is_visible_in_tree():
			continue
		if eye.distance_squared_to(marker.global_position) >= LAMP_DISTANCE * LAMP_DISTANCE:
			continue
		var has_lightmap := marker.has_meta(&"road_lightmap")
		if evening and has_lightmap and eye.distance_squared_to(marker.global_position) >= LIGHTMAP_END * LIGHTMAP_END:
			continue
		if not near_kit:
			near_kit = true
			sources = sources.duplicate()
		var fixture: String = marker.get_meta(&"fixture", "northspan")
		var spec: Dictionary = KIT_FIXTURES.get(fixture, KIT_FIXTURES.northspan)
		var raised: bool = marker.get_meta(&"raised_deck", fixture == "northspan")
		# From below the deck its upper carriageway is occluded. Selecting the
		# lamps on it would light through concrete and displace the lower street.
		if raised and marker.global_position.y - float(spec.height) > eye.y + 1.0:
			continue
		var source := spec.duplicate()
		source.at = marker.global_position
		source.beam = marker.global_basis * Vector3(marker.get_meta(&"beam"))
		source.scale = 1.0
		source.road_kit = true
		source.raised = raised
		source.lightmap = has_lightmap
		sources.append(source)
	var visible_emitters: Array[Vector2] = []
	for index in sources.size():
		var at: Vector3 = sources[index].at
		if eye.distance_squared_to(at) < LAMP_DISTANCE * LAMP_DISTANCE:
			visible_emitters.append(Vector2(focus.distance_squared_to(at), index))
	visible_emitters.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var lamp_limit := MAX_LAMPS
	var headlight_limit := MAX_HEADLIGHTS
	if near_kit and not _forward_plus:
		# Long road decks and tunnels often share one mesh in the compatibility renderer.
		var object_limit := int(ProjectSettings.get_setting("rendering/limits/opengl/max_lights_per_object", 8))
		headlight_limit = mini(2, maxi(0, object_limit - 1)) if (evening or _day_headlights) and is_instance_valid(_traffic) else 0
		lamp_limit = mini(6, maxi(1, object_limit - headlight_limit))
	var count := mini(visible_emitters.size(), lamp_limit)
	for slot in count:
		var source := sources[int(visible_emitters[slot].y)]
		var lamp := _lamp_at(slot)
		lamp.shadow_enabled = source.get("raised", false) or (slot < SHADOW_LAMPS and (_forward_plus or not source.get("road_kit", false)))
		var offset: Vector3 = source.beam
		var at: Vector3 = source.at
		var scale: float = source.scale
		var boulevard: bool = source.boulevard
		var light_range := float(source.get("range", (29.0 if boulevard else 20.0) * scale))
		var intensity := float(source.get("energy", 5.4 if boulevard else 3.8))
		# Ceiling fixtures over covered parking shine straight down.
		var up := Vector3.FORWARD if absf(offset.normalized().y) > .999 else Vector3.UP
		lamp.look_at_from_position(at, at + offset, up)
		lamp.spot_range = light_range
		lamp.spot_angle = float(source.get("angle", 66.0 if boulevard else 61.0))
		lamp.light_color = source.get("color", Color("#ffd299") if boulevard else Color("#ffbc80"))
		var distance := eye.distance_to(at)
		var fade := 1.0 - smoothstep(116.0, LAMP_DISTANCE, distance)
		if evening and source.get("lightmap", false):
			fade = 1.0 - smoothstep(26.0, LIGHTMAP_END, distance)
		lamp.light_energy = intensity * fade
		lamp.show()
	for slot in range(count, _lamps.size()):
		_lamps[slot].hide()
	if evening and is_instance_valid(_traffic):
		_headlight_cars = _traffic.headlight_candidates(eye, focus, HEADLIGHT_DISTANCE, headlight_limit)
	elif _day_headlights and is_instance_valid(_traffic):
		_headlight_cars = _traffic.headlight_candidates(eye, focus, HEADLIGHT_DISTANCE, headlight_limit, true)


func _lamp_at(index: int) -> SpotLight3D:
	if index < _lamps.size():
		return _lamps[index]
	var lamp := SpotLight3D.new()
	lamp.name = "StreetLight%d" % index
	lamp.spot_attenuation = 0.88
	lamp.spot_angle_attenuation = 0.62
	lamp.light_specular = 0.34
	lamp.shadow_enabled = index < SHADOW_LAMPS
	lamp.shadow_bias = 0.07
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 148.0
	# Keep the receiving street out of the GLES shadow-only fade interval.
	lamp.distance_fade_shadow = 62.0 if _forward_plus else lamp.distance_fade_begin
	lamp.distance_fade_length = 49.0
	add_child(lamp)
	_lamps.append(lamp)
	return lamp


func _physics_process(delta: float) -> void:
	# Shadow maps hide the light behind an obstacle but leave the rear of
	# a pale car washed out. Probe once for the nearest playable pair.
	if _headlight_cars.is_empty() or not _headlight_cars[0].has_method(&"road_limit"):
		_beam_car = null
		return
	var emitter: RefCounted = _headlight_cars[0]
	if not is_instance_valid(emitter.target):
		return
	if not _beam_probe:
		_beam_probe = PhysicsRayQueryParameters3D.new()
		_beam_probe.collision_mask = 1 | 2
		_beam_probe.hit_from_inside = true
	var clear: float = emitter.road_limit(_beam_probe)
	# Track a car moving away, but ease into a newly clear lane. A gap
	# between collision shapes for a single tick should not cause a flash.
	if _beam_car == emitter.target and clear > _beam_reach + 1.5:
		_beam_opening += delta
		_beam_reach = minf(clear, _beam_reach + delta * 68.0 * smoothstep(.04, .20, _beam_opening))
	else:
		_beam_opening = 0.0
		_beam_reach = clear
	_beam_car = emitter.target


func _update_headlights() -> void:
	var eye := _camera.global_position
	for index in _headlight_cars.size():
		if index == _headlights.size():
			var source := SpotLight3D.new()
			source.name = "Headlight%d" % index
			source.light_color = Color("#e3efff")
			source.light_specular = 0.30
			source.spot_range = 34.0
			source.spot_angle = 20.0
			source.spot_attenuation = 0.92
			source.spot_angle_attenuation = 0.85
			source.shadow_bias = 0.04
			add_child(source)
			_headlights.append(source)
		var light := _headlights[index]
		var emitter: RefCounted = _headlight_cars[index]
		light.global_transform = emitter.headlight_pose()
		# The same slot can alternate between a pair of playable headlamps
		# and a single distant traffic cone. Restore its profile on handoff.
		var controlled := emitter.has_method(&"beam_scale")
		var soften := controlled and not _forward_plus
		var shadows := index < 2 and not soften
		if light.shadow_enabled != shadows:
			light.shadow_enabled = shadows
		var reach := 40.0 if controlled else 34.0
		var paired := controlled and index < 2
		if paired:
			# Do not flash through a wall during the first frame of a new pair.
			reach = _beam_reach if emitter.target == _beam_car else .25
		if not is_equal_approx(light.spot_range, reach):
			light.spot_range = reach
		var specular := lerpf(.06, .30, smoothstep(26.0, 40.0, reach)) if paired else .30
		if not is_equal_approx(light.light_specular, specular):
			light.light_specular = specular
		var falloff := (.56 if soften else .62) if controlled else .92
		if not is_equal_approx(light.spot_attenuation, falloff):
			light.spot_attenuation = falloff
			light.spot_angle = 26.0 if soften else 20.0
			light.spot_angle_attenuation = 3.4 if soften else .85
		var power := 2.45
		if controlled:
			power = (9.2 if _forward_plus else 7.035) * emitter.beam_scale()
			# Preserve the road pool at normal following distances. Only
			# reduce its power right up against a wall or a bumper.
			if paired:
				power *= lerpf(.14, 1.0, smoothstep(3.0, 7.3, reach))
		light.light_energy = power * (1.0 - smoothstep(45.0, HEADLIGHT_DISTANCE, eye.distance_to(light.global_position)))
		light.show()
	for index in range(_headlight_cars.size(), _headlights.size()):
		_headlights[index].hide()
