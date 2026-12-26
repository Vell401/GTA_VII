extends Node3D

## Only the player's seat. The original traffic actor remains responsible for
## the one visible Baylink, its itinerary, signals, braking and collisions.
const Player := preload("res://scripts/game/player/player.gd")
const Stops := preload("res://scripts/game/interactions/rides/stops.gd")
# First right-hand chair above the wheel arch. The wide pane between the
# front doors and the post at Z -1.284 leaves a view forward as well.
const WINDOW := {"eye": Vector3(.737, 1.73, -1.84), "target": Vector3(0, 1.76, -.6),
		"distance": 8.95, "height": 4.1}
var bus: Stops.Actor
var _motion: Stops.Motion
var _player: Player
var _window := false
var _turn := false
var _sampled := false
var _look := Basis.IDENTITY


func _init(player: Player, motion: Stops.Motion, service: Stops.Actor) -> void:
	name = "BaylinkPassenger"
	_player = player
	_motion = motion
	bus = service
	set_meta(&"model_id", bus.id)
	set_meta(&"traffic_passenger", true)
	process_priority = motion.process_priority + 1
	_sync()


func set_driver(active: bool) -> void:
	if not active:
		queue_free()


func set_first_person(value: bool) -> void:
	_window = value
	_turn = value
	_sampled = false


func can_exit() -> bool:
	# Only the service can release this seat, at a verified landing.
	return false


func camera_info() -> Dictionary:
	return WINDOW


func speed_kmh() -> float:
	return bus.speed * 3.6


func drive(_controls: Dictionary, delta: float) -> void:
	_sync()
	# Keep the passenger's gaze where the mouse left it through turns.
	if _window:
		if _turn:
			_player.camera._orbit = -1.14
			_turn = false
		_player.camera._return_delay = maxf(_player.camera._return_delay, delta * 2)


func _sync() -> void:
	transform = Transform3D(Basis.looking_at(bus.forward), bus.at)


func _physics_process(_delta: float) -> void:
	# This child runs after the ordinary player tick and CityMotion. Carry
	# the chosen look direction from that tick into the final solved pose.
	if _player.vehicle != self:
		return
	_look = global_basis.inverse() * _player.camera.global_basis
	_sampled = true
	_sync()
	_player.global_position = global_position


func _process(_delta: float) -> void:
	# On the boarding frame View has already aimed at the window, but a
	# newly added seat may not yet have received its first physics tick.
	if not _window or not _sampled or _player.vehicle != self or not _player.enabled or not bus.presented:
		return
	# The window is only 25 cm from the eye. Use the same pair of samples
	# as the traffic draw batch, without taking ownership of a render slot.
	var sample := _motion._fleet._samples[bus]
	var pose := sample.after
	if sample.continuous:
		var fraction := clampf(Engine.get_physics_interpolation_fraction(), 0, 1)
		pose = sample.before.interpolate_with(sample.after, fraction)
	pose = _motion.global_transform * pose
	_player.camera.global_transform = Transform3D(pose.basis * _look, pose * WINDOW.eye)
