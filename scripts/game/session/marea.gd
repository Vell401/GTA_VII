extends RefCounted

## Extend the four open avenues of the starter block in the play copy only.
## Distances below are metres along each side of the loop, clockwise from north.
const Document := preload("res://tools/city_editor/document.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const STARTS := [88, 88, 104, 104]
const CORNER := {"profile": "avenue", "a": [22.0914, 0], "b": [40, 17.9086], "end": [40, 0, 40]}
## Set back the eight corner shops by their actual frontage depths. The first
## number marks the end of the starter pavement on that side of the street.
const SHOPS := [
	[[98.77, "sienna_tailor", 7.4], [98.77, "poppy_surf", 5.2]],
	[[83.0, "aliso_court", 6.9], [91.0, "citrus_market", 7.8]],
	[[80.0, "seafoam_cycles", 6.3], [87.0, "bayglass_florist", 6.2]],
	[[87.0, "tidal_fishmarket", 7.5], [83.0, "paper_nautilus", 10.1]],
]
const OUTSIDE := [
	[["bayside_clinic", -91, 13], ["breakwater_lofts", -49, 11], ["luma_music_hall", 0, 17],
		["suncrest_exchange", 53, 20], ["windward_motel", 101, 14]],
	[["oceanic_labs", -89, 15], ["point_relay_garage", -28, 19], ["pacific_plaza", 27, 18],
		["caldera_commons", 80, 29]],
	[["harbor_cannery", -92, 14], ["tidal_fishmarket", -52, 8], ["marina_bathhouse", 8, 21],
		["oyster_aquarium", 58, 14], ["pelican_ferry", 101, 11]],
	[["windward_motel", -98, 14], ["mesa_art_museum", -55, 14], ["embarcadero_clock", 0, 13],
		["terrace_court", 50, 19], ["breakwater_lofts", 98, 11]],
]
const INSIDE := [
	[["balsa_freight_shed", -73, 15], ["dawn_petrol", -28, 12], ["aliso_court", 24, 8],
		["bayside_clinic", 55, 13], ["hillcourt_apts", 89, 13]],
	[["breakwater_lofts", -84, 11], ["civic_tide_library", -43, 14], ["tidal_fishmarket", 26, 8],
		["windward_motel", 55, 14], ["seacliff_walkup", 89, 10]],
	[["juniper_victorian", -89, 8], ["kestrel_house", -68, 7], ["aliso_court", -41, 8],
		["dawn_petrol", 34, 12], ["breakwater_lofts", 80, 10]],
	[["civic_tide_library", -84, 14], ["bayglass_florist", -50, 7], ["laurel_duplex", -27, 7],
		["citrus_market", 24, 8], ["hillcourt_apts", 53, 13], ["aliso_court", 91, 8]],
]
const SKYLINE := [
	["tidal_spire", 248, -83], ["paloma_pyramid", 308, -12], ["twin_gate", 264, 52],
	["vermilion_tower", 241, 130], ["marina_rotunda", -239, 116], ["strand_flatiron", -262, -31],
	["oceanic_labs", -229, -113], ["bellweather_tower", 147, -237],
]
const WALKERS := [
	{"points": [[-53, 0.14, -10.16], [-15, 0.14, -10.16]], "count": 6, "lane": 0.26},
	{"points": [[-60, 0.14, 11.16], [-15, 0.14, 11.16]], "count": 5, "lane": 0.22},
	{"points": [[15, 0.15, 10.36], [40, 0.15, 10.36], [76, 0.15, 10.36]], "count": 10, "lane": 0.24},
	{"points": [[15, 0.15, -10.24], [77, 0.15, -10.24]], "count": 8, "lane": 0.28},
	{"points": [[10.32, 0.15, 18], [10.32, 0.15, 64]], "count": 6, "lane": 0.26},
	{"points": [[-10.25, 0.15, -60], [-10.25, 0.15, -16]], "count": 5, "lane": 0.24},
	{"points": [[10.15, 0.15, -74], [10.15, 0.15, -16]], "count": 6, "lane": 0.36},
	{"points": [[40, 0.15, 15], [40, 0.15, 62]], "count": 6, "lane": 0.45},
]


static func build(plan: Document) -> void:
	plan.new_starter()
	plan.presentation.walkers = WALKERS.duplicate(true)
	_object(plan, "mesa_suntrail", Vector3(-36.4, 0.012, -5.76), PI / 2)
	_object(plan, Catalog.FOOTHILLS_ID, Vector3.ZERO, 0)
	for item: Array in SKYLINE:
		_object(plan, item[0], Vector3(item[1], -0.035, item[2]), signf(item[1]) * PI * 0.5)
	for side in 4:
		var yaw := -side * PI / 2
		var frame := Basis(Vector3.UP, yaw)
		_side(plan, side, frame, yaw)
		_frontages(plan, side, frame, yaw)
	plan.layout.rebuild_ports()
	_harbor(plan)
	# The back of the school pavement leaves the walking line at Z 74.9
	# clear. The existing clockwise Baylink loop serves the new post.
	_object(plan, "juniper_stop_post", Vector3(-40, .15, 74), PI)


static func _side(plan: Document, side: int, frame: Basis, yaw: float) -> void:
	var out := Transform3D(Basis(Vector3.UP, yaw + PI / 2), frame * Vector3(0, 0, -STARTS[side]))
	plan.layout.pieces.append({"id": "avenue_straight_32", "pose": out})
	if STARTS[side] == 88:
		plan.layout.pieces.append({"id": "avenue_straight_16", "pose": out.translated_local(Vector3.RIGHT * 32)})
	var junction := Transform3D(frame, frame * Vector3(0, 0, -160))
	plan.layout.pieces.append({"id": "avenue_t", "pose": junction})
	for x in [-120, -88, -56, 24, 56, 88]:
		plan.layout.pieces.append({"id": "avenue_straight_32", "pose": junction.translated_local(Vector3.RIGHT * x)})
	plan.layout.pieces.append({"id": "drawn", "pose": junction.translated_local(Vector3.RIGHT * 120),
		"curve": CORNER.duplicate(true)})


static func _frontages(plan: Document, side: int, frame: Basis, yaw: float) -> void:
	_pave(plan, frame, -129, -170.77, 129, -225 if side == 2 else -222, "concrete")
	for hand in [-1, 1]:
		var shop: Array = SHOPS[side][1 if hand > 0 else 0]
		_pave(plan, frame, hand * 10.77, -149.23, hand * 105, -105, "brick")
		_pave(plan, frame, hand * 10.77, -105, hand * 37, -shop[0], "concrete")
		_object(plan, shop[1], frame * Vector3(hand * (10.77 + shop[2]), 0.14, -110), yaw + hand * PI / 2)
		_object(plan, "cabrillo_planter", frame * Vector3(hand * 12.25, 0.14, -99), yaw)
		_object(plan, "palisade_bench", frame * Vector3(hand * 13, 0.14, -123), yaw + hand * PI / 2)
		_object(plan, "marina_streetlamp", frame * Vector3(hand * 13, 0.14, -125), yaw + hand * PI / 2)
		_object(plan, "paseo_refill", frame * Vector3(hand * 12.25, 0.14, -119.5), yaw + hand * PI / 2)
		_object(plan, "jacaranda", frame * Vector3(hand * 17, 0.14, -96), yaw + hand)
		for x in [41, 63, 82, 102]:
			_object(plan, "live_oak", frame * Vector3(hand * x, 0.14, -110), yaw + x)
			_object(plan, "agave", frame * Vector3(hand * (x - 2), 0.14, -112), yaw + hand)
		for distance in [98, 112, 128]:
			_object(plan, "tall_palm" if distance == 112 else "palm",
				frame * Vector3(hand * 8.86, 0.15, -distance), yaw + distance)
		for distance in [19, 38, 72, 96, 116]:
			_object(plan, "fan_palm" if distance % 3 == 0 else "palm",
				frame * Vector3(hand * distance, 0.15, -168.8), yaw + distance)
			if distance < 105:
				_object(plan, "live_oak", frame * Vector3(hand * distance, 0.15, -151.15), yaw + distance)
		_object(plan, "palisade_bench", frame * Vector3(hand * 31, 0.15, -169.2), yaw + PI)
		_object(plan, "valencia_bike_rack", frame * Vector3(hand * 61, 0.15, -151.1), yaw)
		var a := frame * Vector3(hand * 10.12, 0.15, -92)
		var b := frame * Vector3(hand * 10.12, 0.15, -137)
		plan.presentation.walkers.append({"points": [[a.x, a.y, a.z], [b.x, b.y, b.z]],
			"count": 4, "lane": 0.24})
	for item: Array in OUTSIDE[side]:
		_object(plan, item[0], frame * Vector3(item[1], 0.14, -170.77 - item[2]), yaw + PI)
	for item: Array in INSIDE[side]:
		_object(plan, item[0], frame * Vector3(item[1], 0.14, -149.23 + item[2]), yaw)
	var first := frame * Vector3(-116, 0.15, -170.1)
	var last := frame * Vector3(116, 0.15, -170.1)
	plan.presentation.walkers.append({"points": [[first.x, first.y, first.z], [last.x, last.y, last.z]],
		"count": 14, "lane": 0.24})


static func _harbor(plan: Document) -> void:
	# The straight retaining wall follows the water asset's surveyed north edge.
	_object(plan, Catalog.WATER_ID, Vector3(0, -1.05, 390), 0)
	_pave(plan, Basis.IDENTITY, -129, 225, 129, 237.8, "stone")
	for i in range(-5, 6):
		_object(plan, Catalog.QUAY_EDGE_ID, Vector3(i * 24, 0, 237.66), 0)
		_object(plan, "marina_streetlamp", Vector3(i * 24, 0.14, 230), 0)
		_object(plan, "palm", Vector3(i * 24 + 3, 0.14, 230.5), 1.75 * i)
	for x in [-12, 43]:
		for i in 3:
			_object(plan, Catalog.BERTH_ID, Vector3(x, 0.14, 245.9 + 16 * i), 0)
			_object(plan, "marina_streetlamp", Vector3(x + 2.85, 0.14, 246 + 16 * i), PI / 2)
			_object(plan, "harbor_removable_bollard", Vector3(x - 3.2, 0.14, 252 + 16 * i), 0)
		_object(plan, "breakwater_lifebuoy", Vector3(x + 1.9, 0.14, 272), PI / 2)
		_object(plan, "palisade_bench", Vector3(x + 2.5, 0.14, 266), PI / 2)
	_object(plan, "brisa_runabout", Vector3(37.4, -1.02, 263), PI)
	_object(plan, "serein_sloop", Vector3(-18.75, -1.02, 271), PI)
	_object(plan, "needle_point_light", Vector3(-119, -0.035, 594), 0)
	_object(plan, "signal_pump", Vector3(-76, -0.035, 593), -0.1)
	_object(plan, "harbor_cannery", Vector3(-29, -0.035, 592), 0.1)
	_object(plan, "marlin_gantry", Vector3(48, -0.035, 591), -0.3)
	plan.presentation.walkers.append({"points": [[-121, 0.14, 233], [121, 0.14, 233]], "count": 12, "lane": 0.5})
	plan.presentation.walkers.append({"points": [[-16, 0.14, 235], [47, 0.14, 235]],
			"count": 2, "lane": 0.32, "workwear": true})


static func _pave(plan: Document, frame: Basis, x1: float, z1: float, x2: float, z2: float, id: String) -> void:
	var corners := PackedVector3Array([frame * Vector3(x1, 0.14, z1), frame * Vector3(x2, 0.14, z2)])
	plan.surfaces.append(Document.Paving.make(id, "rect", corners))


static func _object(plan: Document, id: String, at: Vector3, yaw: float) -> void:
	plan.objects.append({"id": id, "pose": Transform3D(Basis(Vector3.UP, yaw), at)})
