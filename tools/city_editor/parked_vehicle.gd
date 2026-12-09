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
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var title := String(part.name)
		if title == "Body":
			part.mesh = model.body
		elif title == "Distant":
			part.mesh = model.distant
		elif title.ends_with("Wheel"):
			part.mesh = model.wheel
