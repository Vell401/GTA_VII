extends Node3D

const Terrain := preload("res://scripts/world/terrain.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Landmarks := preload("res://scripts/world/landmarks.gd")
const Viaduct := preload("res://scripts/transit/viaduct_frame.gd")

const CENTER_Z := -920.0
const START_X := -1075.0
const END_X := 1360.0
const TRACK_TOP := 17.9
const PLATFORM_Y := 18.84
const TRACK_SPACING := 2.45
const STOPS := [
	{"x": -905.0, "name": "Сэндпайпер", "en": "SANDPIPER", "color": Color("#e8a65d"),
		"bents": [-29.5, 0.5, 23.0]},
	{"x": -82.0, "name": "Палома-Пирс", "en": "PALOMA PIER", "color": Color("#68b9a5"),
		"bents": [-23.0, 0.0, 31.7]},
	{"x": 622.0, "name": "Эгретс-Уок", "en": "EGRETS WALK", "color": Color("#6a9ec5"),
		"bents": [-22.0, 0.0, 22.0]},
	{"x": 1260.0, "name": "Бейсин-Гейт", "en": "BASIN GATE", "color": Color("#d99072"),
		"bents": [-22.0, 0.0, 22.0]},
]
const CONCRETE := Color("#d7d2c4")
const BEAM := Color("#a7aca6")
const INK := Color("#213d49")
const TURQUOISE := Color("#287e76")
const WHITE := Color("#eee8d8")
const STRIPE := Color("#ecad53")
const MAX_SPEED := 24.0
const BRAKE := 2.25
const DWELL := 9.0


class Shuttle:
	var node: Node3D
	var side: float
	var at_stop: int
	var toward: int
	var direction: int
	var speed := 0.0
	var doors_open_for := DWELL
	var doors: Array[Node3D] = []


var _trains: Array[Shuttle] = []
var _rider: CharacterBody3D
var _ridden_train: Shuttle
var _alight_requested := false
var _supports := 0
var _viaduct: Viaduct
var _station_lights: Array[Dictionary] = []


func _ready() -> void:
	name = "OceanLine"
	_viaduct = Viaduct.new()
	_build_guideway()
	for i in STOPS.size():
		_build_station(i)
	_spawn_train(1.0, 1, 1)
	_spawn_train(-1.0, 3, -1)


func report() -> Dictionary:
	return {"stations": STOPS.size(), "trains": _trains.size(), "supports": _supports,
		"length_m": END_X - START_X}


func station_lights() -> Array[Dictionary]:
	return _station_lights


static func stop_location(index: int) -> Vector2:
	return Vector2(STOPS[index].x, CENTER_Z)


static func entrance(index: int, side := 1.0) -> Vector3:
	var x := float(STOPS[index].x) - 30.0
	var z := CENTER_Z + side * 17.35
	return Vector3(x, Terrain.surface_at(x, z) + 0.10, z)


static func platform(index: int, side := 1.0) -> Vector3:
	return Vector3(STOPS[index].x + 3.5, PLATFORM_Y + 0.06, CENTER_Z + side * 6.4)


func approach_side(index: int) -> float:
	var best := INF
	var side := 1.0
	var destination: float = STOPS[index].x
	for train in _trains:
		if train.at_stop == index and train.doors_open_for > 1.4:
			return train.side
		var x := train.node.position.x
		var distance := absf(destination - x)
		if (destination - x) * train.direction < 0:
			var terminal: float = STOPS[0].x if train.direction < 0 else STOPS[-1].x
			distance = absf(terminal - x) + absf(destination - terminal)
		if distance < best:
			best = distance
			side = train.side
	return side


func prompt(explorer: CharacterBody3D) -> String:
	if explorer == _rider:
		if _alight_requested:
			return "Высадка на станции %s" % STOPS[_ridden_train.toward].name
		return "E · Выйти на остановке" if _ridden_train.doors_open_for > 0 else (
				"Следующая · %s  |  E · Запросить выход" % STOPS[_ridden_train.toward].name)
	if explorer.flying:
		return ""
	var gate := _nearest(explorer.global_position, false)
	if gate.x >= 0:
		return "E · Подняться на платформу · %s" % STOPS[gate.x].name
	var stop := _nearest(explorer.global_position, true)
	if stop.x < 0:
		return ""
	if _train_at(stop.x, stop.y) != null:
		return "E · Сесть в монорельс"
	return "Монорельс · Ожидание поезда"


func interact(explorer: CharacterBody3D) -> void:
	if explorer == _rider:
		if _ridden_train.doors_open_for > 0.0:
			_alight()
		else:
			_alight_requested = not _alight_requested
		return
	if explorer.flying:
		return
	var gate := _nearest(explorer.global_position, false)
	if gate.x >= 0:
		var floor := platform(gate.x, float(gate.y))
		explorer.land_at(floor, floor + Vector3(1, 1.4, -gate.y * 8))
		return
	var stop := _nearest(explorer.global_position, true)
	if stop.x < 0:
		return
	var train := _train_at(stop.x, stop.y)
	if train == null:
		return
	_rider = explorer
	_ridden_train = train
	_alight_requested = false
	var floor := _rider_floor(train)
	_rider.board_transit(floor, floor + Vector3(3.0, 1.55, -9.0))


func release_rider() -> void:
	_rider = null
	_ridden_train = null
	_alight_requested = false


func _physics_process(delta: float) -> void:
	for train in _trains:
		_step(train, delta)
	if is_instance_valid(_rider):
		_rider.follow_transit(_rider_floor(_ridden_train))


func _step(train: Shuttle, delta: float) -> void:
	if train.doors_open_for > 0.0:
		train.doors_open_for = maxf(0.0, train.doors_open_for - delta)
		_slide_doors(train, minf(train.doors_open_for, DWELL - train.doors_open_for))
		if train.doors_open_for == 0.0:
			if train.at_stop + train.direction not in range(STOPS.size()):
				train.direction *= -1
			train.toward = train.at_stop + train.direction
		return
	var x: float = train.node.position.x
	var target: float = STOPS[train.toward].x
	var distance := absf(target - x)
	var chosen_speed := minf(MAX_SPEED, sqrt(2.0 * BRAKE * distance))
	train.speed = move_toward(train.speed, chosen_speed, BRAKE * delta)
	train.node.position.x = move_toward(x, target, train.speed * delta + 0.0001)
	if is_equal_approx(train.node.position.x, target):
		train.at_stop = train.toward
		train.speed = 0.0
		train.doors_open_for = DWELL
		if train == _ridden_train and _alight_requested:
			_alight()


func _slide_doors(train: Shuttle, elapsed: float) -> void:
	var opening := smoothstep(0.0, 0.72, elapsed)
	for door in train.doors:
		door.position.z = door.get_meta("closed_z") + opening * float(door.get_meta("slide"))


func _nearest(at: Vector3, upstairs: bool) -> Vector2i:
	for i in STOPS.size():
		for side in [-1, 1]:
			var point := platform(i, side) if upstairs else entrance(i, side)
			var distance := Vector2(at.x - point.x, at.z - point.z)
			var height_range := 1.35 if upstairs else 2.4
			var entry_range := 11.7 if upstairs else 7.0
			if absf(at.y - point.y) < height_range and absf(distance.y) < 3.4 and absf(distance.x) < entry_range:
				return Vector2i(i, side)
	return Vector2i(-1, 0)


func _train_at(index: int, side: int) -> Shuttle:
	for train in _trains:
		if train.at_stop == index and train.side == side and train.doors_open_for > 0.8:
			return train
	return null


func _rider_floor(train: Shuttle) -> Vector3:
	return train.node.global_position + Vector3(0, 0.94, -0.12)


func _alight() -> void:
	var floor := platform(_ridden_train.at_stop, _ridden_train.side)
	_rider.land_at(floor, floor + Vector3(6, 1.3, _ridden_train.side * 8))
	release_rider()


func _build_guideway() -> void:
	var pieces := Landmarks.Pieces.new(self, "TwinGuideway")
	var span := END_X - START_X
	var middle := (START_X + END_X) * 0.5
	for side: int in [-1, 1]:
		var z := CENTER_Z + side * TRACK_SPACING
		pieces.box(Vector3(middle, TRACK_TOP - 0.51, z), Vector3(span, 1.02, 0.97), BEAM, true)
		pieces.box(Vector3(middle, TRACK_TOP - 0.015, z), Vector3(span, 0.045, 0.80), Color("#697d7c"))
		pieces.box(Vector3(middle, TRACK_TOP - 0.24, z + side * 0.49), Vector3(span, 0.17, 0.085), WHITE)
	var positions := PackedFloat32Array([START_X])
	for x_value in range(int(START_X) + 17, int(END_X), 42):
		var x := float(x_value)
		for street: int in Layout.GRID_X:
			if absf(x - street) < 15.0:
				x = street + (15.0 if x >= street else -15.0)
				break
		positions.append(x)
	positions.append(END_X)
	# Culling the structural mesh by several spans avoids submitting the whole line from a sidewalk.
	for first in range(0, positions.size() - 1, 6):
		var frame := Viaduct.Frame.new()
		for i in range(first, mini(first + 6, positions.size() - 1)):
			var x := positions[i]
			Viaduct.guide_span(frame, x, positions[i + 1], TRACK_TOP, CENTER_Z, TRACK_SPACING)
			if i > 0:
				var ground := Terrain.surface_at(x, CENTER_Z) - 0.12
				var height := TRACK_TOP - 3.26 - ground
				pieces.drum(Vector3(x, ground + height * 0.5, CENTER_Z), 1.43, height, CONCRETE)
				pieces.box(Vector3(x, ground + 0.38, CENTER_Z), Vector3(2.0, 0.82, 1.86), CONCRETE, true)
				Viaduct.guide_bent(frame, Vector3(x, TRACK_TOP, CENTER_Z), TRACK_SPACING, ground, i % 4 == 2)
				_supports += 1
		_viaduct.finish(frame, pieces.group, "GuideSpans%d" % first)
	pieces.finish()


func _build_station(index: int) -> void:
	var station: Dictionary = STOPS[index]
	var x: float = station.x
	var pieces := Landmarks.Pieces.new(self, "Station_" + station.en.to_pascal_case())
	var frame := Viaduct.Frame.new()
	var origin := Vector3(x, PLATFORM_Y, CENTER_Z)
	for side: int in [-1, 1]:
		var platform_z := CENTER_Z + side * 7.05
		pieces.box(Vector3(x, PLATFORM_Y - 0.27, platform_z), Vector3(66.0, 0.54, 5.85), CONCRETE, true)
		pieces.box(Vector3(x, PLATFORM_Y + 0.018, CENTER_Z + side * 4.26), Vector3(65.8, 0.026, 0.33), STRIPE)
		Viaduct.platform(frame, pieces, origin, side, station.bents)
		var out := Vector3.BACK * side
		var edge := origin + out * 9.84
		for span: Vector2 in [Vector2(-33.0, 4.35), Vector2(8.65, 33.0)]:
			Viaduct.open_guard(frame, pieces, edge + Vector3.RIGHT * span.x, edge + Vector3.RIGHT * span.y, out)
		for end: float in [-32.88, 32.88]:
			var corner := edge + Vector3.RIGHT * end
			Viaduct.open_guard(frame, pieces, corner, corner - out * 5.38, Vector3.RIGHT * signf(end))
		for dx in [-26, -17, -8, 8, 17, 26]:
			pieces.box(Vector3(x + dx, PLATFORM_Y + 1.57, CENTER_Z + side * 9.34),
					Vector3(0.35, 3.14, 0.35), station.color)
		if index == 1:
			_paloma_canopy(pieces, frame, x, platform_z, side)
		else:
			for tile in range(6):
				var along := float(tile) - 2.5
				var y := 3.12 + cos(along * 0.49) * 0.75
				pieces.box(Vector3(x, PLATFORM_Y + y, platform_z + along * 1.12), Vector3(58.5, 0.21, 1.14),
						WHITE if tile in [1, 2, 3, 4] else station.color)
			for dx: float in [-19.0, 0.0, 19.0]:
				var lens := Vector3(x + dx, PLATFORM_Y + 3.42, platform_z + side * 0.52)
				frame.steel.box(lens + Vector3.UP * 0.19, Vector3(0.13, 0.40, 0.13), Viaduct.WEB)
				frame.steel.box(lens + Vector3.UP * 0.065, Vector3(2.14, 0.15, 0.34), Viaduct.FLANGE)
				frame.lens(lens - Vector3.UP * 0.035, Vector3(1.94, 0.07, 0.26))
				if dx != 0.0:
					frame.light(lens - Vector3.UP * 0.13, Vector3(0, -1.0, -side * 0.22), 9.0)
		for dx in [-22.0, -12.0, 14.0, 23.0]:
			pieces.box(Vector3(x + dx, PLATFORM_Y + 0.43, CENTER_Z + side * 8.86),
					Vector3(3.45, 0.45, 0.68), TURQUOISE)
		var sign_z := CENTER_Z + side * 9.56
		pieces.box(Vector3(x, PLATFORM_Y + 2.72, sign_z), Vector3(14.3, 1.04, 0.22), INK)
		for hook: float in [-5.62, 5.62]:
			frame.steel.box(Vector3(x + hook, PLATFORM_Y + 1.67, sign_z - side * 0.08), Vector3(0.13, 3.1, 0.17), Viaduct.WEB)
		pieces.sign(station.en, Vector3(x, PLATFORM_Y + 2.73, sign_z + side * 0.117), 46,
				0.0 if side > 0 else PI, 0.018)
		_build_access(pieces, frame, index, side)
	_viaduct.finish(frame, pieces.group, "PlatformStructure")
	_station_lights.append_array(frame.lamps)
	pieces.finish()


func _paloma_canopy(pieces: Landmarks.Pieces, frame: Viaduct.Frame, x: float, platform_z: float, side: int) -> void:
	var clay := Color("#a9563e")
	var bronze := Color("#ad8d65")
	var ivory := Color("#e6d4b8")
	var roof_glass := StandardMaterial3D.new()
	roof_glass.albedo_color = Color(0.41, 0.62, 0.60, 0.30)
	roof_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	roof_glass.roughness = 0.45
	roof_glass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for bay in 7:
		var px := x + (bay - 3) * 8.15
		var height := 3.54 + (0.32 if bay in [1, 3, 5] else 0.0)
		var edge := Vector3(px, PLATFORM_Y + height, platform_z + side * 2.66)
		var peak := edge + Vector3(0, 0.92, -side * 2.85)
		var inside := edge + Vector3(0, 0.24, -side * 5.29)
		var column_x := [x - 26.0, x - 17.0, x - 8.0, x, x + 8.0, x + 17.0, x + 26.0][bay] as float
		var column_z := platform_z + side * 2.29
		var joint_y := height + 0.12
		var foot := PLATFORM_Y + (2.12 if bay == 3 else 3.14)
		pieces.box(Vector3(column_x, (foot + PLATFORM_Y + joint_y) * 0.5, column_z),
			Vector3(0.31, PLATFORM_Y + joint_y - foot, 0.32), TURQUOISE)
		pieces.beam(Vector3(column_x, PLATFORM_Y + joint_y - 0.11, column_z), peak - Vector3.UP * 0.12, 0.16, bronze)
		for panel: Array in [[edge, peak], [peak, inside]]:
			var a: Vector3 = panel[0]
			var b: Vector3 = panel[1]
			var direction := b - a
			pieces.box((a + b) * 0.5, Vector3(7.92, 0.14, direction.length()), ivory, false, direction)
			for offset: float in [-3.88, 3.88]:
				pieces.beam(a + Vector3.RIGHT * offset, b + Vector3.RIGHT * offset, 0.16, bronze)
		pieces.box(edge - Vector3.UP * 0.09, Vector3(8.0, 0.32, 0.17), clay if bay % 2 == 0 else TURQUOISE)
		pieces.box(peak - Vector3.UP * 0.18, Vector3(7.8, 0.13, 0.19), TURQUOISE)
		for lamp: float in [-2.4, 2.4]:
			var light_position := peak + Vector3(lamp, -0.47, 0)
			pieces.beam(light_position + Vector3.UP * 0.10, light_position + Vector3.UP * 0.40, 0.07, bronze)
			frame.steel.box(light_position, Vector3(1.34, 0.14, 0.22), Viaduct.FLANGE)
			frame.lens(light_position - Vector3.UP * 0.08, Vector3(1.22, 0.08, 0.16))
			if (bay == 1 and lamp == -2.4) or (bay == 5 and lamp == 2.4):
				frame.light(light_position - Vector3.UP * 0.17, Vector3(0, -1.0, -side * 0.20), 9.0)
	for endpoint: float in [-27.5, 27.5]:
		var sill := Vector3(x + endpoint, PLATFORM_Y + 1.91, platform_z + side * 1.42)
		_glazed_box(pieces.group, sill, Vector3(0.075, 1.74, 2.17), roof_glass)
		for y: float in [-0.88, 0.88]:
			pieces.box(sill + Vector3.UP * y, Vector3(0.13, 0.075, 2.24), bronze)
		for z: float in [-1.10, 0, 1.10]:
			pieces.box(sill + Vector3.BACK * z, Vector3(0.13, 1.82, 0.075), TURQUOISE)
	var outer_z := platform_z + side * 2.62
	var facing := 0.0 if side > 0 else PI
	for dx: float in [-18.0, 16.0]:
		var at := Vector3(x + dx, PLATFORM_Y + 1.57, outer_z)
		pieces.box(at, Vector3(6.6, 0.38, 0.09), INK)
		var legend := "OCEAN LINE  /  PLATFORM " + ("1" if side < 0 else "2")
		pieces.sign(legend, at + Vector3.BACK * side * 0.052, 34, facing, 0.0075)
		pieces.sign(legend, at - Vector3.BACK * side * 0.052, 34, facing + PI, 0.0075)


func _build_access(pieces: Landmarks.Pieces, frame: Viaduct.Frame, index: int, side: float) -> void:
	var start := entrance(index, side) + Vector3(2.0, -0.06, 0.0)
	var top := Vector3(STOPS[index].x + 6.5, PLATFORM_Y, start.z)
	var delta := top - start
	pieces.box((top + start) * 0.5 - Vector3.UP * 0.203, Vector3(3.6, 0.42, delta.length()), CONCRETE, true, delta)
	var count := ceili(delta.y / 0.172)
	var tread := delta.x / count
	var rise := delta.y / count
	for i in count:
		var p := start.lerp(top, (i + 0.5) / count)
		pieces.box(p - Vector3.UP * 0.04, Vector3(tread + 0.005, rise + 0.08, 3.64), Color("#c5c6b8"))
		if i == 0 or i == count - 1:
			pieces.box(p + Vector3(-tread * 0.38, rise * 0.5, 0), Vector3(0.075, 0.025, 3.59), STRIPE)
	Viaduct.stair(frame, start, top, side)
	for dz: float in [-1.76, 1.76]:
		var rail := Vector3(0, 1.0, dz)
		pieces.box((start + top) * 0.5 + rail, Vector3(0.13, 0.13, delta.length()), INK, true, delta)
		if index == 1:
			pieces.beam(start + rail - Vector3.UP * 0.33, top + rail - Vector3.UP * 0.33,
				0.070, Color("#ac8d65"))
		for n in range(9):
			var at := start.lerp(top, n / 8.0) + Vector3(0, 0.52, dz)
			pieces.box(at, Vector3(0.12, 1.0, 0.12), TURQUOISE)
	var out := Vector3.BACK * side
	var outer := top + out * 1.82
	var inner := Vector3(top.x, PLATFORM_Y, CENTER_Z) + out * 9.68
	var turn := top - out * 1.79
	pieces.box((inner + turn) * 0.5 - Vector3.UP * 0.20, Vector3(4.0, 0.40, turn.distance_to(inner)), CONCRETE, true)
	pieces.box((turn + outer) * 0.5 + Vector3(1.0, -0.20, 0), Vector3(2.0, 0.40, outer.distance_to(turn)), CONCRETE, true)
	Viaduct.open_guard(frame, pieces, inner + Vector3.RIGHT * 1.92, outer + Vector3.RIGHT * 1.92, Vector3.RIGHT)
	Viaduct.open_guard(frame, pieces, outer, outer + Vector3.RIGHT * 1.92, out)
	Viaduct.open_guard(frame, pieces, inner - Vector3.RIGHT * 1.92, top - out * 1.83 - Vector3.RIGHT * 1.92, Vector3.LEFT)
	var sign := start + Vector3(-3.8, 2.95, side * 2.38)
	pieces.box(sign, Vector3(6.2, 0.75, 0.20), TURQUOISE)
	pieces.sign("LUMA MONO", sign + Vector3(0, 0, side * 0.112), 40, 0.0 if side > 0 else PI, 0.014)
	for dx in [-2.7, 2.7]:
		pieces.box(sign + Vector3(dx, -1.50, 0), Vector3(0.21, 3.0, 0.21), INK, true)
	if index == 1:
		var portal := start + Vector3(1.25, 0.30, 0)
		var clay := Color("#a9563e")
		for z: float in [-2.16, 2.16]:
			pieces.box(portal + Vector3(0, 1.69, z), Vector3(0.20, 3.42, 0.22), TURQUOISE)
			pieces.box(portal + Vector3(0, 0.15, z), Vector3(0.36, 0.52, 0.38), clay)
		pieces.box(portal + Vector3(0, 3.38, 0), Vector3(0.19, 0.16, 4.68), clay)
		for rib in range(6):
			var along := (rib - 2.5) * 0.76
			pieces.box(portal + Vector3(0.3, 3.51, along), Vector3(1.85, 0.13, 0.11), WHITE)
		pieces.sign("OCEAN LINE  /  STAIRS", portal + Vector3(-0.15, 3.20, 0), 42, -PI * 0.5, 0.0105)


func _spawn_train(side: float, initial_stop: int, direction: int) -> void:
	var train := Shuttle.new()
	train.side = side
	train.at_stop = initial_stop
	train.toward = initial_stop
	train.direction = direction
	train.node = Node3D.new()
	train.node.name = "ShuttleNorth" if side < 0 else "ShuttleSouth"
	add_child(train.node)
	train.node.position = Vector3(STOPS[initial_stop].x, TRACK_TOP, CENTER_Z + side * TRACK_SPACING)
	train.node.rotation.y = -PI * 0.5
	var pieces := Landmarks.Pieces.new(train.node, "Carriages")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.19, 0.42, 0.51, 0.34)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.23
	for index in range(-1, 2):
		_build_car(train, pieces, index, glass)
	pieces.finish()
	_trains.append(train)


func _build_car(train: Shuttle, pieces: Landmarks.Pieces, index: int, glass: Material) -> void:
	var z := float(index) * 10.05
	pieces.box(Vector3(0, 0.48, z), Vector3(2.70, 0.73, 9.60), TURQUOISE)
	pieces.box(Vector3(0, 0.88, z), Vector3(2.76, 0.17, 9.67), INK)
	pieces.box(Vector3(0, 3.30, z), Vector3(2.78, 0.28, 9.50), WHITE)
	pieces.box(Vector3(0, 3.52, z), Vector3(2.35, 0.18, 9.16), WHITE)
	for side: int in [-1, 1]:
		var x := side * 1.37
		for wing: int in [-1, 1]:
			pieces.box(Vector3(x, 1.30, z + wing * 2.86), Vector3(0.12, 0.82, 3.84), WHITE)
			pieces.box(Vector3(x, 1.65, z + wing * 2.86), Vector3(0.158, 0.17, 3.86), STRIPE)
		pieces.box(Vector3(x, 2.99, z), Vector3(0.115, 0.45, 9.57), TURQUOISE)
		for slot in [-4.6, -2.72, -0.98, 0.98, 2.72, 4.6]:
			pieces.box(Vector3(x, 2.32, z + slot), Vector3(0.16, 1.40, 0.14), WHITE)
		for start in [-4.52, -2.64, -0.90, 1.06, 2.8]:
			if start == -0.90:
				continue
			_glazed_box(train.node, Vector3(x, 2.28, z + start + 0.82), Vector3(0.052, 1.14, 1.64), glass)
		for seat in [-3.6, -2.12, 2.12, 3.6]:
			pieces.box(Vector3(side * 0.92, 1.22, z + seat), Vector3(0.65, 0.35, 0.70), Color("#d1a26d"))
			pieces.box(Vector3(side * 1.18, 1.65, z + seat), Vector3(0.21, 0.80, 0.70), TURQUOISE)
		for half in [-1, 1]:
			var door := Node3D.new()
			door.position = Vector3(x, 0, z + half * 0.46)
			door.set_meta("closed_z", door.position.z)
			door.set_meta("slide", half * 0.85)
			train.node.add_child(door)
			var frame := Landmarks.Pieces.new(door, "DoorPanel")
			frame.box(Vector3(0, 1.24, 0), Vector3(0.15, 0.63, 0.88), TURQUOISE)
			for edge in [-0.40, 0.40]:
				frame.box(Vector3(0, 2.25, edge), Vector3(0.16, 1.48, 0.085), WHITE)
			frame.box(Vector3(0, 3.03, 0), Vector3(0.16, 0.13, 0.88), TURQUOISE)
			frame.finish()
			_glazed_box(door, Vector3(0, 2.25, 0), Vector3(0.06, 1.38, 0.80), glass)
			if side == train.side:
				train.doors.append(door)
	for end: int in [-1, 1]:
		var cap := z + end * 4.73
		pieces.box(Vector3(0, 1.35, cap), Vector3(2.64, 0.97, 0.29), TURQUOISE)
		pieces.box(Vector3(0, 2.97, cap), Vector3(2.60, 0.54, 0.29), WHITE)
		_glazed_box(train.node, Vector3(0, 2.32, cap), Vector3(2.55, 1.22, 0.13), glass)
		for side in [-1, 1]:
			pieces.box(Vector3(side * 0.94, 1.4, cap + end * 0.179), Vector3(0.45, 0.16, 0.077), Color("#ffd98c"))
		if index != end:
			pieces.box(Vector3(0, 1.69, cap + end * 0.28), Vector3(1.42, 2.03, 0.36), INK)


func _glazed_box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var pane := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	pane.mesh = mesh
	pane.position = at
	pane.material_override = material
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pane)
