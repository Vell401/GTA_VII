extends RefCounted

const Geometry := preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")
const FOLIAGE_SHADER := preload("res://locations/casa_de_la_garza/scripts/hidden_glasshouse_leaves.gdshader")
const LEAF := "res://locations/casa_de_la_garza/art/glasshouse/serrated_leaflet.png"
var fans:SurfaceTool
var wood:SurfaceTool
var rng:=RandomNumberGenerator.new()
var shade:=Color.WHITE

static func install(e:Geometry) -> void:
	var artist:=new()
	var shader:=ShaderMaterial.new()
	shader.shader=FOLIAGE_SHADER
	shader.set_shader_parameter("leaflet",load(LEAF))
	e.materials["herb_foliage"]=shader
	var bast:=StandardMaterial3D.new()
	bast.vertex_color_use_as_albedo=true
	bast.vertex_color_is_srgb=true
	bast.roughness=.88
	e.materials["herb_bast"]=bast
	for i in 5:
		artist._specimen(e,i)

func _specimen(e:Geometry,id:int) -> void:
	rng.seed=86427+id*3251
	shade=[Color("#abc3a9"),Color("#e0d8ac"),Color("#adc7aa"),Color("#8eaaa0"),Color("#c6ceac")][id]
	fans=SurfaceTool.new()
	wood=SurfaceTool.new()
	fans.begin(Mesh.PRIMITIVE_TRIANGLES)
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean:=Vector3(rng.randf_range(-.09,.09),0,rng.randf_range(-.10,.10))
	var last:=Vector3.ZERO
	var twist:=rng.randf()*TAU
	for tier in 8:
		var t:float=(tier+1)/8.0
		var node:=Vector3.UP*(.20+t*.94)+lean*t*t
		_stem(last,node,lerpf(.021,.005,t),lerpf(.016,.004,t),Color("#759061"))
		last=node
		for side:int in [-1,1]:
			var a:float=twist+tier*1.12+(PI if side==-1 else 0)
			var radial:=Vector3(cos(a),0,sin(a))
			var reach:float=(.19+.23*sin(t*PI))*(1.12-.43*t)*rng.randf_range(.85,1.10)
			var elbow:=node+radial*reach*.52+Vector3.UP*.054
			var tip:=node+radial*reach+Vector3.UP*(.04+.17*t)
			_stem(node,elbow,.010*(1.10-.38*t),.006,Color("#788851"))
			_stem(elbow,tip,.006,.003,Color("#84905a"))
			_fan(tip,a,.24+.19*sin(PI*t),-.08+.44*t,rng.randf_range(.81,1.09))
			_fan(elbow,a+side*1.02,.17+.16*sin(t*PI),-.13+.30*t,rng.randf_range(.82,1.08))
			if tier>=3 and (tier+side+id)%2==0:
				var upper:=tip+Vector3.UP*(.077+.072*t)
				_stem(tip,upper,.005,.002,Color("#719267"))
				_fan(upper,a+side*.96,.17+.11*sin(PI*t),.41,.95)
				_fan(upper,a-side*.77,.16+.10*sin(PI*t),.27,1.02)
			if tier<5 and (tier+id)%2==0:
				var shoot:=elbow+radial*.07+Vector3.UP*.17
				_stem(elbow,shoot,.006,.003,Color("#7e915b"))
				_fan(shoot,a-side*.52,.24,.31,1.02)
			if tier>=5 and id%2==0:
				_bract(tip, .056+.018*(1-t))
	for j in 3:
		_fan(last+Vector3.UP*.01,twist+j*TAU/3,.18,.45,1.14)
	if id%2==0:
		_bract(last+Vector3.UP*.04,.10)
	fans.index()
	wood.index()
	e.meshes["herb_fans_"+str(id)]=fans.commit()
	e.meshes["herb_stems_"+str(id)]=wood.commit()

func _fan(p:Vector3,angle:float,length:float,lift:float,value:float) -> void:
	var count:=7 if length>.23 else 5
	var mid:=(count-1)*.5
	for j in count:
		var u:float=(j-mid)/mid
		var a:=angle+u*1.04
		var outward:=Vector3(cos(a),0,sin(a))
		var across:=Vector3(-sin(a),0,cos(a))
		var extent:=length*(1.0-.54*pow(absf(u),1.32))
		var width:=extent*rng.randf_range(.21,.26)
		var base:=p+outward*.012
		var roll:=rng.randf_range(-.28,.28)
		var color:=Color(clampf(value*.91,0,1.15),clampf(value*(1.03-.068*absf(u)),0,1.15),value*.90)
		for segment in 3:
			for side:int in [-1,1]:
				var pts:=[]
				var uv:=[]
				for corner:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
					var v:float=(segment+corner.y)/3
					var t:float=corner.x*side
					var center:=base+outward*(v*extent)+Vector3.UP*extent*(lift*v+.14*sin(v*PI)-.12*v*v)
					pts.append(center+across*t*(width*.54)+Vector3.UP*(roll*t-.16*absf(t))*width*sin(v*PI))
					uv.append(Vector2(.5+t*.5,1.0-v))
				var n:Vector3=(pts[1]-pts[0]).cross(pts[2]-pts[0]).normalized()
				if n.y<0:n=-n
				for k in [0,1,2,0,2,3]:
					fans.set_normal(n)
					fans.set_color(color*shade)
					fans.set_uv(uv[k])
					fans.add_vertex(pts[k])

func _stem(a:Vector3,b:Vector3,r0:float,r1:float,ink:Color) -> void:
	var axis:=(b-a).normalized()
	var x:=axis.cross(Vector3.BACK if absf(axis.z)<.86 else Vector3.RIGHT).normalized()
	var y:=axis.cross(x)
	for j in 5:
		var n0:=x*cos(TAU*j/5)+y*sin(TAU*j/5)
		var n1:=x*cos(TAU*(j+1)/5)+y*sin(TAU*(j+1)/5)
		var pts:=[a+n0*r0,b+n0*r1,b+n1*r1,a+n1*r0]
		for k in [0,1,2,0,2,3]:
			wood.set_normal(n0 if k<2 else n1)
			wood.set_color(ink)
			wood.add_vertex(pts[k])

func _bract(p:Vector3,h:float) -> void:
	for j in 7:
		var t:=j/7.0
		var offset:=Vector3(cos(j*2.4),0,sin(j*2.4))*h*.25*(1-t)
		var a:=p+Vector3.UP*h*t+offset
		_stem(a,a+Vector3.UP*(.025+h*.30)+offset*.6,h*(.14-.06*t),.001,Color("#869767"))
		if j%2==0:
			_stem(a+Vector3.UP*.012,a+Vector3.UP*(h*.54)+offset*1.37,.0024,.0005,Color("#cba772"))




