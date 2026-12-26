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
	var proxy := find_child("Distant", true, false) as MeshInstance3D
	if proxy:
		# The GLB stores the complete car at tiny scale inside a wheel mount.
		proxy.get_parent_node_3d().transform = Transform3D.IDENTITY
		_configure(proxy, model)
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


## The playable rig has separate wheel and suspension nodes, without the
## GLB's distance mesh. Keep those nodes and the colliders live at all ranges.
static func attach_distance(car: Node3D, id: String) -> void:
	var model := VehicleCatalog.model(id)
	var proxy := MeshInstance3D.new()
	proxy.name = "Distant"
	proxy.mesh = model.distant
	_configure(proxy, model)
	car.add_child(proxy)
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if part != proxy:
			part.visibility_parent = part.get_path_to(proxy)


static func _configure(proxy: MeshInstance3D, model: Dictionary) -> void:
	# All parts switch on the same bound, including the wheels at the ends
	# of a coach. Allow a few metres of camera motion before switching back.
	var length: float = model.length
	proxy.visibility_range_begin = 8.0 * length if model.has("parts") else maxf(105.0, 15.0 * length)
	proxy.visibility_range_begin_margin = .75 * length
