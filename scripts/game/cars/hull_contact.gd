extends RefCounted

## Chassis contacts arrive between two calls to _integrate_forces. Remember
## the post-tyre approach, including any external impulse from route traffic.
var recovery := 0.
var _incoming := Vector3.ZERO
var _incoming_yaw := 0.


func reset() -> void:
	recovery = 0.
	_incoming = Vector3.ZERO
	_incoming_yaw = 0.


func remember(state: PhysicsDirectBodyState3D) -> void:
	_incoming = state.linear_velocity.slide(Vector3.UP)
	_incoming_yaw = state.angular_velocity.y


func traffic(change: Vector3, yaw: float) -> void:
	_incoming += change.slide(Vector3.UP)
	_incoming_yaw += yaw
	_register(change.length())


func _register(push: float) -> void:
	# A new hit can extend the recovery, but several contacts in the same
	# tick must never compound it or suppress intentional slides afterwards.
	recovery = maxf(recovery, smoothstep(.25, 2.4, push))


## True while the wall is guiding the car. Let the body turn parallel to it.
func resolve(car: RigidBody3D, state: PhysicsDirectBodyState3D, steer: float) -> bool:
	recovery = move_toward(recovery, 0., state.step * 1.15)
	if state.get_contact_count() == 0:
		return false
	_panel_seam(car, state)
	# Some backends report zero contact impulse. Between these two samples
	# wheel forces are already accounted for, so measure the solver's Δv once,
	# even when several points of the same panel press against the body.
	var change := state.linear_velocity.slide(Vector3.UP) - _incoming
	var pressure := 0.
	var wall := Vector3.ZERO
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		if absf(normal.y) > .62:
			continue
		normal = normal.slide(Vector3.UP).normalized()
		var push := change.dot(normal)
		_register(push)
		if push > pressure and state.get_contact_collider_object(i) is StaticBody3D:
			wall = normal
			pressure = push
	if pressure <= 0.:
		return false
	# Scrubbing along a wall under steering load costs more than a glancing
	# blow. Limit the extra loss both by pressure and by time under load.
	var tangent := wall.cross(Vector3.UP)
	var travel := state.linear_velocity.dot(tangent)
	var scrub := minf(pressure * .22, state.step * 1.6) * absf(steer)
	scrub *= smoothstep(4., 9., absf(travel))
	state.apply_central_impulse(-tangent * clampf(travel, -scrub, scrub) * car.mass)
	return true


func _panel_seam(car: RigidBody3D, state: PhysicsDirectBodyState3D) -> void:
	# Two flush wall panels may report both a face and the hidden end of
	# the next panel. Verify the same plane continues beyond their join.
	var count := state.get_contact_count()
	if count < 2 or _incoming.length_squared() < 4.:
		return
	for i in count:
		if not state.get_contact_collider_object(i) is StaticBody3D:
			return
	for i in count:
		var normal := state.get_contact_local_normal(i)
		# The manifold may use the wing's slightly inclined normal while
		# skimming a flat wall. Refine it against the face beyond the join.
		if absf(normal.y) > .1 or _incoming.dot(normal) > .02 * _incoming.length():
			continue
		normal = normal.slide(Vector3.UP).normalized()
		var point := state.get_contact_collider_position(i)
		var tangent := _incoming.slide(normal).normalized()
		var retained := _incoming.dot(tangent) + _incoming.dot(normal) * car.physics_material_override.friction
		if retained - state.linear_velocity.dot(tangent) < .15:
			continue
		for j in count:
			var edge := state.get_contact_local_normal(j)
			if edge.dot(normal) < .7 or edge.dot(tangent) > -.1:
				continue
			var delta := state.get_contact_collider_position(j) - point
			if absf(delta.dot(normal)) > .01 or delta.length() > .5:
				continue
			var ahead := point + tangent * .55
			var ray := PhysicsRayQueryParameters3D.create(ahead + normal * .15, ahead - normal * .15, 1)
			var face := state.get_space_state().intersect_ray(ray)
			if face.is_empty() or normal.dot(face.normal) < .999 or ahead.distance_to(face.position) > .015:
				continue
			# Don't replace the solver's response to a second obstacle.
			for k in count:
				if state.get_contact_local_normal(k).dot(normal) < .7:
					return
			_face_impulse(car, state, point, face.normal.slide(Vector3.UP).normalized())
			return


func _face_impulse(car: RigidBody3D, state: PhysicsDirectBodyState3D, point: Vector3, normal: Vector3) -> void:
	# Recompute the single inelastic planar impact on the continuous face.
	# Its effective mass includes the lever arm for yaw.
	var ratio := car.mass / car.inertia.y
	var arm := point - state.transform.origin - state.center_of_mass
	var lever := arm.cross(normal).y
	var closing := -_incoming.dot(normal) - _incoming_yaw * lever
	var change := normal * maxf(0., closing) / (1. + lever * lever * ratio)
	# Retain the paint friction of the real face. The contact patch
	# can spin with the car, so cap friction at zero relative slip.
	var yaw := _incoming_yaw + arm.cross(change).y * ratio
	var tangent := _incoming.slide(normal).normalized()
	var radius := arm.cross(tangent).y
	var slip := _incoming.dot(tangent) + yaw * radius
	var limit := change.length() * car.physics_material_override.friction
	var drag := clampf(slip / (1. + radius * radius * ratio), -limit, limit)
	change -= tangent * drag
	yaw -= radius * drag * ratio
	var actual := state.linear_velocity.slide(Vector3.UP) - _incoming
	state.apply_central_impulse((change - actual) * car.mass)
	state.apply_torque_impulse(Vector3.UP * ((yaw - state.angular_velocity.y) * car.inertia.y))
