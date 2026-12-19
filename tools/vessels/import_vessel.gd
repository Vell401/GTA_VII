@tool
extends EditorScenePostImport

const Finishes := preload("res://tools/vehicles/transport_finishes.gd")

## Hull and deck boxes use the same metre-scale waterline origin as the visual mesh.
func _post_import(scene: Node) -> Object:
	var file := FileAccess.open(get_source_file(), FileAccess.READ)
	file.seek(12)
	var length := file.get_32()
	file.get_32()
	var document: Dictionary = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	var extras: Dictionary = document.scenes[int(document.scene)].extras
	Finishes.apply(scene)
	scene.set_meta(&"vessel_id", extras.id)
	scene.set_meta(&"waterline_y", float(extras.waterline_y))
	scene.set_meta(&"deck_probe", _vector(extras.deck_probe))
	scene.set_meta(&"detail_eye", _vector(extras.detail_view[0]))
	scene.set_meta(&"detail_target", _vector(extras.detail_view[1]))
	var body := StaticBody3D.new()
	body.name = "VesselCollision"
	scene.add_child(body)
	body.owner = scene
	for box: Array in extras.colliders:
		var shape := BoxShape3D.new()
		shape.size = _vector(box[1])
		var collision := CollisionShape3D.new()
		collision.name = "Box%d" % body.get_child_count()
		collision.shape = shape
		collision.position = _vector(box[0])
		collision.rotation.y = deg_to_rad(box[2])
		body.add_child(collision)
		collision.owner = scene
	return scene


static func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])
