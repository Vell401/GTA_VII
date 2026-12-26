extends SceneTree

## Exercise the same session, keyboard path, chase camera and focus checks
## as a visit from the city editor. Coordinates below are in the villa.
const Game := preload("res://scripts/game/session.gd")
const Controls := preload("res://locations/casa_de_la_garza/scripts/island_interactions.gd")
const ORIGIN := Vector3(555, 6.06, -1263)
const STEP := 1.0 / 60.0

class Door extends Node3D:
	var uses := 0

	func speed_kmh() -> float:
		return 0.0

	func can_exit() -> bool:
		return true

	func can_toggle_door() -> bool:
		return true

	func toggle_door() -> void:
		uses += 1

	func access_points() -> Array:
		return [Vector3(.1, 0, 0)]

var game := Game.new()
var player: Game.Player
var hub: Game.Interactions
var house: Node3D
var failures: Array[String] = []
var checks := 0
var walks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("%s  feet=%s  target=%s" % [label, house.to_local(player.global_position),
				hub.current.get("id", "-")])


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	root.push_input(event, true)


func _tap() -> void:
	_key(KEY_E, true)
	_key(KEY_E, false)


func _arrive(feet: Vector3, aim: Vector3, first := true) -> void:
	if player.first_person != first:
		player.toggle_view()
	player.spawn_at(house.to_global(feet + Vector3.UP * .028), house.to_global(aim))
	await _frames(8)


func _use(slot: String) -> void:
	var target_id: String = hub.current.get("id", "")
	_check(slot in target_id and hub.prompt.marker.visible, "In view " + slot)
	if not slot in target_id:
		print("MISSING ", slot, "  direct=", house.interaction_hint(player),
				" cam=", house.to_local(player.camera.global_position))
		return
	_check(hub.current.hint == house.interaction_hint(player).trim_prefix("E · "), "One E label " + slot)
	_tap()
	_check(not paused and not hub.menu.visible, "Quick tap " + slot)


func _walk(points: Array) -> void:
	for point: Vector2 in points:
		var to := house.to_global(Vector3(point.x, 0, point.y))
		for tick in 2400:
			var delta := (to - player.global_position).slide(Vector3.UP)
			if delta.length() < .045:
				walks += 1
				break
			player._move(delta.normalized(), false, STEP)
			if tick == 2399:
				_check(false, "Walk to " + str(point))
				return
	await _frames(12)


func _courtyard() -> void:
	var start := Vector3(5.4, 0, 11)
	var button := Vector3(6.6, 1.25, 10.6)
	await _arrive(Vector3(0, .055, 41), button)
	_check(hub.current.is_empty(), "No interaction at the gate")
	await _walk([Vector2(0, 12), Vector2(5.4, 11)])
	await _arrive(start, start + Vector3(-3, 1.65, 1))
	_check(hub.current.is_empty(), "Ignore controls behind the camera")
	_tap()
	_check(not house.pool_open and not hub.menu.visible, "Empty tap leaves the pool closed")
	await _arrive(start, button, false)
	_check("pool.0" in hub.current.get("id", ""), "Chase camera finds the outside panel")
	_key(KEY_E, true)
	await _frames(26)
	_key(KEY_E, false)
	_check(hub.menu.visible and paused, "Holding opens the standard picker")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _frames(8)
	_check(not paused and not house.pool_open, "Back cancels without using the panel")
	var vehicle := Door.new()
	house.add_child(vehicle)
	vehicle.position = house.to_local(player.global_position) - Vector3(.1, 0, 0)
	vehicle.add_to_group(&"game_transport")
	await _frames(8)
	_check(player.door_in_reach() and hub.current.is_empty(), "Door takes priority over panel")
	_tap()
	await _frames(3)
	_check(vehicle.uses == 1 and not house.pool_open, "Vehicle gets E exactly once")
	vehicle.free()
	await _arrive(start, button)
	_key(KEY_E, true)
	await _arrive(Vector3(0, .055, 40), button)
	_key(KEY_E, false)
	_check(not house.pool_open, "Release outside reach cannot move the pool")
	await _arrive(start, button)
	_use("pool.0")
	await _frames(205)
	_check(is_equal_approx(house.pool_amount, 1), "Pool opens")
	await _arrive(start, button)
	_use("pool.0")
	await _frames(9)
	var frozen: float = house.pool_amount
	await _arrive(Vector3(0, -.52, 7.7), button)
	await _frames(13)
	_check(is_equal_approx(house.pool_amount, frozen), "Pool stops above occupied ramp")
	await _arrive(start, button)
	await _frames(205)
	_check(is_zero_approx(house.pool_amount), "Pool resumes when clear")
	_use("pool.0")
	await _frames(205)


func _below() -> void:
	var initial_mask := player.camera.cull_mask
	player.camera.set_cull_mask_value(19, false)
	var outside := player.camera.cull_mask
	await _walk([Vector2(0, 10.5), Vector2(0, -5.5), Vector2(6.7, -5.5), Vector2(7.5, 3.0)])
	_check(absf(house.to_local(player.global_position).y + 4.8) < .1, "Reach restoration studio")
	await _arrive(Vector3(7.5, -4.8, 3), Vector3(7.7, -3.55, 4))
	_use("pool.1")
	await _frames(205)
	_check(is_zero_approx(house.pool_amount) and player.camera.cull_mask == house.ESTATE_LAYER,
			"Closed pool hides the island in the studio")
	var other := Camera3D.new()
	game.district.add_child(other)
	other.global_position = house.to_global(Vector3(0, 4, 18))
	other.make_current()
	await _frames(6)
	_check(player.camera.cull_mask == outside, "Changing the active view restores the previous camera")
	player.camera.make_current()
	other.free()
	await _frames(6)
	_check(player.camera.cull_mask == house.ESTATE_LAYER, "Return to enclosed camera")
	await _arrive(Vector3(0, .055, 41), Vector3(0, 1, 30))
	_check(player.camera.cull_mask == outside and hub.current.is_empty(), "Leave closed studio for the gate")
	await _arrive(Vector3(7.5, -4.8, 3), Vector3(7.7, -3.55, 4))
	_check(player.camera.cull_mask == house.ESTATE_LAYER, "Return to closed studio")
	_use("pool.1")
	await _frames(204)
	_check(player.camera.cull_mask == outside, "Island mask restored")
	player.camera.cull_mask = initial_mask
	await _walk([Vector2(6.7, 5.75), Vector2(11.22, 6.91)])
	await _arrive(Vector3(11.22, -4.8, 6.91), Vector3(12.1, -3.4, 5.75))
	_use("glasshouse.0")
	await _frames(122)
	_check(house.secrets.fraction("glasshouse") > .999, "Glasshouse opens")
	await _walk([Vector2(11.25, 5.75), Vector2(14.05, 5.75), Vector2(20.18, 5.75), Vector2(20.18, -6.95)])
	await _arrive(Vector3(20.18, -4.8, -6.95), Vector3(20.18, -3.55, -8.38))
	_use("heron_clock")
	_check(house.glasshouse.awake, "Heron starts")
	await _walk([Vector2(20.18, 5.75), Vector2(24.32, 5.75), Vector2(24.32, 10.72)])
	await _arrive(Vector3(24.32, -4.8, 10.72), Vector3(25.87, -2.8, 10.72))
	_use("moon_negative")
	_check(house.glasshouse.developed, "Photograph revealed")
	await _walk([Vector2(24.32, 5.75), Vector2(14.05, 5.75), Vector2(14.03, 7.0)])
	await _arrive(Vector3(14.03, -4.8, 7), Vector3(12.7, -3.45, 6.5))
	_use("glasshouse.1")
	await _frames(122)
	_check(house.secrets.fraction("glasshouse") < .001, "Close glasshouse from inside")
	_use("glasshouse.1")
	await _frames(122)
	await _walk([Vector2(14.03, 5.75), Vector2(6.75, 5.75), Vector2(6.75, -5.3), Vector2(-5.0, -5.3),
			Vector2(-5, 9.12), Vector2(-10.95, 9.12), Vector2(-11.2, 10.36)])
	await _arrive(Vector3(-11.2, -4.8, 10.36), Vector3(-12.4, -3.63, 9.57))
	_use("bunker.0")
	await _frames(187)
	_check(house.secrets.fraction("bunker") > .999, "Refuge opens")
	await _walk([Vector2(-11.24, 8.95), Vector2(-15.3, 8.95), Vector2(-20, 8.95), Vector2(-24.9, 7.05)])
	_check(absf(house.to_local(player.global_position).y + 6) < .1, "Refuge floor")
	await _arrive(Vector3(-24.9, -6, 7.05), Vector3(-25.58, -4.42, 7.07))
	_use("bunker_radio")
	_check(house.bunker.running, "Radio on")
	await _frames(8)
	_use("bunker_radio")
	_check(not house.bunker.running, "Radio off")
	await _arrive(Vector3(-15.3, -4.8, 10.7), Vector3(-14.53, -3.56, 9.45))
	_use("bunker.1")
	await _frames(14)
	var midway: float = house.secrets.fraction("bunker")
	await _arrive(Vector3(-13.05, -4.8, 8.95), Vector3(-12, -3.56, 9.45))
	_check(is_equal_approx(house.secrets.fraction("bunker"), midway), "Refuge stops in occupied opening")
	await _arrive(Vector3(-15.3, -4.8, 10.7), Vector3(-14.53, -3.56, 9.45))
	await _frames(185)
	_check(is_zero_approx(house.secrets.fraction("bunker")), "Refuge closes when clear")
	_use("bunker.1")
	await _frames(185)
	await _walk([Vector2(-15.3, 8.95), Vector2(-11.15, 8.95), Vector2(-5, 9.12),
			Vector2(-5, -5.3), Vector2(0, -5.3), Vector2(0, 11.2)])
	_check(absf(house.to_local(player.global_position).y) < .1, "Back to the courtyard")


func _inside() -> void:
	await _arrive(Vector3(24.6, 0, 5.7), Vector3(25.3, 1.25, 6.1))
	_use("archive.0")
	await _frames(100)
	await _walk([Vector2(21.3, 5.6), Vector2(21.3, 10.2), Vector2(24.3, 10.2)])
	await _arrive(Vector3(24.3, 0, 10.2), Vector3(25.3, 1.25, 10))
	_use("archive.1")
	await _frames(100)
	_check(is_zero_approx(house.shelf_amount), "Archive closed from inside")
	_use("archive.1")
	await _frames(100)
	await _walk([Vector2(21.3, 10.2), Vector2(21.3, 5.6)])
	await _arrive(Vector3(-13.72, 0, -24.86), Vector3(-13.19, 1.37, -25.58))
	_use("armory.0")
	await _frames(110)
	await _walk([Vector2(-13.05, -26.25), Vector2(-13.05, -28.18)])
	await _arrive(Vector3(-12.42, 0, -28.20), Vector3(-12.31, 1.36, -26.91))
	_use("armory.1")
	await _frames(12)
	var moving: float = house.secrets.fraction("armory")
	await _arrive(Vector3(-13.05, .03, -26.25), Vector3(-13, 1, -25))
	_check(is_equal_approx(moving, house.secrets.fraction("armory")), "Wardrobe pauses in occupied opening")
	await _arrive(Vector3(-12.42, 0, -28.20), Vector3(-12.31, 1.36, -26.91))
	await _frames(110)
	_check(house.secrets.fraction("armory") < .001, "Wardrobe closes when clear")
	await _arrive(Vector3(-11.49, 0, -31.31), Vector3(-10.51, .72, -31.32))
	_use("armory_drawer")
	await _frames(62)
	_check(house.secrets.fraction("armory_drawer") > .999, "Drawer opens")
	_use("armory_drawer")
	await _frames(62)
	_check(house.secrets.fraction("armory_drawer") < .001, "Drawer relocks")
	await _arrive(Vector3(-12.42, 0, -28.20), Vector3(-12.31, 1.36, -26.91))
	_use("armory.1")
	await _frames(110)
	await _walk([Vector2(-13.05, -26.62), Vector2(-13.72, -24.86)])
	await _arrive(Vector3(21.3, 0, -25.03), Vector3(21.02, 1.07, -26.1))
	_use("record")
	_check(house.activities.record_on, "Platter starts")
	await _frames(8)
	_use("record")
	_check(not house.activities.record_on, "Platter stops")
	await _arrive(Vector3(-33.58, 0, -21.86), Vector3(-34.78, 1.09, -22.05))
	_use("tap")
	await _frames(12)
	_check(house.activities.volume > 0, "Faucet runs")
	_use("tap")
	_check(not house.activities.tap_on, "Faucet shuts")
	await _arrive(Vector3(0, .055, 41), Vector3(0, 1, 30))
	_check(hub.current.is_empty() and not hub.prompt.marker.visible, "No stale marker at the gate")


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	var doc := Game.Document.new()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if doc.load_json(args[0]) != OK:
			push_error(doc.load_problem)
			quit(2)
			return
	else:
		doc.terrain.append({"op": "flatten", "center": [555, -1263], "size": [112, 124], "height": 6.0})
		doc.add_object(Controls.ID, ORIGIN, 180)
	game.drive_prefs_path = ""
	root.add_child(game)
	if game.start(doc, false) != OK:
		push_error("Cannot create island interaction scene")
		quit(2)
		return
	player = game.player
	hub = game.interactions
	var plan := game.district.plan
	for i in plan.objects.size():
		if plan.objects[i].id == Controls.ID:
			house = plan.node_for("object", i)
			break
	if not is_instance_valid(house):
		push_error("Missing villa in play plan")
		quit(2)
		return
	await _frames(6)
	_check(house.visitor == player and house.secrets.visitor == player, "Play copy tracks the real visitor")
	if args.size() > 1:
		var drive: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		var first := Game.Document.Layout.point(drive.points.front())
		player.spawn_at(first + Vector3.UP * .02, house.to_global(Vector3(0, 1.65, 30)))
		await _frames(6)
		var walk: Array[Vector2] = []
		for v in drive.points:
			var at := house.to_local(Game.Document.Layout.point(v))
			walk.append(Vector2(at.x, at.z))
		walk.append(Vector2(0, 53.75))
		walk.append(Vector2(0, 41))
		await _walk(walk)
		_check(absf(house.to_local(player.global_position).y - .055) < .05, "Street to flagstone drive")
	await _courtyard()
	await _below()
	await _inside()
	for sound in house.find_children("*", "AudioStreamPlayer3D", true, false):
		sound.stop()
	game.free()
	for tick in 15:
		OS.delay_msec(12)
		await process_frame
	print("GARZA_ISLAND_INTERACTIONS ", checks, " checks ", walks, " waypoints ", failures.size(), " failures ", failures)
	quit(0 if failures.is_empty() else 1)
