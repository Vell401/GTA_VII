extends VBoxContainer

## Shared by the editor's View panel and the pause menu.
signal time_changed(minutes: int)

const Clock := preload("res://scripts/world/time_of_day.gd")

var slider := HSlider.new()
var readout := Label.new()


func _init(accent: Color, muted: Color, font_size := 14) -> void:
	name = "TimeOfDay"
	add_theme_constant_override("separation", 2)
	var heading := HBoxContainer.new()
	add_child(heading)
	var title := Label.new()
	title.text = "Время суток"
	title.add_theme_font_size_override("font_size", font_size)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	readout.add_theme_color_override("font_color", accent)
	readout.add_theme_font_size_override("font_size", font_size)
	heading.add_child(readout)
	slider.max_value = Clock.MINUTES_PER_DAY - 1
	slider.step = 1
	slider.custom_minimum_size.y = 24
	slider.tooltip_text = "Время суток   ·   ← и → меняют время на минуту"
	slider.add_theme_stylebox_override("slider", _track())
	slider.add_theme_stylebox_override("grabber_area", StyleBoxEmpty.new())
	slider.add_theme_stylebox_override("grabber_area_highlight", StyleBoxEmpty.new())
	slider.value_changed.connect(func(value: float) -> void:
		readout.text = Clock.format_time(int(value))
		time_changed.emit(int(value)))
	add_child(slider)
	var ticks := HBoxContainer.new()
	add_child(ticks)
	for minutes: int in [0, 360, 720, 1080, Clock.MINUTES_PER_DAY - 1]:
		if minutes > 0:
			var space := Control.new()
			space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ticks.add_child(space)
		var mark := Label.new()
		mark.text = Clock.format_time(minutes)
		mark.add_theme_font_size_override("font_size", maxi(11, font_size - 6))
		mark.add_theme_color_override("font_color", muted)
		ticks.add_child(mark)
	set_time_minutes(Clock.DAY_MINUTES)


static func _track() -> StyleBoxTexture:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, .22, .29, .38, .5, .69, .78, .85, 1.0])
	ramp.colors = PackedColorArray([Color("#526191"), Color("#758ccb"), Color("#ffb47d"),
		Color("#c7e9f4"), Color("#69c5eb"), Color("#f8df99"), Color("#f39961"),
		Color("#8b82ba"), Color("#526191")])
	var texture := GradientTexture1D.new()
	texture.gradient = ramp
	var track := StyleBoxTexture.new()
	track.texture = texture
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	return track


func set_time_minutes(minutes: int) -> void:
	slider.set_value_no_signal(minutes)
	readout.text = Clock.format_time(int(slider.value))
