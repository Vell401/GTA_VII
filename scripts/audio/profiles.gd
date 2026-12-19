extends RefCounted

## Windshields without a sealed cabin.
const OPEN_SEATS := ["caprietta", "nacre_barchetta", "vela_spider", "brisa_runabout",
	"palisade_rib", "serein_sloop"]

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

## Nominal playback anchors in Hz at 54% of redline. The exhaust retains
## the irregular firing and small pitch changes of the original vehicles.
const EXHAUST_HZ := {"four": 102, "boxer": 116, "six": 151, "twelve": 200,
	"eight": 140, "work": 81, "freight": 65}
const COAST_HZ := {"light": 104, "deep": 142, "sport": 194, "heavy": 75}
const ENGINES := {
	"compact": {"pipe": "four", "coast": "light", "hz": 104},
	"sedan": {"pipe": "four", "coast": "light", "hz": 96},
	"rally": {"pipe": "boxer", "coast": "light", "hz": 116},
	"sport": {"pipe": "six", "coast": "deep", "hz": 151},
	"super": {"pipe": "twelve", "coast": "sport", "hz": 200},
	"heritage": {"pipe": "eight", "coast": "deep", "hz": 149},
	"ute": {"pipe": "eight", "coast": "deep", "hz": 117},
	"van": {"pipe": "work", "coast": "heavy", "hz": 93},
	"mesa": {"pipe": "work", "coast": "heavy", "hz": 87},
	"bus": {"pipe": "freight", "coast": "heavy", "hz": 67},
	"diesel": {"pipe": "freight", "coast": "heavy", "hz": 65},
	"sweeper": {"pipe": "work", "coast": "heavy", "hz": 81},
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
