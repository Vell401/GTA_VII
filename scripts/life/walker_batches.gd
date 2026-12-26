extends RefCounted

const CAST := preload("res://assets/people/boardwalk.glb")
const CLOTHING := preload("res://scripts/life/garment.gdshader")
const HAIR := preload("res://scripts/life/head_detail.gdshader")
const STREET_HAIR := preload("res://scripts/life/head_distance.gdshader")
const STRANDS := preload("res://assets/people/strand_detail.png")
const PRINTS := preload("res://assets/people/club_prints.png")
const FEATURES := preload("res://assets/people/portrait_detail.png")
const CONTACT := preload("res://scripts/life/shoe_contact.gdshader")
const POSE_CAPACITY := 96
const JOINTS := 14
const FACE := JOINTS * 2
const EXPRESSION := FACE + 1
const COLORS := 32
# Ordered like BODIES then RESIDENTS in make_walker_models.py. Saved looks
# depend on the IDs of the three original player outfits remaining 8–10.
enum Look { CLUB, BRETON, VARSITY, CREW, COURIER, MARKET, LEA, NIKO, BAY, SHORE, GARAGE,
	BARISTA, SKATER, MARINER, RUNNER, PHOTOGRAPHER, VISITOR }
const PLAYER_HAIR := 9
const CLOSE_LIMIT := 4
const DEFAULT_CUTS := [0,1,2,4,5,6,7,8,9,9,9,10,11,12,13,14,15]
const CUT_COUNT := 16
# Skin, hair and iris respectively. Accessories share the clothing palette.
const RESIDENTS := {
	Look.BARISTA: ["c88962","392328","546858"],
	Look.SKATER: ["af7251","35262a","795036"],
	Look.MARINER: ["b98061","b5ada4","5e726c"],
	Look.RUNNER: ["804832","30212a","563328"],
	Look.PHOTOGRAPHER: ["c78968","362631","516758"],
	Look.VISITOR: ["c18465","948987","53666c"],
}
# Upper layer, inner layer, trim, trousers, thread, shoes, sole, accent.
const WARDROBE := {
	Look.CREW: ["e67830", "424e66", "efdfbf", "40506a", "a49378", "be8038", "4a362c", "798199"],
	Look.COURIER: ["86a79a", "f4ebd8", "618175", "38353e", "645d59", "b9b1a3", "3a393d", "3d6864"],
	Look.MARKET: ["e8b866", "eab85e", "344e6a", "496681", "6f8ba6", "98562f", "4f382d", "f7cc7c"],
	Look.LEA: ["b64a36", "24374c", "e9c78b", "293750", "b28b59", "a23f30", "f3dec1", "7c3029"],
	Look.NIKO: ["396365", "f6ead8", "567b78", "d1b288", "9f754d", "855032", "43302a", "29494b"],
	Look.BAY: ["862638", "f6eee0", "f1d1a3", "303a55", "b99467", "b29073", "eed9b7", "451926"],
	Look.SHORE: ["b7c9d3", "fff4de", "385777", "cba071", "946435", "304762", "eed9b7", "879eaf"],
	Look.GARAGE: ["46534c", "c45544", "7f7761", "413f44", "75634c", "b67637", "49352b", "323c37"],
	Look.BARISTA: ["3e7775", "f1e7cf", "9d5734", "343c4b", "848987", "704232", "392f2c", "ca503f"],
	Look.SKATER: ["603443", "e6decc", "e9af60", "495974", "a7957a", "2a2933", "efdfbf", "b9563c"],
	Look.MARINER: ["d99535", "24384e", "b66827", "374456", "e2b569", "60412f", "29272b", "233249"],
	Look.RUNNER: ["e8695a", "26354b", "fff0d6", "31485b", "709597", "77a393", "f3e5c8", "ffb449"],
	Look.PHOTOGRAPHER: ["d8b98f", "292632", "946548", "414353", "858192", "713e34", "322631", "b74231"],
	Look.VISITOR: ["19747a", "f5ecd8", "b8d5a5", "d7b87d", "a7784b", "985538", "47342b", "254454"],
}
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
	var iris := Color.TRANSPARENT
	var shoes := Color.TRANSPARENT
	var trim := Color.TRANSPARENT
	var head_shape := 7
	var skin_detail := 0
	var bag: int
	var idle: bool
	var workwear: bool
	var outfit: int
	var activity: int
	var seated: bool
	var close_up := false
	# Negative outside the lens area. Zero readies a material before
	# the first partially covered frame, one preserves just the shadow.
	var camera_fade := -1.
	var eyes := Vector2.ZERO
	var blink := 0.0
	var brow := 0.0
	var smile := 0.0
	var jaw := 0.0
	# Signed controls. Keep the two lip corners independent of lip seal
	# and the inner brow independent of the lower lid.
	var corner := 0.0
	var purse := 0.0
	var inner_brow := 0.0
	var squint := 0.0
	var hair_lag := Vector2.ZERO

	static func eyelids(t: float) -> float:
		# A fast downstroke, a short hold and a slower release.
		return smoothstep(0., .064, t) * (1. - smoothstep(.081, .196, t))

	func express(clock: float, pace: float, strain := 0.0) -> void:
		# Sample the simulation clock, even after a camera cut. A clothing
		# change must not change the player's expression or blink schedule.
		var seed := 2.77 if look >= Look.BAY and look <= Look.GARAGE else float(index)*1.734 + float(look)*.791
		var t := clock + seed
		var cycle := fposmod(t, 12.7 + .84 * sin(seed))
		blink = maxf(eyelids(cycle-.98), maxf(eyelids(cycle-5.31), eyelids(cycle-8.64)))
		if sin(seed) < -.38:
			blink = maxf(blink, eyelids(cycle-8.96))
		# Uneven fixations and a small correcting saccade. The first
		# movement overshoots, then the eye rests between targets.
		var beat := t * (.63 + .08 * sin(seed)) + .081 * sin(.93*t)
		var fixation := floorf(beat)
		var elapsed := beat - fixation
		var jump := 1.073*smoothstep(0., .039, elapsed) - .073*smoothstep(.04, .084, elapsed)
		var scan := lerpf(sin(fixation*3.89), sin((fixation+1.)*3.89), jump)
		var elevation := lerpf(cos(fixation*1.77), cos((fixation+1.)*1.77), jump)
		eyes = Vector2((.153-.08*pace)*scan, -.04*pace + .071*elevation + .009*cos(t*1.72))
		if idle and activity == 5:
			eyes.y -= .16
		var ease := 1.-strain
		var thought := smoothstep(.46, .97, sin(.91*t+.62*elevation))
		var inhale := lerpf(cos(t * 1.84), cos(t * 6.14), strain)
		smile = (.06 + .20*thought + .049*elevation) * ease
		brow = .135*elevation + .082*thought - .39*strain
		jaw = strain * (.335 + .16*inhale)
		corner = (.18*sin(seed+.43) + .18*thought) * ease
		purse = -.18*maxf(0.,-inhale)*ease + .36*strain
		inner_brow = (.14*scan-.065*thought)*ease + .32*strain
		squint = .092*thought + .075*pace + .42*strain

	func wear(style: int) -> void:
		look = style
		workwear = style == Look.CREW
		close_up = style >= Look.BAY and style <= Look.GARAGE
		haircut = DEFAULT_CUTS[style]
		bag = 0
		if style < Look.CREW:
			outfit = style
			top = [Color("#ac4534"), Color("#b37b24"), Color("#36685f")][style]
			lower = [Color("#253651"), Color("#59676c"), Color("#5e514a")][style]
			skin = [Color("#c59270"), Color("#b97a5c"), Color("#8d513a")][style]
			hair = [Color("#352628"), Color("#7d523b"), Color("#2e2222")][style]
			return
		top = Color(WARDROBE[style][0])
		lower = Color(WARDROBE[style][3])
		if style in RESIDENTS:
			skin = Color(RESIDENTS[style][0])
			hair = Color(RESIDENTS[style][1])
			return
		match style:
			Look.CREW:
				hair = Color("#493638")
				skin = Color("#bc805e")
			Look.COURIER:
				hair = Color("#2c2327")
				skin = Color("#895032")
			Look.MARKET:
				hair = Color("#d5c9b9")
				skin = Color("#ce916d")
			Look.LEA:
				hair = Color("#51332a")
				skin = Color("#b17c5c")
			Look.NIKO:
				hair = Color("#332428")
				skin = Color("#975f43")
			_:
				hair = Color("#482b28")
				skin = Color("#cc9069")

	func instance_data(row: int, phase: float, gait: float) -> Color:
		if idle:
			gait = -float(activity) - (8.0 if seated else 0.0)
		return Color(index, row, fposmod(phase, TAU), gait)

	func draw_distant(groups: Distant, pose: Transform3D, phase: float, gait: float, show_bag: bool) -> void:
		var data := instance_data(0, phase, gait)
		groups.body[look].put(pose, data)
		if look < Look.BARISTA:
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
	var node: MultiMeshInstance3D
	var original: ShaderMaterial
	var foreground: ShaderMaterial
	var requested := false
	var applied := false
	var used := 0
	var anchors: AABB
	var region: AABB

	func put(at: Transform3D, data: Color) -> void:
		anchors = AABB(at.origin, Vector3.ZERO) if used == 0 else anchors.expand(at.origin)
		mesh.set_instance_transform(used, at)
		mesh.set_instance_custom_data(used, data)
		used += 1

	func finish(fixed: bool) -> void:
		if requested != applied:
			applied = requested
			node.material_override = foreground if applied else original
		var changed := mesh.visible_instance_count != used
		if not fixed and used and (changed or not region.encloses(anchors)):
			# Four metres of travel before the next tree update. Keep a
			# separate margin for vertex-shader gait, bags and fallen poses.
			region = anchors.grow(4.0)
			mesh.custom_aabb = region.grow(3.0)
		if changed:
			mesh.visible_instance_count = used


static var _foreground: Dictionary[Shader, Shader] = {}
var near_count := 0
var _all: Array[Batch] = []
var _close_body: Array[Batch] = []
var _close_hair: Array[Batch] = []
var _mid_body: Array[Batch] = []
var _mid_hair: Array[Batch] = []
var distant := Distant.new()
var _bags: Array[Batch] = []
var _handheld: Array[Batch] = []
var _contact: Batch
var _wardrobe: ImageTexture
var _poses: Image
var _pose_texture: ImageTexture
var _fixed_bounds: AABB


func setup(parent: Node3D, people: Array, fixed_bounds := AABB(), max_poses := POSE_CAPACITY,
		close_only := false, shared_wardrobe := false) -> void:
	_fixed_bounds = fixed_bounds
	var catalog := CAST.instantiate()
	# Pose rows are uploaded every tick. A single speaker needs one row,
	# as does the player, who wears only one of the three outfits at a time.
	var capacity := clampi(people.size(), 1, max_poses)
	_poses = Image.create_empty(EXPRESSION + 1, capacity, false, Image.FORMAT_RGBAF)
	_pose_texture = ImageTexture.create_from_image(_poses)
	var dyes := _dyes(people)
	var looks := PackedInt32Array()
	looks.resize(Look.size())
	var haircuts := PackedInt32Array()
	haircuts.resize(CUT_COUNT)
	for i in people.size():
		var person: Appearance = people[i]
		# A shop can draw the same swatch on several different clerks.
		looks[person.look] = capacity if shared_wardrobe else looks[person.look] + 1
		haircuts[person.haircut] = capacity if shared_wardrobe else haircuts[person.haircut] + 1
	_wardrobe = ImageTexture.create_from_image(dyes)
	# Empty cuts cost no RenderingServer instances. Only the player uses
	# the three last cuts, which never need a second or third distance tier.
	for prefix: String in ([""] if close_only else ["", "Mid", "Far"]):
		var bodies := _close_body if prefix.is_empty() else (_mid_body if prefix == "Mid" else distant.body)
		var hair := _close_hair if prefix.is_empty() else (_mid_hair if prefix == "Mid" else distant.hair)
		bodies.resize(looks.size())
		hair.resize(haircuts.size())
		for design in looks.size():
			if looks[design] and (prefix.is_empty() or design < Look.BAY or design > Look.GARAGE):
				var asset := catalog.get_node(prefix + "Look" + str(design)) as MeshInstance3D
				bodies[design] = _batch(parent, asset, looks[design], prefix == "Far", CLOTHING, design)
		for design in haircuts.size():
			# The six newer route silhouettes include their headgear at
			# medium and far distance. All close cuts remain independent.
			if haircuts[design] and (prefix.is_empty() or design < PLAYER_HAIR):
				var asset := catalog.get_node(prefix + "Hair" + str(design)) as MeshInstance3D
				var shader := HAIR if prefix.is_empty() else STREET_HAIR
				hair[design] = _batch(parent, asset, haircuts[design], prefix == "Far", shader, design)
	if not close_only:
		for asset: String in ["Carry1", "Carry2"]:
			_bags.append(_batch(parent, catalog.get_node(asset), capacity, false, CLOTHING, 0))
			distant.bags.append(_batch(parent, catalog.get_node(asset), people.size(), true, CLOTHING, 0))
		for asset: String in ["Coffee", "Camera", "Phone"]:
			_handheld.append(_batch(parent, catalog.get_node(asset), capacity, false, CLOTHING, 0))
	var card := PlaneMesh.new()
	card.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = CONTACT
	mat.render_priority = -20
	_contact = _add_batch(parent, "SoleContacts", card, mat, capacity * 2, false)
	catalog.free()


## Compile once on entering play. Only the two street crowds need these
## materials. The original opaque shaders keep their normal depth prepass.
func prepare_camera() -> void:
	if _foreground.is_empty():
		for source: Shader in [CLOTHING, HAIR, STREET_HAIR]:
			var shader := Shader.new()
			shader.code = "#define WALKER_FADE\n" + source.code
			shader.get_shader_uniform_list()
			_foreground[source] = shader
	for group in _all:
		var material := group.original
		if group == _contact or material.get_shader_parameter("distant") or group.foreground:
			continue
		group.foreground = material.duplicate(false)
		group.foreground.shader = _foreground[material.shader]


## Colour and facial variations are shared across the three distance tiers.
## Alpha is data: three bits for the head profile and two for skin detail.
static func _dyes(people: Array) -> Image:
	var dyes := Image.create_empty(COLORS, maxi(1, people.size()), false, Image.FORMAT_RGBA8)
	for i in people.size():
		var person: Appearance = people[i]
		var colors := _palette(person)
		var options := float(person.head_shape + 8*person.skin_detail)/255.
		for slot in COLORS:
			dyes.set_pixel(slot, i, Color(colors[slot],options))
	return dyes


func recolor(people: Array) -> void:
	_wardrobe.update(_dyes(people))


func _batch(parent: Node3D, asset: MeshInstance3D, users: int, far: bool, shader: Shader, design: int) -> Batch:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("wardrobe", _wardrobe)
	material.set_shader_parameter("joint_poses", _pose_texture)
	material.set_shader_parameter("distant", far)
	material.set_shader_parameter("design", design)
	material.set_shader_parameter("portrait", not far and not String(asset.name).begins_with("Mid"))
	material.set_shader_parameter("vary_head", design < (3 if shader == CLOTHING else 4))
	if shader == HAIR:
		material.set_shader_parameter("strand_detail", STRANDS)
	if shader == CLOTHING:
		material.set_shader_parameter("club_prints", PRINTS)
		material.set_shader_parameter("portrait_detail", FEATURES)
		material.set_shader_parameter("face_fibres", STRANDS)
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
	group.node = node
	group.original = material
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
	var colors := [skin, skin.lerp(Color("#a44745"), .56), hair.darkened(.22), Color("#c4bab1"),
		iris, Color("#33292c"), Color("#f5ddbd"), hair, top, inner, trim, pants,
		pants.lightened(0.16), shoe, Color("#d2cbb8"), Color("#344656"), Color("#bcb5a0"),
		satchel, cream, Color("#ffb932"), skin.darkened(0.43), Color("#241f25"), Color("#fff2db"),
		Color("#e9a43e"), Color("#593629"), Color.WHITE, hair.darkened(.24), hair.lightened(.018),
		skin.lerp(Color("#9e5240"),.18), skin.lerp(Color("#bf6458"), .49), trim, Color("#a5aaad")]
	if WARDROBE.has(person.look):
		var swatch: Array = WARDROBE[person.look]
		for i in 7:
			colors[8 + i] = Color(swatch[i])
		colors[8] = top
		colors[11] = pants
		colors[30] = Color(swatch[7])
		if person.look == Look.COURIER:
			colors[17] = Color("#f7b733")
		elif person.look == Look.MARKET:
			colors[17] = Color("#e1aa65")
			colors[18] = Color("#f8d18c")
		if person.look in RESIDENTS:
			colors[4] = Color(RESIDENTS[person.look][2])
		elif person.look >= Look.BAY:
			colors[4] = Color("#746041")
		elif person.look == Look.LEA:
			colors[4] = Color("#68412b")
		elif person.look == Look.NIKO or person.look == Look.COURIER:
			colors[4] = Color("#51352a")
	if person.iris.a > 0.:
		colors[4] = person.iris
	if person.shoes.a > 0.:
		colors[13] = person.shoes
	if person.trim.a > 0.:
		colors[10] = person.trim
		colors[30] = person.trim
	return colors


func begin() -> void:
	near_count = 0
	for group in _all:
		group.used = 0
		group.requested = false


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


func loose_hair(offset: Vector2) -> void:
	# Pose translations use XYZ only. Keep 1.0 as the rest value in W
	# so writing a regular chest/head pose also clears any previous offset.
	for i in 2:
		var pixel := 3 + 2*i
		var shift := _poses.get_pixel(pixel, near_count)
		shift.a = 1. + offset[i]
		_poses.set_pixel(pixel, near_count, shift)


func posed_point(id: int, point: Vector3) -> Vector3:
	var shift := _poses.get_pixel(id * 2 + 1, near_count)
	return joint_rotation(id) * point + Vector3(shift.r, shift.g, shift.b)


func shoe_contact(at: Vector3, normal: Vector3, heel: Vector3, scale_y: float, lift: float, weight := 1.) -> void:
	var back := (heel - normal * heel.dot(normal)).normalized()
	var spread := 1.0 + 1.9 * lift
	var across := normal.cross(back) * (0.27 * scale_y * spread)
	var length := back * (0.45 * scale_y * spread)
	var contact := Transform3D(Basis(across, normal, length), at + normal * 0.006)
	_contact.put(contact, Color(weight * (1.0 - smoothstep(0.0, 0.13, lift) * 0.72), 0, 0, 1))


func draw(person: Appearance, at: Transform3D, phase: float, gait: float, close: bool, show_bag: bool) -> void:
	if not close:
		person.draw_distant(distant, at, phase, gait, show_bag)
		return
	var data := person.instance_data(near_count, phase, gait)
	var body := _close_body[person.look] if person.close_up else _mid_body[person.look]
	var hair: Batch
	if person.close_up:
		hair = _close_hair[person.haircut]
	elif person.look < Look.BARISTA:
		hair = _mid_hair[person.haircut]
	var bag := _bags[person.bag - 1] if person.bag > 0 and not person.workwear else null
	var prop := _handheld[person.prop] if person.prop >= 0 else null
	if person.camera_fade >= 0.:
		# All parts sample the same pose row. joint() resets the unused
		# W lane of the root translation to 1 every time a row is reused.
		var shift := _poses.get_pixel(1, near_count)
		shift.a = 1. - person.camera_fade
		_poses.set_pixel(1, near_count, shift)
		for part: Batch in [body, hair, bag, prop]:
			if part:
				part.requested = true
	if person.close_up:
		# Only distant geometry uses custom.zw for the stride. Use those
		# lanes for blink and brow lift. Both expression texels share the pose upload.
		data.b = person.blink
		data.a = person.brow
		_poses.set_pixel(FACE, near_count, Color(person.eyes.x, person.eyes.y, person.smile, person.jaw))
		_poses.set_pixel(EXPRESSION, near_count, Color(person.corner, person.purse, person.inner_brow, person.squint))
	body.put(at, data)
	if person.close_up:
		# Hair has its own existing draw. Two unused lanes carry local
		# movement of the free ends without another bone or texture.
		data.b = person.hair_lag.x
		data.a = person.hair_lag.y
	if hair:
		hair.put(at, data)
	if bag:
		bag.put(at, data)
	if prop:
		prop.put(at, data)
	near_count += 1


func finish() -> void:
	if near_count > 0:
		_pose_texture.update(_poses)
	var fixed := _fixed_bounds.has_volume()
	for group in _all:
		group.finish(fixed)
