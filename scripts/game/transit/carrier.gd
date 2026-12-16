extends CharacterBody3D

const TransitAudio := preload("res://scripts/game/transit/transit_audio.gd")

## One physics body per vehicle. Keep the GLB's authored boxes (including the
## landing gear, swim platforms and deck steps) when the vehicle starts moving.
var driven := false
var model: Node3D
var sound: TransitAudio
var _clear_panes: Array[Dictionary] = []


func _init() -> void:
	collision_layer = 2
	collision_mask = 3
	motion_mode = MOTION_MODE_FLOATING


func _load_model(path: String, collider_name: String) -> void:
	model = (load(path) as PackedScene).instantiate()
	add_child(model)
	var body := model.get_node(collider_name) as StaticBody3D
	for shape: CollisionShape3D in body.get_children():
		var pose := model.transform * body.transform * shape.transform
		shape.owner = null
		shape.reparent(self, false)
		shape.transform = pose
	body.free()


func set_driver(active: bool) -> void:
	driven = active
	sound.active(active)
	if not active:
		set_first_person(false)
		_stop()


func _stop() -> void:
	velocity = Vector3.ZERO


func reset_at(pose: Transform3D) -> void:
	global_transform = pose
	_stop()
	reset_physics_interpolation()


func speed_kmh() -> float:
	return velocity.length() * 3.6


func _box(center: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var box := CollisionShape3D.new()
	box.shape = shape
	box.position = center
	add_child(box)
	return box


func set_first_person(enabled: bool) -> void:
	sound.cabin = enabled
	# Imported windscreens have two visible faces. Reduce their combined tint
	# only for this driver, without changing shared GLB or catalog materials.
	if not enabled:
		for pane in _clear_panes:
			if pane.surface == -1:
				pane.node.material_override = pane.original
			else:
				pane.node.set_surface_override_material(pane.surface, pane.original)
		_clear_panes.clear()
		return
	if not _clear_panes.is_empty():
		return
	# Some vessel scenes have the mesh on the root itself.
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for instance: MeshInstance3D in meshes:
		for i in instance.mesh.get_surface_count():
			var material := instance.get_active_material(i) as StandardMaterial3D
			if not material or material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			if material.albedo_color.a >= 1.0:
				continue
			var glass := material.duplicate() as StandardMaterial3D
			glass.albedo_color.a *= 0.31
			if instance.material_override:
				_clear_panes.append({"node": instance, "surface": -1, "original": material})
				instance.material_override = glass
				break
			_clear_panes.append({"node": instance, "surface": i,
					"original": instance.get_surface_override_material(i)})
			instance.set_surface_override_material(i, glass)
