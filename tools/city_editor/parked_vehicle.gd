@tool
extends Node3D

## The GLB supplies the wheel mounts. Restore the library paint, glass and trim on export.
const VehicleCatalog := preload("res://scripts/vehicles/vehicle_catalog.gd")
@export_storage var model_id := ""


func _ready() -> void:
	_prepare(self, model_id)


## Only substitute the plain box added by the catalog. Walkable cabins
## and authored colliders need the full imported scene during placement.
static func staging_box(car: Node3D, id: String) -> Dictionary:
	var body := car.get_node_or_null(^"ParkedBody") as StaticBody3D
	if not body or body.owner or body.transform != Transform3D.IDENTITY or body.get_child_count() != 1 \
			or body.collision_layer != 1 or body.collision_mask != 0 \
			or car.find_children("*", "CollisionObject3D", true, false).size() != 1:
		return {}
	var shape := body.get_node_or_null(^"Shape") as CollisionShape3D
	if not shape or shape.disabled or shape.basis != Basis.IDENTITY or not shape.shape is BoxShape3D:
		return {}
	# Plantings measure the real GLB, including the expanded distance mesh.
	_prepare(car, id)
	return {"size": shape.shape.size, "center": shape.position}


static func _prepare(car: Node3D, id: String) -> void:
	if id.is_empty():
		return
	var model := VehicleCatalog.model(id)
	if model.is_empty():
		return
	var proxy := car.find_child("Distant", true, false) as MeshInstance3D
	if proxy:
		# The GLB stores the complete car at tiny scale inside a wheel mount.
		proxy.get_parent_node_3d().transform = Transform3D.IDENTITY
		_configure(proxy, model)
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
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


## The playable hull stays live regardless of which meshes are resident.
static func attach_distance(car: Node3D, id: String) -> void:
	if car.has_node(^"Distant"):
		return
	var model := VehicleCatalog.model(id)
	bind_near(car, add_distance(car, model), model)


static func add_distance(car: Node3D, model: Dictionary) -> MeshInstance3D:
	var proxy := MeshInstance3D.new()
	proxy.name = "Distant"
	proxy.mesh = model.distant
	car.add_child(proxy)
	return proxy


static func bind_near(parts: Node3D, proxy: MeshInstance3D, model: Dictionary) -> void:
	_configure(proxy, model)
	for part: MeshInstance3D in parts.find_children("*", "MeshInstance3D", true, false):
		if part != proxy:
			part.visibility_parent = part.get_path_to(proxy)


static func _configure(proxy: MeshInstance3D, model: Dictionary) -> void:
	# All parts switch on the same bound, including the wheels at the ends
	# of a coach. Allow a few metres of camera motion before switching back.
	var length: float = model.length
	proxy.visibility_range_begin = 8.0 * length if model.has("parts") else maxf(105.0, 15.0 * length)
	proxy.visibility_range_begin_margin = .75 * length
