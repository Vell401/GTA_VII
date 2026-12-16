extends SceneTree

## godot --path . --resolution 800x450 --script res://tools/game/cars/capture_cabins.gd
## Add --rendering-method gl_compatibility for the second pass. Files go in .godot.
const Car := preload("res://scripts/game/cars/car.gd")
const Library := preload("res://scripts/vehicles/vehicle_library.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	var prefix := "res://.godot/cars-" + renderer + "-"
	var camera := Camera3D.new()
	camera.near = .045
	camera.fov = 70
	camera.rotation.x = -.072
	root.add_child(camera)
	var sky := PanoramaSkyMaterial.new()
	sky.panorama = preload("res://assets/sky/coastal_sky.hdr")
	sky.energy_multiplier = .33 if renderer == "gl_compatibility" else 1.0
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -41, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.45
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(140, 180)
	ground.mesh = plane
	var paving := StandardMaterial3D.new()
	paving.albedo_color = Color("#66666b")
	ground.material_override = paving
	root.add_child(ground)
	for i in 3:
		var traffic := Car.new()
		traffic.configure(["sunline_taxi", "breakwater_pickup", "mesa_camper"][i])
		traffic.position = Vector3((i - 1) * 4.0, 0, -16.0 + 2.0 * i)
		root.add_child(traffic)
	var sheet := Image.create_empty(6 * 320, 8 * 180, false, Image.FORMAT_RGB8)
	for i in Library.MODELS.size():
		var model: Dictionary = Library.MODELS[i]
		var car := Car.new()
		car.configure(model.id)
		root.add_child(car)
		car.set_driver(true)
		car.freeze = true
		car.set_first_person(true)
		camera.position = car.camera_info().eye
		car._rig.instruments(.24, false, false)
		for frame in (10 if i == 0 else 3):
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if model.id in ["juniper", "arcflash", "mesa_suntrail", "baylink_shuttle"]:
			image.save_png(prefix + model.id + ".png")
		image.convert(Image.FORMAT_RGB8)
		image.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(0, 0, 320, 180), Vector2i(i % 6, floori(i / 6.0)) * Vector2i(320, 180))
		car.set_driver(false)
		car.free()
	sheet.save_png(prefix + "cabins.png")
	print("CAR_CABINS ", prefix, "cabins.png")
	quit()
