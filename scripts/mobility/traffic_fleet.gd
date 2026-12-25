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
	# Slots belong to the batch. A different actor can inherit a slot on
	# any frame, so compare paint against the slot, not the previous actor.
	var _data := PackedColorArray()
	var _repeat_data := PackedByteArray()
	var _boxes: Array[AABB] = []

	func _init(parent: Node3D, title: String, geometry: Mesh, count: int,
			finish: Material = null, lod_bias := 1.0) -> void:
		_local = geometry.get_aabb()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.mesh = geometry
		mesh.instance_count = count
		_data.resize(count)
		_data.fill(Color.TRANSPARENT)
		_repeat_data.resize(count)
		_boxes.resize(count)
		mesh.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.name = title
		node.multimesh = mesh
		node.lod_bias = lod_bias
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
		_boxes[used] = box
		mesh.set_instance_transform(used, pose)
		_append(box, data)

	func _append(box: AABB, data: Color) -> void:
		_bounds = box if used == 0 else _bounds.merge(box)
		var changed := _data[used] != data
		if changed or _repeat_data[used]:
			mesh.set_instance_custom_data(used, data)
			_data[used] = data
			_repeat_data[used] = int(changed)
		used += 1

	func retain(data: Color, count: int) -> void:
		# A stationary vehicle can still switch its brake lights and must
		# still contribute to culling bounds when its neighbours move.
		for i in count:
			_append(_boxes[used], data)

	func move(slot: int, pose: Transform3D) -> void:
		# A later slot can force a refit while this one is still inside
		# the previous, wider envelope. Retain all poses until the next fill.
		_bounds = _bounds.merge(pose * _local)
		if not mesh.custom_aabb.encloses(_bounds):
			mesh.custom_aabb = _bounds.grow(1.0)
		mesh.set_instance_transform(slot, pose)

	func finish() -> void:
		# Cover the new positions before exposing newly filled slots. Leave
		# space for motion near a wall or the edge of an occlusion tile.
		var changed := mesh.visible_instance_count != used
		if used and (changed or not mesh.custom_aabb.encloses(_bounds)):
			mesh.custom_aabb = _bounds.grow(1.0)
		if changed:
			# With motion vectors the renderer can discard the hidden tail
			# when it swaps buffers. Resend even unchanged colours on return.
			for i in range(used, mesh.visible_instance_count):
				_data[i] = Color.TRANSPARENT
			mesh.visible_instance_count = used
		used = 0


class Model:
	var body: Batch
	var wheels: Batch
	var distant: Batch
	var bodies: Array[Batch] = []
	var mounts: PackedVector3Array

	func _init(parent: Node3D, id: String, count: int, finish: Material) -> void:
		var spec := Catalog.model(id)
		if spec.is_empty():
			return
		mounts = spec.wheel_positions
		body = Batch.new(parent, id + "_Body", spec.body, count)
		wheels = Batch.new(parent, id + "_Wheels", spec.wheel, count * mounts.size())
		# Keep the catalogue's shared mesh and its parked material untouched.
		# Thin window posts and low coupe roofs can lose a row of glass
		# to automatic simplification on the very first proxy frame.
		var bias := 2.0 if id in ["surfside", "arcflash", "fulmar"] else 1.0
		distant = Batch.new(parent, id + "_Distant", spec.distant, count, finish, bias)
		bodies.assign([body, distant])


## Consecutive solved poses belong to an actor. A slot may be reassigned
## between ticks whenever a vehicle is admitted, retired or changes LOD.
class Sample:
	var model: Model
	var batch: Batch
	var slot: int
	var wheel: int
	var before := Transform3D.IDENTITY
	var after := Transform3D.IDENTITY
	var start_metres := 0.0
	var end_metres := 0.0
	var start_along := 0.0
	var end_along := 0.0
	var start_steer := 0.0
	var end_steer := 0.0
	var steered := false
	var was_steered := false
	var radius := 0.0
	var speed := 0.0
	var tick := -1
	var continuous := false
	var settled := false
	var confirmed := false
	var facing := Vector3.ZERO

	func reset() -> void:
		tick = -1
		continuous = false
		steered = false
		settled = false

	func capture(actor: Actor, delta: float, frame: int) -> void:
		# An interpolated car still needs one final fill at its solved
		# position when it stops. Only then can that pose be retained.
		if settled and actor.at == after.origin and actor.forward == facing \
				and actor.metres == end_metres and actor.along == end_along:
			tick = frame
			speed = actor.speed
			return
		settled = false
		facing = actor.forward
		before = after
		after = Transform3D(Basis.looking_at(actor.forward), actor.at)
		start_metres = end_metres
		end_metres = actor.metres
		start_along = end_along
		end_along = actor.along
		start_steer = end_steer
		was_steered = steered
		steered = false
		# A collision correction or teleport is not rolling travel.
		var distance := before.origin.distance_to(after.origin)
		continuous = tick >= 0 and frame == tick + 1 and end_metres >= start_metres \
				and distance < .04 + maxf(actor.speed, speed) * delta * 1.15 \
				and absf(distance - (end_metres - start_metres)) < .003 \
				and before.basis.z.dot(after.basis.z) > .98 and before != after
		speed = actor.speed
		tick = frame

	static func _steer(actor: Actor, along: float, forward: Vector3) -> float:
		var ahead := actor.path.heading(along + 2.5, 1.0)
		return clampf(forward.signed_angle_to(ahead, Vector3.UP), -.55, .55)

	func bind(actor: Actor, group: Model, slots: Batch) -> void:
		if settled and batch == slots and slot == slots.used:
			return
		settled = false
		model = group
		batch = slots
		slot = slots.used
		wheel = group.wheels.used if actor.detailed else -1
		if wheel >= 0 and not steered:
			if continuous and not was_steered:
				start_steer = _steer(actor, start_along, -before.basis.z)
			end_steer = _steer(actor, end_along, actor.forward)
			steered = true

	func write(weight: float, filling := false, data := Color()) -> void:
		# Motion vectors use two buffers. Before leaving a slot untouched
		# give both the resting transform, just as for brake light changes.
		# Otherwise a neighbour waking up can resurrect an earlier pose.
		if settled and confirmed:
			batch.retain(data, 1)
			if wheel >= 0:
				model.wheels.retain(data, model.mounts.size())
			return
		confirmed = settled
		settled = not continuous
		var pose := before.interpolate_with(after, weight) if continuous else after
		if filling:
			batch.put(pose, data)
		else:
			batch.move(slot, pose)
		if wheel < 0:
			return
		var steer := lerpf(start_steer, end_steer, weight) if continuous else end_steer
		var travel := lerpf(start_metres, end_metres, weight) if continuous else end_metres
		var roll := Basis(Vector3.RIGHT, -travel / radius)
		var front := Basis(Vector3.UP, steer) * roll
		for i in model.mounts.size():
			var mount := model.mounts[i]
			var tyre := pose * Transform3D(front if mount.z < 0 else roll, mount)
			if filling:
				model.wheels.put(tyre, data)
			else:
				model.wheels.move(wheel + i, tyre)


var pending := false
var _samples: Dictionary[Actor, Sample] = {}
var _moving: Array[Sample] = []
var _moving_count := 0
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
	var sample := Sample.new()
	sample.radius = actor.model.radius
	_samples[actor] = sample


## Reserve all slots before allocating the shared meshes. Their visible
## counts stay at zero until the camera approaches an active vehicle.
func prepare() -> void:
	_moving.resize(_samples.size())
	for id: String in _capacity:
		if not _models.has(id):
			_models[id] = Model.new(self, id, _capacity[id], _distant_finish)


func retire(actor: Actor) -> void:
	_samples[actor].reset()
	var group := _models[actor.id]
	if group.body:
		var batch := group.body if actor.detailed else group.distant
		batch.remove(actor)
	actor.brake_light_left = 0.0


func draw(actor: Actor, dist_sq: float, delta: float, frame := -1) -> void:
	var sample := _samples[actor]
	var group := sample.model
	if not group:
		if not _models.has(actor.id):
			prepare()
		group = _models[actor.id]
	if not group.body:
		return
	if frame >= 0:
		sample.capture(actor, delta, frame)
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
	if not actor.presented and frame < 0:
		sample.reset()
	actor.detailed = detailed
	var batch := group.body if detailed else group.distant
	batch.actors.append(actor)


func reset_samples() -> void:
	for actor in _samples:
		_samples[actor].reset()
	_moving_count = 0


func present(fraction: float, changed := false) -> void:
	if pending or changed:
		finish(fraction)
	else:
		for i in _moving_count:
			_moving[i].write(fraction)


func finish(fraction := -1.0) -> void:
	pending = false
	_moving_count = 0
	for id in _models:
		var group := _models[id]
		if not group.body:
			continue
		for batch in group.bodies:
			for actor in batch.actors:
				var data := _paint[actor]
				data.a = .75 if actor.brake_light_left > 0 else .65
				var sample := _samples[actor]
				if fraction < 0.0 or sample.tick < 0:
					sample.capture(actor, 0.0, -1)
				sample.bind(actor, group, batch)
				sample.write(fraction, true, data)
				if sample.continuous:
					_moving[_moving_count] = sample
					_moving_count += 1
			batch.finish()
		group.wheels.finish()
