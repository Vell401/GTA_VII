extends Node3D

const Pieces := preload("res://scripts/world/model_pieces.gd")
const LENS_SHADER := preload("res://shaders/shop_lens.gdshader")
const STEEL := Color("#374d51")
# Coffee, books, ceramics, flowers, bread, press, noodles, records, produce.
const TINTS := [Color("#ffd6a2"), Color("#ffe4c5"), Color("#e1ecff"), Color("#ffdfcf"),
	Color("#ffd1a0"), Color("#fff0d6"), Color("#ffd1a5"), Color("#d6e8fa"), Color("#ffe0ac")]
const CELL_SIZE := 96.0
const DISTANCE := 74.0
const WORKING_LIGHTS := 6
const MAX_LIGHTS := 8
const FADE_SECONDS := 0.42

class FixtureLight extends SpotLight3D:
	var source := -1
	var gain := 0.0
	var strength := 0.0
	var energy_scale := 1.0

	func _init(compatibility: bool) -> void:
		# Keep the illuminated stock and the outer pavement comparable in the LDR renderer.
		energy_scale = 0.65 if compatibility else 1.0
		shadow_enabled = true
		shadow_bias = 0.035
		shadow_normal_bias = 0.5
		light_size = 0.0 if compatibility else 0.14
		light_specular = 0.32
		spot_attenuation = 1.60 if compatibility else 1.14
		spot_angle_attenuation = 0.81
		distance_fade_enabled = true
		distance_fade_length = 8.0 if compatibility else 20.0
		distance_fade_begin = DISTANCE - distance_fade_length
		# In Compatibility, a spotlight still contributing after its shadow
		# fades out can flatten the tint of the entire receiving facade.
		distance_fade_shadow = distance_fade_begin if compatibility else 19.0

	func mount(index: int, fixture: Dictionary) -> void:
		source = index
		var beam: Vector3 = fixture.beam
		var origin: Vector3 = fixture.at - Vector3.UP * 0.033
		look_at_from_position(origin, origin + beam)
		strength = (2.9 if fixture.stock else 3.25) * energy_scale
		light_color = fixture.tint
		spot_angle = 64.0 if fixture.stock else 69.0
		spot_range = fixture.range
		light_energy = 0.0
		show()

var _sources: Array[Dictionary] = []
var _cells: Dictionary = {}
var _selected := PackedInt32Array()
var _lights: Array[FixtureLight] = []
var _last_eye := Vector3.INF
var _compatibility := false


static func record(sources: Array[Dictionary], kit: Pieces, wall: Vector3, entrance: Vector3,
		outward: Vector3, width: float, reach: float, shop: int) -> void:
	var side := Vector3.UP.cross(outward)
	var tint: Color = TINTS[shop]
	var header := entrance + Vector3.UP * 3.09
	var mouth := header + outward * minf(0.82, reach * 0.54) - Vector3.UP * 0.14
	for hand: float in [-0.48, 0.48]:
		kit.beam(header + side * hand, mouth + side * hand, 0.062, STEEL)
	var transom_width := 1.56 if shop in [6, 8] else 1.18
	_housing(sources, kit, mouth, outward, transom_width, tint.lerp(Color.WHITE, 0.12),
		outward * 0.52 + Vector3.DOWN, clampf(reach + 5.2, 8.5, 13.0), false)
	if reach < 3.6:
		return
	# A braced stock light reaches past the rack lip. Both sides of the raised
	# merchandise catch light and the legs interrupt its pool on the pavement.
	var bracket := wall - side * (width * 0.34 - 0.88) + Vector3.UP * 3.13
	var depth := minf(reach * 0.27, 1.67) + 0.76
	var head := bracket + outward * depth - Vector3.UP * 0.24
	kit.beam(bracket, head + Vector3.UP * 0.09, 0.075, STEEL)
	kit.beam(bracket + Vector3.UP * 0.36, head - outward * 0.38 + Vector3.UP * 0.11, 0.047, STEEL)
	var rack_width := 0.94 if shop in [3, 4, 8] else 0.71
	_housing(sources, kit, head, outward, rack_width, tint,
		Vector3.DOWN - outward * 0.24 - side * 0.25, 8.8, true)


static func _housing(sources: Array[Dictionary], kit: Pieces, center: Vector3, outward: Vector3,
		width: float, tint: Color, beam: Vector3, light_range: float, stock: bool) -> void:
	kit.box(center, Vector3(width + 0.12, 0.105, 0.31), STEEL, false, outward)
	sources.append({"at": center - Vector3.UP * 0.064, "outward": outward,
		"width": width, "tint": tint, "beam": beam.normalized(), "range": light_range, "stock": stock})


static func under_canopy(sources: Array[Dictionary], kit: Pieces, fixture: Dictionary) -> void:
	var mount: Vector3 = fixture.mount
	var head := mount - Vector3.UP * 0.14
	var forward: Vector3 = fixture.outward
	var side := Vector3.UP.cross(forward)
	for hand: float in [-0.32, 0.32]:
		kit.beam(mount + side * hand, head + side * hand, 0.04, STEEL)
	var stock: bool = fixture.stock
	var tint := Color("#ffe4bf") if stock else Color("#ffdfb6")
	_housing(sources, kit, head, forward, 0.84 if stock else 1.18, tint,
		fixture.target - head, 9.0 if stock else 10.1, stock)


func configure(sources: Array[Dictionary]) -> void:
	reset_lights()
	for child in get_children():
		child.free()
	_lights.clear()
	_cells.clear()
	_sources = sources
	_compatibility = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for index in sources.size():
		var at: Vector3 = sources[index].at
		_cells.get_or_add(_cell(at), []).append(index)
	if DisplayServer.get_name() == "headless":
		return
	var material := ShaderMaterial.new()
	material.shader = LENS_SHADER
	for cell: Vector2i in _cells:
		var glass := SurfaceTool.new()
		glass.begin(Mesh.PRIMITIVE_TRIANGLES)
		glass.set_material(material)
		for index: int in _cells[cell]:
			var source := sources[index]
			var at: Vector3 = source.at
			var outward: Vector3 = source.outward
			var half_bar := Vector3.UP.cross(outward) * (float(source.width) * 0.5)
			var rim := outward * 0.125
			glass.set_color(source.tint)
			glass.set_normal(Vector3.DOWN)
			for corner: Vector3 in [-half_bar - rim, half_bar + rim, -half_bar + rim,
					-half_bar - rim, half_bar - rim, half_bar + rim]:
				glass.add_vertex(at + corner)
		var display := MeshInstance3D.new()
		display.mesh = glass.commit()
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		display.visibility_range_end = 145.0
		add_child(display)


func reset_lights() -> void:
	_selected.clear()
	_last_eye = Vector3.INF
	for lamp in _lights:
		lamp.source = -1
		lamp.gain = 0.0
		lamp.hide()


func outside_last_search(eye: Vector3) -> bool:
	return eye.distance_squared_to(_last_eye) > DISTANCE * DISTANCE


func select_near(eye: Vector3, ahead: Vector3) -> void:
	var jumped := outside_last_search(eye)
	if jumped:
		reset_lights()
	_last_eye = eye
	var cell := _cell(eye)
	var focus := eye + ahead * 13.0
	var candidates: Array[Vector2] = []
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			for index: int in _cells.get(Vector2i(x, z), []):
				var source := _sources[index]
				var at: Vector3 = source.at
				if eye.distance_squared_to(at) >= DISTANCE * DISTANCE:
					continue
				# Keep nearby entrances when turning or crossing the rank boundary.
				var behind := maxf(0.0, -(eye - at).dot(source.outward) - 5.0)
				var rank := focus.distance_to(at) + behind + (-3.0 if _selected.has(index) else 0.0)
				candidates.append(Vector2(rank, index))
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	_selected.clear()
	for i in mini(WORKING_LIGHTS, candidates.size()):
		_selected.append(int(candidates[i].y))
	if jumped:
		advance(FADE_SECONDS)


func advance(delta: float) -> void:
	for index in _selected:
		var assigned := false
		var spare: FixtureLight
		for lamp in _lights:
			if lamp.source == index:
				assigned = true
				break
			if lamp.source < 0:
				spare = lamp
		if assigned:
			continue
		if spare == null and _lights.size() < MAX_LIGHTS:
			spare = FixtureLight.new(_compatibility)
			spare.name = "ShopLight%d" % _lights.size()
			add_child(spare)
			_lights.append(spare)
		if spare != null:
			spare.mount(index, _sources[index])
	for lamp in _lights:
		if lamp.source < 0:
			continue
		var goal := 1.0 if _selected.has(lamp.source) else 0.0
		if lamp.gain == goal and goal == 1.0:
			continue
		lamp.gain = move_toward(lamp.gain, goal, delta / FADE_SECONDS)
		lamp.light_energy = lamp.strength * smoothstep(0.0, 1.0, lamp.gain)
		if lamp.gain == 0.0 and goal == 0.0:
			lamp.source = -1
			lamp.hide()


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL_SIZE), floori(at.z / CELL_SIZE))
