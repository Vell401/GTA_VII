extends RefCounted
## Openings are cut into the same walls that carry the collision. Coordinates in a wall
## frame are station along the wall, floor height, and depth into the trim.

const WALL_HEIGHT := 4.35
const DOOR_HEAD := 2.67
const TURN := -PI/2.0
var e: Node3D


func _init(estate: Node3D) -> void:
	e = estate


func wall(origin: Vector3, yaw: float, length: float, openings: Array, depth := 0.46) -> void:
	var old: Transform3D = e.furniture_frame
	e.furniture_frame = Transform3D(Basis(Vector3.UP,yaw),origin)
	var previous := -length/2.0
	for opening: Array in openings:
		var station: float = opening[0]
		var wide: float = opening[1]
		var left := station-wide*0.5
		if left>previous:
			e._wall((left+previous)/2.0,0,left-previous,depth)
		if opening[2] == "arch":
			_arched_passage(station,wide,depth)
		elif opening[2] == "door":
			e.box(station,(WALL_HEIGHT+DOOR_HEAD)/2,0,wide,WALL_HEIGHT-DOOR_HEAD,depth,"lime",true)
			_door(station,wide,depth)
		elif opening[2] == "wardrobe":
			e.box(station,(WALL_HEIGHT+2.55)/2,0,wide,WALL_HEIGHT-2.55,depth,"lime",true)
		else:
			var sill: float = opening[3]
			var head: float = opening[4]
			e.box(station,sill/2,0,wide,sill,depth,"lime",true)
			e.box(station,0.11,0,wide,0.22,depth+0.05,"edge_oil")
			e.box(station,(WALL_HEIGHT+head)/2,0,wide,WALL_HEIGHT-head,depth,"lime",true)
			casement(station,wide,sill,head,depth,opening[2]=="factory")
		previous = station+wide/2
	if previous < length/2:
		e._wall((length/2+previous)/2.0,0,length/2-previous,depth)
	e.furniture_frame = old


func casement(center: float, wide: float, sill: float, head: float, depth: float, factory := false) -> void:
	var mid := (sill+head)/2
	var high := head-sill
	var wood := "patina" if factory else "walnut"
	# A shadow reveal remains between the glazed metal sash and the dressed stone architrave.
	e.shape_on(e.masonry,Vector3(wide,high,0.06),Vector3(center,mid,0))
	e.box(center,mid,0,wide-0.09,high-0.07,0.018,"casement_glass")
	for side: int in [-1,1]:
		var x := center+side*(wide/2-0.045)
		e.box(x,mid,0,0.095,high,depth+0.02,wood)
		e.box(x+side*0.087,mid,0,0.10,high+0.23,depth+0.12,"sandstone")
	for h: float in [sill,head]:
		e.box(center,h,0,wide+0.17,0.125,depth+0.19,"marble" if not factory else "edge_oil")
		e.box(center,h+0.033,0,wide+0.30,0.053,depth+0.26,wood)
	var lights := maxi(2,roundi(wide/0.61))
	for division in range(1,lights):
		var x := center - wide/2 + wide*division/lights
		e.box(x,mid,0,0.048 if division!=lights/2 else 0.082,high,0.11,wood)
	for fraction: float in ([0.50] if factory else [0.39,0.80]):
		e.box(center,sill+high*fraction,0,wide,0.045,0.096,wood)
	if not factory:
		for side:int in [-1,1]:
			e.box(center+0.072,mid-0.13,side*0.072,0.058,0.23,0.033,"bronze")
			e.rod(Vector3(center+0.07,mid-0.13,side*0.09),Vector3(center+0.20,mid-0.11,side*0.14),0.029,"bronze")


func _door(x: float, width: float, depth: float) -> void:
	# Both rooms have an architrave. A raised-panel door rests open against its jamb.
	for side:int in [-1,1]:
		for zside:int in [-1,1]:
			e.box(x+side*(width/2+0.04),DOOR_HEAD/2,zside*(depth/2+0.018),
				0.19,DOOR_HEAD+0.10,0.11,"oak")
			e.box(x+side*(width/2+0.135),DOOR_HEAD/2,zside*(depth/2+0.06),
				0.049,DOOR_HEAD+0.15,0.055,"walnut")
			e.box(x+side*(width/2+0.055),0.115,zside*(depth/2+0.055),
				0.26,0.23,0.15,"walnut")
	for face:int in [-1,1]:
		e.box(x,DOOR_HEAD+0.074,face*(depth/2+0.05),width+0.43,0.16,0.14,"oak")
		e.box(x,DOOR_HEAD+0.181,face*(depth/2+0.07),width+0.60,0.087,0.20,"walnut")
	e.box(x,0.019,0,width-0.05,0.034,depth+0.38,"marble")
	var saved: Transform3D = e.furniture_frame
	e.furniture_frame = saved * Transform3D(Basis(Vector3.UP,deg_to_rad(83)),Vector3(x-width/2+0.12,0,0.045))
	var leaf := width-0.20
	e.box(leaf/2,1.30,0,leaf,2.52,0.075,"walnut",true)
	for face:int in [-1,1]:
		for h:float in [0.68,1.86]:
			e.box(leaf/2,h,face*0.044,leaf-0.23,0.99,0.043,"oak")
			e.box(leaf/2,h,face*0.066,leaf-0.32,0.89,0.026,"walnut")
		e.piece("cyl",Vector3(leaf-0.13,1.01,face*0.08),Vector3(0.10,0.035,0.10),"bronze",Vector3(PI/2,0,0))
		e.rod(Vector3(leaf-0.13,1.01,face*0.103),Vector3(leaf-0.25,1.014,face*0.127),0.033,"bronze")
	e.furniture_frame = saved


func _arched_passage(center: float, width: float, depth: float) -> void:
	# Chamfered plaster intrados, with real opening from the dining room to the sala.
	var key := "sala_plaster_vault"
	var r := width*.5
	var spring := 1.99
	var rise := 1.35
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 36:
		var a := PI*i/36
		var b := PI*(i+1)/36
		var p := Vector2(r*cos(a),spring+rise*sin(a))
		var q := Vector2(r*cos(b),spring+rise*sin(b))
		for side:int in [-1,1]:
			var z := depth*.5*side
			var face := [Vector3(p.x,p.y,z),Vector3(q.x,q.y,z),Vector3(q.x,WALL_HEIGHT,z),Vector3(p.x,WALL_HEIGHT,z)]
			for j in ([0,1,2,0,2,3] if side==1 else [0,2,1,0,3,2]):
				st.set_normal(Vector3(0,0,side))
				st.add_vertex(face[j])
		var throat := [Vector3(p.x,p.y,-depth*.5),Vector3(q.x,q.y,-depth*.5),
			Vector3(q.x,q.y,depth*.5),Vector3(p.x,p.y,depth*.5)]
		for k in [0,1,2,0,2,3]:
			var t := a if k in [0,3] else b
			st.set_normal(Vector3(-rise*cos(t),-r*sin(t),0).normalized())
			st.add_vertex(throat[k])
		# A solid strip behind each voussoir approximates the curve for the capsule.
		var left := minf(q.x,p.x)
		var right := maxf(q.x,p.x)
		var head := minf(p.y,q.y)
		e.shape_on(e.masonry,Vector3(right-left,WALL_HEIGHT-head,depth),Vector3(center+(right+left)*.5,(WALL_HEIGHT+head)*.5,0))
		var a3 := Vector3(p.x+center,p.y,0)
		var b3 := Vector3(q.x+center,q.y,0)
		for face:int in [-1,1]:
			var trim := Vector3(0,0,(depth*.5+.027)*face)
			e.rod(a3+trim,b3+trim,.095,"marble")
			e.rod(a3+trim+Vector3(cos(a)*.09,sin(a)*.08,0),b3+trim+Vector3(cos(b)*.09,sin(b)*.08,0),.041,"oak")
	e.meshes[key] = st.commit()
	e.piece(key,Vector3(center,0,0),Vector3.ONE,"lime")
	for side:int in [-1,1]:
		var x := center+side*(r+.10)
		e.box(x,spring*.5,0,.24,spring,depth+.20,"marble")
		e.box(x,spring-.06,0,.42,.14,depth+.36,"marble")
		e.box(x,spring-.155,0,.35,.056,depth+.3,"oak")
		e.box(x,.13,0,.36,.25,depth+.28,"walnut")


func rooms() -> void:
	wall(Vector3(0,0,-27),0,57.0,[
		[-25.55,2.65,"sash",1.01,3.39],[-13.05,2.15,"wardrobe"],[-6.58,2.45,"sash",1.39,3.38],
		[6.58,2.45,"sash",1.39,3.38],[25.58,2.52,"sash",1.01,3.39]])
	wall(Vector3(-28.4,0,-21.5),TURN,11.0,[[1.75,1.78,"door"]])
	wall(Vector3(-9.5,0,-21.5),TURN,11.0,[[2.8,1.89,"door"]])
	wall(Vector3(9.5,0,-21.5),TURN,11.0,[[2.22,3.38,"arch"]])
	wall(Vector3(28.4,0,-21.5),TURN,11.0,[[-1.85,3.0,"sash",0.86,3.36]])
	wall(Vector3(28.3,0,3.0),TURN,25.0,[
		[-9.55,2.46,"sash",1.0,3.23],[2.5,1.89,"sash",1.23,3.23],[8.65,2.0,"sash",1.38,3.16]])
	wall(Vector3(-31.6,0,0.5),TURN,20.4,[
		[-7.04,3.3,"factory",1.65,3.68],[6.02,3.28,"factory",1.65,3.68]])
	wall(Vector3(-14.8,0,0.5),TURN,20.4,[
		[-7.10,1.96,"factory",1.43,3.31],[-2.20,1.96,"factory",1.43,3.31],
		[2.70,1.96,"factory",1.43,3.31],[7.50,1.96,"factory",1.43,3.31]])


func _floor_block(cx: float, cz: float, w: float, d: float, mat: String) -> void:
	e.box(cx,0.005,cz,w,0.021,d,mat)


func floors() -> void:
	for x: float in [-19,0,19]:
		var material := "cotto" if x==0.0 else "parquet"
		_floor_block(x,-21.51,18.86,10.94,material)
		for side:int in [-1,1]:
			e.box(x+side*8.98,0.017,-21.5,0.16,0.012,10.6,"marble" if x==0.0 else "walnut")
			e.box(x,0.017,-21.5+side*5.01,18.05,0.012,0.16,"marble" if x==0.0 else "walnut")
	_floor_block(21.3,-0.65,13.71,16.9,"parquet")
	_floor_block(21.3,11.69,13.71,7.44,"cotto")
	_floor_block(-23.2,0.5,16.64,20.05,"garage_screed")
	for s:int in [-1,1]:
		e.box(-20.8+s*1.65,0.020,2.4,0.06,0.006,11.8,"bay_line")
	e.box(-20.8,0.020,-3.49,3.36,0.006,0.060,"bay_line")
	# Cast iron floor drain sections at the threshold follow the direction of travel.
	for i in 12:
		var x := -27.13+i*0.691
		e.box(x,0.018,9.68,0.675,0.011,0.21,"iron")
		for slot in 7:
			e.box(x-0.264+slot*0.087,0.025,9.68,0.033,0.005,0.155,"black")
	e.box(0,-4.795,1.5,25.38,0.017,26.36,"lab_screed")
	_floor_block(0,-13.75,57.1,3.74,"cotto")
	for i in range(-28,29):
		e.box(i*0.98,0.022,-12.1,0.94,0.021,0.30,"flor_azul")


func carriage_roof() -> void:
	# Inside the tile roof the rafters carry tongue-and-groove timber decking.
	var half := 10.74
	var angle := atan(0.30)
	for direction:int in [-1,1]:
		e.box(-23.2,4.6+half*.15-.18,0.5+direction*half*.5,17.1,.10,half/cos(angle),
			"oak",false,Vector3(direction*angle,0,0))
		for seam in range(1,21):
			var length := seam*.51
			e.box(-23.2,4.6+(half-length)*.30-.245,0.5+direction*length,16.9,.012,.017,
				"edge_oil",false,Vector3(direction*angle,0,0))
	# Structural tie-beams, king posts, diagonal rafters and cleats are visible from the bay.
	for j in 5:
		var x := -30.4+j*3.58
		var ridge := Vector3(x,7.45,0.5)
		e.box(x,4.27,0.5,0.16,0.23,19.16,"walnut")
		e.rod(Vector3(x,4.37,0.5),ridge,0.14,"oak")
		for side:int in [-1,1]:
			e.rod(Vector3(x,4.37,0.5+side*9.30),ridge,0.20,"oak")
			e.rod(Vector3(x,4.37,0.5+side*4.85),ridge-Vector3.UP*0.27,0.12,"oak")
			e.box(x,4.26,0.5+side*7.7,0.19,0.28,0.16,"iron")
	for j in 12:
		var z := -9.1+j*1.75
		var h := 4.61 + (9.82-absf(z-0.5))*0.30
		e.box(-23.2,h-0.08,z,16.78,0.14,0.15,"oak")
	# Galvanized feed to the luminaires, brackets, switch and a meter.
	for level:float in [3.58,3.71]:
		e.rod(Vector3(-31.29,level,-8.7),Vector3(-31.29,level,9.6),0.036,"metal")
	for z:float in [-7,-2.4,2.1,6.6,9.47]:
		e.box(-31.25,3.66,z,0.06,0.26,0.07,"iron")
	e.rod(Vector3(-31.22,3.64,8.5),Vector3(-31.22,1.3,8.5),0.046,"metal")
	e.box(-31.19,1.52,8.48,0.16,0.43,0.31,"patina")
	e.box(-31.10,1.56,8.48,0.04,0.17,0.14,"ivory_glaze")
	for z:float in [-5.0,0.0,5.0]:
		for side:int in [-1,1]:
			e.rod(Vector3(-23.3+side*1.56,4.27,z),Vector3(-23.3+side*1.56,3.9,z),.018,"iron")
		e.box(-23.3,3.86,z,4.05,.15,.38,"metal")
		e.box(-23.3,3.78,z,3.98,.039,.353,"iron")
		for t:float in [-.090,.090]:
			e.rod(Vector3(-25.19,3.76,z+t),Vector3(-21.41,3.76,z+t),.041,"light")
		for side:int in [-1,1]:
			e.box(-23.3+side*1.96,3.78,z,.087,.11,.41,"ivory_glaze")


func lighting() -> void:
	# Light from the western high sash rakes the shelving. Warm practicals fall
	# towards the floor underneath their physical housings.
	_spot(Vector3(-30.8,3.10,6.53),Vector3(-24.4,.15,2.6),Color("#dce6ee"),4.6,13.2,52.0)
	_spot(Vector3(-23.3,3.71,-5.0),Vector3(-24.1,.36,-7.2),Color("#ffdda7"),3.9,9,65)
	_spot(Vector3(-23.3,3.71,0.0),Vector3(-22.8,.18,1.8),Color("#f9e9d1"),2.6,8.1,67)
	_spot(Vector3(-23.3,3.71,5.0),Vector3(-23.1,.18,5.8),Color("#eaf3f9"),2.9,8.3,66)
	_spot(Vector3(-25.4,2.75,-26.70),Vector3(-21.5,.20,-22.5),Color("#ffdaa5"),2.8,10,57)
	_spot(Vector3(25.5,2.71,-26.65),Vector3(20.3,.28,-22.6),Color("#ffdaa5"),2.7,10.8,60)
	_spot(Vector3(0,3.53,-20.4),Vector3(-.25,.78,-21),Color("#ffdfae"),2.5,6.8,63)
	_spot(Vector3(21.3,3.08,-3.6),Vector3(22.5,.38,-2.98),Color("#ffdea7"),2.6,7.6,64)
	_spot(Vector3(21.3,3.1,11.45),Vector3(20.5,.4,12.3),Color("#ffdfa8"),2.5,7.2,69)
	for x:float in [-8.7,8.7]:
		_spot(Vector3(x,-.64,3.9),Vector3(x,-4.75,4.4),Color("#d4e6e2"),2.9,8.3,64)
	_spot(Vector3(-36.64,2.9,-21.7),Vector3(-33.8,.28,-20.6),Color("#ffe0b6"),2.9,8,58)


func _spot(at: Vector3, target: Vector3, colour: Color, energy: float, reach: float, angle: float) -> void:
	var light := SpotLight3D.new()
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 0.64
	light.light_energy = energy
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		light.light_energy *= 0.48
	light.light_color = colour
	light.light_size = 0.11
	light.shadow_enabled = true
	light.shadow_bias = 0.025
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20.0
	light.distance_fade_shadow = 16.0
	light.distance_fade_length = 9.0
	e.add_child(light)
	light.look_at_from_position(e.to_global(at),e.to_global(target),Vector3.UP)


func contact() -> void:
	# Short-distance occlusion beneath broad pieces of furniture survives the
	# Compatibility renderer and supplements the directional shadows under their legs.
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	e.meshes["floor_contact"] = plane
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://locations/casa_de_la_garza/scripts/contact.gdshader")
	e.materials["contact"] = mat
	# x, z, width, length, floor or rug height, local yaw.
	for patch: Array in [
		[-20.8,2.2,2.30,5.25,.032,0],[-27,.9,2.7,6.4,.032,-.52],
		[-23,-8.39,12.9,1.88,.032,0],[-16.05,5.0,1.88,3.8,.032,0],
		[21.33,-21.64,3.10,1.45,.039,-1.44],[16,-21.76,2.43,1.4,.039,1.22],
		[18.34,-24.12,1.63,1.33,.039,.24],[18.91,-21.48,2.02,1.25,.039,.19],
		[0,-21.5,4.35,2.5,.03,0],[-19,-24.90,2.71,3.13,.038,0],
		[-13,-26.11,4.53,1.43,.033,0],[21.5,-26.15,3.84,1.09,.033,0],
		[16.1,3.61,1.54,1.50,.033,.1],[24.85,.42,1.78,1.73,.038,.05],
		[23,-3.6,4.71,2.76,.033,0],[17.2,11.4,3.22,1.89,.034,0],
		[-32.68,-25.03,4.22,1.29,.040,0],[-35.15,-21.95,1.32,2.65,.041,0],
		[-34.92,-20.28,1.53,.73,.041,0],[-30.1,-17.8,2.79,1.09,.040,0],
		[-7.3,5.6,4.38,2.51,-4.778,0],[7.92,9.43,3.46,2.23,-4.778,-.27],
		[10.55,-3.40,2.70,8.05,-4.778,0],[-11.40,-3.40,2.70,8.05,-4.778,0],
		[-5.71,-6.78,2.35,1.88,-4.778,.34],
		[-25.07,13.42,2.88,1.39,-5.989,0],[-21.96,13.42,2.88,1.39,-5.989,0],
		[-26.04,11.19,1.43,3.98,-5.983,0],[-26.01,7.07,1.61,3.82,-5.988,0],
		[-23.64,3.89,4.14,1.44,-5.988,0],[-23.32,4.88,.97,1.04,-5.985,0]]:
		e.piece("floor_contact",Vector3(patch[0],patch[4],patch[1]),
			Vector3(patch[2],1,patch[3]),"contact",Vector3(0,patch[5],0))
	for side:int in [-1,1]:
		for end:int in [-1,1]:
			e.piece("floor_contact",Vector3(-20.8+side*.85,.034,2.2+end*1.41),Vector3(.58,1,.76),"contact")
