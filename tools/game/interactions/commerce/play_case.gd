extends SceneTree

## Shared keyboard and travel harness. The city copy, clothing and campaign
## are isolated. Add -- --capture [--evening] for the visual checkpoints.
const Session := preload("res://scripts/game/session.gd")
const Provider := preload("res://scripts/game/interactions/commerce/provider.gd")
const Menu := Session.Interactions.Menu
const WARMUP := 14
var folder := "res://.godot/interactions-26/shop-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var game: Session
var commerce: Provider
var menu: Menu
var checks := 0
var errors: Array[String] = []
var capture := ""
var evening := false
var _tag := "shop"


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)
	return ok


func _run(campaign: Callable, plan: Callable, suite: String, tag := "shop") -> void:
	_tag = tag
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var headless := DisplayServer.get_name() == "headless"
	if headless:
		root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	evening = "--evening" in args
	if "--capture" in args and not headless:
		var renderer := RenderingServer.get_current_rendering_method()
		capture = "res://.godot/interactions-26/capture/%s-%s-%s-%dx%d" % [
				_tag, "evening" if evening else "day", renderer, root.size.x, root.size.y]
		DirAccess.make_dir_recursive_absolute(capture)
		print(_tag.to_upper(), "_CAMERA ", renderer, " ", root.size, " ", RenderingServer.get_video_adapter_name(),
				" warmup_frames=", WARMUP, " folder=", ProjectSettings.globalize_path(capture))
	if _start(null):
		await campaign.call()
		if is_instance_valid(game):
			game.free()
	if errors.is_empty():
		await plan.call()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	for block in 10:
		OS.delay_msec(12)
		await process_frame
	print(suite, " ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _start(plan: Session.Document, expect_bank := true) -> bool:
	game = Session.new()
	game.drive_prefs_path = ""
	game.campaign_directory = folder
	if "wardrobe_path" in game:
		game.set("wardrobe_path", folder.path_join("plan-look.json" if plan else "wardrobe.json"))
	root.add_child(game)
	if not _check(game.start(plan, evening) == OK, "Start a disposable city"):
		game.free()
		return false
	root.focus_exited.disconnect(game._focus_lost)
	commerce = game.interactions.inventory_provider()
	menu = game.interactions.menu
	if _check(commerce != null and game.interactions.targets("Банкомат").size() == int(expect_bank),
			"Expected bank count in play copy"):
		return true
	game.free()
	return false


func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _shot(id: String) -> void:
	if capture.is_empty():
		return
	for tick in WARMUP:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame and frame.save_png(capture.path_join(id + ".png")) == OK, "Save " + id)
	print(_tag.to_upper(), "_SHOT ", id, " eye=", game.player.camera.global_position, " feet=", game.player.global_position)


func _target(model: String) -> Dictionary:
	if model == "atm":
		return game.interactions.targets("Банкомат")[0]
	for row: Dictionary in game.interactions.targets("Магазин"):
		if row.get("model") == model:
			return row
	return {}


func _visit(model: String, target := {}) -> bool:
	game.resume()
	if not game.player.first_person:
		game.player.toggle_view()
	if target.is_empty():
		target = _target(model)
	if not _check(not target.is_empty(), "Missing shop " + model):
		return false
	game.player.spawn_at(target.approach + Vector3.UP * .03, target.point)
	for tick in 14:
		await physics_frame
	# A passer-by between the player and the counter can briefly own E.
	for tick in 125:
		if game.interactions.current.get("id") == target.id:
			break
		await physics_frame
	if model == "atm":
		await _shot("03-atm")
	var focus: String = game.interactions.current.get("id", "none")
	_tap(KEY_E)
	if not _check(menu.visible, "E near %s, focus %s" % [model, focus]):
		return false
	for step in game.interactions._near.size():
		if menu._title.text == target.title:
			break
		_tap(KEY_RIGHT)
	return _check(menu.visible and menu._title.text == target.title and paused, "Open " + model)


func _choose(id: String) -> Dictionary:
	for i in menu._actions.size():
		if menu.visible and menu._actions[menu.cursor].id == id:
			return menu._actions[menu.cursor]
		_tap(KEY_DOWN)
	_check(false, "Missing action " + id)
	return {}
