@tool
extends EditorScenePostImport

const MeshLods := preload("res://tools/mesh_lods.gd")
const CABIN_LAYER := 1 << 9

## Keep the body, wheels and traffic proxy intact at their coarsest mesh LODs.
func _post_import(scene: Node) -> Object:
	var coach := scene.get_child(0) as Node3D
	var data: Dictionary = coach.get_meta(&"extras")
	# Keep the separate body and wheel within the depth of a typical arch
	# return. At larger errors the skin can cross a duct or bury the rim.
	var chassis_limit := .5 * float(data.tire)
	var checked := {}
	for item: MeshInstance3D in coach.find_children("*", "MeshInstance3D", true, false):
		var limit := chassis_limit
		if not data.has("boxes") and item.name != &"Distant":
			limit = minf(limit, .035)
		MeshLods.limit_error(item.mesh, limit, checked)
	if not data.has("boxes"):
		return scene
	# A parked motorhome has a walkable floor instead of one solid body box.
	# glTF extras store each local shape in the frame of the mesh it follows.
	_add_shapes(scene, scene, "ParkedBody", data.boxes)
	var interior := coach.get_node("Parts/Interior") as MeshInstance3D
	for part: MeshInstance3D in coach.get_node("Parts").get_children():
		part.layers |= CABIN_LAYER
		if part.name in [&"Interior", &"CashBoxLid"]:
			part.visibility_range_end = 5.0 * float(data.length)
			part.visibility_range_end_margin = .5 * float(data.length)
		var boxes: Array = part.get_meta(&"extras").boxes
		if not boxes.is_empty():
			_add_shapes(scene, part, "Collision", boxes)
	for fixture: Array in data.lights:
		var at := _vector(fixture[0])
		var light := _fixture(absf(at.x) > .5 * float(data.width), fixture[1])
		light.name = "CabinLight%d" % interior.get_child_count()
		light.position = at
		light.light_color = Color("#ffda9d")
		light.light_energy = fixture[2]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 20.0
		light.distance_fade_length = 8.0
		interior.add_child(light)
		light.owner = scene
	return scene


static func _fixture(exterior: bool, reach: float) -> Light3D:
	if exterior:
		var step_light := SpotLight3D.new()
		step_light.rotation.x = -PI * .5
		step_light.spot_range = reach
		step_light.spot_angle = 72.0
		step_light.spot_angle_attenuation = .45
		return step_light
	# Illuminate the ceiling lining and fittings without leaking through the roof.
	var ceiling := OmniLight3D.new()
	ceiling.light_cull_mask = CABIN_LAYER
	ceiling.omni_range = reach
	return ceiling


func _add_shapes(scene: Node, parent: Node, title: String, boxes: Array) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_mask = 0
	parent.add_child(body)
	body.owner = scene
	for box: Array in boxes:
		var shape := BoxShape3D.new()
		shape.size = _vector(box[1])
		var collision := CollisionShape3D.new()
		collision.name = "Box%d" % body.get_child_count()
		collision.shape = shape
		collision.position = _vector(box[0])
		collision.rotation_degrees = Vector3(0, box[2], box[3] if box.size() > 3 else 0.0)
		body.add_child(collision)
		collision.owner = scene


static func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])
