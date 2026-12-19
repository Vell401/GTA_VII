extends RefCounted

## Request only the active district's recordings while its map and HUD are built.
## Keep unused clips alive for this session. Sounds.clip caches those used by voices.
const Sounds := preload("res://scripts/audio/sounds.gd")
const District := preload("res://scripts/game/session/district.gd")
const PAVING := {"brick": "brick", "stone": "stone", "gravel": "gravel", "lawn": "lawn",
	"clover": "lawn", "worn_path": "path"}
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
		if item.id == District.Catalog.BERTH_ID:
			steps.wood = true
		elif item.id == District.Catalog.WATER_ID:
			for id in ["surf", "waterline", "gull", "gull2"]:
				_request(id)
	var walkers: bool = not district.plan.presentation.get("walkers", []).is_empty()
	if district.motion:
		for actor in district.motion.actors:
			if actor.mode == "walk":
				walkers = true
			else:
				_vehicle(actor.id, false)
	if walkers:
		steps.business = true
		steps.sandal = true
	for style in steps:
		for i in 4:
			_request("step_" + style + str(i))
	var nearest := INF
	for parked in district.parked:
		if parked is District.Fleet.Car:
			_vehicle(parked.get_meta(&"model_id"), true)
			var distance := parked.position.distance_squared_to(district.home.origin)
			if distance < nearest:
				nearest = distance
				_nearest = parked


func _vehicle(model: String, driver: bool) -> void:
	var profile := Sounds.Profiles.for_model(model)
	if profile.is_empty():
		return
	_request("motor_" + profile)
	if profile == "rail":
		_request("track")
		return
	if driver:
		for id in ["car_in", "car_out", "shut", "reverse", "air_car", "road", "rubber", "scrub",
				"loose", "bite", "shock", "impact"]:
			_request(id)
	else:
		_request("passby")
	if profile in ["bus", "diesel"]:
		_request("release")
	if profile in ["arc", "kelp"]:
		return
	_request("load_" + profile)
	if not driver:
		return
	_request("pull_" + profile)
	_request("shift")
	var heavy := profile in ["bus", "diesel", "van", "mesa", "sweeper"]
	var sport := profile in ["sport", "rally", "super", "heritage"]
	_request("coast_" + ("heavy" if heavy else ("deep" if sport or profile == "ute" else "light")))
	if heavy:
		_request("truck_key" if profile in ["diesel", "mesa"] else "heavy_key")
	elif sport:
		_request("old_key" if profile == "heritage" else "sport_key")
		if profile in ["rally", "sport"]:
			_request("spill")
			if ResourceLoader.exists(Sounds.clip_path("vent")):
				_request("vent")
		else:
			_request("lift0")
			_request("lift1")
	else:
		_request("key")
	# Some recording libraries include a separate pipe shared by several profiles.
	var library: Script = Sounds.Profiles
	var pipes: Dictionary = library.get_script_constant_map().get("EXHAUST", {})
	if pipes.has(profile):
		_request("exhaust_" + pipes[profile][0])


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
