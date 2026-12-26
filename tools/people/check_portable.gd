extends SceneTree

## Import the actual interchange files with the stock glTF reader. No game
## resources are used for rendering. Optionally compare sampled world poses
## to the live rig output, before and after the parent-space conversion.
const SOURCE := "res://.godot/boardwalk/"
const REST: Array[Vector3] = [Vector3(0,.906,.006),Vector3(0,1.13,0),Vector3(0,1.471,-.013),
	Vector3(-.193,1.372,.001),Vector3(-.254,1.123,.01),Vector3(.193,1.372,.001),Vector3(.254,1.123,.01),
	Vector3(-.09,.906,.006),Vector3(-.095,.5,-.022),Vector3(-.09,.105,.018),
	Vector3(.09,.906,.006),Vector3(.095,.5,-.022),Vector3(.09,.105,.018)]
const NAMES := ["Hips","Spine","Head","UpperArm.L","Forearm.L","UpperArm.R","Forearm.R",
	"Thigh.L","Calf.L","Foot.L","Thigh.R","Calf.R","Foot.R"]
const CLIPS := ["Idle","Walk","Run","Greet","Jump"]
const SHAPES := ["Blink","BrowUp","BrowDown","GazeLeft","GazeRight","GazeUp","GazeDown",
	"Smile","JawOpen","CornerLeft","CornerRight","Pucker","LipPress","InnerBrowUp","InnerBrowDown","Squint"]
var max_position := 0.
var max_rotation := 0.
var max_weight := 0.
var frames := 0
var checks := 0
var errors: Array[String] = []
var screen := SubViewport.new()
var camera: Camera3D
var source := {}
var draw := false
var custom := false
var residents := false
var columns := 6
var cells := Vector2i(6,3)
var sheet: Image
var headshots: Image
var rear: Image


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	var folder := SOURCE+"glb/"
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--folder="):
			folder = option.trim_prefix("--folder=")
		if option == "--custom":
			custom = true
		if option == "--residents":
			residents = true
	var poses_name := SOURCE+("residents.json" if residents else "poses.json")
	var files := DirAccess.get_files_at(folder)
	var models := PackedStringArray()
	for file in files:
		if file.get_extension().to_lower()=="glb" and file.begins_with("LB1-")==custom:
			models.append(file)
	if custom:
		columns = mini(6,maxi(1,models.size()))
		cells = Vector2i(columns,maxi(1,ceili(float(models.size())/columns)))
	elif FileAccess.file_exists(poses_name):
		source = JSON.parse_string(FileAccess.get_file_as_string(poses_name))
	draw = DisplayServer.get_name() != "headless"
	root.add_child(screen)
	screen.world_3d = World3D.new()
	if draw:
		_studio()
	var count := 0
	for file in models:
		var number := count if custom else int(file.left(2))
		if custom:
			var poses := SOURCE+file.get_basename()+".json"
			source = JSON.parse_string(FileAccess.get_file_as_string(poses)) if FileAccess.file_exists(poses) else {}
		elif not _valid_index(number, count):
			continue
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var result := doc.append_from_file(folder.path_join(file),state)
		_check(result==OK,"Parse "+file)
		if result != OK:
			continue
		var model := doc.generate_scene(state,30)
		screen.add_child(model)
		await _inspect(model,file,number)
		model.free()
		count += 1
	if draw:
		DirAccess.make_dir_recursive_absolute(SOURCE)
		var prefix := SOURCE+("custom-" if custom else ("residents-" if residents else "portable-"))
		_check(sheet.save_jpg(prefix+"bodies.jpg",.97)==OK,"Save body sheet")
		_check(headshots.save_jpg(prefix+"portraits.jpg",.97)==OK,"Save profile sheet")
		_check(rear.save_jpg(prefix+"back.jpg",.97)==OK,"Save back sheet")
	screen.free()
	_check(count>0 if custom else count==(18 if residents else 17),"Requested character set")
	_check(max_position < .002,"Pose translation error %.6f m"%max_position)
	_check(max_rotation < .005,"Pose rotation error %.6f rad"%max_rotation)
	_check(max_weight < .001,"Facial expression error %.6f"%max_weight)
	print("PORTABLE_IMPORT ",JSON.stringify({"files":count,"checks":checks,"frames":frames,
			"max_position_mm":max_position*1000.,"max_rotation_deg":rad_to_deg(max_rotation),
			"max_weight_error":max_weight,"failures":errors}))
	quit(0 if errors.is_empty() else 1)


func _valid_index(number: int, expected: int) -> bool:
	var valid := number==expected and number < (18 if residents else 17)
	_check(valid,"One file per character, ordered by ID")
	return valid


func _inspect(model: Node, file: String, number: int) -> void:
	var rig := model.find_child("*Skeleton*",true,false) as Skeleton3D
	var mixer := model.find_child("*AnimationPlayer*",true,false) as AnimationPlayer
	_check(is_instance_valid(rig) and rig.get_bone_count()==13,file+" skeleton")
	_check(is_instance_valid(mixer) and mixer.get_animation_list().size()==CLIPS.size(),file+" animation count")
	if not rig or not mixer:
		return
	if (custom or residents) and not source.is_empty():
		var look: Dictionary = source.looks[0 if custom else number]
		_check(file.get_basename() == (look.code if custom else "%02d_%s" % [number,look.slug]),file+" outfit code")
		var width: float = look.width
		_check(absf(rig.global_basis.x.length()-width) < .001,file+" body width")
	var face: MeshInstance3D
	var bodies := model.find_children("*","MeshInstance3D",true,false)
	for item: MeshInstance3D in bodies:
		if item.get_blend_shape_count():
			face = item
		_check(item.skin!=null and item.skin.get_bind_count()==13,file+" skin")
		for surface in item.mesh.get_surface_count():
			var mat := item.mesh.surface_get_material(surface) as StandardMaterial3D
			_check(mat != null and mat.vertex_color_use_as_albedo,
					file+" vertex colors on "+item.name+" surface "+str(surface))
	_check(bodies.size()==2 and face!=null and face.get_blend_shape_count()==16,file+" facial controls")
	if not face:
		return
	var controls: Array[int] = []
	for name: String in SHAPES:
		var id := face.find_blend_shape_by_name(name)
		_check(id >= 0,file+" "+name)
		if id < 0:
			return
		controls.append(id)
	var ids: Array[int] = []
	for name: String in NAMES:
		var id := rig.find_bone(name)
		_check(id >= 0,file+" "+name)
		if id < 0:
			return
		ids.append(id)
	for clip: String in CLIPS:
		_check(mixer.has_animation(clip),file+" "+clip)
		if not mixer.has_animation(clip):
			continue
		mixer.play(clip)
		mixer.advance(0.)
		var duration := mixer.get_animation(clip).length
		if not source.is_empty():
			var keys: Array = source.looks[0 if custom else number].clips[clip]
			_check(absf(duration-(keys.size()-1)/30.)<.002,file+" duration "+clip)
			for index in keys.size():
				var values: Array = keys[index]
				mixer.seek(index/30.,true)
				var awake := 1. - float(values[91])
				var horizontal: float = values[93]*awake*awake/.33
				var vertical: float = values[94]*awake*awake/.33
				var expected := [values[91],values[92],-values[92],-horizontal,horizontal,
						vertical,-vertical,values[95],values[96],values[97],-values[97],
						values[98],-values[98],values[99],-values[99],values[100]*awake]
				for k in controls.size():
					var actual := face.get_blend_shape_value(controls[k])
					max_weight = maxf(max_weight,absf(actual-clampf(expected[k],0.,1.)))
				for k in 13:
					var j := k*7
					var rotation := Quaternion(values[j],values[j+1],values[j+2],values[j+3])
					var at := rotation*REST[k]+Vector3(values[j+4],values[j+5],values[j+6])
					var world := rig.get_bone_global_pose(ids[k])
					max_position = maxf(max_position,world.origin.distance_to(at))
					max_rotation = maxf(max_rotation,world.basis.get_rotation_quaternion().angle_to(rotation))
				frames += 1
		if draw and clip in ["Walk","Greet","Idle"]:
			var portrait := clip == "Greet"
			mixer.seek(.27 if portrait else .19,true)
			mixer.pause()
			var dest := headshots if portrait else (sheet if clip=="Walk" else rear)
			await _shoot(dest,number,portrait,clip=="Idle")
			if not custom and not residents and number == (6 if portrait else 8):
				await _shoot(dest,17,portrait,clip!="Idle")


func _shoot(dest: Image, slot: int, portrait: bool, back: bool) -> void:
	camera.fov = 20.
	if portrait:
		camera.look_at_from_position(Vector3(-.82,1.635,1.36) if back else Vector3(-.29,1.565,-1.59),Vector3(0,1.516,0))
	else:
		camera.look_at_from_position(Vector3(-1.41,1.38,5.50) if back else Vector3(1.69,1.38,-5.45),Vector3(0,.924,0))
	for warm in 6:
		await RenderingServer.frame_post_draw
	var picture := screen.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	dest.blit_rect(picture,Rect2i(Vector2i.ZERO,screen.size),Vector2i(slot%columns,slot/columns)*screen.size)


func _studio() -> void:
	camera = Camera3D.new()
	screen.size = Vector2i(394,536)
	screen.msaa_3d = Viewport.MSAA_4X
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9aa7ad")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ececfa")
	env.ambient_light_energy = .42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .79
	camera.environment = env
	for i in 2:
		var light := DirectionalLight3D.new()
		light.light_color = Color("#ffdfbf") if not i else Color("#ffbf7f")
		light.light_energy = 1.24 if not i else 1.9
		light.shadow_enabled = not i
		light.shadow_bias = .11
		light.shadow_normal_bias = 1.2
		light.directional_shadow_max_distance = 8.
		screen.add_child(light)
		light.look_at(Vector3(-.74,-.59,.88) if not i else Vector3(.86,-.38,-.74))
	sheet = Image.create_empty(screen.size.x*cells.x,screen.size.y*cells.y,false,Image.FORMAT_RGB8)
	sheet.fill(env.background_color)
	headshots = sheet.duplicate()
	rear = sheet.duplicate()
