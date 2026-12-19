extends Node3D

const Pieces := preload("res://scripts/world/model_pieces.gd")
const RADIUS := 19.8
const HEIGHT := 24.9
const FACING := 1.06
const STEEL := Color("#315667")
const IVORY := Color("#e7e0cc")
const GOLD := Color("#dca35d")
const GLASS := Color("#467781")
const CABINS := [Color("#d5695f"), Color("#338c82"), Color("#e4b45c"), Color("#658fb1")]

var _rim: Node3D
var _cabins: Array[Node3D] = []
var _angle := 0.14


func _ready() -> void:
	name = "PalomaObservationWheel"
	var drive := preload("res://scripts/audio/sounds.gd").source(self, "wheel", 36.0, 7.0)
	drive.position.y = 3.0
	drive.volume_db = -16
	drive.play()
	var deck := 0.0
	var pier := Pieces.new(self, "WheelDeckAndGate")
	var timber := StandardMaterial3D.new()
	timber.albedo_color = Color("#be9971")
	timber.albedo_texture = preload("res://assets/surfaces/finishes/timber.png")
	# The top face occupies a third by a half of the unit box UV atlas.
	timber.uv1_scale = Vector3(56, 12, 1)
	timber.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	timber.roughness = 0.76
	pier.box(Vector3(0.0, deck - 0.34, 0.0), Vector3(56.0, 0.68, 34.0),
			timber.albedo_color, true, Vector3.ZERO, timber)
	for z: float in [-14, 13]:
		for x: float in [-21, 0, 23]:
			pier.drum(Vector3(x, (deck - 12.0) * 0.5, z), 1.62, deck + 12.0, STEEL)
	for x_value in range(-27, 28, 3):
		pier.box(Vector3(x_value, deck + 0.017, 0.0), Vector3(0.055, 0.026, 33.8), Color("#7d6a53"))
	for z: float in [-16.5, 16.5]:
		pier.box(Vector3(0.0, deck + 1.03, z), Vector3(55.2, 0.14, 0.18), STEEL, true)
		for x_value in range(-26, 28, 4):
			pier.box(Vector3(x_value, deck + 0.54, z), Vector3(0.14, 1.10, 0.15), IVORY)
	pier.box(Vector3(27.5, deck + 1.03, 0.0), Vector3(0.18, 0.16, 33.3), STEEL, true)
	for z_value in range(-16, 17, 4):
		pier.box(Vector3(27.5, deck + 0.55, z_value), Vector3(0.14, 1.10, 0.15), IVORY)
	var center := Vector3(1.0, deck + HEIGHT, -1.0)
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
	var gate := Vector3(-15, deck, 8.5)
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
	var wheel := Pieces.new(_rim, "RingBracing")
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
	_finish_moving_parts(wheel)
	# Cabins of one colour share their meshes while moving independently.
	var templates: Dictionary[Color, Node3D] = {}
	for i in range(13):
		var color: Color = CABINS[i % CABINS.size()]
		var cabin: Node3D
		if templates.has(color):
			cabin = templates[color].duplicate(0) as Node3D
		else:
			cabin = Node3D.new()
			_build_cabin(cabin, color)
			templates[color] = cabin
		axle.add_child(cabin)
		_cabins.append(cabin)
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
	var pieces := Pieces.new(parent, "Cabin")
	pieces.box(Vector3(0, -1.51, 0), Vector3(2.38, 0.26, 1.63), color)
	pieces.box(Vector3(0, -0.12, 0), Vector3(2.48, 0.20, 1.71), color)
	pieces.box(Vector3(0, 0.02, 0), Vector3(2.12, 0.13, 1.42), IVORY)
	for x: float in [-1.02, 1.02]:
		for z: float in [-0.71, 0.71]:
			pieces.box(Vector3(x, -0.81, z), Vector3(0.13, 1.35, 0.13), STEEL)
	for z: float in [-0.72, 0.72]:
		pieces.box(Vector3(0, -0.58, z), Vector3(2.08, 0.73, 0.052), GLASS)
		pieces.box(Vector3(0, -1.10, z), Vector3(2.17, 0.36, 0.065), color)
	_finish_moving_parts(pieces)


static func _finish_moving_parts(pieces: Pieces) -> void:
	pieces.finish()
	# World-projected plaster would slide over the rotating rim and cabins.
	for part in pieces.group.get_children():
		if part is MultiMeshInstance3D:
			var paint := part.multimesh.mesh.material as StandardMaterial3D
			paint.normal_enabled = false
			paint.uv1_triplanar = false
			var glass := paint.albedo_color == GLASS
			paint.roughness = 0.14 if glass else 0.36
			paint.metallic = 0.38 if glass else 0.14
