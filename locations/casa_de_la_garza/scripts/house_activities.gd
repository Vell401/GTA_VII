extends Node3D

const Bath := preload("res://locations/casa_de_la_garza/scripts/bath_suite.gd")
const RECORD_USE := Vector3(21.10,0,-25.15)
const FAUCET_USE := Vector3(-33.93,0,-22.05)
const SPOUT := Vector3(-34.778,1.091,-22.05)
const BED_OF_TUB := 0.297
var record: Node3D
const Foley := preload("res://locations/casa_de_la_garza/scripts/foley.gd")
const NEEDLE := preload("res://locations/casa_de_la_garza/art/audio/needle.wav")
const OPEN_TAP := preload("res://locations/casa_de_la_garza/art/audio/tap_open.wav")
const CLOSE_TAP := preload("res://locations/casa_de_la_garza/art/audio/tap_close.wav")

var record_player: AudioStreamPlayer3D
var faucet_sound: AudioStreamPlayer3D
var water := MeshInstance3D.new()
var stream := MeshInstance3D.new()
var ripples := ShaderMaterial.new()
var record_on := false
var tap_on := false
var volume := 0.0
var record_angle := 0.0


func _ready() -> void:
	record = get_parent().get_node("VinylRecord")
	record_player = _speaker("Tocadiscos",preload("res://locations/casa_de_la_garza/art/audio/orilla.ogg"),RECORD_USE+Vector3(0,1.04,-.85),17,-10)
	faucet_sound = _speaker("Grifo",preload("res://locations/casa_de_la_garza/art/audio/kitchen_water.ogg"),SPOUT,7,-14)
	var surface := CylinderMesh.new()
	surface.top_radius = .5
	surface.bottom_radius = .5
	surface.height = .008
	surface.radial_segments = 72
	surface.rings = 0
	ripples.shader = preload("res://locations/casa_de_la_garza/scripts/bath_water.gdshader")
	water.name = "AguaEnLaTina"
	water.mesh = surface
	water.material_override = ripples
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	var jet := CylinderMesh.new()
	jet.top_radius = .012
	jet.bottom_radius = .018
	jet.radial_segments = 10
	jet.rings = 0
	jet.height = 1.0
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(.70,.82,.83,.44)
	clear.roughness = .17
	clear.metallic_specular = .74
	stream.mesh = jet
	stream.material_override = clear
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stream)
	_pose_water()
	set_process(false)


func _speaker(caption: String, clip: AudioStreamOggVorbis, pos: Vector3, reach: float, gain: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = caption
	clip.loop = true
	player.stream = clip
	player.max_distance = reach
	player.unit_size = 2.8
	player.volume_db = gain
	player.position = pos
	add_child(player)
	return player


func _control(pos: Vector3) -> int:
	if absf(pos.y)>.96:
		return -1
	if Vector2(pos.x-RECORD_USE.x,pos.z-RECORD_USE.z).length() < 1.46:
		return 0
	if Vector2(pos.x-FAUCET_USE.x,pos.z-FAUCET_USE.z).length() < 1.48:
		return 1
	return -1


func hint(pos: Vector3) -> String:
	match _control(pos):
		0: return "E · Остановить пластинку" if record_on else "E · Поставить пластинку «Orilla»"
		1: return "E · Закрыть кран" if tap_on else "E · Пустить воду"
	return ""


func use(pos: Vector3) -> bool:
	match _control(pos):
		0:
			record_on = not record_on
			Foley.play(record_player, NEEDLE, -21)
			if record_on:
				record_player.play()
			else:
				record_player.stop()
		1:
			tap_on = not tap_on
			Foley.play(faucet_sound, OPEN_TAP if tap_on else CLOSE_TAP, -18)
			if tap_on:
				faucet_sound.play()
			else:
				faucet_sound.stop()
			_pose_water()
		_: return false
	set_process(record_on or tap_on or volume>0)
	return true


func _process(dt: float) -> void:
	if record_on:
		record_angle = fmod(record_angle+dt*TAU*(100.0/3.0)/60.0,TAU)
		record.rotation.y = record_angle
	if tap_on or volume>0:
		volume = move_toward(volume,1.0 if tap_on else 0.0,dt/(19.0 if tap_on else 33.0))
		_pose_water()
	if not record_on and not tap_on and volume<=0:
		set_process(false)


func _pose_water() -> void:
	var level := BED_OF_TUB+volume*.405
	# Width comes from the same internal profile as the enamel shell. The lip
	# hides the edge of the disk, including at the bath's narrow, rounded foot.
	var fraction := lerpf(.34,.91,pow(volume,.43))
	water.position = Bath.TUB+Vector3.UP*level
	water.scale = Vector3(1.082*fraction,1.0,2.264*fraction)
	water.visible = volume>0.004
	stream.visible = tap_on
	stream.position = Vector3(SPOUT.x,(SPOUT.y+maxf(.42,level))*.5,SPOUT.z)
	stream.scale.y = maxf(.01,SPOUT.y-maxf(.42,level))
	ripples.set_shader_parameter("running",1.0 if tap_on else 0.0)
