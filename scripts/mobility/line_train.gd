extends Node3D

## Ocean Line's three bodies and six bogies follow the actual beam. Its
## native panel, door and light controllers keep their original mesh refs.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Train := preload("res://locations/ocean_line/train.gd")
const SPACING := 10.05
const BEAM_OFFSET := Vector3.DOWN * .073

var model: Train
var _pivots: Dictionary[float, Node3D] = {}
var _proxy: MeshInstance3D
var _returning := false


func _ready() -> void:
	model = load("res://locations/ocean_line/train.tscn").instantiate()
	add_child(model)
	_proxy = model.find_child("Horizon", true, false)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part == _proxy:
			continue
		var z := snappedf(part.position.z, SPACING)
		if "Bogie" in String(part.name) or part.name.ends_with("Gangway"):
			z = part.position.z
		if not _pivots.has(z):
			var pivot := Node3D.new()
			pivot.position.z = z
			add_child(pivot)
			_pivots[z] = pivot
		part.visibility_parent = NodePath()
		part.reparent(_pivots[z])
		if part.has_meta(&"closed_z"):
			part.set_meta(&"closed_z", part.position.z)
		if not part.name.ends_with("Lights"):
			part.visibility_parent = part.get_path_to(_proxy)


func follow(actor: Actor) -> void:
	var track := actor.path
	# Keep the cab orientation on a return journey. Only the working
	# lights and destination display change ends.
	var axis := track.heading(actor.along, 2.8)
	transform = Transform3D(Basis.looking_at(axis), actor.at + BEAM_OFFSET)
	var inverse := transform.affine_inverse()
	var straight := true
	for z: float in _pivots:
		var s := actor.along - z
		var tangent := track.heading(s, 2.8 if is_equal_approx(z, snappedf(z, SPACING)) else .85)
		var pose := Transform3D(Basis.looking_at(tangent), track.sample(s) + BEAM_OFFSET)
		_pivots[z].transform = inverse * pose
		straight = straight and tangent.dot(axis) > .9995
	# The one-piece panoramic mesh must not cut across a bend.
	_proxy.visibility_range_begin = 104.0 if straight else 2000.0
	if _returning != (actor.direction < 0):
		_returning = actor.direction < 0
		model.set_reverse(_returning)
	var open := minf(actor.dwell, Actor.RAIL_DWELL - actor.dwell)
	model.set_doors(smoothstep(0.0, 1.0, open))
