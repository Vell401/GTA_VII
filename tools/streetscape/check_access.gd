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
		await _walk_housing(yaw)
		await _walk_workshops(yaw)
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
	# Board Aster from the apron, reach the aft seats and return without jumping.
	var apron := Vector3(-5, 0, -4.11)
	var entrance := Vector3(0, 1.08, -4.11)
	await _walk("assets/aircraft/aster_sj90.glb", [apron, entrance,
			Vector3(0, 1.08, 2.35), entrance, apron], deg_to_rad(33))
	# Check the narrowest parts of the parked motorhome in both directions.
	var outside := Vector3(3.2, 0, -1.24)
	var aisle := Vector3(0, .72, -1.24)
	await _walk("assets/vehicles/mesa_suntrail.glb", [outside, aisle, Vector3(0, .72, -3.0),
			Vector3(0, .72, 2.08), aisle, outside], PI * .5)
	print("FIXTURE_ACCESS_CHECK ", JSON.stringify({"waypoints": reached, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _walk_workshops(yaw: float) -> void:
	# Circle the high-wing aircraft, then cross both service bays and the two mill doors.
	await _walk("assets/architecture/alondra_airworks.glb", [Vector3(-6.66,0,-14.5),
			Vector3(-6.66,.043,6.93), Vector3(6.72,.043,6.93), Vector3(6.72,.043,-7.23),
			Vector3(-6.66,.043,-7.23), Vector3(-6.66,0,-14.5)], yaw)
	await _walk("assets/architecture/rivet_truck_works.glb", [Vector3(8.53,0,-12.5),
			Vector3(8.53,.036,4.2), Vector3(2.03,.036,4.2), Vector3(2.03,.036,-10.65),
			Vector3(-5.4,.036,-10.65), Vector3(-5.4,.036,3.8), Vector3(-5.4,0,-12.5)], yaw)
	await _walk("assets/architecture/redwood_joinery.glb", [Vector3(-1.25,0,-15.4),
			Vector3(-1.25,.032,-10.65), Vector3(-6.89,.032,-8.08), Vector3(-6.89,.032,-1.15),
			Vector3(-1.25,.032,-1.15), Vector3(1.2,.032,.54), Vector3(13.45,0,.54),
			Vector3(1.2,.032,.54), Vector3(-.95,.032,-3), Vector3(-1.25,.032,-8.4),
			Vector3(-1.25,0,-15.4)], yaw)
	await _walk("assets/architecture/pelago_boatyard.glb", [Vector3(1.5,0,-13.1),
			Vector3(1.5,.032,0), Vector3(1.5,0,13.1), Vector3(1.5,0,-13.1)], yaw)


func _walk_housing(yaw: float) -> void:
	# Small vertical seams in the parking slab used to catch the player's feet.
	for x: float in [-8.25, -4.65, -1.05, 2.55]:
		await _walk("assets/architecture/azahar_dingbat.glb", [Vector3(x,0,-8.5),
				Vector3(x,.06,0), Vector3(x,0,8.5), Vector3(x,0,-8.5)], yaw)
	await _walk("assets/architecture/azahar_dingbat.glb", [Vector3(9.115,0,-8.5),
			Vector3(9.115,.15,-6.5), Vector3(9.115,0,-8.5)], yaw)
	await _walk("assets/architecture/mariposa_walkup.glb", [Vector3(0,0,-8.6),
			Vector3(0,.3,-4.8), Vector3(0,0,-8.6)], yaw)
	var stairs: Array[Vector3] = [Vector3(-.41,0,-8.4), Vector3(-.41,.065,-5.375)]
	for floor_index in 3:
		var landing := .065 + 3.06 * (floor_index + .5)
		var gallery := landing + 1.53
		stairs.append_array([Vector3(3.84,landing,-5.375), Vector3(3.84,landing,-3.94),
				Vector3(-.41,gallery,-3.94), Vector3(-.41,gallery,-2.31), Vector3(-.41,gallery,-5.375)])
	var descent := stairs.slice(0, -1)
	descent.reverse()
	stairs.append_array(descent)
	await _walk("assets/architecture/canal_gardens.glb", stairs, yaw)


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
