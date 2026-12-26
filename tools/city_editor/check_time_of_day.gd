extends SceneTree

const Editor := preload("res://tools/city_editor/city_editor.gd")
const Clock := preload("res://scripts/world/time_of_day.gd")

var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)
		push_error(message)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var shop := preload("res://scripts/world/shopfront_lighting.gd").FixtureLight.new(true)
	_check(shop.shadow_enabled and is_equal_approx(shop.distance_fade_shadow, shop.distance_fade_begin),
			"Compatibility fades the shop beam and its shadow together")
	shop.free()
	var app: Editor = preload("res://scenes/city_editor.tscn").instantiate()
	app.remember_panels = false
	root.add_child(app)
	var menu: PopupMenu = app.shell.menu.settings
	for index in menu.item_count:
		if menu.get_item_metadata(index) == "time_of_day":
			menu.index_pressed.emit(index)
	await process_frame
	await process_frame
	var control := app.panels.time_slider
	var slider := control.slider
	_check(slider.is_visible_in_tree() and slider.has_focus(), "Settings opens the focused time slider")
	slider.value = 0
	_check(app.time_minutes == 0 and control.readout.text == "00:00" and app.evening, "Midnight")
	var night_energy := app.lighting._sun.light_energy
	slider.value = 1440
	_check(app.time_minutes == 1439 and control.readout.text == "23:59", "Last minute of the day")
	_key(KEY_LEFT)
	_check(app.time_minutes == 1438 and control.readout.text == "23:58", "Arrow keys step one minute")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = slider.get_global_rect().get_center()
	click.global_position = click.position
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	_check(absi(app.time_minutes - 720) <= 1 and not app.evening, "Click the middle for noon")
	var sun := app.lighting._sun
	var noon_height := sun.global_basis.z.y
	_check(sun.shadow_enabled and sun.light_energy > night_energy, "Brighter daylight and shadows")
	var sky := app.lighting._environment
	var midday := Vector4(sky.fog_density, sky.tonemap_exposure, sky.adjustment_contrast, sun.light_color.b)
	slider.value = 17 * 60 + 36
	_check(sky.fog_density < midday.x and sky.tonemap_exposure > midday.y
			and sky.adjustment_contrast > midday.z and sun.light_color.b < midday.w,
			"Clearer distance and warmer low sun in the island opening view")
	slider.value = 12 * 60
	_check(midday.is_equal_approx(Vector4(sky.fog_density, sky.tonemap_exposure, sky.adjustment_contrast,
			sun.light_color.b)), "Changing the time restores the noon grade without accumulation")
	slider.value = 8 * 60
	var morning := sun.global_basis.z
	slider.value = 17 * 60
	_check(morning.x > 0 and sun.global_basis.z.x < 0 and noon_height > morning.y, "Sun crosses the sky")
	_key(KEY_L)
	_check(app.time_minutes == Clock.EVENING_MINUTES and app.shell.mode_buttons.sun.button_pressed
			and app.panels.controls.evening.button_pressed and not sun.shadow_enabled, "Evening preset")
	app.shell.mode_buttons.sun.pressed.emit()
	_check(app.time_minutes == Clock.DAY_MINUTES and sun.global_basis.z.is_equal_approx(Clock.AFTERNOON.normalized()),
			"Sun button restores the original daylight direction")
	_opening_light(app)
	slider.value = 18 * 60 + 47
	var dusk := Clock.twilight(app.time_minutes)
	_check(dusk > 0 and dusk < 1 and not app.doc.dirty and not app.doc.can_undo(), "Twilight without an edit")
	app.command("new")
	app.doc.add_object("palisade_bench", Vector3.ZERO)
	app.doc.undo()
	_check(app.time_minutes == 1127 and control.readout.text == "18:47" and app.doc.can_redo(),
			"Time survives a new plan, edits and undo")
	app.set_time_minutes(720)
	var lights: Array[Dictionary] = [{"at": app.camera.global_position + Vector3.UP,
			"beam": Vector3.DOWN, "scale": 1.0, "boulevard": false}]
	app.lighting.follow(app.camera, lights, null)
	app.lighting.set_process(true)
	paused = true
	app.set_time_minutes(10)
	_check(not app.lighting._lamps.is_empty() and app.lighting._lamps[0].visible, "Lights switch on while paused")
	app.set_time_minutes(720)
	_check(app.lighting._lamps.is_empty() or not app.lighting._lamps[0].visible, "Daylight while paused")
	paused = false
	app.free()
	print("TIME_OF_DAY_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _opening_light(app: Editor) -> void:
	var view := {"eye": [313, 61, 103], "focus": [141, 48, -139], "minutes": 1056, "station": "Centro"}
	var plan := Editor.Document.new()
	var skyline := {"name": "Панорама", "eye": view.eye, "focus": view.focus}
	var street := {"name": "Улица", "eye": [218, 1.8, -6.05], "focus": [182, 4, -12]}
	plan.presentation = {"camera": view, "views": [skyline, street]}
	var path := "res://.godot/late-light-%d.json" % OS.get_process_id()
	_check(plan.save_json(path) == OK, "Save an opening camera with a time")
	app._file_result("open", path)
	_check(app.time_minutes == 1056 and not app.doc.dirty and app.panels.time_slider.readout.text == "17:36",
			"Opening light reaches the city and the clock together")
	_check(app.doc.presentation.camera.station == "Centro", "Keep a named arrival even on a plan without trains")
	var places := app.panels.viewpoints
	_check(places.visible and places.choices.item_count == 2 and places.choices.selected == 0,
			"Recognise the saved opening pose")
	_key(KEY_PAGEDOWN)
	_check(places.choices.selected == 1 and app.camera.global_position.is_equal_approx(Vector3(218, 1.8, -6.05)),
			"Visit the street at eye level")
	_key(KEY_PAGEDOWN)
	_check(places.choices.selected == 0 and app.camera.global_position.is_equal_approx(Vector3(313, 61, 103)),
			"Wrap the last camera to the first")
	_key(KEY_PAGEUP)
	_check(places.choices.selected == 1 and not app.doc.dirty and app.time_minutes == 1056,
			"Browsing preserves time and history")
	places.choices.item_selected.emit(0)
	_check(app.camera.global_position.is_equal_approx(Vector3(313, 61, 103)), "Choose a named view from the panel")
	for invalid: Variant in [false, null, [null], [{}], [{"name": "A", "eye": [1, 2, 3], "focus": [1, 2, 3]}],
			[{"name": "A", "eye": [1, 2, 3]}], [{"name": " ", "eye": [1, 2, 3], "focus": [6, 2, 3]}]]:
		_check(not Editor.Document._valid_presentation({"views": invalid}), "Reject malformed view bookmarks")
	for invalid: Variant in [false, null, "", "  ", "station\n2"]:
		var bad_view := view.duplicate()
		bad_view.station = invalid
		_check(not Editor.Document._valid_presentation({"camera": bad_view}), "Reject invalid station names")
	var env := app.lighting._environment
	var late_exposure := env.tonemap_exposure
	var late_blue := app.lighting._sun.light_color.b
	_check(env.fog_enabled and is_zero_approx(env.fog_sky_affect) and env.fog_density < .00015,
			"The marine layer separates distant geometry and preserves the sky")
	app.set_time_minutes(720)
	_check(env.tonemap_exposure < late_exposure and app.lighting._sun.light_color.b > late_blue,
			"Protect white roofs at noon and warm the evening facades")
	app.set_time_minutes(Clock.EVENING_MINUTES)
	app._file_result("open", path)
	_check(app.time_minutes == Clock.EVENING_MINUTES, "Keep the evening preset across loads")
	app.set_time_minutes(481)
	app._file_result("open", path)
	_check(app.time_minutes == 481, "Keep a custom time across loads")
	for invalid: Variant in [-1, 1440, .5, "17:36", null]:
		view.minutes = invalid
		_check(not Editor.Document._valid_presentation({"camera": view}), "Reject invalid opening minutes")
	app.doc.new_empty()
	_check(not places.visible and places.choices.item_count == 0, "Other plans inherit no camera bookmarks")
