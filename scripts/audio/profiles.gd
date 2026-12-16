extends RefCounted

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
