extends RefCounted

const RUNWAY_LENGTH := 1040.0
const RUNWAY_Z := -450.0
const PAD_X := 55.0
const PAINT := Color("#efece2")


static func build(zone, rotorcraft: bool) -> Vector3:
	var datum: float = zone.QUAY
	zone.slab("gravel", Vector3(-60, datum, RUNWAY_Z), Vector3(80, 3, RUNWAY_LENGTH))
	zone.slab("asphalt", Vector3(0, datum, RUNWAY_Z), Vector3(40, 3, RUNWAY_LENGTH))
	# The apron, bypass taxiway and both turnouts meet the runway at grade.
	zone.slab("concrete", Vector3(100, datum, -70), Vector3(160, 3, 280))
	zone.slab("concrete", Vector3(100, datum, -870), Vector3(160, 3, 200))
	zone.slab("gravel", Vector3(44, datum, -490), Vector3(48, 3, 560))
	zone.slab("asphalt", Vector3(79, datum, -490), Vector3(22, 3, 560))
	zone.slab("gravel", Vector3(135, datum, -490), Vector3(90, 3, 560))
	zone.pieces.box(Vector3(79, datum + 0.008, RUNWAY_Z), Vector3(0.24, 0.012, 950), zone.GOLD)
	for z in [-41.0, -859.0]:
		zone.pieces.box(Vector3(49.5, datum + 0.008, z), Vector3(59, 0.012, 0.22), zone.GOLD)
		for x in [30.0, 30.5]:
			zone.pieces.box(Vector3(x, datum + 0.008, z), Vector3(0.24, 0.012, 17), zone.GOLD)
	for side in [-1, 1]:
		var end: float = RUNWAY_Z + side * 492.0
		zone.pieces.box(Vector3(side * 18.4, datum + 0.01, RUNWAY_Z), Vector3(0.36, 0.016, 986), PAINT)
		for stripe in range(-6, 6):
			zone.pieces.box(Vector3((stripe + 0.5) * 2.65, datum + 0.01, end - side * 11),
					Vector3(1.37, 0.016, 20.0), PAINT)
		for x in [-10.2, 10.2]:
			zone.pieces.box(Vector3(x, datum + 0.01, end - side * 125), Vector3(3.9, 0.016, 34), PAINT)
		for i in 41:
			var at := Vector3(side * 19.5, datum, 39.0 - 24.5 * i)
			zone.pieces.drum(at + Vector3.UP * 0.045, 0.40, 0.09, zone.INK)
			zone.pieces.drum(at + Vector3.UP * 0.145, 0.19, 0.11, Color("#c7eef8"))
	for i in 30:
		zone.pieces.box(Vector3(0, datum + 0.01, -15.0 - 30.0 * i), Vector3(0.46, 0.016, 14), PAINT)
	_pad(zone, Vector3(PAD_X, datum, 0))
	_pad(zone, Vector3(54, datum, -905))
	for z in [-12, -85, -156, -812, -896]:
		zone.building("balsa_freight_shed", Vector3(126, datum, z), PI / 2)
		zone.building("quarry_substation", Vector3(161, datum, z))
		for i in 4:
			zone.prop("harbor_removable_bollard", Vector3(102, datum, z + 9 + i * 2.9))
			zone.prop("marina_streetlamp", Vector3(97, datum, z - 20 + i * 12), PI / 2)
	zone.building("harbor_bus_depot", Vector3(136, datum, -319), PI / 2)
	zone.building("signal_pump", Vector3(122, datum, -254), PI / 2)
	zone.building("point_relay_garage", Vector3(125, datum, -656), PI / 2)
	zone.building("cypress_firehouse", Vector3(125, datum, -719), PI / 2)
	for i in 60:
		var z := 63 - i * 17
		zone.plant("palm", Vector3(-86 + 4 * sin(i), datum, z), i)
		zone.plant("dune_grass", Vector3(-74 + 8 * sin(i * 3.2), datum, z - 2), i)
		zone.plant("agave", Vector3(-88 + 3 * cos(i), datum, z + 1), i)
		if z < -220 and z > -754:
			zone.plant("pine", Vector3(161, datum, z), i)
	for i in 36:
		zone.prop("bayline_chainlink_fence", Vector3(-96, datum, 62 - i * 2.88), PI / 2)
	zone.prop("egret_guard_tower", Vector3(-61, datum, -23), PI / 2)
	zone.prop("ocean_bus_shelter", Vector3(96, datum, 21), -PI / 2)
	zone.prop("aster_wayfinder", Vector3(95, datum, 16), -PI / 2)
	return Vector3(PAD_X if rotorcraft else 0.0, datum + 0.002, 0.0)


static func _pad(zone, at: Vector3) -> void:
	var level := at + Vector3.UP * 0.014
	zone.pieces.drum(level, 24.0, 0.022, Color("#45595d"))
	level.y += 0.023
	for i in 48:
		var angle := TAU * i / 48.0
		var normal := Vector3(cos(angle), 0, sin(angle))
		zone.pieces.box(level + normal * 9.6, Vector3(0.52, 0.016, 1.31),
				zone.GOLD, false, normal.cross(Vector3.UP))
	for side in [-1, 1]:
		zone.pieces.box(level + Vector3.RIGHT * side * 2.7, Vector3(1.2, 0.016, 9.8), PAINT)
	zone.pieces.box(level, Vector3(4.2, 0.016, 1.2), PAINT)
