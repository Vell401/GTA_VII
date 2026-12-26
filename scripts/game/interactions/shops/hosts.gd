extends "res://scripts/life/pedestrians.gd"

## One Boardwalk batch for the whole play copy. The city's route walkers,
## contacts, collision masks and save data are independent of this cast.
const Counters := preload("res://scripts/game/interactions/shops/counters.gd")
const Clerk := preload("res://scripts/game/interactions/shops/clerk.gd")
const Player := preload("res://scripts/game/player/player.gd")
const PORTRAIT := 8.0
const SCAN := .16
const CLERK_LAYER := 1 << 17

var counters: Counters
var active: Dictionary[String, Clerk] = {}
var serving := ""
var _visit := false
var _next_scan := 0.
var _elapsed := 0.
var _eye := Vector3.INF
var _fill: OmniLight3D


func mount(district: Node3D, player: Player, shops: Array[Dictionary]) -> void:
	name = "ShopHosts"
	explorer = player
	_viewer = player.camera
	counters = Counters.new(district, shops)
	district.add_child(self)
	if counters.cells.is_empty():
		set_physics_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var wardrobe: Array[Walker] = []
	for model in counters.styles:
		for i in Counters.LIMIT:
			wardrobe.append(Clerk.costume(model, counters.styles[model], i))
	_batches.setup(self, wardrobe, AABB(), Counters.LIMIT, false, true)
	# Frontages and canopies put faces in deep shade. The soft bounce from
	# the opening reaches the close cast alone, never the glazing or street.
	for batch: MultiMeshInstance3D in get_children():
		batch.layers |= CLERK_LAYER
	_fill = OmniLight3D.new()
	_fill.name = "CounterFill"
	_fill.light_cull_mask = CLERK_LAYER
	_fill.light_color = Color("#ffe4c5")
	_fill.light_energy = .95 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.65
	_fill.light_specular = .34
	_fill.light_volumetric_fog_energy = 0.
	_fill.omni_range = 2.85
	_fill.distance_fade_enabled = true
	_fill.distance_fade_begin = 7.
	_fill.distance_fade_length = 2.
	_fill.hide()
	add_child(_fill)


func opened(target: Dictionary) -> void:
	if not counters.styles.has(target.get("model", "")):
		return
	serving = target.id
	_visit = true
	_next_scan = 0.


func sold(target: Dictionary) -> void:
	var clerk: Clerk = active.get(target.id)
	if clerk and target.id == serving:
		clerk.thanks = 0.


func closed(target: Dictionary) -> void:
	if target.id == serving:
		serving = ""
		_visit = false


func _select(eye: Vector3) -> void:
	_eye = eye
	_next_scan = SCAN
	var chosen: Dictionary[String, Clerk] = {}
	var portraits := 0
	for mark in counters.nearest(eye, active, serving):
		var id: String = mark.shop.id
		var clerk: Clerk = active.get(id)
		if not clerk:
			clerk = Clerk.new(mark, counters.styles[mark.shop.model])
		var near := PORTRAIT + (1. if clerk.person.close_up else 0.)
		clerk.person.close_up = portraits < 2 and (id == serving or eye.distance_squared_to(mark.feet) < near * near)
		if clerk.person.close_up:
			if portraits == 0:
				_fill.global_position = mark.feet + Vector3.UP * 2.12 + mark.facing * 1.14 \
						+ mark.facing.cross(Vector3.UP) * .46
			portraits += 1
		chosen[id] = clerk
	_fill.visible = portraits > 0
	active = chosen
	if _visit and active.has(serving):
		active[serving].greeting = 0.
	_visit = false


func _physics_process(delta: float) -> void:
	# The shop page pauses the simulation. Only the selected counter
	# keeps time while the customer chooses. Map, pause and bag stop it too.
	var paused := get_tree().paused
	if paused and serving.is_empty():
		return
	var eye := _viewer.global_position
	_next_scan -= delta
	if _next_scan <= 0. or _eye.distance_squared_to(eye) > 4.:
		_select(eye)
	if active.is_empty() and _batches.near_count == 0:
		return
	_elapsed += delta
	if _elapsed < (1. / 60. if not serving.is_empty() else 1. / 30.):
		return
	_draw(_elapsed, paused)
	_elapsed = 0.


func _draw(step: float, paused: bool) -> void:
	var visitor := explorer.global_position
	var eyes := visitor + Vector3.UP * Player.View.EYE
	_batches.begin()
	for id in active:
		var clerk := active[id]
		if not clerk.station.live() or clerk.station.feet.distance_squared_to(visitor) < .55 * .55:
			continue
		if not paused or id == serving:
			clerk.advance(eyes, step, id == serving)
		var person := clerk.person
		_pose_clock = clerk.clock
		if person.close_up:
			person.express(clerk.clock, 0.)
		_pose_walker(person, clerk.pose, 0., 0., null, person.close_up)
		clerk.respond(_batches)
		_batches.draw(person, clerk.pose, 0., 0., true, false)
	_batches.finish()


func _support(_space: PhysicsDirectSpaceState3D, sole: Vector3) -> Dictionary:
	# Both feet stay on the level surface tested when the station opened.
	return {"position": sole, "normal": Vector3.UP}
