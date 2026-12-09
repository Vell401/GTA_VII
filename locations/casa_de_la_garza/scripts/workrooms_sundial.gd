extends RefCounted

# Local-space touring trim for the parked Sundial. Dimensions follow the 4.78 m
# shell and its 2.84 m wheelbase in civilian_models.gd; local -Z faces forward.
var sections:Dictionary = {}

static func park(parent: Node3D) -> void:
	var vehicle := preload("res://scripts/vehicles/vehicle_catalog.gd")
	var car := Node3D.new()
	car.name = "FamilySundial"
	car.transform = preload("res://locations/casa_de_la_garza/scripts/site.gd").garage_bay()
	parent.add_child(car)
	var sundial: Dictionary = vehicle.model("sundial", preload("res://assets/vehicles/sundial.glb"))
	vehicle.instantiate_model(car, sundial)
	var chassis := StaticBody3D.new()
	chassis.name = "ParkedChassis"
	car.add_child(chassis)
	var shape := BoxShape3D.new()
	shape.size = Vector3(sundial.width * .91, sundial.height * .78, sundial.length * .94)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = .12 + shape.size.y * .5
	chassis.add_child(collider)
	var display := MeshInstance3D.new()
	display.name = "GarageTrim"
	display.mesh = new()._build()
	display.visibility_range_end = 70
	car.add_child(display)


func _build() -> ArrayMesh:
	for id in ["metal","rubber","glass"]:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sections[id]=st
	_nose()
	_tail()
	_wheels_and_wipers()
	var result:=ArrayMesh.new()
	for id:String in sections:
		var st:SurfaceTool=sections[id]
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.roughness=.38 if id=="metal" else (.24 if id=="glass" else .76)
		mat.metallic=.55 if id=="metal" else (.14 if id=="glass" else 0.0)
		if id=="glass":
			mat.albedo_texture=preload("res://locations/casa_de_la_garza/art/workrooms/sundial_lenses_plate.jpg")
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		st.set_material(mat)
		st.index()
		st.commit(result)
	return result

func _quad(id:String, corners:Array, outward:Vector3, tint:Color, uv:=Rect2(0,0,1,1)) -> void:
	var st:SurfaceTool=sections[id]
	var normal:Vector3=(corners[1]-corners[0]).cross(corners[2]-corners[0]).normalized()
	var flip:=normal.dot(outward)>0
	normal=normal if flip else -normal
	var tex:=[uv.position,uv.position+Vector2(uv.size.x,0),uv.end,uv.position+Vector2(0,uv.size.y)]
	for i in ([0,2,1,0,3,2] if flip else [0,1,2,0,2,3]):
		st.set_normal(normal)
		st.set_color(tint)
		st.set_uv(tex[i])
		st.add_vertex(corners[i])

func _panel(id:String,p:Vector3,w:float,h:float,dir:int,c:Color,uv:=Rect2(0,0,1,1)) -> void:
	# Positive-Z face reads left to right with right = local +X.
	var x:=Vector3.RIGHT*w*.5*dir
	var y:=Vector3.UP*h*.5
	_quad(id,[p-x+y,p+x+y,p+x-y,p-x-y],Vector3.BACK*dir,c,uv)

func _line(a:Vector3,b:Vector3,r:float,id:String,tint:Color,n:=8) -> void:
	var axis:=(b-a).normalized()
	var u:=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized()
	var v:=axis.cross(u)
	for i in n:
		var theta:=TAU*i/n
		var next:=TAU*(i+1)/n
		var h:Vector3=(u*cos(theta)+v*sin(theta))*r
		var k:Vector3=(u*cos(next)+v*sin(next))*r
		_quad(id,[a+h,b+h,b+k,a+k],h+k,tint)

func _nose() -> void:
	var chrome:=Color("#d4d7cc")
	var dark:=Color("#282f32")
	_panel("rubber",Vector3(0,.554,-2.433),1.64,.224,-1,dark)
	for sx:int in [-1,1]:
		# Twin ribbed glass sealed beams with hard metal bezels.
		for j in 2:
			var x:=sx*(.52+j*.152)
			_panel("metal",Vector3(x,.569,-2.444),.149,.139,-1,chrome)
			_panel("glass",Vector3(x,.569,-2.448),.133,.118,-1,Color.WHITE,Rect2(.008,.51,.396,.47))
		_panel("glass",Vector3(sx*.784,.56,-2.444),.070,.090,-1,Color.WHITE,Rect2(.425,.51,.224,.47))
		_line(Vector3(sx*.836,.42,-2.380),Vector3(sx*.783,.42,-2.448),.025,"metal",chrome)
	for j in 7:
		var y:=.452+j*.029
		_line(Vector3(-.43,y,-2.446),Vector3(.43,y,-2.446),.0055,"metal",chrome,6)
	for j in 13:
		var x:=(j-6)*.063
		_line(Vector3(x,.447,-2.442),Vector3(x,.635,-2.442),.004,"metal",Color("#929a96"),5)
	for y in [.438,.664]:
		_line(Vector3(-.798,y,-2.444),Vector3(.798,y,-2.444),.012,"metal",chrome)
	_line(Vector3(-.78,.42,-2.449),Vector3(.78,.42,-2.449),.025,"metal",chrome)
	_panel("rubber",Vector3(0,.326,-2.406),.975,.118,-1,dark)
	_panel("metal",Vector3(0,.347,-2.46),.395,.152,-1,chrome)
	_panel("glass",Vector3(0,.347,-2.465),.380,.14,-1,Color.WHITE,Rect2(0,0,1,.478))
	# Diamond badge standing proud of the grille bars.
	var p:=Vector3(0,.565,-2.456)
	_quad("metal",[p+Vector3.UP*.062,p+Vector3.RIGHT*.041,p+Vector3.DOWN*.062,p+Vector3.LEFT*.041],Vector3.FORWARD,Color("#d9b979"))

func _tail() -> void:
	var chrome:=Color("#bbbfba")
	_panel("metal",Vector3(0,.63,2.428),.43,.17,1,chrome)
	_panel("glass",Vector3(0,.63,2.434),.397,.149,1,Color.WHITE,Rect2(0,0,1,.478))
	for side:int in [-1,1]:
		var x:=side*.58
		_panel("rubber",Vector3(x,.739,2.433),.48,.146,1,Color("#2b3334"))
		for j in 3:
			_panel("glass",Vector3(x+side*(j-1)*.142,.747,2.438),.13,.110,1,Color.WHITE,Rect2(.675,.51,.312,.47))
	_line(Vector3(-.79,.477,2.415),Vector3(.79,.477,2.415),.023,"metal",chrome)

func _wheels_and_wipers() -> void:
	for sx:int in [-1,1]:
		for z in [-1.42,1.42]:
			var center:=Vector3(sx*.990,.351,z)
			for i in 28:
				var a:=TAU*i/28
				var b:=TAU*(i+1)/28
				var radial_a:=Vector3(0,cos(a),sin(a))
				var radial_b:=Vector3(0,cos(b),sin(b))
				_quad("metal",[center+radial_a*.254,center+radial_b*.254,center+radial_b*.242,center+radial_a*.242],Vector3.RIGHT*sx,Color("#d4d4c8"))
			for j in 5:
				var a:=TAU*j/5
				var p:=center+Vector3(0,.061*cos(a),.061*sin(a))
				_line(p,p+Vector3.RIGHT*sx*.016,.013,"metal",Color("#d2d3cb"),6)
			var p:=center+Vector3.RIGHT*sx*.008
			_quad("metal",[p+Vector3.UP*.040,p+Vector3.BACK*.034,p+Vector3.DOWN*.040,p+Vector3.FORWARD*.034],Vector3.RIGHT*sx,Color("#c8ad73"))
	for j in 2:
		var x:=-.58+j*.67
		_line(Vector3(x,1.001,-1.34),Vector3(x+.17,1.059,-1.247),.008,"rubber",Color("#292c2a"))
		_line(Vector3(x-.03,1.047,-1.278),Vector3(x+.45,1.080,-1.211),.011,"rubber",Color("#373d3b"))
