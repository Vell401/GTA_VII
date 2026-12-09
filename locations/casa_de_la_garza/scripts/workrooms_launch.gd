extends RefCounted

const Geometry := preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")
const Z := [-3.88,-3.18,-2.16,-.50,1.45,2.80,3.33]
const BEAM := [.035,.48,.86,1.07,1.11,1.03,.82]
const STRAKES := 8
const STATIONS := 32
var g: Geometry

static func build(estate:Geometry) -> void:
	var craft := new()
	craft.g = estate
	var saved := estate.furniture_frame
	estate.furniture_frame *= Transform3D(Basis.IDENTITY, Vector3(-27,0,.7))
	craft._cedar()
	craft._skin()
	craft._transom()
	craft._cockpit()
	estate.furniture_frame = saved

func _cedar() -> void:
	var varnish := StandardMaterial3D.new()
	varnish.albedo_texture = preload("res://locations/casa_de_la_garza/art/finishes/joinery_albedo.jpg")
	varnish.normal_enabled = true
	varnish.normal_texture = preload("res://locations/casa_de_la_garza/art/finishes/joinery_normal.jpg")
	varnish.normal_scale = .40
	varnish.albedo_color = Color("#ffc7a6")
	varnish.roughness = .40
	varnish.cull_mode = BaseMaterial3D.CULL_DISABLED
	varnish.vertex_color_use_as_albedo = true
	varnish.vertex_color_is_srgb = true
	g.materials["launch_cedar"] = varnish
	var seal:=StandardMaterial3D.new()
	seal.albedo_color=Color("#654731")
	seal.roughness=.70
	seal.cull_mode=BaseMaterial3D.CULL_DISABLED
	g.materials["launch_joint"]=seal

# Hermite interpolation through the lofting stations preserves the original
# cradle footprint while fairing the chine and curved waterlines.
func _beam(z:float) -> float:
	var i:=0
	while i<Z.size()-2 and z>Z[i+1]:
		i+=1
	var l:=maxi(0,i-1)
	var r:=mini(Z.size()-1,i+2)
	var dz:float=Z[i+1]-Z[i]
	var a:float=(z-Z[i])/dz
	var m:float=dz*(BEAM[i+1]-BEAM[l])/(Z[i+1]-Z[l])
	var n:float=dz*(BEAM[r]-BEAM[i])/(Z[r]-Z[i])
	return (2*a*a*a-3*a*a+1)*BEAM[i] + (a*a*a-2*a*a+a)*m + (-2*a*a*a+3*a*a)*BEAM[i+1] + (a*a*a-a*a)*n

func _hull(z:float, t:float, side:int, flare:=0.0) -> Vector3:
	var z01:float=(z-Z[0])/(Z[-1]-Z[0])
	var beam:=_beam(z)
	var stern:=pow(z01,7)
	var bow:=pow(1-z01,5)
	var keel:=.58+.29*bow+.15*stern
	var sheer:=1.57+.26*bow+.105*stern
	var xx:=beam*pow(sin(t*PI*.50),.86)+flare*t
	return Vector3(side*xx,lerpf(keel,sheer,pow(t,1.40)),z+.37*bow*(1-t)-.17*stern*(1-t))

func _face(st:SurfaceTool, corners:Array, tex:Array, tint:Color, flip:=false) -> void:
	for i in ([0,2,1,0,3,2] if flip else [0,1,2,0,2,3]):
		st.set_color(tint)
		st.set_uv(tex[i])
		st.add_vertex(corners[i])

func _finish(st:SurfaceTool,key:String,material:String) -> void:
	st.generate_normals()
	st.generate_tangents()
	g.meshes[key]=st.commit()
	g.piece(key,Vector3.ZERO,Vector3.ONE,material)

func _skin() -> void:
	var shell:=SurfaceTool.new()
	var seams:=SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	seams.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side:int in [-1,1]:
		for plank in STRAKES:
			var bottom:=plank/float(STRAKES)
			var top:=(plank+1)/float(STRAKES)
			var v:=.82+.14*(.5+.5*cos(plank*3.1+side*.6))
			var tint:=Color(v,.97*v,.94*v)
			for j in STATIONS:
				var z0:=lerpf(Z[0],Z[-1],j/float(STATIONS))
				var z1:=lerpf(Z[0],Z[-1],(j+1)/float(STATIONS))
				var a:=_hull(z0,bottom,side,.024)
				var b:=_hull(z1,bottom,side,.024)
				var c:=_hull(z1,top,side,.007)
				var d:=_hull(z0,top,side,.007)
				var u:=plank*.171+side*.07
				var tex:=[Vector2(u,z0*.29),Vector2(u,z1*.29),Vector2(u+.11,z1*.29),Vector2(u+.11,z0*.29)]
				_face(shell,[a,b,c,d],tex,tint,side<0)
				if plank>0:
					_face(seams,[_hull(z0,bottom,side,.006),_hull(z1,bottom,side,.006),b,a],tex,Color.WHITE,side<0)
				if j%4==2 and plank in [3,5,7]:
					var bung:=_hull(z0,top-.041,side,.023)
					g.piece("sphere",bung,Vector3(.020,.028,.028),"walnut")
		# Rounded rubbed gunwale follows the continuously curved sheer.
		for j in STATIONS:
			var z0:=lerpf(Z[0],Z[-1],j/float(STATIONS))
			var z1:=lerpf(Z[0],Z[-1],(j+1)/float(STATIONS))
			g.rod(_hull(z0,1,side),_hull(z1,1,side),.099,"oak")
			g.rod(_hull(z0,.86,side,.036),_hull(z1,.86,side,.036),.023,"ivory_glaze")
	_finish(shell,"launch_strakes","launch_cedar")
	_finish(seams,"launch_caulking","launch_joint")

func _transom() -> void:
	var face:=SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STRAKES:
		var v0:=i/float(STRAKES)
		var v1:=(i+1)/float(STRAKES)
		var a:=_hull(Z[-1],v0,-1)
		var b:=_hull(Z[-1],v0,1)
		var c:=_hull(Z[-1],v1,1)
		var d:=_hull(Z[-1],v1,-1)
		_face(face,[a,b,c,d],[Vector2(v0*.62,-a.x*.37),Vector2(v0*.62,-b.x*.37),Vector2(v1*.62,-c.x*.37),Vector2(v1*.62,-d.x*.37)],Color("#dfceba"),true)
		if i>1:
			g.rod(a+Vector3.BACK*.006,b+Vector3.BACK*.006,.014,"walnut")
	# A scarfed stem closes the forward ends of the strakes and gunwales.
	for i in STRAKES:
		var low:=i/float(STRAKES)
		var high:=(i+1)/float(STRAKES)
		var stem_low:=_hull(Z[0],low,1)
		var stem_high:=_hull(Z[0],high,1)
		stem_low.x=0
		stem_high.x=0
		stem_low.z-=.067
		stem_high.z-=.067
		for side:int in [-1,1]:
			var edge_low:=_hull(Z[0],low,side,.038)
			var edge_high:=_hull(Z[0],high,side,.038)
			_face(face,[edge_low,edge_high,stem_high,stem_low],[Vector2(.05,low),Vector2(.05,high),Vector2(.14,high),Vector2(.14,low)],Color("#dfba90"),side>0)
		g.rod(stem_low,stem_high,.035,"bronze")
	var nose:=_hull(Z[0],1,1)
	g.piece("sphere",Vector3(0,nose.y,nose.z-.008),Vector3(.171,.106,.18),"bronze")
	_finish(face,"launch_stern","launch_cedar")
	var pos:=Vector3(0,1.36,3.30)
	g.box(pos.x,pos.y,pos.z,1.11,.29,.052,"marine",false,Vector3(.14,0,0))
	# Label3D uses estate coordinates directly; transform the lettering with the hull.
	var mark:=Label3D.new()
	mark.text="G A R Z A   II"
	mark.font_size=64
	mark.pixel_size=.0022
	mark.modulate=Color("#e7d2a4")
	mark.outline_size=0
	mark.double_sided=false
	mark.transform=g.furniture_frame*Transform3D(Basis(Vector3.RIGHT,.14),pos+Vector3.BACK*.04)
	mark.visibility_range_end=45
	g.add_child(mark)

func _cockpit() -> void:
	var decking:=SurfaceTool.new()
	decking.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Symmetric sprung deck planks narrow into the stem, with a matching aft deck.
	for end:Vector2 in [Vector2(-3.85,-1.92),Vector2(2.56,3.32)]:
		for j in 10:
			var z0:=lerpf(end.x,end.y,j*.1)
			var z1:=lerpf(end.x,end.y,(j+1)*.1)
			for i in 12:
				var x0:=lerpf(-1,1,i/12.0)+.004
				var x1:=lerpf(-1,1,(i+1)/12.0)-.004
				var coords:=[]
				var uv:=[]
				for corner:Vector2 in [Vector2(x0,z0),Vector2(x1,z0),Vector2(x1,z1),Vector2(x0,z1)]:
					var z:=corner.y
					var p:=_hull(z,1,1)
					p.x=(p.x-.028)*corner.x
					p.y+=.018+.056*(1-corner.x*corner.x)
					coords.append(p)
					uv.append(Vector2(p.x*.62+i*.123,p.z*.31))
				_face(decking,coords,uv,Color("#eed7ae") if i%3 else Color("#d6bf9e"))
	_finish(decking,"launch_deck","launch_cedar")
	for j in 11:
		var z:=-2.0+j*.42
		for side:int in [-1,1]:
			for k in 5:
				var a:=_hull(z,k*.20,side,-.068)
				var b:=_hull(z,(k+1)*.20,side,-.068)
				g.rod(a+Vector3.UP*.039,b+Vector3.UP*.039,.071,"oak")
	for z:float in [-1.34,.12,1.81]:
		var w:=_beam(z)*1.78
		g.box(0,1.377,z,w,.088,.36,"oak")
		for side:int in [-1,1]:
			g.piece("cyl",Vector3(side*(w*.5-.072),1.427,z),Vector3(.031,.01,.031),"gold")
	for j in 5:
		g.box((j-2)*.154,.90,.30,.145,.063,3.88,"walnut")
	for x:float in [-.60,.60]:
		g.rod(Vector3(x,1.742,2.82),Vector3(x,1.830,2.82),.074,"gold")
		g.rod(Vector3(x,1.830,2.67),Vector3(x,1.830,2.97),.065,"gold")
	for j in 4:
		g.piece("coil",Vector3(.29,1.743+j*.031,2.92),Vector3(.61,.71,.46),"paper",Vector3(0,.12*j,0))
	g.rod(Vector3(.58,1.826,2.82),Vector3(.44,1.75,2.97),.035,"paper")
	g.rod(Vector3(.44,1.75,2.97),Vector3(.30,1.76,3.02),.035,"paper")
	g.box(0,1.70,-2.50,.65,.063,.76,"walnut")
	g.box(0,1.74,-2.50,.55,.033,.65,"oak")
	g.box(0,1.77,-2.33,.16,.031,.046,"gold")

