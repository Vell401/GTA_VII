extends RefCounted

## Narrow phase for upright road traffic. Normal points from B towards A.
## Keep the actual contact point so a bumper corner can turn a vehicle.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const UP := Vector3.UP

var normal: Vector3
# The point is expressed relative to B's final pose. Translate it by the
# rest of the relative sweep to measure the same lever arm on A.
var point: Vector3
var remaining := Vector3.ZERO
var depth: float


func find(a: Actor, b: Actor, travel: Vector3) -> bool:
	var relative := a.at - b.at
	if relative.y >= b.height or relative.y <= -a.height:
		return false
	relative.y = 0.0
	var da := a.forward.slide(UP).normalized()
	var db := b.forward.slide(UP).normalized()
	var round_a := a.mode == "walk"
	var round_b := b.mode == "walk" or b.mode == "player"
	if not round_a and not round_b:
		return _boxes(relative, travel, a, b, da, db)
	# Sample the relative sweep only for fast passes. In particular, never
	# choose the far side of the bumper as the escape direction after a hit.
	var steps := clampi(ceili(travel.length() / .30), 1, 24)
	for i in range(steps - 1, -1, -1):
		remaining = travel * (float(i) / steps)
		var d := relative - remaining
		if round_a and round_b:
			depth = a.half_width + b.half_width - d.length()
			if depth <= 0.0:
				continue
			normal = d.normalized() if not d.is_zero_approx() else Vector3.RIGHT
			point = b.at + normal * b.half_width
		elif round_a:
			if not _circle_box(d, a.half_width, b, db):
				continue
		else:
			if not _circle_box(-d, b.half_width, a, da):
				continue
			normal = -normal
			point -= remaining
		depth += maxf(0.0, -remaining.dot(normal))
		return true
	return false


func _circle_box(d: Vector3, radius: float, box: Actor, axis: Vector3) -> bool:
	var right := axis.cross(UP)
	var x := d.dot(right)
	var z := d.dot(axis)
	var nearest := right * clampf(x, -box.half_width, box.half_width) \
			+ axis * clampf(z, -box.half_length, box.half_length)
	var outward := d - nearest
	var gap := outward.length()
	if gap >= radius:
		return false
	if gap > .0001:
		normal = outward / gap
		depth = radius - gap
		point = box.at + nearest
	else:
		var side := box.half_width - absf(x)
		var end := box.half_length - absf(z)
		normal = (right if x >= 0 else -right) if side < end else (axis if z >= 0 else -axis)
		point = box.at + d + normal * minf(side, end)
		depth = radius + minf(side, end)
	return true


static func _extent(actor: Actor, axis: Vector3, along: Vector3) -> float:
	return actor.half_length * absf(axis.dot(along)) + actor.half_width * absf(axis.dot(along.cross(UP)))


## A corner has a different lever arm from the centre of the projection
## of the entire car. Blend into a broad patch for parallel body panels.
func _corner(actor: Actor, along: Vector3, centre: float) -> float:
	var side := along.cross(UP)
	var front := along.dot(normal)
	var flank := side.dot(normal)
	var weight := smoothstep(.015, .10, minf(absf(front), absf(flank)))
	var tip := along * (signf(front) * actor.half_length) + side * (signf(flank) * actor.half_width)
	return lerpf(centre, tip.dot(normal.cross(UP)), weight)


## Intersect the time intervals of overlap on all four face normals.
## Two bumper corners may meet and part between any two sampled poses.
func _boxes(d: Vector3, travel: Vector3, a: Actor, b: Actor, da: Vector3, db: Vector3) -> bool:
	var entry := -INF
	var exit_time := INF
	var face := Vector3.ZERO
	depth = INF
	for axis: Vector3 in [da, da.cross(UP), db, db.cross(UP)]:
		var gap := d.dot(axis)
		var span := _extent(a, axis, da) + _extent(b, axis, db)
		var overlap := span - absf(gap)
		if overlap < depth:
			depth = overlap
			normal = axis if gap >= 0.0 else -axis
		var speed := travel.dot(axis)
		if absf(speed) < .000001:
			if overlap <= 0.0:
				return false
			continue
		var centre_time := 1.0 - gap / speed
		var radius := span / absf(speed)
		if centre_time - radius > entry:
			entry = centre_time - radius
			face = -axis if speed > 0 else axis
		exit_time = minf(exit_time, centre_time + radius)
		if entry >= minf(exit_time, 1.0) or exit_time <= 0.0:
			return false
	remaining = Vector3.ZERO
	if entry >= 0.0:
		normal = face
		remaining = travel * (1.0 - entry)
		d -= remaining
		# A glancing pass may already be clear along the tangent. Keep
		# its impulse, but do not shove it sideways through empty space.
		depth = 0.0 if exit_time < 1.0 and (d + remaining).dot(normal) > 0.0 else -remaining.dot(normal)
	elif depth <= 0.0:
		return false
	# Centre of the shared patch. A centred head-on impact gives zero
	# torque and a sideswipe near an axle has a long lever arm.
	var tangent := normal.cross(UP)
	var offset := d.dot(tangent)
	var ra := _extent(a, tangent, da)
	var rb := _extent(b, tangent, db)
	var low := maxf(offset - ra, -rb)
	var high := minf(offset + ra, rb)
	var centre := .5 * (low + high)
	# A's contacting face points against the normal. Reflect its support
	# about the projection of A's centre in B's frame.
	centre = offset - _corner(a, da, offset - centre)
	centre = clampf(_corner(b, db, centre), low, high)
	var inset := .5 * depth if entry < 0.0 else 0.0
	point = b.at + tangent * centre + normal * (_extent(b, normal, db) - inset)
	return true
