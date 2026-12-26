extends RefCounted

## The passenger map follows the actual directed trip. A navigation request
## for the same two addresses could take a different turn or skip the bay.
const Service := preload("res://scripts/game/interactions/rides/service.gd")
const Directory := preload("res://scripts/game/interactions/map/directory.gd")
const Icons := Directory.Icons
const STOP := Directory.Places.Kind.STOP
var color := Icons.tint(STOP)
var leg: Service.Stops.Leg
var bounds: Rect2
var landing: Vector2
var points := PackedVector2Array()
var remaining := 0.0


func sync(session: Node) -> bool:
	var trip: Service.Trip = session.interactions.rides.trip if is_instance_valid(session) else null
	if not trip:
		if not leg:
			return false
		leg = null
		points.clear()
		return true
	var changed := leg != trip.leg or landing != _xz(trip.landing)
	if changed:
		leg = trip.leg
		landing = _xz(trip.landing)
		bounds = Rect2(landing, Vector2.ZERO).expand(_xz(trip.boarding))
		var count := clampi(ceili(leg.metres / 1.5), 1, 2048)
		points.resize(count + 1)
		for i in count + 1:
			var along := leg.origin.along + leg.metres * i / count
			points[i] = _xz(session.district.motion.to_global(trip.bus.path.sample(along)))
			bounds = bounds.expand(points[i])
	var before := roundi(remaining)
	remaining = leg.metres
	if not session.interactions.rides.waiting:
		remaining = minf(leg.metres, Service.Trip.distance(trip.bus, leg.destination))
	return changed or before != roundi(remaining)


static func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func draw_line(canvas: CanvasItem, projection: Transform2D) -> void:
	if remaining <= .02:
		return
	var start := (1.0 - remaining / leg.metres) * (points.size() - 1)
	var line := points.slice(mini(floori(start), points.size() - 2))
	line[0] = line[0].lerp(line[1], fmod(start, 1.0))
	line = projection * line
	canvas.draw_polyline(line, Icons.INK, 6, true)
	canvas.draw_polyline(line, color, 3.5, true)


func draw_stop(canvas: CanvasItem, anchor: Vector2, frame: Rect2, expanded: bool,
		occupied: Array[Rect2], label: Callable) -> void:
	if not frame.has_point(anchor):
		return
	# Reserve story, shift and manual pins first. Share the same layout
	# rules as the directory, including leaders to an offset symbol.
	var marker := Directory._position(anchor, frame, occupied, expanded)
	if not marker.is_finite():
		return
	if marker != anchor:
		canvas.draw_line(anchor.move_toward(marker, 12), marker, color, 2.0, true)
	if expanded:
		Icons.draw(canvas, marker, STOP, true)
		for offset: float in [-29, 29]:
			if label.call(occupied, marker + Vector2(0, offset), "Высадка · " + leg.destination.title, 15, color):
				break
	else:
		canvas.draw_circle(marker, 7, Icons.INK, true, -1, true)
		canvas.draw_circle(marker, 4, color, true, -1, true)
