extends RefCounted

const Geometry := preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")


static func build(e: Geometry) -> void:
	# The boat in the garage also appears in a family print on the cloister wall.
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = preload("res://locations/casa_de_la_garza/art/la-botadura.png")
	paper.roughness = 0.81
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	e.materials["botadura_print"] = paper
	var frame := QuadMesh.new()
	frame.size = Vector2.ONE
	e.meshes["gallery_print"] = frame
	var photo := Vector3(9.49,2.13,-15.73)
	e.box(photo.x,photo.y,photo.z,2.07,1.51,.104,"walnut")
	e.box(photo.x,photo.y,photo.z+.061,1.97,1.41,.039,"bronze")
	e.box(photo.x,photo.y,photo.z+.087,1.91,1.35,.032,"linen")
	e.piece("gallery_print",photo+Vector3(0,0,.111),Vector3(1.70,1.132,1),"botadura_print")
	e.box(photo.x,1.263,photo.z+.079,1.28,.19,.027,"patina")
	e.label_at("LA BOTADURA   ·   1963",Vector3(photo.x,1.264,photo.z+.099),.086,"paper")
	for x:float in [8.44,10.54]:
		e.rod(Vector3(x,3.05,-15.72),Vector3(x,3.16,-15.37),.036,"bronze")
	e.rod(Vector3(8.35,3.16,-15.37),Vector3(10.64,3.16,-15.37),.094,"bronze")
	e.lamp(Vector3(9.49,2.91,-15.22),3.6,.56,Color("#ffe6c8"))
	for x:float in [-9.48,9.49]:
		_bench(e,x,-15.06)
	for x:float in [-21.8,-2.62,16.3]:
		_button_plate(e,x,-15.755)
	# Finish the wide plaster bays with low, shadowed moulding and frame members.
	for j in 6:
		var z := -7.52+j*2.83
		e.box(27.994,.475,z,.070,.78,2.73,"oak")
		e.box(27.951,.48,z,.037,.60,2.48,"walnut")
		e.box(27.918,.48,z,.046,.53,2.39,"oak")
	e.box(27.93,.903,-.45,.14,.088,16.96,"walnut")
	# Framing beneath the older gallery ties the three large rooms together in reverse views.
	for x:float in [12.13,15.48,18.86,22.30,25.69]:
		for z:float in [-24.30,-18.80]:
			e.box(x,4.445,z,3.16,.11,.14,"lime")
	for z:float in [-26.59,-16.43]:
		e.box(18.99,4.15,z,18.30,.115,.22,"marble")
		e.box(18.99,4.235,z,18.30,.055,.28,"lime")
	# Limestone sockets and cable runs finish the walking-scale edges of the garage.
	for x:float in [-31.30,-15.08]:
		for z:float in [-6.0,-2.0,2.0,6.0]:
			e.box(x,.48,z,.042,.65,3.89,"smoke")
			e.box(x,.817,z,.067,.043,3.90,"edge_oil")
		e.box(x,1.18,7.48,.10,.23,.17,"patina")
	e.box(-31.25,2.23,-4.88,.072,1.06,.62,"patina")
	for z:float in [-5.06,-4.80]:
		e.piece("cyl",Vector3(-31.194,2.43,z),Vector3(.176,.046,.176),"ivory_glaze",Vector3(0,0,-PI/2))
		e.rod(Vector3(-31.164,2.425,z),Vector3(-31.163,2.46,z+.047),.012,"iron")
	e.rod(Vector3(-31.23,1.72,-4.87),Vector3(-31.23,.93,-4.87),.049,"metal")


static func _bench(e: Geometry, x: float, z: float) -> void:
	var saved := e.furniture_frame
	e.furniture_frame = Transform3D(Basis.IDENTITY,Vector3(x,0,z))
	for side:int in [-1,1]:
		e.box(side*.95,.26,0,.135,.51,.51,"walnut",true)
		e.box(side*.95,.88,-.25,.085,.77,.1,"oak")
		e.piece("sphere",Vector3(side*.95,1.23,-.25),Vector3(.102,.12,.102),"bronze")
	for i in 5:
		e.box(0,.52,-.217+i*.105,2.17,.071,.085,"oak",i==2)
	for y:float in [.85,1.09]:
		e.box(0,y,-.244,2.08,.087,.063,"walnut")
	for i in 25:
		var shift := (i%2)*.052
		e.rod(Vector3(-.9+i*.074,.88,-.246),Vector3(-.86+i*.074-shift,1.06,-.244),.018,"bronze")
	e.furniture_frame = saved


static func _button_plate(e: Geometry, x: float, z: float) -> void:
	e.box(x,1.12,z,.114,.193,.038,"bronze")
	e.piece("cyl",Vector3(x,1.12,z+.026),Vector3(.056,.026,.056),"ivory_glaze",Vector3(PI/2,0,0))
