extends RefCounted

## Live city furniture never edits its individual collision shapes. Keep
## the actual body for ray picking, contacts, moves and undo. Only run on
## freshly built static branches, never on a scene being exported.
static func compact(root: Node3D) -> void:
	for body: StaticBody3D in root.find_children("*", "StaticBody3D", true, false):
		_compact_body(body)


static func _compact_body(body: StaticBody3D) -> void:
	var nodes := body.get_children()
	if body.get_script() or nodes.size() != body.get_shape_owners().size():
		return
	# All or none, so the physics server retains the original shape order.
	for child in nodes:
		var node := child as CollisionShape3D
		if not node or node.disabled or not node.shape or node.get_child_count() or node.get_script():
			return
	for node: CollisionShape3D in nodes:
		var shape := node.shape
		var pose := node.transform
		node.free()
		var id := body.create_shape_owner(body)
		body.shape_owner_set_transform(id, pose)
		body.shape_owner_add_shape(id, shape)
