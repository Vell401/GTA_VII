extends SceneTree

## Exercise real editor edits without building the island, roads or actors.
const Terraces := preload("res://locations/luma_bay/terraces.gd")
const Doc := preload("res://tools/city_editor/document.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
var errors: Array[String] = []


func _initialize() -> void:
	var ground := Ground.new()
	_check(_exercise(ground), "Complete the terrace edit sequence")
	ground.free()
	print("TERRACES_CHECK ", JSON.stringify({"errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
		push_error(message)


func _exercise(ground: Ground) -> bool:
	var doc := Doc.new()
	doc.presentation = {"districts": [{"name": "Сентро"}]}
	ground._field = Ground.Terrain.new()
	ground._field.island = PackedVector2Array([Vector2(0, -300), Vector2(400, -300),
			Vector2(400, 100), Vector2(0, 100)])
	var shop := doc.add_object("side_b_records", Vector3(212, .137, -17), 180)
	var books := doc.add_object("paper_nautilus", Vector3(100, .137, -27))
	doc.add_object("marina_streetlamp", Vector3(242.45, .137, -16))
	var end := doc.add_object("marina_streetlamp", Vector3(252.35, .137, -16))
	Terraces.refresh(ground, doc)
	var layer := ground.get_node_or_null("CentroTerraces") as Node3D
	if not layer or not layer.has_node("East") or not layer.has_node("West"):
		return false
	_check((ground.transform * layer.transform).is_equal_approx(Transform3D.IDENTITY), "Use plan coordinates")
	_check(layer.find_children("*", "CollisionObject3D", true, false).is_empty(), "Decoration has no collision")
	var west := layer.get_node("West")
	# Both sides of the bookshop carry three striped awnings each.
	_check(_instances(west, BoxMesh) >= 6 * 22, "Bookshop awning fabric and valances")
	var fittings := _instances(layer.get_node("East"), BoxMesh)
	var before := _leaves(layer.get_node("East"))
	var start: Transform3D = doc.objects[shop].pose
	var target := Transform3D(Basis(Vector3.UP, deg_to_rad(38)), Vector3(204, 3.8, -20))
	doc.set_transform("object", shop, target.origin, 38)
	doc.set_object_scale(shop, 1.57)
	Terraces.refresh(ground, doc)
	var moved := _leaves(layer.get_node("East"))
	var delta := target.scaled_local(Vector3.ONE * 1.57) * start.affine_inverse()
	_check(fittings > 0 and _instances(layer.get_node("East"), BoxMesh) == fittings, "Retain terrace fittings")
	_check(not before.is_empty() and before.size() == moved.size(), "Preserve the roof planting")
	for i in mini(before.size(), moved.size()):
		if moved[i].distance_to(delta * before[i]) > .001:
			_check(false, "Plants must follow translation, rotation and scale")
			break
	_check(is_instance_valid(west) and west == layer.get_node("West"), "Leave the neighbouring block intact")

	# A triangle of three posts becomes the original single span again.
	var span := _lights(layer)
	_check(span.x > 0 and span.y > 0, "One cable with lamps")
	var corner := doc.add_object("marina_streetlamp", Vector3(240, .137, -24))
	Terraces.refresh(ground, doc)
	var triangle := _lights(layer)
	_check(triangle.x > span.x and triangle.y > span.y, "Connect the third post")
	doc.remove("object", corner)
	Terraces.refresh(ground, doc)
	_check(_lights(layer) == span, "Remove both spans attached to the missing post")
	doc.set_transform("object", end, Vector3(255, .137, -16), 0)
	Terraces.refresh(ground, doc)
	_check(not layer.has_node("CafeLights"), "No dangling cable after moving an endpoint")
	doc.undo()
	Terraces.refresh(ground, doc)
	_check(_lights(layer) == span, "Undo restores the span")
	doc.remove("object", books)
	doc.set_transform("object", shop, Vector3(700, 0, -18), 0)
	Terraces.refresh(ground, doc)
	_check(not layer.has_node("West") and not layer.has_node("East"), "Clear deleted and out-of-area roofs")
	ground._field.island.clear()
	Terraces.refresh(ground, doc)
	_check(not ground.has_node("CentroTerraces"), "Remove the entire layer when clearing the island")
	return true


# The headless renderer retains MultiMesh counts but not instance transforms.
func _instances(node: Node, shape: Variant) -> int:
	var count := 0
	for part: MultiMeshInstance3D in node.find_children("*", "MultiMeshInstance3D", true, false):
		if is_instance_of(part.multimesh.mesh, shape):
			count += part.multimesh.instance_count
	return count


func _lights(layer: Node) -> Vector2i:
	var holder := layer.get_node_or_null("CafeLights")
	return Vector2i(_instances(holder, CylinderMesh), _instances(holder, SphereMesh)) if holder else Vector2i.ZERO


func _leaves(block: Node) -> PackedVector3Array:
	for part: MeshInstance3D in block.find_children("*", "MeshInstance3D", true, false):
		return part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return PackedVector3Array()
