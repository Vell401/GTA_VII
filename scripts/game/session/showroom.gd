extends TextureRect

## A separate 3D world keeps the preview out of the playable scene. Render
## one frame when the selection or angle changes, and nothing during play.
const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")

var _stage := SubViewport.new()
var _camera := Camera3D.new()
var _model: Node3D
var _angle := 0.0
var _bounds: AABB


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_default_cursor_shape = Control.CURSOR_HSIZE
	_stage.own_world_3d = true
	_stage.size = Vector2i(1056, 480)
	_stage.transparent_bg = true
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stage.msaa_3d = Viewport.MSAA_2X
	add_child(_stage)
	texture = _stage.get_texture()
	_camera.fov = 24
	_camera.far = 1500
	_stage.add_child(_camera)
	_camera.make_current()
	var atmosphere := Environment.new()
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#d6e5f4")
	atmosphere.ambient_light_energy = 0.77
	atmosphere.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var sky := PanoramaSkyMaterial.new()
	sky.panorama = Surfaces.SKY
	atmosphere.sky = preload("res://scripts/world/sky_resource.gd").create()
	atmosphere.sky.sky_material = sky
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_ACES
	_camera.environment = atmosphere
	_light(Vector3(4, 8, -3), Color("#ffe4c2"), 1.7)
	_light(Vector3(-2, 4, 6), Color("#d1ecff"), 1.25)


func _light(at: Vector3, color: Color, energy: float) -> void:
	var source := DirectionalLight3D.new()
	source.light_color = color
	source.light_energy = energy
	_stage.add_child(source)
	source.look_at_from_position(at, Vector3.ZERO)


func preview(item: Dictionary) -> void:
	clear()
	if DisplayServer.get_name() == "headless":
		return
	if item.group == "vehicle":
		_model = Node3D.new()
		Vehicles.instantiate_model(_model, Vehicles.model(item.id))
	else:
		_model = (load(item.path) as PackedScene).instantiate()
	_stage.add_child(_model)
	_bounds = item.bounds
	_angle = 1.13 if item.group == "vehicle" else 1.18
	_frame()


func clear() -> void:
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _model:
		_model.free()
		_model = null


func _gui_input(event: InputEvent) -> void:
	if _model and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_angle += event.relative.x * 0.012
		_frame()


func _frame() -> void:
	var center := _bounds.get_center()
	var direction := Vector3(sin(_angle), 0.30, -cos(_angle)).normalized()
	var basis := Basis.looking_at(-direction)
	var ratio := float(_stage.size.x) / _stage.size.y
	var spread := tan(deg_to_rad(_camera.fov) * 0.5)
	var distance := 0.0
	for i in 8:
		var point := basis.inverse() * (_bounds.get_endpoint(i) - center)
		distance = maxf(distance, point.z + 1.10 * maxf(absf(point.x) / ratio, absf(point.y)) / spread)
	_camera.transform = Transform3D(basis, center + direction * distance)
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
