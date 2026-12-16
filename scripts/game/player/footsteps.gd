extends AudioStreamPlayer

const Sounds := preload("res://scripts/audio/sounds.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")
const WALK_DB := -27.0
const RUN_DB := -24.0
const LAND_DB := -20.0
const PASSER_DB := -31.0
var _rng := RandomNumberGenerator.new()
var _last := 0
var _effort := 0.0
var _pant: AudioStreamPlayer
var _airtime := 0.0
var _stride := 0.0


func _ready() -> void:
	name = "Footsteps"
	bus = Sounds.WORLD
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		stop()


func reset() -> void:
	stop()
	_stride = 0.0
	_airtime = 0.0
	_effort = 0.0
	for child: AudioStreamPlayer in get_children():
		child.stop()
		if child != _pant:
			child.queue_free()


static func surface(body: Node3D, feet: Vector3) -> String:
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .23, feet - Vector3.UP * .41, 3)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return "concrete"
	var ground: Node = hit.collider
	if ground.has_node("WoodDeck") or ground.scene_file_path.ends_with("/berth.tscn"):
		return "wood"
	var style := String(ground.get_meta(&"footing", "concrete"))
	if style in ["lawn", "clover"]:
		for path: Dictionary in ground.get_parent().footpaths:
			if Paving.hits_trail(path, hit.position):
				return "path"
		return "lawn"
	return "concrete" if style == "asphalt" else style


func contact(run: float, landing: bool) -> void:
	var body := get_parent() as Node3D
	if not can_process() or not body.is_visible_in_tree():
		return
	_last = (_last + _rng.randi_range(1, 3)) % 4
	var style := surface(body, body.global_position)
	if run > .65 and style == "concrete":
		style = "run"
	stream = Sounds.clip("step_" + style + str(_last))
	volume_db = lerpf(WALK_DB, RUN_DB, run)
	pitch_scale = _rng.randf_range(.966, 1.034) + .022 * run
	play()
	if landing:
		Sounds.one(self, "land" + str(_last % 3), LAND_DB, pitch_scale)
	elif _last == 2:
		Sounds.one(self, "cloth", -37.0, pitch_scale)


func takeoff() -> void:
	stop()
	Sounds.one(self, "jump", -28.0)


func effort(run: float, delta: float) -> void:
	_effort = move_toward(_effort, 5.0 if run > .74 else 0.0, delta * (1.0 if run > .74 else 2.4))
	if _effort > 2.0 and run > .74:
		if not _pant:
			_pant = Sounds.voice(self, "pant")
		if not _pant.playing:
			_pant.play()
	if _pant and _pant.playing:
		Sounds.blend(_pant, .095 * smoothstep(2.0, 5.0, _effort), 1.0, 1.0 - exp(-6.0 * delta))
		if _effort <= 2.0:
			_pant.stop()
			_pant.volume_db = -70
			Sounds.one(self, "breath", -23.0)


## Walkthrough cameras have no animated avatar. Use distance instead of input.
func travel(body: CharacterBody3D, delta: float, fast: bool) -> void:
	if not body.is_on_floor():
		_airtime += delta
		return
	var run := float(fast)
	if _airtime > .21:
		contact(run, true)
		_stride = 0.0
	_airtime = 0.0
	var motion := body.get_position_delta()
	_stride += Vector2(motion.x, motion.z).length() / (2.83 if fast else 2.49)
	if _stride >= 1.0:
		_stride = fmod(_stride, 1.0)
		contact(run, false)
