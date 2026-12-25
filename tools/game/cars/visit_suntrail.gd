extends SceneTree

## godot --path . --fixed-fps 60 --resolution 1280x720 --script res://tools/game/cars/visit_suntrail.gd
## --headless runs the same route from the district spawn without taking photos.
const Session := preload("res://scripts/game/session.gd")
const Route := preload("res://tools/game/cars/suntrail_route.gd")
const FOCUS := {
	"door": Vector3(1.05, 1.04, -1.24),
	"dining": Vector3(-.25, 1.32, 1.15),
	"cockpit": Vector3(-.73, 1.54, -3.32),
	"bed": Vector3(0, 1.36, -1.60),
	"moved": Vector3(1.88, 1.10, -1.24),
}

var game := Session.new()
var route := Route.new()
var output := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(game)
	# Keep the driving and cockpit references independent of the player's HUD setting.
	game.drive_prefs_path = ""
	if game.start(null, false) != OK:
		push_error("Cannot start Marea")
		quit(1)
		return
	game.ui.drive_toggle.button_pressed = false
	root.focus_exited.disconnect(game._focus_lost)
	if DisplayServer.get_name() != "headless":
		output = "res://.godot/game-suntrail/" + RenderingServer.get_current_rendering_method()
		DirAccess.make_dir_recursive_absolute(output)
		print("SUNTRAIL_CAMERA ", output, " ", root.size, " ", RenderingServer.get_video_adapter_name())
	var home := game.district.find_car("mesa_suntrail")
	print("SUNTRAIL_START ", game.player.global_position, " car ", home.global_transform)
	await route.run(game.player, home, _shot)
	print("SUNTRAIL_MAREA ", JSON.stringify({"report": route.report, "errors": route.errors}))
	game.free()
	quit(0 if route.errors.is_empty() else 1)


func _shot(label: String) -> void:
	if output.is_empty():
		return
	if FOCUS.has(label):
		var target := game.district.find_car("mesa_suntrail").to_global(FOCUS[label])
		var player := game.player
		player.camera.on_foot(player.global_position, target, true)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_jpg("%s/%s.jpg" % [output, label], .96) != OK:
		route.errors.append("Cannot save " + label)
	print("SUNTRAIL_SHOT ", label, " ", game.player.camera.global_position)
