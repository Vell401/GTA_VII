extends Node3D

const Landmarks := preload("res://scripts/world/landmarks.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const DECK := Vector2(-11.0, -1447.0)
const HUB := Vector2(-10.0, -1448.0)
const VISITOR_POINT := Vector2(-31.0, -1433.0)
const RADIUS := 19.8
const HEIGHT := 24.9
const FACING := 1.06
const STEEL := Color("#315667")
const IVORY := Color("#e7e0cc")
const GOLD := Color("#dca35d")
const CABINS := [Color("#d5695f"), Color("#338c82"), Color("#e4b45c"), Color("#658fb1")]

var _rim: Node3D
var _cabins: Array[Node3D] = []
var _angle := 0.14


static func deck_height() -> float:
	return Terrain.height_at(-60.0, -1053.0) + 0.22


func _ready() -> void:
	name = "PalomaObservationWheel"
	var deck := deck_height()
	var pier := Landmarks.Pieces.new(self, "WheelDeckAndGate")
	pier.box(Vector3(DECK.x, deck - 0.34, DECK.y), Vector3(56.0, 0.68, 34.0), Color("#a38967"), true)
	for z: float in [-1461, -1434]:
		for x: float in [-32, -11, 12]:
			pier.drum(Vector3(x, (deck - 12.0) * 0.5, z), 1.62, deck + 12.0, STEEL)
	for x_value in range(-38, 17, 3):
		pier.box(Vector3(x_value, deck + 0.017, DECK.y), Vector3(0.055, 0.026, 33.8), Color("#7d6a53"))
	for z: float in [-1463.5, -1430.5]:
		pier.box(Vector3(DECK.x, deck + 1.03, z), Vector3(55.2, 0.14, 0.18), STEEL, true)
		for x_value in range(-37, 17, 4):
			pier.box(Vector3(x_value, deck + 0.54, z), Vector3(0.14, 1.10, 0.15), IVORY)
	pier.box(Vector3(16.5, deck + 1.03, DECK.y), Vector3(0.18, 0.16, 33.3), STEEL, true)
	for z_value in range(-1463, -1430, 4):
		pier.box(Vector3(16.5, deck + 0.55, z_value), Vector3(0.14, 1.10, 0.15), IVORY)
	var center := Vector3(HUB.x, deck + HEIGHT, HUB.y)
	var axes := Basis(Vector3.UP, FACING)
	for side: int in [-1, 1]:
		var anchor := center + axes * Vector3(0, 0, side * 2.98)
		for x: float in [-7.8, 7.8]:
			var base := center + axes * Vector3(x, -HEIGHT + 0.4, side * 7.3)
			pier.beam(base, anchor, 1.25, STEEL)
			pier.box(base, Vector3(2.90, 0.84, 3.0), IVORY, true)
		var crossbar := center + axes * Vector3(0, -HEIGHT + 5.2, side * 9.6)
		pier.beam(crossbar - axes.x * 6.65, crossbar + axes.x * 6.65, 0.37, STEEL)
	pier.beam(center - axes.z * 3.2, center + axes.z * 3.2, 1.73, STEEL)
	var gate := Vector3(-26.0, deck, -1438.5)
	for side: int in [-1, 1]:
		pier.box(gate + Vector3(side * 4.1, 1.92, 0), Vector3(0.28, 3.84, 0.30), IVORY, true)
	pier.box(gate + Vector3(0, 3.86, 0), Vector3(9.03, 1.14, 0.33), STEEL)
	pier.sign("PALOMA  /  THE BAY WHEEL", gate + Vector3(0, 3.87, 0.176), 46, 0, 0.014)
	pier.sign("PALOMA  /  THE BAY WHEEL", gate + Vector3(0, 3.87, -0.176), 46, PI, 0.014)
	pier.finish()

	var axle := Node3D.new()
	axle.position = center
	axle.rotation.y = FACING
	add_child(axle)
	_rim = Node3D.new()
	axle.add_child(_rim)
	var wheel := Landmarks.Pieces.new(_rim, "RingBracing")
	for i in range(52):
		var a := (i + 0.5) * TAU / 52.0
		var b := (i + 1.5) * TAU / 52.0
		for z: float in [-1.12, 1.12]:
			var start := _edge(a, z)
			wheel.beam(start, _edge(b, z), 0.32, IVORY)
			if i % 4 == 0:
				wheel.beam(start, Vector3(0, 0, z), 0.26, STEEL)
				wheel.box(start, Vector3(0.34, 0.34, 0.42), GOLD)
		if i % 4 == 0:
			wheel.beam(_edge(a, -1.12), _edge(a, 1.12), 0.20, STEEL)
	wheel.finish()
	for i in range(13):
		var cabin := Node3D.new()
		axle.add_child(cabin)
		_cabins.append(cabin)
		_build_cabin(cabin, CABINS[i % CABINS.size()])
	_position_wheel()


func _process(delta: float) -> void:
	_angle = fposmod(_angle + delta * TAU / 65.0, TAU)
	_position_wheel()


func _position_wheel() -> void:
	_rim.rotation.z = _angle
	for i in _cabins.size():
		var a := (i * 4.0 + 0.5) * TAU / 52.0 + _angle
		_cabins[i].position = _edge(a, 0)


static func _edge(angle: float, z: float) -> Vector3:
	return Vector3(cos(angle) * RADIUS, sin(angle) * RADIUS, z)


static func _build_cabin(parent: Node3D, color: Color) -> void:
	var pieces := Landmarks.Pieces.new(parent, "Cabin")
	pieces.box(Vector3(0, -1.51, 0), Vector3(2.38, 0.26, 1.63), color)
	pieces.box(Vector3(0, -0.12, 0), Vector3(2.48, 0.20, 1.71), color)
	pieces.box(Vector3(0, 0.02, 0), Vector3(2.12, 0.13, 1.42), IVORY)
	for x: float in [-1.02, 1.02]:
		for z: float in [-0.71, 0.71]:
			pieces.box(Vector3(x, -0.81, z), Vector3(0.13, 1.35, 0.13), STEEL)
	for z: float in [-0.72, 0.72]:
		pieces.box(Vector3(0, -0.58, z), Vector3(2.08, 0.73, 0.052), Color("#58919b"))
		pieces.box(Vector3(0, -1.10, z), Vector3(2.17, 0.36, 0.065), color)
	pieces.finish()
