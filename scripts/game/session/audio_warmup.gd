extends RefCounted

## Request only the active district's recordings while its map and HUD are built.
## Keep unused clips alive for this session. Sounds.clip caches those used by voices.
const Sounds := preload("res://scripts/audio/sounds.gd")
const District := preload("res://scripts/game/session/district.gd")
const PAVING := {"brick": "brick", "stone": "stone", "gravel": "gravel", "lawn": "lawn",
	"clover": "lawn", "worn_path": "path", "sand": "path"}
var _pending: Dictionary[String, String] = {}
var _clips: Array[AudioStream] = []
var _nearest: District.Fleet.Car


func _init(district: District) -> void:
	for id in ["district", "evening", "bird", "cloth", "jump", "land0", "land1", "land2"]:
		_request(id)
	var steps := {"concrete": true, "run": true}
	for row in district.plan.surfaces:
		if PAVING.has(row.id):
			steps[PAVING[row.id]] = true
	for item in district.plan.objects:
		if item.id in District.Catalog.WOODEN_PIERS:
			steps.wood = true
		elif item.id == District.Catalog.WATER_ID:
			for id in ["surf", "waterline", "gull", "gull2"]:
				_request(id)
	var walkers: bool = not district.plan.presentation.get("walkers", []).is_empty()
	if district.motion:
		var passing := {}
		for actor in district.motion.actors:
			if actor.mode == "walk":
				walkers = true
			elif not passing.has(actor.id):
				passing[actor.id] = true
				_vehicle(actor.id, false)
	if walkers:
		steps.business = true
		steps.sandal = true
	for style in steps:
		for i in 4:
			_request("step_" + style + str(i))
	# Repeated models share clips. Keep the two roles separate: a driver
	# also needs ignition, gear changes and cockpit sounds.
	var playable := {}
	var nearest := INF
	for parked in district.parked:
		if parked is District.Fleet.Car:
			var model: String = parked.get_meta(&"model_id")
			if not playable.has(model):
				playable[model] = true
				_vehicle(model, true)
			var distance := parked.position.distance_squared_to(district.home.origin)
			if distance < nearest:
				nearest = distance
				_nearest = parked


func _vehicle(model: String, driver: bool) -> void:
	var profile := Sounds.Profiles.for_model(model)
	if profile.is_empty():
		return
	if not driver or profile in ["arc", "kelp", "rail"]:
		_request("motor_" + profile)
	if profile == "rail":
		_request("track")
		return
	if driver:
		for id in ["car_in", "car_out", "shut", "reverse", "air_car", "road_car", "rubber", "scrub",
				"loose", "bite", "shock", "impact"]:
			_request(id)
	else:
		_request("passby")
	if profile in ["bus", "diesel"]:
		_request("release")
	if profile in ["arc", "kelp"]:
		_request("ev_approach")
		if driver:
			_request("contactor")
		return
	if not Sounds.Profiles.ENGINES.has(profile):
		return
	var engine: Dictionary = Sounds.Profiles.ENGINES[profile]
	_request("load_" + profile)
	_request("exhaust_" + engine.pipe)
	if not driver:
		return
	_request("pull_" + profile)
	if Sounds.Profiles.LIMITERS.has(model):
		_request(Sounds.Profiles.LIMITERS[model])
	_request("intake_" + engine.pipe)
	_request("coast_" + engine.coast)
	_request("shift")
	_request("launch_" + engine.pipe)
	var key := Sounds.Profiles.startup(model)
	_request(key.depart)
	_request(key.clip)
	if profile in Sounds.Profiles.TURBO_PROFILES:
		_request("spill")
		_request("vent")
	elif profile in ["super", "heritage"]:
		_request("lift0")
		_request("lift1")


func _request(id: String) -> void:
	if _pending.has(id) or Sounds._cache.has(id):
		return
	var path := Sounds.clip_path(id)
	if ResourceLoader.load_threaded_request(path, "AudioStream") == OK:
		_pending[id] = path


## Pair every request before gameplay. Only the main thread touches the clip cache.
func finish() -> void:
	for path in _pending.values():
		var clip := ResourceLoader.load_threaded_get(path) as AudioStream
		if clip:
			_clips.append(clip)
	_pending.clear()
	# The first car also prepares shared tyre loops. Keep all voices stopped
	# and the parking brake engaged until the player actually takes the seat.
	if _nearest:
		_nearest.prepare_audio()
		_nearest = null
