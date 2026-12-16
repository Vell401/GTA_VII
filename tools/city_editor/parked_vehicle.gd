@tool
extends Node3D

## The GLB supplies the wheel mounts. Restore the library paint, glass and trim on export.
const VehicleCatalog := preload("res://scripts/vehicles/vehicle_catalog.gd")
@export_storage var model_id := ""


func _ready() -> void:
	if model_id.is_empty():
		return
	var model := VehicleCatalog.model(model_id)
	if model.is_empty():
		return
	var proxy: MeshInstance3D
	if model.has("parts"):
		# The GLB hides its single-mesh distance version inside a wheel mount.
		# Switch all exterior parts together, even though their centres differ.
		proxy = find_child("Distant", true, false) as MeshInstance3D
		proxy.get_parent_node_3d().transform = Transform3D.IDENTITY
		proxy.visibility_range_begin = 8.0 * model.length
		proxy.visibility_range_begin_margin = .5 * model.length
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if proxy and part != proxy:
			part.visibility_parent = part.get_path_to(proxy)
		var title := String(part.name)
		if title == "Body":
			part.mesh = model.body
		elif title == "Distant":
			part.mesh = model.distant
		elif title.ends_with("Wheel"):
			part.mesh = model.wheel
		elif model.has("parts") and model.parts.has(part.name):
			part.mesh = model.parts[part.name]
