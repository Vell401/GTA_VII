extends SceneTree
## Capsule regression for the concealed linen press and its separate inventory drawer.
const Hero := preload("res://locations/casa_de_la_garza/scripts/hero_estate.gd")
const Armory := preload("res://locations/casa_de_la_garza/scripts/wardrobe_room.gd")
var home := Hero.new()
var walker := CharacterBody3D.new()
var manager: Node
var failures:Array[String]=[]

func _initialize() -> void:
	call_deferred("_exercise")

func _require(ok:bool, message:String) -> void:
	if not ok:
		failures.append(message)
		push_error(message+" at "+str(walker.position))

func _frames(count:int) -> void:
	for i in count:
		await physics_frame

func _walk(point:Vector2) -> bool:
	for i in 270:
		var remain:=point-Vector2(walker.position.x,walker.position.z)
		if remain.length()<.09:
			return true
		var drive:=remain.normalized()*minf(4.0,remain.length()*60)
		walker.velocity=Vector3(drive.x,walker.velocity.y-21.0/60,drive.y)
		walker.move_and_slide()
		await physics_frame
	return false

func _exercise() -> void:
	root.add_child(home)
	for n:Node in home.find_children("*","Node",true,false):
		if n.has_method("register_door") and n.has_method("fraction"):
			manager=n
			break
	if manager==null:
		push_error("Estate door manager missing")
		quit(1)
		return
	var sound=manager.sounds["armory"]
	_require(sound.latch.stream.get_length()>.10 and sound.motor.stream.get_length()>.10 and sound.seat.stream.get_length()>.10,"three imported spatial mechanism sounds")
	_require(sound.motor.stream.loop,"carriage sound loops until seated")
	var shape:=CapsuleShape3D.new()
	shape.height=1.80
	shape.radius=.36
	var collision:=CollisionShape3D.new()
	collision.shape=shape
	collision.position.y=.9
	walker.add_child(collision)
	walker.floor_snap_length=.30
	walker.floor_max_angle=deg_to_rad(49)
	walker.position=Vector3(-13.05,.05,-24.60)
	root.add_child(walker)
	await _frames(3)
	_require(not await _walk(Vector2(Armory.DOOR_X,-28.18)),"closed press blocks real capsule")
	_require(await _walk(Vector2(Armory.OUTSIDE.x,Armory.OUTSIDE.z)),"reach outside key")
	_require("гардероб" in home.interaction_hint(walker).to_lower(),"outside wardrobe prompt")
	_require(home.interact(walker),"open with normal interaction")
	await _frames(12)
	_require(sound.moving and sound.motor.playing,"audible carriage travel")
	await _frames(123)
	_require(not sound.moving and not sound.motor.playing,"travel loop ends at stop")
	_require(manager.fraction("armory")>.999,"leaves reach open stop")
	_require(await _walk(Vector2(Armory.DOOR_X,-26.25)),"clear moving wardrobe")
	_require(await _walk(Vector2(Armory.DOOR_X,-28.18)),"walk through masonry opening")
	_require(absf(walker.position.y)<.13,"walkable annex threshold")
	_require("гардероб" in home.interaction_hint(walker).to_lower(),"return-side control")
	_require(home.interact(walker),"close from annex")
	await _frames(13)
	var amount:float=manager.fraction("armory")
	walker.position=Vector3(Armory.DOOR_X,.03,-26.25)
	await _frames(16)
	_require(is_equal_approx(manager.fraction("armory"),amount),"swept volume stops for occupied threshold")
	_require(not sound.moving,"travel loop pauses with obstruction")
	walker.position=Vector3(Armory.INSIDE.x,.03,Armory.INSIDE.z)
	await _frames(135)
	_require(manager.fraction("armory")<.001,"closing resumes when clear")
	_require(await _walk(Vector2(-11.49,-31.31)),"reach inventory cabinet")
	_require("ящик" in home.interaction_hint(walker).to_lower(),"inventory lock prompt")
	_require(home.interact(walker),"unlock drawer")
	await _frames(80)
	_require(manager.fraction("armory_drawer")>.999,"open drawer reaches travel stop")
	_require(home.interact(walker),"relock drawer")
	await _frames(80)
	_require(manager.fraction("armory_drawer")<.001,"drawer seats flush")
	_require(await _walk(Vector2(-12.72,-34.42)),"cross old compound fence line to rear bays")
	_require(await _walk(Vector2(-13.80,-34.75)),"reach the family seal on the rear wall")
	_require(await _walk(Vector2(-12.65,-33.95)),"clear the specimen table")
	_require(await _walk(Vector2(-12.65,-30.31)),"walk back along the runner")
	_require(await _walk(Vector2(Armory.INSIDE.x,Armory.INSIDE.z)),"return to press")
	_require(home.interact(walker),"unlock from annex")
	await _frames(135)
	_require(await _walk(Vector2(Armory.DOOR_X,-26.62)),"return through wall")
	_require(await _walk(Vector2(Armory.OUTSIDE.x,Armory.OUTSIDE.z)),"return to bedroom")
	_require(home.interact(walker),"close press after return")
	await _frames(135)
	_require(manager.fraction("armory")<.001,"wardrobe closes behind visitor")
	for player:AudioStreamPlayer3D in home.find_children("*","AudioStreamPlayer3D",true,false):
		player.stop()
	var retire_at:=Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<retire_at:
		await process_frame
	print("WARDROBE_CHECK failures=",failures.size()," ",failures)
	quit(0 if failures.is_empty() else 1)
