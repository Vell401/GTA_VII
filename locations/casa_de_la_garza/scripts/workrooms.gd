extends RefCounted

const Geometry := preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")
const PRINT_DIR := "res://locations/casa_de_la_garza/art/workrooms/"
var g: Geometry
var paint: Dictionary = {}

static func build_launch(estate: Geometry) -> void:
	preload("res://locations/casa_de_la_garza/scripts/workrooms_launch.gd").build(estate)

static func build(estate: Geometry) -> void:
	var artist := new()
	artist.g = estate
	artist._meshes()
	artist._library()
	artist._archive()
	artist._boatyard()
	artist._cutting_room()
	artist._reading_corner()
	artist._shop_storage()
	artist._projection()
	artist._survey_storage()
	artist._marine_stores()
	artist._conservation_wall()
	artist._darkroom()
	artist._winding_bench()
	artist._boatyard_stock()
	artist._bindings_and_files()
	estate.furniture_frame = Transform3D.IDENTITY

func _at(origin: Vector3, yaw := 0.0) -> void:
	g.furniture_frame = Transform3D(Basis(Vector3.UP,yaw), origin)

func _piece(kind: String, p: Vector3, size: Vector3, material: String, rot := Vector3.ZERO) -> void:
	g.piece(kind,p,size,paint.get(material,material),rot)

func _box(p: Vector3, size: Vector3, material: String, solid := false, rot := Vector3.ZERO) -> void:
	g.box(p.x,p.y,p.z,size.x,size.y,size.z,paint.get(material,material),solid,rot)

func _print(plate: String, p: Vector3, w: float, h: float, rot := Vector3.ZERO) -> void:
	_piece("folio",p,Vector3(w,h,1),plate,rot)

func _meshes() -> void:
	_shop_finishes()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	g.meshes["folio"] = quad
	_soft_forms()
	var globe := SphereMesh.new()
	globe.radial_segments = 48
	globe.rings = 24
	g.meshes["atlas_globe"] = globe
	for id in ["soundings","lines_plan","shell_plate","contacts","bay_still","globe","perforated_board","lantern_slide","study_rug","boat_supplies","bound_spines"]:
		var ink := StandardMaterial3D.new()
		ink.albedo_texture = load(PRINT_DIR + id + ".jpg")
		ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		ink.roughness = 0.81
		g.materials[id] = ink
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.465
	hoop.outer_radius = 0.50
	hoop.rings = 48
	hoop.ring_segments = 8
	g.meshes["fine_hoop"] = hoop
	var lathe := SurfaceTool.new()
	lathe.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := PackedVector2Array([Vector2(.44,0),Vector2(.50,.06),Vector2(.50,.12),Vector2(.34,.17),Vector2(.24,.23),Vector2(.21,.32),Vector2(.30,.39),Vector2(.33,.46),Vector2(.26,.55),Vector2(.16,.64),Vector2(.15,.80),Vector2(.28,.90),Vector2(.31,.96),Vector2(.30,1)])
	for k in range(profile.size()-1):
		for j in 28:
			var points := PackedVector3Array()
			for i in [0,1,2,3]:
				var ring := profile[k + (1 if i>=2 else 0)]
				var a := TAU*(j + (1 if i in [1,2] else 0))/28.0
				points.append(Vector3(ring.x*cos(a),ring.y,ring.x*sin(a)))
			_quad(lathe,points)
	lathe.generate_normals()
	g.meshes["turned"] = lathe.commit()
	# Cambered bronze blade with a swept tip and a diminishing chord.
	var foil := SurfaceTool.new()
	foil.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		for j in 6:
			var p := PackedVector3Array()
			for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var t := (i+corner.x)/12.0
				var u := (j+corner.y)/6.0
				var chord := .04+.32*pow(sin(PI*t),.75)
				p.append(Vector3(.24*t*t+chord*(u-.5),.09+.49*t,.14*u-.12*t+.035*sin(PI*u)))
			_quad(foil,p)
			p.reverse()
			_quad(foil,p)
	foil.generate_normals()
	g.meshes["cast_blade"] = foil.commit()

func _quad(st: SurfaceTool, p: PackedVector3Array) -> void:
	for i in [0,1,2,0,2,3]:
		st.add_vertex(p[i])

func _picture(plate: String, p: Vector3, w: float, h: float) -> void:
	_box(p,Vector3(w+.14,h+.14,.12),"walnut")
	_box(p+Vector3.BACK*.071,Vector3(w+.054,h+.054,.036),"gold")
	_print(plate,p+Vector3.BACK*.095,w,h)

func _desk_lamp(x: float, y: float, z: float) -> void:
	var p := Vector3(x,y,z)
	_piece("turned",p,Vector3(.32,.23,.32),"gold")
	for side: int in [-1,1]:
		var a := p+Vector3(side*.03,.19,0)
		var b := p+Vector3(side*.24,.44,-.04)
		g.rod(a,b,.032,"gold")
		g.rod(b,p+Vector3(side*.24,.49,.09),.032,"gold")
	_piece("sphere",p+Vector3(0,.52,.09),Vector3(.63,.24,.31),"teal")
	_piece("sphere",p+Vector3(0,.477,.09),Vector3(.57,.132,.29),"light")
	g.rod(p+Vector3(.21,.48,.12),p+Vector3(.21,.30,.12),.009,"gold")

func _library() -> void:
	_at(Vector3(23,.925,-3.6))
	_box(Vector3.ZERO+Vector3.UP*.012,Vector3(1.7,.024,1.08),"marine")
	# The two leaves of the opened folio splay out from a raised spine.
	for side: int in [-1,1]:
		var rot := Vector3(-PI/2,0,-side*.08)
		_box(Vector3(side*.273,.047,.05),Vector3(.55,.058,.70),"paper",false,Vector3(0,0,-side*.08))
		_print("shell_plate" if side==1 else "soundings",Vector3(side*.273,.084,.05),.54,.69,rot)
	_desk_lamp(-1.36,0,-.27)
	for j in 3:
		_box(Vector3(1.42,.046+j*.085,.15),Vector3(.63,.076,.49),["wine","sage","walnut"][j],false,Vector3(0,.09*j,0))
	_piece("pot",Vector3(.95,.12,-.59),Vector3(.17,.24,.17),"cobalt")
	for j in 4:
		g.rod(Vector3(.95,.13,-.59),Vector3(.91+j*.031,.43+.03*sin(j),-.60+j*.014),.018,"wood")
	_at(Vector3(24.85,0,.42))
	_piece("turned",Vector3.ZERO,Vector3(.95,.86,.95),"walnut")
	g.shape_on(g.masonry,Vector3(.56,.94,.55),Vector3(0,.47,0))
	var c := Vector3(0,1.56,0)
	_piece("atlas_globe",c,Vector3.ONE*1.21,"globe",Vector3(.09,.9,-.31))
	_piece("fine_hoop",c,Vector3.ONE*1.34,"gold",Vector3(PI/2,0,-.31))
	_piece("fine_hoop",c,Vector3.ONE*1.43,"wood")
	_piece("fine_hoop",c+Vector3.DOWN*.039,Vector3.ONE*1.43,"gold")
	for j in 3:
		var a := j*TAU/3
		var r := Vector3(cos(a),0,sin(a))
		g.rod(r*.16+Vector3.UP*.63,r*.68+Vector3.UP*1.52,.066,"walnut")
		g.rod(r*.19+Vector3.UP*.31,r*.50+Vector3.UP*.085,.13,"wood")
		_piece("sphere",r*.50+Vector3.UP*.072,Vector3(.22,.14,.22),"walnut")
	_at(Vector3(27.99,0,.5),-PI/2)
	_picture("soundings",Vector3(0,2.32,0),4.45,2.55)
	for sx: float in [-1.6,1.6]:
		g.rod(Vector3(sx,3.72,.05),Vector3(sx,3.79,.39),.045,"gold")
		g.rod(Vector3(sx-.40,3.73,.40),Vector3(sx+.40,3.73,.40),.105,"gold")
	_at(Vector3(21.3,0,-8.93))
	for x:float in [-5.47,-2.74,0,2.74,5.47]:
		_box(Vector3(x,1.27,0),Vector3(.14,2.50,.65),"walnut")
		for y: float in [.19,2.29]:
			_box(Vector3(x,y,.03),Vector3(.20,.13,.71),"wood")
	_box(Vector3(0,2.52,0),Vector3(11.13,.16,.76),"wood")
	_box(Vector3(0,2.62,0),Vector3(11.25,.065,.82),"walnut")
	# Sliding oak library steps stand in front of one bay, sloped away from the shelves.
	for side: int in [-1,1]:
		g.rod(Vector3(-3.85+side*.30,.08,1.32),Vector3(-3.85+side*.30,2.72,.32),.077,"wood")
	for j in 7:
		var t := .09+j*.13
		_box(Vector3(-3.85,.08+t*2.64,1.32-t),Vector3(.64,.067,.145),"wood")
	g.rod(Vector3(-5.43,2.62,.35),Vector3(5.43,2.62,.35),.051,"gold")

func _archive() -> void:
	_at(Vector3(21.3,0,14.9),PI)
	for j in 3:
		_print(["contacts","shell_plate","soundings"][j],Vector3(-4.59+j*4.62,2.66,.018),2.95,1.30)
	_at(Vector3(17.2,0,11.4),PI)
	_print("soundings",Vector3(.02,1.046,0),1.80,.92,Vector3(-PI/2,0,0))
	# Plate camera: folding bed, geared standards and a pleated tapered leather bellows.
	_at(Vector3(15.68,0,12.79),1.05)
	for j in 3:
		var a := TAU*j/3
		var foot := Vector3(cos(a)*.59,.04,sin(a)*.59)
		var head := Vector3(cos(a)*.12,1.36,sin(a)*.12)
		for s:int in [-1,1]:
			var rail := Vector3(-sin(a),0,cos(a))*s*.045
			g.rod(foot.lerp(head,.27)+rail,head+rail,.054,"wood")
		g.rod(foot,foot.lerp(head,.56),.065,"walnut")
		_piece("sphere",foot,Vector3(.095,.08,.095),"iron")
	_piece("cyl",Vector3(0,1.39,0),Vector3(.29,.12,.29),"gold")
	_box(Vector3(0,1.51,.03),Vector3(.56,.09,.83),"walnut")
	for j in 13:
		var t := j/12.0
		var w := .52-.20*t+(.048 if j%2==0 else 0.0)
		_box(Vector3(0,1.79,-.23+.46*t),Vector3(w,w*.85,.044),"black" if j%2 else "slate")
	for j in 2:
		var w := .62-.22*j
		_box(Vector3(0,1.80,-.31+j*.62),Vector3(w,.55-.13*j,.075),"wood")
		for s:int in [-1,1]:
			g.rod(Vector3(s*(w/2+.014),1.52,-.30+j*.62),Vector3(s*(w/2+.014),1.99,-.30+j*.62),.031,"gold")
	g.rod(Vector3(0,1.8,.34),Vector3(0,1.8,.49),.24,"gold")
	g.rod(Vector3(0,1.8,.49),Vector3(0,1.8,.50),.18,"black")
	_box(Vector3(0,1.42,0),Vector3(.43,.5,.5),"wood",true)
	_at(Vector3(21.2,1.74,14.33),PI)
	for i in 2:
		_box(Vector3(-.57+i*.87,.25,.02),Vector3(.78,.48,.66),"walnut")
		for sx in [-.31,.31]:
			_box(Vector3(-.57+i*.87+sx,.25,.02),Vector3(.037,.493,.67),"gold")
		_print("contacts",Vector3(-.57+i*.87,.26,.358),.50,.28)

func _boatyard() -> void:
	_at(Vector3(-28.13,0,-8.97))
	_print("lines_plan",Vector3(0,2.52,0),4.21,1.85)
	# The patternmaker's lathe has cast pedestal feet, a bed with exposed ways,
	# a sliding tailstock, a wooden blank between centres and a cross-slide.
	_at(Vector3(-23.3,1.045,-8.40))
	for x:float in [-1.22,1.11]:
		_box(Vector3(x,.13,0),Vector3(.32,.23,.54),"teal")
		_box(Vector3(x,.04,0),Vector3(.47,.08,.68),"iron")
	for z:float in [-.16,.16]:
		_box(Vector3(0,.27,z),Vector3(2.87,.13,.12),"metal")
	_box(Vector3(-1.07,.55,0),Vector3(.58,.55,.49),"teal")
	_piece("sphere",Vector3(-1.10,.80,0),Vector3(.59,.26,.48),"teal")
	g.rod(Vector3(-.85,.68,0),Vector3(-.65,.68,0),.34,"iron")
	g.rod(Vector3(-.64,.68,0),Vector3(.81,.68,0),.17,"wood")
	for j in 3:
		g.rod(Vector3(-.43+j*.40,.68,0),Vector3(-.34+j*.40,.68,0),.22,"walnut")
	_box(Vector3(1.02,.52,0),Vector3(.40,.37,.38),"teal")
	g.rod(Vector3(.76,.68,0),Vector3(1.41,.68,0),.16,"metal")
	_piece("fine_hoop",Vector3(1.44,.68,0),Vector3.ONE*.35,"wine",Vector3(0,0,PI/2))
	for j in 3:
		var a:=j*TAU/3
		g.rod(Vector3(1.44,.68,0),Vector3(1.44,.68+.16*cos(a),.16*sin(a)),.028,"wine")
	_box(Vector3(.21,.41,.13),Vector3(.40,.14,.51),"iron")
	g.rod(Vector3(.21,.48,.18),Vector3(.21,.65,.1),.065,"metal")
	for j in 4:
		var x := 2.71+j*.27
		_piece("cyl",Vector3(x,.18,-.13),Vector3(.22,.33,.22),"tile" if j%2 else "sage")
		_piece("cyl",Vector3(x,.35,-.13),Vector3(.23,.026,.23),"metal")
	# Storage closes off the underside of the bench at each end.
	_at(Vector3(-23,0,-8.43))
	for x in [-4.6,-2.36,3.98]:
		_box(Vector3(x,.47,0),Vector3(1.86,.89,1.10),"marine",true)
		for j in 4:
			_box(Vector3(x,.19+j*.19,.573),Vector3(1.72,.163,.08),"sage")
			g.rod(Vector3(x-.22,.21+j*.19,.641),Vector3(x+.22,.21+j*.19,.641),.039,"iron")
	# West wall stores the launching oars and a polished spare three-blade propeller.
	_at(Vector3(-31.25,0,-.96),PI/2)
	for x:float in [-2.27,2.27]:
		_box(Vector3(x,1.94,.04),Vector3(.15,2.35,.15),"wood")
		for j in 3:
			g.rod(Vector3(x,1.3+.56*j,.09),Vector3(x,1.36+.56*j,.51),.064,"gold")
	for j in 3:
		var y := 1.41+.56*j
		g.rod(Vector3(-3.2,y,.29),Vector3(1.68,y,.29),.088,"wood")
		_piece("sphere",Vector3(2.14,y,.29),Vector3(1.37,.28,.085),"wood")
		_box(Vector3(2.51,y,.337),Vector3(.15,.193,.015),"marine")
	_at(Vector3(-18.12,1.045,-8.42))
	_piece("turned",Vector3.ZERO,Vector3(.63,.39,.61),"walnut")
	g.rod(Vector3(0,.31,0),Vector3(0,.77,0),.12,"iron")
	for j in 3:
		_piece("cast_blade",Vector3(0,.76,0),Vector3.ONE*1.30,"gold",Vector3(0,0,j*TAU/3))
	g.rod(Vector3(0,.76,-.07),Vector3(0,.76,.19),.20,"gold")
	# Cushioned red mechanic's stool under the front lip of the bench.
	_at(Vector3(-20.03,0,-6.85))
	_piece("cyl",Vector3(0,.70,0),Vector3(.61,.13,.61),"wine")
	_piece("fine_hoop",Vector3(0,.33,0),Vector3.ONE*.52,"metal")
	for j in 4:
		var a := j*PI/2+.63
		var foot := Vector3(cos(a)*.33,.04,sin(a)*.33)
		g.rod(foot,Vector3(foot.x*.62,.66,foot.z*.62),.041,"metal")
	_at(Vector3(-22,0,-8.49))
	for j in 2:
		var x:= -2.0+j*4.6
		g.rod(Vector3(x,3.98,-.3),Vector3(x,3.31,-.3),.028,"black")
		_piece("pot",Vector3(x,3.18,-.30),Vector3(.75,.27,.75),"teal",Vector3(PI,0,0))
		_piece("cyl",Vector3(x,3.044,-.30),Vector3(.57,.03,.57),"light")
	g.lamp(Vector3(-23.6,2.70,-7.75),5.9,.86,Color("#ffe6bb"))

func _cutting_room() -> void:
	_at(Vector3(-7.35,-1.69,-11.32))
	_print("contacts",Vector3.ZERO,3.65,1.55)
	_at(Vector3(-7.30,-3.595,5.60),-.11)
	_print("soundings",Vector3.ZERO,2.8,1.31,Vector3(-PI/2,0,0))
	# Full-height film storage on the south wall. Deep end panels, shadowed backs,
	# shelf-edge catalogue tabs and stacks of individually lipped octagonal cans.
	_at(Vector3(-6.40,-4.8,13.85),PI)
	for x in [-4.8,-1.60,1.6,4.8]:
		_box(Vector3(x,1.42,0),Vector3(.13,2.84,.93),"iron")
	for k in 4:
		var y:=.23+k*.72
		_box(Vector3(0,y,-.09),Vector3(9.73,.11,.80),"wood")
		for j in 8:
			var x:= -4.13+j*1.16
			if (j+k)%5==0:
				continue
			for i in 1+(j*3+k*2)%4:
				var p:= Vector3(x+.031*sin(j*2.7+i),y+.12+i*.135,-.025)
				_piece("cyl",p,Vector3(.64,.13,.64),"slate" if j%3 else "sage")
				_piece("cyl",p+Vector3.UP*.055,Vector3(.66,.039,.66),"metal")
				_box(p+Vector3(0,0,.313),Vector3(.27,.064,.012),"paper")
			_box(Vector3(x,y,.329),Vector3(.36,.075,.016),"paper")
	_box(Vector3(0,1.42,-.45),Vector3(9.75,2.84,.061),"black")
	g.shape_on(g.masonry,Vector3(9.62,2.77,.74),Vector3(0,1.39,0))
	_at(Vector3(7.7,-4.8,13.56),PI)
	_box(Vector3(0,.84,0),Vector3(5.36,.16,1.31),"wood",true)
	for sx in [-2.22,2.22]:
		_box(Vector3(sx,.40,0),Vector3(.61,.77,1.12),"marine",true)
	# The sloped viewing hood, film rollers and dual handwheels form a single flatbed editor.
	_box(Vector3(0,1.03,0),Vector3(3.12,.22,.93),"teal")
	for j in 2:
		var x := -1.02+j*2.02
		_piece("cyl",Vector3(x,1.17,.07),Vector3(.81,.055,.81),"metal")
		_piece("cyl",Vector3(x,1.22,.07),Vector3(.68,.065,.68),"black")
		_piece("cyl",Vector3(x,1.266,.07),Vector3(.81,.043,.81),"slate")
		for k in 6:
			var a := TAU*k/6
			_piece("cyl",Vector3(x+.246*cos(a),1.29,.07+.246*sin(a)),Vector3(.16,.014,.16),"black")
		_piece("cyl",Vector3(x,1.31,.07),Vector3(.125,.093,.125),"gold")
	_box(Vector3(0,1.55,-.22),Vector3(1.06,.77,.45),"iron",false,Vector3(-.10,0,0))
	_box(Vector3(0,1.57,.013),Vector3(.89,.59,.056),"walnut",false,Vector3(-.10,0,0))
	_print("bay_still",Vector3(0,1.57,.047),.80,.49,Vector3(-.10,0,0))
	for k in 3:
		_piece("cyl",Vector3(-.39+.34*k,1.19,.33),Vector3(.109,.13,.109),"gold")
		_box(Vector3(-.27+.32*k,1.15,.42),Vector3(.125,.04,.067),"wine" if k==1 else "linen")
	_picture("contacts",Vector3(0,2.74,-.82),2.52,1.55)
	_desk_lamp(2.10,.93,-.03)
	g.lamp(Vector3(7.71,-2.32,12.99),4.6,.69,Color("#f8ddba"))



# Profiled upholstery with a shallow crown, rounded vertical seams and cloth UVs.
func _soft_forms() -> void:
	var cushion := SurfaceTool.new()
	cushion.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 16:
		for col in 32:
			for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var u := (col+corner.x)/32
				var v := (row+corner.y)/16
				var a := u*TAU
				var b := clampf((v-.5)*PI,-1.569,1.569)
				var radial := pow(cos(b),.34)
				var pos := Vector3(radial*_pow_sign(cos(a),.34),_pow_sign(sin(b),.36),radial*_pow_sign(sin(a),.34))*.5
				cushion.set_uv(Vector2(u*2,1-v))
				cushion.set_normal(Vector3(_pow_sign(pos.x*2,4.7),_pow_sign(pos.y*2,4.5),_pow_sign(pos.z*2,4.7)).normalized())
				cushion.add_vertex(pos)
	g.meshes["cushion"] = cushion.commit()
	var tyre := TorusMesh.new()
	tyre.inner_radius = .245
	tyre.outer_radius = .50
	tyre.rings = 40
	tyre.ring_segments = 12
	g.meshes["road_tyre"] = tyre

func _pow_sign(x:float, power:float) -> float:
	return signf(x)*pow(absf(x),power)

func _club_chair(p: Vector3, yaw:float) -> void:
	_at(p,yaw)
	_box(Vector3(0,.24,.0),Vector3(.92,.24,.88),"walnut",true)
	_piece("cushion",Vector3(0,.45,.06),Vector3(.84,.24,.83),"hide")
	_piece("cushion",Vector3(0,.84,-.36),Vector3(.93,.91,.24),"hide",Vector3(-.14,0,0))
	for side:int in [-1,1]:
		_piece("cushion",Vector3(side*.47,.55,.03),Vector3(.23,.48,.96),"hide")
		_piece("cushion",Vector3(side*.47,.78,.02),Vector3(.27,.20,.99),"hide")
		for i in 8:
			_piece("sphere",Vector3(side*.475,.71-i*.047,.505),Vector3(.020,.020,.013),"gold")
		for z in [-.33,.36]:
			_piece("turned",Vector3(side*.37,0,z),Vector3(.15,.16,.15),"walnut")
	for row in 2:
		for j in 3:
			_piece("sphere",Vector3((j-1)*.25,.84+row*.18,-.22-row*.027),Vector3(.045,.044,.024),"walnut")

func _reading_corner() -> void:
	_at(Vector3(21,0,.2))
	_print("study_rug",Vector3(0,.112,0),7.99,6.99,Vector3(-PI/2,0,0))
	_club_chair(Vector3(16.33,0,1.94),.43)
	_club_chair(Vector3(17.02,0,4.75),-2.78)
	_at(Vector3(16.1,0,3.61))
	_piece("turned",Vector3.ZERO,Vector3(.66,.65,.66),"walnut")
	_piece("cyl",Vector3(0,.67,0),Vector3(.93,.09,.93),"oak")
	_piece("cyl",Vector3(-.21,.746,.09),Vector3(.24,.027,.24),"linen")
	_piece("pot",Vector3(-.21,.808,.09),Vector3(.156,.121,.156),"cobalt")
	_piece("fine_hoop",Vector3(-.117,.81,.09),Vector3.ONE*.083,"cobalt",Vector3(PI/2,0,0))
	_piece("cyl",Vector3(-.21,.865,.09),Vector3(.126,.012,.126),"earth")
	_box(Vector3(.10,.74,.02),Vector3(.32,.048,.42),"wine",false,Vector3(0,-.18,0))
	_at(Vector3(16.74,0,5.35))
	_piece("turned",Vector3.ZERO,Vector3(.44,.34,.44),"gold")
	g.rod(Vector3(0,.18,0),Vector3(0,1.54,0),.043,"gold")
	_piece("pot",Vector3(0,1.60,0),Vector3(.68,.40,.68),"paper",Vector3(PI,0,0))
	_piece("fine_hoop",Vector3(0,1.405,0),Vector3.ONE*.68,"gold")
	_piece("sphere",Vector3(0,1.424,0),Vector3(.18,.12,.18),"light")
	g.lamp(Vector3(16.75,1.34,5.34),3.7,.76,Color("#ffe6bd"))

func _shop_storage() -> void:
	_at(Vector3(-16.05,0,5.0),-PI/2)
	# Powder-coated cantilever rack holds road wheels upright along the side aisle.
	for x in [-1.60,1.60]:
		for z in [-.38,.38]:
			_box(Vector3(x,1.18,z),Vector3(.082,2.36,.082),"iron")
		_box(Vector3(x,.10,0),Vector3(.15,.10,1.02),"metal")
		g.rod(Vector3(x,.21,-.37),Vector3(x,2.25,.37),.055,"sage")
	for y in [.31,1.47]:
		for z in [-.31,.31]:
			_box(Vector3(0,y,z),Vector3(3.28,.105,.087),"tile")
		for j in 4:
			var p:= Vector3(-1.07+j*.53,y+.395,.016)
			_piece("road_tyre",p,Vector3(.93,1.14,.93),"wheel_rubber",Vector3(0,0,PI/2))
			_piece("cyl",p,Vector3(.47,.16,.47),"metal",Vector3(0,0,PI/2))
			_piece("cyl",p+Vector3.RIGHT*.099,Vector3(.24,.059,.24),"iron",Vector3(0,0,PI/2))
	g.shape_on(g.masonry,Vector3(3.27,2.04,.81),Vector3(0,1.04,0))
	_at(Vector3(-29.88,0,7.88),.12)
	for sx in [-.75,.75]:
		for sz in [-.29,.29]:
			_piece("cyl",Vector3(sx,.14,sz),Vector3(.24,.11,.24),"black",Vector3(PI/2,0,0))
	_box(Vector3(0,.75,0),Vector3(1.81,1.01,.75),"wine",true)
	for i in 5:
		var ext:=.22 if i==3 else .018
		_box(Vector3(0,.36+i*.185,.385+ext*.5),Vector3(1.69,.162,.09+ext),"tile")
		_box(Vector3(0,.419+i*.185,.434+ext),Vector3(1.60,.028,.038),"metal")
	_piece("cushion",Vector3(0,1.277,0),Vector3(1.87,.072,.77),"black")
	_box(Vector3(0,1.66,-.41),Vector3(1.84,.77,.07),"wine",false,Vector3(-.16,0,0))
	for j in 7:
		var x := -.65+j*.21
		g.rod(Vector3(x,1.34,-.03),Vector3(x,1.39,-.27),.060,"metal")
		_piece("cyl",Vector3(x,1.43,-.25),Vector3(.10,.10,.10),"metal")
	_at(Vector3(-23,2.0,-9.097))
	_print("perforated_board",Vector3.ZERO,8.48,1.52)
	for j in 5:
		var x := -3.73+j*.39
		var h := .33+j*.064
		var p := Vector3(x,.23,.087)
		g.rod(p+Vector3.DOWN*h,p,.045+j*.005,"metal")
		for s:int in [-1,1]:
			var mid:=p+Vector3(s*.078,.06,0)
			g.rod(p,mid,.056,"metal")
			g.rod(mid,mid+Vector3(s*.018,.082,0),.052,"metal")
		_piece("fine_hoop",p+Vector3.DOWN*h,Vector3.ONE*.10,"metal",Vector3(PI/2,0,0))
	for j in 2:
		var x := -.90+j*.60
		g.rod(Vector3(x-.17,-.27,.09),Vector3(x+.06,.19,.09),.043,"metal")
		g.rod(Vector3(x+.17,-.27,.09),Vector3(x-.06,.19,.09),.043,"metal")
		g.rod(Vector3(x-.17,-.27,.09),Vector3(x-.069,-.066,.09),.068,"tile")
		g.rod(Vector3(x+.17,-.27,.09),Vector3(x+.069,-.066,.09),.068,"tile")
	_box(Vector3(.66,-.03,.073),Vector3(.085,.65,.05),"metal")
	_box(Vector3(.96,-.31,.073),Vector3(.67,.084,.05),"metal")
	for j in 3:
		var x:= 1.88+j*.56
		g.rod(Vector3(x,-.33,.085),Vector3(x,.24,.085),.075,"wood")
		_piece("cushion",Vector3(x,.23,.09),Vector3(.31+j*.035,.12,.10),"iron")

func _projection() -> void:
	_at(Vector3(2.13,-4.8,14.33),PI)
	g.rod(Vector3(-2.39,3.29,0),Vector3(2.39,3.29,0),.16,"metal")
	_box(Vector3(0,2.03,0),Vector3(4.44,2.49,.045),"linen")
	_print("lantern_slide",Vector3(0,2.04,.031),4.12,2.15)
	g.rod(Vector3(-2.27,.78,0),Vector3(2.27,.78,0),.071,"iron")
	# Pull cord and weighted tab hang clear of the projected image.
	g.rod(Vector3(0,.77,0),Vector3(0,.57,.02),.013,"paper")
	_piece("fine_hoop",Vector3(0,.53,.019),Vector3.ONE*.091,"wood",Vector3(PI/2,0,0))

func _survey_storage() -> void:
	# Open-faced map cabinet on the shorter end wall with index slots and shaded cubbies.
	_at(Vector3(27.5,0,12.37),-PI/2)
	_box(Vector3(0,1.35,-.32),Vector3(3.43,2.7,.12),"walnut")
	for x in [-1.72,-.56,.56,1.72]:
		_box(Vector3(x,1.35,0),Vector3(.095,2.7,.79),"oak")
	for j in 4:
		var y := .15+j*.78
		_box(Vector3(0,y,0),Vector3(3.51,.10,.81),"oak")
		for bay in 3:
			var x := -1.14+bay*1.14
			if (j+bay)%2==0:
				for k in 4:
					var d:=.18+k*.015
					var p:= Vector3(x-.36+k*.23,y+.052+d*.5,.04+.038*sin(k*2))
					_piece("cyl",p,Vector3(d,.71,d),"paper",Vector3(PI/2,0,0))
					_piece("cyl",p+Vector3.BACK*.358,Vector3(d*.42,.015,d*.42),"earth",Vector3(PI/2,0,0))
					_piece("fine_hoop",p+Vector3.BACK*.361,Vector3.ONE*d*.83,"ochre",Vector3(PI/2,0,0))
			else:
				for k in 3:
					var h:= .44+.12*cos(j*2.7+k)
					var p:=Vector3(x-.30+k*.27,y+.055+h*.5,.015)
					_box(p,Vector3(.232,h,.67),"marine" if k==1 else "wine")
					_box(p+Vector3(0,0,.341),Vector3(.17,.14,.012),"paper")
					_box(p+Vector3(0,-.10,.341),Vector3(.063,.032,.018),"gold")
			_box(Vector3(x,y,.414),Vector3(.32,.058,.015),"gold")
	_box(Vector3(0,2.73,0),Vector3(3.59,.13,.90),"walnut")
	g.shape_on(g.masonry,Vector3(3.44,2.71,.79),Vector3(0,1.35,0))

func _marine_stores() -> void:
	_at(Vector3(-30.8,0,-1.0),PI/2)
	# Rib patterns and loose boards beneath the oar rack, fastened to steel cantilever brackets.
	for x in [-2.32,0,2.32]:
		_box(Vector3(x,.50,0),Vector3(.13,1.01,.13),"iron")
		for y in [.16,.64]:
			_box(Vector3(x,y,.23),Vector3(.12,.078,.75),"metal")
			g.rod(Vector3(x,y-.15,.02),Vector3(x,y,.45),.048,"iron")
	for j in 6:
		var y := .242+(j/3)*.48+(j%3)*.082
		_box(Vector3(.18*cos(j),y,.24),Vector3(5.62-j*.13,.066,.46),"oak",false,Vector3(0,.01*sin(j*2),0))
	_at(Vector3(-15.63,0,-1.37),-PI/2)
	for j in 3:
		var x := (j-1)*.86
		_box(Vector3(x,1.12,-.10),Vector3(.84,2.16,.60),"marine",true)
		_box(Vector3(x,1.12,.224),Vector3(.77,2.06,.062),"sage")
		for k in 5:
			_box(Vector3(x,1.99-k*.058,.267),Vector3(.48,.021,.029),"iron")
		_box(Vector3(x,1.60,.268),Vector3(.26,.12,.021),"metal")
		_box(Vector3(x,1.60,.28),Vector3(.19,.073,.009),"linen")
		g.rod(Vector3(x+.25,.98,.30),Vector3(x+.25,1.17,.30),.041,"gold")

func _conservation_wall() -> void:
	_at(Vector3(0,-4.8,-11.23))
	# High-level cabinetry frames three back-lit sample transparencies. Unlit recessed
	# dividers and front-to-back depth keep the cupboard readable from the ramp.
	for x in [-10.65,-4.35,4.35,10.65]:
		_box(Vector3(x,2.35,.025),Vector3(1.63,2.05,.10),"walnut")
		for sx in [-.81,.81]:
			_box(Vector3(x+sx,2.36,.21),Vector3(.09,2.08,.46),"oak")
		for j in 4:
			var y:=1.38+j*.65
			_box(Vector3(x,y,.19),Vector3(1.72,.079,.53),"oak")
			if j==3:
				continue
			for i in 4:
				var p:=Vector3(x-.56+i*.36,y+.044,.20)
				if (i+j)%3==0:
					_piece("cyl",p+Vector3.UP*.18,Vector3(.24,.36,.24),"tile" if j%2 else "cobalt")
					_piece("cyl",p+Vector3.UP*.38,Vector3(.26,.061,.26),"walnut")
					_box(p+Vector3(0,.17,.119),Vector3(.14,.11,.015),"paper")
				else:
					_box(p+Vector3.UP*.23,Vector3(.27,.46,.39),"sage" if i%2 else "wine")
					_box(p+Vector3(0,.29,.198),Vector3(.20,.109,.012),"paper")
	for j in 3:
		var x := -2.13+j*2.13
		_box(Vector3(x,2.63,.042),Vector3(1.89,1.70,.17),"iron")
		_box(Vector3(x,2.63,.14),Vector3(1.76,1.56,.04),"linen")
		_print(["contacts","lantern_slide","shell_plate"][j],Vector3(x,2.66,.168),1.59,1.17)
		_box(Vector3(x,1.88,.18),Vector3(1.67,.054,.21),"gold")
		_box(Vector3(x,3.49,.18),Vector3(1.98,.11,.44),"iron")
		_box(Vector3(x,3.422,.24),Vector3(1.76,.036,.22),"light")
	g.label_at("Taller de restauración",Vector3(0,-.88,-11.05),.27,"paper")
	# An enamelled darkroom cart with a shallow ribbed paper tray, thumbwheel and
	# drying line draws the edge of the worker aisle closer to the ramp landing.
	_at(Vector3(-5.71,-4.8,-6.78),.34)
	for x in [-.72,.72]:
		for z in [-.32,.32]:
			_piece("cyl",Vector3(x,.13,z),Vector3(.20,.085,.20),"black",Vector3(PI/2,0,0))
			g.rod(Vector3(x,.18,z),Vector3(x,1.16,z),.055,"metal")
	for y in [.28,.88]:
		_box(Vector3(0,y,0),Vector3(1.65,.083,.80),"teal",y==.88)
		for z in [-.38,.38]:
			_box(Vector3(0,y+.056,z),Vector3(1.64,.11,.034),"sage")
	_box(Vector3(-.12,.96,.03),Vector3(.92,.10,.54),"linen")
	_print("bay_still",Vector3(-.12,1.016,.03),.73,.40,Vector3(-PI/2,0,0))
	for x in [-.70,.70]:
		g.rod(Vector3(x,1.02,-.31),Vector3(x,1.78,-.31),.038,"metal")
	g.rod(Vector3(-.7,1.74,-.31),Vector3(.7,1.74,-.31),.016,"iron")
	for j in 3:
		var x := -.47+j*.45
		_box(Vector3(x,1.535,-.31),Vector3(.35,.34,.018),"linen",false,Vector3(0,0,.03*(j-1)))
		_print("lantern_slide",Vector3(x,1.53,-.297),.32,.27)
		_box(Vector3(x,1.73,-.30),Vector3(.033,.13,.04),"wood")


func _shop_finishes() -> void:
	var grain:Texture2D=load(PRINT_DIR+"work_enamel.jpg")
	for recipe: Array in [["teal","#486c60",.26,.41],["sage","#7c8e78",.17,.52],["marine","#394e54",.29,.43],["wine","#9f5041",.23,.42],["slate","#5a6666",.39,.41],["metal","#bbc0b7",.70,.34],["iron","#4f5651",.61,.48]]:
		var id: String = recipe[0]
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(recipe[1])
		mat.albedo_texture=grain
		mat.metallic=recipe[2]
		mat.roughness=recipe[3]
		paint[id]="tool_"+id
		g.materials[paint[id]]=mat
	var rubber:=StandardMaterial3D.new()
	rubber.albedo_color=Color("#545951")
	rubber.albedo_texture=load(PRINT_DIR+"tyre_tread.jpg")
	rubber.roughness=.88
	g.materials["wheel_rubber"]=rubber

func _darkroom() -> void:
	# Two low flat files carry an enlarger beneath the contact-print drying line.
	_at(Vector3(15.10,0,10.22),PI/2)
	for sx in [-.71,.71]:
		_box(Vector3(sx,.48,0),Vector3(1.34,.88,.79),"oak",true)
		for j in 4:
			_box(Vector3(sx,.18+j*.195,.411),Vector3(1.25,.17,.036),"walnut")
			_box(Vector3(sx,.21+j*.195,.442),Vector3(.31,.041,.046),"gold")
	_box(Vector3(0,.965,0),Vector3(2.94,.12,.97),"oak")
	_box(Vector3(-.72,1.07,0),Vector3(.92,.10,.75),"slate")
	_print("contacts",Vector3(-.72,1.127,.053),.56,.36,Vector3(-PI/2,0,0))
	g.rod(Vector3(-.72,1.09,-.30),Vector3(-.72,2.04,-.30),.075,"metal")
	g.rod(Vector3(-.72,1.95,-.30),Vector3(-.72,1.95,.05),.11,"teal")
	_piece("cushion",Vector3(-.72,1.94,.068),Vector3(.47,.37,.45),"teal")
	for j in 6:
		_box(Vector3(-.72,1.74-j*.024,.061),Vector3(.27+(j%2)*.04,.027,.24+(j%2)*.037),"black")
	_piece("cyl",Vector3(-.72,1.58,.061),Vector3(.22,.09,.22),"metal")
	_piece("cyl",Vector3(-.72,1.526,.061),Vector3(.15,.024,.15),"black")
	for i in 3:
		_box(Vector3(.74,1.08+i*.064,.09-.03*i),Vector3(.76,.058,.52),"wine" if i%2 else "slate",false,Vector3(0,-.045*i,0))
	# Luminous wall of small negatives, sprung wooden pegs and cable rather than a flat poster.
	for x in [-1.64,1.64]:
		_box(Vector3(x,2.54,-.48),Vector3(.10,.99,.12),"walnut")
	for row in 2:
		var y:=2.49+row*.43
		g.rod(Vector3(-1.64,y,-.43),Vector3(0,y-.06,-.41),.014,"iron")
		g.rod(Vector3(0,y-.06,-.41),Vector3(1.64,y,-.43),.014,"iron")
		for j in 6:
			var x:=-1.28+j*.51
			var yy:=y-.05*(1-absf(x)/1.64)
			var rot:=Vector3(0,0,sin(j*2.7+row)*.06)
			_box(Vector3(x,yy-.174,-.395),Vector3(.43,.34,.015),"paper",false,rot)
			_print("lantern_slide" if (j+row)%3 else "contacts",Vector3(x,yy-.177,-.38),.39,.27,rot)
			_box(Vector3(x+.035,yy-.012,-.371),Vector3(.027,.092,.025),"wood")
	g.lamp(Vector3(15.94,2.19,10.23),3.72,.56,Color("#ffe3c3"))

func _winding_bench() -> void:
	_at(Vector3(7.92,-4.8,9.43),-.27)
	for x in [-1.12,1.12]:
		for z in [-.42,.42]:
			g.rod(Vector3(x,.08,z),Vector3(x,.90,z),.075,"iron")
	_box(Vector3(0,.93,0),Vector3(2.68,.14,1.02),"oak",true)
	_box(Vector3(0,1.035,-.10),Vector3(2.12,.074,.51),"marine")
	# The projecting hubs and hand crank tell which side of the reel faces the operator.
	for j in 2:
		var x := -.77+1.54*j
		g.rod(Vector3(x,1.06,-.12),Vector3(x,1.59,-.15),.13,"teal")
		var c :=Vector3(x,1.59,.05)
		g.rod(c+Vector3.FORWARD*.29,c+Vector3.BACK*.14,.12,"metal")
		for dz in [-.085,.085]:
			_piece("fine_hoop",c+Vector3.BACK*dz,Vector3.ONE*.77,"metal",Vector3(PI/2,0,0))
			for k in 6:
				var a:=k*TAU/6+.30*j
				g.rod(c+Vector3.BACK*dz,c+Vector3(.357*cos(a),.357*sin(a),dz),.050,"metal")
		g.rod(c+Vector3.FORWARD*.071,c+Vector3.BACK*.071,.49-.22*j,"black")
		g.rod(c+Vector3.BACK*.14,c+Vector3(.14,-.12,.14),.031,"gold")
		g.rod(c+Vector3(.14,-.12,.13),c+Vector3(.14,-.12,.24),.060,"walnut")
	g.rod(Vector3(-.77,1.82,.05),Vector3(.77,1.72,.05),.019,"earth")
	_box(Vector3(.04,1.125,.25),Vector3(.52,.23,.31),"marine")
	_print("contacts",Vector3(.03,1.251,.24),.39,.21,Vector3(-PI/2,0,0))
	# Tilted light table and cotton-weighted corners keep the map legible in a grazing view.
	_at(Vector3(-7.3,-3.56,5.60),-.11)
	var tilt := -.44
	for side:int in [-1,1]:
		var x := side*1.14
		g.rod(Vector3(x,.022,-.36),Vector3(x,.032,.64),.054,"metal")
		g.rod(Vector3(x,.032,.61),Vector3(x,.337,.13),.057,"iron")
		g.rod(Vector3(x,.337,.13),Vector3(x,.50,.53),.046,"gold")
		for pivot:Vector3 in [Vector3(x,.032,.61),Vector3(x,.337,.13),Vector3(x,.50,.53)]:
			_piece("cyl",pivot,Vector3(.108,.065,.108),"metal",Vector3(0,0,PI/2))
	_box(Vector3(0,.30,0),Vector3(2.76,.10,1.32),"walnut",false,Vector3(tilt,0,0))
	_print("soundings",Vector3(0,.362,-.024),2.68,1.27,Vector3(tilt-PI/2,0,0))
	for x in [-1.12,1.12]:
		_piece("sphere",Vector3(x,.62,.49),Vector3(.16,.095,.15),"gold")

func _slatted_bin(p:Vector3,w:float,d:float,h:float,stock:int) -> void:
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			_box(p+Vector3(sx*(w/2-.055),h/2,sz*(d/2-.055)),Vector3(.095,h,.095),"walnut")
	_box(p+Vector3.UP*.035,Vector3(w,.07,d),"oak")
	for side:int in [-1,1]:
		for row in 3:
			var y:=h*(row+.48)/3
			_box(p+Vector3(0,y,side*d/2),Vector3(w+.065,h*.265,.045),"oak")
			_box(p+Vector3(side*w/2,y,0),Vector3(.045,h*.26,d),"oak")
	if stock==0:
		for j in 5:
			var xx := (j-2)*w*.159
			var hh:=h*(1.12+.32*sin(j*2.7))
			_piece("cyl",p+Vector3(xx,hh/2,.01),Vector3(.18,hh,.18),"sage" if j%2 else "wine")
			_piece("cyl",p+Vector3(xx,hh+.01,.01),Vector3(.19,.035,.19),"metal")
	else:
		for j in 3:
			var xx:=(j-1)*w*.25
			_piece("fine_hoop",p+Vector3(xx,h*.85,0),Vector3.ONE*.45,"gold",Vector3(.54+j*.14,0,.31*j))
	_print("boat_supplies",p+Vector3(0,.48*h,d/2+.028),w*.58,h*.50)

func _boatyard_stock() -> void:
	# Margin beside the old launch, with a knee-high stock island and break-bulk shelves.
	_at(Vector3(-28.45,0,6.05),.19)
	_slatted_bin(Vector3.ZERO,1.26,.85,.58,0)
	_slatted_bin(Vector3(-.95,0,-.17),.61,.71,.40,1)
	g.shape_on(g.masonry,Vector3(1.34,.66,.92),Vector3(0,.33,0))
	_at(Vector3(-30.62,0,-5.75),PI/2)
	for x in [-1.56,1.56]:
		for z in [-.38,.38]:
			_box(Vector3(x,1.36,z),Vector3(.082,2.72,.082),"iron")
		g.rod(Vector3(x,.22,-.37),Vector3(x,2.44,.37),.055,"sage")
	for row in 3:
		var y := .24+row*.88
		_box(Vector3(0,y,0),Vector3(3.21,.087,.83),"oak")
		_slatted_bin(Vector3(-.77,y+.046,-.016),1.29,.68,.45,row%2)
		if row==1:
			_slatted_bin(Vector3(.78,y+.046,-.016),1.22,.68,.49,0)
		else:
			for j in 3:
				var x:= .35+.41*j
				_piece("cyl",Vector3(x,y+.27,.04),Vector3(.30,.46,.30),"marine" if j%2==0 else "tile")
				_piece("cyl",Vector3(x,y+.507,.04),Vector3(.319,.036,.319),"metal")
				_print("boat_supplies",Vector3(x,y+.28,.197),.20,.14)
	g.shape_on(g.masonry,Vector3(3.21,2.61,.84),Vector3(0,1.31,0))



func _bindings_and_files() -> void:
	for i in 12:
		var shape:=SurfaceTool.new()
		shape.begin(Mesh.PRIMITIVE_TRIANGLES)
		for uv:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			shape.set_normal(Vector3.BACK)
			shape.set_uv(Vector2((i+lerpf(.015,.985,uv.x))/12,uv.y))
			shape.add_vertex(Vector3(uv.x-.5,.5-uv.y,0))
		g.meshes["binding_"+str(i)]=shape.commit()
	for unit:Array in [[21.3,-8.95,10.8,1],[16.4,7.53,3.3,-1],[26.35,7.53,3.3,-1]]:
		var w:float=unit[2]
		var side:int=unit[3]
		_at(Vector3(unit[0],0,unit[1]))
		for row in 4:
			for j in floori(w/.24)-1:
				var h:=.26+.18*absf(sin(j*2.13+row))
				var p:=Vector3(-w/2+.23+j*.24,row*.60+.18+h*.5,side*.195)
				_piece("binding_"+str((j*7+row*3)%12),p,Vector3(.179,h,1),"bound_spines",Vector3(0,0 if side==1 else PI,0))
		if side<0:
			for sx:int in [-1,1]:
				_box(Vector3(sx*(w/2+.025),1.25,0),Vector3(.09,2.50,.66),"walnut")
			_box(Vector3(0,2.51,0),Vector3(w+.21,.13,.74),"oak")
	# Moulded panels soften the thickness of the map cases and catch the sidelight at the corners.
	for cx:float in [16.6,21.2,25.9]:
		_at(Vector3(cx,0,14.36))
		for sx:int in [-1,1]:
			_box(Vector3(sx*1.665,.88,0),Vector3(.045,1.58,.91),"oak")
			for z in [-.418,.418]:
				_box(Vector3(sx*1.697,.88,z),Vector3(.059,1.62,.077),"walnut")
			for y in [.12,.84,1.65]:
				_box(Vector3(sx*1.697,y,0),Vector3(.059,.080,.86),"walnut")
		_box(Vector3(0,1.76,0),Vector3(3.47,.082,1.13),"oak")

