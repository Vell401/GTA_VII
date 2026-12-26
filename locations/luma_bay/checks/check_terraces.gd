extends SceneTree

## Exercise real editor edits without building the island, roads or actors.
const Terraces := preload("res://locations/luma_bay/terraces.gd")
const Placement := preload("res://tools/city_editor/placement.gd")
const Doc := preload("res://tools/city_editor/document.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_canopies()
	_drag()
	var ground := Ground.new()
	_check(_exercise(ground), "Complete the terrace edit sequence")
	ground.free()
	print("TERRACES_CHECK ", JSON.stringify({"errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
		push_error(message)


func _drag() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var ground := Ground.new()
	world.add_child(ground)
	ground._field = Ground.Terrain.new()
	ground._field.island = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.UP])
	var doc := Doc.new()
	doc.presentation = {"districts": [{"name": "Сентро"}]}
	var home := Vector3(-1414.5455, .135, 133.71797)
	var index := doc.add_object("paper_nautilus", home, 107)
	doc.set_object_scale(index, 1.03)
	doc.add_object("sienna_tailor", home + Vector3.BACK * 20.0)
	_check(doc.bind_stage(world, ground) == OK, "Bind two Marea neighbours")
	Terraces.refresh(ground, doc)
	var layer := ground.get_node("CentroTerraces")
	var block := layer.get_node("Marea") as Node3D
	var leaves := _leaves(block)
	var building := doc.node_for("object", index)
	var tool := Placement.new()
	tool.doc = doc
	tool.ground = ground
	tool.mode = "move"
	tool.overlay = Placement.Outline.new()
	tool.camera = Camera3D.new()
	tool.road = Placement.RoadTool.new()
	world.add_child(tool.road)
	world.add_child(tool.overlay)
	world.add_child(tool.camera)
	tool.overlay.size = root.get_visible_rect().size
	tool.camera.position = home + Vector3(0, 40, 35)
	tool.camera.look_at(home)
	doc.select("object", index)
	var children := building.get_child_count()
	var cursor := tool.overlay.size * .5
	tool._begin_drag(cursor, -1)
	tool._update_drag(cursor + Vector2(70, 0))
	var moving := building.get_child(children) as Node3D if building.get_child_count() > children else null
	_check(moving and not block.visible and layer.get_child_count() == 2, "Detach exactly one roof while dragging")
	if moving and layer.get_child_count() == 2:
		var other := layer.get_child(1)
		var points := _leaves(moving)
		_check(points.size() + _leaves(other).size() == leaves.size(), "Keep the neighbour and no duplicate foliage")
		var delta := building.transform * Doc._render_pose(doc.objects[index]).affine_inverse()
		_check(not building.position.is_equal_approx(home) and not points.is_empty()
				and moving.to_global(points[0]).distance_to(delta * leaves[0]) < .002,
				"Foliage follows the scaled building before commit")
	tool.finish_drag(false)
	_check(block.visible and layer.get_child_count() == 1 and not is_instance_valid(moving) and building.position == home,
			"Cancel restores the original batch and removes the drag preview")
	tool._begin_drag(cursor, -1)
	tool._update_drag(cursor + Vector2(70, 0))
	tool.rotate_piece()
	Terraces.refresh(ground, doc)
	tool.finish_drag(false)
	_check(building.transform.is_equal_approx(Doc._render_pose(doc.objects[index])) and layer.get_child_count() == 1,
			"Rotation shortcut cannot leave a stale transform after cancellation")
	world.free()


func _canopies() -> void:
	var shared: Mesh
	for i in 2:
		var canopy := preload("res://locations/juniper_quay/courtyard_canopy.tscn").instantiate()
		root.add_child(canopy)
		var parts := canopy.find_children("*", "MeshInstance3D", true, false)
		_check(parts.size() == 1, "One courtyard canopy mesh")
		if parts.size() == 1:
			var mesh := (parts[0] as MeshInstance3D).mesh
			_check(mesh and mesh.get_surface_count() == 2 and mesh.get_faces().size() == 27 * 12 * 3,
					"Steel and cedar retain the triangles of all 27 pieces")
			_check(i == 0 or mesh == shared, "Reuse the mesh after the first canopy is freed")
			shared = mesh
		var posts: Array[Vector3] = []
		for shape: CollisionShape3D in canopy.find_children("*", "CollisionShape3D", true, false):
			if shape.shape is BoxShape3D and shape.shape.size == Vector3(.14, 3.04, .14):
				posts.append(shape.global_position)
		_check(posts.size() == 4, "Four solid columns")
		for x in [-4.18, 4.18]:
			for z in [-1.72, 1.72]:
				_check(posts.has(Vector3(x, 1.52, z)), "Keep a collider under each beam end")
		canopy.free()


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
	_courts(doc, ground, layer)
	ground._field.island.clear()
	Terraces.refresh(ground, doc)
	_check(not ground.has_node("CentroTerraces"), "Remove the entire layer when clearing the island")
	return true


func _courts(doc: Doc, ground: Ground, layer: Terraces) -> void:
	_check(layer._blocks.is_empty(), "No decoration on vacant shopping streets")
	for key: String in Terraces.COURTS:
		var bounds: Rect2 = Terraces.COURTS[key][0]
		for at in [bounds.position, bounds.get_center(), bounds.end - Vector2.ONE]:
			_check(layer._block(at) == key, "Find the correct roof group across cells in " + key)
		_check(layer._block(bounds.end) != key, "Exclude roofs outside " + key)
	_check(layer._block(Vector2(941, 1661)).is_empty() and layer._block(Vector2(-1180, 1740)).is_empty(),
			"No garden layer on the Pelago shipyard or Juniper runway")
	var remote := doc.add_object("paper_nautilus", Vector3(-1414, .137, 133))
	Terraces.refresh(ground, doc)
	_check(layer.has_node("Marea") and layer._blocks.size() == 1, "Marea bookshop anchors one group")
	if not layer.has_node("Marea"):
		return
	var leaves := _leaves(layer.get_node("Marea"))
	doc.set_transform("object", remote, Vector3(921, .137, 1661), 0)
	Terraces.refresh(ground, doc)
	_check(not layer.has_node("Marea") and layer._blocks.is_empty(), "No floating terrace after a move")
	doc.undo()
	Terraces.refresh(ground, doc)
	_check(layer.has_node("Marea") and _leaves(layer.get_node("Marea")) == leaves,
			"Undo restores the same stems and flowers at the bookshop")
	doc.remove("object", remote)
	Terraces.refresh(ground, doc)
	_check(layer._blocks.is_empty(), "Removing the last shop clears all its fittings")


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
