extends SceneTree

const Visitor := preload("res://scripts/player/visitor.gd")
var stage := Node3D.new()
var errors: Array[String] = []
var reached := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(stage)
	var ground := StaticBody3D.new()
	stage.add_child(ground)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(100, .2, 100)
	var support := CollisionShape3D.new()
	support.shape = floor_shape
	support.position.y = -.1
	ground.add_child(support)
	for id in ["ocean_ticket_kiosk", "paloma_newsbox", "mirador_bike_repair"]:
		await _walk("assets/streetscape/" + id + ".glb", [Vector3(0,0,-3.3), Vector3(0,0,-.84),
				Vector3(1.05,0,-1.03), Vector3(1.05,0,.85), Vector3(-1.15,0,.85), Vector3(-1.15,0,-1.05)])
	var circle: Array[Vector3] = []
	for i in 17:
		var angle := TAU * i / 16.0
		circle.append(Vector3(3.12 * sin(angle), 0, -3.12 * cos(angle)))
	await _walk("assets/streetscape/paloma_civic_fountain.glb", circle)
	for yaw: float in [0.0, PI * .5]:
		await _walk("assets/streetscape/brisa_courtyard_park.glb", [Vector3(-10,0,2.1),
				Vector3(-9,.024,2.1), Vector3(-6,.024,1.45), Vector3(-2,.024,.2), Vector3(-2,.024,-.65),
				Vector3(-2,.024,.2), Vector3(1,.024,-.04), Vector3(3.4,.024,-.05), Vector3(3.4,.024,.5),
				Vector3(3.4,.024,-.05), Vector3(5,.024,-.5), Vector3(9,.024,-1.85), Vector3(10,0,-1.85)], yaw)
		await _walk("assets/streetscape/egret_guard_tower.glb", [Vector3(.79,0,8.55),
				Vector3(.79,2.1,1.41), Vector3(.79,2.1,.12), Vector3(.79,2.1,1.68), Vector3(2.49,2.1,1.68),
				Vector3(2.49,2.1,-2.28), Vector3(-2.49,2.1,-2.28), Vector3(-2.49,2.1,1.68),
				Vector3(.79,2.1,1.68), Vector3(.79,0,8.55)], yaw)
		await _walk("assets/architecture/balsa_freight_shed.glb", [Vector3(17.83,0,-16.3),
				Vector3(17.83,1.08,-11.27), Vector3(-9.92,1.08,-11.27), Vector3(-9.92,1.08,-6.05),
				Vector3(-9.92,1.08,-11.27), Vector3(17.83,1.08,-11.27), Vector3(17.83,0,-15.60)], yaw)
		await _walk("assets/architecture/balsa_freight_shed.glb", [Vector3(-3.9,0,12.76),
				Vector3(-8.51,1.08,12.76), Vector3(-3.9,0,12.76)], yaw)
	await _walk("locations/mirador_observatory/observatory.tscn", [Vector3(13.45,0,0),
			Vector3(7.05,.10,0), Vector3(-2.7,.94,0)])
	print("FIXTURE_ACCESS_CHECK ", JSON.stringify({"waypoints": reached, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _walk(source: String, route: Array[Vector3], yaw := 0.0) -> void:
	var asset := (load("res://" + source) as PackedScene).instantiate() as Node3D
	asset.rotation.y = yaw
	stage.add_child(asset)
	var player := Visitor.new()
	stage.add_child(player)
	player.set_physics_process(false)
	var start := asset.to_global(route[0])
	player.land_at(start + Vector3.UP * .03, asset.to_global(route[1]))
	for tick in 4:
		await physics_frame
	for index in range(1, route.size()):
		var goal := asset.to_global(route[index])
		var arrived := false
		for tick in 350:
			await physics_frame
			var offset := goal - player.position
			var horizontal := Vector3(offset.x, 0, offset.z)
			if horizontal.length() < .05:
				arrived = absf(offset.y) < .20
				break
			var motion := horizontal.limit_length(Visitor.WALK_SPEED / 60.0) * 60.0
			player.velocity = Vector3(motion.x, player.velocity.y - 21.0 / 60.0, motion.z)
			player.move_and_slide()
		if not arrived:
			errors.append("%s yaw=%.0f target=%s reached=%s" %
					[source.get_file(), rad_to_deg(yaw), route[index], asset.to_local(player.position)])
			break
		reached += 1
	player.free()
	asset.free()
