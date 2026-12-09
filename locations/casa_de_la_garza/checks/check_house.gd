extends SceneTree
## Standalone collision regression. Uses the same capsule, snap and walking slope as Explorer.
const Estate := preload("res://locations/casa_de_la_garza/scripts/hero_estate.gd")
var estate := Estate.new()
var walker := CharacterBody3D.new()
var eyes := Camera3D.new()
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_exercise")

func _check(ok:bool, description:String) -> void:
	if not ok:
		failures.append(description + " at " + str(walker.position))
		printerr("ESTATE_CHECK failed: ",failures.back())

func _walk(target:Vector2) -> void:
	for frame in 640:
		var current := Vector2(walker.position.x,walker.position.z)
		var remaining := target-current
		if remaining.length()<0.11:
			return
		var heading := remaining.normalized()*minf(4.5,remaining.length()*60)
		walker.velocity.x = heading.x
		walker.velocity.z = heading.y
		walker.velocity.y -= 21.0/60
		walker.move_and_slide()
		await physics_frame
	_check(false,"walk to "+str(target))

func _wait_frames(n:int) -> void:
	for i in n:
		await physics_frame

func _exercise() -> void:
	root.add_child(estate)
	root.add_child(walker)
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.36
	collider.shape = capsule
	collider.position.y = 0.9
	walker.add_child(collider)
	eyes.position.y = 1.65
	walker.add_child(eyes)
	eyes.make_current()
	var outdoor_mask := eyes.cull_mask
	walker.floor_snap_length = 0.3
	walker.floor_max_angle = deg_to_rad(49.0)
	walker.position = Vector3(0,0.07,36)
	await _wait_frames(3)
	await _walk(Vector2(0,12))
	await _walk(Vector2(5.4,11.0))
	_check("Сдвинуть" in estate.interaction_hint(walker),"outside pool control")
	_check(estate.interact(walker),"pool opening")
	await _wait_frames(205)
	_check(is_equal_approx(estate.pool_amount,1),"pool reached stop")
	await _walk(Vector2(0,10.5))
	await _walk(Vector2(0,-5.5))
	_check(absf(walker.position.y+4.8)<0.10,"continuous ramp descent")
	await _walk(Vector2(7.5,-5.5))
	await _walk(Vector2(7.5,3.0))
	_check(estate.interact(walker),"pool closed from laboratory")
	await _wait_frames(205)
	_check(is_zero_approx(estate.pool_amount),"pool reached closed stop")
	_check(eyes.cull_mask==estate.ESTATE_LAYER,"sealed studio excludes outdoor draws")
	_check(estate.interact(walker),"pool reopened from laboratory")
	await _wait_frames(205)
	_check(eyes.cull_mask==outdoor_mask,"open studio restores outdoor layers")
	await _walk(Vector2(6.6,-5.0))
	await _walk(Vector2(0,-5.0))
	await _walk(Vector2(0,11.2))
	_check(absf(walker.position.y)<0.12,"continuous ramp ascent")
	await _walk(Vector2(11.9,11.2))
	await _walk(Vector2(11.9,-3.3))
	await _walk(Vector2(18.6,-3.3))
	await _walk(Vector2(18.6,4.2))
	await _walk(Vector2(24.6,5.7))
	_check("Открыть" in estate.interaction_hint(walker),"outside archive control")
	_check(estate.interact(walker),"archive opening")
	await _wait_frames(100)
	await _walk(Vector2(21.3,5.6))
	await _walk(Vector2(21.3,10.2))
	await _walk(Vector2(24.3,10.2))
	_check(estate.interact(walker),"archive closed from inside")
	await _wait_frames(100)
	_check(is_zero_approx(estate.shelf_amount),"archive reached closed stop")
	_check(estate.interact(walker),"archive reopened from inside")
	await _wait_frames(100)
	await _walk(Vector2(21.3,10.2))
	await _walk(Vector2(21.3,5.6))
	# Start the shutter away from the pool and step into its path during motion.
	await _walk(Vector2(18.5,3.7))
	await _walk(Vector2(18.5,-3.3))
	await _walk(Vector2(11.8,-3.3))
	await _walk(Vector2(11.8,11.1))
	await _walk(Vector2(7.5,11.1))
	_check(estate.interact(walker),"start safety test")
	walker.position = Vector3(0,-0.52,7.7)
	await _wait_frames(20)
	_check(estate.pool_amount>0.97,"pool pauses for body in swept volume")
	walker.position = Vector3(5.4,0.08,11.0)
	await _wait_frames(205)
	_check(is_zero_approx(estate.pool_amount),"pool resumes when clear")
	await _home_activities()
	for sound:AudioStreamPlayer3D in estate.find_children("*","AudioStreamPlayer3D",true,false):
		sound.stop()
	# The dummy mixer runs on wall time even when --fixed-fps advances the
	# simulation hundreds of times faster. Let it retire the stopped stream.
	var mixed_at := Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<mixed_at:
		await process_frame
	print("ESTATE_CHECK failures=",failures.size()," ",failures)
	quit(0 if failures.is_empty() else 1)


func _home_activities() -> void:
	# Come in from the courtyard, hear the record and then take the interior
	# route all the way through dining and the private suite to the bathroom.
	for waypoint:Vector2 in [Vector2(11.9,11.0),Vector2(11.9,-10.0),Vector2(19.2,-10.0),
			Vector2(19.2,-17.8),Vector2(23.4,-18.50),Vector2(23.4,-24.29),Vector2(21.3,-25.03)]:
		await _walk(waypoint)
	var gear := estate.activities
	_check("Orilla" in estate.interaction_hint(walker),"record sleeve and use prompt")
	_check(estate.interact(walker) and gear.record_player.playing,"record sound starts")
	await _wait_frames(8)
	_check(gear.record_angle>.10,"turntable platter rotates")
	_check(estate.interact(walker) and not gear.record_player.playing,"record sound stops")
	for waypoint:Vector2 in [Vector2(23.4,-24.29),Vector2(23.4,-18.50),Vector2(19.2,-17.8),
			Vector2(12,-18.7),Vector2(7.5,-18.7),Vector2(-7.3,-18.7),Vector2(-11.5,-18.7),
			Vector2(-24.4,-18.7),Vector2(-26.9,-19.75),Vector2(-30.1,-19.75),
			Vector2(-32.25,-21.65),Vector2(-33.58,-21.86)]:
		await _walk(waypoint)
	_check("Пустить воду" in estate.interaction_hint(walker),"tap accessible through the suite")
	_check(estate.interact(walker) and gear.faucet_sound.playing,"tap sound starts")
	await _wait_frames(24)
	_check(gear.stream.visible and gear.water.visible and gear.volume>0.0,"water flows and rises in porcelain basin")
	var filled := gear.volume
	_check(estate.interact(walker) and not gear.faucet_sound.playing,"tap closes")
	await _wait_frames(10)
	_check(not gear.stream.visible and gear.volume<filled,"water drains from the bath")

