extends Node3D

## Three shared draw calls per road model (body, wheels, distant proxy).
## The library shaders use instance RGB for enamel and A for driver/brake state.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Catalog := preload("res://scripts/vehicles/vehicle_catalog.gd")
const PAINTS := [
	Color("#eeeae0"), Color("#cdd2d3"), Color("#959c9f"), Color("#454d56"),
	Color("#23282e"), Color("#254460"), Color("#55786e"), Color("#883541"),
	Color("#b59b80"), Color("#a24e35"),
]

class Batch:
	var mesh := MultiMesh.new()
	var used := 0

	func _init(parent: Node3D, title: String, geometry: Mesh, count: int) -> void:
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.mesh = geometry
		mesh.instance_count = count
		mesh.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.name = title
		node.multimesh = mesh
		parent.add_child(node)

	func put(pose: Transform3D, data: Color) -> void:
		mesh.set_instance_transform(used, pose)
		mesh.set_instance_custom_data(used, data)
		used += 1


class Model:
	var body: Batch
	var wheels: Batch
	var distant: Batch
	var mounts: PackedVector3Array

	func _init(parent: Node3D, id: String, count: int) -> void:
		var spec := Catalog.model(id)
		if spec.is_empty():
			return
		mounts = spec.wheel_positions
		body = Batch.new(parent, id + "_Body", spec.body, count)
		wheels = Batch.new(parent, id + "_Wheels", spec.wheel, count * mounts.size())
		distant = Batch.new(parent, id + "_Distant", spec.distant, count)


var _models: Dictionary[String, Model] = {}
var _capacity := {}
var _paint: Dictionary[Actor, Color] = {}


func reserve(actor: Actor) -> void:
	_capacity[actor.id] = _capacity.get(actor.id, 0) + 1
	# Keep the model's original finish in the mix, and all service liveries.
	var paint: Color = actor.model.paint
	if actor.model.category not in ["taxi", "transit"]:
		var choice := hash([actor.variant_key, "paint"]) % (PAINTS.size() + 2)
		if choice < PAINTS.size():
			paint = PAINTS[choice]
	_paint[actor] = paint.srgb_to_linear()


func draw(actor: Actor, dist_sq: float) -> void:
	if not _models.has(actor.id):
		_models[actor.id] = Model.new(self, actor.id, _capacity[actor.id])
	var group := _models[actor.id]
	if not group.body:
		return
	var pose := Transform3D(Basis.looking_at(actor.forward), actor.at)
	var data := _paint[actor]
	data.a = .75 if actor.braking else .65
	var threshold := actor.half_length * (22.0 if actor.detailed else 20.0)
	actor.detailed = dist_sq < threshold * threshold
	if not actor.detailed:
		group.distant.put(pose, data)
		return
	group.body.put(pose, data)
	var ahead := actor.path.heading(actor.along + 2.5, 1.0)
	var steering := clampf(actor.forward.signed_angle_to(ahead, Vector3.UP), -.55, .55)
	var roll := actor.wheel_roll()
	for mount in group.mounts:
		var axle := Basis(Vector3.UP, steering) * roll if mount.z < 0 else roll
		group.wheels.put(pose * Transform3D(axle, mount), data)


func finish() -> void:
	for group: Model in _models.values():
		if group.body:
			for batch: Batch in [group.body, group.wheels, group.distant]:
				batch.mesh.visible_instance_count = batch.used
				batch.used = 0
