extends RefCounted

const CAST := preload("res://assets/people/boardwalk.glb")
const CLOTHING := preload("res://scripts/life/garment.gdshader")
const HAIR := preload("res://scripts/life/head_detail.gdshader")
const PRINTS := preload("res://assets/people/club_prints.png")
const CONTACT := preload("res://scripts/life/shoe_contact.gdshader")
const POSE_CAPACITY := 96
const JOINTS := 14
const COLORS := 21
const HIP_REST := Vector3(0, 0.906, 0.006)
const CHEST_REST := Vector3(0, 1.13, 0.0)
const HEAD_REST := Vector3(0, 1.471, -0.013)


## Shared appearance of a route walker and the player. Keep the hot draw
## path typed without making the renderer depend on either controller.
class Appearance:
	var index: int
	var look: int
	var haircut: int
	var prop := -1
	var top: Color
	var lower: Color
	var skin: Color
	var hair: Color
	var bag: int
	var idle: bool
	var workwear: bool
	var outfit: int
	var activity: int
	var seated: bool

	func instance_data(row: int, phase: float, gait: float) -> Color:
		if idle:
			gait = -float(activity) - (8.0 if seated else 0.0)
		return Color(index, row, fposmod(phase, TAU), gait)

	func draw_distant(groups: Distant, pose: Transform3D, phase: float, gait: float, show_bag: bool) -> void:
		var data := instance_data(0, phase, gait)
		groups.body[look].put(pose, data)
		groups.hair[haircut].put(pose, data)
		if show_bag and bag > 0 and not workwear:
			groups.bags[bag - 1].put(pose, data)


## Each crowd owns its meshes. Select the current outfit and bag on
## every draw, even when the same appearance is used by another rig.
class Distant:
	var body: Array[Batch] = []
	var hair: Array[Batch] = []
	var bags: Array[Batch] = []


class Batch:
	var mesh: MultiMesh
	var used := 0
	var anchors: AABB
	var region: AABB

	func put(at: Transform3D, data: Color) -> void:
		anchors = AABB(at.origin, Vector3.ZERO) if used == 0 else anchors.expand(at.origin)
		mesh.set_instance_transform(used, at)
		mesh.set_instance_custom_data(used, data)
		used += 1

	func finish(fixed: bool) -> void:
		var changed := mesh.visible_instance_count != used
		if not fixed and used and (changed or not region.encloses(anchors)):
			# Four metres of travel before the next tree update. Keep a
			# separate margin for vertex-shader gait, bags and fallen poses.
			region = anchors.grow(4.0)
			mesh.custom_aabb = region.grow(3.0)
		if changed:
			mesh.visible_instance_count = used


var near_count := 0
var _all: Array[Batch] = []
var _close_body: Array[Batch] = []
var _close_hair: Array[Batch] = []
var distant := Distant.new()
var _bags: Array[Batch] = []
var _handheld: Array[Batch] = []
var _contact: Batch
var _wardrobe: ImageTexture
var _poses: Image
var _pose_texture: ImageTexture
var _fixed_bounds: AABB


func setup(parent: Node3D, people: Array, fixed_bounds := AABB()) -> void:
	_fixed_bounds = fixed_bounds
	var catalog := CAST.instantiate()
	_poses = Image.create_empty(JOINTS * 2, POSE_CAPACITY, false, Image.FORMAT_RGBAF)
	_pose_texture = ImageTexture.create_from_image(_poses)
	var dyes := Image.create_empty(COLORS, maxi(1, people.size()), false, Image.FORMAT_RGBA8)
	var looks := PackedInt32Array([0, 0, 0, 0])
	var haircuts := PackedInt32Array([0, 0, 0, 0, 0])
	for i in people.size():
		var person: Appearance = people[i]
		looks[person.look] += 1
		haircuts[person.haircut] += 1
		var colors := _palette(person)
		for slot in COLORS:
			dyes.set_pixel(slot, i, colors[slot])
	_wardrobe = ImageTexture.create_from_image(dyes)
	for far: bool in [false, true]:
		var prefix := "Far" if far else ""
		for design in looks.size():
			var body := catalog.get_node(prefix + "Look" + str(design)) as MeshInstance3D
			var group := _batch(parent, body, looks[design], far, CLOTHING, design)
			if far:
				distant.body.append(group)
			else:
				_close_body.append(group)
		for design in haircuts.size():
			var hair := catalog.get_node(prefix + "Hair" + str(design)) as MeshInstance3D
			var group := _batch(parent, hair, haircuts[design], far, HAIR, design)
			if far:
				distant.hair.append(group)
			else:
				_close_hair.append(group)
	for asset: String in ["Carry1", "Carry2"]:
		_bags.append(_batch(parent, catalog.get_node(asset), POSE_CAPACITY, false, CLOTHING, 0))
		distant.bags.append(_batch(parent, catalog.get_node(asset), people.size(), true, CLOTHING, 0))
	for asset: String in ["Coffee", "Camera", "Phone"]:
		_handheld.append(_batch(parent, catalog.get_node(asset), POSE_CAPACITY, false, CLOTHING, 0))
	var card := PlaneMesh.new()
	card.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = CONTACT
	mat.render_priority = -20
	_contact = _add_batch(parent, "SoleContacts", card, mat, POSE_CAPACITY * 2, false)
	catalog.free()


func _batch(parent: Node3D, asset: MeshInstance3D, users: int, far: bool, shader: Shader, design: int) -> Batch:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("wardrobe", _wardrobe)
	material.set_shader_parameter("joint_poses", _pose_texture)
	material.set_shader_parameter("distant", far)
	material.set_shader_parameter("design", design)
	if shader == CLOTHING:
		material.set_shader_parameter("club_prints", PRINTS)
	var title := "Far" + String(asset.name) if far and not String(asset.name).begins_with("Far") else String(asset.name)
	return _add_batch(parent, title, asset.mesh, material, users if far else mini(POSE_CAPACITY, users), true)


func _add_batch(parent: Node3D, title: String, mesh: Mesh, material: ShaderMaterial, capacity: int, casts: bool) -> Batch:
	var group := Batch.new()
	group.mesh = MultiMesh.new()
	group.mesh.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh.use_custom_data = true
	group.mesh.mesh = mesh
	group.mesh.instance_count = capacity
	group.mesh.visible_instance_count = 0
	if _fixed_bounds.has_volume():
		group.mesh.custom_aabb = _fixed_bounds
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = group.mesh
	node.material_override = material
	if not casts:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)
	_all.append(group)
	return group


static func _palette(person: Appearance) -> Array:
	var skin: Color = person.skin
	var hair: Color = person.hair
	var top: Color = person.top
	var pants: Color = person.lower
	var index: int = person.index
	var cream := Color("#ede5d0")
	var trim := top.darkened(0.39) if person.outfit == 1 else cream
	var inner: Color = [Color("#f1e8d0"), Color("#e3e3d4"), Color("#e7d9be")][index % 3]
	var shoe: Color = [Color("#e5dbbf"), Color("#485868"), Color("#bc6c51"), Color("#829689")][index % 4]
	if person.workwear:
		inner = Color("#425765")
		shoe = Color("#70563e")
	var iris: Color = [Color("#665142"), Color("#58716c"), Color("#554840")][index % 3]
	var satchel: Color = [Color("#77513f"), Color("#466468"), Color("#a16e51")][index % 3]
	return [skin, skin.lerp(Color("#ad5963"), 0.47), hair.darkened(0.26), Color("#cfc2b3"),
		iris, Color("#33292c"), Color("#f5ddbd"), hair, top, inner, trim, pants,
		pants.lightened(0.16), shoe, Color("#d2cbb8"), Color("#344656"), Color("#bcb5a0"),
		satchel, cream, Color("#e4b85e"), skin.darkened(0.43)]


func begin() -> void:
	near_count = 0
	for group in _all:
		group.used = 0


func joint(row: int, id: int, rest: Vector3, at: Vector3, rotation: Quaternion) -> void:
	var offset := at - rotation * rest
	_poses.set_pixel(id * 2, row, Color(rotation.x, rotation.y, rotation.z, rotation.w))
	_poses.set_pixel(id * 2 + 1, row, Color(offset.x, offset.y, offset.z, 1))


## Blend about the actual joint pivot so a hand or foot never sweeps an
## arc around the character's origin when a reaction takes over the gait.
func blend_joint(id: int, rest: Vector3, at: Vector3, rotation: Quaternion, weight: float) -> void:
	if weight < 1.0:
		var shift := _poses.get_pixel(id * 2 + 1, near_count)
		var previous := joint_rotation(id)
		var pivot := previous * rest + Vector3(shift.r, shift.g, shift.b)
		at = pivot.lerp(at, weight)
		rotation = previous.slerp(rotation, weight).normalized()
	joint(near_count, id, rest, at, rotation)


static func bend(start: Vector3, end: Vector3, hint: Vector3, upper: float, lower: float) -> Vector3:
	var vector := end - start
	var length := maxf(vector.length(), 0.001)
	var axis := vector / length
	var projected := clampf((upper * upper - lower * lower + length * length) / (2.0 * length), 0.0, upper)
	var offset := sqrt(maxf(0.0, upper * upper - projected * projected))
	return start + axis * projected + (hint - axis * hint.dot(axis)).normalized() * offset


func joint_rotation(id: int) -> Quaternion:
	var q := _poses.get_pixel(id * 2, near_count)
	return Quaternion(q.r, q.g, q.b, q.a)


func posed_point(id: int, point: Vector3) -> Vector3:
	var shift := _poses.get_pixel(id * 2 + 1, near_count)
	return joint_rotation(id) * point + Vector3(shift.r, shift.g, shift.b)


func shoe_contact(at: Vector3, normal: Vector3, heel: Vector3, scale_y: float, lift: float) -> void:
	var back := (heel - normal * heel.dot(normal)).normalized()
	var spread := 1.0 + 1.9 * lift
	var across := normal.cross(back) * (0.27 * scale_y * spread)
	var length := back * (0.45 * scale_y * spread)
	var contact := Transform3D(Basis(across, normal, length), at + normal * 0.006)
	_contact.put(contact, Color(1.0 - smoothstep(0.0, 0.13, lift) * 0.72, 0, 0, 1))


func draw(person: Appearance, at: Transform3D, phase: float, gait: float, close: bool, show_bag: bool) -> void:
	if not close:
		person.draw_distant(distant, at, phase, gait, show_bag)
		return
	var data := person.instance_data(near_count, phase, gait)
	_close_body[person.look].put(at, data)
	_close_hair[person.haircut].put(at, data)
	if person.bag > 0 and not person.workwear:
		_bags[person.bag - 1].put(at, data)
	if person.prop >= 0:
		_handheld[person.prop].put(at, data)
	near_count += 1


func finish() -> void:
	if near_count > 0:
		_pose_texture.update(_poses)
	var fixed := _fixed_bounds.has_volume()
	for group in _all:
		group.finish(fixed)
