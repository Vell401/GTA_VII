@tool
extends EditorScenePostImport

const MeshLods := preload("res://tools/mesh_lods.gd")
const Finishes := preload("res://tools/vehicles/transport_finishes.gd")

## Importer LOD errors are in model units (metres). Beyond this fraction of the
## aircraft span, Godot can collapse an entire wing or rotor into the fuselage.
const MAX_LOD_ERROR_RATIO := .01

## Physical shapes stay with the imported aircraft when a city plan is exported.
func _post_import(scene: Node) -> Object:
	var file := FileAccess.open(get_source_file(), FileAccess.READ)
	file.seek(12)
	var length := file.get_32()
	file.get_32()
	var document: Dictionary = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	var data: Dictionary = document.scenes[int(document.scene)].extras
	var size := _vector(data.bounds[1]) - _vector(data.bounds[0])
	var max_lod_error := maxf(size.x, size.z) * MAX_LOD_ERROR_RATIO
	var checked := {}
	for item: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		MeshLods.limit_error(item.mesh, max_lod_error, checked)
		# Keep the club seats visible through the oval windows on approach.
		if String(item.name).begins_with("CabinSeat"):
			item.visibility_range_end = 3.0 * size.z
			item.visibility_range_end_margin = .25 * size.z
	Finishes.apply(scene)
	scene.set_meta(&"aircraft_id", data.id)
	scene.set_meta(&"seats", int(data.seats))
	scene.set_meta(&"detail_eye", _vector(data.detail_view[0]))
	scene.set_meta(&"detail_target", _vector(data.detail_view[1]))
	var contacts := PackedVector3Array()
	for point: Array in data.ground_contacts:
		contacts.append(_vector(point))
	scene.set_meta(&"ground_contacts", contacts)
	var body := StaticBody3D.new()
	body.name = "AircraftCollision"
	scene.add_child(body)
	body.owner = scene
	var moving_boxes: Dictionary = data.get("moving_boxes", {})
	for box: Array in data.colliders:
		var shape := BoxShape3D.new()
		shape.size = _vector(box[1])
		var collision := CollisionShape3D.new()
		collision.name = "Box%d" % body.get_child_count()
		var key := str(body.get_child_count())
		if moving_boxes.has(key):
			collision.set_meta(&"follows", moving_boxes[key])
		collision.shape = shape
		collision.position = _vector(box[0])
		# Optional local roll provides a continuous walking surface under airstairs.
		collision.rotation_degrees = Vector3(0.0, box[2], box[3] if box.size() > 3 else 0.0)
		body.add_child(collision)
		collision.owner = scene
	if data.has("searchlight"):
		var mount := scene.find_child("SearchLight", true, false) as Node3D
		var light := SpotLight3D.new()
		light.name = "Beam"
		var direction := _vector(data.searchlight[1]).normalized()
		var up := Vector3.RIGHT if absf(direction.dot(Vector3.UP)) > .99 else Vector3.UP
		light.transform = Transform3D(Basis.looking_at(direction, up),
				_vector(data.searchlight[0]) - mount.position)
		light.light_color = Color("#fff1d2")
		light.light_energy = 4.0
		light.spot_range = 26.0
		light.spot_angle = 16.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 64.0
		light.distance_fade_length = 22.0
		mount.add_child(light)
		light.owner = scene
	return scene


static func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])
