extends RefCounted

## In a large live district most parked bodies stay frozen for the whole
## trip. Refresh their traffic footprints when their actual pose changes.
## Generic drivers without notifications still need a sample every tick.
const POSE := &"parking_pose_changed"
var _pending: Dictionary[int, bool] = {}
var _poll: Array[int] = []
var _parents: Dictionary[Node3D, Transform3D] = {}
var _reparented := true
var _inverse := Transform3D.IDENTITY


func _init(cars: Array[Node3D]) -> void:
	var linked := {}
	for i in cars.size():
		var car := cars[i]
		if not is_instance_valid(car) or not car.has_signal(POSE) or linked.has(car):
			_poll.append(i)
			continue
		linked[car] = true
		car.set_notify_local_transform(true)
		car.connect(POSE, _dirty.bind(i))


func _dirty(parent_changed: bool, slot: int) -> void:
	_pending[slot] = true
	if parent_changed:
		_reparented = true


func changed(cars: Array[Node3D], inverse: Transform3D) -> Array:
	if cars.is_empty():
		return []
	var all := _reparented or inverse != _inverse
	_inverse = inverse
	# A parent can move just before the traffic update, while the
	# children's global transform notifications are still queued.
	if _reparented:
		_reparented = false
		_parents.clear()
		for car in cars:
			if not is_instance_valid(car) or not car.is_inside_tree():
				continue
			var parent := car.get_parent_node_3d()
			if parent:
				_parents[parent] = parent.global_transform
	else:
		for parent: Node3D in _parents:
			if not is_instance_valid(parent) or not parent.is_inside_tree():
				_reparented = true
				all = true
				break
			if _parents[parent] != parent.global_transform:
				_parents[parent] = parent.global_transform
				all = true
	if all:
		_pending.clear()
		return range(cars.size())
	if _pending.is_empty():
		return _poll
	var slots := _pending.keys()
	_pending.clear()
	slots.append_array(_poll)
	return slots
