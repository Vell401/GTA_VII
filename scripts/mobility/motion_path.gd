extends RefCounted

## Metres refer to the original graph edges, including bends, slopes and
## crosswalks. No re-baking, so a signal cannot drift past its stop line.
const Lamps := preload("res://scripts/mobility/traffic_signals.gd")
const DEFAULT_MARGIN := {"walk": .4, "car": .12, "bus": .04, "rail": 0.0}

var mode: String
var points: PackedVector3Array
var loop: bool
var has_start_buffer: bool
var has_end_buffer: bool
var length: float
var stations: PackedFloat32Array
var signals: Array
var reverse_signals: Array
var crossings: Array[Dictionary] = []
var _metres := PackedFloat64Array([0.0])
var _margins := PackedFloat32Array()
var _bends := PackedVector3Array()
var _reach := PackedFloat32Array()


func _init(route: Dictionary) -> void:
	mode = route.mode
	points = route.points
	loop = route.loop
	has_start_buffer = route.get("start_buffer", false)
	has_end_buffer = route.get("end_buffer", false)
	stations = route.stops
	signals = route.signals
	reverse_signals = route.get("reverse_signals", [])
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
		_metres.append(length)
	if mode != "rail":
		_prepare(route.get("margins", PackedFloat32Array()))
	for span: Dictionary in route.get("crossings", []):
		var a := sample(span.first)
		var b := sample(span.last)
		var axis := b - a
		axis.y = 0.0
		if axis.length() < .01:
			continue
		crossings.append({"first": span.first, "last": span.last, "at": (a + b) * .5,
				"forward": axis.normalized(), "half_length": maxf(.4, axis.length() * .5 - .7),
				"half_width": 1.1, "height": 1.8, "mode": "crossing", "speed": 0.0})


func _prepare(widths: PackedFloat32Array) -> void:
	# Pre-corridor exports still have the original points and event distances.
	if widths.size() == points.size():
		_margins = widths.duplicate()
	else:
		_margins.resize(points.size())
		_margins.fill(DEFAULT_MARGIN.get(mode, 0.0))
	_bends.resize(points.size())
	_reach.resize(points.size())
	var last := points.size() - 1
	if loop:
		_margins[0] = minf(_margins[0], _margins[last])
	for i in range(0 if loop else 1, last):
		var before := points[i] - points[last - 1 if i == 0 else i - 1]
		var after := points[i + 1] - points[i]
		var reach := minf(.75, minf(before.length(), after.length()) * .5)
		if reach < .0001:
			continue
		# Both halves meet with the mean of the incident velocities. A
		# compact cubic correction leaves every graph knot and Y unchanged.
		var bend := (before.normalized() - after.normalized()) * .5
		bend.y = 0
		var turn := bend.length()
		if turn < .0001:
			continue
		_bends[i] = bend
		_reach[i] = reach
		if turn > .98:
			# A route can double back over the same pavement. Bring walkers
			# to the centre before their lateral axis changes sign.
			_margins[i] = 0
		else:
			# d * (1 - d / reach)^2 peaks one third of the way out.
			var reserve := turn * reach * (4.0 / 27.0)
			var limit := .64 if mode == "walk" else .09
			_margins[i] = maxf(0, minf(_margins[i], limit if turn > .26 else INF) - reserve)
	if loop:
		_bends[last] = _bends[0]
		_reach[last] = _reach[0]
	if mode == "bus" and not stations.is_empty():
		for i in points.size():
			var s := _metres[i]
			var next := stations.bsearch(s)
			var gap := stations[next] - s if next < stations.size() else INF
			if next > 0:
				gap = minf(gap, s - stations[next - 1])
			if loop:
				gap = minf(gap, minf(length + stations[0] - s, s + length - stations[-1]))
			_margins[i] *= smoothstep(1.6, 8.0, gap)
	# Propagate a narrowing in both travel directions. Starting at the
	# tightest point carries the same envelope across the closing edge.
	var rate := .16 if mode == "walk" else .016
	var tight := 0
	if loop:
		_margins[last] = _margins[0]
		for i in last:
			if _margins[i] < _margins[tight]:
				tight = i
	for direction: int in [1, -1]:
		var prev := 0 if direction == 1 else last
		if loop:
			prev = tight
		for k in last:
			if loop and (prev == last if direction == 1 else prev == 0):
				prev = 0 if direction == 1 else last
			var i := prev + direction
			var distance := absf(_metres[i] - _metres[prev])
			_margins[i] = minf(_margins[i], _margins[prev] + distance * rate)
			if loop and (i == 0 or i == last):
				_margins[last - i] = _margins[i]
			prev = i


func sample(s: float) -> Vector3:
	if loop:
		s = fposmod(s, length)
	elif s <= 0.0:
		return points[0]
	elif s >= length:
		return points[-1]
	var i := clampi(_metres.bsearch(s), 1, points.size() - 1)
	var span := _metres[i] - _metres[i - 1]
	var t := (s - _metres[i - 1]) / span if span > 0 else 0.0
	var p := points[i - 1].lerp(points[i], t)
	if not _bends.is_empty():
		var corner := i - 1 if t < .5 else i
		var d := absf(_metres[corner] - s)
		if d < _reach[corner]:
			var u := 1.0 - d / _reach[corner]
			p += _bends[corner] * (d * u * u)
	return p


## Maximum lateral displacement of the actor's centre in either direction.
func margin(s: float) -> float:
	if _margins.is_empty():
		return 0.0
	s = fposmod(s, length) if loop else clampf(s, 0, length)
	var i := clampi(_metres.bsearch(s), 1, points.size() - 1)
	var t := smoothstep(_metres[i - 1], _metres[i], s)
	return lerpf(_margins[i - 1], _margins[i], t)


func heading(s: float, half_span: float) -> Vector3:
	var d := sample(s + half_span) - sample(s - half_span)
	if d.length_squared() < .0001:
		# A closed walk can double back over the same pavement.
		d = sample(s + .05) - sample(s)
		if d.is_zero_approx():
			d = sample(s) - sample(s - .05)
	return d.normalized()


func next_station(s: float, direction: int) -> float:
	var nearest := INF
	for stop in stations:
		var gap := (stop - s) * direction
		if gap <= .0005 and loop:
			gap += length
		if gap > .0005:
			nearest = minf(nearest, gap)
	return nearest


func red_light(s: float, direction: int, nose: float, msec: int) -> float:
	var nearest := INF
	var lines := signals if direction > 0 else reverse_signals
	for line: Dictionary in lines:
		var gap := (float(line.distance) - s) * direction - nose
		if gap < -.001:
			if loop:
				gap += length
			elif line.distance < nose and s < .001:
				gap = 0.0
			else:
				continue
		if gap <= 40.0 and gap < nearest and not Lamps.allows(line.phase, msec):
			nearest = maxf(0.0, gap - .25)
	return nearest
