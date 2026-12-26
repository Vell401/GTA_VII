extends RefCounted

## One private instance of the Ocean Line cabinet. The same note slot, reader,
## collection tray and walking collision serve the cash machine. All signs are
## mounted on this instance only, leaving the transport kiosks untouched.
const CABINET := preload("res://assets/streetscape/ocean_ticket_kiosk.glb")
const BAY := Vector3(-1.28, 0, -6.08) # Gap between the two produce racks at Citrus.
const SCREEN := Vector3(0, 1.408, -.230)
const FRONT := Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
const INK := Color("#163743")
const JADE := Color("#176955")
const PAPER := Color("#faffed")
const GOLD := Color("#ffd079")


static func install(district: Node3D, shops: Array[Dictionary], home: Vector3) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for item in shops:
		if item.id == "citrus_market":
			candidates.append(item)
	candidates.sort_custom(func(a, b):
		return home.distance_squared_to(a.pose * BAY) < home.distance_squared_to(b.pose * BAY))
	for item in candidates:
		var pose := _site(district.get_world_3d().direct_space_state, item.pose)
		if not pose.origin.is_finite():
			continue
		var node := CABINET.instantiate() as Node3D
		node.name = "CitrusATM"
		node.transform = district.global_transform.affine_inverse() * pose
		_signs(node)
		district.add_child(node)
		return {"id": "atm." + item.key, "kind": "Банкомат", "title": "Luma Bank",
				"hint": "Открыть банкомат", "point": pose * SCREEN, "front": -pose.basis.z,
				"approach": pose * Vector3(0, 0, -1.57), "reach": 2.0, "owner": node}
	return {}


static func _floor(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * .32, at - Vector3.UP * .32, 1)
	var hit := space.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() and hit.normal.y > .98 else INF


static func _site(space: PhysicsDirectSpaceState3D, building: Transform3D) -> Transform3D:
	var none := Transform3D(Basis.IDENTITY, Vector3.INF)
	var pose := Transform3D(building.basis.orthonormalized(), building * BAY)
	var y := _floor(space, pose.origin)
	if not is_finite(y):
		return none
	pose.origin.y = y
	for x in [-.40, .40]:
		for z in [-.25, .25, -1.57]:
			if absf(_floor(space, pose * Vector3(x, 0, z)) - y) > (.12 if z < -1 else .018):
				return none
	# Check the cabinet and room for the player, with a small gap above
	# the pavement. An occupied bay must stay exactly as the author left it.
	var room := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.94, 1.96, 2.28)
	room.shape = shape
	room.collision_mask = 1 | 2 | 4
	room.transform = pose.translated_local(Vector3(0, 1.01, -.81))
	if not space.intersect_shape(room, 1).is_empty():
		return none
	return pose


static func _signs(node: Node3D) -> void:
	# Local dimensions follow tools/streetscape/designs/ocean_ticket_kiosk.py.
	# The glass leans back one metre in four.
	var screen := Transform3D(FRONT * Basis(Vector3.RIGHT, -atan(.25)), SCREEN)
	_panel(node, screen, Vector2(.592, .370), INK)
	_text(node, screen.translated_local(Vector3.UP * .091), "LUMA BANK", .061, PAPER)
	_panel(node, screen.translated_local(Vector3(0, .020, .002)), Vector2(.493, .006), GOLD)
	_text(node, screen.translated_local(Vector3.DOWN * .064), "СНЯТЬ   /   ВНЕСТИ", .031, GOLD)
	_text(node, screen.translated_local(Vector3.DOWN * .117), "БЕЗ КОМИССИИ", .018, PAPER)
	var header := Transform3D(FRONT, Vector3(0, 1.75, -.172))
	_panel(node, header, Vector2(.662, .137), JADE)
	_text(node, header, "$   ATM", .116, PAPER)
	for side in [-1, 1]:
		var badge := Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(side * .401, 1.683, .035))
		_panel(node, badge, Vector2(.261, .076), INK)
		_text(node, badge, "ATM", .058, GOLD)


static func _panel(parent: Node3D, pose: Transform3D, size: Vector2, color: Color) -> void:
	var mesh := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material = mat
	mesh.size = size
	var face := MeshInstance3D.new()
	face.mesh = mesh
	face.transform = pose
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.visibility_range_end = 42.0
	parent.add_child(face)


static func _text(parent: Node3D, pose: Transform3D, words: String, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = words
	label.modulate = color
	label.font_size = 72
	label.outline_size = 0
	label.pixel_size = height / label.font_size
	label.double_sided = false
	label.transform = pose.translated_local(Vector3.BACK * .004)
	label.visibility_range_end = 42.0
	parent.add_child(label)
