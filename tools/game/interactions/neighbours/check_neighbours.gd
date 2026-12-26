extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Document := Session.Document
const Provider := preload("res://scripts/game/interactions/neighbours/provider.gd")
const Actor := Provider.Actor

var game: Session
var neighbours: Provider
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func _run() -> void:
	_check(Provider._directions("Юг", Vector3.BACK * 1500.).contains("1,5 км к югу"),
			"Compass follows the overhead map and formats kilometres")
	_check(Provider._directions("Мост", Vector3.UP * 8.).contains("выше"),
			"Identify a place directly overhead by level")
	await _mixed()
	await _marea()
	for i in 12:
		OS.delay_msec(12)
		await process_frame
	print("NEIGHBOURS_CHECK ", JSON.stringify({"checks": checks, "errors": failures}))
	quit(0 if failures.is_empty() else 1)


func _start(doc: Document) -> bool:
	game = Session.new()
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	var ok := game.start(doc, false) == OK
	_check(ok, "Load game")
	if not ok:
		game.free()
		return false
	neighbours = null
	for provider in game.interactions._providers:
		if provider is Provider:
			neighbours = provider
	_check(neighbours != null, "Register walking interactions in both play modes")
	if not neighbours:
		game.free()
	return neighbours != null


func _ticks(frames: int) -> void:
	for i in frames:
		await physics_frame


func _key(code: Key, pressed := true) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = pressed
	root.push_input(key, true)


func _approach(actor: Actor) -> Dictionary:
	var at := game.district.motion.to_global(actor.at)
	game.player.spawn_at(at - actor.forward * 1.48 + Vector3.UP * .02, at + Vector3.UP * 1.53)
	await _ticks(8)
	var target := game.interactions.current
	_check(target.get("actor") == actor, "Select a real walking subject")
	return target if target.get("actor") == actor else {}


func _exchange(actor: Actor) -> void:
	var target := await _approach(actor)
	if target.is_empty():
		return
	var origin := actor.at
	var progress := actor.along
	var person := neighbours._people[actor]
	_key(KEY_E)
	_key(KEY_E, false)
	await _ticks(41)
	_check(not paused and game.interactions.prompt.speaker == target.id, "Tap E shows one contextual reply in the world")
	_check(actor.at.distance_to(origin) < .02 and actor.along == progress and actor.speed == 0,
			"A response holds travel without moving the collision body")
	var facing := (game.player.global_position - actor.at).slide(Vector3.UP).normalized()
	_check(person.attention != null and person._facing.dot(facing) > .85 and person.jaw > .01,
			"Turn and speak even to somebody arriving from behind")
	_check(person.camera_fade < 0., "Never mask the active speaker")
	await _ticks(215)
	_check(not paused and not person.attention and actor.metres > 0 and actor.at.distance_to(origin) > .3,
			"Resume gait without another key")


func _mixed() -> void:
	var doc := Document.new()
	doc.add_road("street_straight_32", Vector3.ZERO)
	doc.add_road("street_straight_32", Vector3(0, 0, 1000))
	doc.routes.append({"mode": "walk", "points": [[2, .15, 5.4], [30, .15, 5.4]]})
	doc.presentation.walkers = [{"points": [[2, 8.15, 5.4], [30, 8.15, 5.4]], "lane": .05, "count": 1}]
	doc.add_object("juniper_stop_post", Vector3(22, .15, 4.55))
	doc.add_object("juniper_stop_post", Vector3(11, 24.15, 4.55))
	if not _start(doc):
		return
	await _ticks(5)
	var city := game.district.motion
	_check(not game.outing and city and city._crowd and city._contacts.promenade, "Both walking groups on a custom plan")
	if not city or not city._crowd:
		game.free()
		return
	var actor := city.actors[0]
	var upper := city._contacts.promenade.walkers[0]
	await _cross_camera(actor, upper)
	await _exchange(actor)
	var high := upper.at
	_check(neighbours.nearby(high).any(func(t): return t.actor == upper), "The upper deck walker is active")
	_check(neighbours.nearby(high - Vector3.UP * 8.).all(func(t): return t.actor != upper),
			"Identical plan coordinates on a different level never offer a greeting")
	var crossing := actor.crossing
	actor.crossing = {"at": actor.at}
	_check(neighbours.nearby(actor.at).all(func(t): return t.actor != actor), "Do not stop someone on a crossing")
	actor.crossing = crossing
	await _directions(actor)
	await _interrupt(actor)
	if not (await _approach(actor)).is_empty():
		_key(KEY_E)
		_key(KEY_E, false)
		await _ticks(30)
		var speaker := neighbours._people[actor]
		_check(neighbours._speaker == actor and speaker.attention != null, "Speaking before returning home")
		game.district.home.origin = Vector3(10, .16, 1005.4)
		game.return_home()
		await _ticks(4)
		_check(not neighbours._speaker and not speaker.attention, "Never resume a distant reply on a later close-up")
	_check(not paused and not FileAccess.file_exists(game.campaign_directory.path_join("slot-marea.json")),
			"Free-play exchanges never open a campaign")
	game.free()


## Place the shoulder camera in the path of a real walker without changing
## their route. A second route runs overhead at the same address.
func _cross_camera(actor: Actor, upper: Actor) -> void:
	var city := game.district.motion
	var group := city._crowd
	var visitor := game.player
	var person := neighbours._people[actor]
	var forward := Vector3.RIGHT if actor.at.x < 16. else Vector3.LEFT
	var right := forward.cross(Vector3.UP)
	var boom := visitor.camera.WALK_BOOM
	var eye := forward + Vector3.UP * (visitor.camera.EYE + .45 * (1.-person.scale))
	for side: float in [.56, 0.]:
		var feet := city.to_global(actor.at) + forward*boom.z + right*(side-boom.x)
		visitor.spawn_at(feet, feet + eye)
		await _ticks(3)
		if side > 0.:
			_check(person.camera_fade > 0. and person.camera_fade < 1., "Gradual coverage alongside the lens")
	var row := group._nearby.find(person)
	var body := group._batches._close_body[person.look]
	var hair := group._batches._close_hair[person.haircut]
	_check(row >= 0 and group._batches._poses.get_pixel(1, row).a == 0. and body.applied and hair.applied,
			"Hair and clothing share the covered pose at the lens")
	_check(neighbours._people[upper].camera_fade < 0., "Leave the upper deck visible")
	_key(KEY_I)
	await _ticks(4)
	_check(paused and game.interactions.menu.visible and person.camera_fade == 1., "Freeze coverage in the inventory")
	_key(KEY_ESCAPE)
	visitor.toggle_view()
	await _ticks(3)
	_check(not paused and person.camera_fade < 0. and not body.applied and not hair.applied,
			"Restore the normal street materials on switching to first person")
	visitor.toggle_view()


func _directions(actor: Actor) -> void:
	var target := await _approach(actor)
	if target.is_empty():
		return
	var map := game.ui.minimap
	var manual := Vector2(26., -5.)
	var task := Vector3(30, .15, 5.4)
	map.set_objective(task, "Test")
	map.set_waypoint(manual)
	_key(KEY_E)
	await _ticks(25)
	_key(KEY_E, false)
	var menu := game.interactions.menu
	_check(paused and menu.visible and actor.speed == 0, "Holding E keeps the selected speaker")
	var items: Array = menu._actions
	_check(items.all(func(item): return item.id not in ["Банкомат", "Магазин"]),
			"Never invent places missing from a plan")
	var choice := items.find_custom(func(a): return a.id == "Остановка")
	_check(choice >= 0, "Directions use the live stop list")
	if choice < 0:
		_key(KEY_ESCAPE)
		return
	var place: Dictionary = items[choice].place
	_check(place.approach.y < 1 and place.approach.x > 20, "Choose the genuinely nearer stop in 3D")
	for i in choice:
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(menu.visible and map.navigation.manual() == manual, "Keep a manual pin until confirmed")
	_key(KEY_ESCAPE)
	_check(menu.visible and map.navigation.manual() == manual and map.navigation.objective == task,
			"Declining replacement retains both original markers")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_check(not paused and not menu.visible and map.navigation.objective == task,
			"Confirming a direction never cancels a story objective")
	_check(map.navigation.manual().is_equal_approx(Vector2(place.approach.x, place.approach.z)),
			"Mark the approach, not the centre of a prop")
	await _ticks(7)
	_check(game.interactions.prompt.speaker == target.id and game.interactions.prompt._message.text.contains(place.title),
			"Directions name the real stop")
	map.clear_objective()


func _interrupt(actor: Actor) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.10, 4., 4.)
	wall.add_child(shape)
	wall.position = actor.at.lerp(game.player.global_position, .5) + Vector3.UP
	game.district.add_child(wall)
	await _ticks(9)
	_check(neighbours._speaker == null and game.interactions.current.get("actor") != actor,
			"A solid wall ends a reply and prevents calling through it")
	wall.free()
	await _ticks(6)
	var target := await _approach(actor)
	if target.is_empty():
		return
	_key(KEY_E)
	actor.reaction = Actor.Reaction.new()
	actor.reaction.hit(Vector3.LEFT * 5.)
	await _ticks(5)
	_key(KEY_E, false)
	_check(actor.reaction and actor.reaction.locked and neighbours._speaker == null and
			not neighbours._people[actor].attention, "An impact wins over the conversation")
	_check(game.interactions.current.get("actor") != actor and not paused, "No menu for a fallen walker")
	await _ticks(130)
	_check(not actor.reaction, "Normal recovery continues after interruption")


func _marea() -> void:
	if not _start(null):
		return
	await _ticks(8)
	var city := game.district.motion
	var original := game.outing.store.history()
	var people_count := city._contacts.promenade.walkers.size() + city._crowd._people.size()
	_check(neighbours._people.size() == people_count, "Exclude contacts, witnesses and traffic from the full district")
	var actor := city._contacts.promenade.walkers[0]
	await _exchange(actor)
	var target := await _approach(actor)
	if not target.is_empty():
		var stage: String = game.outing.state.stage
		game.outing.state.stage = "pursuit"
		_check(neighbours.nearby(actor.at).is_empty(), "No conversation during a pursuit")
		game.outing.state.stage = stage
		game.set_time_minutes(19 * 60 + 30)
		var reply := neighbours.perform(target, {"id": "time"}, 0)
		_check(reply.message.contains("19:30"), "Read the district clock")
		game.set_time_minutes(16 * 60)
		_key(KEY_E)
		game.player.spawn_at(game.district.home.origin, game.district.home.origin + Vector3.FORWARD)
		await _ticks(8)
		_key(KEY_E, false)
		_check(not neighbours._speaker and not paused and not game.interactions.menu.visible, "Walking away cancels a hold")
	_check(game.outing.store.history() == original, "No receipt or campaign progress for a conversation")
	game.free()
