extends RefCounted

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const TITLE := "Квартал Мареа"
const PAVEMENT := .14
const SIDEWALK := .15
const LAWN := .015

## Metres in plan: X, Z, yaw. The shops' street-facing elevations point towards local -Z.
const FRONTAGES := [
	["redwood_corner", 20.8, 16.3, 0], ["sienna_tailor", 32.5, 16.9, 0],
	["paper_nautilus", 51, 20, 0], ["seafoam_cycles", 66.9, 16.5, 0],
	["aliso_court", 81.5, 17.15, 0], ["side_b_records", 18.5, 34.6, 90],
	["laurel_duplex", 16.3, 49.4, 90], ["hillcourt_apts", 21.8, 68.2, 90],
	["manta_diner", 27.1, -19.2, 180], ["solstice_cinema", 55.8, -26.3, 180],
	["bayglass_florist", 76.8, -16.1, 180], ["breakwater_lofts", 20.4, -47.7, 90],
	["strand_flatiron", 32.3, -82.6, 90], ["citrus_market", -23, -17.5, 180],
	["sunset_laundrette", -42.5, -17.5, 180], ["cypress_firehouse", -67.7, -20.0, 180],
	["seacliff_walkup", -18.9, -35.6, -90], ["kestrel_house", -20.0, -55.4, -90],
	["solano_bungalow", -17.35, -75.9, -90], ["civic_tide_library", -27.8, 23.2, 0],
	["poppy_surf", -52.8, 18.8, 0], ["morada_adobe", -17.1, 44.6, -90],
]

## These inner courtyards sit beyond the shopfront paving at the base grade.
const BACKLOTS := [
	["terrace_court", -60, -64, 13], ["bellweather_tower", 76, -73, -10],
	["arbol_school", -49, 52, 180],
]
const FURNITURE := [
	["palisade_bench", 45.1, 9.0, 0], ["cedar_litter_basket", 47.15, 9.08, 0],
	["valencia_bike_rack", 63.1, 9, 0], ["mirador_hydrant", 24.7, -7.92, 0],
	["ocean_bus_shelter", -34.3, 9.4, 0], ["juniper_stop_post", -30.4, 8.19, 0],
	["palisade_bench", -39.6, 9.2, 0], ["mesa_parking_meter", -48.1, -8.13, 180],
	["coral_crossing_signal", 10.1, -13.1, 180], ["coral_crossing_signal", 10.1, 13.1, 0],
	["mission_signal_cabinet", -10.0, 17.1, -90], ["aster_wayfinder", 39.9, 12.7, 90],
	["paseo_refill", 37.9, 20.1, 90], ["cabrillo_planter", 35.9, 13.0, 0],
]
const AVENUE_TREES := [
	["palm", -63.8, -8.6, 101], ["tall_palm", -46.6, -8.8, 19], ["fan_palm", -22.5, -8.6, 220],
	["fan_palm", 17.9, -8.8, 65], ["palm", 39.4, -8.5, 166], ["tall_palm", 68.2, -8.6, 28],
	["palm", -52.0, 8.8, 65], ["fan_palm", -24.1, 8.7, 3], ["tall_palm", 28.1, 8.85, 184],
	["palm", 37.0, 8.6, 88], ["fan_palm", 58.2, 8.7, 11], ["palm", 78.9, 8.75, 135],
	["live_oak", 8.7, 40.1, 16], ["tall_palm", -8.6, 34.4, 111],
	["jacaranda", -8.8, -46.1, 64], ["fan_palm", 8.7, -29.8, 42],
]
const CARS := [
	["caprietta", 28.5, 5.94, -90], ["pacifica_wagon", 62.2, 5.93, -90],
	["sunline_taxi", 46.5, -5.93, 90], ["juniper", -23.2, -5.93, 90],
	["harbor_van", -48.4, 5.88, -90], ["agave_lx", 5.94, -42, 0],
]


static func build(layout: Layout, objects: Array[Dictionary]) -> void:
	# One closed residential loop, four avenue approaches and a through passage to the garden.
	_road(layout, "avenue_cross", 0, 0)
	_road(layout, "avenue_path_access", 24, 0)
	_road(layout, "avenue_straight_32", 56, 0)
	_road(layout, "avenue_straight_32", -56, 0)
	_road(layout, "avenue_street_t", -80, 0)
	_road(layout, "street_straight_32", -80, 24, -90)
	var arc := {"profile": "street", "a": [13.255, 0], "b": [24, -10.745], "end": [24, 0, -24]}
	layout.add_piece("drawn", _pose(-80, 0, 56, -90), arc)
	_road(layout, "street_straight_32", -56, 80)
	_road(layout, "avenue_street_t", 0, 80, -90)
	_road(layout, "avenue_straight_32", 0, 24, -90)
	_road(layout, "avenue_straight_32", 0, -24, 90)
	_road(layout, "avenue_straight_32", 0, -56, 90)
	_road(layout, "path_block_passage", 40, 16.77, -90)
	_road(layout, "path_to_park", 40, 40.77, -90)
	_road(layout, "park_fork", 40, 66.77, -90)

	for row: Array in FRONTAGES:
		_prop(objects, row, PAVEMENT)
	for row: Array in BACKLOTS:
		_prop(objects, row, -.12)
	for row: Array in FURNITURE:
		_prop(objects, row, SIDEWALK)
	for row: Array in AVENUE_TREES:
		_prop(objects, row, SIDEWALK)
	for row: Array in CARS:
		_prop(objects, row, .012)

	# Paving reaches from the sidewalk to the thresholds. Leave the passage mouth
	# and the west junction open. Each rectangular lot remains separately editable.
	for x: float in [-71, -47, -23, 23, 47, 71]:
		_prop(objects, [Catalog.PAVING_ID, x, -18.77, 0], PAVEMENT)
	for x: float in [-47, -23, 23, 55, 79]:
		_prop(objects, [Catalog.PAVING_ID, x, 18.77, 0], PAVEMENT)
	# The path flares at the junction. Its original stones sit just above the apron.
	_prop(objects, [Catalog.APRON_ID, 39, 18.77, 0], .115)
	for x: float in [-18.77, 18.77]:
		for z: float in [-86.77, -62.77, -38.77, 38.77]:
			_prop(objects, [Catalog.PAVING_ID, x, z, 90], PAVEMENT)
	_prop(objects, [Catalog.PAVING_ID, 18.77, 62.77, 90], PAVEMENT)
	for x: float in [45, 77]:
		_prop(objects, [Catalog.LAWN_ID, x, 60, 0], LAWN)
	for row: Array in [
		["live_oak", 58.2, 52.3, 37], ["jacaranda", 50.8, 71.8, 30], ["shore_pine", 75, 67, 13],
		["palm", 35, 57, 193], ["agave", 33.3, 58.2, 15], ["coastal_shrub", 34.7, 59.3, 19],
		["agave", 49.7, 67.5, 70], ["tide_court_bench", 45.3, 58.6, 130],
		["marina_streetlamp", 43.3, 57.8, -90], ["linden_picnic_table", 53.8, 55.5, -15],
	]:
		_prop(objects, row, LAWN)


static func _road(layout: Layout, id: String, x: float, z: float, yaw := 0.0) -> void:
	layout.add_piece(id, _pose(x, 0, z, yaw))


static func _prop(objects: Array[Dictionary], row: Array, grade: float) -> void:
	objects.append({"id": row[0], "pose": _pose(row[1], grade, row[2], row[3])})


static func _pose(x: float, y: float, z: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))
