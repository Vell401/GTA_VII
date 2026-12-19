extends "res://scripts/game/transit/carrier.gd"

const Vessels := preload("res://scripts/vessels/vessel_library.gd")
const Wake := preload("res://scripts/game/transit/wake.gd")
const PIER_HEIGHT := 0.62
const EXTRA_VESSELS := {
	"harbor_launch": {"title": "Портовый катер", "category": "Катера",
			"bounds": [[-3.06, -1.18, -10.0], [3.06, 6.47, 10.40]],
			"path": "res://locations/harbor_fleet/harbor_launch.tscn"},
	"bay_ferry": {"title": "Паром залива", "category": "Паромы",
			"bounds": [[-5.0, -2.24, -17.5], [5.0, 9.10, 17.815]],
			"path": "res://locations/harbor_fleet/bay_ferry.tscn"},
	"madrigal": {"title": "Контейнеровоз Madrigal", "category": "Контейнеровозы",
			"bounds": [[-9.8, -2.764, -63.0], [9.8, 27.123, 64.134]],
			"path": "res://locations/harbor_fleet/madrigal.tscn"},
	"juniper_sound": {"title": "Контейнеровоз Juniper Sound", "category": "Контейнеровозы",
			"bounds": [[-9.8, -2.764, -63.0], [9.8, 27.123, 64.134]],
			"path": "res://locations/harbor_fleet/juniper_sound.tscn"},
}

## Metres, seconds and degrees. The sloop uses its auxiliary motor in the bay.
const HULLS := {
	"brisa_runabout": {"speed": 23.0, "thrust": 5.2, "turn": 46.0, "heel": 13.0,
			"eye": Vector3(0.43, 1.09, 0.19), "distance": 11.5, "height": 3.5},
	"palisade_rib": {"speed": 29.0, "thrust": 6.6, "turn": 51.0, "heel": 16.0,
			"eye": Vector3(0.41, 1.68, 0.58), "distance": 13.0, "height": 4.4},
	"kelp_sound": {"speed": 13.5, "thrust": 3.1, "turn": 34.0, "heel": 8.0,
			"eye": Vector3(0.53, 1.93, -1.11), "distance": 15.0, "height": 5.8},
	"isla_twin": {"speed": 14.0, "thrust": 2.4, "turn": 26.0, "heel": 4.0,
			"eye": Vector3(1.08, 3.03, -1.26), "distance": 22.0, "height": 7.7},
	"lucerna_flybridge": {"speed": 17.0, "thrust": 2.7, "turn": 23.0, "heel": 5.5,
			"eye": Vector3(0.24, 5.47, -1.05), "distance": 26.0, "height": 10.2},
	"serein_sloop": {"speed": 9.0, "thrust": 1.7, "turn": 22.0, "heel": 6.0,
			"eye": Vector3(-1.04, 2.30, 6.19), "distance": 25.0, "height": 8.8},
	"harbor_launch": {"speed": 15.0, "thrust": 2.4, "turn": 19.5, "heel": 5.2,
			"eye": Vector3(0.42, 4.33, -5.46), "distance": 26.0, "height": 9.2},
	"bay_ferry": {"speed": 16.0, "thrust": 1.52, "turn": 12.5, "heel": 3.2,
			"eye": Vector3(0.65, 7.16, -8.97), "distance": 45.0, "height": 14.0},
	"madrigal": {"speed": 12.4, "thrust": 0.61, "turn": 4.2, "heel": 2.8,
			"eye": Vector3(1.87, 24.62, 36.31), "distance": 145.0, "height": 52.0},
	"juniper_sound": {"speed": 11.6, "thrust": 0.56, "turn": 3.8, "heel": 2.5,
			"eye": Vector3(1.87, 24.62, 36.31), "distance": 145.0, "height": 52.0},
}

var _hull: Dictionary
var _points: Array[Vector3] = []
var _turn_rate := 0.0
var _wave_phase := 0.0
var _wake: Wake


func configure(model_id: String) -> void:
	_hull = HULLS[model_id]
	var entry: Dictionary = Vessels.MODELS.get(model_id, EXTRA_VESSELS.get(model_id))
	if model_id in EXTRA_VESSELS:
		model = (load(entry.path) as PackedScene).instantiate()
		add_child(model)
		_fleet_boxes(model_id)
	else:
		_load_model(entry.path, "VesselCollision")
	var beam := maxf(-entry.bounds[0][0], entry.bounds[1][0])
	var aft: float = entry.bounds[1][2]
	for side in [1, -1]:
		for offset in [0.0, aft * 0.54, -aft * 0.45]:
			_points.append(Vector3(side * (beam + 1.08), PIER_HEIGHT, offset))
	if model_id == "serein_sloop":
		_box(Vector3(0, 11.0, -1.1), Vector3(0.26, 19.2, 0.35))
	_wake = Wake.new()
	add_child(_wake)
	_wake.configure(beam, aft)
	sound = TransitAudio.new(self, "marine", model_id)


func _ready() -> void:
	# The procedural fleet builds its parts when the scene enters the tree.
	for body: StaticBody3D in model.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = collision_layer
		body.collision_mask = collision_mask


func _fleet_boxes(id: String) -> void:
	match id:
		"harbor_launch":
			_box(Vector3(0, 0.51, 2.65), Vector3(5.95, 3.04, 14.65))
			_box(Vector3(0, 0.61, -6.0), Vector3(3.88, 2.95, 3.1))
			_box(Vector3(0, 0.75, -8.66), Vector3(1.70, 2.84, 2.28))
			_box(Vector3(0, 2.75, -0.76), Vector3(4.41, 1.36, 11.46))
			_box(Vector3(0, 4.12, -3.08), Vector3(3.77, 1.28, 4.58))
		"bay_ferry":
			for side in [-1, 1]:
				_box(Vector3(side * 3.48, 0.43, 1.46), Vector3(3.04, 4.75, 30.3))
				_box(Vector3(side * 3.48, 0.42, -15.36), Vector3(1.54, 4.4, 3.98))
			_box(Vector3(0, 4.08, 0.65), Vector3(9.50, 3.1, 26.3))
			_box(Vector3(0, 6.95, -1.6), Vector3(7.25, 2.42, 14.4))
		_:
			_box(Vector3(0, 1.53, 5), Vector3(19.6, 8.34, 79))
			_box(Vector3(0, 1.59, 54), Vector3(15.6, 8.42, 18.7))
			_box(Vector3(0, 1.71, -40), Vector3(16.6, 8.38, 12))
			_box(Vector3(0, 1.95, -51), Vector3(11.9, 8.5, 10))
			_box(Vector3(0, 2.60, -59.3), Vector3(4.68, 8.14, 6.5))
			_box(Vector3(0, 11.0, -2.0), Vector3(14.86, 10.44, 74.16))
			_box(Vector3(0, 12.93, 42), Vector3(15.7, 14.33, 15.6))
			_box(Vector3(0, 18.3, 39.5), Vector3(18.9, 3.1, 8.6))
			_box(Vector3(0, 23.4, 38.5), Vector3(0.4, 7.3, 1.0))


func camera_info() -> Dictionary:
	return {"eye": model.transform * _hull.eye, "target": Vector3(0, _hull.height * 0.29, 0),
			"distance": _hull.distance, "height": _hull.height}


func access_points() -> Array[Vector3]:
	return _points


func can_exit() -> bool:
	if speed_kmh() > 1.8:
		return false
	# Don't disembark in open water. The player still checks capsule clearance.
	var space := get_world_3d().direct_space_state
	for point in _points:
		var foot := to_global(point)
		var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.5, foot - Vector3.UP * 0.55, 1)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y > 0.9:
			return true
	return false


func _stop() -> void:
	super._stop()
	_turn_rate = 0.0
	model.transform = Transform3D.IDENTITY
	_wake.clear()


func drive(controls: Dictionary, delta: float) -> void:
	if not driven or delta <= 0.0:
		return
	var throttle: float = controls.get("throttle", 0.0)
	var rudder: float = controls.get("steer", 0.0)
	var brake: bool = controls.get("brake", false)
	var top: float = _hull.speed
	var thrust: float = _hull.thrust
	var speed := velocity.dot(-basis.z)
	var flow := clampf(speed / (top * 0.30), -1.0, 1.0)
	var rate := -deg_to_rad(_hull.turn) * rudder * flow
	_turn_rate = lerpf(_turn_rate, rate, 1.0 - exp(-delta * (2.1 + thrust * 0.35)))
	if absf(_turn_rate) > 0.0001:
		var turned := global_transform.rotated_local(Vector3.UP, _turn_rate * delta)
		# The stern can sweep into a piling even with no forward motion.
		if not test_move(turned, Vector3.ZERO, null, 0.003, true):
			global_transform = turned

	# Keep momentum in world space through turns. The keel arrests lateral
	# slip faster than forward motion, with more drift on the heavier boats.
	var side := velocity.dot(basis.x) * exp(-delta * (1.45 + thrust * 0.45))
	speed = velocity.dot(-basis.z)
	if brake:
		speed = move_toward(speed, 0.0, thrust * 1.7 * delta)
	else:
		var resistance := thrust * pow(speed / top, 2.0) + minf(0.17, thrust * 0.09)
		speed = move_toward(speed, 0.0, resistance * delta)
		speed = clampf(speed + throttle * thrust * delta, -top * 0.24, top)
	velocity = -basis.z * speed + basis.x * side
	var collision := move_and_collide(velocity * delta, false, 0.004)
	if collision:
		var normal := collision.get_normal()
		sound.bump(absf(velocity.dot(normal)))
		normal.y = 0.0
		velocity = velocity.slide(normal.normalized()) * 0.62 if normal.length_squared() > 0.01 else Vector3.ZERO
		_turn_rate *= 0.35
	_update_trim(delta, top)
	sound.mix_marine(delta, velocity.length() / top, 0.0 if brake else throttle,
			_turn_rate / deg_to_rad(_hull.turn), _wave_phase)


func _update_trim(delta: float, top: float) -> void:
	var fraction := clampf(velocity.dot(-basis.z) / top, -1.0, 1.0)
	var yaw_demand := _turn_rate / deg_to_rad(_hull.turn)
	_wave_phase += delta * (1.7 + absf(fraction) * 4.0)
	var roll := deg_to_rad(_hull.heel) * yaw_demand * fraction
	var rise: float = 0.07 * fraction * _hull.thrust / 5.0
	model.rotation.z = lerpf(model.rotation.z, roll + sin(_wave_phase * 0.51) * 0.009, 1.0 - exp(-3.4 * delta))
	model.rotation.x = rise + cos(_wave_phase) * 0.005
	model.position.y = sin(_wave_phase) * 0.029 + maxf(0.0, rise)
	_wake.follow(global_transform, fraction, delta)
