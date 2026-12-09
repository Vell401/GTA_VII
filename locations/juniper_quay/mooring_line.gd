extends Node3D

const SEGMENTS := 7


func _ready() -> void:
	var fibre := StandardMaterial3D.new()
	fibre.albedo_color = Color("#d4c5a5")
	fibre.roughness = 0.96
	for i in SEGMENTS:
		var a := _point(float(i) / SEGMENTS)
		var b := _point(float(i + 1) / SEGMENTS)
		var tube := CylinderMesh.new()
		tube.radial_segments = 6
		tube.rings = 0
		tube.top_radius = .013
		tube.bottom_radius = .013
		tube.height = a.distance_to(b) + .002
		tube.material = fibre
		var strand := MeshInstance3D.new()
		strand.mesh = tube
		strand.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
		strand.position = (a + b) * .5
		add_child(strand)


static func _point(t: float) -> Vector3:
	return Vector3(t, -.12 * t - .055 * sin(PI * t), 0)
