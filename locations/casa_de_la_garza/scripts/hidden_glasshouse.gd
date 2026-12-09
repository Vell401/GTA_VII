extends RefCounted

const Geometry := preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")
const Plants := preload("res://locations/casa_de_la_garza/scripts/hidden_glasshouse_plants.gd")
const DIR := "res://locations/casa_de_la_garza/art/glasshouse/"
const FLOOR := -4.8
const BIRD_USE := Vector3(20.18,FLOOR,-6.95)
const VIEWER_USE := Vector3(24.32,FLOOR,10.72)
var e:Geometry
var bird:Node3D
var wings:Array[Node3D]=[]
var bird_light:OmniLight3D
var viewer:MeshInstance3D
var viewer_light:OmniLight3D
var moon:StandardMaterial3D
var latent:StandardMaterial3D
var bell:AudioStreamPlayer3D
var glass_chord:AudioStreamPlayer3D
var ventilation: AudioStreamPlayer3D
var ambience_output := AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()
var awake:=false
var developed:=false
var flight:Tween
var escapement:Node3D
var filter_dial:Node3D
var moon_hand:Node3D

func listen_at(local_eye: Vector3) -> void:
	# Movie Maker records audio on the dummy driver. A silent simulation has no ambient output.
	if not ambience_output or not is_instance_valid(ventilation):
		return
	var audible := local_eye.y < -.5 and local_eye.distance_squared_to(ventilation.position) < ventilation.max_distance * ventilation.max_distance
	if audible and not ventilation.playing:
		ventilation.play()
	elif not audible and ventilation.playing:
		ventilation.stop()


func build(estate:Geometry,manager:Node) -> void:
	e=estate
	e.furniture_frame=Transform3D.IDENTITY
	_meshes()
	_shell()
	_garden()
	_fans()
	_service_gallery()
	_catalogue()
	_automaton()
	_light_box()
	_secret(manager)
	manager.add_action("heron_clock",BIRD_USE,1.40,_bird_hint,_wind)
	manager.add_action("moon_negative",VIEWER_USE,1.50,_viewer_hint,_develop)
	e.furniture_frame=Transform3D.IDENTITY

func _box(p:Vector3,s:Vector3,mat:String,solid:=false,rot:=Vector3.ZERO) -> void:
	e.box(p.x,p.y,p.z,s.x,s.y,s.z,mat,solid,rot)

func _piece(kind:String,p:Vector3,s:Vector3,mat:String,rot:=Vector3.ZERO) -> void:
	e.piece(kind,p,s,mat,rot)

func _meshes() -> void:
	Plants.install(e)
	_engraved_parts()
	var fan:=SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 6:
		var b:=Basis(Vector3.BACK,j*TAU/6)
		for i in 8:
			var pts:=[]
			for c:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var t:float=(i+c.y)/8
				var chord:=.13+.255*sin(PI*t*.87)
				pts.append(b*Vector3(.32*t*t+chord*(c.x-.50),.15+.77*t,.068*c.x-.08*t))
			for idx in [0,1,2,0,2,3]:
				fan.add_vertex(pts[idx])
	fan.generate_normals()
	e.meshes["annex_impeller"]=fan.commit()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://locations/casa_de_la_garza/scripts/hidden_glasshouse_fan.gdshader")
	e.materials["annex_rotor"]=mat
	var hoop:=TorusMesh.new()
	hoop.rings=40
	hoop.ring_segments=6
	hoop.outer_radius=.5
	hoop.inner_radius=.484
	e.meshes["annex_ring"]=hoop
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	e.meshes["annex_print"]=quad
	for name in ["heron_plate","latent_plate","moon_heron","inventory_0","inventory_1","inventory_2","inventory_3"]:
		var art:=StandardMaterial3D.new()
		art.albedo_texture=load(DIR+name+".jpg")
		art.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		art.roughness=.70
		e.materials[name]=art
	for recipe:Array in [["verdigris","#426d63",.36,.45],["lamp_opal","#ecebd5",.81,.08],["soil","#453c33",.96,.0],["fern_tile","#3e6e62",.27,.14],["fan_mesh","#273b3b",.66,.25]]:
		var finish:=StandardMaterial3D.new()
		finish.albedo_color=Color(recipe[1])
		finish.roughness=recipe[2]
		finish.metallic=recipe[3]
		if recipe[0]=="lamp_opal":
			finish.emission_enabled=true
			finish.emission=Color("#ece8c1")
			finish.emission_energy_multiplier=1.3
		if recipe[0]=="soil":
			finish.albedo_color=Color("#ece2c9")
			finish.albedo_texture=load(DIR+"potting_soil.jpg")
			finish.normal_enabled=true
			finish.normal_texture=load(DIR+"potting_relief.jpg")
			finish.normal_scale=.70
			finish.uv1_scale=Vector3(4.5,4.5,1.0)
			finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		e.materials[recipe[0]]=finish

func _shell() -> void:
	_box(Vector3(20.02,FLOOR-.11,2.1),Vector3(14.75,.22,23.13),"lab_screed",true)
	_box(Vector3(20.02,-.31,2.1),Vector3(14.75,.22,23.14),"smoke",true)
	for z:float in [-9.40,13.70]:
		_box(Vector3(20.05,-2.58,z),Vector3(14.70,4.45,.21),"lime",true)
	_box(Vector3(27.29,-2.58,2.1),Vector3(.22,4.46,23.06),"lime",true)
	for s:int in [-1,1]:
		var z:float=-9.24 if s<0 else 13.54
		_box(Vector3(20.02,-3.96,z),Vector3(14.63,1.62,.08),"fern_tile")
		_box(Vector3(20.02,-3.12,z),Vector3(14.63,.081,.14),"bronze")
	# Alternating surfaces and rebated joints echo the restoration room outside the cabinet.
	for side:int in [-1,1]:
		var x:float=12.99 if side<0 else 27.12
		for j in 9:
			var z:float=-8.08+j*2.52
			if side<0 and z>4.0 and z<8.9:continue
			_box(Vector3(x,-3.96,z),Vector3(.087,1.6,2.47),"fern_tile")
			_box(Vector3(x,-3.12,z),Vector3(.145,.076,2.49),"bronze")
	for z:float in [-7.75,-3.25,1.25,5.75,10.25]:
		for side:int in [-1,1]:
			var x:float=13.08 if side<0 else 27.02
			# Allow the concealed panel to pass behind the hinges and trim of its own opening.
			if not (side<0 and is_equal_approx(z,5.75)):
				_box(Vector3(x,-2.43,z),Vector3(.163,3.98,.16),"verdigris")
			var upper:float=15.25 if side<0 else 24.85
			e.rod(Vector3(x,-1.69,z),Vector3(upper,-.56,z),.106,"verdigris")
		_box(Vector3(20.02,-.53,z),Vector3(14.54,.18,.16),"verdigris")
	for x:float in [14.08,19.5,26.24]:
		e.rod(Vector3(x,-.62,-9.17),Vector3(x,-.62,13.5),.087,"metal")
	# Porcelain tiles and a narrow brass inlay lead a visitor to the moon basin.
	for j in 19:
		var z:= -7.73+j*1.04
		for side:int in [-1,1]:
			_box(Vector3(20.03+side*.86,FLOOR+.013,z),Vector3(.036,.012,.88),"bronze")
		if j%4==0:
			_box(Vector3(20.03,FLOOR+.012,z),Vector3(.18,.013,.18),"verdigris",false,Vector3(0,PI/4,0))
	for x:float in [16.53,23.65]:
		for z:float in [-4.18,1.1,9.28]:
			for sx:int in [-1,1]:
				e.rod(Vector3(x+sx*.75,-.53,z),Vector3(x+sx*.75,-1.22,z),.026,"iron")
			_box(Vector3(x,-1.27,z),Vector3(2.40,.12,.43),"verdigris")
			for off:float in [-.105,.105]:
				_box(Vector3(x,-1.344,z+off),Vector3(2.25,.04,.12),"lamp_opal")
			e.lamp(Vector3(x,-1.61,z),5.5,.44,Color("#fff0cf"))
	e.label_at("JARDÍN DE LA MEDIA LUNA",Vector3(20.06,-1.18,-9.255),.237,"gold")

func _bed(x:float,z:float,w:float,d:float,h:float) -> void:
	_box(Vector3(x,FLOOR+h*.47,z),Vector3(w,h*.94,d),"tile_dark",true)
	_box(Vector3(x,FLOOR+h-.012,z),Vector3(w-.09,.06,d-.09),"soil")
	for side:int in [-1,1]:
		var xx:=x+side*w*.5
		var zz:=z+side*d*.5
		_box(Vector3(xx,FLOOR+h,z),Vector3(.11,.11,d+.09),"cotto")
		_box(Vector3(x,FLOOR+h,zz),Vector3(w-.025,.11,.11),"cotto")
		_box(Vector3(xx,FLOOR+h*.46,z),Vector3(.035,.035,d),"bronze")
		for off in [-.37,.37]:
			_box(Vector3(x+off*w,FLOOR+h*.48,zz),Vector3(.075,h*.86,.06),"verdigris")

func _plant(at:Vector3,s:float,yaw:float,id:int) -> void:
	for pair:Array in [["herb_fans_","herb_foliage"],["herb_stems_","herb_bast"]]:
		_piece(pair[0]+str(id),at,Vector3.ONE*s,pair[1],Vector3(0,yaw,0))

func _garden() -> void:
	var rand:=RandomNumberGenerator.new()
	rand.seed=193612
	var index:=0
	for bed:Array in [[16.48,-4.21,3.30,4.20,.56,4,3],[23.74,-4.10,3.42,4.49,.45,5,3],[16.65,1.16,3.55,3.94,.39,4,3],[23.49,1.35,3.66,4.04,.59,4,3],[16.83,10.14,3.88,3.54,.52,3,3],[21.52,10.30,2.51,2.73,.42,3,2]]:
		var x:float=bed[0]
		var z:float=bed[1]
		var width:float=bed[2]
		var depth:float=bed[3]
		var h:float=bed[4]
		var cols:int=bed[6]
		var rows:int=bed[5]
		_bed(x,z,width,depth,h)
		var sign_x:= 1.0 if x<20 else -1.0
		var board:=Vector3(x+sign_x*width*.47,FLOOR+h+.30,z+depth*.32)
		var yaw:= PI/2 if sign_x>0 else -PI/2
		e.rod(board-Vector3.UP*.46,board,.033,"bronze")
		_box(board,Vector3(.54,.30,.047),"walnut",false,Vector3(0,yaw,0))
		_piece("annex_print",board+Vector3.RIGHT*sign_x*.026,Vector3(.51,.27,1),"inventory_"+str(index%4),Vector3(0,yaw,0))
		index+=1
		for row in rows:
			for col in cols:
				var px:=x+((col+.5)/cols-.5)*width+rand.randf_range(-.19,.19)
				var pz:=z+((row+.5)/rows-.5)*depth+rand.randf_range(-.16,.16)
				var s:=rand.randf_range(.68,1.23)*(1.12 if z<0 else 1.0)
				if row==0 and col==0:s*=.75
				_plant(Vector3(px,FLOOR+h+.015,pz),s,rand.randf()*TAU,rand.randi_range(0,4))
				if col+1<cols and row+1<rows and (col+row+index)%2==0:
					_plant(Vector3(px+.45,FLOOR+h+.015,pz+.42),rand.randf_range(.47,.79),rand.randf()*TAU,(floori(x)+row)%5)
	# Independent specimens give the landing a silhouette before the rows come into view.
	for site:Vector3 in [Vector3(26.36,.98,8.18),Vector3(14.08,1.18,-7.51),Vector3(19.05,.87,12.66)]:
		_piece("pot",Vector3(site.x,FLOOR+.33,site.z),Vector3(.87,.64,.87),"verdigris")
		_piece("cyl",Vector3(site.x,FLOOR+.661,site.z),Vector3(.78,.049,.78),"soil")
		_plant(Vector3(site.x,FLOOR+.69,site.z),site.y,rand.randf()*TAU,2)
		e.shape_on(e.masonry,Vector3(.77,.70,.77),Vector3(site.x,FLOOR+.35,site.z))

func _fans() -> void:
	for z:float in [-3.88,1.12]:
		e.furniture_frame=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(27.09,-2.28,z))
		_box(Vector3.ZERO,Vector3(2.23,2.18,.16),"verdigris")
		_piece("cyl",Vector3(0,0,.09),Vector3(1.97,.13,1.97),"fan_mesh",Vector3(PI/2,0,0))
		_piece("annex_impeller",Vector3(0,0,.22),Vector3.ONE,"annex_rotor")
		for d:float in [.58,1.02,1.48,1.92]:
			_piece("annex_ring",Vector3(0,0,.32),Vector3.ONE*d,"metal",Vector3(PI/2,0,0))
		for j in 6:
			var a:=TAU*j/6
			e.rod(Vector3(0,0,.34),Vector3(.94*cos(a),.94*sin(a),.34),.020,"metal")
		_piece("sphere",Vector3(0,0,.31),Vector3(.33,.33,.19),"bronze")
	e.furniture_frame=Transform3D.IDENTITY
func _object(parent:Node3D,kind:String,at:Vector3,size:Vector3,mat:String,rot:=Vector3.ZERO) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=e.meshes[kind]
	part.material_override=e.materials[mat]
	part.transform=Transform3D(Basis.from_euler(rot).scaled_local(size),at)
	part.visibility_range_end=63
	parent.add_child(part)
	return part

func _link(parent:Node3D,a:Vector3,b:Vector3,width:float,mat:String) -> void:
	var direction:=b-a
	_object(parent,"cyl",(a+b)*.5,Vector3(width,direction.length(),width),mat,Quaternion(Vector3.UP,direction.normalized()).get_euler())

func _light(p:Vector3,col:Color,energy:float,reach:float) -> OmniLight3D:
	var l:=OmniLight3D.new()
	l.position=p
	l.light_color=col
	l.light_energy=energy
	l.omni_range=reach
	l.distance_fade_enabled=true
	l.distance_fade_begin=50
	e.add_child(l)
	return l

func _audio(p:Vector3,file:String,reach:float,gain:float) -> AudioStreamPlayer3D:
	var sound:=AudioStreamPlayer3D.new()
	sound.position=p
	sound.stream=load(DIR+file+".wav")
	sound.max_distance=reach
	sound.unit_size=2.2
	sound.volume_db=gain
	e.add_child(sound)
	return sound

func _automaton() -> void:
	var at:=Vector3(20.18,FLOOR,-8.38)
	_piece("cyl",at+Vector3.UP*.15,Vector3(2.42,.30,1.70),"cotto")
	_piece("pot",at+Vector3.UP*.47,Vector3(2.12,.51,1.53),"verdigris")
	_piece("cyl",at+Vector3.UP*.755,Vector3(2.19,.085,1.60),"bronze")
	_piece("cyl",at+Vector3.UP*.802,Vector3(1.95,.028,1.39),"blue_glaze")
	e.shape_on(e.masonry,Vector3(2.1,.81,1.4),at+Vector3.UP*.4)
	e.rod(at+Vector3.UP*.75,at+Vector3.UP*1.00,.125,"bronze")
	var key:=at+Vector3(.68,.76,.63)
	e.rod(key,key+Vector3(0,.15,.13),.045,"bronze")
	for sx:int in [-1,1]:
		_piece("annex_ring",key+Vector3(sx*.085,.15,.13),Vector3(.19,.21,.15),"gold",Vector3(PI/2,0,0))
	bird=Node3D.new()
	bird.name="GarzaMecanica"
	bird.position=at+Vector3.UP*.79
	e.add_child(bird)
	# The feet and crosshead move together; the lower piston slides into the guide.
	_link(bird,Vector3(0,-.52,0),Vector3(0,.026,0),.087,"metal")
	_object(bird,"cyl",Vector3(0,.018,0),Vector3(.38,.057,.27),"bronze")
	for sx:int in [-1,1]:
		var foot:=Vector3(.11*sx,.03,.07*sx)
		var knee:=foot+Vector3(.08,.27,0)
		_link(bird,foot,knee,.026,"bronze")
		_link(bird,knee,foot+Vector3(-.06,.53,0),.031,"bronze")
		_object(bird,"sphere",knee,Vector3.ONE*.065,"gold")
	_object(bird,"sphere",Vector3(.045,.59,0),Vector3(.87,.41,.38),"verdigris",Vector3(0,0,-.17))
	var neck:=[Vector3(-.24,.62,0),Vector3(-.42,.79,.02),Vector3(-.34,.97,.015),Vector3(-.40,1.11,0)]
	for j in 3:
		_link(bird,neck[j],neck[j+1],.11-j*.016,"bronze")
		_object(bird,"sphere",neck[j+1],Vector3.ONE*(.12-j*.018),"bronze")
	_object(bird,"sphere",Vector3(-.45,1.12,0),Vector3(.24,.14,.13),"ivory_glaze")
	var beak:=Vector3(-.71,1.116,0)
	_object(bird,"annex_beak",beak,Vector3(.080,.36,.065),"bronze",Vector3(0,0,PI/2-.036))
	_link(bird,Vector3(-.436,1.158,0),Vector3(-.269,1.092,.014),.018,"black")
	_link(bird,Vector3(-.447,1.151,0),Vector3(-.271,1.058,-.014),.013,"patina")
	for j in 4:
		var s:float=1.0 if j%2==0 else -1.0
		_link(bird,Vector3(.11*s,.055,.07*s),Vector3(.11*s-.072,.047,.07*s+(.041 if j<2 else -.041)),.012,"bronze")
	for side:int in [-1,1]:
		_object(bird,"sphere",Vector3(-.50,1.14,side*.057),Vector3.ONE*.036,"black")
		var wing:=Node3D.new()
		wing.position=Vector3(-.10,.66,side*.13)
		wing.rotation.x=side*1.17
		bird.add_child(wing)
		wings.append(wing)
		for j in 7:
			var root_pos:=Vector3(.02*j,0,side*(.04+j*.027))
			var tip:=Vector3(.32+j*.035,-.035*j,side*(.75-j*.046))
			var delta:=tip-root_pos
			_object(wing,"annex_plume",(tip+root_pos)*.5,Vector3(.130,delta.length(),.052),"gold" if j%3==0 else "verdigris",Quaternion(Vector3.UP,delta.normalized()).get_euler())
	escapement=Node3D.new()
	escapement.name="Escapement"
	escapement.position=at+Vector3(0,.99,.42)
	e.add_child(escapement)
	_object(escapement,"annex_gear",Vector3.ZERO,Vector3.ONE*.47,"bronze")
	for j in 6:
		var r:=Vector3(cos(j*TAU/6),sin(j*TAU/6),0)
		_link(escapement,Vector3.ZERO,r*.204,.022,"gold")
	_object(escapement,"cyl",Vector3.ZERO,Vector3(.077,.086,.077),"black",Vector3(PI/2,0,0))
	for dx:int in [-1,1]:
		e.rod(at+Vector3(.38*dx,.80,.24),at+Vector3(0,1.15,.22),.055,"bronze")
	bird_light=_light(at+Vector3(.50,1.95,.78),Color("#ffe3a2"),.36,3.8)
	bell=_audio(at+Vector3.UP*1.2,"clockbird",10,-9)
	# Rim, rosette and brass letter on the north wall correspond to the mechanical bird.
	_piece("annex_ring",Vector3(20.2,-2.61,-9.22),Vector3.ONE*2.35,"bronze",Vector3(PI/2,0,0))
	var rosette:=Vector3(20.2,-2.61,-9.22)
	for j in 12:
		var theta:=TAU*j/12
		var r:=Vector3(cos(theta),sin(theta),0)
		e.rod(rosette+r*.96,rosette+r*1.11,.031,"gold")

	moon_hand=Node3D.new()
	moon_hand.position=rosette+Vector3.BACK*.041
	moon_hand.rotation.z=-1.05
	e.add_child(moon_hand)
	_link(moon_hand,Vector3(0,-.17,0),Vector3(0,.84,0),.027,"bronze")
	_object(moon_hand,"annex_plume",Vector3(0,.57,.008),Vector3(.114,.51,.035),"gold")
	_object(moon_hand,"cyl",Vector3(0,0,.022),Vector3(.109,.075,.109),"bronze",Vector3(PI/2,0,0))

func _bird_hint() -> String:
	return "Отпустить заводной ключ" if awake else "Завести латунную цаплю"

func _wind() -> void:
	awake=not awake
	if flight and flight.is_valid():flight.kill()
	flight=e.create_tween().set_parallel(true)
	flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.tween_property(bird,"position:y",FLOOR+(.79+.49 if awake else .79),1.27)
	for j in 2:
		var side:= -1 if j==0 else 1
		flight.tween_property(wings[j],"rotation:x",side*(-.54 if awake else 1.17),1.40)
	flight.tween_property(bird_light,"light_energy",1.24 if awake else .30,1.06)
	flight.tween_property(escapement,"rotation:z",escapement.rotation.z+TAU*(1.1 if awake else -.70),1.44)
	flight.tween_property(moon_hand,"rotation:z",1.17 if awake else -1.05,1.34)
	bell.play()

func _light_box() -> void:
	e.furniture_frame=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(25.95,FLOOR,10.72))
	_box(Vector3(0,.52,0),Vector3(2.39,1.04,.83),"oak",true)
	_box(Vector3(0,1.05,0),Vector3(2.51,.13,.98),"marble")
	for x:float in [-.91,.91]:
		_box(Vector3(x,1.95,-.045),Vector3(.12,1.78,.16),"bronze")
	_box(Vector3(0,1.98,-.10),Vector3(1.86,1.74,.23),"black")
	_box(Vector3(0,2.0,.029),Vector3(1.65,1.59,.055),"bronze")
	_box(Vector3(0,2.90,-.022),Vector3(2.10,.14,.35),"verdigris")
	for j in 3:
		_piece("cyl",Vector3(-.74+j*.205,1.20,.29),Vector3(.109,.13,.109),"bronze")
	var dial:=Vector3(.57,1.18,.26)
	_piece("cyl",dial,Vector3(.30,.09,.30),"verdigris")
	filter_dial=Node3D.new()
	filter_dial.position=e.furniture_frame*(dial+Vector3.UP*.06)
	filter_dial.rotation.y=-PI/2-.33
	e.add_child(filter_dial)
	_object(filter_dial,"box",Vector3.ZERO,Vector3(.24,.062,.047),"gold")
	e.furniture_frame=Transform3D.IDENTITY
	viewer=_object(e,"annex_print",Vector3(25.874,FLOOR+2.0,10.72),Vector3(1.40,1.48,1),"latent_plate",Vector3(0,-PI/2,0))
	viewer.name="CristalDeLuna"
	latent=e.materials["latent_plate"]
	moon=e.materials["moon_heron"]
	moon.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED



	viewer_light=_light(Vector3(25.2,-2.66,10.69),Color("#b2e5d8"),.31,4.0)
	glass_chord=_audio(Vector3(25.42,-3.39,10.72),"spectral",8,-12)
	e.label_at("CÁMARA DE LA LUNA",Vector3(25.40,-3.92,10.71),.086,"paper",-PI/2)

func _viewer_hint() -> String:
	return "Вернуть янтарный фильтр" if developed else "Повернуть оправу негатива"

func _develop() -> void:
	developed=not developed
	viewer.material_override=moon if developed else latent
	e.create_tween().tween_property(filter_dial,"rotation:y",-PI/2+(.89 if developed else -.33),.40)
	viewer_light.light_color=Color("#72ded3") if developed else Color("#b2e5d8")
	viewer_light.light_energy=.94 if developed else .31
	glass_chord.play()

func _secret(manager:Node) -> void:
	var case:=AnimatableBody3D.new()
	case.name="EstucheDePlacas"
	case.sync_to_physics=false
	case.position=Vector3(12.37,FLOOR+1.335,5.75)
	e.add_child(case)
	e.shape_on(case,Vector3(.42,2.67,2.60),Vector3.ZERO)
	_object(case,"box",Vector3.ZERO,Vector3(.36,2.67,2.60),"walnut")
	_object(case,"box",Vector3(-.204,.07,0),Vector3(.061,2.26,2.23),"marine")
	_object(case,"box",Vector3(-.248,.12,.17),Vector3(.043,1.73,1.57),"bronze")
	_object(case,"annex_print",Vector3(-.276,.12,.17),Vector3(1.44,1.64,1),"heron_plate",Vector3(0,-PI/2,0))
	for dz:int in [-1,1]:
		_object(case,"box",Vector3(-.204,0,dz*1.223),Vector3(.116,2.64,.077),"oak")
	for h:float in [-1.235,1.235]:
		_object(case,"box",Vector3(-.207,h,0),Vector3(.122,.124,2.60),"oak")
	for j in 3:
		var p:=Vector3(-.247,-.43+j*.37,-.91)
		_object(case,"cyl",p,Vector3(.18,.046,.18),"bronze",Vector3(0,0,PI/2))
		_object(case,"cyl",p+Vector3.LEFT*.027,Vector3(.116,.018,.116),["paper","teal","wine"][j],Vector3(0,0,PI/2))
	# Three recessed brass specimen tabs match other conservation cases in the laboratory.
	var label:=Label3D.new()
	label.text="COLECCIÓN DE PLACAS   •   XIII"
	label.font_size=64
	label.pixel_size=.00130
	label.position=Vector3(-.277,-.92,.1)
	label.rotation.y=-PI/2
	label.modulate=Color("#ebd99c")
	label.outline_size=0
	label.visibility_range_end=28
	case.add_child(label)
	_object(case,"box",Vector3(.196,0,0),Vector3(.069,2.41,2.38),"verdigris")
	_object(case,"box",Vector3(.245,.01,.79),Vector3(.12,.28,.11),"bronze")
	# Stay behind the threshold as the carrier runs on its external wall track.
	var controls:=[{"at":Vector3(11.22,FLOOR,6.91),"r":1.38},{"at":Vector3(14.03,FLOOR,7.00),"r":1.40}]
	var boxes:=[AABB(Vector3(12.08,FLOOR,1.48),Vector3(.55,2.67,5.57))]
	manager.register_door("glasshouse",[{"body":case,"offset":Vector3(0,0,-2.95),"angle":0.0}],controls,boxes,"Повернуть латунную вкладку","Вернуть витрину на место","glasshouse",1.92)

func _service_gallery() -> void:
	# Banded intake trunk and hanger saddles give the impellers a visible source
	# of motion. There is a clear head-height path below the metalwork.
	for x:float in [14.10,25.82]:
		e.rod(Vector3(x,-.95,-8.92),Vector3(x,-.95,13.16),.45,"metal")
		for j in 13:
			var z:= -8.67+j*1.77
			_piece("annex_ring",Vector3(x,-.95,z),Vector3.ONE*.48,"verdigris",Vector3(PI/2,0,0))
			if j%3==0:
				for side:int in [-1,1]:
					e.rod(Vector3(x+side*.24,-.46,z),Vector3(x+side*.24,-1.02,z),.026,"iron")
				_box(Vector3(x,-1.20,z),Vector3(.57,.042,.076),"bronze")
	for z:float in [-3.88,1.12]:
		e.rod(Vector3(25.82,-.95,z),Vector3(26.65,-.95,z),.43,"metal")
		e.rod(Vector3(26.65,-.95,z),Vector3(26.87,-1.27,z),.41,"metal")
		_piece("sphere",Vector3(26.65,-.95,z),Vector3.ONE*.435,"metal")
	ventilation = _audio(Vector3(26.49,-2.36,-1.42),"ventilation",14,-21)
	var loop := ventilation.stream as AudioStreamWAV
	loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
	loop.loop_end=roundi(loop.get_length()*loop.mix_rate)
	# The north wall is tiled in muted sea glass, with slim joint lines and brass
	# scallops around the automaton alcove.
	for j in 9:
		var x:=13.60+j*1.60
		if absf(x-20.2)<1.9:continue
		_box(Vector3(x,-2.23,-9.17),Vector3(1.47,1.58,.10),"verdigris")
		_box(Vector3(x,-2.23,-9.103),Vector3(1.32,1.44,.053),"marine")
		for row in 4:
			_box(Vector3(x,-2.77+row*.36,-9.067),Vector3(1.31,.016,.018),"patina")
		for side:int in [-1,1]:
			_box(Vector3(x+side*.654,-2.22,-9.060),Vector3(.024,1.47,.020),"bronze")
	# Low footlights graze the terracotta instead of flooding the polished plate.
	for x:float in [17.90,22.17]:
		for z:float in [-5.45,.07,10.16]:
			_box(Vector3(x,-4.40,z),Vector3(.16,.29,.43),"verdigris")
			_box(Vector3(x+(.094 if x<20 else -.094),-4.39,z),Vector3(.024,.096,.326),"paper")

func _catalogue() -> void:
	# Two raking practicals throw distinct compound-leaf silhouettes into the central aisle.
	for bay:Array in [[Vector3(13.13,-1.98,-5.70),Vector3(19.32,-4.77,-3.30),Color("#ffdea9")],[Vector3(26.96,-2.14,1.94),Vector3(20.24,-4.76,.12),Color("#e3f1cd")]]:
		var light:=SpotLight3D.new()
		light.position=bay[0]
		light.light_color=bay[2]
		light.light_energy=3.10
		light.spot_range=9.8
		light.spot_angle=40
		light.spot_angle_attenuation=.66
		light.shadow_enabled=true
		light.shadow_bias=.027
		light.shadow_normal_bias=.62
		light.distance_fade_enabled=true
		light.distance_fade_begin=27
		e.add_child(light)
		light.look_at(e.to_global(bay[1]),Vector3.UP)
		var aim:Vector3=(bay[1]-bay[0]).normalized()
		e.rod(bay[0]-aim*.21,bay[0]-aim*.03,.25,"verdigris")
		e.rod(bay[0]-aim*.035,bay[0],.208,"lamp_opal")
	# The botanist's catalogue is reached from the gallery side, beyond the through route.
	e.furniture_frame=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(26.14,FLOOR,5.44))
	_box(Vector3(0,.94,0),Vector3(2.77,.13,.90),"oak",true)
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			_box(Vector3(sx*1.19,.47,sz*.32),Vector3(.10,.92,.10),"verdigris")
	_box(Vector3(.61,.46,0),Vector3(1.09,.77,.71),"marine",true)
	for row in 3:
		_box(Vector3(.61,.23+row*.21,.38),Vector3(.98,.18,.052),"verdigris")
		_box(Vector3(.61,.27+row*.21,.424),Vector3(.29,.031,.047),"metal")
	_box(Vector3(.21,1.02,.051),Vector3(.81,.028,.53),"wood",false,Vector3(0,-.14,0))
	_piece("annex_print",Vector3(.21,1.041,.051),Vector3(.76,.46,1),"inventory_0",Vector3(-PI/2,-.14,0))
	for j in 3:
		var x:=.75+j*.20
		_piece("cyl",Vector3(x,1.12,-.14),Vector3(.14,.24,.14),"tile_dark")
		_piece("cyl",Vector3(x,1.25,-.14),Vector3(.11,.053,.11),"walnut")
		_box(Vector3(x,1.12,-.068),Vector3(.09,.086,.009),"linen")
	# The basket is an open mesh of split cane, with a bent wood handle and folded field slips.
	var c:=Vector3(-.86,1.02,0)
	for j in 10:
		var t:=j/9.0
		var diameter:=.45+.22*t
		_piece("annex_ring",c+Vector3.UP*(t*.35),Vector3(diameter,.75,diameter*.82),"paper" if j%3 else "ochre")
	for j in 16:
		var a:=TAU*j/16
		e.rod(c+Vector3(cos(a)*.218,0,sin(a)*.183),c+Vector3(cos(a)*.331,.35,sin(a)*.272),.021,"wood")
	for j in 14:
		var a:=PI*j/14
		var b:=PI*(j+1)/14
		e.rod(c+Vector3(.32*cos(a),.34+.31*sin(a),0),c+Vector3(.32*cos(b),.34+.31*sin(b),0),.035,"ochre")
	for j in 4:
		_box(c+Vector3(-.17+j*.10,.27,.028),Vector3(.10,.26,.25),"linen" if j%2 else "sage",false,Vector3(-.23,0,.12*j))
	e.furniture_frame=Transform3D.IDENTITY

func _engraved_parts() -> void:
	var bill:=CylinderMesh.new()
	bill.bottom_radius=.50
	bill.top_radius=.014
	bill.height=1.0
	bill.radial_segments=8
	bill.rings=0
	e.meshes["annex_beak"]=bill
	# Cast feather with a central raised quill, a notched shoulder and a thin tip.
	var plume:=SurfaceTool.new()
	plume.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		for side:int in [-1,1]:
			var p:=[]
			for uv:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var t:float=(i+uv.y)/12
				var w:=maxf(.013,pow(sin(PI*t),.77)*(.51-.11*t))
				if (i+int(uv.y))%4==0 and t>.48:w*=.79
				p.append(Vector3(side*uv.x*w+.14*t*t,t-.50,(1-uv.x)*.50*sin(t*PI)-.12*t))
			for j in ([0,1,2,0,2,3] if side<0 else [0,2,1,0,3,2]):
				plume.add_vertex(p[j])
			for j in ([0,2,1,0,3,2] if side<0 else [0,1,2,0,2,3]):
				plume.add_vertex(p[j]-Vector3.BACK*.035)
	plume.generate_normals()
	e.meshes["annex_plume"]=plume.commit()
	var wheel:=SurfaceTool.new()
	wheel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 88:
		var a:=TAU*j/88
		var b:=TAU*(j+1)/88
		var r0:=.50 if j%4 in [1,2] else .452
		var r1:=.50 if (j+1)%4 in [1,2] else .452
		var aa:=Vector3(cos(a),sin(a),0)
		var bb:=Vector3(cos(b),sin(b),0)
		for dz in [-.034,.034]:
			var q:=[aa*.365,aa*r0,bb*r1,bb*.365]
			for k in ([0,2,1,0,3,2] if dz>0 else [0,1,2,0,2,3]):
				wheel.add_vertex(q[k]+Vector3.BACK*dz)
		var rim:=[aa*r0+Vector3.BACK*.034,bb*r1+Vector3.BACK*.034,bb*r1-Vector3.BACK*.034,aa*r0-Vector3.BACK*.034]
		for k in [0,1,2,0,2,3]:wheel.add_vertex(rim[k])
	wheel.generate_normals()
	e.meshes["annex_gear"]=wheel.commit()
