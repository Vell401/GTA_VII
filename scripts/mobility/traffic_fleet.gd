extends Node3D

## Three shared draw calls per road model (body, wheels, distant proxy).
## The library shaders use instance RGB for enamel and A for driver/brake state.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const Catalog := preload("res://scripts/vehicles/vehicle_catalog.gd")
const DISTANT_SHADER := preload("res://scripts/mobility/traffic_distant.gdshader")
const BRAKE_HOLD := .18
const PAINTS := [
	Color("#eeeae0"), Color("#cdd2d3"), Color("#959c9f"), Color("#454d56"),
	Color("#23282e"), Color("#254460"), Color("#55786e"), Color("#883541"),
	Color("#b59b80"), Color("#a24e35"),
]

class Batch:
	var mesh := MultiMesh.new()
	var actors: Array[Actor] = []
	var used := 0
	var _local: AABB
	var _bounds: AABB

	func _init(parent: Node3D, title: String, geometry: Mesh, count: int, finish: Material = null) -> void:
		_local = geometry.get_aabb()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.mesh = geometry
		mesh.instance_count = count
		mesh.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.name = title
		node.multimesh = mesh
		node.material_override = finish
		parent.add_child(node)

	func remove(actor: Actor) -> void:
		# Keep a dense buffer without shifting every subsequent car into
		# somebody else's motion-vector history when one changes LOD.
		var index := actors.find(actor)
		actors[index] = actors[-1]
		actors.pop_back()

	func put(pose: Transform3D, data: Color) -> void:
		var box := pose * _local
		_bounds = box if used == 0 else _bounds.merge(box)
		mesh.set_instance_transform(used, pose)
		mesh.set_instance_custom_data(used, data)
		used += 1

	func finish() -> void:
		# Cover the new positions before exposing newly filled slots. Leave
		# space for motion near a wall or the edge of an occlusion tile.
		var changed := mesh.visible_instance_count != used
		if used and (changed or not mesh.custom_aabb.encloses(_bounds)):
			mesh.custom_aabb = _bounds.grow(1.0)
		if changed:
			mesh.visible_instance_count = used
		used = 0


class Model:
	var body: Batch
	var wheels: Batch
	var distant: Batch
	var mounts: PackedVector3Array

	func _init(parent: Node3D, id: String, count: int, finish: Material) -> void:
		var spec := Catalog.model(id)
		if spec.is_empty():
			return
		mounts = spec.wheel_positions
		body = Batch.new(parent, id + "_Body", spec.body, count)
		wheels = Batch.new(parent, id + "_Wheels", spec.wheel, count * mounts.size())
		# Keep the catalogue's shared mesh and its parked material untouched.
		distant = Batch.new(parent, id + "_Distant", spec.distant, count, finish)


var _models: Dictionary[String, Model] = {}
var _capacity := {}
var _paint: Dictionary[Actor, Color] = {}
var _distant_finish := ShaderMaterial.new()


func _init() -> void:
	_distant_finish.shader = DISTANT_SHADER


func reserve(actor: Actor) -> void:
	_capacity[actor.id] = _capacity.get(actor.id, 0) + 1
	# Keep the model's original finish in the mix, and all service liveries.
	var paint: Color = actor.model.paint
	if actor.model.category not in ["taxi", "transit"]:
		var choice := hash([actor.variant_key, "paint"]) % (PAINTS.size() + 2)
		if choice < PAINTS.size():
			paint = PAINTS[choice]
	_paint[actor] = paint.srgb_to_linear()


## Reserve all slots before allocating the shared meshes. Their visible
## counts stay at zero until the camera approaches an active vehicle.
func prepare() -> void:
	for id: String in _capacity:
		if not _models.has(id):
			_models[id] = Model.new(self, id, _capacity[id], _distant_finish)


func retire(actor: Actor) -> void:
	var group := _models[actor.id]
	if group.body:
		var batch := group.body if actor.detailed else group.distant
		batch.remove(actor)
	actor.brake_light_left = 0.0


func draw(actor: Actor, dist_sq: float, delta: float) -> void:
	if not _models.has(actor.id):
		prepare()
	var group := _models[actor.id]
	if not group.body:
		return
	# Braking can pulse every other physics step in a slow queue. Light
	# immediately and debounce only the release, independent of the model.
	actor.brake_light_left = BRAKE_HOLD if actor.braking else maxf(0.0, actor.brake_light_left - delta)
	var lengths := Catalog.TRAFFIC_DETAIL_LENGTHS + (1.0 if actor.detailed else 0.0)
	var threshold := 2.0 * actor.half_length * lengths
	var detailed := dist_sq < threshold * threshold
	if actor.presented and actor.detailed == detailed:
		return
	if actor.presented:
		var old := group.body if actor.detailed else group.distant
		old.remove(actor)
	actor.detailed = detailed
	var batch := group.body if detailed else group.distant
	batch.actors.append(actor)


func _wheels(group: Model, actor: Actor, pose: Transform3D, data: Color) -> void:
	var ahead := actor.path.heading(actor.along + 2.5, 1.0)
	var steering := clampf(actor.forward.signed_angle_to(ahead, Vector3.UP), -.55, .55)
	var roll := actor.wheel_roll()
	for mount in group.mounts:
		var axle := Basis(Vector3.UP, steering) * roll if mount.z < 0 else roll
		group.wheels.put(pose * Transform3D(axle, mount), data)


func finish() -> void:
	for id in _models:
		var group := _models[id]
		if not group.body:
			continue
		for batch: Batch in [group.body, group.distant]:
			for actor in batch.actors:
				var pose := Transform3D(Basis.looking_at(actor.forward), actor.at)
				var data := _paint[actor]
				data.a = .75 if actor.brake_light_left > 0 else .65
				batch.put(pose, data)
				if actor.detailed:
					_wheels(group, actor, pose, data)
			batch.finish()
		group.wheels.finish()
