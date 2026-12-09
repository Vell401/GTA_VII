extends SceneTree

## Capture the two original street-level plates with the same district used for free flight.
const District := preload("res://tools/architecture/district.gd")


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var stage := District.new()
	stage.photo_mode = true
	root.add_child(stage)
	var renderer := RenderingServer.get_current_rendering_method()
	var evening := "--evening" in OS.get_cmdline_user_args()
	var destination := "res://.godot/architecture-preview/" + renderer + ("-evening/" if evening else "/")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination))
	for frame: String in ["street", "skyline"]:
		stage.photo_view(frame == "skyline")
		for _warmup in 40:
			await RenderingServer.frame_post_draw
		var error := root.get_texture().get_image().save_jpg(destination + frame + ".jpg", .95)
		if error != OK:
			quit(error)
			return
	print("ARCHITECTURE_STREET ", renderer, " OK")
	quit()
