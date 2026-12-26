extends TextureRect

## A studio owns one isolated preview actor. The same skinning, expressions,
## gait, contact patches and material atlases are used on the street.
const Contacts := preload("res://scripts/game/jobs/contacts.gd")
const Styles := preload("res://scripts/life/style_book.gd")
const Look := Styles.Look

class Performer extends Contacts.Contact:
	var travel := 0.
	var pace := 0.
	var person := Walker.new()

	func fit(data: Dictionary) -> void:
		set_physics_process(false)
		# The inherited interaction body has no shape or active collisions here.
		_body.collision_layer = 0
		add_child(_body)
		_controlled = true
		_lea = data.look not in [Look.NIKO, Look.COURIER, Look.MARKET]
		person.scale = 1.
		person.phase = .7
		_people.append(person)
		dye(data)
		_batches.setup(self, _people, AABB(Vector3(-1.,-.3,-1.),Vector3(2.,2.6,2.)),1,true)

	func dye(data: Dictionary) -> void:
		Styles.dress(person,data)
		person.width = Styles.WIDTH[data.build]
		if _batches._wardrobe:
			_batches.recolor(_people)

	func sample(delta: float, walking: bool) -> void:
		_frame += 1
		_elapsed = delta
		_gesture = minf(_gesture+delta,GREETING)
		var heading := wrapf(rotation.y,-PI,PI)
		_attention = 1.-smoothstep(.65,1.56,absf(heading))
		var aim := Vector2(-heading*.79,.036) * _attention
		_focus = _focus.lerp(aim,1.-exp(-22.*delta))
		_head = _head.lerp(_focus*.62,1.-exp(-5.4*delta))
		pace = move_toward(pace, 1.26 if walking else 0.,delta*5.)
		travel += pace*delta
		begin_walkers(delta)
		draw_walker(0,Vector3.ZERO,Vector3.FORWARD,travel,pace,1.)
		finish_walkers(Vector3(0,1.59,-1.),delta)

signal zoom_changed(close: bool)

var screen := SubViewport.new()
var camera := Camera3D.new()
var actor: Performer
var close := false
var walking := false
var yaw := .36
var _angle := .36
var _zoom := 0.
var _dragging := false
var _key := DirectionalLight3D.new()
var _rim := DirectionalLight3D.new()
var _fill := DirectionalLight3D.new()


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_HSIZE
	var composite := CanvasItemMaterial.new()
	composite.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = composite
	screen.own_world_3d = true
	screen.transparent_bg = true
	screen.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	screen.msaa_3d = Viewport.MSAA_4X
	add_child(screen)
	texture = screen.get_texture()
	camera.near = .06
	camera.far = 9.
	camera.fov = 21.
	screen.add_child(camera)
	camera.make_current()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe7ff")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .80
	camera.environment = env
	for lamp in [_key, _rim, _fill]:
		screen.add_child(lamp)
	_key.shadow_enabled = true
	_key.shadow_bias = .10
	_key.shadow_normal_bias = 1.15
	_key.directional_shadow_max_distance = 8.
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.light_angular_distance = .38
	_key.look_at(Vector3(-1.,-.64,.59))
	_rim.look_at(Vector3(1.,-.39,-.89))
	_fill.look_at(Vector3(.61,-.12,.85))
	_fill.light_specular = .36
	light(0)
	resized.connect(sync_resolution)
	sync_resolution()
	_frame()


func sync_resolution() -> void:
	# Pixel density follows the game window up to a 1440px portrait.
	var pixels := size * get_global_transform_with_canvas().get_scale()
	var scale_factor := minf(1.25,1440./maxf(1.,maxf(pixels.y,pixels.x)))
	screen.size = Vector2i((pixels*scale_factor).round().max(Vector2(2.,2.)))


func light(mode: int) -> void:
	var energy := .51 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else .89
	var env := camera.environment
	env.ambient_light_energy = [.42,.59,.32][mode] * energy
	_key.light_color = [Color("#ffddba"),Color("#fff6e8"),Color("#f5b477")][mode]
	_key.light_energy = [1.19,1.22,1.05][mode] * energy
	_rim.light_color = [Color("#ffb565"),Color("#eaf3ff"),Color("#abc3ff")][mode]
	_rim.light_energy = [3.05,1.32,2.72][mode] * energy
	_fill.light_color = [Color("#ffe9e2"),Color("#dcecff"),Color("#b9d6ff")][mode]
	_fill.light_energy = [.28,.38,.28][mode] * energy


func display(data: Dictionary) -> void:
	if actor and actor.person.look == data.look and actor.person.haircut == data.haircut:
		actor.dye(data)
		return
	var time := 0.
	var metres := 0.
	if actor:
		time = actor._time
		metres = actor.travel
		actor.free()
	actor = Performer.new()
	screen.add_child(actor)
	actor.fit(data)
	actor.rotation.y = _angle
	actor._time = time
	actor.travel = metres
	actor.pace = 1.26 if walking else 0.
	actor.sample(0.,walking)


func set_close(value: bool) -> void:
	if value == close:
		return
	close = value
	zoom_changed.emit(close)


func greet() -> void:
	if actor:
		actor._gesture = 0.


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if event.double_click and event.pressed:
				set_close(not close)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			set_close(event.button_index == MOUSE_BUTTON_WHEEL_UP)
	elif event is InputEventMouseMotion and _dragging:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			yaw += event.relative.x*.008
		else:
			_dragging = false


func _process(delta: float) -> void:
	if not actor or not is_visible_in_tree():
		return
	_angle = lerp_angle(_angle,yaw,1.-exp(-17.*delta))
	actor.rotation.y = _angle
	actor.sample(minf(delta,1./20.), walking)
	var zoom := move_toward(_zoom,float(close),delta*3.1)
	if zoom != _zoom:
		_zoom = zoom
		_frame()


func _frame() -> void:
	var w := smoothstep(0.,1.,_zoom)
	var h := lerpf(.828,1.456,w)
	var distance := lerpf(6.09,2.14,w)
	var eye := Vector3(0.,h+lerpf(.43,.11,w),-distance)
	camera.look_at_from_position(eye,Vector3(0.,h,0.))
