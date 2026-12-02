extends RefCounted
## Modelled furniture at architectural scale. Local frames keep loose props with their furniture.
const Estate = preload("res://scripts/estates/estate_geometry.gd")
const FABRIC = preload("res://assets/estate/domestic/flax.jpg")
const RUG = preload("res://assets/estate/domestic/kilim.jpg")
const LANDSCAPE = preload("res://assets/estate/domestic/estero_evening.jpg")
const CERAMIC = preload("res://assets/estate/domestic/azulejo.jpg")
var e: Estate

static func build(estate: Estate) -> void:
	var artist = new()
	artist.e = estate
	artist._meshes()
	artist._bedroom()
	artist._kitchen()
	artist._sala()
	artist._perimeter_furniture()
	artist._screen_wall()
	artist._writing_desk()
	artist._pantry()
	artist._cookline_details()
	artist._music_corner()
	artist._valet()
	estate.furniture_frame = Transform3D.IDENTITY

func _material(key: String, tint: String, rough: float, texture: Texture2D = null, repeat := Vector3.ONE) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.albedo_texture = texture
	mat.uv1_scale = repeat
	mat.roughness = rough
	e.materials[key] = mat

func _meshes() -> void:
	_material("peacock_velvet","#48706d",.93,FABRIC,Vector3(7,4,1))
	_material("dove_linen","#f2deba",.92,FABRIC,Vector3(6,4,1))
	_material("rust_linen","#b86647",.89,FABRIC,Vector3(7,4,1))
	_material("saffron","#d5a354",.93,FABRIC,Vector3(4,3,1))
	_material("oat_wool","#ffffff",.96,preload("res://assets/estate/domestic/oat_wool.jpg"))
	_material("galley_runner","#ffffff",.96,preload("res://assets/estate/domestic/galley_runner.jpg"))
	_material("kilim_wool","#ffffff",.98,RUG)
	_material("botanical","#ffffff",.91,preload("res://assets/estate/domestic/print_0.jpg"))
	_material("sleeve_a","#ffffff",.89,preload("res://assets/estate/domestic/print_1.jpg"))
	_material("sleeve_b","#ffffff",.89,preload("res://assets/estate/domestic/print_2.jpg"))
	_material("woodcut","#ffffff",.91,LANDSCAPE)
	_material("quilted","#ffffff",.91,preload("res://assets/estate/domestic/stitched_quilt.jpg"))
	_material("quilt_edge","#ffffff",.91,preload("res://assets/estate/domestic/rust_border.jpg"))
	_material("blue_tiles","#ffffff",.26,CERAMIC,Vector3(27,4,1))
	_material("enamel","#e5d7bd",.24)
	_material("glaze","#326168",.22)
	_material("range_green","#365348",.34)
	_material("telecast","#ffffff",.24,preload("res://assets/estate/domestic/canal_ocho.jpg"))
	var tube: StandardMaterial3D = e.materials["telecast"]
	tube.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material("score_paper","#ffffff",.92,preload("res://assets/estate/domestic/nocturno.jpg"))
	_material("pressed_vinyl","#ffffff",.35,preload("res://assets/estate/domestic/marea_lp.jpg"))
	_material("bakelite","#28252c",.36)
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE
	e.meshes["dom_plane"] = plane
	e.meshes["tailored"] = _padded_mesh()
	e.meshes["dom_welt"] = _padded_mesh(.36,.27,20,8)
	e.meshes["fan_blade"] = _palm_leaf()
	e.meshes["hung_coat"] = _coat_mesh()
	e.meshes["feather_pillow"] = _padded_mesh(.61,.55)
	for kind: String in ["bowl","urn","cup","plate","shade","baluster","decanter","bell","tumbler","moka"]:
		e.meshes["dom_"+kind] = _pottery(kind)
	e.meshes["coverlet"] = _coverlet()
	e.meshes["curtain"] = _curtain()
	e.meshes["throw_band"] = _coverlet(true)

func _signed_pow(v: float, exponent: float) -> float:
	return signf(v)*pow(absf(v),exponent)

func _padded_mesh(vertical_curve:=.36, plan_curve:=.27, longitudes:=36, latitudes:=16) -> ArrayMesh:
	# Two independent superellipse exponents give a welted cushion its square plan and soft crown.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in latitudes+1:
		var lat := lerpf(-PI*.5+.0001,PI*.5-.0001,float(row)/latitudes)
		for col in longitudes+1:
			var az := TAU*float(col)/longitudes
			var belt := 0.0 if row==0 or row==latitudes else pow(cos(lat),vertical_curve)
			var x := _signed_pow(cos(az),plan_curve)
			var z := _signed_pow(sin(az),plan_curve)
			var y := _signed_pow(sin(lat),vertical_curve)
			var welt := 1.0+.016*exp(-pow((absf(y)-.63)/.11,2))
			st.set_uv(Vector2(float(col)/longitudes,float(row)/latitudes))
			var n := Vector3(_signed_pow(cos(az),2.0-plan_curve)*pow(cos(lat),2.0-vertical_curve),_signed_pow(sin(lat),2.0-vertical_curve),_signed_pow(sin(az),2.0-plan_curve)*pow(cos(lat),2.0-vertical_curve))
			st.set_normal(n.normalized())
			st.add_vertex(Vector3(x*belt*welt,y,z*belt*welt)*.5)
	for y in latitudes:
		for x in longitudes:
			var stride := longitudes+1
			var i := y*stride+x
			for k:int in [i,i+1,i+stride+1,i,i+stride+1,i+stride]:
				st.add_index(k)
	return st.commit()

func _pottery(kind: String) -> ArrayMesh:
	# Cross sections include the inner walls, turned feet, rolled lip and glaze-catching shoulder.
	var profiles := {
		"moka":[[.001,0],[.45,0],[.47,.05],[.31,.45],[.28,.47],[.35,.54],[.47,.93],[.44,.95],[.10,1],[.001,1]],
		"bowl":[[.05,0],[.24,0],[.27,.09],[.39,.16],[.475,.31],[.5,.51],[.48,.55],[.455,.51],[.432,.33],[.34,.19],[.16,.11],[.001,.11]],
		"plate":[[.001,0],[.30,0],[.32,.014],[.41,.026],[.50,.057],[.50,.065],[.485,.071],[.36,.039],[.25,.025],[.001,.025]],
		"cup":[[.001,0],[.28,0],[.33,.12],[.45,.82],[.45,.90],[.405,.91],[.398,.82],[.27,.15],[.001,.15]],
		"tumbler":[[.001,0],[.34,0],[.36,.08],[.43,.88],[.405,.90],[.37,.84],[.31,.11],[.001,.11]],
		"urn":[[.001,0],[.30,0],[.32,.07],[.28,.13],[.44,.27],[.5,.48],[.47,.66],[.35,.76],[.19,.84],[.17,.94],[.205,.98],[.21,1],[.16,1],[.145,.94],[.001,.84]],
		"decanter":[[.001,0],[.32,0],[.42,.09],[.43,.53],[.37,.65],[.145,.75],[.135,.94],[.17,.96],[.17,1],[.12,1],[.12,.93],[.001,.84]],
		"shade":[[.46,0],[.49,0],[.5,.035],[.32,.935],[.315,.96],[.29,.96],[.29,.92],[.465,.035],[.46,0]],
		"bell":[[.49,0],[.50,.025],[.47,.09],[.325,.19],[.24,.49],[.15,.77],[.105,.87],[.105,.98],[.001,1]],
		"baluster":[[.001,0],[.39,0],[.40,.065],[.32,.08],[.29,.15],[.38,.22],[.36,.29],[.21,.38],[.19,.65],[.27,.78],[.36,.86],[.32,.94],[.38,1],[.001,1]]}
	var profile: Array = profiles[kind]
	var slices := 40 if kind=="shade" else (16 if kind in ["baluster","decanter","cup","tumbler"] else 24)
	if kind=="moka":
		slices=8
	var stride := slices+1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profile.size():
		var pair: Array = profile[j]
		for k in stride:
			var a := k*TAU/slices
			var radius: float = pair[0]
			if kind=="shade":
				radius *= 1.0+.034*cos(a*20.0)
			st.set_uv(Vector2(float(k)/slices,1.0-float(pair[1])))
			st.add_vertex(Vector3(cos(a)*radius,pair[1],sin(a)*radius))
	for j in profile.size()-1:
		for k in slices:
			var i := j*stride+k
			for idx: int in [i,i+1,i+stride+1,i,i+stride+1,i+stride]:
				st.add_index(idx)
	st.generate_normals()
	return st.commit()

func _coverlet(band := false) -> ArrayMesh:
	# Fabric wraps over both long sides and hangs lower at the two front corners.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 35:
		for i in 65:
			var u := i/32.0-1.0
			var v := j/34.0 if not band else .72+.20*j/34.0
			var side := clampf((absf(u)-.83)/.17,0,1)
			var foot := clampf((v-.83)/.17,0,1)
			var ripple := sin(7*u+v*11)+.53*cos(19*u-v*8)+.24*sin(49*u+v*4)
			var x := clampf(u,-.83,.83)*1.32+signf(u)*(.075*sin(side*PI/2)+.025*side*ripple)
			var z := minf(v,.83)*2.11 +.085*sin(foot*PI/2)
			var y := .676+.023*ripple-.25*side*side-.20*foot*foot+.014*sin(u*10.0+v*17)
			st.set_uv(Vector2((u+1)*.5,v))
			st.add_vertex(Vector3(x,y+(.009 if band else 0),z))
	for j in 34:
		for i in 64:
			var idx := j*65+i
			for k: int in [idx,idx+1,idx+66,idx,idx+66,idx+65]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()

func _curtain() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 13:
		var v := j/12.0
		for i in 65:
			var u := i/64.0
			var x := (u-.5)*(.91+.15*v+.035*sin(v*PI*2))
			var z := (.080+.057*v)*cos(u*PI*14+.48*v)+.019*sin(u*27+v*3)
			st.set_uv(Vector2(u,v))
			st.add_vertex(Vector3(x,1-v+.011*v*v*sin(u*PI*8),z))
	for j in 12:
		for i in 64:
			var n := j*65+i
			for k: int in [n,n+1,n+66,n,n+66,n+65]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()

func _frame(x:float,z:float,yaw:=0.0) -> void:
	e.furniture_frame = Transform3D(Basis(Vector3.UP,yaw),Vector3(x,0,z))

func _p(kind:String,x:float,y:float,z:float,w:float,h:float,d:float,mat:String,rot:=Vector3.ZERO) -> void:
	e.piece(kind,Vector3(x,y,z),Vector3(w,h,d),mat,rot)

func _turn(kind:String,x:float,y:float,z:float,w:float,h:float,mat:String) -> void:
	_p("dom_"+kind,x,y,z,w,h,w,mat)

func _pillow(x:float,y:float,z:float,w:float,h:float,d:float,mat:String,rot:=Vector3.ZERO) -> void:
	var mesh := "dom_welt" if minf(w,minf(h,d))<.071 else "tailored"
	_p(mesh,x,y,z,w,h,d,mat,rot)

func _rug(w:float,d:float,cloth:="kilim_wool") -> void:
	_p("dom_plane",0,.028,0,w,d,1,cloth,Vector3(-PI/2,0,0))
	for side:int in [-1,1]:
		for i in 66:
			var z := (i/65.0-.5)*d*.98
			e.rod(Vector3(side*w*.495,.03,z),Vector3(side*(w*.5+.065+.025*sin(i*7)),.024,z+.009*sin(i*2)),.016,"linen")

func _lamp(x:float,y:float,z:float) -> void:
	_turn("urn",x,y,z,.32,.37,"glaze")
	_turn("baluster",x,y+.36,z,.095,.102,"gold")
	_turn("shade",x,y+.43,z,.57,.38,"dove_linen")
	_p("cyl",x,y+.46,z,.42,.012,.42,"light")
	_turn("urn",x,y+.796,z,.05,.052,"gold")

func _book(x:float,y:float,z:float,w:float,d:float,mat:String,angle:float) -> void:
	for dy:float in [.006,.050]:
		e.box(x,y+dy,z,w,.012,d,mat,false,Vector3(0,angle,0))
	e.box(x,y+.028,z,w*.975,.032,d*.98,"linen",false,Vector3(0,angle,0))

func _curtains(x:float) -> void:
	for side:int in [-1,1]:
		var mid := x+side*5.45
		_frame(mid,-16.37)
		e.rod(Vector3(-2.39,3.54,0),Vector3(2.39,3.54,0),.052,"gold")
		for dir:int in [-1,1]:
			for j in 6:
				_turn("baluster",dir*1.78+(j-2.5)*.11,3.41,0,.065,.12,"gold")
			_p("curtain",dir*1.79,.075,-.02,1.0,3.41,1,"dove_linen",Vector3(0,PI,0))
	_frame(0,0)

func _bedroom() -> void:
	_curtains(-19)
	_frame(-19,-23.28)
	_rug(5.24,4.52,"oat_wool")
	_frame(-19,-26.10)
	# Walnut reading alcove. Padded vertical flutes follow a shallow stepped crown.
	e.box(0,1.08,-.24,5.75,2.14,.20,"walnut",true)
	for i in 25:
		var x := (i-12)*.215
		var h := 1.53+.47*sqrt(maxf(0,1-pow(x/2.63,2)))
		_pillow(x,h*.5+.10,-.103,.222,h,.18,"peacock_velvet")
	for i in 2:
		var x := -2.80+i*5.60
		e.box(x,1.10,-.10,.055,2.14,.09,"gold")
	# Low platform with split oak rails and a full-size upholstered mattress.
	e.box(0,.27,1.20,2.19,.28,2.37,"oak",true)
	for side:int in [-1,1]:
		for z:float in [.19,2.16]:
			_turn("baluster",side*.91,.035,z,.20,.25,"walnut")
	_pillow(0,.46,1.19,2.13,.34,2.28,"dove_linen")
	e.shape_on(e.masonry,Vector3(2.07,.59,2.21),Vector3(0,.315,1.19))
	for side:int in [-1,1]:
		_p("feather_pillow",side*.52,.81,.39,.95,.27,.68,"dove_linen",Vector3(.34,side*.08,0))
		_p("feather_pillow",side*.45,.77,.71,.67,.23,.47,"saffron" if side<0 else "rust_linen",Vector3(.22,side*-.14,0))
	_p("coverlet",0,0,.64,1,1,1,"quilted")
	_p("throw_band",0,0,.64,1,1,1,"quilt_edge")
	for side:int in [-1,1]:
		var x := side*1.72
		e.box(x,.45,.52,.79,.43,.63,"oak",true)
		e.box(x,.68,.52,.84,.065,.69,"walnut")
		for dx:float in [-.29,.29]:
			for dz:float in [-.21,.21]:
				_turn("baluster",x+dx,.015,.52+dz,.10,.245,"walnut")
		e.box(x,.46,.846,.65,.25,.034,"walnut")
		_turn("urn",x,.44,.88,.072,.054,"gold")
		_lamp(x+side*.13,.712,.40)
		_book(x-side*.15,.719,.65,.26,.23,"wine",side*.11)
		e.lamp(Vector3(-19+x,1.28,-25.68),4.4,.74,Color("#ffe1ac"))
	_spectacles(1.59,.781,.64)
	# Upholstered luggage bench, straps and brass closures on a weathered weekender.
	_frame(-19,-22.29)
	for dir:int in [-1,1]:
		for z:float in [-.21,.21]:
			_turn("baluster",dir*.80,.042,z,.133,.38,"oak")
	_pillow(0,.44,0,1.91,.16,.60,"peacock_velvet")
	_pillow(-.47,.72,-.04,.81,.41,.42,"oak",Vector3(0,.07,0))
	for dx:float in [-.68,-.27]:
		e.box(dx,.726,.158,.043,.31,.028,"walnut")
		e.box(dx,.75,.178,.063,.078,.018,"gold")
	e.rod(Vector3(-.60,.91,-.02),Vector3(-.56,.99,-.02),.031,"walnut")
	e.rod(Vector3(-.56,.99,-.02),Vector3(-.39,.99,-.02),.031,"walnut")
	e.rod(Vector3(-.39,.99,-.02),Vector3(-.35,.91,-.02),.031,"walnut")
	# Tall linen press and open shelves show folded household textiles.
	_frame(-12.98,-26.12)
	e.box(0,.16,0,3.98,.24,.84,"walnut",true)
	for side:int in [-1,1]:
		e.box(side*1.91,1.48,-.008,.13,2.60,.80,"oak",true)
	e.box(0,1.43,-.36,3.78,2.48,.08,"walnut")
	e.box(0,2.82,-.02,4.03,.14,.90,"oak")
	for j in 3:
		var x := -1.32+j*.89
		e.box(x,1.53,.39,.86,2.41,.10,"oak",true)
		for y:float in [.88,2.01]:
			e.box(x,y,.46,.70,.90,.04,"walnut")
			e.box(x,y,.489,.61,.80,.028,"oak")
		e.rod(Vector3(x+.26,1.36,.52),Vector3(x+.26,1.55,.52),.032,"gold")
	for j in 4:
		e.box(1.40,.43+j*.60,.02,.88,.056,.71,"oak")
		for k in 3:
			_pillow(1.40,.53+j*.60+k*.088,.06,.67,.102,.41,"dove_linen" if (k+j)%3 else "rust_linen")
	_frame(-24.6,-25.78)
	# Cedar travelling chest under the rear window.
	e.box(0,.42,0,1.63,.69,.76,"oak",true)
	_pillow(0,.82,0,1.69,.16,.80,"walnut")
	for x:float in [-.58,.58]:
		e.box(x,.45,.39,.072,.65,.035,"gold")
		e.box(x,.70,.413,.13,.14,.031,"walnut")
	_book(.33,.90,0,.47,.34,"marine",.12)
	_frame(0,0)

func _chair(x:float,z:float,dir:int) -> void:
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			e.rod(Vector3(x+sx*.265,.035,z+sz*.257),Vector3(x+sx*.191,.47,z+sz*.18),.050,"oak")
	_pillow(x,.485,z,.53,.105,.52,"hide")
	e.shape_on(e.masonry,Vector3(.49,.50,.46),Vector3(x,.28,z))
	for sx:int in [-1,1]:
		e.rod(Vector3(x+sx*.20,.44,z+dir*.176),Vector3(x+sx*.255,.94,z+dir*.286),.05,"oak")
	_pillow(x,.83,z+dir*.273,.54,.22,.07,"oak",Vector3(dir*.14,0,0))

func _kitchen() -> void:
	_curtains(0)
	_frame(0,-26.18)
	# Counter broken around the open sink bowl and a deep enamel range.
	for bay:int in [-3,-2,-1,1,2,3]:
		var x := bay*1.33
		e.box(x,.47,0,1.30,.79,.90,"range_green",true)
		e.box(x,.90,0,1.34,.08,1.03,"marble")
		for s:int in [-1,1]:
			var xx := x+s*.317
			e.box(xx,.49,.468,.596,.67,.043,"sage")
			e.box(xx,.49,.499,.48,.53,.026,"range_green")
			e.rod(Vector3(xx-s*.18,.59,.53),Vector3(xx-s*.18,.72,.53),.025,"gold")
	# Central range with two enamel doors, glass, five knobs and cast-iron pan supports.
	e.box(0,.47,.012,1.32,.86,.96,"range_green",true)
	e.box(0,.50,.505,1.23,.65,.055,"walnut")
	for s:int in [-1,1]:
		e.box(s*.302,.43,.551,.55,.44,.057,"range_green")
		e.box(s*.302,.43,.587,.39,.27,.023,"bakelite")
		e.rod(Vector3(s*.302-.19,.663,.615),Vector3(s*.302+.19,.663,.615),.038,"gold")
	e.box(0,.932,0,1.36,.056,.98,"iron")
	for j in 5:
		_p("cyl",(j-2)*.22,.81,.555,.102,.056,.102,"gold",Vector3(PI/2,0,0))
	for x:float in [-.35,.35]:
		for z:float in [-.20,.20]:
			_p("cyl",x,.966,z,.31,.03,.31,"black")
			for a:int in 3:
				e.box(x,.99,z,.38,.032,.029,"iron",false,Vector3(0,a*PI/3,0))
	_turn("bowl",.35,1.0,.20,.32,.32,"iron")
	e.rod(Vector3(.46,1.13,.20),Vector3(.73,1.21,.20),.047,"walnut")
	_moka(-.35,.996,-.20)

	# Hand painted panel and restrained plaster hood with wide copper lip.
	_p("dom_plane",0,1.63,-.50,9.40,1.36,1,"blue_tiles")
	e.box(0,2.46,-.11,2.25,.12,.97,"gold")
	_p("pot",0,2.80,-.13,2.15,.62,1.00,"lime",Vector3(PI,0,0))
	e.box(0,3.65,-.22,.94,1.19,.56,"lime")
	for dir:int in [-1,1]:
		var x := dir*2.88
		for j in 2:
			e.box(x,1.77+j*.56,-.30,2.80,.068,.40,"oak")
			for i in 6:
				var xx := x-1.10+i*.426
				if j==0:
					_turn("urn",xx,1.808,-.28,.19+.035*(i%3),.25+.046*(i%3),"glaze" if i%2 else "enamel")
				else:
					for k in 3:
						_turn("bowl",xx,2.365+k*.040,-.28,.27,.20,"enamel" if k%2 else "glaze")
		for sx:int in [-1,1]:
			e.rod(Vector3(x+sx*1.09,1.52,-.43),Vector3(x+sx*1.09,1.74,-.13),.04,"gold")
	# Fluted white apron sink, recessed water surface, curved brass tap.
	var sink_x := -5.23
	e.box(sink_x,.48,0,1.25,.82,.89,"range_green",true)
	for side:int in [-1,1]:
		e.box(sink_x+side*.55,.96,0,.16,.13,.97,"enamel")
		e.box(sink_x,.95,side*.4,.99,.13,.17,"enamel")
	e.box(sink_x,.874,0,.96,.04,.62,"metal")
	e.box(sink_x,.77,.45,1.20,.37,.11,"enamel")
	for i in 17:
		_pillow(sink_x+(i-8)*.065,.76,.513,.047,.30,.043,"enamel")
	_tap(sink_x,.99,-.31)
	e.box(2.62,.965,.02,.82,.06,.48,"oak",false,Vector3(0,-.12,0))
	for i in 3:
		_p("sphere",2.45+i*.12,1.05,.05+sin(i)*.07,.13,.14,.13,"ochre")
	_turn("urn",1.33,.945,-.24,.23,.27,"glaze")
	for j in 4:
		var top := Vector3(1.33+(j-1.5)*.068,1.51+.04*sin(j),-.24+.037*cos(j))
		e.rod(Vector3(1.33,1.16,-.24),top,.019,"oak")
		_pillow(top.x,top.y,top.z,.075,.105,.022,"oak",Vector3(0,j*.48,0))
	# Breakfast table with a linen runner, six bent-backed chairs and a half-finished setting.
	_frame(0,-24.76)
	_rug(6.6,.88,"galley_runner")
	_frame(0,-21.5)
	for side:int in [-1,1]:
		_turn("baluster",side*1.08,.04,0,.48,.70,"oak")
		_pillow(side*1.08,.12,0,.58,.13,1.12,"walnut")
	e.rod(Vector3(-1.06,.30,0),Vector3(1.06,.30,0),.104,"oak")
	_pillow(0,.79,0,3.54,.12,1.33,"oak")
	e.shape_on(e.masonry,Vector3(3.43,.78,1.22),Vector3(0,.414,0))
	e.box(0,.856,0,3.32,.012,.39,"dove_linen")
	for i in 3:
		for side:int in [-1,1]:
			var x := (i-1)*1.03
			_chair(x,side*.96,side)
			_turn("plate",x,.854,side*.411,.29,1.0,"enamel")
			_turn("plate",x,.885,side*.411,.20,.70,"glaze")
			_turn("tumbler",x+.203,.86,side*.242,.089,.129,"glaze")
			e.rod(Vector3(x-.20,.873,side*.33),Vector3(x-.20,.873,side*.54),.015,"metal")
			for k in 3:
				e.rod(Vector3(x-.21+k*.01,.873,side*.33),Vector3(x-.21+k*.01,.873,side*.29),.006,"metal")
	_turn("bowl",.03,.862,0,.39,.49,"glaze")
	for j in 6:
		_p("sphere",.02+cos(j*2.4)*.085,1.02+.052*(j%2),sin(j*2.4)*.08,.116,.12,.12,"ochre")
	for i in 3:
		_pendant((i-1)*1.14,0,2.47,.48)
	e.lamp(Vector3(0,2.4,-21.5),7.8,1.06,Color("#ffe4bb"))
	e.lamp(Vector3(0,2.14,-25.01),5.8,.87,Color("#ffdea7"))
	_frame(0,0)

func _tap(x:float,y:float,z:float) -> void:
	e.rod(Vector3(x,y,z),Vector3(x,y+.28,z),.038,"gold")
	var prev := Vector3(x,y+.28,z)
	for j in 10:
		var t := (j+1)*PI/10
		var tip := Vector3(x,y+.28+sin(t)*.12,z+.12*(1-cos(t)))
		e.rod(prev,tip,.037,"gold")
		prev=tip

func _pendant(x:float,z:float,y:float,w:float) -> void:
	e.rod(Vector3(x,4.48,z),Vector3(x,y+.40,z),.024,"black")
	_turn("bell",x,y,z,w,.45,"gold")
	_p("cyl",x,y+.006,z,w*.90,.014,w*.90,"light")

func _sofa(x:float,z:float,yaw:float,n:int,cloth:String) -> void:
	_frame(x,z,yaw)
	var width := .36+n*.84
	# A shadow gap and splayed tapered feet under a continuous oak plinth.
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			e.rod(Vector3(sx*(width*.47),.038,sz*.43),Vector3(sx*(width*.43),.24,sz*.35),.087,"walnut")
	_pillow(0,.248,0,width-.11,.14,.88,"oak")
	_pillow(0,.38,0,width,.19,.99,cloth)
	e.shape_on(e.masonry,Vector3(width,.58,.96),Vector3(0,.33,0))
	_pillow(0,.72,-.44,width-.13,.68,.22,cloth,Vector3(-.09,0,0))
	for side:int in [-1,1]:
		_pillow(side*(width*.5-.09),.59,-.015,.207,.40,.96,cloth,Vector3(-.09,0,0))
	for i in n:
		var xx := (i-(n-1)*.5)*.84
		_pillow(xx,.514,.052,.82,.22,.79,cloth)
		_pillow(xx,.787,-.289,.814,.54,.232,cloth,Vector3(-.19,(i-1)*.03,0))
	for side:int in [-1,1]:
		if n==1 and side==1:
			continue
		_p("feather_pillow",side*(width*.5-.37),.776,-.09,.45,.43,.167,"saffron" if side<0 else "rust_linen",Vector3(-.19,side*.26,side*.23))

func _sala() -> void:
	_curtains(19)
	_frame(19.12,-21.95,.06)
	_rug(6.32,4.87)
	_sofa(21.33,-21.64,-1.44,3,"peacock_velvet")
	_sofa(16.00,-21.76,1.22,2,"hide")
	_sofa(18.34,-24.12,.24,1,"peacock_velvet")
	_frame(18.93,-21.74,.19)
	# Two nested oval tables, with a ceramic cruet, a rumpled reading stack and the morning cup.
	for item:int in 2:
		var xx := -.28+item*.97
		var zz := -.08+item*.37
		var h := .47-item*.10
		var w := 1.53-item*.63
		for i in 3:
			var a := i*TAU/3+.21
			e.rod(Vector3(xx+cos(a)*w*.36,.035,zz+sin(a)*.35),Vector3(xx+cos(a)*w*.28,h,zz+sin(a)*.25),.056,"gold")
		_p("cyl",xx,h,zz,w,.07,.87-item*.21,"walnut")
		e.shape_on(e.masonry,Vector3(w*.83,h,.64-item*.12),Vector3(xx,h*.50,zz))
	_book(-.47,.509,-.02,.46,.32,"marine",-.22)
	_book(-.43,.563,.015,.37,.27,"rust_linen",.12)
	_turn("urn",.10,.509,-.25,.18,.27,"glaze")
	_turn("plate",.69,.409,.28,.19,.46,"enamel")
	_turn("cup",.69,.433,.28,.11,.11,"glaze")
	_frame(16.97,-26.44)
	# Carved fireplace surround, projecting shelf, soot-dark opening with irregular split wood.
	e.box(0,.13,.23,3.54,.19,.83,"sandstone",true)
	e.box(0,.82,.04,3.16,1.40,.48,"lime",true)
	e.box(0,.70,.31,1.89,.94,.068,"walnut")
	e.box(0,.70,.359,1.69,.78,.045,"bakelite")
	for side:int in [-1,1]:
		for j in 3:
			e.box(side*1.22,.395+j*.36,.35,.37,.33,.15,"sandstone")
	e.box(0,1.38,.29,3.31,.15,.57,"oak")
	e.box(0,1.47,.33,3.58,.075,.68,"walnut")
	for j in 6:
		var a := Vector3(-.70+.08*j,.26+.068*(j%3),.39)
		e.rod(a,a+Vector3(.80,.07*sin(j*2.7),.20*cos(j)),.117,"oak" if j%2 else "walnut")
	# Original woodcut with narrow mat and double moulded frame.
	e.box(0,2.77,-.043,4.79,2.22,.14,"walnut")
	e.box(0,2.77,.035,4.67,2.10,.045,"gold")
	e.box(0,2.77,.069,4.58,2.01,.035,"linen")
	_p("dom_plane",0,2.77,.098,4.36,1.84,1,"woodcut")
	for side:int in [-1,1]:
		_turn("urn",side*1.31,1.51,.34,.23,.33,"glaze" if side==1 else "enamel")
	# A low walnut stereo console, veneered tambour doors and turned brass feet.
	_frame(21.74,-26.12)
	e.box(0,.54,0,3.54,.64,.76,"oak",true)
	e.box(0,.877,0,3.63,.080,.83,"walnut")
	e.box(0,.538,.401,3.40,.49,.038,"walnut")
	for side:int in [-1,1]:
		for sz:int in [-1,1]:
			_turn("baluster",side*1.48,.036,sz*.27,.087,.20,"gold")
		for i in 19:
			_pillow(side*(.82+i*.045),.542,.430,.033,.465,.025,"oak")
	for row in 2:
		e.box(0,.438+row*.22,.423,1.30,.16,.058,"black")
		for j in 3:
			_p("cyl",-.49+j*.144,.438+row*.22,.469,.074,.032,.074,"gold",Vector3(PI/2,0,0))
		e.box(.261,.442+row*.22,.464,.32,.053,.012,"sage")
	# Turntable: concentric grooves, spindle, dust cover hinge and jointed tonearm.
	e.box(-.65,.967,.015,.77,.105,.55,"oak")
	e.box(-.65,1.03,.024,.72,.035,.51,"black")

	_vinyl_record()
	e.rod(Vector3(-.376,1.11,-.146),Vector3(-.406,1.118,.052),.016,"metal")
	e.rod(Vector3(-.406,1.118,.052),Vector3(-.526,1.10,.103),.016,"metal")
	e.box(-.535,1.097,.105,.065,.031,.034,"walnut")
	for side:int in [-1,1]:
		var x := side*1.40
		e.box(x,1.22,-.07,.42,.60,.37,"oak")
		e.box(x,1.22,.128,.365,.54,.029,"bakelite")
		for driver:int in 2:
			var r := .21-driver*.089
			_p("cyl",x,1.12+driver*.27,.154,r,.016,r,"metal",Vector3(PI/2,0,0))
			_p("cyl",x,1.12+driver*.27,.169,r*.84,.021,r*.84,"black",Vector3(PI/2,0,0))
			_p("sphere",x,1.12+driver*.27,.183,r*.36,r*.36,.026,"bakelite")
	# A gatefold sleeve is propped open beside the player, with liner notes and a paper inner.
	for i in 3:
		e.box(.76+i*.058,1.090,-.14,.026,.338,.32,["wine","marine","sage"][i],false,Vector3(0,0,-.08))
	e.box(.29,1.082,-.019,.328,.333,.014,"paper",false,Vector3(-.14,-.12,0))
	_p("dom_plane",.288,1.083,-.006,.320,.325,1,"sleeve_a",Vector3(-.14,-.12,0))
	e.box(.589,1.084,-.066,.314,.332,.014,"linen",false,Vector3(-.14,.43,0))
	for j in 8:
		e.box(.58,1.182-j*.015,-.053,.188-.018*(j%3),.005,.014,"slate",false,Vector3(-.14,.43,0))
	_frame(23.05,-22.77)
	_p("cyl",0,.051,0,.42,.071,.42,"walnut")
	_turn("baluster",0,.081,0,.37,1.24,"oak")
	_turn("shade",0,1.35,0,.78,.53,"dove_linen")
	_p("cyl",0,1.37,0,.65,.025,.65,"light")
	e.lamp(Vector3(23.05,1.54,-22.77),5.4,.74,Color("#ffe3b4"))
	_frame(19,-21.98)
	for i in 3:
		var a := i*TAU/3
		_pendant(cos(a)*.56,sin(a)*.50,2.76+i*.17,.44)
	e.lamp(Vector3(19,2.72,-21.98),8.1,.95,Color("#ffe6c3"))
	e.lamp(Vector3(17,2.94,-24.97),4.3,.60,Color("#ffdfaa"))
	_frame(0,0)

func _vinyl_record() -> void:
	var record := Node3D.new()
	record.name = "VinylRecord"
	record.position = Vector3(21.02,1.069,-26.10)
	e.add_child(record)
	for spec: Array in [[.413,.022,-.014,"metal"],[.402,.014,0.0,"bakelite"],[.012,.025,.022,"metal"]]:
		var disc := CylinderMesh.new()
		disc.radial_segments = 64
		disc.rings = 0
		disc.top_radius = spec[0]*.5
		disc.bottom_radius = disc.top_radius
		disc.height = spec[1]
		var instance := MeshInstance3D.new()
		instance.position.y = spec[2]
		instance.mesh = disc
		instance.material_override = e.materials[spec[3]]
		record.add_child(instance)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 96:
		for q:Vector2 in [Vector2.ZERO,Vector2.from_angle(i*TAU/96),Vector2.from_angle((i+1)*TAU/96)]:
			st.set_normal(Vector3.UP)
			st.set_uv(q*.5+Vector2(.5,.5))
			st.add_vertex(Vector3(q.x*.2005,.008,q.y*.2005))
	var face := MeshInstance3D.new()
	face.mesh = st.commit()
	face.material_override = e.materials["pressed_vinyl"]
	record.add_child(face)

func _print(x:float,y:float,z:float,w:float,mat:String) -> void:
	e.box(x,y,z,w*1.12,w*1.12,.071,"walnut")
	e.box(x,y,z+.045,w*1.065,w*1.065,.024,"linen")
	_p("dom_plane",x,y,z+.061,w,w,1,mat)

func _cabinet(x:float,z:float,yaw:float) -> void:
	_frame(x,z,yaw)
	# Paint-worn open dresser with an arched plate display and deep storage below.
	e.box(0,.54,0,3.00,.96,.62,"range_green",true)
	e.box(0,1.055,0,3.11,.082,.72,"oak")
	for i in 4:
		var xx := (i-1.5)*.735
		e.box(xx,.55,.336,.69,.78,.045,"sage")
		e.box(xx,.54,.371,.54,.60,.031,"range_green")
		e.rod(Vector3(xx+.21,.69,.40),Vector3(xx+.21,.79,.40),.033,"gold")
	for side:int in [-1,1]:
		e.box(side*1.43,1.85,-.03,.095,1.62,.50,"oak")
	e.box(0,1.86,-.25,2.77,1.57,.047,"sage")
	e.box(0,2.69,-.02,3.07,.08,.56,"oak")
	for i in 2:
		var y := 1.64+i*.54
		e.box(0,y,-.04,2.78,.064,.43,"oak")
		e.rod(Vector3(-1.39,y+.132,.139),Vector3(1.39,y+.132,.139),.027,"gold")
		for j in 5:
			var xx := (j-2)*.49
			_p("dom_plate",xx,y+.20,-.11,.37,.45,.37,"glaze" if (j+i)%2 else "enamel",Vector3(1.25,0,0))
	for j in 3:
		_turn("urn",-1+j*.31,1.10,0,.20,.31+j*.05,"enamel" if j%2==0 else "glaze")
	for j in 6:
		_turn("plate",.86,1.10+j*.027,.06,.36,.78,"enamel")

func _perimeter_furniture() -> void:
	# Two bays across from the windows: a practical icebox and a crockery dresser.
	_frame(-8.88,-22.67,PI/2)
	e.box(0,.12,0,1.06,.20,.83,"walnut",true)
	_pillow(0,1.13,0,1.13,1.99,.91,"enamel")
	e.shape_on(e.masonry,Vector3(1.11,2.07,.89),Vector3(0,1.06,0))
	_pillow(0,.80,.447,1.105,1.24,.146,"enamel")
	_pillow(0,1.78,.448,1.105,.68,.146,"enamel")
	e.box(0,1.429,.479,1.04,.031,.061,"metal")
	e.rod(Vector3(-.406,1.07,.575),Vector3(-.406,1.35,.575),.042,"metal")
	e.rod(Vector3(-.406,1.51,.575),Vector3(-.406,1.70,.575),.042,"metal")
	_p("dom_plane",.23,1.69,.526,.16,.16,1,"botanical",Vector3(0,0,.09))
	e.box(.09,1.20,.526,.15,.22,.006,"paper",false,Vector3(0,0,-.12))
	_p("cyl",.10,1.29,.537,.038,.018,.038,"wine",Vector3(PI/2,0,0))
	_cabinet(8.86,-23.44,-PI/2)
	# In the suite a single hand-pulled print above the bed complements the fluted headboard.
	_frame(-19,-26.68)
	_print(0,3.12,.02,1.13,"botanical")
	_sofa(-12.50,-21.72,-.83,1,"peacock_velvet")
	_frame(-11.63,-22.42)
	_turn("baluster",0,.04,0,.34,.52,"oak")
	_p("cyl",0,.58,0,.78,.09,.78,"walnut")
	_book(.045,.631,0,.29,.22,"wine",.26)
	_turn("cup",-.20,.63,.1,.098,.111,"glaze")
	# Records stored spine out beneath two framed first pressings.
	_frame(22.15,-26.60)
	for i in 2:
		_print((i-.5)*1.23,2.41,.03,.91,"sleeve_a" if i==0 else "sleeve_b")
	_frame(25.43,-23.23,-.33)
	e.box(0,.23,0,1.55,.35,.59,"oak",true)
	for side:int in [-1,1]:
		e.box(side*.76,.44,0,.076,.52,.62,"walnut")
	for row in 2:
		var base := (row-.5)*.71
		for i in 7:
			e.box(base+(i-3)*.06,.463,0,.042,.37,.36,["wine","marine","oak","linen","sage"][i%5],false,Vector3(0,0,-.09))
	# Fan palm fronds have individual tapered blades and negative space between the fans.
	_frame(24.61,-25.34)
	_turn("urn",0,.02,0,.75,.73,"tile")
	for j in 10:
		var a := j*2.400
		var forward := Vector3(cos(a),0,sin(a))
		var across := Vector3(-sin(a),0,cos(a))
		var mid := forward*(.22+.047*(j%4))+Vector3.UP*(1.31+.15*(j%4))
		e.rod(Vector3(0,.65,0),mid,.024,"olive")
		for k in 13:
			var spread := (k-6)*.15
			var axis := (forward*.32+across*spread+Vector3.UP*(.79-.32*absf(spread))).normalized()
			var length := (.38+.23*(1-absf(spread)))*(.92+.10*sin(j+k))
			var aim := Quaternion(Vector3.UP,axis).get_euler()
			_p("fan_blade",mid.x+axis.x*length*.50,mid.y+axis.y*length*.50,mid.z+axis.z*length*.50,.044,length,.024,"leaf" if (j+k)%4 else "sage",aim)
	_frame(0,0)

func _palm_leaf() -> ArrayMesh:
	# Two faces meet along a raised midrib; the blade narrows sharply toward its tip.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(0,-.50,0),Vector3(-.44,-.16,.06),Vector3(.44,-.16,.06),Vector3(0,-.11,.42),Vector3(-.39,.19,.04),Vector3(.39,.19,.04),Vector3(0,.19,.25),Vector3(0,.50,-.22)]
	for tri: Array in [[0,1,3],[0,3,2],[1,4,6],[1,6,3],[3,6,5],[3,5,2],[4,7,6],[6,7,5]]:
		for idx:int in [0,1,2,2,1,0]:
			st.add_vertex(pts[tri[idx]])
	st.generate_normals()
	return st.commit()

func _screen_wall() -> void:
	_frame(10.03,-22.21,PI/2)
	# The black-glass CRT sits across from the long sofa, in a low cabinet with video tapes.
	e.box(0,.37,0,3.52,.52,.67,"oak",true)
	e.box(0,.65,.01,3.60,.075,.73,"walnut")
	e.box(0,.36,.349,3.33,.36,.028,"walnut")
	for row in 2:
		var dx := (row-.5)*2.12
		for j in 9:
			var x := dx+(j-4)*.101
			e.box(x,.353,.38,.085,.29,.12,["black","slate","marine","wine"][(j+row)%4])
			e.box(x,.409,.447,.058,.099,.009,"paper")
	e.box(0,.40,.395,.79,.17,.13,"black")
	e.box(-.07,.426,.469,.38,.037,.014,"walnut")
	e.box(.257,.401,.469,.056,.031,.011,"sage")
	_pillow(0,1.30,0,1.54,1.19,.73,"walnut")
	_pillow(0,1.30,.337,1.41,1.03,.13,"black")
	_pillow(-.10,1.33,.401,1.10,.83,.09,"bakelite")
	_p("dom_plane",-.10,1.33,.453,1.015,.747,1,"telecast")
	for k in 2:
		_p("cyl",.573,1.46-k*.18,.412,.12,.064,.12,"metal",Vector3(PI/2,0,0))
	for k in 9:
		e.box(.576,1.16-k*.025,.419,.142,.009,.014,"walnut")
	_book(-1.27,.693,.01,.46,.32,"marine",-.08)
	_book(-1.26,.751,.022,.38,.27,"wine",.08)
	_turn("urn",1.24,.694,0,.33,.51,"glaze")
	for dir:int in [-1,1]:
		var x := dir*2.15
		e.box(x,1.96,-.38,.22,.52,.095,"gold")
		e.rod(Vector3(x,1.89,-.35),Vector3(x,1.91,-.12),.040,"gold")
		_turn("shade",x,1.95,-.10,.38,.33,"dove_linen")
	e.lamp(Vector3(11.02,2.1,-22.22),4.6,.59,Color("#ffe5bd"))
	_frame(0,0)

func _writing_desk() -> void:
	_frame(-10.00,-23.28,-PI/2)
	# Correspondence, scent bottles and a little pool of lamplight on the writing ledge.
	var w := 2.45
	e.box(0,.80,0,w,.11,.73,"oak",true)
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			_turn("baluster",sx*1.04,.035,sz*.25,.115,.73,"walnut")
	for sx:int in [-1,1]:
		e.box(sx*.60,.667,0,1.16,.19,.59,"walnut")
		e.box(sx*.60,.67,.310,.98,.12,.043,"oak")
		_p("sphere",sx*.60,.67,.345,.056,.052,.044,"gold")
	e.box(.08,.862,.04,.68,.009,.48,"marine",false,Vector3(0,.06,0))
	for k in 3:
		e.box(.06+.01*k,.871+k*.005,.03,.35,.006,.26,"linen",false,Vector3(0,-.07*k,0))
	for k in 6:
		e.box(.06,.890,-.05+.025*k,.21-.013*(k%3),.002,.003,"slate")
	e.rod(Vector3(.25,.893,.146),Vector3(.44,.893,.104),.014,"gold")
	for j in 3:
		_turn("decanter",-.90+j*.15,.858,-.01,.094+.024*(j%2),.19+.04*(j%2),"glaze" if j==1 else "enamel")
	_lamp(.89,.859,-.09)
	_print(0,1.85,-.37,.68,"botanical")
	e.lamp(Vector3(-10.38,1.54,-22.39),4.2,.53,Color("#ffdea8"))
	_frame(0,0)

func _pantry() -> void:
	_frame(-8.88,-22.67,PI/2)
	# Pantry millwork ties the freestanding refrigerator to the counter height.
	for side:int in [-1,1]:
		var x := side*1.21
		e.box(x,1.11,-.073,1.16,2.15,.66,"oak",true)
		e.box(x,1.17,.273,1.07,1.94,.054,"sage")
		for row in 2:
			e.box(x,.73+row*.88,.312,.88,.76,.023,"range_green")
		e.rod(Vector3(x-side*.39,.95,.367),Vector3(x-side*.39,1.16,.367),.032,"gold")
	e.box(0,2.34,-.07,3.68,.22,.77,"oak")
	for i in 4:
		var x := (i-1.5)*.81
		_turn("bowl",x,2.46,0,.48,.41,"enamel" if i%2 else "glaze")
	_frame(0,0)

func _spectacles(x:float,y:float,z:float) -> void:
	for dir:int in [-1,1]:
		var origin := Vector3(x+dir*.035,y,z)
		for j in 16:
			var a := j*TAU/16
			var b := (j+1)*TAU/16
			e.rod(origin+Vector3(cos(a)*.033,0,sin(a)*.023),origin+Vector3(cos(b)*.033,0,sin(b)*.023),.0046,"walnut")
		e.rod(origin+Vector3(dir*.031,0,0),origin+Vector3(dir*.032,.004,-.070),.0043,"gold")
		e.rod(origin+Vector3(dir*.032,.004,-.070),origin+Vector3(dir*.018,0,-.101),.006,"walnut")
	e.rod(Vector3(x-.009,y,z-.007),Vector3(x+.009,y,z-.007),.004,"gold")

func _moka(x:float,y:float,z:float) -> void:
	_turn("moka",x,y,z,.218,.268,"metal")
	_turn("urn",x,y+.264,z,.039,.037,"bakelite")
	e.rod(Vector3(x+.081,y+.228,z),Vector3(x+.154,y+.22,z),.029,"bakelite")
	e.rod(Vector3(x+.154,y+.22,z),Vector3(x+.159,y+.124,z),.028,"bakelite")
	e.rod(Vector3(x+.159,y+.124,z),Vector3(x+.127,y+.108,z),.023,"bakelite")
	e.rod(Vector3(x-.073,y+.214,z),Vector3(x-.124,y+.249,z),.049,"metal")

func _cookline_details() -> void:
	_frame(0,-26.18)
	# Walnut heat shields under the wall hooks and the saucepan normally used on the range.
	e.rod(Vector3(-3.85,1.55,-.359),Vector3(-2.01,1.55,-.359),.027,"gold")
	for j in 3:
		var x := -3.64+j*.54
		e.rod(Vector3(x,1.56,-.36),Vector3(x,1.49,-.31),.015,"gold")
		e.rod(Vector3(x,1.49,-.31),Vector3(x,1.28,-.311),.035,"walnut")
		_p("dom_plate",x,1.18,-.300,.269+j*.03,.64,.269+j*.03,"metal" if j==1 else "iron",Vector3(PI/2,0,0))
	# A folded tea towel over the cabinet rail and two slices from the breakfast loaf.
	e.rod(Vector3(.81,.79,.565),Vector3(1.50,.79,.565),.029,"gold")
	for x:float in [.826,1.48]:
		e.rod(Vector3(x,.79,.475),Vector3(x,.79,.565),.025,"gold")
	_p("curtain",1.17,.423,.577,.33,.36,.15,"dove_linen")
	e.box(-1.28,.96,.10,.74,.032,.44,"oak",false,Vector3(0,.12,0))
	_p("feather_pillow",-1.36,1.052,.07,.45,.16,.25,"saffron",Vector3(0,-.17,0))
	for j in 2:
		_p("feather_pillow",-1.10+.075*j,1.012,.12,.064,.11,.235,"dove_linen",Vector3(0,.12,-.20-j*.14))
	_frame(0,0)

func _music_corner() -> void:
	_frame(12.37,-26.18,-.045)
	# Console piano: 52 ivory keys from A0 through C8, with the offset black-key groups.
	e.box(0,.70,-.08,1.58,1.25,.48,"walnut",true)
	e.box(0,.10,.045,1.63,.13,.61,"oak")
	e.box(0,1.37,-.07,1.66,.076,.57,"walnut")
	e.box(0,1.403,-.08,1.59,.025,.53,"oak")
	e.box(0,.40,.181,1.39,.45,.042,"oak")
	e.box(0,.711,.294,1.55,.104,.387,"walnut",true)
	for i in 52:
		var x := (i-25.5)*.0237
		e.box(x,.784,.335,.0227,.045,.244,"enamel")
		if i<51 and i%7 not in [1,4]:
			e.box(x+.0119,.821,.287,.0132,.039,.142,"bakelite")
	e.box(0,.789,.195,1.37,.069,.032,"wine")
	for side:int in [-1,1]:
		var x := side*.716
		_pillow(x,.794,.323,.126,.112,.35,"walnut")
		_turn("baluster",x,.075,.433,.12,.596,"walnut")
		e.box(x,.066,.247,.17,.061,.55,"oak")
	for i in 3:
		e.rod(Vector3((i-1)*.063,.093,.173),Vector3((i-1)*.063,.080,.322),.034,"bronze")
		_pillow((i-1)*.063,.083,.32,.052,.025,.074,"gold")
	# The open score is held by a hinged, raked music desk and its brass rail.
	e.box(0,1.023,.170,1.28,.34,.075,"oak",false,Vector3(-.14,0,0))
	e.box(0,.873,.226,1.29,.032,.13,"walnut")
	for page:int in 2:
		var x:= (page-.5)*.245
		e.box(x,1.024,.233,.247,.293,.014,"paper",false,Vector3(-.14,(page-.5)*.15,0))
		_p("dom_plane",x,1.024,.244,.24,.286,1,"score_paper",Vector3(-.14,(page-.5)*.15,0))
	_turn("baluster",.49,1.422,-.112,.105,.17,"bronze")
	e.rod(Vector3(.49,1.555,-.112),Vector3(.34,1.616,.023),.022,"gold")
	e.rod(Vector3(.17,1.61,.023),Vector3(.51,1.61,.023),.074,"gold")
	e.box(.34,1.584,.024,.30,.015,.044,"light")
	# Individual brass seat screws and four splayed legs beneath the duet bench.
	for side:int in [-1,1]:
		for z:float in [.85,1.12]:
			e.rod(Vector3(side*.43,.023,z),Vector3(side*.38,.41,lerpf(z,.98,.15)),.048,"walnut")
		_p("cyl",side*.453,.385,.981,.065,.029,.065,"gold",Vector3(0,0,PI/2))
	e.box(0,.407,.987,.87,.09,.38,"oak",true)
	_pillow(0,.489,.987,.91,.106,.423,"hide")
	for x:float in [-.27,0,.27]:
		for z:float in [.92,1.05]:
			_p("cyl",x,.545,z,.018,.006,.018,"walnut")
	# Shelf for duet folios and framed concert programme on the otherwise tall back wall.
	_print(.04,2.52,-.411,.84,"sleeve_b")
	_book(-.52,1.428,-.059,.44,.28,"marine",-.08)
	_book(-.51,1.485,-.046,.39,.27,"wine",.08)
	_frame(0,0)

func _valet() -> void:
	_frame(-27.66,-17.84,PI/2)
	# Freestanding open clothes valet parked against the wall of the bath's approach.
	for side:int in [-1,1]:
		var x := side*.66
		e.box(x,.065,0,.13,.095,.64,"walnut",true)
		_turn("baluster",x,.095,0,.094,.28,"walnut")
		e.rod(Vector3(x,.34,0),Vector3(x,1.79,0),.046,"bronze")
	e.rod(Vector3(-.67,1.79,0),Vector3(.67,1.79,0),.048,"gold")
	e.box(0,.286,0,1.37,.065,.44,"oak")
	for j in 2:
		var x := -.34+j*.65
		var cloth := "peacock_velvet" if j==0 else "dove_linen"
		var height := .82+j*.20
		e.rod(Vector3(x,1.79,0),Vector3(x,1.665,.02),.017,"gold")
		e.rod(Vector3(x,1.665,.02),Vector3(x-.19,1.55,.032),.029,"oak")
		e.rod(Vector3(x,1.665,.02),Vector3(x+.19,1.55,.032),.029,"oak")
		_p("hung_coat",x,1.65-height,.043,.423,height,.107,cloth)
		for side:int in [-1,1]:
			var shoulder := Vector3(x+side*.171,1.55,.047)
			var elbow := Vector3(x+side*.242,1.32,.081)
			var cuff := Vector3(x+side*(.225 if j==0 else .19),1.01-j*.075,.127)
			_sleeve(shoulder,elbow,.127,.10,cloth)
			_sleeve(elbow,cuff,.112,.088,cloth)
			_sleeve(cuff,cuff+Vector3(side*.003,-.051,.004),.099,.080,cloth)
			e.rod(Vector3(x+side*.074,1.62,.092),Vector3(x-side*.025,1.34,.110),.039,cloth if j==0 else "saffron")
		if j==0:
			for k in 3:
				_p("cyl",x+.025,1.32-k*.106,.115,.016,.005,.016,"walnut",Vector3(PI/2,0,0))
			e.rod(Vector3(x-.15,1.14,.095),Vector3(x-.057,1.16,.114),.011,"walnut")
		else:
			_pillow(x,1.16,.104,.342,.050,.036,"saffron")
			_sleeve(Vector3(x-.031,1.18,.12),Vector3(x+.042,.925,.143),.037,.018,"saffron")
	# Rust silk scarf is looped over the end rather than hung on a third coat hanger.
	_p("curtain",.572,1.08,-.013,.115,.69,.34,"rust_linen")
	for j in 3:
		_pillow(.29,.375+j*.080,.01,.46,.085,.29,"dove_linen" if j!=1 else "saffron")
	_pillow(-.32,.455,.015,.44,.29,.28,"hide")
	e.rod(Vector3(-.45,.568,.015),Vector3(-.385,.708,.015),.020,"walnut")
	e.rod(Vector3(-.385,.708,.015),Vector3(-.28,.708,.015),.020,"walnut")
	e.rod(Vector3(-.28,.708,.015),Vector3(-.209,.562,.015),.020,"walnut")
	_frame(0,0)

func _sleeve(a:Vector3,b:Vector3,w:float,d:float,cloth:String) -> void:
	var p := (a+b)*.5
	var axis := Quaternion(Vector3.UP,(a-b).normalized()).get_euler()
	_p("feather_pillow",p.x,p.y,p.z,w,a.distance_to(b)*1.13,d,cloth,axis)

func _coat_mesh() -> ArrayMesh:
	# Open hem, pinched waist, sloped shoulder seam and neck opening of an empty garment.
	var sections := [Vector2(0,1.04),Vector2(.065,1.0),Vector2(.28,.92),Vector2(.54,.77),Vector2(.73,.88),Vector2(.87,1),Vector2(.93,.73),Vector2(1,.27)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sec:Vector2 in sections:
		for i in 33:
			var a := i*TAU/32
			var hem_folds := (1.0-sec.x)*.075*sin(a*12+sec.x*2)
			st.set_uv(Vector2(i/32.0,1.0-sec.x))
			st.add_vertex(Vector3(cos(a)*.5*sec.y,sec.x+.009*cos(a*7)*(1-sec.x),sin(a)*(.42+.15*sec.y+hem_folds)))
	for row in sections.size()-1:
		for i in 32:
			var n:=row*33+i
			for k:int in [n,n+1,n+34,n,n+34,n+33]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()
