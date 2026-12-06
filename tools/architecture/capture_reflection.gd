extends SceneTree

## Bake the gallery's reflection panorama from the actual street opposite the shops.
const City := preload("res://scenes/luma_bay.tscn")
const Terrain := preload("res://scripts/world/terrain.gd")
const AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const DESTINATION := "res://assets/sky/aster_avenue_reflections.jpg"


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(640, 640)
	var city := City.instantiate()
	root.add_child(city)
	city._explorer.set_physics_process(false)
	city._hud.toggle_hud()
	var eye := Vector3(110.2, Terrain.surface_at(110.2, -758.0) + 3.2, -758.0)
	city._explorer.reveal(eye, eye + Vector3.FORWARD)
	city._streamer.warm_at(eye)
	var lens := Camera3D.new()
	root.add_child(lens)
	lens.position = eye
	lens.fov = 90
	lens.far = 6000
	lens.make_current()
	root.use_taa = false
	for _frame in 8:
		await RenderingServer.frame_post_draw
	# All six faces must show the same traffic and pedestrians at the seams.
	city.process_mode = Node.PROCESS_MODE_DISABLED
	var faces: Array[Image] = []
	var orientations: Array[Basis] = []
	for axis: Vector3 in AXES:
		var up := Vector3.BACK if axis == Vector3.UP else Vector3.FORWARD if axis == Vector3.DOWN else Vector3.UP
		lens.look_at(eye + axis, up)
		orientations.append(lens.basis.inverse())
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		faces.append(root.get_texture().get_image())

	var result := Image.create_empty(1536, 768, false, Image.FORMAT_RGB8)
	for y in result.get_height():
		var latitude := (float(y) + .5) / result.get_height() * PI
		var ring := sin(latitude)
		for x in result.get_width():
			var longitude := (float(x) + .5) / result.get_width() * TAU
			var direction := Vector3(cos(longitude) * ring, cos(latitude), sin(longitude) * ring)
			var axis_index := direction.abs().max_axis_index()
			var face_index := axis_index * 2 + (0 if direction[axis_index] > 0 else 1)
			var local := orientations[face_index] * direction
			var face := faces[face_index]
			var uv := Vector2(local.x, -local.y) / -local.z * .5 + Vector2(.5, .5)
			var pixel := Vector2i(uv * Vector2(face.get_size())).clamp(Vector2i.ZERO, face.get_size()-Vector2i.ONE)
			result.set_pixel(x, y, face.get_pixelv(pixel))
	var error := result.save_jpg(DESTINATION, .94)
	print("ARCHITECTURE_REFLECTION ", error_string(error))
	quit(error)
