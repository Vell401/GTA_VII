extends "res://scripts/life/pedestrians.gd"

## Café visitors share the existing walking cast, seated in place. The GLB
## remains the only collision object. The open -Z side is for the waiter.
const TABLES := {"centro_cafe_terrace": true, "azahar_trattoria": true}
# Seat X, Z and yaw from tools/streetscape/designs/centro_cafe_terrace.py.
const CHAIRS := [Vector3(-.734, .018, -78.), Vector3(.718, -.037, 96.), Vector3(.024, .758, -8.)]
const CUTS := [Cast.Look.BRETON, Cast.Look.CLUB, Cast.Look.VARSITY, Cast.Look.BARISTA,
		Cast.Look.VISITOR, Cast.Look.RUNNER, Cast.Look.MARINER]
const REACH := 84.0

class Patron extends Walker:
	func express(clock: float, pace: float, strain := 0.) -> void:
		super.express(clock, pace, strain)
		if activity != 1:
			return
		# A short sentence follows the hand, with pauses between phrases.
		var t := clock * (1. + .086 * sin(phase)) + phase
		var beat := fposmod(t, 5.4)
		var phrase := smoothstep(.34, .68, beat) - smoothstep(1.6, 2.0, beat)
		phrase += smoothstep(2.42, 2.76, beat) - smoothstep(3.21, 3.78, beat)
		jaw = phrase * (.255 + .145 * sin(t * 18.) + .085 * sin(t * 7.3))
		brow += .21 * phrase
		smile += .12 * phrase


class Party:
	var table: Node3D
	var placement: Transform3D
	var guests: Array[Walker] = []

	func live() -> bool:
		return is_instance_valid(table) and table.is_inside_tree() and table.is_visible_in_tree() \
				and table.transform.is_equal_approx(placement) and not table.is_queued_for_deletion()


var tables: Array = []
var _cells: Dictionary[Vector2i, Array] = {}
var _last_eye := Vector3.INF


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / REACH), floori(point.z / REACH))


## Reordering a block must not reshuffle the party on the next street.
## Keep ordinary residential patios quieter than the shopping courts.
static func seats(at: Transform3D, court: bool) -> int:
	var scale := at.basis.y.length()
	if scale < .93 or scale > 1.055 or at.basis.y.normalized().y < .9999:
		return 0
	var key := hash(at.origin.snapped(Vector3.ONE * .01))
	if posmod(key, 100) >= (72 if court else 31):
		return 0
	var size := posmod(key >> 8, 10)
	return 1 if size < 3 else (3 if size == 9 else 2)


func place(sites: Array) -> void:
	tables = sites
	for site: Array in sites:
		var party := Party.new()
		party.table = site[0]
		party.placement = site[1]
		_cells.get_or_add(_cell(party.placement.origin), []).append(party)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(party.placement.origin.snapped(Vector3.ONE * .01))
		var count: int = site[2]
		var first := rng.randi_range(0, CUTS.size() - 1)
		var chair := rng.randi_range(0, 2) if count == 1 else 0
		var stride := rng.randi_range(1, CUTS.size() - 1)
		var speaker := rng.randi_range(0, count - 1) if count > 1 else -1
		for i in count:
			var slot := (first + stride * i) % CUTS.size()
			var activity := 1 if i == speaker else rng.randi_range(2, 3)
			if count == 1 and activity == 3:
				activity = 5
			var guest := _guest(rng, CUTS[slot], party.placement, CHAIRS[chair + i], activity)
			guest.index = _people.size()
			_people.append(guest)
			party.guests.append(guest)
	_batches.setup(self, _people)
	set_physics_process(not _people.is_empty())


func _guest(rng: RandomNumberGenerator, cut: int, pose: Transform3D, chair: Vector3, activity: int) -> Walker:
	var guest := Patron.new()
	guest.wear(cut)
	guest.idle = true
	guest.seated = true
	guest.phase = rng.randf_range(0., TAU)
	guest.width = rng.randf_range(.94, 1.075)
	var build := rng.randf_range(.965, 1.032)
	guest.scale = build * pose.basis.y.length()
	guest.seat_height = .459 / build
	guest.table_height = .765 / build
	guest.at = pose * Vector3(chair.x, 0., chair.y)
	guest.heading = (pose.basis * Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(chair.z))).normalized()
	guest.activity = activity
	guest.prop = {2: 0, 5: 2}.get(guest.activity, -1)
	guest.top = guest.top.lerp(COLORS[rng.randi_range(0, COLORS.size() - 1)], .72)
	guest.skin = guest.skin.lerp(SKINS[rng.randi_range(0, SKINS.size() - 1)], .41)
	guest.hair = guest.hair.lerp(HAIR[rng.randi_range(0, HAIR.size() - 1)], .45)
	guest.head_shape = rng.randi_range(0, 5)
	if cut == Cast.Look.BRETON and rng.randf() < .5:
		guest.haircut = 3
	return guest


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	_time += delta
	_frame += 1
	var eye := to_local(camera.global_position)
	if eye.distance_squared_to(_last_eye) < 1. and (_frame % 2 or (_nearby.is_empty() and _frame % 12)):
		return
	_last_eye = eye
	var center := _cell(eye)
	_begin_frame(0.)
	for x in range(center.x - 1, center.x + 2):
		for z in range(center.y - 1, center.y + 2):
			for party: Party in _cells.get(Vector2i(x, z), []):
				var distance := eye.distance_squared_to(party.placement.origin)
				if distance > REACH * REACH or not party.live():
					continue
				for guest: Walker in party.guests:
					guest.submit(guest.at, guest.heading, 0., 0., distance, _nearby, _batches.distant)
	finish_walkers(eye, delta * 2.)


## Probing from above would land shoes on the table top. The chair feet
## and the pavement are coplanar in the local coordinates of both designs.
func _support(_space: PhysicsDirectSpaceState3D, sole: Vector3) -> Dictionary:
	return {"position": sole, "normal": Vector3.UP}
