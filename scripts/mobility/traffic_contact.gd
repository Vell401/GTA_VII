extends RefCounted

## Narrow phase for upright road traffic. Normal points from B towards A.
## Keep the actual contact point so a bumper corner can turn a vehicle.
const Actor := preload("res://scripts/mobility/motion_actor.gd")
const UP := Vector3.UP

var normal: Vector3
var point: Vector3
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
	# Sample the relative sweep only for fast passes. In particular, never
	# choose the far side of the bumper as the escape direction after a hit.
	var steps := clampi(ceili(travel.length() / .30), 1, 24)
	for i in range(steps - 1, -1, -1):
		var remaining := travel * (float(i) / steps)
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
		elif round_b:
			if not _circle_box(-d, b.half_width, a, da):
				continue
			normal = -normal
			point -= remaining
		elif not _boxes(d, a, b, da, db):
			continue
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


func _boxes(d: Vector3, a: Actor, b: Actor, da: Vector3, db: Vector3) -> bool:
	depth = INF
	for axis: Vector3 in [da, da.cross(UP), db, db.cross(UP)]:
		var gap := d.dot(axis)
		var overlap := _extent(a, axis, da) + _extent(b, axis, db) - absf(gap)
		if overlap <= 0.0:
			return false
		if overlap < depth:
			depth = overlap
			normal = axis if gap >= 0.0 else -axis
	# Centre of the shared patch. A centred head-on impact gives zero
	# torque and a sideswipe near an axle has a long lever arm.
	var tangent := normal.cross(UP)
	var offset := d.dot(tangent)
	var ra := _extent(a, tangent, da)
	var rb := _extent(b, tangent, db)
	var centre := .5 * (maxf(offset - ra, -rb) + minf(offset + ra, rb))
	point = b.at + tangent * centre + normal * (_extent(b, normal, db) - .5 * depth)
	return true
