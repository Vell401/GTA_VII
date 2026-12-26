extends RefCounted

## Boardwalk has two joints per arm. The fingers are rigidly attached to
## the forearm, so close the chain at the fingers instead of the wrist.
const Cast := preload("res://scripts/life/walker_batches.gd")
const Look := Cast.Look
var box: Node3D
var carrying := false
var _lift := 0.
var _basket: ShaderMaterial


func dress(avatar: Node3D) -> void:
	var market := avatar.get_node_or_null("Look%d" % Look.MARKET) as MultiMeshInstance3D
	_basket = market.material_override if market else null
	if _basket:
		_basket.set_shader_parameter(&"stow_basket", box != null)


func carry(avatar: Node3D, item: Node3D) -> void:
	if box:
		box.hide()
		box.queue_free()
	box = item
	carrying = false
	_lift = 0.
	if box:
		box.hide()
		avatar.add_child(box)
	if _basket:
		_basket.set_shader_parameter(&"stow_basket", box != null)


func visibility(shadow_only: bool) -> void:
	if box:
		box.visible = carrying and not shadow_only


func advance(avatar, delta: float, reacting: bool) -> void:
	carrying = not reacting and not (avatar.street_pose and avatar.street_pose.weight > 0.)
	_lift = minf(1., _lift + delta / .48) if carrying else 0.
	visibility(avatar._shadow_only)


func support(avatar, chest: Vector3, torso: Quaternion, gait: float, air: float, load: float) -> void:
	# The shoulders carry the load. Let the carton trail the body's twist,
	# stay nearly level in a turn and rise just enough to clear the knees.
	var center := chest + torso * Vector3(0, .242, .001)
	var reach := 1. - smoothstep(0., 1., _lift)
	var step := sin(2. * avatar._phase - .68) * gait
	var frame := Basis(Vector3.UP, torso.get_euler().y * .54)
	frame *= Basis(Vector3.FORWARD, -.045 * avatar._turn)
	frame *= Basis(Vector3.RIGHT, -.035 * avatar._drive + .016 * step)
	var look: int = avatar._wardrobe[avatar._outfit].look
	# Clear the camera and waist pouch on these two outfits.
	var extra := .068 if look == Look.PHOTOGRAPHER else (.042 if look == Look.VISITOR else 0.)
	var offset := Vector3(0, -.43 + .05 * air + .027 * load - .012 * step - .035 * reach,
			-.396 - .065 * reach - extra)
	if avatar.reply and avatar.reply.offering:
		# Brace the load against the supporting side as the other hand
		# leaves its slot. Keep both the sleeve and flowers clear of the rim.
		offset += Vector3(-.085 * avatar.reply.arm_side(look), -.048, .022) * avatar.reply.reach()
	# Cancel the wearer's non-uniform build before placing the rigid box.
	# Its transform and the slot targets then stay in the same rig space.
	var basis := frame.scaled(avatar.scale.inverse())
	box.transform = Transform3D(basis, center + basis * offset)
	for i in 2:
		var side := float(i * 2 - 1)
		var shoulder := Vector3(.193 * side, 1.372, .001)
		var elbow := Vector3(.254 * side, 1.123, .010)
		var tip := _fingers(look, side)
		var start := chest + torso * (shoulder - Cast.CHEST_REST)
		var grip := box.transform * Vector3(.244 * side, _grip_height(look, side), .003)
		var spread := 1.26 if look == Look.COURIER else .95
		var twist := .60 if look == Look.MARKET or look == Look.CREW else .66
		var hint := frame * Vector3(spread * side, -1., .04)
		var joint := Cast.bend(start, grip, hint, shoulder.distance_to(elbow), elbow.distance_to(tip))
		avatar._segment(3 + 2 * i, shoulder, elbow, start, joint)
		avatar._segment(4 + 2 * i, elbow, tip, joint, grip, twist * side)


## Rest-space finger pads on the three street cuts, the visitor's wider
## sleeves and the standard Boardwalk hand. The shopper's left fist curls
## round a handle even when the basket is stowed.
static func _fingers(look: int, side: float) -> Vector3:
	match look:
		Look.CREW: return Vector3(.264 * side, .775, -.002)
		Look.COURIER: return Vector3(.256 * side, .775, -.002)
		Look.MARKET: return Vector3(-.249, .808, .007) if side < 0 else Vector3(.258, .775, -.002)
		Look.VISITOR: return Vector3(.274 * side, .755, .002)
	return Vector3(.250 * side, .755, .002)


static func _grip_height(look: int, side: float) -> float:
	match look:
		Look.CREW, Look.COURIER: return .276
		Look.MARKET: return .272 if side < 0 else .276
		Look.LEA, Look.BARISTA, Look.RUNNER, Look.PHOTOGRAPHER: return .272
		Look.VISITOR: return .265
	return .267
