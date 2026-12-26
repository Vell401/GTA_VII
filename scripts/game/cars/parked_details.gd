extends Node

## Stream only the near meshes. The original distant mesh, body and hull
## remain attached to the same car for the entire district visit.
const Car := preload("res://scripts/game/cars/car.gd")
const Poses := preload("res://scripts/mobility/parking_poses.gd")
const CELL := 96.0
const LOAD := 164.0
const RELEASE := 220.0
const SHIFT := 12.0
const UNLOAD_BATCH := 12

var _camera: Camera3D
var _cars: Array[Node3D] = []
var _poses: Poses
var _buckets: Dictionary[Vector2i, Array] = {}
var _keys: Array[Vector2i] = []
var _listed := PackedByteArray()
var _near: Dictionary[int, Car] = {}
var _eye := Vector3.INF
var _focus := Vector3.INF
var _release_due := false
var _retry := 0.0


func _init(parked: Array[Node3D], camera: Camera3D) -> void:
	name = "ParkedDetails"
	process_priority = 100
	_camera = camera
	for vehicle in parked:
		if vehicle is Car and vehicle._rig.proxy:
			var slot := _cars.size()
			_cars.append(vehicle)
			vehicle._rig.assembled.connect(_remember.bind(slot))
			if vehicle._rig.visuals:
				_remember(slot)
			else:
				_limit_proxy(vehicle._rig.proxy)
	_poses = Poses.new(_cars)
	_keys.resize(_cars.size())
	_listed.resize(_cars.size())
	set_process(not _cars.is_empty())


## At 1080p and a 62-degree camera, the distant body is about 1.5 pixels
## tall or less at the centre of the frame. Keep extra reach for long
## vehicles seen from above. Only an unassembled parking slot uses this.
static func _limit_proxy(proxy: MeshInstance3D) -> void:
	var size := proxy.mesh.get_aabb().size
	var reach := maxf(900., maxf(600. * size.y, 200. * maxf(size.x, size.z)))
	proxy.visibility_range_end = reach
	proxy.visibility_range_end_margin = reach * .08


func _remember(slot: int) -> void:
	# Driving, manual lamps and cargo can restore a body without a camera
	# move. The proxy now controls its children via the normal near switch.
	var car := _cars[slot] as Car
	car._rig.proxy.visibility_range_end = 0.
	car._rig.proxy.visibility_range_end_margin = 0.
	_near[slot] = car
	_release_due = true


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var owner_body := _camera.get_parent_node_3d() if is_instance_valid(_camera) else null
	var eye := camera.global_position
	var focus := owner_body.global_position if owner_body is CharacterBody3D and owner_body.is_inside_tree() else eye
	_retry -= delta
	update_at(eye, focus, false)


## Before the player's first camera update, the district supplies the home
## point explicitly. A camera cut must also have the full model this frame.
func update_at(camera: Vector3, focus: Vector3, immediate: bool) -> void:
	var changed := _poses.changed(_cars, Transform3D.IDENTITY)
	var moved := immediate or _eye.distance_squared_to(camera) > SHIFT * SHIFT \
			or _focus.distance_squared_to(focus) > SHIFT * SHIFT
	for slot: int in changed:
		_place(slot, camera, focus, moved)
	if moved:
		_eye = camera
		_focus = focus
		_load_at(camera)
		if camera != focus:
			_load_at(focus)
	# The player's car changes position every frame. Only rescan the nearby
	# set on a boundary crossing, a camera move or to retry pinned cars.
	if not moved and not _release_due and _retry > 0.0:
		return
	_release_due = false
	_retry = .5
	var released := 0
	for slot: int in _near.keys():
		var car := _near[slot]
		if not is_instance_valid(car) or not car.is_inside_tree():
			_near.erase(slot)
			continue
		var point := car.global_position
		if point.distance_squared_to(camera) <= RELEASE * RELEASE or point.distance_squared_to(focus) <= RELEASE * RELEASE:
			continue
		if not immediate and released >= UNLOAD_BATCH:
			_release_due = true
			break
		if car.release_parked_details():
			_limit_proxy(car._rig.proxy)
			_near.erase(slot)
			released += 1


func _place(slot: int, camera: Vector3, focus: Vector3, scanning: bool) -> void:
	var car := _cars[slot] as Car if is_instance_valid(_cars[slot]) else null
	var active := car and car.is_inside_tree()
	var point := car.global_position if active else Vector3.ZERO
	var key := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
	if _listed[slot] and (not active or key != _keys[slot]):
		var old := _keys[slot]
		_buckets[old].erase(slot)
		if _buckets[old].is_empty():
			_buckets.erase(old)
		_listed[slot] = 0
	if not active:
		_near.erase(slot)
		return
	if not _listed[slot]:
		_keys[slot] = key
		_listed[slot] = 1
		_buckets.get_or_add(key, []).append(slot)
		if car._rig.visuals:
			_near[slot] = car
	if not scanning:
		var distance := minf(point.distance_squared_to(camera), point.distance_squared_to(focus))
		if distance <= LOAD * LOAD:
			car._rig.restore()
		elif distance > RELEASE * RELEASE and car.freeze and car._rig.visuals:
			_release_due = true


func _load_at(at: Vector3) -> void:
	for x in range(floori((at.x - LOAD) / CELL), floori((at.x + LOAD) / CELL) + 1):
		for z in range(floori((at.z - LOAD) / CELL), floori((at.z + LOAD) / CELL) + 1):
			for slot: int in _buckets.get(Vector2i(x, z), []):
				if not is_instance_valid(_cars[slot]):
					continue
				var car := _cars[slot] as Car
				if car.global_position.distance_squared_to(at) <= LOAD * LOAD:
					car._rig.restore()
