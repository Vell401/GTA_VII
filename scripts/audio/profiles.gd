extends RefCounted

## Windshields without a sealed cabin.
const OPEN_SEATS := ["caprietta", "nacre_barchetta", "vela_spider", "brisa_runabout",
	"palisade_rib", "serein_sloop"]

## A hard cut belongs to a specific car, not every model sharing its engine bank.
const LIMITERS := {"kestrel": "limiter_kestrel"}

## Seconds from key turn to the first firing in each recording, at native rate.
## The WAV intro plays once. The loop region contains only the settled idle.
const STARTERS := {
	"compact": {"clip": "compact_key", "catch": .56},
	"sedan": {"clip": "key", "catch": .68},
	"rally": {"clip": "rally_key", "catch": .95},
	"sport": {"clip": "sport_key", "catch": .78},
	"super": {"clip": "super_key", "catch": .74},
	"heritage": {"clip": "old_key", "catch": .62},
	"ute": {"clip": "ute_key", "catch": .57},
	"van": {"clip": "van_key", "catch": .88},
	"mesa": {"clip": "truck_key", "catch": .71},
	"diesel": {"clip": "heavy_key", "catch": .58},
	"bus": {"clip": "bus_key", "catch": .86},
	"sweeper": {"clip": "service_key", "catch": .74},
}

## Measured centre frequencies of the steady driving takes. Firing rate
## changes within each recording, so only apply small tuning corrections.
const EXHAUST_HZ := {"four": 121, "boxer": 143, "six": 200, "twelve": 245,
	"eight": 172, "work": 101, "freight": 98}
const COAST_HZ := {"light": 119, "deep": 178, "sport": 232, "heavy": 79}
const ENGINES := {
	"compact": {"pipe": "four", "coast": "light", "hz": 92},
	"sedan": {"pipe": "four", "coast": "light", "hz": 112},
	"rally": {"pipe": "boxer", "coast": "light", "hz": 129},
	"sport": {"pipe": "six", "coast": "deep", "hz": 186},
	"super": {"pipe": "twelve", "coast": "sport", "hz": 216},
	"heritage": {"pipe": "eight", "coast": "deep", "hz": 156},
	"ute": {"pipe": "eight", "coast": "deep", "hz": 125},
	"van": {"pipe": "work", "coast": "heavy", "hz": 108},
	"mesa": {"pipe": "work", "coast": "heavy", "hz": 79},
	"bus": {"pipe": "freight", "coast": "heavy", "hz": 77},
	"diesel": {"pipe": "freight", "coast": "heavy", "hz": 83},
	"sweeper": {"pipe": "work", "coast": "heavy", "hz": 78},
}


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
		"kestrel", "tamarack", "meridian_gt":
			return "sport"
		"corona", "fulmar", "nacre_barchetta", "nerezza", "salt_flat", "vela_spider":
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
