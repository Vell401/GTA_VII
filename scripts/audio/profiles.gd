extends RefCounted

## Windshields without a sealed cabin.
const OPEN_SEATS := ["caprietta", "nacre_barchetta", "vela_spider", "brisa_runabout",
	"palisade_rib", "serein_sloop"]

## A hard cut belongs to a specific car, not every model sharing its engine bank.
const LIMITERS := {"kestrel": "limiter_kestrel"}
const TURBO_PROFILES := ["hot", "rally", "sport"]

## Shared by the seat mix and spatial traffic. Multipliers relative to each
## recording: pitch, exhaust presence (traction level on EVs), gearing.
## The last value changes the audible shift speeds only, never wheel torque.
const TUNES := {
	"agave_lx":          Vector3(.968, .76, 1.06),
	"alta_rally":        Vector3(1.03, 1.08, .96),
	"arcflash":          Vector3(1.03, 1.06, 1.0),
	"arroyo":            Vector3(.961, .72, 1.08),
	"baylink_shuttle":   Vector3(.964, .92, .95),
	"belltower":         Vector3(.95, .75, 1.08),
	"breakwater_pickup": Vector3(.978, 1.13, .96),
	"cannery":           Vector3(.997, 1.02, .94),
	"caprietta":         Vector3(1.047, .95, .94),
	"clifftop_4x4":      Vector3(1.048, 1.04, .91),
	"corona":            Vector3(1.0, 1.01, 1.03),
	"dunlin":            Vector3(1.036, 1.16, 1.04),
	"fulmar":            Vector3(1.063, 1.23, .95),
	"glider":            Vector3(1.045, .94, .94),
	"harbor_van":        Vector3(1.014, .94, .98),
	"headland_crossover": Vector3(1.027, .9, .955),
	"juniper":           Vector3(1.0, 1.0, 1.0),
	"kelp":              Vector3(.961, .79, 1.0),
	"kestrel":           Vector3(1.039, .96, 1.0),
	"linara":            Vector3(1.047, .85, 1.03),
	"lowtide":           Vector3(1.062, 1.21, 1.02),
	"meridian_gt":       Vector3(.96, .91, 1.07),
	"mesa_camper":       Vector3(.958, .85, 1.03),
	"mesa_suntrail":     Vector3(.98, .93, 1.0),
	"mistral":           Vector3(.99, .84, 1.02),
	"nacre_barchetta":   Vector3(.975, 1.11, 1.01),
	"nerezza":           Vector3(1.026, 1.16, .97),
	"oriole":            Vector3(.979, .79, .97),
	"pacifica_wagon":    Vector3(.983, .97, 1.055),
	"redtail":           Vector3(.962, 1.27, .99),
	"salt_flat":         Vector3(.937, 1.19, 1.075),
	"saltmarsh":         Vector3(.951, 1.05, .94),
	"seawall":           Vector3(1.0, .85, 1.0),
	"solena":            Vector3(1.015, .88, 1.055),
	"sundial":           Vector3(.987, 1.065, .96),
	"sunline_taxi":      Vector3(1.016, .77, .91),
	"surfside":          Vector3(1.057, 1.11, 1.06),
	"tamarack":          Vector3(.986, 1.14, .965),
	"tideline":          Vector3(.95, 1.14, .91),
	"tidepool":          Vector3(1.014, .94, .97),
	"upland_recovery":   Vector3(.933, 1.14, .9),
	"vela_spider":       Vector3(1.047, .99, .925),
	"wickline":          Vector3(.977, .91, .94),
}

## Seconds from key turn to the first firing in each recording, at native rate.
## The WAV intro plays once. The loop region contains only the settled idle.
const STARTERS := {
	"compact": {"clip": "compact_key", "catch": .75},
	"sedan": {"clip": "key", "catch": .6},
	"hot": {"clip": "hot_key", "catch": .57},
	"rally": {"clip": "rally_key", "catch": .65},
	"sport": {"clip": "sport_key", "catch": .76},
	"super": {"clip": "super_key", "catch": .62},
	"heritage": {"clip": "old_key", "catch": .7},
	"ute": {"clip": "ute_key", "catch": .56},
	"van": {"clip": "van_key", "catch": .86},
	"mesa": {"clip": "truck_key", "catch": .69},
	"diesel": {"clip": "heavy_key", "catch": 1.05},
	"bus": {"clip": "bus_key", "catch": .81},
	"sweeper": {"clip": "service_key", "catch": .65},
}

## Per-model ignition times in seconds. Each entry selects a matched
## key_<id> and depart_<id> pair, while the hard launch stays with the engine.
const STARTER_OVERRIDES := {
	"arroyo": .75, "linara": .61, "sunline_taxi": .85, "dunlin": .45, "pacifica_wagon": .69,
	"saltmarsh": .57, "oriole": .65, "headland_crossover": .84, "mistral": .73,
	"mesa_camper": .71, "upland_recovery": .729, "meridian_gt": .64, "fulmar": .59,
	"nacre_barchetta": .6, "nerezza": .61, "salt_flat": .64, "vela_spider": .49,
	"belltower": .56, "glider": .653, "solena": .609, "sundial": .592, "clifftop_4x4": .607,
	"breakwater_pickup": .621, "lowtide": .464, "tidepool": .569, "surfside": .647,
	"wickline": .663, "tideline": .608,
}

## These models keep the family ignition but not its shared pull-away.
const DEPART_ONLY := ["caprietta", "cannery", "redtail", "mesa_suntrail", "seawall"]

## The upper take was recorded or edited to run this much faster than the
## middle take. Both must follow the same firing frequency across the fade.
const PULL_RATIO := 1.41

## Measured centre frequencies of the steady driving takes.
const EXHAUST_HZ := {"four": 106, "boxer": 155, "six": 177, "twelve": 213,
	"eight": 137, "work": 91, "freight": 89, "turbo": 143}
const COAST_HZ := {"light": 110, "deep": 145, "sport": 200, "heavy": 93}
const ENGINES := {
	"compact": {"pipe": "four", "coast": "light", "hz": 98},
	"sedan": {"pipe": "four", "coast": "light", "hz": 112},
	"hot": {"pipe": "turbo", "coast": "deep", "hz": 143},
	"rally": {"pipe": "boxer", "coast": "deep", "hz": 155},
	"sport": {"pipe": "six", "coast": "sport", "hz": 177},
	"super": {"pipe": "twelve", "coast": "sport", "hz": 213},
	"heritage": {"pipe": "eight", "coast": "deep", "hz": 145},
	"ute": {"pipe": "eight", "coast": "deep", "hz": 127},
	"van": {"pipe": "work", "coast": "heavy", "hz": 100},
	"mesa": {"pipe": "work", "coast": "heavy", "hz": 84},
	"bus": {"pipe": "freight", "coast": "heavy", "hz": 81},
	"diesel": {"pipe": "freight", "coast": "heavy", "hz": 94},
	"sweeper": {"pipe": "work", "coast": "heavy", "hz": 83},
}


## Resolve both clips once at entry and use the same pair for preloading.
static func startup(model_id: String) -> Dictionary:
	var profile := for_model(model_id)
	var base: Dictionary = STARTERS[profile]
	return {
		"clip": "key_" + model_id if STARTER_OVERRIDES.has(model_id) else base.clip,
		"catch": STARTER_OVERRIDES.get(model_id, base.catch),
		"depart": _departure(model_id, profile),
	}


static func _departure(model_id: String, profile: String) -> String:
	if STARTER_OVERRIDES.has(model_id) or model_id in DEPART_ONLY:
		return "depart_" + model_id
	return "depart_" + ENGINES[profile].pipe


## Fade a shared take out before extreme playback rates stretch the timbre.
## Clamping pitch while it remains audible would create a second engine note.
static func shared_weight(rate: float) -> float:
	return smoothstep(.80, .88, rate) * (1.0 - smoothstep(1.32, 1.52, rate))


## Fleet IDs, grouped by the recording used for the power unit.
static func for_model(id: String) -> String:
	match id:
		"arcflash":
			return "arc"
		"aster_sj90":
			return "aster"
		"brisa_runabout":
			return "brisa"
		"baylink_shuttle":
			return "bus"
		"madrigal", "juniper_sound":
			return "cargo"
		"cinder_m1":
			return "cinder"
		"caprietta", "mistral":
			return "compact"
		"cannery", "mesa_camper", "upland_recovery":
			return "diesel"
		"bay_ferry":
			return "ferry"
		"redtail", "belltower", "glider", "solena", "sundial":
			return "heritage"
		"kelp":
			return "kelp"
		"kelp_sound", "harbor_launch":
			return "launch"
		"marisma_h7":
			return "marisma"
		"mesa_suntrail":
			return "mesa"
		"oriole_h3":
			return "oriole"
		"ocean_line_train":
			return "rail"
		"alta_rally":
			return "rally"
		"palisade_rib":
			return "rib"
		"arroyo", "juniper", "linara", "sunline_taxi", "dunlin", "pacifica_wagon", "saltmarsh", "oriole", "headland_crossover":
			return "sedan"
		"serein_sloop":
			return "sloop"
		"kestrel":
			return "hot"
		"tamarack":
			return "sport"
		"corona", "fulmar", "meridian_gt", "nacre_barchetta", "nerezza", "salt_flat", "vela_spider":
			return "super"
		"seawall":
			return "sweeper"
		"agave_lx", "clifftop_4x4", "breakwater_pickup", "lowtide", "tidepool":
			return "ute"
		"harbor_van", "surfside", "wickline", "tideline":
			return "van"
		"isla_twin", "lucerna_flybridge":
			return "yacht"
	return ""
