extends RefCounted

const Surfaces := preload("res://scripts/world/surface_materials.gd")
const DEEP_BLUE := Color("#30494f")

var group: Node3D
var kit: Dictionary = {}
var colliders := StaticBody3D.new()

func _init(parent: Node3D, title: String) -> void:
	group = Node3D.new()
	group.name = title
	parent.add_child(group)
	group.add_child(colliders)

func box(center: Vector3, size: Vector3, color: Color, solid := false, direction := Vector3.ZERO) -> void:
	var axes := Basis.IDENTITY
	if not direction.is_zero_approx():
		var heading := direction.normalized()
		var up := Vector3.FORWARD if absf(heading.dot(Vector3.UP)) > 0.97 else Vector3.UP
		axes = Basis.looking_at(heading, up)
	var pose := Transform3D(axes.scaled_local(size), center)
	var key := [color, 0]
	if not kit.has(key):
		kit[key] = []
	kit[key].append(pose)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = Transform3D(axes, center)
		colliders.add_child(collision)

func beam(a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var along := b - a
	box((a + b) * 0.5, Vector3(thickness, thickness, along.length()), color, false, along)

func drum(center: Vector3, width: float, height: float, color: Color, cap := false) -> void:
	var key := [color, 2 if cap else 1]
	if not kit.has(key):
		kit[key] = []
	kit[key].append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(width, height, width)), center))

func sign(word: String, center: Vector3, points: int, rotation_y: float, pixel: float) -> void:
	var label := Label3D.new()
	label.text = word
	label.font_size = points
	label.pixel_size = pixel
	label.modulate = Color("#fff1d2")
	label.outline_size = 3
	label.outline_modulate = DEEP_BLUE
	label.position = center
	label.rotation.y = rotation_y
	group.add_child(label)

func finish() -> void:
	for key: Array in kit:
		var mesh: PrimitiveMesh
		if key[1] == 0:
			var unit_box := BoxMesh.new()
			unit_box.size = Vector3.ONE
			mesh = unit_box
		else:
			var unit_drum := CylinderMesh.new()
			unit_drum.top_radius = 0.16 if key[1] == 2 else 0.5
			unit_drum.bottom_radius = 0.5
			unit_drum.height = 1.0
			unit_drum.radial_segments = 16
			unit_drum.rings = 0
			mesh = unit_drum
		var material := StandardMaterial3D.new()
		material.albedo_color = key[0]
		material.roughness = 0.83
		Surfaces.painted_prop(material)
		mesh.material = material
		var poses: Array = kit[key]
		var batch := MultiMesh.new()
		batch.mesh = mesh
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		group.add_child(instance)
