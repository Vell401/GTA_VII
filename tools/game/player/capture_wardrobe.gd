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
	if "--cutouts" in OS.get_cmdline_user_args():
		await _cutouts(menu)
		menu.free()
		quit(int(failed))
		return
	if "--expressions" in OS.get_cmdline_user_args():
		await _expressions(menu)
		menu.free()
		quit(int(failed))
		return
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


func _center_head(preview: Preview) -> void:
	# Centre the head, not the planted foot. Joint 2 uses texture
	# columns 4 and 5 for its skinning rotation and translation.
	var actor := preview.actor
	var q := actor._batches._poses.get_pixel(4,0)
	var p := actor._batches._poses.get_pixel(5,0)
	var skull := Quaternion(q.r,q.g,q.b,q.a)*Vector3(0,1.576,-.039)+Vector3(p.r,p.g,p.b)
	skull.x *= actor.person.width
	preview.camera.position.x = actor.to_global(skull).x


func _cutouts(menu: Room) -> void:
	# Native portrait cards keep the game lighting and materials. The
	# independent GLB inspection sheets still show the actual PBR export.
	var preview := menu.studio
	menu._select_tab(0)
	preview.set_process(false)
	preview._zoom = 1.
	preview._frame()
	var count := 0
	for residents in [false,true]:
		var folder := directory+"cards/"+("residents/" if residents else "base/")
		DirAccess.make_dir_recursive_absolute(folder)
		for i in (Styles.RESIDENTS.size() if residents else Styles.ORDER.size()):
			var data := Styles.resident(i) if residents else Styles.fresh(i)
			preview.display(data)
			var actor := preview.actor
			actor.rotation.y = [.34,-.23,-.38,.22,.11,-.27][i%6]
			actor._time = .10
			actor._gesture = actor.GREETING
			actor.sample(.21,false)
			if actor.person.blink > .01:
				actor.sample(.37,false)
			if actor.person.blink > .01:
				actor.sample(.53,false)
			_center_head(preview)
			preview.camera.fov = 19.5
			for j in 4:
				await RenderingServer.frame_post_draw
			var image := await preview.snapshot()
			if not image or image.get_used_rect().position.y<4 or image.get_pixel(720,700).a<.9:
				push_error("Portrait coverage "+folder+str(i))
				failed = true
				continue
			image.resize(720,900,Image.INTERPOLATE_LANCZOS)
			if image.save_png(folder+("%02d.png"%i)) != OK:
				failed = true
				continue
			count += 1
	print("WARDROBE_CUTOUTS ",count," 720x900 ",not failed)


func _expressions(menu: Room) -> void:
	const TILE := Vector2i(516,630)
	var preview := menu.studio
	var sheet := Image.create_empty(TILE.x*3,TILE.y*2,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#586a70"))
	menu._choose("look",Look.LEA)
	menu._select_tab(0)
	preview.yaw = .25
	for i in Preview.EXPRESSIONS.size():
		for warm in 44:
			await RenderingServer.frame_post_draw
		# Match head position and blink timing across the six examples.
		preview.actor._time = .31
		preview.actor.sample(0.,false)
		_center_head(preview)
		var image := await preview.snapshot()
		if not image or image.get_size()!=Vector2i(1440,1800) or image.get_pixel(0,0).a>.001 \
				or image.get_pixel(720,700).a<.99:
			failed = true
			push_error("Missing or opaque portrait")
			return
		if i==1:
			# Test both signal paths without opening a native system picker.
			root.gui_embed_subwindows = true
			menu._setup_photo_dialog(ProjectSettings.globalize_path(directory),false)
			await menu._take_photo()
			if not menu._file.visible or not menu._file.current_file.ends_with("-portrait.png"):
				failed = true
			menu._file.hide()
			menu._file.canceled.emit()
			if menu._photo or menu._photo_button.disabled:
				failed = true
			await menu._take_photo()
			menu._file.hide()
			menu._file.file_selected.emit(ProjectSettings.globalize_path(directory+"photo-lea.png"))
			if not FileAccess.file_exists(directory+"photo-lea.png") or menu._photo or menu._photo_button.disabled:
				failed = true
			await _capture("studio-smile",1)
		var face := image.get_region(Rect2i(225,105,990,1210))
		face.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
		sheet.blend_rect(face,Rect2i(Vector2i.ZERO,TILE),Vector2i(i%3,i/3)*TILE)
		menu._expression()
	sheet.convert(Image.FORMAT_RGB8)
	if sheet.save_jpg(directory+"expressions.jpg",.97)!=OK:
		failed = true
	menu._choose("look",Look.MARINER)
	menu._select_tab(2)
	menu._walking()
	for i in 44:
		await RenderingServer.frame_post_draw
	var figure := await preview.snapshot()
	if not figure or figure.get_size()!=Vector2i(1200,1800):
		failed = true
		return
	var bounds := figure.get_used_rect()
	if bounds.size.y<1200 or bounds.position.y<1 or bounds.end.y>=figure.get_height():
		failed = true
	if figure.save_png(directory+"photo-mariner.png") != OK:
		failed = true
	print("WARDROBE_EXPRESSIONS ",Preview.EXPRESSIONS.size()," cutout ",bounds," ", not failed)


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
