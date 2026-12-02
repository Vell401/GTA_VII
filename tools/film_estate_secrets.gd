extends SceneTree
## Godot Movie Maker walkthrough. All reveals go through the ordinary walking player's E input.
const City := preload("res://scenes/luma_bay.tscn")
const Origin := preload("res://scripts/world/estate_site.gd").ORIGIN
const FPS := 30
var game: Node3D
var player: CharacterBody3D
var caption := Label.new()
var caption_frame := -1
var frame := 0
var failed := false


func _initialize() -> void:
	_film.call_deferred()


func _titles() -> void:
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	var layout := Control.new()
	overlay.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	caption.offset_left = 48
	caption.offset_top = -88
	caption.offset_right = 1100
	caption.offset_bottom = -28
	caption.add_theme_font_size_override("font_size",25)
	caption.add_theme_color_override("font_color",Color("#fff4d9"))
	caption.add_theme_color_override("font_shadow_color",Color("#1c2221e8"))
	caption.add_theme_constant_override("shadow_offset_x",2)
	caption.add_theme_constant_override("shadow_offset_y",2)
	caption.add_theme_constant_override("shadow_outline_size",5)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _chapter(title: String) -> void:
	caption.text = title
	caption_frame = frame
	print("CHAPTER ",frame," ",title)


func _shot(eye:Vector3, look:Vector3, end_eye:Vector3, end_look:Vector3,
		seconds:float, action_second := -1.0, required_hint := "") -> void:
	var total := roundi(seconds*FPS)
	for i in total:
		var blend := smoothstep(0,1,float(i)/(total-1))
		var feet := Origin+eye.lerp(end_eye,blend)-Vector3.UP*1.65
		player.land_at(feet,Origin+look.lerp(end_look,blend))
		if i==roundi(action_second*FPS):
			var hint: String = game._estate.interaction_hint(player)
			if not required_hint in hint:
				push_error("Missing movie interaction "+required_hint+" at "+str(feet-Origin)+", got "+hint)
				failed = true
			var key := InputEventKey.new()
			key.physical_keycode = KEY_E
			key.pressed = true
			player._unhandled_input(key)
			print("ON_SCREEN_E ",frame," ",hint)
		var age := float(frame-caption_frame)/FPS
		caption.modulate.a = smoothstep(0,.27,age)*(1.0-smoothstep(2.6,3.3,age))
		frame += 1
		await process_frame


func _hold(eye:Vector3, look:Vector3, seconds:float, second:float, clue:String) -> void:
	await _shot(eye,look,eye,look,seconds,second,clue)


func _film() -> void:
	game = City.instantiate()
	root.add_child(game)
	player = game._explorer
	game._hud.toggle_hud()
	player.set_physics_process(false)
	game._streamer.warm_at(Origin)
	_titles()
	_chapter("Каса-де-ла-Гарса   /   внутренний двор")
	await _hold(Vector3(5.55,1.65,11.86),Vector3(-1.75,-.10,.35),5.9,1.25,"Сдвинуть")
	await _shot(Vector3(.10,1.65,10.44),Vector3(.1,-2.16,-5.7),Vector3(.10,.1,5.13),Vector3(.25,-3.31,-5.7),2.6)
	await _shot(Vector3(2.8,-3.15,-3.68),Vector3(1.7,-2.63,-10.65),Vector3(3.2,-3.15,-5.15),Vector3(2.45,-2.64,-10.52),2.6)
	_chapter("Лаборатория   /   коллекция стеклянных пластин")
	await _hold(Vector3(10.03,-3.15,6.70),Vector3(12.37,-3.39,5.74),5.25,1.4,"латунную вкладку")
	await _shot(Vector3(10.19,-3.15,5.78),Vector3(18,-3.25,5.41),Vector3(15.10,-3.15,5.78),Vector3(22.7,-3.28,1.45),3.1)
	_chapter("Оранжерея Полумесяца")
	await _shot(Vector3(20.12,-3.15,5.7),Vector3(19.2,-3.22,-7.0),Vector3(20.12,-3.15,2.4),Vector3(19.55,-3.27,-7.0),3.1)
	await _shot(Vector3(19.3,-3.15,3.15),Vector3(17.23,-3.54,2.05),Vector3(19.06,-3.15,2.52),Vector3(17.43,-3.54,1.86),2.6)
	await _hold(Vector3(19.80,-3.15,-5.77),Vector3(20.18,-3.12,-8.32),4.8,1.3,"цаплю")
	await _hold(Vector3(23.93,-3.15,10.40),Vector3(25.95,-2.85,10.72),4.1,1.65,"негатива")
	_chapter("Западное крыло   /   решётка 7B")
	await _hold(Vector3(-10.14,-3.15,9.52),Vector3(-12.72,-3.43,8.95),6.1,1.45,"маховик")
	await _shot(Vector3(-10.5,-3.15,8.95),Vector3(-20.9,-4.06,9.05),Vector3(-15.53,-3.15,8.95),Vector3(-21.8,-4.23,9.25),2.8)
	await _shot(Vector3(-15.54,-3.15,8.95),Vector3(-21.8,-4.23,9.25),Vector3(-20.18,-4.35,8.95),Vector3(-25.5,-4.46,8.02),3.1)
	_chapter("Убежище береговой службы   /   1963")
	await _shot(Vector3(-21.93,-4.35,9.18),Vector3(-24.88,-4.83,13.43),Vector3(-22.92,-4.35,10.0),Vector3(-24.17,-4.83,13.43),2.8)
	await _shot(Vector3(-23.15,-4.35,6.82),Vector3(-23.58,-4.38,3.62),Vector3(-23.07,-4.35,5.45),Vector3(-23.51,-4.28,3.32),2.7)
	await _hold(Vector3(-23.64,-4.35,7.15),Vector3(-25.73,-4.32,7.08),5.6,1.32,"позывной")
	_chapter("Жилое крыло   /   шкаф в спальне")
	await _shot(Vector3(-15.48,1.65,-21.73),Vector3(-12.85,1.38,-25.72),Vector3(-13.72,1.65,-23.64),Vector3(-13.05,1.32,-26.18),2.65)
	await _hold(Vector3(-13.72,1.65,-23.64),Vector3(-13.05,1.32,-26.18),4.5,1.18,"гардероб")
	await _shot(Vector3(-13.05,1.65,-23.84),Vector3(-13.05,1.54,-29.4),Vector3(-13.05,1.65,-28.67),Vector3(-14.55,1.45,-34.70),3.28)
	_chapter("Оружейная семьи Гарса")
	await _shot(Vector3(-12.81,1.65,-29.27),Vector3(-14.4,1.40,-34.96),Vector3(-12.55,1.65,-31.12),Vector3(-14.37,1.46,-35.92),2.5)
	await _hold(Vector3(-11.49,1.65,-31.31),Vector3(-10.14,.73,-31.32),3.4,1.03,"ящик")
	await _shot(Vector3(-13.40,1.65,-33.43),Vector3(-13.83,1.82,-35.89),Vector3(-13.81,1.65,-33.88),Vector3(-13.82,1.77,-35.89),2.3)
	print("ESTATE_FILM_COMPLETE frames=",frame," failures=",int(failed))
	quit(1 if failed else 0)
