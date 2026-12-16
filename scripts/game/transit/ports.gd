extends Node3D

## Separate transport districts share a stretch of the Juniper waterfront.
const Boat := preload("res://scripts/game/transit/boat.gd")
const Air := preload("res://scripts/game/transit/aircraft.gd")
const Line := preload("res://scripts/game/transit/viaduct.gd")
const Airfield := preload("res://scripts/game/transit/airfield.gd")
const BuildingLod := preload("res://scripts/game/session/building_lod.gd")
const Pieces := preload("res://scripts/world/model_pieces.gd")
const Paving := preload("res://scripts/world/paving_styles.gd")
const Street := preload("res://scripts/streetscape/streetscape_builder.gd")
const QUAY := Boat.PIER_HEIGHT
const INK := Color("#264850")
const GOLD := Color("#efad42")
const IVORY := Color("#ede9d9")
const MARINA := Color("#217d79")
const AIRFIELD_CENTER := Vector3(0, 0, -450)
const AIRFIELD_LIMIT := Vector3(2500, 1050, 2600)

var pieces: Pieces
var _buildings := BuildingLod.new()
var _props: Array[Dictionary] = []
var _airfield := false
var _rail := false
var _freighter := false
var _solids: StaticBody3D


func build(model_id: String) -> Transform3D:
	_airfield = Air.AIRFRAMES.has(model_id)
	_rail = model_id == "ocean_line_train"
	_freighter = model_id in ["madrigal", "juniper_sound"]
	pieces = Pieces.new(self, "QuayDetails")
	_solids = StaticBody3D.new()
	_solids.name = "Foundations"
	add_child(_solids)
	_bay()
	var spawn: Vector3
	if _airfield:
		spawn = Airfield.build(self, Air.AIRFRAMES[model_id].has("climb"))
	else:
		_esplanade()
		if _rail:
			spawn = Line.build(self)
		else:
			spawn = _marina(model_id)
	pieces.finish()
	Street.build_game(self, _props)
	_props.clear()
	return Transform3D(Basis.IDENTITY, spawn)


func controls_hint(model_id: String) -> String:
	if model_id == "ocean_line_train":
		return "W/S • вперёд / назад    Пробел • тормоз    Остановки и двери автоматические"
	if Boat.HULLS.has(model_id):
		return "W/S • ход    A/D • руль    Пробел • тормоз    Выход у причала"
	var helicopter: bool = Air.AIRFRAMES[model_id].has("climb")
	return ("W/S • %s    A/D • %s    Num 8/5 · ↑/↓ • нос вниз / вверх    " +
			"Num 4/6 · ←/→ • крен    Пробел • %s") % [
			"вверх / вниз" if helicopter else "тяга", "поворот" if helicopter else "поворот носа",
			"зависнуть" if helicopter else "тормоз"]


static func airfield_margin(at: Vector3) -> Vector3:
	return AIRFIELD_LIMIT - (at - AIRFIELD_CENTER).abs()


func out_of_bounds(at: Vector3) -> bool:
	if _airfield:
		var margin := airfield_margin(at)
		return at.y < -0.5 or margin[margin.min_axis_index()] < 0.0
	return at.y < -0.5 or absf(at.x + 100.0) > 930.0 or absf(at.z + 410.0) > 1040.0


func _bay() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "JuniperBay"
	var water := PlaneMesh.new()
	water.size = Vector2(13000, 13000)
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://locations/juniper_quay/harbor_water.gdshader")
	water.material = surface
	sea.mesh = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	_place("res://locations/juniper_quay/foothills.tscn", Vector3(-95, -2.0, -420))
	# A lighthouse marks the seaward end of the breakwater. Leave a channel
	# to port for deep-draught traffic and keep the high mast clear of spans.
	slab("stone", Vector3(-358, QUAY, -390), Vector3(36, 4, 148))
	building("needle_point_light", Vector3(-358, QUAY, -345))
	building("signal_pump", Vector3(-357, QUAY, -433))
	for i in 10:
		plant("pine", Vector3(-372 + i % 3 * 3, QUAY, -363 - i * 6), i)
	if not _freighter:
		_ship("madrigal", Vector3(-294, 0, -199), 0.21, Vector3(19.2, 9.2, 119.0))
	_ship("bay_ferry", Vector3(-226, 0, -704), 2.67, Vector3(10.0, 5.2, 34.0))
	# A second, independently accessible quay beyond the shipping lane.
	slab("stone", Vector3(-472, QUAY, -76), Vector3(120, 4, 230))
	building("harbor_cannery", Vector3(-443, QUAY, -129), -PI / 2)
	building("marlin_gantry", Vector3(-464, QUAY, -38))
	for i in 3:
		_place("res://locations/juniper_quay/berth.tscn", Vector3(-408, QUAY, -70 + i * 16))
	# City silhouettes set back from the quay and from the runway approach.
	var towers := ["bellweather_tower", "terrace_court", "pacific_plaza", "tidal_spire",
			"breakwater_lofts", "oceanic_labs", "caldera_commons", "paloma_pyramid",
			"strand_flatiron", "suncrest_exchange", "vermilion_tower"]
	var offset := 210.0 if _airfield else 120.0
	slab("concrete", Vector3(offset + 100, QUAY, -430), Vector3(260, 3.0, 1150))
	for i in 21:
		var x := offset + float((i * 73) % 147)
		var z := 98.0 - i * 51.0
		building(towers[(i * 5 + floori(i / 3.0)) % towers.size()], Vector3(x, QUAY, z), PI / 2)
		if i % 2 == 1:
			building(towers[(i + 2) % towers.size()], Vector3(x + 62, QUAY, z))
		if i > 0:
			for j in 3:
				var avenue := Vector3(offset - 26, QUAY, z + 14 * j)
				plant("tree" if i % 3 else "palm", avenue, i + j)
				plant("shrub", avenue + Vector3(-1, 0, 2.5), 2 * i + j)


func _esplanade() -> void:
	# Flush surfaces let pedestrians follow the shore between the three stops.
	slab("concrete", Vector3(34, QUAY, -430), Vector3(52, 3, 1150))
	slab("asphalt", Vector3(68, QUAY, -430), Vector3(16, 3, 1150))
	slab("brick", Vector3(83, QUAY, -430), Vector3(14, 3, 1150))
	for i in 96:
		var z := 140.0 - i * 12.0
		pieces.box(Vector3(68, QUAY + 0.008, z), Vector3(0.16, 0.014, 5), GOLD)
		if i % 2 == 0:
			plant("palm", Vector3(24.4, QUAY, z), i >> 1)
			plant("agave", Vector3(24.9, QUAY, z + 1.6), i)
			plant("tree", Vector3(57.7, QUAY, z + 1.0), i >> 1)
		if i % 3 == 0:
			prop("marina_streetlamp", Vector3(21, QUAY, z), PI / 2)
	var buildings := ["windward_motel", "tidal_fishmarket", "pelican_ferry", "breakwater_lofts",
			"manta_diner", "citrus_market", "harbor_cannery", "paper_nautilus", "seafoam_cycles",
			"embarcadero_clock", "breakwater_lofts", "balsa_freight_shed", "quarry_substation",
			"signal_pump", "tidal_fishmarket", "aliso_court", "windward_motel", "poppy_surf",
			"pelican_ferry", "marina_bathhouse", "needle_point_light"]
	for i in buildings.size():
		building(buildings[i], Vector3(41.8, QUAY, 98 - i * 52), PI / 2)


func _marina(model_id: String) -> Vector3:
	var entry: Dictionary = Boat.Vessels.MODELS.get(model_id, Boat.EXTRA_VESSELS.get(model_id))
	for stop in [0.0, -360.0, -820.0]:
		if _freighter:
			# Deep water all the way to the quay, with a continuous 176 m berth.
			for side in [-1, 1]:
				slab("concrete", Vector3(4, QUAY, stop + 56 * side), Vector3(8, 4.5, 64))
				for i in 4:
					prop("marina_streetlamp", Vector3(6, QUAY, stop + (32 + 16 * i) * side), PI / 2)
		for i in range(-1, 2):
			var z: float = stop + 16 * i
			_place("res://locations/juniper_quay/berth.tscn", Vector3(4, QUAY, z))
			prop("marina_streetlamp", Vector3(6.6, QUAY, z + 5), PI / 2)
			prop("harbor_removable_bollard", Vector3(0.72, QUAY, z + 7.5))
			prop("palisade_bench", Vector3(5.5, QUAY, z - 2.1), PI / 2)
		prop("breakwater_lifebuoy", Vector3(4.5, QUAY, stop - 8), PI / 2)
		prop("ocean_ticket_kiosk", Vector3(10, QUAY, stop + 1), -PI / 2)
		prop("aster_wayfinder", Vector3(9.5, QUAY, stop - 8), -PI / 2)
		for i in 4:
			plant("palm", Vector3(12.5, QUAY, stop - 17.0 + i * 10), i)
			prop("cabrillo_planter", Vector3(9.4, QUAY, stop - 17.0 + i * 10))
		for i in 17:
			prop("embarcadero_railing", Vector3(8.23, QUAY, stop - 25.4 - i * 2.8), PI / 2)
		pieces.box(Vector3(5.0, QUAY + 3.42, stop - 16), Vector3(6.0, 0.90, 0.18), INK)
		pieces.sign("JUNIPER   /   PIER %02d" % (1 + [0.0, -360.0, -820.0].find(stop)),
				Vector3(5.0, QUAY + 3.42, stop - 15.90), 60, 0, 0.008)
		for x in [2.28, 7.72]:
			pieces.box(Vector3(x, QUAY + 1.72, stop - 16), Vector3(0.14, 3.44, 0.14), MARINA, true)
	# The buoy pairs lead to the far quay and bend back towards the lighthouse.
	for i in 13:
		var x := -89.0 - 57.0 * sin(i * 0.57 + 0.25) - 5.2 * i
		for side in [-1, 1]:
			var marker := Vector3(x + side * (41 if _freighter else 24), 0, -85 - 54 * i)
			var stripe := Color("#e06134") if side < 0 else Color("#249684")
			pieces.drum(marker + Vector3.UP * 0.24, 1.65, 0.70, stripe)
			pieces.drum(marker + Vector3.UP * 0.79, 0.64, 0.50, IVORY)
			pieces.drum(marker + Vector3.UP * 1.31, 0.71, 0.55, stripe, true)
			solid(marker + Vector3.UP * 0.47, Vector3(1.34, 1.35, 1.34))
	var bounds: Array = entry.bounds
	return Vector3(-maxf(-bounds[0][0], bounds[1][0]) - 0.42, 0, 0)


func _ship(id: String, at: Vector3, yaw: float, size: Vector3) -> void:
	var ship := _place("res://locations/harbor_fleet/%s.tscn" % id, at, yaw)
	for body: StaticBody3D in ship.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 2
		body.collision_mask = 3
	var hull := StaticBody3D.new()
	hull.collision_layer = 2
	hull.collision_mask = 3
	ship.add_child(hull)
	solid(Vector3(0, size.y * 0.32, 0), size, Basis.IDENTITY, hull)


func _place(path: String, at: Vector3, yaw := 0.0) -> Node3D:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	return node


func building(id: String, at: Vector3, yaw := 0.0) -> void:
	var placed := _place("res://assets/architecture/%s.glb" % id, at, yaw)
	_buildings.attach(placed)


func prop(id: String, at: Vector3, yaw := 0.0) -> void:
	_props.append({"kind": id, "position": at, "rotation": yaw})
	if id == "marina_streetlamp":
		var marker := Marker3D.new()
		var fixture: Dictionary = Street.Furniture.LOCAL_LIGHTS[id]
		marker.position = at + Basis(Vector3.UP, yaw) * fixture.lens
		marker.set_meta(&"fixture", "marina")
		marker.set_meta(&"beam", Basis(Vector3.UP, yaw) * fixture.beam)
		marker.add_to_group(&"road_kit_lamp")
		add_child(marker)


func plant(kind: String, at: Vector3, seed_index: int) -> void:
	_props.append({"kind": kind, "position": at, "variant": seed_index % 4,
			"rotation": seed_index * 1.73, "scale": 0.90 + (seed_index % 5) * 0.055})
	if kind in Street.CANOPY:
		solid(at + Vector3.UP * 2.2, Vector3(0.42, 4.4, 0.42))


func solid(center: Vector3, size: Vector3, axes := Basis.IDENTITY, body := _solids) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(axes, center)
	body.add_child(shape)


func slab(finish: String, top: Vector3, size: Vector3) -> void:
	var slab_mesh := BoxMesh.new()
	slab_mesh.size = size
	slab_mesh.material = Paving.material_for(finish)
	var surface := MeshInstance3D.new()
	surface.mesh = slab_mesh
	surface.position = top - Vector3.UP * size.y * 0.5
	add_child(surface)
	solid(surface.position, size)
