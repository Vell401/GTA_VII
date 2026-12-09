extends Node3D

const Pieces := preload("res://scripts/world/model_pieces.gd")
const INK := Color("#213d49")
const TURQUOISE := Color("#287e76")
const WHITE := Color("#eee8d8")
const STRIPE := Color("#ecad53")

var _doors: Array[Node3D] = []


func _ready() -> void:
	var pieces := Pieces.new(self, "Carriages")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.19, 0.42, 0.51, 0.34)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.23
	for index in range(-1, 2):
		_build_car(pieces, index, glass)
	pieces.finish()


func set_doors(open_fraction: float, platform_side := 1) -> void:
	for door in _doors:
		var travel := clampf(open_fraction, 0.0, 1.0) if signf(door.position.x) == signf(platform_side) else 0.0
		door.position.z = float(door.get_meta("closed_z")) + float(door.get_meta("slide")) * travel


func _build_car(pieces: Pieces, index: int, glass: Material) -> void:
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
			_glazed_box(self, Vector3(x, 2.28, z + start + 0.82), Vector3(0.052, 1.14, 1.64), glass)
		for seat in [-3.6, -2.12, 2.12, 3.6]:
			pieces.box(Vector3(side * 0.92, 1.22, z + seat), Vector3(0.65, 0.35, 0.70), Color("#d1a26d"))
			pieces.box(Vector3(side * 1.18, 1.65, z + seat), Vector3(0.21, 0.80, 0.70), TURQUOISE)
		for half in [-1, 1]:
			var door := Node3D.new()
			door.position = Vector3(x, 0, z + half * 0.46)
			door.set_meta("closed_z", door.position.z)
			door.set_meta("slide", half * 0.85)
			self.add_child(door)
			var frame := Pieces.new(door, "DoorPanel")
			frame.box(Vector3(0, 1.24, 0), Vector3(0.15, 0.63, 0.88), TURQUOISE)
			for edge in [-0.40, 0.40]:
				frame.box(Vector3(0, 2.25, edge), Vector3(0.16, 1.48, 0.085), WHITE)
			frame.box(Vector3(0, 3.03, 0), Vector3(0.16, 0.13, 0.88), TURQUOISE)
			frame.finish()
			_glazed_box(door, Vector3(0, 2.25, 0), Vector3(0.06, 1.38, 0.80), glass)
			_doors.append(door)
	for end: int in [-1, 1]:
		var cap := z + end * 4.73
		pieces.box(Vector3(0, 1.35, cap), Vector3(2.64, 0.97, 0.29), TURQUOISE)
		pieces.box(Vector3(0, 2.97, cap), Vector3(2.60, 0.54, 0.29), WHITE)
		_glazed_box(self, Vector3(0, 2.32, cap), Vector3(2.55, 1.22, 0.13), glass)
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
