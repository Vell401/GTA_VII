extends RefCounted


static func fit(window: Window, prefix: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with(prefix):
			continue
		var axes := argument.trim_prefix(prefix).split("x")
		if axes.size() != 2 or not axes[0].is_valid_int() or not axes[1].is_valid_int():
			return
		var requested := Vector2i(int(axes[0]), int(axes[1]))
		var monitor := DisplayServer.screen_get_size(window.current_screen)
		if requested == monitor:
			window.mode = Window.MODE_FULLSCREEN
		elif requested.x > 0 and requested.y > 0 and requested.x <= monitor.x and requested.y <= monitor.y and window.size != requested:
			# Windows clips the client area when decorations extend beyond the desktop.
			window.borderless = true
			window.size = requested
			window.move_to_center()
		return
