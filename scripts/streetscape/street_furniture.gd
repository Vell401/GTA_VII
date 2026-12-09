extends RefCounted

const Library := preload("res://scripts/streetscape/street_library.gd")
const LOCAL_LIGHTS := {
	"aster_wayfinder": {"lens": Vector3(0, 2.37, -.19), "beam": Vector3(0, -1, .14),
			"range": 3.2, "color": Color("#fff0cf"), "energy": .85},
	"ocean_bus_shelter": {"lens": Vector3(-.24, 2.45, -.43), "beam": Vector3(0, -1, .34),
			"range": 5.5, "color": Color("#ffe4bb"), "energy": 1.65},
	"marina_streetlamp": {"lens": Vector3(0, 3.49, -.39), "beam": Vector3(0, -1, -.16),
			"range": 14.0, "color": Color("#ffcd96"), "energy": 3.3},
}


static func template(id: String) -> Dictionary:
	var scene := load("res://assets/streetscape/%s.glb" % id) as PackedScene
	if not scene:
		return {}
	var prop := scene.instantiate() as Node3D
	var visual := prop as MeshInstance3D
	if not visual:
		visual = prop.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	var extent := visual.mesh.get_aabb().size
	var model := {"mesh": visual.mesh, "colliders": [],
			"view_distance": clampf(extent.length() * 52.0, 85.0, 390.0)}
	for collider: CollisionShape3D in prop.find_children("*", "CollisionShape3D", true, false):
		var body := collider.get_parent() as StaticBody3D
		model.colliders.append([body.transform * collider.transform, collider.shape])
	prop.free()
	return model


static func add_collision(parent: Node3D, model: Dictionary, pose: Transform3D, id: String) -> void:
	if model.colliders.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = id.to_pascal_case()
	body.set_meta("street_id", id)
	body.transform = pose
	for box: Array in model.colliders:
		var collider := CollisionShape3D.new()
		collider.shape = box[1]
		collider.transform = box[0]
		body.add_child(collider)
	parent.add_child(body, true)
