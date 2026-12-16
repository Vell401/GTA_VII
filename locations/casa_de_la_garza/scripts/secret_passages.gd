extends Node3D
## Hinge and carriage tracks are defined in the parent's metric coordinate system.
## A visitor is represented by the same height and radius as the walking explorer.

const SOUNDS := {
	"wardrobe":[preload("res://locations/casa_de_la_garza/art/audio/wardrobe_release.wav"),preload("res://locations/casa_de_la_garza/art/audio/wardrobe_travel.ogg"),preload("res://locations/casa_de_la_garza/art/audio/wardrobe_seat.wav")],
	"glasshouse":[preload("res://locations/casa_de_la_garza/art/audio/glasshouse_release.wav"),preload("res://locations/casa_de_la_garza/art/audio/glasshouse_travel.ogg"),preload("res://locations/casa_de_la_garza/art/audio/glasshouse_seat.wav")],
	"bunker":[preload("res://locations/casa_de_la_garza/art/audio/bunker_release.wav"),preload("res://locations/casa_de_la_garza/art/audio/bunker_travel.ogg"),preload("res://locations/casa_de_la_garza/art/audio/bunker_seat.wav")],
	"pool":[preload("res://locations/casa_de_la_garza/art/audio/pool_release.wav"),preload("res://locations/casa_de_la_garza/art/audio/pool_travel.ogg"),preload("res://locations/casa_de_la_garza/art/audio/pool_seat.wav")],
	"archive":[preload("res://locations/casa_de_la_garza/art/audio/archive_release.wav"),preload("res://locations/casa_de_la_garza/art/audio/archive_travel.ogg"),preload("res://locations/casa_de_la_garza/art/audio/archive_seat.wav")]
}

class Passage:
	var id: String
	var leaves: Array
	var switches: Array
	var sweep: Array
	var captions: Array
	var travel: float
	var amount := 0.0
	var open := false
	var active := false

class MechanismSound:
	var latch: AudioStreamPlayer3D
	var motor: AudioStreamPlayer3D
	var seat: AudioStreamPlayer3D
	var last_amount := 0.0
	var moving := false

var doors: Dictionary = {}
var actions: Dictionary = {}
var sounds: Dictionary = {}
var visitor: Node3D

func _ready() -> void:
	set_physics_process(false)


func register_door(id: String, leaves: Array, switches: Array, swept_boxes: Array,
		label_closed: String, label_open: String, sound: String, seconds: float) -> void:
	var door := Passage.new()
	door.id = id
	door.sweep = swept_boxes
	door.captions = [label_closed,label_open]
	door.travel = maxf(.20,seconds)
	for switch: Variant in switches:
		door.switches.append(switch if switch is Dictionary else {"at":switch,"r":1.45})
	for piece: Dictionary in leaves:
		var part: Node3D = piece.body
		if part is AnimatableBody3D:
			part.sync_to_physics = false
		piece["closed_pose"] = part.transform
		door.leaves.append(piece)
	var saved: Dictionary = get_tree().get_meta("garza_secret_doors",{})
	door.open = saved.get(id,false)
	door.amount = float(door.open)
	doors[id] = door
	var sound_origin: Vector3 = door.switches[0].at+Vector3.UP
	register_sound(id,sound,sound_origin,door.amount)
	_pose(door)


func add_action(id: String, at: Vector3, radius: float, caption: Callable, activation: Callable) -> void:
	actions[id] = {"at":at,"r":radius,"caption":caption,"activation":activation}


func fraction(id: String) -> float:
	return doors[id].amount if doors.has(id) else 0.0


func is_open(id: String) -> bool:
	return doors.has(id) and doors[id].open


func _nearest(pos: Vector3) -> String:
	var nearest := ""
	var best := INF
	for id:String in doors:
		for control: Dictionary in doors[id].switches:
			var distance := _distance(pos,control)
			if distance < best:
				best = distance
				nearest = id
	for id:String in actions:
		var distance := _distance(pos,actions[id])
		if distance < best:
			best = distance
			nearest = id
	return nearest


func _distance(pos: Vector3, control: Dictionary) -> float:
	var delta: Vector3 = pos-control.at
	if absf(delta.y)>1.24:
		return INF
	var planar := Vector2(delta.x,delta.z).length()
	return planar if planar<=control.r else INF


func hint(pos: Vector3) -> String:
	var id := _nearest(pos)
	if actions.has(id):
		var caption: String = actions[id].caption.call()
		return ("E · "+caption) if not caption.is_empty() else ""
	if not doors.has(id):
		return ""
	var door: Passage = doors[id]
	if _obstructed(door,pos):
		return "Освободите проход"
	return "E · "+str(door.captions[int(door.open)])


func use(pos: Vector3) -> bool:
	var id := _nearest(pos)
	if actions.has(id):
		if str(actions[id].caption.call()).is_empty():
			return false
		actions[id].activation.call()
		return true
	if not doors.has(id):
		return false
	var door: Passage = doors[id]
	if not _obstructed(door,pos):
		door.open = not door.open
		door.active = true
		var saved: Dictionary = get_tree().get_meta("garza_secret_doors",{})
		saved[id] = door.open
		get_tree().set_meta("garza_secret_doors",saved)
		click(id,door.open)
		set_physics_process(true)
	return true


func _obstructed(door: Passage, feet: Vector3) -> bool:
	for swept: AABB in door.sweep:
		var nearest_x := clampf(feet.x,swept.position.x,swept.end.x)
		var nearest_z := clampf(feet.z,swept.position.z,swept.end.z)
		if feet.y+1.80>swept.position.y and feet.y<swept.end.y:
			if Vector2(feet.x-nearest_x,feet.z-nearest_z).length_squared()<=.36*.36:
				return true
	return false


func _physics_process(dt: float) -> void:
	var feet := to_local(visitor.global_position) if is_instance_valid(visitor) else Vector3.INF
	var busy := false
	for door: Passage in doors.values():
		if not door.active:
			continue
		if not _obstructed(door,feet):
			door.amount = move_toward(door.amount,float(door.open),dt/door.travel)
			_pose(door)
		track_sound(door.id,door.amount)
		door.active = door.amount!=float(door.open)
		busy = busy or door.active
	set_physics_process(busy)


func _pose(door: Passage) -> void:
	for piece: Dictionary in door.leaves:
		var t := smoothstep(float(piece.get("from",0.0)),float(piece.get("to",1.0)),door.amount)
		var base: Transform3D = piece.closed_pose
		var axis: Vector3 = piece.get("axis",Vector3.UP)
		var angle: float = piece.get("angle",0.0)
		var offset: Vector3 = piece.get("offset",Vector3.ZERO)
		piece.body.transform = Transform3D(base.basis*Basis(axis,angle*t),base.origin+offset*t)


func register_sound(id: String, profile: String, pos: Vector3, amount := 0.0) -> void:
	var voice := MechanismSound.new()
	var clips: Array = SOUNDS.get(profile,SOUNDS.wardrobe)
	var reach := 22.0 if profile in ["pool","bunker"] else 13.0
	voice.last_amount = amount
	voice.latch = _player(id+"_Clasp",clips[0],pos,reach,-10)
	voice.motor = _player(id+"_Travel",clips[1],pos,reach,-16)
	voice.seat = _player(id+"_Stop",clips[2],pos,reach,-9)
	if id == "armory_drawer":
		voice.motor.stream = preload("res://locations/casa_de_la_garza/art/audio/drawer_slide.wav")
		voice.seat.stream = preload("res://locations/casa_de_la_garza/art/audio/drawer_stop.wav")
		voice.seat.volume_db = -14
	else:
		var loop: AudioStreamOggVorbis = voice.motor.stream
		loop.loop = true
	sounds[id] = voice


func _player(caption: String, clip: AudioStream, pos: Vector3, reach: float, level: float) -> AudioStreamPlayer3D:
	var speaker := AudioStreamPlayer3D.new()
	speaker.name = caption
	speaker.stream = clip
	speaker.position = pos
	speaker.max_distance = reach
	speaker.unit_size = 3.2
	speaker.volume_db = level
	add_child(speaker)
	return speaker


func click(id: String, opening: bool) -> void:
	var voice: MechanismSound = sounds[id]
	voice.latch.pitch_scale = 1.0 if opening else .87
	voice.motor.pitch_scale = 1.0 if opening else .91
	voice.latch.play()


func track_sound(id: String, amount: float) -> void:
	var voice: MechanismSound = sounds[id]
	var advanced := not is_equal_approx(voice.last_amount,amount)
	var at_stop := is_zero_approx(amount) or is_equal_approx(amount,1.0)
	if advanced and at_stop:
		voice.motor.stop()
		voice.seat.play()
		voice.moving=false
	elif advanced and not voice.moving:
		voice.motor.play()
		voice.moving=true
	elif not advanced and voice.moving:
		voice.motor.stop()
		voice.moving=false
	voice.last_amount = amount
