extends RefCounted

## One participant, measured along a shared itinerary. Obstacles use the
## same footprint without a path. No physics bodies or input handlers.
const Course := preload("res://scripts/mobility/motion_path.gd")
const Reaction := preload("res://scripts/life/reaction.gd")
const Cars := preload("res://scripts/vehicles/vehicle_catalog.gd")
const Traffic := ["mistral", "sundial", "tamarack", "sunline_taxi", "headland_crossover", "caprietta"]
const TRAIN := "ocean_line_train"
const BUS := "baylink_shuttle"
const TRAIN_HALF := 15.03
const BUFFER := 3.2
const RAIL_DWELL := 5.4
const ROAD_VEHICLES := ["car", "bus"]
const PEDESTRIANS := ["walk", "player"]

var mode := ""
var id := ""
var path: Course
var model: Dictionary
var half_width := .36
var half_length := .36
var height := 1.80
var at := Vector3.ZERO:
	set(point):
		at = point
		# A contact or a worker copy can change the origin without a new pose.
		_extent_ready = false
# The session can displace an actor without changing the route, signal
# distances or authored lane width. Editor/export stay on the original path.
var physical := false
var deflection := Vector3.ZERO
var reaction: Reaction
var forward := Vector3.FORWARD
var along := 0.0
var metres := 0.0
var direction := 1
var speed := 0.0
var dwell := 0.0
var cruise := 0.0
var braking := false
var finished := false
var active := false
var presented := false
var detailed := false
var brake_light_left := 0.0
var number := 0
var variant_key := 0
var first := 0.0
var last := 0.0
var crossing: Dictionary
var approach: Dictionary
var _kerb := INF
var _zebra := 0.0
var _power := 2.45
var _brake := 3.8
var _separation := .85
var _headway := 0.0
var _variation := 0.0
var _bias := 0.0
var _phase := 0.0
var _frequency := 0.0
var _wander_seed := 0
var _wander_interval := -1
var _wander_from := 0.0
var _wander_to := 0.0
var _casual_walk := false
var _waiting := 0.0
var _blocked_time := 0.0
var _last_turn := -INF
var _lane := 0.0
var _axis := Vector3.FORWARD
var _shoulders := 0.0
var _span := 1.35
var _forecast := PackedVector3Array()
var _forecast_extent := AABB()
var _extent_ready := false


## Transfer numerical movement only. Physical impulses and render state
## stay on the live actor, whose identity is stable for the whole route.
func copy_motion_to(target) -> void:
	target.active = active
	target.at = at
	target.forward = forward
	target.along = along
	target.metres = metres
	target.direction = direction
	target.speed = speed
	target.dwell = dwell
	target.braking = braking
	target.finished = finished
	target._lane = _lane
	target._axis = _axis
	target._blocked_time = _blocked_time
	if mode == "walk":
		target._shoulders = _shoulders
		target._waiting = _waiting
		target._last_turn = _last_turn
		target._kerb = _kerb
		target._zebra = _zebra
		target.crossing = crossing
		target.approach = approach
		target._wander_interval = _wander_interval
		target._wander_from = _wander_from
		target._wander_to = _wander_to
	else:
		# A catch-up tick may run the live solver while a missed preview
		# is still finishing. Its mutable merge cache must never alias.
		if not _forecast.is_empty():
			target._forecast = _forecast.duplicate()
		elif not target._forecast.is_empty():
			target._forecast.clear()


func vehicle_size(vehicle_id: String, factor := 1.0) -> bool:
	id = vehicle_id
	if id == TRAIN:
		half_length = TRAIN_HALF * factor
		half_width = 1.47 * factor
		height = 3.64 * factor
		return true
	for spec: Dictionary in Cars.Library.MODELS:
		if spec.id == id:
			model = spec
			half_length = spec.length * .5 * factor
			half_width = spec.width * .5 * factor
			height = spec.height * factor
			return true
	return false


func configure(route: Course, rng: RandomNumberGenerator, index: int, count: int, automatic: bool,
		variation: float = 1.0) -> void:
	mode = route.mode
	path = route
	last = path.length
	_variation = clampf(variation, 0.0, 1.0)
	# Jitter inside a slot, keeping a clear approach to the far end of an
	# authored line and the original starting point for a single participant.
	var slot := .18
	if automatic or (count > 1 and mode != "rail"):
		var upper := .85 if automatic or index < count - 1 else .32
		slot = lerpf(slot, rng.randf_range(.04, upper), _variation)
	var fraction := (index + slot) / count
	match mode:
		"walk":
			half_width = .31
			half_length = .30
			cruise = lerpf(1.36, rng.randf_range(1.06, 1.77), _variation)
			# Look across the whole turn so the inside offset never
			# doubles back on itself at a square street corner.
			_span = 1.08
			_casual_walk = automatic and not path.loop
			_power = lerpf(2.05, rng.randf_range(1.45, 2.65), _variation)
			_brake = lerpf(3.2, rng.randf_range(2.7, 3.9), _variation)
			if automatic and not path.loop and rng.randf() < .5:
				direction = -1
		"rail":
			vehicle_size(TRAIN)
			cruise = 19.0
			_power = 2.2
			_brake = 2.7
			_span = 2.8
			if not path.loop:
				# Separate shuttles on a single beam run in disjoint blocks.
				var block := path.length / count
				first = block * index + TRAIN_HALF + .2
				last = block * (index + 1) - TRAIN_HALF - .2
				if index == 0 and path.has_start_buffer:
					first += BUFFER
				if index == count - 1 and path.has_end_buffer:
					last -= BUFFER
				fraction = .16
		"bus":
			vehicle_size(BUS)
			_span = 2.10
			cruise = lerpf(9.0, rng.randf_range(8.65, 9.4), _variation)
			_power = lerpf(1.85, rng.randf_range(1.70, 2.0), _variation)
			_brake = 3.0
			if index == 0:
				fraction = 0.0
		"car":
			if id.is_empty():
				vehicle_size(Traffic[rng.randi_range(0, Traffic.size() - 1)])
			cruise = lerpf(10.7, rng.randf_range(8.8, 12.6), _variation)
			_power = lerpf(2.45, rng.randf_range(2.05, 3.05), _variation)
			_brake = lerpf(3.8, rng.randf_range(3.45, 4.25), _variation)
	if mode in ROAD_VEHICLES:
		_separation = lerpf(.95, rng.randf_range(.75, 1.45), _variation)
		_headway = lerpf(.95, rng.randf_range(.7, 1.30), _variation)
	if mode != "rail":
		_bias = rng.randf_range(-1.0, 1.0)
		_phase = rng.randf_range(0.0, TAU)
		_frequency = rng.randf_range(.46, .71) if mode == "walk" else rng.randf_range(.043, .072)
		if mode == "walk":
			_wander_seed = rng.randi_range(0, 0x7fffffff)
			_wander_interval = -1
	if mode in ROAD_VEHICLES and not path.loop:
		first = minf(half_length, path.length * .28)
		last = path.length - first
	place(lerpf(first, last, fraction))
	speed = cruise * .65
	if mode == "bus" and index == 0 and not path.stations.is_empty():
		place(clampf(path.stations[0], first, last) if automatic else first)
		if absf(path.stations[0] - along) <= half_length + .1:
			dwell = 3.2
			speed = 0.0


## Travel, unlike 'along', increases through loop joins and on the way
## back. These smooth targets therefore change between visits but stay
## absolutely still when waiting. Drivers mostly keep a personal offset.
func _preferred_lane(margin: float, travel: float) -> float:
	if _variation == 0.0 or margin <= 0.0:
		return 0.0
	if mode == "walk":
		# Pick a new destination every 7–11 m, easing into a short
		# straight stretch. Looking ahead never consumes random state.
		var t := _phase + travel * _frequency * .2
		var i := floori(t)
		if i != _wander_interval:
			_wander_interval = i
			_wander_from = (hash(Vector2i(_wander_seed, i)) & 0xffff) / 32767.5 - 1.0
			_wander_to = (hash(Vector2i(_wander_seed, i + 1)) & 0xffff) / 32767.5 - 1.0
		var wander := lerpf(_wander_from, _wander_to, smoothstep(.03, .97, t - i))
		return minf(margin, .82) * _variation * (.41 * _bias + .59 * wander)
	var t := _phase + travel * _frequency
	return minf(margin, Course.VEHICLE_DRIFT) * _variation * (.84 * _bias + .14 * sin(t))


func _pace() -> float:
	if mode == "rail" or _variation == 0.0:
		return cruise
	var t := _frequency * metres
	var pattern := .64 * sin(t * .71 - _phase) + .36 * sin(t * 1.61 + _phase)
	var amplitude := .105 if mode == "walk" else (.025 if mode == "bus" else .05)
	return cruise * (1.0 + _variation * amplitude * pattern)


func place(s: float) -> void:
	var margin := path.margin(s)
	_pose(s, _preferred_lane(margin, metres))
	if mode == "walk":
		var slope := (_preferred_lane(margin, metres + .55) - _lane) * direction / .55
		forward = (_axis + _axis.cross(Vector3.UP) * slope).normalized()
		_shoulders = _axis.signed_angle_to(forward, Vector3.UP)


## Physical heading follows every step. The torso can move sideways
## or step back while still looking along the pavement. A turnaround
## reverses the path axis and preserves this small relative angle.
func walk_heading() -> Vector3:
	return _axis.rotated(Vector3.UP, _shoulders)


func _face_walk(delta: float) -> void:
	var yaw := _axis.signed_angle_to(forward, Vector3.UP) if _axis.dot(forward) >= 0 else 0.0
	_shoulders = lerpf(_shoulders, clampf(yaw, -PI / 6, PI / 6), 1.0 - exp(-6 * delta))


func _pose(s: float, lane: float) -> void:
	if not _forecast.is_empty():
		_forecast.clear()
	along = fposmod(s, path.length) if path.loop else clampf(s, first, last)
	_axis = path.heading(along, _span) * direction
	if mode == "walk":
		_axis = Vector3(_axis.x, 0, _axis.z).normalized()
	forward = _axis
	_lane = lane
	at = path.sample(along) + _axis.cross(Vector3.UP).normalized() * (lane * direction) + deflection
	if mode == "walk" and not path.crossings.is_empty():
		if not crossing.is_empty():
			crossing = {}
		if not approach.is_empty():
			approach = {}
		_kerb = INF
		_zebra = 0.0
		for stripe in path.crossings:
			var distance := maxf(stripe.first - along, along - stripe.last)
			if path.loop:
				distance = minf(distance, path.length + minf(along - stripe.last, stripe.first - along))
			_zebra = maxf(_zebra, 1.0 - smoothstep(1.3, 3.8, distance))
			if along > stripe.first and along < stripe.last:
				crossing = stripe
			var gap: float = stripe.first - along if direction > 0 else along - stripe.last
			if path.loop and gap < 0:
				gap += path.length
			if gap >= 0 and gap <= 1.5 and gap < _kerb:
				approach = stripe
				_kerb = gap


## Project actual progress back onto this stretch only. A push parallel to
## the road should not drag the person back to the point of impact, nor
## advance a blocked vehicle invisibly through the next junction.
func displace(correction: Vector3) -> void:
	deflection += correction
	var distance := deflection.dot(_axis)
	if absf(distance) < .001:
		return
	var actual := at
	var facing := forward
	_pose(along + distance * direction, _lane)
	deflection += actual - at
	at = actual
	if mode == "walk":
		forward = facing


func headlight_pose() -> Transform3D:
	if not active:
		return Transform3D(Basis.IDENTITY, Vector3.DOWN * 1000)
	var mount := Vector3(0, minf(height * .47, 1.12), -half_length - .03)
	return Transform3D(Basis.looking_at(forward), at) * Transform3D(Basis(Vector3.RIGHT, -.095), mount)


func wheel_roll() -> Basis:
	return Basis(Vector3.RIGHT, -metres / model.radius)


func _predict() -> PackedVector3Array:
	if _forecast.is_empty():
		_forecast.append(at)
		for i in range(1, Course.FORECAST_STEPS + 1):
			var distance := Course.FORECAST_STEP * i
			var s := along + distance * direction
			var side := path.heading(s, _span).cross(Vector3.UP).normalized()
			_forecast.append(path.sample(s) + side * _preferred_lane(path.margin(s), metres + distance))
	return _forecast


func _forecast_box() -> AABB:
	# All neighbours share this road interval. Once sampled, the forecast
	# retains its first point even if a contact subsequently moves the car.
	if not _extent_ready:
		_forecast_extent = path.forecast_bounds(along).expand(at if _forecast.is_empty() else _forecast[0])
		_extent_ready = true
	return _forecast_extent


## Anticipate a merge or a turn across another lane before both bumpers
## reach the conflict. The closer vehicle goes first, with stable tie breaks.
func _yield_distance(other, clearance: float) -> float:
	var mine := _predict()
	var theirs: PackedVector3Array = other._predict()
	var squared := clearance * clearance
	for i in mine.size():
		for j in range(i + 1):
			var they_arrive := mine[i].distance_squared_to(theirs[j]) < squared
			var we_arrive := mine[j].distance_squared_to(theirs[i]) < squared
			if they_arrive or we_arrive:
				if not they_arrive or (we_arrive and number < other.number):
					return INF
				return maxf(0.0, i * Course.FORECAST_STEP - half_length - other.half_length - 2.0)
	return INF


## Separation on the four independent axes of a pair of oriented boxes.
## Ignore traffic on different decks, even where a viaduct crosses itself.
func overlaps(other, margin: float) -> bool:
	var d: Vector3 = other.at - at
	if d.y >= height or d.y <= -other.height:
		return false
	# Footprints of pedestrians are round, even when they turn on the spot.
	if mode in PEDESTRIANS and other.mode in PEDESTRIANS:
		var radius: float = half_width + other.half_width + margin
		return d.x * d.x + d.z * d.z < radius * radius
	var side := forward.cross(Vector3.UP)
	var other_side: Vector3 = other.forward.cross(Vector3.UP)
	var a := absf(forward.dot(other.forward))
	var b := absf(forward.dot(other_side))
	return absf(d.dot(side)) < half_width + other.half_width * a + other.half_length * b + margin \
		and absf(d.dot(forward)) < half_length + other.half_length * a + other.half_width * b + margin \
		and absf(d.dot(other_side)) < other.half_width + half_width * a + half_length * b + margin \
		and absf(d.dot(other.forward)) < other.half_length + half_length * a + half_width * b + margin


## Measure meetings in the frame of the path, not the torso. Otherwise
## the turn of an avoiding walker immediately cancels its own prediction.
## Return a lateral part of this step, in the path's positive direction.
func _side_step(step: float, neighbours: Array) -> float:
	var lane := _lane * direction
	var margin := path.margin(along)
	var free := _preferred_lane(margin, metres + .55) * direction
	if neighbours.is_empty():
		return clampf((free - lane) * (1.0 - exp(-step / .55)), -.55 * step, .55 * step) * direction
	var right := _axis.cross(Vector3.UP)
	var goal := free
	var strongest := 0.0
	var urgent := 0.0
	var keep_right := 0.0
	var avoid_player := false
	var contacts := 0
	for other in neighbours:
		if other.mode not in PEDESTRIANS:
			continue
		var delta: Vector3 = other.at - at
		if absf(delta.y) > .85 or delta.length_squared() > 36.0:
			continue
		var ahead := delta.dot(_axis)
		var across := delta.dot(right)
		var player: bool = other.mode == "player"
		var facing := 0.0 if player else _axis.dot(other._axis)
		# A bend can hide someone just around the corner. Use arc length
		# when sharing this exact itinerary, including across its join.
		if other.path == path:
			var arc: float = (other.along - along) * direction
			if path.loop:
				arc = wrapf(arc, -path.length * .5, path.length * .5)
			if absf(arc) <= 6.0:
				ahead = arc
				across = (other._lane - _lane) * direction
				facing = direction * other.direction
		if not player and absf(across) < 1.25:
			# Drop an overtake in the presence of oncoming traffic,
			# allowing for both walkers to react while still far apart.
			var queue := 1.0 if facing < -.5 and ahead > -.85 else _zebra
			keep_right = maxf(keep_right, queue * (1.0 - smoothstep(9, 36, delta.length_squared())))
			if absf(ahead) < 3.5:
				contacts += 1
		# Forecast relative progress. A fast follower also needs the
		# slower person in front to make room, until they pass shoulders.
		var closing: float = (cruise - facing * other.cruise) * signf(ahead)
		var reach := clampf(1.35 + closing * (3.3 if facing > .5 else 1.7), 1.35, 5.8)
		if absf(ahead) >= reach or (absf(across) > .99 and absf(lane + across - free) > .99):
			continue
		var weight := 1.0 - smoothstep(.95, reach, absf(ahead))
		var score := weight / (.35 + delta.length_squared())
		if score <= strongest:
			continue
		# Prefer the side already opening up. On a tie keep right in
		# opposing traffic and let the faster follower pass on the left.
		var side := -signf(across)
		if player:
			side = -signf(lane + across) if absf(lane + across) > .02 else 1.0
		elif absf(across) < .13:
			side = -1.0 if facing > .5 and ahead > 0 else 1.0
		var clearance := .88 if player else .79
		var avoid := clampf(lane + across + side * clearance, -margin, margin)
		if side * (avoid - free) < 0:
			avoid = free
		goal = lerpf(free, avoid, weight)
		strongest = score
		avoid_player = player
		urgent = (1.0 - smoothstep(.70, 1.35, absf(ahead))) if absf(across) < .69 else 0.0
	if contacts >= 2:
		keep_right = 1.0
	if keep_right > 0.0 and not avoid_player:
		goal = lerpf(goal, minf(margin, .40), keep_right)
	# Cap lateral velocity, spending more of the stride sideways when
	# spawning almost shoulder to shoulder. A red light gives no stride.
	var change := (goal - lane) * (1.0 - exp(-step / .55))
	var lateral := lerpf(clampf(change, -.55 * step, .55 * step),
			clampf(goal - lane, -step, step), urgent)
	return lateral * direction


func _clearance(neighbours: Array) -> float:
	var room := INF
	var right := _axis.cross(Vector3.UP)
	var queue := INF
	var two_way := false
	for participant in neighbours:
		var other = participant
		if mode == "walk" and other.mode in ROAD_VEHICLES:
			# Wait on the kerb if a vehicle already occupies the zebra.
			# Once crossing, the walker has priority. The final box test
			# still prevents stepping through the side of a vehicle.
			if not approach.is_empty() and other.overlaps(approach, .2):
				room = minf(room, maxf(0.0, _kerb - .9))
			continue
		elif mode != "walk" and not other.crossing.is_empty():
			# Once someone steps out, reserve the crossing until they reach
			# the far kerb, including if the signal changes in the meantime.
			other = other.crossing
		var relative: Vector3 = other.at - at
		if relative.y >= height or relative.y <= -other.height:
			continue
		var ahead := relative.dot(_axis)
		var other_forward: Vector3 = other.forward
		var alignment := _axis.dot(other_forward)
		if relative.length_squared() < 18.0 * 18.0 and mode in ROAD_VEHICLES and other.mode in ROAD_VEHICLES:
			if alignment < .996 or absf(relative.dot(right)) > 2.4:
				var clearance: float = half_width + other.half_width + .48
				# Adjacent lanes usually separate here. Avoid sampling either
				# route or calling both actors again for a known pair of boxes.
				if direction > 0 and other.direction > 0:
					if not _extent_ready:
						_forecast_box()
					if not other._extent_ready:
						other._forecast_box()
					if not _forecast_extent.grow(clearance).intersects(other._forecast_extent):
						continue
				var priority := _yield_distance(other, clearance)
				room = minf(room, priority)
				if priority == INF:
					continue
		if mode == "walk" and other.mode == "walk" and ahead > -.85 and ahead < 5.5:
			two_way = two_way or (_axis.dot(other._axis) < -.5 and absf(relative.dot(right)) < 1.1)
			if crossing.is_empty() and _kerb > .7 and not approach.is_empty() and not other.crossing.is_empty() \
					and approach.at.distance_squared_to(other.crossing.at) < .25:
				if relative.length_squared() < 3.4 * 3.4 and other._axis.dot(approach.forward) * direction < 0:
					room = minf(room, maxf(0.0, _kerb - 1.10))
		if ahead <= 0.0:
			continue
		if mode == "walk" and other.mode in PEDESTRIANS:
			# The observer may occupy the entire pavement. Stop short
			# instead of steering onto the road or sliding in place.
			if other.mode == "player":
				var offset := relative.dot(right) + _lane * direction
				if absf(offset) + path.margin(along + ahead * direction) < half_width + other.half_width + .02:
					room = minf(room, maxf(0.0, ahead - .95))
			elif ahead > .32 and _axis.dot(other._axis) > .7 and absf(relative.dot(right)) < .7:
				# Do not overtake in a single-file section or squeeze a
				# second column into the queue at a crossing.
				queue = minf(queue, maxf(0.0, ahead - .96) + other.speed * other.speed / (2 * _brake))
			continue
		if mode == "walk" and absf(alignment) > .7:
			# A tangent to a curved kerb can point through the far end of
			# a parked vehicle whose actual side is clear of this walker.
			if absf(relative.dot(other_forward.cross(Vector3.UP))) > other.half_width + half_width + .25:
				continue
		var side := right.dot(other_forward)
		var across := absf(side)
		var other_width: float = other.half_width
		var other_length: float = other.half_length
		var width := half_width + other_width * absf(alignment) + other_length * across
		var lateral := relative.dot(right)
		# Already beside a flank. The normal constraint handles rubbing,
		# leaving room for longitudinal motion even on narrow streets.
		if physical and absf(lateral) >= width - .06 and ahead <= half_length + other_length:
			continue
		# Allow for the next step onto a crossing, including a walker who
		# arrived during the preceding phase and is still in the street.
		if other.mode == "walk" and mode != "walk":
			var predicted: float = lateral + side * other.speed * .9
			if absf(predicted) < absf(lateral):
				lateral = predicted
		if absf(lateral) >= width + .09:
			continue
		var gap := ahead - half_length - other_length * absf(alignment) - other_width * across
		if gap > 2.0 and mode != "walk":
			# The straight tangent may aim at a parked car or a different
			# lane beyond a bend. Check the actual route before braking.
			var turn := path.sample(along + gap * direction) - at
			if absf(lateral - turn.dot(right)) > width + .18:
				continue
		var leader := maxf(0.0, alignment * other.speed)
		var separation := .14 if mode == "walk" else _separation
		if mode != "walk" and other.mode == "walk":
			separation = 1.75
		if gap <= separation and absf(alignment) < .99 and other.mode != "walk":
			# The projection onto our own axes is conservative on bends.
			# If the footprints still diverge, creep up under the box test.
			if not overlaps(other, separation):
				gap = separation + .32
		var allowance := leader * leader / (2.0 * _brake)
		# Retain a personal time gap in moving traffic, reducing it to
		# bumper clearance in a queue as the leader comes to rest.
		allowance -= minf(allowance * .8, _headway * leader)
		room = minf(room, maxf(0.0, gap - separation) + allowance)
	if queue < room and (two_way or _zebra > .1 or path.margin(along) < .34):
		return queue
	return room


func _blocked(neighbours: Array, entering: bool):
	var vehicle := mode in ROAD_VEHICLES and crossing.is_empty()
	for other in neighbours:
		# The clearance search looks 29 metres ahead. Most participants in
		# that range cannot overlap the new pose even on its first axis.
		if vehicle and other.crossing.is_empty():
			var delta: Vector3 = other.at - at
			if absf(delta.dot(forward)) > half_length + other.half_length + other.half_width + .06:
				continue
		var pedestrian: bool = mode == "walk" and other.mode in PEDESTRIANS
		var occupied: bool = not pedestrian and entering and not crossing.is_empty() and other.overlaps(crossing, .1)
		var solid: bool = not physical or other.id == TRAIN or (other.active and not other.physical)
		if occupied or (solid and overlaps(other, .01 if pedestrian else .05)) or (mode != "walk" and not other.crossing.is_empty()
				and overlaps(other.crossing, .1)):
			return other
	return null


## Only unscheduled, open walks can give up a narrow spur. Prefer the
## person nearer a wider stretch. Leave room and time to turn just as
## at an ordinary terminus, and never reverse on a crossing or its apron.
func _retreat() -> float:
	if not _casual_walk or not crossing.is_empty() or metres - _last_turn < 3.0 or finished:
		return INF
	# A walker leaving a crossing keeps going. Someone approaching
	# through an unsignalled single-file alley may turn away from it.
	if _zebra > 0.0 and _kerb == INF:
		return INF
	for line in path.signals + path.reverse_signals:
		if absf(along - line.distance) < 2.0:
			return INF
	var distance := along - first if direction > 0 else last - along
	for d in range(1, 13):
		if d >= distance:
			break
		if path.margin(along - d * direction) >= .34:
			return d
	return distance


func _give_way(neighbours: Array, delta: float) -> void:
	if not _casual_walk or path.margin(along) >= .32:
		return
	_waiting += delta
	if _waiting < .8:
		return
	_waiting = 0.0
	var mine := _retreat()
	if mine == INF:
		return
	for other in neighbours:
		if other.mode != "walk" or _axis.dot(other._axis) > -.6 or other.finished:
			continue
		var gap: Vector3 = other.at - at
		if gap.length_squared() > .85 or gap.dot(_axis) <= 0.0:
			continue
		var theirs: float = other._retreat()
		if mine < theirs or (mine == theirs and number < other.number):
			_last_turn = metres
			finished = true
			dwell = .5
			return


func _personal_gap(neighbours: Array) -> float:
	var gap := .82 * .82
	for other in neighbours:
		if other.mode == "walk":
			gap = minf(gap, at.distance_squared_to(other.at))
	return gap


## In a crowd a person can prevent somebody else passing even while
## standing behind them. Test small steps on the actual curve. Only open
## the smallest personal gap, never step back across a kerb.
func _make_space(delta: float, neighbours: Array) -> bool:
	var stride := minf(.08, delta * .67)
	var best := _personal_gap(neighbours)
	if best >= .82 * .82 or path.margin(along) < .32 or stride < .0001:
		return false
	var origin := at
	var start := along
	var lane := _lane
	var facing := forward
	var stripe := crossing
	var target := start
	var offset := lane
	for option: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2(.7, .7), Vector2(-.7, .7)]:
		var s := start - option.y * stride * direction
		var margin := path.margin(s)
		_pose(s, clampf(lane + option.x * stride * direction, -margin, margin))
		var gap := _personal_gap(neighbours)
		if gap <= best + .00001 or stripe != crossing:
			continue
		forward = (at - origin).slide(Vector3.UP).normalized()
		if not _blocked(neighbours, false):
			best = gap
			target = along
			offset = _lane
			facing = forward
	_pose(target, offset)
	forward = facing
	if at == origin:
		return false
	metres += at.distance_to(origin)
	speed = at.distance_to(origin) / delta
	return true


## At merges, an approaching third pedestrian can obstruct the predicted
## detour. Try a shorter forward stride or a sidestep along the contact
## instead of waiting indefinitely for another actor to take the first step.
func _walk_step(step: float, neighbours: Array) -> float:
	var side := _side_step(step, neighbours)
	var origin := at
	var s := along
	var lane := _lane
	var heading := forward
	var right := _axis.cross(Vector3.UP) * direction
	var entering := crossing.is_empty()
	var away := 0.0
	for attempt in 3:
		match attempt:
			1: side = 0.0
			2: side = step * away
		var progress := sqrt(maxf(0.0, step * step - side * side))
		var next := s + progress * direction
		var margin := path.margin(next)
		_pose(next, clampf(lane + side, -margin, margin))
		var moved := at - origin
		moved.y = 0.0
		if attempt > 1 and moved.length_squared() < .0000001:
			continue
		forward = moved.normalized() if moved.length_squared() > .000001 else heading
		if neighbours.is_empty():
			return progress
		var obstacle = _blocked(neighbours, entering)
		if not obstacle:
			return progress
		if obstacle.mode != "walk":
			break
		if attempt == 0:
			away = 1.0 if right.dot(origin - obstacle.at) > 0.0 else -1.0
	return -1.0


func advance(delta: float, msec: int, neighbours: Array) -> void:
	if dwell > 0.0:
		dwell = maxf(0.0, dwell - delta)
		if dwell <= 0.0 and finished and mode in ["walk", "rail"]:
			finished = false
			direction *= -1
			_axis = -_axis
			forward = -forward
			_blocked_time = 0.0
		return
	if finished:
		return
	var end := INF if path.loop else (last - along if direction > 0 else along - first)
	var stop := end if path.stations.is_empty() else minf(end, path.next_station(along, direction))
	var limit := stop
	if not path.signals.is_empty() or not path.reverse_signals.is_empty():
		limit = minf(stop, path.red_light(along, direction, half_length, msec))
	if mode == "walk" and limit < 1.5 and limit < stop and not approach.is_empty():
		limit = minf(limit, maxf(0.0, _kerb - .9))
	if mode == "walk" and _blocked_time > .4 and limit > .01 and _make_space(delta, neighbours):
		_face_walk(delta)
		return
	var route_limit := limit
	if not neighbours.is_empty():
		limit = minf(limit, _clearance(neighbours))
	var previous := speed
	if limit > .00001:
		var target := _pace()
		if mode in ROAD_VEHICLES:
			var turn := forward.dot(path.heading(along + 5.0, _span))
			target = lerpf(4.0, target, smoothstep(.72, .99, turn))
		speed = move_toward(speed, target, delta * (_power if target > speed else _brake))
		speed = minf(speed, sqrt(2.0 * _brake * limit))
	else:
		speed = 0.0
	# Preserve scheduled stops and red lights. A sudden cut-in still
	# requires a finite braking distance before the impact solver takes over.
	if physical and mode != "walk" and limit < route_limit and speed < previous - delta * 8.5:
		speed = minf(previous - delta * 8.5, sqrt(2.0 * _brake * route_limit))
		limit = route_limit
	braking = speed + .002 < previous or speed < .1
	var step := minf(limit, speed * delta)
	if stop < .008 and stop <= limit:
		step = stop
	if step > 0.0:
		var old := along
		var old_lane := _lane
		var old_at := at
		var old_forward := forward
		var entering := crossing.is_empty()
		if mode == "walk":
			step = _walk_step(step, neighbours)
		else:
			var next := along + step * direction
			_pose(next, _preferred_lane(path.margin(next), metres + step))
			if not neighbours.is_empty() and _blocked(neighbours, entering):
				step = -1.0
		if step < 0:
			_pose(old, old_lane)
			forward = old_forward
			speed = 0.0
			braking = true
			_blocked_time += delta
			_give_way(neighbours, delta)
			return
		metres += at.distance_to(old_at)
		if mode == "walk":
			_face_walk(delta)
	_blocked_time = _blocked_time + delta if step < .00001 else 0.0
	if mode == "walk" and step < .00001 and stop > .01:
		_give_way(neighbours, delta)
	else:
		_waiting = 0.0
	if stop <= step + .00001:
		finished = end <= step + .00001
		speed = 0.0
		dwell = RAIL_DWELL if mode == "rail" else (3.2 if mode == "bus" else .5)
