extends SceneTree
## Traverse the integrated city excavation, using the normal walking capsule and its E input.
const City := preload("res://scenes/luma_bay.tscn")
const Origin := preload("res://scripts/world/estate_site.gd").ORIGIN
var game: Node3D
var player: CharacterBody3D
var home: Node3D
var failures: Array[String] = []


func _initialize() -> void:
	_exercise.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message+" at "+str(player.global_position-Origin))


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _press(clue: String) -> void:
	_check(clue in home.interaction_hint(player),"E prompt for "+clue)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	player._unhandled_input(event)


func _walk(points: Array) -> void:
	for dest: Vector2 in points:
		for i in 420:
			var here := player.global_position-Origin
			var path := dest-Vector2(here.x,here.z)
			if path.length()<.10:
				break
			var speed := path.normalized()*minf(4.5,path.length()*60)
			player.velocity = Vector3(speed.x,player.velocity.y-21.0/60,speed.y)
			player.move_and_slide()
			await physics_frame
			if i==419:
				_check(false,"walk to "+str(dest))
				return


func _door(id: String, clue: String) -> void:
	_press(clue)
	await _frames(17)
	var amount: float = home.secrets.fraction(id)
	_check(amount>.01 and amount<.99,"continuous travel "+id)
	_check(home.secrets.sounds[id].moving,"audible carriage "+id)
	await _frames(190)
	_check(is_equal_approx(home.secrets.fraction(id),1),"open stop "+id)
	_check(not home.secrets.sounds[id].moving,"motor stops "+id)


func _exercise() -> void:
	game = City.instantiate()
	root.add_child(game)
	home = game._estate
	player = game._explorer
	var gate := Origin+Vector3(0,.07,36)
	player.land_at(gate,gate+Vector3.FORWARD)
	player.set_physics_process(false)
	await _frames(4)
	await _walk([Vector2(0,12),Vector2(5.4,11)])
	_press("Сдвинуть")
	await _frames(28)
	_check(home.secrets.sounds.pool.moving,"pool audio follows physical motion")
	await _frames(180)
	await _walk([Vector2(0,10.5),Vector2(0,-5.5),Vector2(6.7,-5.5),Vector2(6.7,5.75),Vector2(11.22,6.91)])
	await _door("glasshouse","латунную вкладку")
	await _walk([Vector2(11.25,5.75),Vector2(14.05,5.75),Vector2(20.18,5.75),Vector2(20.18,-6.95)])
	_press("цаплю")
	_check(home.glasshouse.awake and home.glasshouse.bell.playing,"clockwork heron chimes")
	await _frames(90)
	_check(home.glasshouse.wings[0].rotation.x>.4,"heron opens its articulated wings")
	await _walk([Vector2(20.18,5.75),Vector2(24.32,5.75),Vector2(24.32,10.72)])
	_press("негатива")
	_check(home.glasshouse.developed and home.glasshouse.glass_chord.playing,"exposure rings")
	_check(home.glasshouse.viewer.material_override==home.glasshouse.moon,"exposed glass negative")
	await _walk([Vector2(24.32,5.75),Vector2(14.05,5.75),Vector2(14.03,7)])
	_press("Вернуть витрину")
	await _frames(135)
	_check(is_zero_approx(home.secrets.fraction("glasshouse")),"inside control closes east door")
	await _door("glasshouse","латунную вкладку")
	await _walk([Vector2(14.03,5.75),Vector2(6.75,5.75),Vector2(6.75,-5.3),Vector2(-5.0,-5.3),
		Vector2(-5.0,9.12),Vector2(-10.95,9.12),Vector2(-11.20,10.36)])
	await _door("bunker","маховик")
	await _walk([Vector2(-11.24,8.95),Vector2(-15.3,8.95),Vector2(-20.0,8.95),Vector2(-24.90,7.05)])
	_check(absf(player.global_position.y-Origin.y+6.0)<.11,"refuge floor is below the studio")
	_press("позывной маяка")
	_check(home.bunker.running and home.bunker.receiver.playing,"period receiver plays the call")
	await _frames(77)
	_check(home.bunker.tuning_needle.position.z<6.56,"radio needle tuned in")
	_check(home.bunker.signal_lights[0].material_override==home.bunker.signal_glass,"receiver pilot lights")
	_press("Сбросить")
	await _walk([Vector2(-20.0,8.95),Vector2(-15.30,8.95),Vector2(-15.30,10.70)])
	_press("Задраить")
	await _frames(24)
	var midway: float = home.secrets.fraction("bunker")
	player.global_position = Origin+Vector3(-13.05,-4.8,8.95)
	await _frames(25)
	_check(is_equal_approx(midway,home.secrets.fraction("bunker")) and not home.secrets.sounds.bunker.moving,"occupied shelter door stops with its motor")
	player.global_position = Origin+home.bunker.INSIDE
	await _frames(200)
	_check(is_zero_approx(home.secrets.fraction("bunker")),"shelter relatches from inside")
	await _door("bunker","маховик")
	await _walk([Vector2(-15.30,8.95),Vector2(-11.15,8.95),Vector2(-5.0,9.12),
		Vector2(-5,-5.3),Vector2(0,-5.3),Vector2(0,11.2)])
	_check(absf(player.global_position.y-Origin.y)<.12,"returned above ground from both underground wings")
	game._visit(0)
	game._streamer.warm_at(player.camera.global_position)
	game._visit(6)
	game._streamer.warm_at(Origin)
	_check(home.secrets.is_open("bunker") and home.secrets.is_open("glasshouse"),"mechanism state survives travel out of Lomas")
	for sound:AudioStreamPlayer3D in home.find_children("*","AudioStreamPlayer3D",true,false):
		sound.stop()
	var retire := Time.get_ticks_msec()+200
	while Time.get_ticks_msec()<retire:
		await process_frame
	print("ESTATE_BASEMENT_CHECK failures=",failures.size()," ",failures)
	quit(0 if failures.is_empty() else 1)
