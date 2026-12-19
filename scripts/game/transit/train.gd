extends "res://scripts/game/transit/carrier.gd"

const OceanLine := preload("res://locations/ocean_line/train.tscn")
const STOPS := [0.0, 360.0, 820.0]
const CAR_SPACING := 10.05
## The Cabrillo guideway is 4.26 m from its origin, with the platform at 7.47.
const TRACK_HEIGHT := 6.70
const PLATFORM_HEIGHT := 7.47 - TRACK_HEIGHT
const MAX_SPEED := 24.0
const POWER := 2.2
const SERVICE_BRAKE := 2.7
const DWELL := 3.8

var distance := 0.0
var door_travel := 1.0
var _origin := Vector3.ZERO
var _speed := 0.0
var _dwell := 0.0
var _reverse := false:
	set(value):
		if value != _reverse:
			_reverse = value
			model.set_reverse(value)
var _doors: Array[MeshInstance3D] = []
var _panels: Array[CollisionShape3D] = []


func configure(model_id: String) -> void:
	assert(model_id == "ocean_line_train")
	sound = TransitAudio.new(self, "rail", model_id)
	sound.track(STOPS, CAR_SPACING)
	model = OceanLine.instantiate()
	add_child(model)
	for z: float in [-CAR_SPACING, 0.0, CAR_SPACING]:
		_box(Vector3(0, 0.54, z), Vector3(2.76, 0.85, 9.67))
		_box(Vector3(0, 3.37, z), Vector3(2.78, 0.47, 9.50))
		for end: int in [-1, 1]:
			# The two driving ends have a cab partition and three seats per
			# side. At a gangway the row extends to five seats.
			var cab := z * end > 0.0
			if cab:
				_box(Vector3(0, 2.04, z + end * 3.86), Vector3(2.56, 2.15, 1.68))
			else:
				_box(Vector3(0, 2.04, z + end * 4.67), Vector3(2.64, 2.15, .20))
			var row_center := 2.156 if cab else 2.785
			var row_length := 1.55 if cab else 2.55
			for side: int in [-1, 1]:
				_box(Vector3(side * 1.37, 2.05, z + end * 2.86), Vector3(0.16, 2.23, 3.90))
				_box(Vector3(side * .95, 1.21, z + end * row_center), Vector3(.66, .49, row_length))


func _ready() -> void:
	# Match the imported sliding panels, including their short outward travel.
	for child in model.get_children():
		if child is MeshInstance3D and child.has_meta("closed_z"):
			_doors.append(child)
			_panels.append(_box(Vector3.ZERO, child.get_aabb().size))
	_set_doors(1.0)


func camera_info() -> Dictionary:
	var eye := Vector3(-0.43, 2.34, -13.91)
	if _reverse:
		eye = Vector3(0.43, 2.34, 13.91)
	var nearest := INF
	for station: float in STOPS:
		nearest = minf(nearest, absf(distance - station))
	var open_line := smoothstep(25.0, 68.0, nearest)
	return {"eye": eye, "target": Vector3(-4.25, 2.31 + open_line, 0), "distance": 28.0,
			"height": lerpf(3.4, 8.7, open_line), "reverse": _reverse}


func access_points() -> Array[Vector3]:
	var offset := CAR_SPACING if _reverse else -CAR_SPACING
	return [Vector3(2.54, PLATFORM_HEIGHT, 0), Vector3(2.54, PLATFORM_HEIGHT, offset),
			Vector3(2.54, PLATFORM_HEIGHT, -offset)]


func can_exit() -> bool:
	return is_zero_approx(_speed) and door_travel > 0.96 and distance in STOPS


func reset_at(pose: Transform3D) -> void:
	super.reset_at(pose)
	distance = 0.0
	_reverse = false
	_dwell = 0.0
	_set_doors(1.0)


func _stop() -> void:
	super._stop()
	_speed = 0.0


func drive(controls: Dictionary, delta: float) -> void:
	if not driven or delta <= 0.0:
		return
	var throttle: float = controls.get("throttle", 0.0)
	var brake: bool = controls.get("brake", false)
	sound.mix_rail(delta, _speed / MAX_SPEED, distance, _reverse)
	if is_zero_approx(_speed):
		if (distance == STOPS.front() and throttle < 0.0) or (distance == STOPS.back() and throttle > 0.0):
			throttle = 0.0
		if distance in STOPS:
			_dwell = maxf(0.0, _dwell - delta)
			if _dwell > 0.0 or brake or is_zero_approx(throttle):
				if door_travel < 1.0:
					if is_zero_approx(door_travel):
						sound.event("doors_open", -13)
					_set_doors(minf(1.0, door_travel + delta))
				return
			if door_travel > 0.0:
				if door_travel == 1.0:
					sound.event("doors_close", -14)
				_set_doors(maxf(0.0, door_travel - delta))
				return
		if brake or is_zero_approx(throttle):
			return
		_reverse = throttle < 0.0
		_origin = global_position + global_basis.z * distance

	var direction := -1.0 if _reverse else 1.0
	var station := _next_station()
	var remaining := absf(station - distance)
	# v² = 2 a s. Leave half a tick for the final approach to the platform.
	var approach := maxf(0.0, sqrt(2.0 * SERVICE_BRAKE * remaining) - SERVICE_BRAKE * delta * 0.5)
	if brake or throttle * direction < 0.0:
		_speed = move_toward(_speed, 0.0, delta * SERVICE_BRAKE * 1.45)
	elif is_zero_approx(throttle):
		_speed = move_toward(_speed, 0.0, delta * 0.23)
	else:
		_speed = move_toward(_speed, MAX_SPEED * absf(throttle), delta * POWER)
	_speed = minf(_speed, approach)
	var step := minf(remaining, _speed * delta)
	if remaining - step < 0.012:
		step = remaining
	velocity = -global_basis.z * (_speed * direction)
	var next := _origin - global_basis.z * (distance + direction * step)
	var contact := move_and_collide(next - global_position, false, 0.001)
	if contact:
		distance = (_origin - global_position).dot(global_basis.z)
		_stop()
		return
	distance += direction * step
	if step >= remaining:
		distance = station
		sound.event("release", -20)
		_stop()
		_dwell = DWELL


func _next_station() -> float:
	var destination: float = STOPS.front() if _reverse else STOPS.back()
	for station: float in STOPS:
		if _reverse and station < distance:
			destination = maxf(station, destination)
		if not _reverse and station > distance:
			destination = minf(station, destination)
	return destination


func _set_doors(amount: float) -> void:
	door_travel = amount
	model.set_doors(smoothstep(0.0, 1.0, amount), 1)
	for index in _doors.size():
		var door := _doors[index]
		_panels[index].position = door.transform * door.get_aabb().get_center()
