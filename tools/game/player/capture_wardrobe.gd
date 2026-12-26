extends SceneTree

## godot --path . --resolution 1600x900 --fixed-fps 60 --script res://tools/game/player/capture_wardrobe.gd
## -- --lineup creates the catalog texture from the actual rendered portraits.
const Room := preload("res://scripts/life/wardrobe.gd")
const Preview := preload("res://scripts/life/fitting_room.gd")
const Styles := Room.Styles
const Look := Styles.Look

var directory: String
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	directory = "res://.godot/cast/"+RenderingServer.get_current_rendering_method()+"/"
	DirAccess.make_dir_recursive_absolute(directory)
	if "--matrix" in OS.get_cmdline_user_args():
		await _matrix()
		quit(int(failed))
		return
	if "--lineup" in OS.get_cmdline_user_args():
		await _lineup(false)
		await _lineup(true)
		quit(int(failed))
		return
	var menu := Room.new()
	menu.file_path = "user://boardwalk-capture-unused.json"
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _capture("studio",34)
	menu._choose("look",Look.LEA)
	menu._select_tab(0)
	await _capture("studio-lea",48)
	menu._choose("look",Look.BAY)
	menu._select_tab(1)
	menu._choose("haircut",5)
	menu._choose("hair",4)
	await _capture("studio-hair",40)
	menu._select_tab(2)
	menu._choose("jacket",7)
	menu._choose("trim",2)
	menu._choose("trousers",10)
	menu._rotate(1)
	await _capture("studio-dyes",41)
	menu._open_gallery()
	await _capture("studio-gallery",6)
	menu._show_page(true)
	await _capture("studio-residents",6)
	menu._pick_resident(0)
	menu._select_tab(0)
	await _capture("studio-ines",48)
	print("WARDROBE_CAPTURE ",root.size," ",RenderingServer.get_video_adapter_name()," ",not failed)
	menu.free()
	quit(int(failed))


func _capture(id: String, warm: int) -> void:
	for i in warm:
		await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if picture.save_jpg(directory+id+".jpg",.97) != OK:
		failed = true


func _lineup(residents: bool) -> void:
	const TILE := Vector2i(256,240)
	var sheet := Image.create_empty(TILE.x*6,TILE.y*3,false,Image.FORMAT_RGB8)
	sheet.fill(Color("#302822"))
	var stage := SubViewport.new()
	stage.size = TILE*2
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var wall := TextureRect.new()
	var view := Room.OVERLOOK.get_image()
	if view.is_compressed():
		view.decompress()
	view.resize(54,29,Image.INTERPOLATE_LANCZOS)
	wall.texture = ImageTexture.create_from_image(view)
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wall.modulate = Color("#d6ccc5")
	stage.add_child(wall)
	wall.size = stage.size
	var viewer := Preview.new()
	stage.add_child(viewer)
	viewer.size = stage.size
	viewer.set_close(true)
	viewer._zoom = 1.
	viewer._frame()
	viewer.camera.fov = 16.8
	viewer.camera.position.y += .041
	viewer.set_process(false)
	var indices := range(Styles.RESIDENTS.size()) if residents else Styles.ORDER
	for id: int in indices:
		var profile := Styles.resident(id) if residents else Styles.fresh(id)
		viewer.display(profile)
		var actor := viewer.actor
		actor.rotation.y = .34 if id%2 else -.32
		actor._time = .1
		actor.travel = 0.
		actor.sample(.06,false)
		# Use the same expression timing for each portrait, outside a blink.
		actor._time = .35 if actor.person.blink > .2 else 1.1
		actor.sample(.08,false)
		if actor.person.blink > .2:
			actor._time += .39
			actor.sample(.08,false)
		for frame in 7:
			await RenderingServer.frame_post_draw
		var picture := stage.get_texture().get_image()
		picture.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
		picture.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(picture,Rect2i(Vector2i.ZERO,TILE),Vector2i(id%6,id/6)*TILE)
	var filename := "residents.jpg" if residents else "lineup.jpg"
	failed = sheet.save_jpg(directory+filename,.97) != OK or failed
	print("WARDROBE_LINEUP ",filename," ",indices.size()," ",sheet.get_size()," ",not failed)
	stage.free()


## Side-by-side fit check, one row per model and one column per haircut ID.
func _matrix() -> void:
	const N := 168
	var sheet := Image.create_empty(N*Styles.Cast.CUT_COUNT,N*Styles.ORDER.size(),false,Image.FORMAT_RGB8)
	var stage := SubViewport.new()
	stage.size = Vector2i.ONE*N*2
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var wall := ColorRect.new()
	wall.color = Color("#98a09c")
	stage.add_child(wall)
	wall.size = stage.size
	var viewer := Preview.new()
	stage.add_child(viewer)
	viewer.size = stage.size
	viewer.set_close(true)
	viewer._zoom = 1.
	viewer._frame()
	viewer.camera.fov = 15.
	viewer.camera.position.y += .055
	viewer.set_process(false)
	viewer.light(1)
	for id in Styles.ORDER.size():
		var profile := Styles.fresh(id)
		for cut in Styles.Cast.CUT_COUNT:
			profile.haircut = cut
			viewer.display(profile)
			var actor := viewer.actor
			actor.rotation.y = .48 if id%2 else -.45
			actor._time = .3
			actor.travel = 0.
			actor.sample(.06,false)
			for frame in 3:
				await RenderingServer.frame_post_draw
			var picture := stage.get_texture().get_image()
			picture.resize(N,N,Image.INTERPOLATE_LANCZOS)
			picture.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(picture,Rect2i(0,0,N,N),Vector2i(cut,id)*N)
	failed = sheet.save_jpg(directory+"fit-matrix.jpg",.97) != OK
	print("WARDROBE_MATRIX ",Styles.ORDER.size()*Styles.Cast.CUT_COUNT," ",sheet.get_size()," ",not failed)
	stage.free()
