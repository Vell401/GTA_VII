extends SceneTree

const Session := preload("res://scripts/game/session.gd")
const Signs := Session.Interactions.Signs
const Stops := Signs.Stops
const UP := Vector3.UP
var game: Session
var signs: Signs
var checks := 0
var errors: Array[String] = []


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)
	return ok


func _start(plan: Session.Document) -> bool:
	game = Session.new()
	preload("res://tools/game/interactions/session_slot.gd").isolate(game)
	root.add_child(game)
	if not _check(game.start(plan, false) == OK, "Start a disposable play copy"):
		game.free()
		return false
	root.focus_exited.disconnect(game._focus_lost)
	signs = null
	for provider in game.interactions._providers:
		if provider is Signs:
			signs = provider
	if not _check(signs != null, "Register the timetable provider"):
		game.free()
	return signs != null


func _finish(tag: String) -> void:
	if is_instance_valid(game):
		game.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print(tag, " ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _custom() -> Session.Document:
	var plan := Session.Document.new()
	var frame := Transform3D(Basis(UP, deg_to_rad(37)), Vector3(-71, 0, 62))
	for i in 2:
		plan.add_road("street_straight_32", frame * Vector3(32 * i, 0, 0), 37)
	for x in [20, 44]:
		plan.add_object("juniper_stop_post", frame * Vector3(x, .15, 5.86), 37)
	plan.add_object("juniper_stop_post", frame * Vector3(20, 8.15, 5.86), 37)
	plan.add_object("juniper_stop_post", frame * Vector3(20, .15, -5.86), 217)
	var points := []
	for x in [2, 62]:
		var point := frame * Vector3(x, 0, 1.8)
		points.append([point.x, point.y, point.z])
	plan.routes.append({"mode": "bus", "name": "Школьный маршрут", "points": points})
	return plan
