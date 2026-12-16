extends RefCounted

const Train := preload("res://scripts/game/transit/train.gd")
const TRACK_X := 10.4
const CONCRETE := Color("#bcb9aa")
const STEEL := Color("#adb6b4")
const GRAPHITE := Color("#38464a")
const STATIONS := ["01   CABRILLO", "02   MERCADO", "03   BASIN GATE"]


static func build(zone) -> Vector3:
	for index in Train.STOPS.size():
		var z: float = -Train.STOPS[index]
		# The prefab's local X is the track axis; +Z points out to sea.
		zone.building("cabrillo_station", Vector3(TRACK_X + 4.26, zone.QUAY, z), -PI / 2)
		zone.prop("ocean_ticket_kiosk", Vector3(TRACK_X + 13.2, zone.QUAY, z + 17.9), PI / 2)
		zone.prop("ocean_bus_shelter", Vector3(30, zone.QUAY, z + 17.5), -PI / 2)
		zone.prop("palisade_bench", Vector3(26.5, zone.QUAY, z - 10), PI / 2)
		zone.prop("cabrillo_planter", Vector3(26.5, zone.QUAY, z - 14.2))
		# Height and rail shoe match the built-in guideway at either end.
		if index > 0:
			_span(zone, z + 23.3, -Train.STOPS[index - 1] - 23.3)
		for side in [-1, 1]:
			var face := Vector3(TRACK_X + 3.65, zone.QUAY + 9.18, z + 17.9 * side)
			zone.pieces.box(face, Vector3(3.92, 0.63, 0.14), zone.INK)
			for post in [-1.76, 1.76]:
				zone.pieces.box(face + Vector3(post, -0.84, 0), Vector3(0.08, 1.69, 0.10), zone.MARINA, true)
			for facing in [-1, 1]:
				zone.pieces.sign(STATIONS[index], face + Vector3.BACK * 0.08 * facing, 52,
						0 if facing == 1 else PI, 0.007)
	for z: float in [21.0, -Train.STOPS.back() - 21.0]:
		var bumper := Vector3(TRACK_X, zone.QUAY + 7.41, z)
		zone.pieces.box(bumper, Vector3(1.38, 1.26, 0.42), GRAPHITE, true)
		zone.pieces.box(bumper + Vector3.UP * 0.48, Vector3(1.64, 0.28, 0.53), zone.GOLD)
	return Vector3(TRACK_X, zone.QUAY + Train.TRACK_HEIGHT, 0.0)


static func _span(zone, start: float, end: float) -> void:
	var length := end - start
	var count := ceili(length / 16.0)
	var span := length / count
	var middle := Vector3(TRACK_X, zone.QUAY, (start + end) / 2)
	zone.solid(middle + Vector3.UP * 6.1375, Vector3(0.90, 1.295, length))
	for i in count:
		var joint := Vector3(TRACK_X, zone.QUAY, start + span * i)
		var center := joint + Vector3.BACK * span * 0.5
		zone.pieces.box(center + Vector3.UP * 6.125, Vector3(0.90, 1.27, span - 0.035), CONCRETE)
		zone.pieces.box(center + Vector3.UP * 6.772, Vector3(0.66, 0.026, span), STEEL)
		for side in [-1, 1]:
			zone.pieces.box(center + Vector3(side * 0.465, 6.02, 0), Vector3(0.052, 0.115, span), GRAPHITE)
		zone.pieces.box(joint + Vector3.UP * 2.45, Vector3(1.26, 4.90, 1.21), CONCRETE, true)
		zone.pieces.box(joint + Vector3.UP * 0.16, Vector3(1.68, 0.32, 1.62), GRAPHITE, true)
		zone.pieces.box(joint + Vector3.UP * 5.08, Vector3(2.23, 0.52, 1.74), CONCRETE)
		zone.pieces.box(joint + Vector3.UP * 5.415, Vector3(1.19, 0.15, 1.25), GRAPHITE)
		if i % 4 == 1:
			zone.pieces.box(joint + Vector3(1.95, 4.19, 0), Vector3(0.14, 8.38, 0.14), GRAPHITE, true)
			zone.pieces.box(joint + Vector3(1.95, 8.48, 0), Vector3(0.38, 0.66, 0.20), zone.INK)
			zone.pieces.box(joint + Vector3(1.95, 8.55, 0), Vector3(0.23, 0.23, 0.22), Color("#5ceaad"))
