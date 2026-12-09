extends RefCounted

const PAVING := preload("res://assets/surfaces/paving_albedo.jpg")
const PAVING_NORMAL := preload("res://assets/surfaces/paving_normal.jpg")
const PLASTER := preload("res://assets/surfaces/plaster_albedo.jpg")
const PLASTER_NORMAL := preload("res://assets/surfaces/plaster_normal.jpg")
const DOCK_WOOD := preload("res://assets/surfaces/dock_wood_albedo.jpg")
const QUAY_CONCRETE := preload("res://assets/surfaces/quay_concrete_albedo.jpg")
const QUAY_CONCRETE_NORMAL := preload("res://assets/surfaces/quay_concrete_normal.jpg")
const SKY := preload("res://assets/sky/coastal_sky.hdr")
const SKY_OFFSET := 0.21
const SUN := Vector3(-0.695, 0.365, -0.619)


static func painted_prop(material: StandardMaterial3D) -> void:
	triplanar_normal(material, PLASTER_NORMAL, 0.64, 0.36)


static func triplanar_normal(material: StandardMaterial3D, image: Texture2D, scale_value: float, depth: float) -> void:
	material.uv1_scale = Vector3.ONE * scale_value
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.normal_enabled = true
	material.normal_texture = image
	material.normal_scale = depth
