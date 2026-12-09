extends RefCounted

const Geometry := preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")
const Mirror := preload("res://locations/casa_de_la_garza/scripts/vanity_mirror.gd")
const TUB := Vector3(-35.15,0,-21.95)
const TAP := Vector3(-34.50,0,-22.05)
const NORTH := -25.86
const WEST := -37.02
const EAST := -28.42
const SOUTH := -17.04
var e: Geometry


static func build(estate: Geometry, joinery) -> void:
	var suite := new()
	suite.e = estate
	suite._ceramics()
	suite._enclosure(joinery)
	suite._bath()
	suite._washstand()
	suite._linen_alcove()
	suite._shower()
	suite._water_closet()


func _profile(name: String, outline: Array, segments := 64) -> void:
	# Each point is radius, elevation. The inward return produces a hollow vessel
	# whose porcelain lip and sloping inner surface can be inspected from above.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for ring in outline.size():
		var before: Vector2 = outline[maxi(0,ring-1)]
		var after: Vector2 = outline[mini(outline.size()-1,ring+1)]
		var tangent := (after-before).normalized()
		var point: Vector2 = outline[ring]
		for step in range(segments+1):
			var a := TAU*step/segments
			vertices.append(Vector3(point.x*cos(a),point.y,point.x*sin(a)))
			normals.append(Vector3(tangent.y*cos(a),-tangent.x,tangent.y*sin(a)))
			uv.append(Vector2(float(step)/segments,float(ring)/(outline.size()-1)))
			if ring<outline.size()-1 and step<segments:
				var k := ring*(segments+1)+step
				indices.append_array(PackedInt32Array([k,k+1,k+segments+2,k,k+segments+2,k+segments+1]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	e.meshes[name] = mesh


func _ceramics() -> void:
	_profile("bath_body",[Vector2(.025,.05),Vector2(.53,.05),Vector2(.68,.11),
		Vector2(.81,.25),Vector2(.91,.42),Vector2(.97,.56),Vector2(.99,.597)])
	_profile("bath_enamel",[Vector2(.964,.55),Vector2(.995,.565),Vector2(1.025,.588),
		Vector2(1.026,.615),Vector2(1.004,.635),Vector2(.977,.64),Vector2(.950,.621),
		Vector2(.928,.59),Vector2(.876,.46),Vector2(.806,.31),Vector2(.70,.205),
		Vector2(.52,.151),Vector2(.31,.14),Vector2(.004,.14)])
	_profile("vanity_bowl",[Vector2(.006,0),Vector2(.38,0),Vector2(.53,.035),
		Vector2(.79,.089),Vector2(.97,.159),Vector2(1,.17),Vector2(.990,.184),Vector2(.958,.178),
		Vector2(.87,.133),Vector2(.68,.087),Vector2(.38,.048),Vector2(.005,.041)])
	_profile("fluted_flask",[Vector2(.32,0),Vector2(.48,.025),Vector2(.49,.12),Vector2(.49,.57),
		Vector2(.46,.69),Vector2(.19,.81),Vector2(.16,.88),Vector2(.20,.91),Vector2(.20,1)],32)
	_profile("brass_foot",[Vector2(.38,0),Vector2(.49,.10),Vector2(.46,.17),Vector2(.32,.23),
		Vector2(.20,.43),Vector2(.33,.56),Vector2(.36,.63),Vector2(.23,.72),Vector2(.31,1)],24)
	_profile("fringed_shade",[Vector2(.30,0),Vector2(.49,0.03),Vector2(.51,.08),
		Vector2(.35,.76),Vector2(.27,.97),Vector2(.25,1),Vector2(.24,.95)],48)
	_profile("closet_bowl",[Vector2(.01,.0),Vector2(.48,.0),Vector2(.54,.04),Vector2(.49,.14),
		Vector2(.68,.27),Vector2(.93,.36),Vector2(1,.373),Vector2(1.02,.405),Vector2(.99,.429),
		Vector2(.82,.428),Vector2(.77,.402),Vector2(.66,.32),Vector2(.43,.218),Vector2(.018,.19)],48)
	var textile := StandardMaterial3D.new()
	textile.albedo_color = Color("#d0bfa6")
	textile.albedo_texture = preload("res://locations/casa_de_la_garza/art/domestic/flax.jpg")
	textile.uv1_scale = Vector3(3,3,1)
	textile.cull_mode = BaseMaterial3D.CULL_DISABLED
	textile.roughness = 0.97
	e.materials["huck_towel"] = textile
	_towel_mesh()


func _towel_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# One continuous fall of woven fabric wrapped over a rail, with a shorter back flap.
	for j in 17:
		for i in 18:
			for corner:Vector2 in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]:
				var u := (i+corner.x)/18.0
				var v := (j+corner.y)/17.0
				var roll := clampf((v-0.50)/0.16,0,1)*PI
				var fall := 0.0
				if v<0.5:
					fall = (v-0.5)*1.20
				elif v>0.66:
					fall = -(v-0.66)*1.13
				var fullness := (0.25+absf(fall)*1.08)
				var warp := sin(u*TAU*3.1+v*1.1)*0.043*fullness+cos(u*TAU*5.2)*0.013
				st.set_uv(Vector2(u,v))
				st.add_vertex(Vector3((u-0.5)*0.65,0.045*sin(roll)+fall+0.019*sin(u*6.9),0.052*cos(roll)+warp))
	st.generate_normals()
	e.meshes["draped_towel"] = st.commit()


func _enclosure(joinery) -> void:
	var cx := (EAST+WEST)/2
	var cz := (NORTH+SOUTH)/2
	joinery.wall(Vector3(WEST,0,cz),-PI/2,SOUTH-NORTH,[[-0.22,3.8,"sash",1.17,3.40]])
	joinery.wall(Vector3(cx,0,NORTH),0,EAST-WEST,[])
	joinery.wall(Vector3(cx,0,SOUTH),0,EAST-WEST,[[-1.88,1.76,"sash",1.85,3.35]])
	e._roof(cx,cz,EAST-WEST+1.10,SOUTH-NORTH+1.14,4.27)
	e.box(cx,4.19,cz,EAST-WEST,0.13,SOUTH-NORTH,"bath_lime")
	for x:float in [-35.74,-32.79,-29.89]:
		e.box(x,4.07,cz,0.16,0.19,SOUTH-NORTH-0.22,"oak")
	e.box(cx,0.012,cz,EAST-WEST-0.32,0.023,SOUTH-NORTH-0.31,"marble")
	# Saltillo perimeter and inset field of hand-painted glazed tile.
	e.box(-34.71,0.028,-22.22,3.69,0.012,4.61,"flor_azul")
	for s:int in [-1,1]:
		e.box(-34.71+s*1.88,0.035,-22.22,0.083,0.016,4.75,"blue_glaze")
		e.box(-34.71,0.035,-22.22+s*2.35,3.82,0.016,0.085,"blue_glaze")
	# Wainscot ends precisely at the bedroom opening.
	for edge: Array in [[Vector3(cx,0,NORTH+0.245),0,EAST-WEST-.39],
			[Vector3(WEST+0.247,0,cz),-PI/2,SOUTH-NORTH-.40],
			[Vector3(cx,0,SOUTH-.25),PI,EAST-WEST-.39],
			[Vector3(EAST-.252,0,-23.32),PI/2,4.64],
			[Vector3(EAST-.252,0,-17.87),PI/2,1.30]]:
		e.furniture_frame = Transform3D(Basis(Vector3.UP,edge[1]),edge[0])
		var w: float = edge[2]
		e.box(0,0.46,0,w,.88,.032,"flor_azul")
		e.box(0,0.93,0,w,.067,.067,"blue_glaze")
		e.box(0,0.979,0,w,.041,.087,"ivory_glaze")
		e.box(0,0.079,0,w,.145,.062,"blue_glaze")
	e.furniture_frame = Transform3D.IDENTITY


func _bath() -> void:
	e.furniture_frame = Transform3D(Basis.IDENTITY,TUB)
	var footprint := Vector3(.545,1,1.14)
	e.piece("bath_body",Vector3(0,.15,0),footprint,"patina")
	e.piece("bath_enamel",Vector3(0,.15,0),footprint,"ivory_glaze")
	e.shape_on(e.masonry,Vector3(1.02,0.72,1.89),Vector3(0,0.40,0))
	for side:int in [-1,1]:
		for end:int in [-1,1]:
			e.piece("brass_foot",Vector3(side*.31,.029,end*.70),Vector3(.188,.26,.23),"bronze",Vector3(0,side*.24,-side*.14))
			e.piece("sphere",Vector3(side*.33,.068,end*.71),Vector3(.17,.074,.15),"bronze")
	e.piece("cyl",Vector3(0,.30,-.46),Vector3(.087,.009,.087),"bronze")
	e.furniture_frame = Transform3D(Basis.IDENTITY,TAP)
	for z:float in [-.15,.15]:
		e.piece("cyl",Vector3(0,.057,z),Vector3(.147,.063,.147),"bronze")
		e.rod(Vector3(0,.078,z),Vector3(0,.94,z),.046,"bronze")
		e.piece("cyl",Vector3(0,.79,z),Vector3(.071,.032,.071),"bronze")
		e.piece("sphere",Vector3(0,.94,z),Vector3.ONE*.083,"bronze")
		_cross_handle(Vector3(.073,.960,z),.091)
	e.rod(Vector3(0,.935,-.17),Vector3(0,.935,.17),.064,"bronze")
	var curve := [Vector3(0,.94,0),Vector3(-.018,1.11,0),Vector3(-.065,1.189,0),
		Vector3(-.143,1.228,0),Vector3(-.220,1.213,0),Vector3(-.274,1.153,0),Vector3(-.278,1.094,0)]
	_tube(curve,0.044,"bronze")
	e.rod(Vector3(.012,.975,.22),Vector3(-.17,1.135,.35),.052,"bronze")
	e.piece("sphere",Vector3(-.18,1.148,.35),Vector3(.14,.053,.12),"ivory_glaze",Vector3(.08,.2,.26))
	var hose: Array = []
	for i in 19:
		var t:=i/18.0
		hose.append(Vector3(.016+.087*sin(t*PI),.9-.53*sin(t*PI),-.04+.26*t))
	_tube(hose,0.020,"bronze")
	e.furniture_frame = Transform3D.IDENTITY
	# Low oak bath bench carries a folded newspaper, soap dish and two rolled towels.
	e.box(-34.92,.48,-20.28,1.29,.13,.50,"oak",true)
	for dx:float in [-.50,.50]:
		for dz:float in [-.15,.15]:
			e.piece("brass_foot",Vector3(-34.92+dx,.042,-20.28+dz),Vector3(.103,.40,.10),"walnut")
	for i in 2:
		e.piece("cyl",Vector3(-35.22+i*.262,.65,-20.29),Vector3(.205,.42,.205),"huck_towel",Vector3(PI/2,0,0))
	e.piece("vanity_bowl",Vector3(-34.55,.55,-20.27),Vector3(.136,.17,.10),"blue_glaze")
	e.piece("sphere",Vector3(-34.56,.60,-20.27),Vector3(.13,.06,.085),"ivory_glaze")


func _tube(points: Array, diameter: float, surface: String) -> void:
	for i in range(1,points.size()):
		e.rod(points[i-1],points[i],diameter,surface)
		e.piece("sphere",points[i],Vector3.ONE*diameter,surface)


func _cross_handle(p: Vector3, radius: float) -> void:
	e.piece("sphere",p,Vector3.ONE*.055,"ivory_glaze")
	for k in 4:
		var a := k*PI/2+.24
		var tip := p+Vector3(0,cos(a),sin(a))*radius
		e.rod(p,tip,.025,"bronze")
		e.piece("sphere",tip,Vector3.ONE*.038,"ivory_glaze")


func _washstand() -> void:
	e.furniture_frame = Transform3D(Basis.IDENTITY, Vector3(-32.68,0,NORTH+0.87))
	e.box(0,.78,0,3.58,.15,.86,"marble",true)
	e.box(0,.42,0,3.41,.63,.74,"walnut",true)
	for j in 4:
		var x := (j-1.5)*.81
		e.box(x,.43,.383,.76,.53,.056,"oak")
		e.box(x,.43,.422,.62,.40,.05,"walnut")
		e.box(x,.43,.454,.54,.32,.022,"oak")
		e.piece("sphere",Vector3(x+.22,.59,.489),Vector3(.055,.055,.05),"bronze")
	for x:float in [-1.6,1.6]:
		for z:float in [-.28,.28]:
			e.piece("brass_foot",Vector3(x,.028,z),Vector3(.14,.17,.14),"walnut")
	for x:float in [-.88,.88]:
		e.piece("vanity_bowl",Vector3(x,.855,.015),Vector3(.32,1,.25),"ivory_glaze")
		e.piece("cyl",Vector3(x,.898,.015),Vector3(.055,.008,.055),"bronze")
		_tube([Vector3(x,.855,-.245),Vector3(x,1.09,-.245),Vector3(x,1.15,-.219),
				Vector3(x,1.162,-.157),Vector3(x,1.124,-.112)],.032,"bronze")
		for d:float in [-.114,.114]:
			e.piece("brass_foot",Vector3(x+d,.855,-.246),Vector3(.074,.10,.074),"bronze")
			e.rod(Vector3(x+d-.042,.957,-.246),Vector3(x+d+.042,.957,-.246),.022,"ivory_glaze")
	e.piece("vanity_bowl",Vector3(-.02,.86,.06),Vector3(.21,.36,.119),"blue_glaze")
	for n in 3:
		var x := -.17+n*.146
		e.piece("fluted_flask",Vector3(x,.908,.05),Vector3(.085,.15+n*.034,.085),"patina" if n%2==0 else "ivory_glaze")
		e.piece("cyl",Vector3(x,1.067+n*.034,.05),Vector3(.031,.041,.031),"bronze")
	e.furniture_frame = Transform3D.IDENTITY
	var silver_at := Vector3(-32.67,1.85,NORTH+0.331)
	e.box(silver_at.x,silver_at.y,silver_at.z,1.97,1.24,.105,"walnut")
	e.box(silver_at.x,silver_at.y,silver_at.z+.065,1.9,1.167,.04,"bronze")
	var mirror := Mirror.new()
	mirror.position = silver_at+Vector3(0,0,.098)
	mirror.name = "EspejoDelTocador"
	e.add_child(mirror)
	for side:int in [-1,1]:
		var at := silver_at+Vector3(side*1.26,.11,.015)
		e.piece("cyl",at,Vector3(.19,.042,.19),"bronze",Vector3(PI/2,0,0))
		e.rod(at,at+Vector3(0,-.045,.24),.036,"bronze")
		e.piece("fringed_shade",at+Vector3(0,.01,.24),Vector3(.285,.31,.285),"ivory_glaze")
		e.lamp(at+Vector3(0,.14,.31),3.2,0.54,Color("#ffddae"))


func _linen_alcove() -> void:
	# The open linen press is legible from the bath and leaves an aisle to the bedroom.
	var back := SOUTH-.54
	var x := -30.09
	e.box(x,1.29,back,2.38,2.51,.19,"oak")
	for side:int in [-1,1]:
		e.box(x+side*1.12,1.25,back-.28,.13,2.45,.68,"walnut",true)
	for k in 4:
		var y := .13+k*.66
		e.box(x,y,back-.30,2.27,.086,.66,"oak",true)
		for j in 3:
			if (k+j)%4==0:
				continue
			var xx := x-.68+j*.66
			for layer in 2+(k+j)%2:
				e.box(xx+sin(layer+j)*.021,y+.084+layer*.071,back-.29,.54,.074,.43,
					"huck_towel" if (k+j)%3 else "blue_glaze",false,Vector3(0,.013*(j-layer),0))
	e.box(x,2.65,back-.29,2.51,.11,.75,"walnut")
	var rail := Vector3(-36.68,1.36,-18.95)
	e.furniture_frame = Transform3D(Basis(Vector3.UP,PI/2),rail)
	for dx:float in [-.59,.59]:
		e.rod(Vector3(dx,0,0),Vector3(dx,0,.14),.054,"bronze")
	e.rod(Vector3(-.62,0,.14),Vector3(.62,0,.14),.039,"bronze")
	e.piece("draped_towel",Vector3(-.12,0,.14),Vector3.ONE,"huck_towel")
	e.furniture_frame = Transform3D.IDENTITY
	e.lamp(Vector3(-34.9,3.50,-21.86),7.3,1.34,Color("#ffe6c9"))


func _shower() -> void:
	e.furniture_frame = Transform3D(Basis.IDENTITY, Vector3(-34.72,0,SOUTH-1.11))
	e.box(0,.068,0,2.1,.105,1.62,"marble",true)
	e.box(0,.125,0,1.97,.016,1.49,"flor_azul")
	e.box(0,.15,-.76,2.08,.066,.094,"ivory_glaze")
	e.box(.84,.141,.49,.15,.016,.15,"bronze")
	for i in 5:
		e.box(.79+i*.025,.151,.49,.012,.008,.115,"iron")
	var glass := StandardMaterial3D.new()
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.48,.67,.64,.20)
	glass.roughness = .095
	e.materials["shower_glass"] = glass
	# Front screen finishes partway across the tray to leave a 90 cm entrance.
	e.box(-.425,1.17,-.76,1.12,2.02,.018,"shower_glass",true)
	e.box(-1.0,1.17,-.02,.016,2.02,1.52,"shower_glass",true)
	for x:float in [-1.0,.13]:
		e.box(x,1.17,-.762,.030,2.065,.038,"bronze")
	e.box(-.431,2.19,-.76,1.17,.029,.039,"bronze")
	e.box(-1,2.19,0,.033,.031,1.53,"bronze")
	e.rod(Vector3(-.44,1.0,-.806),Vector3(-.04,1.0,-.806),.023,"bronze")
	e.rod(Vector3(.15,.80,.825),Vector3(.15,2.32,.825),.032,"bronze")
	_tube([Vector3(.15,2.30,.825),Vector3(.15,2.39,.75),Vector3(.15,2.39,.52),
		Vector3(.15,2.33,.44)],.036,"bronze")
	e.piece("cyl",Vector3(.15,2.307,.44),Vector3(.30,.037,.30),"bronze")
	e.piece("cyl",Vector3(.15,2.284,.44),Vector3(.277,.012,.277),"walnut")
	for rad:float in [.065,.106]:
		for i in 14:
			var a := i*TAU/14
			e.piece("sphere",Vector3(.15+cos(a)*rad,2.279,.44+sin(a)*rad),Vector3(.012,.009,.012),"ivory_glaze")
	for x:float in [-.04,.34]:
		e.piece("cyl",Vector3(x,1.10,.81),Vector3(.11,.06,.11),"bronze",Vector3(PI/2,0,0))
		e.rod(Vector3(x,1.1,.77),Vector3(x+.08,1.126,.70),.022,"ivory_glaze")
	e.box(.70,1.22,.74,.46,.046,.16,"marble")
	for i in 2:
		e.piece("fluted_flask",Vector3(.61+i*.17,1.245,.72),Vector3(.082,.18+i*.06,.082),"patina" if i else "blue_glaze")
	e.furniture_frame = Transform3D.IDENTITY


func _water_closet() -> void:
	# The low privacy wall hides the cistern from the bedroom but admits daylight.
	e.box(-29.62,.76,-21.19,2.0,1.50,.17,"bath_lime",true)
	e.box(-29.62,1.53,-21.19,2.09,.075,.22,"marble")
	e.box(-29.62,.52,-21.092,1.89,.81,.025,"flor_azul")
	e.furniture_frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-29.10,0,-22.59))
	e.piece("closet_bowl",Vector3(0,.028,0),Vector3(.217,1,.34),"ivory_glaze")
	e.shape_on(e.masonry,Vector3(.42,.43,.65),Vector3(0,.24,.0))
	e.box(0,.685,-.31,.445,.40,.19,"ivory_glaze")
	e.box(0,.900,-.31,.474,.046,.215,"marble")
	e.rod(Vector3(.11,.80,-.20),Vector3(.18,.79,-.193),.026,"bronze")
	e.piece("cyl",Vector3(.26,.86,-.25),Vector3(.032,.118,.032),"bronze")
	e.piece("cyl",Vector3(-.48,.61,-.32),Vector3(.14,.125,.14),"huck_towel",Vector3(0,0,PI/2))
	e.furniture_frame = Transform3D.IDENTITY
