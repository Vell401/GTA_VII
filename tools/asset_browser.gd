extends Control

const Catalog := preload("res://tools/asset_browser_catalog.gd")
const InfoPanel := preload("res://tools/asset_info_panel.gd")
const DEFAULT_YAW := deg_to_rad(144.0)
const DEFAULT_PITCH := deg_to_rad(23.0)
const GRID_STEPS := [0.1, 0.25, 0.5, 1.0, 2.0, 5.0, 10.0, 25.0, 50.0]

@onready var _search: LineEdit = %Search
@onready var _groups: OptionButton = %Groups
@onready var _architecture_types: OptionButton = %ArchitectureTypes
@onready var _list: ItemList = %AssetList
@onready var _count: Label = %ResultCount
@onready var _title: Label = %AssetTitle
@onready var _details: Label = %AssetDetails
@onready var _dimensions: Label = %Dimensions
@onready var _fit: Button = %Fit
@onready var _grid_toggle: CheckButton = %GridToggle
@onready var _preview: SubViewportContainer = %Preview
@onready var _stage: Node3D = %Stage
@onready var _key_light := _stage.get_node("KeyLight") as DirectionalLight3D
@onready var _studio_light_angle := _key_light.rotation.y
@onready var _studio_light_energy := _key_light.light_energy
@onready var _studio_light_color := _key_light.light_color
@onready var _fill_light := _stage.get_node("FillLight") as DirectionalLight3D
@onready var _studio_fill_energy := _fill_light.light_energy
@onready var _camera: Camera3D = %Camera
@onready var _floor: MeshInstance3D = %Floor
@onready var _grid: MeshInstance3D = %Grid
@onready var _grid_scale: Label = %GridScale
@onready var _world_environment: WorldEnvironment = %Environment
@onready var _info: InfoPanel = %ModelInfo

var _entries: Array[Dictionary]
var _selected := -1
var _type_group := -1
var _model: Node3D
var _target := Vector3.ZERO
var _pan := Vector3.ZERO
var _radius := 1.0
var _model_size := Vector3.ZERO
var _yaw := DEFAULT_YAW
var _pitch := DEFAULT_PITCH
var _zoom := 1.0
var _studio_environment: Environment
var _architecture_environment: Environment
var _evening := "--evening" in OS.get_cmdline_user_args()


func _ready() -> void:
	_set_lighting()
	for index in Catalog.GROUPS.size():
		_groups.add_item(Catalog.GROUPS[index], index)
	var arguments := OS.get_cmdline_user_args()
	if "--streetscape" in arguments:
		_groups.select(Catalog.Group.STREETSCAPE)
	elif "--vehicles" in arguments:
		_groups.select(Catalog.Group.VEHICLES)
	elif "--aircraft" in arguments:
		_groups.select(Catalog.Group.AIRCRAFT)
	elif "--architecture" in arguments:
		_groups.select(Catalog.Group.ARCHITECTURE)
	else:
		_groups.select(Catalog.Group.ALL)
	_entries = Catalog.collect()
	_search.text_changed.connect(func(_value: String) -> void: _refresh_list())
	_groups.item_selected.connect(func(_index: int) -> void: _refresh_list())
	_architecture_types.item_selected.connect(func(_index: int) -> void: _refresh_list())
	_list.item_selected.connect(_select_row)
	_fit.pressed.connect(_fit_view)
	%InfoToggle.toggled.connect(_info.set_expanded)
	_grid_toggle.toggled.connect(_set_grid_visible)
	_preview.gui_input.connect(_preview_input)
	_preview.resized.connect(_update_camera)
	resized.connect(_size_sidebar)
	_size_sidebar()
	_refresh_list()


func _size_sidebar() -> void:
	$Margin/Layout/Workspace/Catalog.custom_minimum_size.x = clampf(size.x - 580.0, 210.0, 330.0)


func _set_lighting() -> void:
	var studio := ProceduralSkyMaterial.new()
	studio.sky_top_color = Color("#7994b3")
	studio.sky_horizon_color = Color("#e8dac7")
	studio.ground_bottom_color = Color("#38434e")
	studio.ground_horizon_color = Color("#777b7a")
	var sky := Sky.new()
	sky.sky_material = studio
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#303b49")
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#ccdef3")
	environment.ambient_light_energy = 0.68
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_studio_environment = environment
	_world_environment.environment = environment


func _architecture_lighting() -> Environment:
	if not _architecture_environment:
		var sky_material := PanoramaSkyMaterial.new()
		sky_material.panorama = preload("res://assets/sky/coastal_sky.hdr")
		var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
		sky_material.energy_multiplier = .23 if _evening else (1.0 if forward_plus else .33)
		var sky := Sky.new()
		sky.sky_material = sky_material
		sky.radiance_size = Sky.RADIANCE_SIZE_512
		_architecture_environment = _studio_environment.duplicate() as Environment
		_architecture_environment.sky = sky
		_architecture_environment.background_color = Color("#293348") if _evening else Color("#4b5767")
		_architecture_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		_architecture_environment.tonemap_exposure = .9
		_architecture_environment.ssao_enabled = forward_plus
		_architecture_environment.ambient_light_energy = .68 if forward_plus else .34
		if _evening:
			_architecture_environment.ambient_light_color = Color("#9badcd")
			_architecture_environment.ambient_light_energy = .3
			_architecture_environment.glow_enabled = forward_plus
			_architecture_environment.glow_intensity = .24
		_architecture_environment.ssao_radius = .85
	return _architecture_environment


func _update_types(group: int) -> void:
	if _type_group == group:
		return
	_type_group = group
	_architecture_types.visible = group in [Catalog.Group.ARCHITECTURE, Catalog.Group.STREETSCAPE, Catalog.Group.AIRCRAFT]
	if not _architecture_types.visible:
		return
	_architecture_types.clear()
	_architecture_types.add_item("Все типы")
	_architecture_types.set_item_metadata(0, "")
	var types: Array[String] = []
	for entry: Dictionary in _entries:
		if entry.group == group and entry.details not in types:
			types.append(entry.details)
	types.sort()
	for kind in types:
		_architecture_types.add_item(kind)
		_architecture_types.set_item_metadata(_architecture_types.item_count - 1, kind)
	_architecture_types.select(0)


func _refresh_list() -> void:
	var words := _search.text.to_lower().replace("ё", "е").split(" ", false)
	var group := _groups.get_selected_id()
	match group:
		Catalog.Group.BUILDINGS:
			group = Catalog.Group.ARCHITECTURE
		Catalog.Group.STREET:
			group = Catalog.Group.STREETSCAPE
	_update_types(group)
	var kind := str(_architecture_types.get_selected_metadata()) if _architecture_types.visible else ""
	var matching_row := -1
	var total := 0
	_list.clear()
	for index in _entries.size():
		var entry := _entries[index]
		if group != Catalog.Group.ALL and group != entry.group:
			continue
		total += 1
		if not kind.is_empty() and kind != entry.details:
			continue
		if not _matches(entry.search, words):
			continue
		var row := _list.add_item(entry.title)
		_list.set_item_metadata(row, index)
		_list.set_item_tooltip(row, "%s · %s" % [Catalog.GROUPS[entry.group], entry.id])
		if index == _selected:
			matching_row = row
	_count.text = "%d из %d" % [_list.item_count, total]
	if _list.item_count == 0:
		_show_asset(-1)
		return
	var row := maxi(0, matching_row)
	_list.select(row)
	_list.ensure_current_is_visible()
	_select_row(row)


func _matches(text: String, words: PackedStringArray) -> bool:
	text = text.replace("ё", "е")
	for word in words:
		if not text.contains(word):
			return false
	return true


func _select_row(row: int) -> void:
	_show_asset(_list.get_item_metadata(row))


func _show_asset(index: int) -> void:
	if index == _selected and index >= 0:
		return
	_selected = index
	_info.set_model(null, "")
	if is_instance_valid(_model):
		_stage.remove_child(_model)
		_model.queue_free()
		_model = null
	_fit.disabled = true
	_dimensions.text = ""
	_floor.hide()
	_set_grid_visible(false)
	if index < 0:
		_title.text = "Совпадений нет"
		_details.text = ""
		return

	var entry := _entries[index]
	var coastal_light: bool = entry.group in [Catalog.Group.ARCHITECTURE, Catalog.Group.STREETSCAPE, Catalog.Group.AIRCRAFT]
	_key_light.rotation.y = deg_to_rad(-149.0) if coastal_light else _studio_light_angle
	var use_compatibility: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_key_light.light_energy = .43 if coastal_light and use_compatibility else _studio_light_energy
	var dusk := coastal_light and _evening
	_key_light.light_color = Color("#a8b8da") if dusk else _studio_light_color
	if dusk:
		_key_light.light_energy *= .26
	_fill_light.light_energy = .12 if dusk else _studio_fill_energy
	if coastal_light and use_compatibility and not dusk:
		_fill_light.light_energy = .16
	_world_environment.environment = _architecture_lighting() if coastal_light else _studio_environment
	_title.text = entry.title
	var info := PackedStringArray([Catalog.GROUPS[entry.group], entry.id])
	if not String(entry.details).is_empty():
		info.append(entry.details)
	if float(entry.get("snap_x", 0)) > 0:
		info.append("Шаг секции %.2f м" % entry.snap_x)
	info.append(entry.source)
	_details.text = "   ·   ".join(info)
	_details.tooltip_text = entry.source
	_model = Node3D.new()
	_model.name = "SelectedAsset"
	_model.process_mode = Node.PROCESS_MODE_DISABLED
	_stage.add_child(_model)
	entry.assemble.call(_model)

	var bounds := _visual_bounds(_model)
	if bounds.size.length_squared() <= 0.0:
		_dimensions.text = "Геометрия недоступна"
		return
	var center := bounds.get_center()
	var ground_y: float = entry.get("ground_y", bounds.position.y)
	_model.position = -Vector3(center.x, ground_y, center.z)
	_target = Vector3(0, (bounds.end.y - ground_y) * .5, 0)
	_radius = maxf(0.05, bounds.size.length() * 0.5)
	_model_size = bounds.size
	_dimensions.text = "%.2f × %.2f × %.2f м" % [bounds.size.x, bounds.size.y, bounds.size.z]
	_dimensions.tooltip_text = "Ширина × высота × глубина"
	_update_floor(bounds.size)
	_floor.show()
	_fit.disabled = false
	_set_grid_visible(_grid_toggle.button_pressed)
	_fit_view()
	_info.set_model(_model, entry.source)


func _visual_bounds(asset: Node3D) -> AABB:
	var result := AABB()
	var has_bounds := false
	for node in asset.find_children("*", "VisualInstance3D", true, false):
		if not node.is_visible_in_tree() or not (node is MeshInstance3D or node is MultiMeshInstance3D):
			continue
		var local_box: AABB = node.get_aabb()
		if node is MultiMeshInstance3D and node.multimesh and node.multimesh.instance_count == 1:
			# Use the mesh and instance pose even before the first rendered frame.
			var batch: MultiMesh = node.multimesh
			local_box = batch.get_instance_transform(0) * batch.mesh.get_aabb()
		if local_box.size.length_squared() <= 0.0:
			continue
		var world_box: AABB = node.global_transform * local_box
		result = result.merge(world_box) if has_bounds else world_box
		has_bounds = true
	return result


func _update_floor(size: Vector3) -> void:
	var step: float = GRID_STEPS.back()
	var minimum_step := maxf(size.x, size.z) / 8.0
	for candidate: float in GRID_STEPS:
		if candidate >= minimum_step:
			step = candidate
			break
	var offset := maxf(0.006, step * 0.001)
	var floor_mesh := _floor.mesh as PlaneMesh
	floor_mesh.size = Vector2.ONE * maxf(step * 120.0, _radius * 120.0)
	_floor.position.y = -offset * 2.0

	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	var extent := 12.0 * step
	for index in range(-12, 13):
		var at := float(index) * step
		lines.surface_set_color(Color("#809eac") if index == 0 else Color("#4b6575"))
		lines.surface_add_vertex(Vector3(at, -offset, -extent))
		lines.surface_add_vertex(Vector3(at, -offset, extent))
		lines.surface_add_vertex(Vector3(-extent, -offset, at))
		lines.surface_add_vertex(Vector3(extent, -offset, at))
	lines.surface_end()
	_grid.mesh = lines
	_grid_scale.text = "Шаг сетки %s м" % step


func _set_grid_visible(transition: bool) -> void:
	_grid.visible = transition and not _fit.disabled
	_grid_scale.visible = _grid.visible


func _fit_view() -> void:
	_yaw = DEFAULT_YAW
	_pitch = deg_to_rad(16.0) if _entries[_selected].group == Catalog.Group.ARCHITECTURE else DEFAULT_PITCH
	if _entries[_selected].has("view_angles"):
		var angles: Vector2 = _entries[_selected].view_angles
		_yaw = deg_to_rad(angles.x)
		_pitch = deg_to_rad(angles.y)
	_zoom = 1.0
	_pan = Vector3.ZERO
	_update_camera()


func _update_camera() -> void:
	if not is_instance_valid(_model) or _fit.disabled:
		return
	var vertical := deg_to_rad(_camera.fov) * 0.5
	var aspect := _preview.size.x / maxf(1.0, _preview.size.y)
	var half_angle := atan(tan(vertical) * clampf(aspect, 0.15, 1.0))
	var distance := _radius * _zoom * 1.09 / sin(half_angle)
	var orbit := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	if _entries[_selected].group == Catalog.Group.AIRCRAFT or _entries[_selected].has("view_angles"):
		# Fit the projected corners of long trains and wide aircraft in both dimensions.
		var axes := Basis.looking_at(-orbit)
		var bounds := AABB(-_model_size * .5, _model_size)
		var fit := 0.0
		for i in 8:
			var corner := bounds.get_endpoint(i) * axes
			var span := maxf(absf(corner.y), absf(corner.x) / maxf(.15, aspect))
			fit = maxf(fit, corner.z + span / tan(vertical))
		distance = maxf(.1, fit * _zoom * 1.08)
	_camera.near = maxf(0.01, _radius * 0.001)
	_camera.far = maxf(120.0, distance + 120.0 * _radius)
	var aim := _target + _pan
	_camera.position = aim + orbit * distance
	_camera.look_at(aim)


func _preview_input(event: InputEvent) -> void:
	if _fit.disabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			var close_view: bool = _entries[_selected].group in [Catalog.Group.ARCHITECTURE, Catalog.Group.AIRCRAFT] \
					or _entries[_selected].has("view_angles")
			var near_zoom := minf(.22, 1.8 / _radius) if close_view else .22
			_zoom = clampf(_zoom * 0.87, near_zoom, 5.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom / 0.87, 5.0)
		else:
			return
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_yaw -= event.relative.x * 0.009
			_pitch = clampf(_pitch + event.relative.y * 0.008, deg_to_rad(-12.0), deg_to_rad(86.0))
		elif event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var distance := _camera.position.distance_to(_target + _pan)
			var metres_per_pixel := 2.0 * distance * tan(deg_to_rad(_camera.fov) * 0.5) / maxf(1.0, _preview.size.y)
			_pan += (_camera.basis.y * event.relative.y - _camera.basis.x * event.relative.x) * metres_per_pixel
		else:
			return
	else:
		return
	_update_camera()
	_preview.accept_event()
