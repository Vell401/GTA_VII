extends RefCounted

## In single-threaded physics, by the idle phase the solver has already
## advanced one step beyond the pose published on the RigidBody3D. Sample
## the interval between these two poses for the driver's view and meshes.
const View := preload("res://scripts/game/player/view.gd")
const Car := View.Car

var _threaded: bool = ProjectSettings.get_setting("physics/3d/run_on_separate_thread", false)


func show_frame(car: Car, camera: View, first_person: bool) -> void:
	var visuals := car._rig.visuals
	if not visuals or _threaded or car.freeze or car.is_physics_interpolated_and_enabled() \
			or camera.is_physics_interpolated_and_enabled():
		return
	var weight := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	if weight <= 0.00001:
		return
	var step := Engine.time_scale / Engine.physics_ticks_per_second
	if step <= 0.0:
		return
	var current := car.global_transform
	var solved := PhysicsServer3D.body_get_state(car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D
	# Skip discontinuities such as a vehicle reset or a transfer.
	if not solved.is_finite() or current.origin.distance_to(solved.origin) > 0.4 + car.linear_velocity.length() * step * 1.5:
		return
	if current.basis.z.dot(solved.basis.z) < 0.5 or current.basis.y.dot(solved.basis.y) < 0.5:
		return
	var pose := current.interpolate_with(solved, weight)
	visuals.transform = current.affine_inverse() * pose
	var elapsed := weight * step
	for wheel in car.wheels:
		# Use the same signed rotation as Wheel.animate, without integrating
		# changes back into suspension, steering or the next tyre contact.
		var roll := 1.0 if wheel.front else 1.0 - car._handbrake
		var spin := wheel.spin - elapsed * wheel.rolling_speed * roll / wheel._radius
		wheel.wheel.basis = Basis(Vector3.UP, -wheel.angle) * Basis(Vector3.RIGHT, spin)
	camera.present_car(car, pose, first_person, elapsed)
