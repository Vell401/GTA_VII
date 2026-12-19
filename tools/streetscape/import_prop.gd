@tool
extends EditorScenePostImport

const Finish := preload("res://tools/surfaces/architectural_finish.gd")

## Use the artist's walkable openings and simple solid volumes in both the editor and game.
func _post_import(scene: Node) -> Object:
	var document := Finish.document(get_source_file())
	var scans := Finish.scans(document)
	for instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in instance.mesh.get_surface_count():
			Finish.apply(instance.mesh.surface_get_material(i), scans, true)
	var extras: Dictionary = document.scenes[int(document.scene)].extras
	scene.set_meta("street_id", extras.id)
	if extras.id == "pacific_mast_signal":
		scene.set_script(preload("res://scripts/mobility/traffic_signals.gd"))
	if extras.has("snap_x"):
		scene.set_meta("snap_x", float(extras.snap_x))
	if extras.colliders.is_empty():
		return scene
	var body := StaticBody3D.new()
	body.name = "StreetCollision"
	scene.add_child(body)
	body.owner = scene
	for box: Array in extras.colliders:
		var shape := BoxShape3D.new()
		shape.size = Vector3(box[1][0], box[1][1], box[1][2])
		var collider := CollisionShape3D.new()
		collider.name = "Box%d" % body.get_child_count()
		collider.shape = shape
		collider.position = Vector3(box[0][0], box[0][1], box[0][2])
		collider.rotation.y = deg_to_rad(box[2])
		body.add_child(collider)
		collider.owner = scene
	return scene
