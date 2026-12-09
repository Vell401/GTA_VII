extends RefCounted

const Profile := preload("res://scripts/roads/northspan_profile.gd")
const Survey := preload("res://scripts/roads/road_survey.gd")
const Tile := preload("res://scripts/roads/road_kit_surface.gd")
const Batches := preload("res://scripts/roads/road_kit_batches.gd")
const Median := preload("res://scripts/roads/road_median.gd")

var graph := Survey.new()
var batches := Batches.new()
var ground: Callable
var openings := {}
var crossings: Array[Dictionary] = []
var supports := 0
var turns := 0
var junctions := 0
var caps := 0
var merges := 0


static func build(parent: Node3D, roads: Array, height_at: Callable) -> Dictionary:
	var network := new()
	return network._build(parent, roads, height_at)


func _build(parent: Node3D, roads: Array, height_at: Callable) -> Dictionary:
	ground = height_at
	graph.read(roads)
	var group := Node3D.new()
	group.name = "RoadNetwork"
	parent.add_child(group)
	for arms: Array in graph.nodes.values():
		_survey_node(arms)
	# Short blocks can share most of their length between two junctions.
	for port in graph.links:
		var distance := port.at.distance_to(port.other)
		var total := port.trim + port.mate.trim
		if total > distance - .08:
			var factor := maxf(0, distance - .08) / total
			port.trim *= factor
			port.mate.trim *= factor
	for arms: Array in graph.nodes.values():
		_install_node(arms)
	var length := 0.0
	var medians := 0
	for a in graph.links:
		_run(a)
		length += a.at.distance_to(a.other)
		for bed: Vector2 in a.road.get("planted_medians", []):
			var start := maxf(a.chainage, bed.x)
			var end := minf(a.mate.chainage, bed.y)
			if end > start:
				Median.build(group, a, start, end, ground)
				medians += 1
	batches.build(group)
	graph.release()
	group.set_meta("kit_parts", batches.pieces)
	return {"supports": supports, "junctions": junctions, "turns": turns, "turnarounds": caps,
			"median_spans": medians, "slip_road_joins": merges, "centerline_m": length, "crossings": crossings,
			"kit_sections": batches.pieces, "cells": batches.cells.size(), "surfaces": batches.draws,
			"render_triangles": batches.triangles, "collision_triangles": batches.collision_faces}


func _survey_node(arms: Array) -> void:
	var a: Survey.Port = arms[0]
	if arms.size() == 1:
		if not a.merge_host.is_empty():
			_open_merge(a)
		elif a.lanes >= 2 and a.road.kind in ["street", "avenue", "service"] and not a.road.has("start_port"):
			a.trim = minf(24, a.at.distance_to(a.other) * .55)
		return
	var b: Survey.Port = arms[1]
	if arms.size() == 2:
		var angle := absf((-a.along).angle_to(b.along))
		var same := is_equal_approx(a.half, b.half) and is_equal_approx(a.walk, b.walk) and a.lanes == b.lanes
		var short := minf(a.at.distance_to(a.other), b.at.distance_to(b.other))
		if same and (angle < .10 or (angle < 1.12 and short < (a.half + a.walk) * 2.8)):
			a.cut = (a.right - b.right) / maxf(.01, 1.0 - a.along.dot(b.along))
			b.cut = -a.cut
			return
		var span := maxf(6.0, (a.half + a.walk + b.half + b.walk) * .5 * tan(angle * .5) * 1.5 + 2.0)
		if not same:
			span = maxf(span, 12.0)
		a.trim = minf(span, a.at.distance_to(a.other) * .62)
		b.trim = minf(span, b.at.distance_to(b.other) * .62)
		return
	for i in arms.size():
		a = arms[i]
		b = arms[(i + 1) % arms.size()]
		var angle := fposmod(a.along.angle_to(b.along), TAU)
		if angle >= deg_to_rad(154):
			continue
		var radius := 4.8 if maxi(a.lanes, b.lanes) >= 4 else 3.8
		var extra := radius / tan(angle * .5)
		a.throat = maxf(a.throat, (b.half + a.half * cos(angle)) / sin(angle) + extra)
		b.throat = maxf(b.throat, (a.half + b.half * cos(angle)) / sin(angle) + extra)
	for port: Survey.Port in arms:
		port.throat = maxf(port.throat, 3.0)
		port.trim = port.throat + 9.0


func _open_merge(a: Survey.Port) -> void:
	merges += 1
	var host := a.merge_host
	var normal: Vector2 = host.normal
	var direction := a.along.dot(normal)
	var d: float = (host.position - a.at).dot(normal) / direction
	a.trim = maxf(0, d)
	a.cut = a.right - a.along * a.right.dot(normal) / direction
	var mid := a.at + a.along * d
	var s: float = host.station + (mid - host.start).dot(host.axis)
	var half_span: float = absf(a.cut.dot(host.axis)) * a.half
	var on_right: bool = Vector2(-host.axis.y, host.axis.x).dot(normal) > 0
	var id: String = host.road.id
	if not openings.has(id):
		openings[id] = []
	openings[id].append(Vector3(s - half_span, s + half_span, 2 if on_right else 1))


func _install_node(arms: Array) -> void:
	var a: Survey.Port = arms[0]
	if arms.size() == 1:
		if a.trim > .01 and a.merge_host.is_empty():
			_bulb(a)
		return
	if arms.size() == 2:
		if a.trim > .001:
			_bend(a, arms[1])
		return
	junctions += 1
	for i in arms.size():
		var b: Survey.Port = arms[(i + 1) % arms.size()]
		a = arms[i]
		var gap := fposmod(a.along.angle_to(b.along), TAU)
		_sector(a, b, gap >= deg_to_rad(154))
		if a.lanes >= 2 and a.walk > 0:
			var factor := a.trim / (a.throat + 9.0)
			var station := factor * (a.throat + 1.16 + (.5 * 3.05 if a.lanes >= 4 else .5 * 2.65))
			crossings.append({"center": a.at, "at": a.at + a.along * station,
					"outward": a.along, "half_width": a.half, "sidewalk": a.walk})


func _sector(a: Survey.Port, b: Survey.Port, back: bool) -> void:
	var id := "street_t" if back else "street_cross"
	var slot := 0
	if maxi(a.lanes, b.lanes) >= 4:
		if back or mini(a.lanes, b.lanes) >= 4:
			id = "avenue_t" if back else "avenue_cross"
		else:
			id = "avenue_street_t"
			slot = 1 if b.lanes >= 4 else 0
	var tile := batches.template(id, "back" if back else "corner", slot,
			Vector2i(a.lanes, b.lanes), Vector2i(a.walk > 0, b.walk > 0), _fine(a, b))
	var radius := 3.8 if id.begins_with("street") else 4.8
	var end := float(Tile.Parts.PARTS[id].ports[0].at[0])
	var tangent_a := tile.second.x + radius
	var tangent_b := tile.first.x + radius
	batches.place(tile, a.at, func(x: float, z: float) -> Vector4:
		var dist_a := _station(-x if back else x, a, tangent_a, end)
		var dist_b := _station(x if back else z, b, tangent_b, end)
		var off_a := _lateral(absf(z), tile.first, a.half, a.walk)
		var off_b := _lateral(absf(z) if back else x, tile.second, b.half, b.walk)
		var pa := a.at + a.along * dist_a + a.right * off_a
		var pb := b.at + b.along * dist_b - b.right * off_b
		var t: float
		if back:
			# The continuous rear footway occupies the half-plane behind the through lanes.
			t = smoothstep(-3.0, 3.0, x)
			pa = a.at - a.along * _signed_station(x, a, tangent_a, end) + a.right * off_a
			pb = b.at + b.along * _signed_station(x, b, tangent_b, end) - b.right * off_b
		else:
			# The crown and footway of each approach retain an orthogonal cross
			# section, including the outer edge behind the tactile pavers.
			var fx := clampf(x / tangent_a, 0, 1)
			var fz := clampf(z / tangent_b, 0, 1)
			var wa := fx * (1.0 - fz)
			var wb := fz * (1.0 - fx)
			t = wb / maxf(.00001, wa + wb)
		return _point(pa.lerp(pb, t), lerpf(a.rise(dist_a), b.rise(dist_b), t)))


static func _signed_station(s: float, a: Survey.Port, tangent: float, end: float) -> float:
	return signf(s) * _station(absf(s), a, tangent, end)


static func _station(s: float, a: Survey.Port, tangent: float, end: float) -> float:
	var target: float
	if s < tangent:
		target = maxf(0, s) * a.throat / tangent
	elif s <= tangent + 6.6:
		target = a.throat + s - tangent
	else:
		target = a.throat + lerpf(6.6, 9.0, (s - tangent - 6.6) / (end - tangent - 6.6))
	return target * a.trim / (a.throat + 9)


static func _lateral(u: float, source: Vector2, asphalt: float, walk: float) -> float:
	var distance := absf(u)
	var result: float
	if distance <= source.x:
		result = distance * asphalt / source.x
	elif distance <= source.x + .28:
		result = asphalt + (distance - source.x) * minf(1, walk / .28)
	else:
		result = asphalt + minf(.28, walk) + (distance - source.x - .28) * maxf(0, walk - .28) / (source.y - source.x - .28)
	return signf(u) * result


func _point(at: Vector2, rise: float) -> Vector4:
	var y: float = ground.call(at.x, at.y)
	return Vector4(at.x, y + Profile.EDGE_LEVEL + rise, at.y, y)


static func _fine(a: Survey.Port, b: Survey.Port) -> bool:
	return a.road.has("mesh_spacing") or b.road.has("mesh_spacing")


func _bulb(a: Survey.Port) -> void:
	var tile := batches.template("street_turnaround", "bulb", 0, Vector2i(a.lanes, a.lanes),
			Vector2i(a.walk > 0, a.walk > 0), a.road.has("mesh_spacing"))
	batches.place(tile, a.at, func(x: float, z: float) -> Vector4:
		var s := -x * a.trim / 24.0
		var u := _lateral(z, tile.first, a.half, maxf(.8, a.walk))
		return _point(a.at + a.along * s - a.right * u, a.rise(s)))
	caps += 1


func _bend(start: Survey.Port, finish: Survey.Port) -> void:
	var a := start
	var b := finish
	var transition := maxi(a.lanes, b.lanes) == 4 and mini(a.lanes, b.lanes) == 2
	if (transition and a.lanes < b.lanes) or (not transition and a.road == b.road and a.mate.chainage > a.chainage):
		a = finish
		b = start
	var theta := (-a.along).angle_to(b.along)
	var avenue := maxi(a.lanes, b.lanes) >= 4
	var id := "avenue_to_street" if transition else ("%s_curve_%s_%s" % [
			"avenue" if avenue else "street", "right" if theta >= 0 else "left", "45" if avenue else "90"])
	var path := a.lanes == 0 and b.lanes == 0
	var elevated := not path and maxf(a.level, maxf(a.rise(a.trim), b.rise(b.trim))) > .8
	if path:
		id = "street_straight_32"
	elif elevated:
		id = "avenue_ramp_4"
	var lane_count := maxi(a.lanes, b.lanes)
	var tile := batches.template(id, "path" if path else "run", 0, Vector2i(lane_count, lane_count),
			Vector2i(int(elevated or a.walk + b.walk > 0), 0), _fine(a, b), 56 if elevated else 0)
	var from := a.at + a.along * a.trim
	var to := b.at + b.along * b.trim
	batches.place(tile, a.at, func(x: float, z: float) -> Vector4:
		var t := clampf(x / tile.length, 0, 1)
		var before := from.lerp(a.at, t)
		var after := a.at.lerp(to, t)
		var axis := before.direction_to(after)
		var right := Vector2(-axis.y, axis.x)
		var dim := tile.first
		if transition and not elevated:
			dim = dim.lerp(Tile.dimensions("street"), smoothstep(8, 56, x))
		var w := lerpf(a.half, b.half, t)
		var sidewalk := lerpf(a.walk, b.walk, t)
		if elevated:
			sidewalk = maxf(.85, sidewalk)
		var u := _path_offset(z, dim, w) if path else _lateral(z, dim, w, sidewalk)
		var lift := lerpf(a.rise(a.trim), b.rise(b.trim), t)
		if path: lift += _path_crown(u, w)
		return _point(before.lerp(after, t) + right * u, lift))
	turns += 1


static func _path_offset(z: float, dim: Vector2, half: float) -> float:
	return remap(z, dim.x + .28, dim.y, -half, half)


static func _path_crown(u: float, half: float) -> float:
	return Profile.CROWN * (1.0 - absf(u) / half) - Profile.WALK_RISE


func _run(a: Survey.Port) -> void:
	var length := a.at.distance_to(a.other)
	var lo := a.trim
	var hi := length - a.mate.trim
	if hi <= lo + .01:
		return
	var gaps: Array = openings.get(a.road.id, []).duplicate()
	for bed: Vector2 in a.road.get("planted_medians", []):
		gaps.append(Vector3(bed.x, bed.y, 4))
	var cuts := [lo, hi]
	for gap: Vector3 in gaps:
		for end: float in [gap.x - a.chainage, gap.y - a.chainage]:
			if end > lo + .002 and end < hi - .002:
				cuts.append(end)
	cuts.sort()
	for i in range(1, cuts.size()):
		var start: float = cuts[i - 1]
		var end: float = cuts[i]
		var flags := 0
		var mid := a.chainage + (start + end) * .5
		for gap: Vector3 in gaps:
			if mid >= gap.x and mid <= gap.y:
				flags |= int(gap.z)
		_sections(a, start, end, flags)


func _sections(a: Survey.Port, start: float, end: float, flags: int) -> void:
	var bridge := a.road.has("start_port") and a.chainage < .001
	var elevated := maxf(a.rise(start), a.rise(end)) > .80 or bridge
	var path := a.lanes == 0
	var id := "avenue_straight_32" if a.lanes >= 4 else "street_straight_32"
	var natural := 32.0
	if bridge:
		id = "northspan_approach"
	elif elevated:
		id = "avenue_ramp_4"
		natural = 72.0
	var count := maxi(1, roundi((end - start) / natural))
	var step := (end - start) / count
	if step < 22 and id == "avenue_straight_32":
		id = "avenue_straight_16"
	var walk := a.walk if not elevated else maxf(a.walk, .85)
	var distance := a.at.distance_to(a.other)
	var clear_length := distance - a.trim - a.mate.trim
	var start_zone := minf(clear_length, maxf(6.0, absf(a.cut.dot(a.along)) * a.half + 2.0))
	var end_zone := minf(clear_length, maxf(6.0, absf(a.mate.cut.dot(a.along)) * a.half + 2.0))
	for n in count:
		var begin := start + n * step
		var center := a.at + a.along * (begin + step * .5)
		var openings_mask := flags
		if elevated:
			var bents := [15.0] if bridge else [12.0, 36.0, 60.0]
			for i in bents.size():
				var t := float(bents[i]) / natural
				var s := begin + step * (1.0 - t if bridge else t)
				if a.rise(s) < 2.45 or _over_lower_road(a, s):
					openings_mask |= 8 << i
				else:
					supports += 1
		var tile := batches.template(id, "path" if path else "run", 0,
				Vector2i(a.lanes, a.lanes), Vector2i(int(path or walk > 0), 0), a.road.has("mesh_spacing"), openings_mask)
		batches.place(tile, center, func(x: float, z: float) -> Vector4:
			var t := x / tile.length
			if bridge:
				t = 1.0 - t
				z = -z
			var s := begin + t * step
			var u := _path_offset(z, tile.first, a.half) if path else _lateral(z, tile.first, a.half, walk)
			var cross_section := a.right
			cross_section += (a.cut - a.right) * (1.0 - clampf((s - a.trim) / start_zone, 0, 1))
			cross_section += (-a.mate.cut - a.right) * (1.0 - clampf((distance - a.mate.trim - s) / end_zone, 0, 1))
			var at := a.at + a.along * s + cross_section * u
			var rise := a.rise(s) + (_path_crown(u, a.half) if path else 0.0)
			if not a.merge_host.is_empty():
				rise = _merge_grade(a, at, u, s - a.trim, rise)
			if not a.mate.merge_host.is_empty():
				rise = _merge_grade(a.mate, at, u, distance - s - a.mate.trim, rise)
			var sample := _point(at, rise)
			if bridge:
				var port: Transform3D = a.road.start_port
				sample.y = lerpf(port.origin.y, sample.y, clampf(s / distance, 0, 1))
			return sample)


static func _merge_grade(port: Survey.Port, at: Vector2, u: float, distance: float, rise: float) -> float:
	var host := port.merge_host
	var along: float = (at - host.start).dot(host.axis) / float(host.length)
	var level := lerpf(host.level.x, host.level.y, along)
	var crown := Profile.CROWN * maxf(0, 1.0 - absf(u) / port.half)
	return lerpf(level - crown, rise, smoothstep(0, 8, distance))


func _over_lower_road(a: Survey.Port, station: float) -> bool:
	var at := a.at + a.along * station
	for lower: Dictionary in graph.underpasses.get(a.road.id, []):
		var normal: Vector2 = lower.normal
		var bent_radius := 6.2 * a.half / Tile.dimensions("avenue").x * absf(a.right.dot(normal))
		bent_radius += 1.15 * absf(a.along.dot(normal))
		if absf((at - lower.at).dot(normal)) <= float(lower.width) + bent_radius:
			return true
	return false
