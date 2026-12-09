extends Node3D
## The 1932 collection left for the municipal museum; its lined cases remain in the house.
const Estate = preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")
const SEAL := preload("res://locations/casa_de_la_garza/art/wardrobe/family_seal.jpg")
const RECORD := preload("res://locations/casa_de_la_garza/art/wardrobe/collection_record.jpg")
const BAIZE := preload("res://locations/casa_de_la_garza/art/wardrobe/baize.jpg")
const CENTER := Vector2(-13.80,-31.675)
const WIDTH := 8.40
const DEPTH := 9.65
const DOOR_X := -13.05
const FACE_Z := -25.73
const OUTSIDE := Vector3(-13.72,0,-24.86)
const INSIDE := Vector3(-12.42,0,-28.20)
var estate: Estate

func build(e: Estate, manager: Node) -> void:
	estate=e
	name="ArmeriaDeLaGarza"
	_materials()
	_shell()
	_press(manager)
	_main_cases()
	_register_drawer(manager)
	_collection_table()
	_return_wall()
	_lighting()
	estate.furniture_frame=Transform3D.IDENTITY

func _material(key:String, tint:String, image:Texture2D, repeats:Vector3, velvet:=false) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color=Color(tint)
	mat.albedo_texture=image
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale=repeats
	mat.roughness=.91
	if velvet:
		mat.rim_enabled=true
		mat.rim=.21
		mat.rim_tint=.78
	estate.materials[key]=mat

func _materials() -> void:
	_material("sa_runner","#ffffff",preload("res://locations/casa_de_la_garza/art/wardrobe/hall_runner.jpg"),Vector3.ONE)
	_material("sa_family_seal","#ffffff",SEAL,Vector3.ONE)
	_material("sa_collection_record","#ffffff",RECORD,Vector3.ONE)
	_material("sa_green_baize","#345453",BAIZE,Vector3(3,3,1),true)
	_material("sa_wine_baize","#79444a",BAIZE,Vector3(3,3,1),true)
	_material("sa_cream_baize","#cabda3",BAIZE,Vector3(3,3,1),true)
	var plane:=QuadMesh.new()
	plane.size=Vector2.ONE
	estate.meshes["sa_print"]=plane

func _frame(x:float,z:float,yaw:=0.0) -> void:
	estate.furniture_frame=Transform3D(Basis(Vector3.UP,yaw),Vector3(x,0,z))

func _b(x:float,y:float,z:float,w:float,h:float,d:float,mat:String,solid:=false,rot:=Vector3.ZERO) -> void:
	estate.box(x,y,z,w,h,d,mat,solid,rot)

func _piece(kind:String,x:float,y:float,z:float,w:float,h:float,d:float,mat:String,rot:=Vector3.ZERO) -> void:
	estate.piece(kind,Vector3(x,y,z),Vector3(w,h,d),mat,rot)

func _shell() -> void:
	_frame(CENTER.x,CENTER.y)
	_b(0,-.097,0,WIDTH,.220,DEPTH,"parquet",true)
	_b(0,3.37,0,WIDTH,.26,DEPTH,"lime",true)
	_b(0,1.66,-DEPTH*.5+.12,WIDTH,3.32,.24,"lime",true)
	for side:int in [-1,1]:
		_b(side*(WIDTH*.5-.12),1.66,0,.24,3.32,DEPTH,"lime",true)
		# Reeded joinery frames the low lit ceiling and the continuous floor border.
		for y:float in [.115,2.88,3.10]:
			_b(side*(WIDTH*.5-.27),y,0,.095,.115 if y<3 else .15,DEPTH-.42,"walnut")
		_b(side*(WIDTH*.5-.45),.023,0,.085,.012,DEPTH-.80,"walnut")
		for col in 3:
			var z:float= -3.2+col*3.2
			_b(side*(WIDTH*.5-.31),1.52,z,.14,2.89,.24,"oak")
	for side:int in [-1,1]:
		var z:=side*(DEPTH*.5-.40)
		_b(0,3.10,z,WIDTH-.46,.14,.12,"walnut")
		_b(0,.023,z,WIDTH-.77,.014,.085,"walnut")
	for row in 4:
		var z:= -3.26+row*2.15
		_b(0,3.16,z,WIDTH-.43,.12,.19,"oak")
		_b(0,3.083,z,WIDTH-.62,.026,.067,"bronze")
	for x:float in [-2.49,2.49]:
		_b(x,3.211,0,.12,.055,DEPTH-.48,"walnut")
	_frame(0,0)
	# The exterior shares the residential roofing and finishes with no outside access.
	estate._roof(CENTER.x,CENTER.y,WIDTH+.52,DEPTH+.36,3.43)

func _leaf_part(body:AnimatableBody3D,kind:String,p:Vector3,s:Vector3,mat:String,rot:=Vector3.ZERO) -> void:
	var item:=MeshInstance3D.new()
	item.mesh=estate.meshes[kind]
	item.material_override=estate.materials[mat]
	item.transform=Transform3D(Basis.from_euler(rot).scaled_local(s),p)
	item.visibility_range_end=85.0
	body.add_child(item)

func _press(manager: Node) -> void:
	_frame(DOOR_X,-26.12)
	# Keep the original three paneled fronts, flanking stiles, linen recess and crown.
	# The two middle panels carry their wainscot through the closed threshold.
	var half:=1.03
	for side:int in [-1,1]:
		_b(side*1.94,1.39,0,.13,2.78,.81,"oak",true)
		_b(side*1.076,1.37,.38,.091,2.68,.112,"walnut")
		_b(side*1.51,.125,0,.88,.25,.83,"walnut",true)
		_b(side*1.53,1.44,-.38,.83,2.74,.07,"walnut")
	_b(0,2.80,0,4.02,.16,.90,"oak")
	_b(0,2.665,.34,2.19,.18,.17,"walnut")
	_b(0,.015,0,2.05,.021,.90,"oak")
	_b(-1.51,1.44,.394,.83,2.53,.1,"oak",true)
	for y:float in [.78,2.04]:
		_b(-1.51,y,.459,.66,.97,.033,"walnut")
		_b(-1.51,y,.482,.58,.87,.026,"oak")
	estate.rod(Vector3(-1.25,1.36,.511),Vector3(-1.25,1.54,.511),.032,"gold")
	for j in 4:
		_b(1.49,.42+j*.60,.04,.81,.062,.70,"oak")
		for k in 3:
			_piece("tailored",1.49,.51+j*.60+k*.086,.07,.63,.099,.40,"dove_linen" if (k+j)%3 else "rust_linen")
	_frame(0,0)
	var leaves:Array=[]
	for side:int in [-1,1]:
		var body:=AnimatableBody3D.new()
		body.name="LinenPressLeft" if side<0 else "LinenPressRight"
		body.sync_to_physics=false
		body.position=Vector3(DOOR_X+side*half,0,FACE_Z)
		add_child(body)
		var dx:float=-side*half*.5
		_leaf_part(body,"box",Vector3(dx,1.315,0),Vector3(1.023,2.55,.105),"oak")
		estate.shape_on(body,Vector3(1.023,2.55,.135),Vector3(dx,1.315,0))
		for y:float in [.72,1.96]:
			_leaf_part(body,"box",Vector3(dx,y,.060),Vector3(.854,.91,.032),"walnut")
			_leaf_part(body,"box",Vector3(dx,y,.082),Vector3(.765,.822,.019),"oak")
		_leaf_part(body,"box",Vector3(dx,.156,.085),Vector3(1.026,.19,.083),"walnut")
		_leaf_part(body,"cyl",Vector3(-side*.894,1.4,.118),Vector3(.031,.18,.031),"gold")
		for y:float in [1.32,1.48]:
			_leaf_part(body,"cyl",Vector3(-side*.894,y,.087),Vector3(.036,.073,.036),"bronze",Vector3(PI/2,0,0))
		if side<0:
			_leaf_part(body,"box",Vector3(1.027,1.32,-.065),Vector3(.034,2.54,.032),"walnut")
			_leaf_part(body,"cyl",Vector3(-side*.89,1.18,.065),Vector3(.064,.021,.064),"bronze",Vector3(PI/2,0,0))
		for y:float in [.34,1.31,2.27]:
			_leaf_part(body,"cyl",Vector3(0,y,-.021),Vector3(.059,.136,.059),"bronze")
		leaves.append({"body":body,"offset":Vector3.ZERO,"angle":-side*deg_to_rad(87.5)})
	manager.register_door("armory",leaves,[{"at":OUTSIDE,"r":1.33},{"at":INSIDE,"r":1.49}],
		[AABB(Vector3(-14.15,.025,-26.84),Vector3(2.20,2.59,1.27))],
		"Повернуть ключ гардероба","Закрыть гардероб","wardrobe",1.62)

func _panel(x:float,y:float,z:float,w:float,h:float,mat:String) -> void:
	_b(x,y,z,w+.096,h+.096,.061,"walnut")
	_b(x,y,z+.04,w+.037,h+.037,.026,"bronze")
	_piece("sa_print",x,y,z+.06,w,h,1,mat)

func _drawer(x:float,y:float,z:float,w:float,h:float) -> void:
	_b(x,y,z,w,h,.069,"walnut")
	_b(x,y,z+.042,w-.064,h-.061,.028,"oak")
	for side:int in [-1,1]:
		var xx:=x+side*w*.287
		_piece("cyl",xx,y+.019,z+.072,.079,.016,.079,"bronze",Vector3(PI/2,0,0))
		estate.rod(Vector3(xx-.035,y+.018,z+.091),Vector3(xx-.035,y-.033,z+.099),.013,"gold")
		estate.rod(Vector3(xx+.035,y+.018,z+.091),Vector3(xx+.035,y-.033,z+.099),.013,"gold")
		estate.rod(Vector3(xx-.035,y-.033,z+.099),Vector3(xx+.035,y-.033,z+.099),.012,"gold")
	_piece("cyl",x,y+.018,z+.072,.053,.012,.053,"gold",Vector3(PI/2,0,0))
	_b(x,y+.017,z+.080,.008,.019,.005,"walnut")

func _case(w:float, cloth:String, seal:bool) -> void:
	# A recessed museum bay. Faceted walnut edging catches the angled picture light.
	_b(0,.50,.02,w,.93,.62,"walnut",true)
	_b(0,1.002,.035,w+.07,.087,.69,"oak")
	_b(0,.112,.040,w+.06,.13,.69,"oak")
	for j in 3:
		_drawer(0,.27+j*.254,.353,w-.16,.208)
	_b(0,1.98,-.10,w,1.88,.18,"walnut")
	_b(0,1.99,.008,w-.17,1.71,.033,cloth)
	for side:int in [-1,1]:
		var x:=side*(w*.5-.057)
		_b(x,1.96,.115,.118,1.96,.32,"oak")
		_b(x,1.97,.289,.039,1.78,.031,"bronze")
	_b(0,2.94,.075,w+.12,.105,.48,"walnut")
	_b(0,2.858,.217,w+.02,.046,.16,"gold")
	if seal:
		_panel(0,2.04,.034,w*.68,1.18,"sa_family_seal")
	else:
		# Broad pads, empty cradles and an enamel inventory tab under each shelf.
		for row in 2:
			var y:=1.32+row*.67
			_b(0,y,.128,w-.25,.054,.30,"walnut")
			_b(0,y+.031,.126,w-.30,.019,.24,cloth)
			for side:int in [-1,1]:
				var x:=side*(w*.25)
				_b(x,y+.24,.046,.13,.32,.033,"bronze")
				_piece("tailored",x,y+.23,.086,.092,.250,.08,cloth)
				for screw:float in [-.094,.094]:
					_piece("cyl",x,y+.24+screw,.129,.026,.008,.026,"gold",Vector3(PI/2,0,0))
				var a:=Vector3(x,y+.19,.064)
				var b:=Vector3(x,y+.18,.22)
				var c:=Vector3(x,y+.26,.25)
				estate.rod(a,b,.045,"bronze")
				estate.rod(b,c,.053,cloth)
			_b(0,y-.038,.288,.24,.064,.017,"bronze")
			_b(0,y-.038,.302,.165,.029,.009,"paper")
			_b(0,y-.038,.309,.096,.005,.005,"walnut")
	for s:int in [-1,1]:
		var x:=s*w*.34
		estate.rod(Vector3(x,2.75,.024),Vector3(x,2.77,.274),.026,"bronze")
	estate.rod(Vector3(-w*.36,2.77,.28),Vector3(w*.36,2.77,.28),.061,"bronze")
	_b(0,2.745,.28,w*.65,.011,.036,"light")

func _main_cases() -> void:
	for i in 3:
		_frame(-16.15+i*2.34,-35.99)
		_case(2.18,"sa_green_baize" if i!=1 else "sa_wine_baize",i==1)
	# Opposite side of the table has low, deeply set locker doors and a framed transfer entry.
	_frame(-17.48,-31.97,PI/2)
	for side:int in [-1,1]:
		var x:=side*1.12
		_b(x,1.27,0,2.14,2.45,.46,"walnut",true)
		_b(x,2.54,.02,2.20,.10,.53,"oak")
		for sub:int in [-1,1]:
			var xx:=x+sub*.497
			_b(xx,1.29,.245,.945,2.31,.085,"oak")
			_b(xx,1.33,.298,.811,1.99,.034,"walnut")
			_b(xx,1.34,.322,.721,1.88,.024,"sa_green_baize")
			for y:float in [.54,2.14]:
				_b(xx,y,.339,.693,.027,.014,"bronze")
			_piece("cyl",xx-sub*.272,1.20,.355,.072,.026,.072,"bronze",Vector3(PI/2,0,0))
			estate.rod(Vector3(xx-sub*.272,1.24,.381),Vector3(xx-sub*.272,1.40,.381),.025,"gold")
	_frame(-10.11,-33.95,-PI/2)
	_case(1.76,"sa_wine_baize",false)
	_frame(-10.11,-31.32,-PI/2)
	_b(0,.27,.005,2.58,.44,.58,"walnut",true)
	_b(0,.96,.04,2.66,.08,.72,"oak",true)
	for side:int in [-1,1]:
		_b(side*1.233,.68,.01,.095,.56,.63,"walnut")
		_b(side*.65,.35,.321,1.16,.192,.061,"oak")
	_drawer(0,.20,.323,2.44,.19)
	_panel(0,1.97,-.07,.91,1.15,"sa_collection_record")
	for s:int in [-1,1]:
		_piece("dom_urn",s*.96,1.007,.04,.166,.22,.166,"blue_glaze")

func _collection_table() -> void:
	_frame(-12.72,-31.35)
	_piece("sa_print",0,.031,0,1.11,5.51,1,"sa_runner",Vector3(-PI/2,0,0))
	_frame(-14.97,-31.53,.14)
	for dir:int in [-1,1]:
		_b(dir*1.07,.103,0,.42,.13,1.14,"walnut")
		for z:float in [-.42,.42]:
			_piece("dom_baluster",dir*1.07,.13,z,.16,.71,.16,"oak")
		_b(dir*1.07,.71,0,.115,.12,1.05,"walnut")
	estate.rod(Vector3(-1.06,.369,0),Vector3(1.06,.369,0),.089,"bronze")
	_b(0,.77,0,2.67,.16,1.19,"walnut",true)
	_b(0,.877,0,2.76,.062,1.25,"oak")
	_b(0,.914,0,2.45,.015,1.01,"sa_green_baize")
	for s:int in [-1,1]:
		_b(0,.924,s*.478,2.37,.004,.014,"bronze")
	# The open travelling case shows its empty fitted velvet tray and twin lid stays.
	_b(-.43,.973,.032,1.09,.098,.57,"walnut")
	_b(-.43,1.030,.032,1.02,.024,.50,"sa_wine_baize")
	for s:int in [-1,1]:
		_b(-.43+s*.523,1.068,.032,.050,.16,.57,"oak")
		_b(-.43,1.064,.032+s*.265,1.05,.14,.037,"oak")
		_b(-.43+s*.337,1.10,.306,.075,.081,.017,"bronze")
		estate.rod(Vector3(-.43+s*.475,1.09,.02),Vector3(-.43+s*.475,1.37,-.237),.014,"bronze")
	_b(-.43,1.33,-.286,1.085,.47,.060,"walnut",false,Vector3(-.22,0,0))
	_b(-.43,1.34,-.246,1.01,.399,.025,"sa_wine_baize",false,Vector3(-.22,0,0))
	for j in 2:
		_piece("tailored",-.62+j*.36,1.071,.034,.04,.063,.436,"sa_wine_baize")
	_piece("sa_print",-.43,1.34,-.214,.22,.187,1,"sa_family_seal",Vector3(-.22,0,0))
	# Ledger left open to the museum transfer, loose card, blotter, seal and fountain pen.
	_b(.68,.934,.03,.69,.022,.49,"hide",false,Vector3(0,-.07,0))
	for s:int in [-1,1]:
		_b(.68+s*.155,.959,.029,.308,.038,.413,"linen",false,Vector3(0,-.07,0))
		_piece("sa_print",.68+s*.155,.982,.029,.291,.395,1,"sa_collection_record",Vector3(-PI/2,-.07,0))
	_b(.688,.984,.226,.018,.004,.094,"wine",false,Vector3(0,-.07,0))
	estate.rod(Vector3(.583,.957,.352),Vector3(.794,.957,.310),.016,"walnut")
	_piece("cyl",.950,.966,-.28,.074,.083,.074,"blue_glaze")
	_piece("dom_baluster",1.034,.926,-.183,.084,.144,.084,"walnut")

func _return_wall() -> void:
	_frame(-16.12,-27.35,PI)
	# Return-side key escutcheon, lamp, folded dust cloths and a leather deposit trunk.
	_b(0,.305,-.06,1.69,.55,.72,"oak",true)
	_piece("tailored",0,.626,-.06,1.72,.121,.74,"hide")
	for s:int in [-1,1]:
		_b(s*.58,.316,.311,.050,.52,.028,"bronze")
		_b(s*.58,.49,.332,.078,.115,.023,"walnut")
	for j in 3:
		_piece("tailored",.36,.724+j*.057,-.02,.51,.069,.29,"sa_cream_baize")
	_frame(DOOR_X,-27.228,PI)
	for side:int in [-1,1]:
		_b(side*1.10,1.31,.026,.13,2.62,.085,"walnut")
		_b(side*1.18,1.31,.029,.035,2.67,.092,"oak")
	_b(0,2.598,.028,2.34,.103,.086,"walnut")
	# Place the return lever on the intact masonry beside the concealed opening.
	_b(-1.32,1.24,.027,.154,.253,.050,"bronze")
	_piece("cyl",-1.32,1.28,.060,.062,.025,.062,"gold",Vector3(PI/2,0,0))
	_b(-1.32,1.237,.078,.013,.046,.006,"walnut")
	_frame(0,0)

func _lighting() -> void:
	for x:float in [-16.15,-13.81,-11.47]:
		_ceiling_light(Vector3(x,3.04,-34.35),Vector3(x,1.50,-35.80),Color("#ffe6bd"),3.20,52)
	_ceiling_light(Vector3(-14.9,3.13,-31.34),Vector3(-14.95,.80,-31.55),Color("#ffe9c9"),2.40,58)
	_ceiling_light(Vector3(-15.17,3.03,-29.68),Vector3(-17.35,1.23,-31.54),Color("#d4e5e9"),2.10,58)
	_ceiling_light(Vector3(-11.79,3.04,-29.92),Vector3(-10.3,1.21,-31.31),Color("#f9e3c1"),3.00,51)
	estate.lamp(Vector3(-13.1,2.5,-28.76),4.6,.68,Color("#ffe1bc"))

func _ceiling_light(at:Vector3,target:Vector3,tint:Color,energy:float,angle:float) -> void:
	estate.piece("cyl",at+Vector3.UP*.065,Vector3(.27,.105,.27),"walnut")
	estate.piece("cyl",at,Vector3(.215,.054,.215),"bronze")
	estate.piece("cyl",at-Vector3.UP*.029,Vector3(.15,.012,.15),"light")
	var spot:=SpotLight3D.new()
	add_child(spot)
	spot.position=at-Vector3.UP*.08
	spot.look_at(to_global(target))
	spot.light_color=tint
	spot.light_energy=energy*(.48 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 1.0)
	spot.spot_angle=angle
	spot.spot_range=6.9
	spot.shadow_enabled=true
	spot.shadow_bias=.021
	spot.distance_fade_enabled=true
	spot.distance_fade_begin=22
	spot.distance_fade_length=6

func _register_drawer(manager:Node) -> void:
	var body:=AnimatableBody3D.new()
	body.name="FeltInventoryDrawer"
	body.sync_to_physics=false
	body.transform=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-10.11,.689,-31.32))
	add_child(body)
	_leaf_part(body,"box",Vector3(0,-.157,.0),Vector3(2.36,.044,.56),"oak")
	_leaf_part(body,"box",Vector3(0,-.128,0),Vector3(2.28,.024,.50),"sa_wine_baize")
	_leaf_part(body,"box",Vector3(0,.01,.309),Vector3(2.41,.379,.076),"walnut")
	_leaf_part(body,"box",Vector3(0,.01,.358),Vector3(2.33,.293,.036),"oak")
	_leaf_part(body,"box",Vector3(0,-.013,-.254),Vector3(2.34,.265,.035),"oak")
	for side:int in [-1,1]:
		_leaf_part(body,"box",Vector3(side*1.155,-.008,0),Vector3(.040,.290,.55),"oak")
		_leaf_part(body,"cyl",Vector3(side*.71,.016,.399),Vector3(.035,.19,.035),"bronze",Vector3(0,0,PI/2))
		for q:int in [-1,1]:
			_leaf_part(body,"box",Vector3(side*.71+q*.079,.015,.384),Vector3(.024,.024,.08),"bronze")
	# Narrow divided empty trays, each faced with its own fabric seam.
	for col in 4:
		_leaf_part(body,"box",Vector3(-.69+col*.46,-.085,.002),Vector3(.024,.097,.482),"sa_wine_baize")
	_leaf_part(body,"cyl",Vector3(0,.037,.387),Vector3(.070,.015,.070),"bronze",Vector3(PI/2,0,0))
	_leaf_part(body,"box",Vector3(0,.035,.396),Vector3(.009,.021,.005),"walnut")
	estate.shape_on(body,Vector3(2.36,.35,.55),Vector3(0,-.006,.018))
	manager.register_door("armory_drawer",[{"body":body,"offset":Vector3(-.48,0,0),"angle":0.0}],
		[{"at":Vector3(-11.49,0,-31.31),"r":1.12}],
		[AABB(Vector3(-10.96,.49,-32.53),Vector3(.90,.39,2.42))],
		"Отпереть и выдвинуть ящик","Задвинуть и запереть ящик","wardrobe",.89)
