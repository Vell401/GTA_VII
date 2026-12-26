extends "res://locations/casa_de_la_garza/scripts/estate_geometry.gd"

const POOL_OUT := Vector3(6.6,0.0,10.6)
const POOL_IN := Vector3(7.7,-4.8,4.0)
const ARCHIVE_OUT := Vector3(25.3,0,6.1)
const ARCHIVE_IN := Vector3(25.3,0,10.0)
const POOL_TRAVEL := 10.1
const SHELF_TRAVEL := 3.9
const ESTATE_LAYER := 1 << 10
# A packed export can instantiate and release this scene without entering a
# tree. Allocate owned nodes only when the house will actually be assembled.
@onready var pool := AnimatableBody3D.new()
@onready var shelf := AnimatableBody3D.new()
var pool_amount := 0.0
var shelf_amount := 0.0
var pool_open := false
var archive_open := false
var visitor: Node3D
var colliders_ready := false
var joinery := preload("res://locations/casa_de_la_garza/scripts/house_joinery.gd").new(self)
@onready var activities := preload("res://locations/casa_de_la_garza/scripts/house_activities.gd").new()
@onready var secrets := preload("res://locations/casa_de_la_garza/scripts/secret_passages.gd").new()
@onready var armory := preload("res://locations/casa_de_la_garza/scripts/wardrobe_room.gd").new()
@onready var glasshouse := preload("res://locations/casa_de_la_garza/scripts/hidden_glasshouse.gd").new()
@onready var bunker := preload("res://locations/casa_de_la_garza/scripts/tidal_bunker.gd").new()
var enclosed_camera: Camera3D
var outside_mask := 0
var gate_lights: Array[OmniLight3D] = []

func _ready() -> void:
	begin()
	secrets.name = "SecretPassages"
	add_child(secrets)
	_ground()
	_residence()
	joinery.floors()
	joinery.carriage_roof()
	_gallery_and_gate()
	preload("res://locations/casa_de_la_garza/scripts/entry_court.gd").build(self)
	preload("res://locations/casa_de_la_garza/scripts/gallery.gd").build(self)
	_court_frontages()
	_curios()
	_garden()
	interior_detail = true
	preload("res://locations/casa_de_la_garza/scripts/bath_suite.gd").build(self,joinery)
	_furnish()
	add_child(armory)
	armory.build(self,secrets)
	_workshop()
	_optics_bench()
	_pigment_station()
	_garage_equipment()
	preload("res://locations/casa_de_la_garza/scripts/workrooms_sundial.gd").park(self)
	preload("res://locations/casa_de_la_garza/scripts/workrooms.gd").build(self)
	glasshouse.build(self,secrets)
	add_child(bunker)
	bunker.build(self,secrets)
	joinery.contact()
	interior_detail = false
	_machinery()
	secrets.register_sound("pool","pool",Vector3(1,-.28,7.6),pool_amount)
	secrets.register_sound("archive","archive",Vector3(21.3,1.1,8.05),shelf_amount)
	finish()
	joinery.lighting()
	activities.name = "VidaDeLaCasa"
	add_child(activities)
	preload("res://locations/casa_de_la_garza/scripts/estate_room_visibility.gd").install(self)
	for visual: VisualInstance3D in find_children("*","VisualInstance3D",true,false):
		# The vanity glass has a dedicated reflection exclusion layer of its own.
		if visual.layers & 1:
			visual.layers |= ESTATE_LAYER
	colliders_ready = true


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if is_instance_valid(enclosed_camera) and enclosed_camera != camera:
		_restore_city_view()
	if camera == null:
		return
	var eye := to_local(camera.global_position)
	glasshouse.listen_at(eye)
	var sealed := not pool_open and is_zero_approx(pool_amount) and eye.y < -.65 and eye.y > -6.15
	sealed = sealed and absf(eye.x) < 27.75 and eye.z > -11.48 and eye.z < 14.49
	if sealed and not is_instance_valid(enclosed_camera):
		enclosed_camera = camera
		outside_mask = camera.cull_mask
		camera.cull_mask = ESTATE_LAYER
	elif not sealed and is_instance_valid(enclosed_camera):
		_restore_city_view()


func _restore_city_view() -> void:
	if is_instance_valid(enclosed_camera):
		enclosed_camera.cull_mask = outside_mask
	enclosed_camera = null


func _exit_tree() -> void:
	_restore_city_view()

func _ground() -> void:
	# Four slabs meet at the edges of the sliding pool. Their upper faces are y=0.
	box(-23.75,-0.18,0,38.5,0.36,74,"sandstone",true)
	box(23.75,-0.18,0,38.5,0.36,74,"sandstone",true)
	box(0,-0.18,-22.5,9,0.36,29,"sandstone",true)
	box(0,-0.18,23,9,0.36,28,"sandstone",true)
	for x: int in [-1,1]:
		for i in 12:
			box(x*4.77,0.018,-7.3+i*1.4,0.35,0.036,1.31,"teal")
		for i in 9:
			box(x*2.85,0.025,13+i*2.6,0.12,0.04,2.4,"tile")
	for end: float in [-8.25,9.25]:
		for i in 12:
			box(-4.15+i*0.75,0.018,end,0.68,0.036,0.35,"teal")

func _roof(x: float, z: float, width: float, depth: float, eave: float) -> void:
	var half := depth/2.0
	var rise := half * 0.30
	var slope := atan2(rise,half)
	var length := Vector2(half,rise).length()
	for sign_z: int in [-1,1]:
		var rot := Vector3(slope*sign_z,0,0)
		box(x,eave+rise/2,z+half*0.5*sign_z,width,0.20,length,"tile",true,rot)
		var count := ceili(width/0.33)
		for j in count:
			var xx := x - width/2 + (j+0.5)*width/count
			rod(Vector3(xx,eave+rise+0.10,z),Vector3(xx,eave+0.10,z+sign_z*half),0.17,["tile_light","tile","tile","tile_dark"][j%4])
		for j in range(1,ceili(half/0.64)):
			var zz := float(j)*0.64
			box(x,eave+rise*(1.0-zz/half)+0.085,z+zz*sign_z,width,0.04,0.05,"tile_dark",false,rot)
		box(x,eave-0.09,z+sign_z*half,width,0.27,0.16,"wood")
	rod(Vector3(x-width/2,eave+rise+0.15,z),Vector3(x+width/2,eave+rise+0.15,z),0.31,"tile_light")
	var gable := "gable_%s" % depth
	if not meshes.has(gable):
		var face := SurfaceTool.new()
		face.begin(Mesh.PRIMITIVE_TRIANGLES)
		for point:Vector3 in [Vector3(0,-0.23,-half),Vector3(0,-0.23,half),Vector3(0,rise+0.01,0)]:
			face.set_normal(Vector3.RIGHT)
			face.add_vertex(point)
		meshes[gable] = face.commit()
	for side:int in [-1,1]:
		piece(gable,Vector3(x+side*(width/2-0.60),eave,z),Vector3.ONE,"lime",Vector3(0,0 if side==1 else PI,0))
		# Interior face closes the gable from the occupied side as well.
		piece(gable,Vector3(x+side*(width/2-0.76),eave,z),Vector3.ONE,"lime",Vector3(0,PI if side==1 else 0,0))

func _wall(x: float,z: float,w: float,d:float,h:=4.35) -> void:
	box(x,h/2,z,w,h,d,"lime",true)
	box(x,0.11,z,w+0.045,0.22,d+0.045,"edge_oil")
	box(x,0.235,z,w+0.075,0.045,d+0.075,"oak")
	box(x,h-0.26,z,w+0.07,0.10,d+0.07,"sandstone")
	box(x,h-0.17,z,w+0.16,0.085,d+0.16,"sandstone")
	box(x,h-0.075,z,w+0.24,0.12,d+0.24,"lime")

func _window(x: float,z: float,w:float) -> void:
	var saved := furniture_frame
	furniture_frame = Transform3D(Basis.IDENTITY, Vector3(0,0,z))
	joinery.casement(x,w,0.96,2.58,0.42)
	furniture_frame = saved

func _facade(x:float,z:float,width:float) -> void:
	# Central walk-through, with two recessed casements.
	var door := 2.8
	var side := (width-door)/2
	for s: int in [-1,1]:
		var xx := x+s*(door+side)*0.5
		var win := side*0.54
		var pier := (side-win)/2
		for k: int in [-1,1]:
			_wall(xx+k*(win+pier)/2,z,pier,0.42)
		box(xx,0.48,z,win,0.96,0.42,"lime",true)
		box(xx,3.47,z,win,1.78,0.42,"lime",true)
		_window(xx,z,win)
	box(x,3.81,z,door,1.09,0.42,"lime",true)
	box(x,3.16,z,door+0.32,0.19,0.63,"wood")

func _residence() -> void:
	# Sala, dining kitchen and guest suite across the north edge of the patio.
	joinery.rooms()
	for x: float in [-19,0,19]:
		_facade(x,-16,19)
		for offset:float in [-7,-3.5,0,3.5,7]:
			box(x+offset,4.35,-21.5,0.26,0.25,11.2,"wood")
		box(x,4.61,-21.5,18.9,0.20,11.3,"linen")
	_roof(0,-21.5,59.5,13,4.64)
	# East wing contains a reading room, a concealed archive, and a narrow loggia.
	_wall(21.3,-9.4,14.4,0.44)
	_wall(21.3,15.4,14.4,0.44)
	_wall(14.3,-7.2,0.45,4.4)
	_wall(14.3,6.9,0.45,17.1)
	box(14.3,3.92,-3.3,0.45,0.86,3.4,"lime",true)
	_wall(16.85,8.05,5.5,0.53)
	_wall(25.80,8.05,5.4,0.53)
	box(21.35,3.76,8.05,3.5,1.19,0.53,"lime",true)
	_roof(21.3,3,15.9,26.8,4.55)
	_mural()
	# Carriage house with open service bay.
	_wall(-23.2,-9.5,16.9,0.5)
	_wall(-29.5,10.6,4.5,0.5)
	_wall(-17.1,10.6,4.9,0.5)
	box(-23.3,3.97,10.6,8.2,0.70,0.55,"wood",true)
	_roof(-23.2,0.5,19,22,4.6)
	label_at("COCHERAS",Vector3(-23.2,3.98,10.91),0.28,"linen")
	for i in 6:
		box(-29.3+i*2.4,3.55,9.9,0.12,0.14,2.1,"wood")
	# Upper dovecote marks the estate in distant views.
	box(-24,6.45,-22,5,3.5,4,"lime",true)
	for x:float in [-25.25,-24,-22.75]:
		box(x,7.36,-19.94,0.57,0.99,0.08,"black")
		box(x,7.96,-19.91,0.72,0.13,0.22,"tile")
	_roof(-24,-22,6.2,5.3,8.4)
	for x:float in [-5.8,25.9]:
		box(x,6.05,-24.3,1.14,3.4,1.18,"lime",true)
		box(x,7.8,-24.3,1.49,0.28,1.56,"tile")

func _gallery_and_gate() -> void:
	for i in 10:
		arch(-25.65+i*5.7,-12.1,5.7,2.10,0.59)
		_spandrel(-25.65+i*5.7,-12.1)
		if i<9:
			box(-22.8+i*5.7,3.54,-11.83,0.30,0.30,0.08,"teal",false,Vector3(0,0,PI/4))
	box(0,4.87,-13.7,58.4,0.19,4.1,"wood",true,Vector3(0.12,0,0))
	for i in 178:
		var x := -29.0+i*0.327
		rod(Vector3(x,5.20,-15.86),Vector3(x,4.70,-11.65),0.18,"tile_light" if i%4==0 else "tile")
	for i in range(-4,5):
		box(i*6.2,4.5,-13.9,0.19,0.25,4.2,"wood")
	# Walled entry court with an open central arch, inset name tiles and lamps.
	var limestone := StandardMaterial3D.new()
	limestone.albedo_color = Color("#d8c6a9")
	limestone.roughness = .83
	Surfaces.triplanar_normal(limestone, Surfaces.PLASTER_NORMAL, .68, .15)
	materials["gate_limestone"] = limestone
	arch(0,30,6.5,2.60,1.12,"gate_limestone")
	for side: int in [-1,1]:
		var x := side*11.75
		box(x,1.12,30,17.4,2.24,0.72,"lime",true)
		box(x,2.25,30,17.7,0.17,1.06,"tile")
		box(side*20.55,1.45,30,1.0,2.9,1.02,"ochre",true)
		box(side*20.55,3.0,30,1.27,0.2,1.23,"tile")
		_sconce(Vector3(side*3.51,2.35,30.49))
		for k in 6:
			box(side*(5.2+k*2.35),1.81,30.38,0.42,0.42,0.06,"teal",false,Vector3(0,0,PI/4))
	box(6.8,1.1,30.41,5.1,0.72,0.10,"cobalt")
	label_at("CASA   DE   LA   GARZA",Vector3(6.8,1.10,30.48),0.37,"linen")
	for side: int in [-1,1]:
		box(side*40,1.08,-1.7,0.6,2.16,62,"lime",true)
		box(side*40,2.20,-1.7,0.85,0.14,62,"tile")
	for wall: Vector3 in [Vector3(-40.25,-18.34,-32.60),Vector3(-9.26,40.25,-32.60),Vector3(-18.34,-9.26,-37.25)]:
		var span := Vector2(wall.x,wall.y)
		var z := wall.z
		box((span.x+span.y)*.5,1.13,z,span.y-span.x,2.26,.60,"lime",true)
		box((span.x+span.y)*.5,2.29,z,span.y-span.x+.09,.15,.88,"tile")
	for x: float in [-18.34,-9.26]:
		box(x,1.13,-34.925,.58,2.26,4.65,"lime",true)
		box(x,2.29,-34.925,.84,.15,4.65,"tile")

func _sconce(p: Vector3) -> void:
	if not materials.has("gate_glass"):
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color("#dcb789")
		glass.roughness = .31
		glass.emission = Color("#ffa955")
		glass.emission_energy_multiplier = 1.15
		materials["gate_glass"] = glass
	box(p.x,p.y,p.z,0.36,0.60,0.30,"iron")
	box(p.x,p.y,p.z+0.15,0.24,0.44,0.15,"gate_glass")
	for side in [-1,1]:
		box(p.x + side * .096,p.y,p.z+.24,.018,.46,.022,"iron")
	box(p.x,p.y-.04,p.z+.24,.24,.026,.023,"iron")
	box(p.x,p.y+0.32,p.z+0.08,0.46,0.13,0.51,"gold")
	box(p.x,p.y-0.31,p.z+0.08,0.35,0.10,0.43,"gold")
	for depth: float in [.76, -1.31]:
		var lamp := OmniLight3D.new()
		lamp.position = p + Vector3(0, -.17, depth)
		lamp.light_color = Color("#ffc18a")
		lamp.light_energy = 2.65 if depth > 0 else 1.35
		lamp.omni_range = 7.5 if depth > 0 else 5.8
		lamp.light_specular = .45
		lamp.light_cull_mask = ENTRY_LAYER
		lamp.hide()
		add_child(lamp)
		gate_lights.append(lamp)


func set_evening(evening: bool) -> void:
	var glass := materials["gate_glass"] as StandardMaterial3D
	glass.emission_enabled = evening
	for lamp in gate_lights:
		lamp.visible = evening

func _rug(x:float,z:float,w:float,d:float) -> void:
	box(x,0.03,z,w,0.04,d,"wine")
	box(x,0.058,z,w-0.24,0.026,d-0.24,"paper")
	box(x,0.083,z,w-0.49,0.025,d-0.49,"teal")
	for j in 7:
		box(x+(j-3)*w*0.11,0.102,z,0.47,0.015,0.47,"paper",false,Vector3(0,PI/4,0))
func _garden() -> void:
	for s: int in [-1,1]:
		for j in 3:
			var x := s*(10.0+j*8.6)
			var z := 22.7+sin(j*3.5)*1.5
			box(x,0.19,z,6.6,0.38,4.0,"brick",true)
			box(x,0.39,z,6.15,0.09,3.55,"earth")
			_tree(x,z,0.45,0.84+0.12*j)
			for k in 6:
				_plant(x-2.6+k,0.43,z+1.23,0.6,k%2==0)
		for j in 4:
			_pot(-38.62 if s<0 and j==0 else s*36.2,0,-23.0+j*12.3,1.3,j%2==0)
	for i in 7:
		_pot(-25.65+i*8.55,0,-13.1,0.69,i%3==0)
	for i in 3:
		_lounger(8.15,-7+i*4.3)
	for j in 2:
		var x := -7.3-j*3.7
		_table(x,0,13.8,2.1,1.05,0.84)
		_chair(x-0.7,0,15.2,0.0)
		_chair(x+0.7,0,15.2,0.0)
	# Pergola at the west side of the court, woven with bougainvillea.
	for x:float in [-13.1,-5.7]:
		for z:float in [11.8,17.4]:
			box(x,1.75,z,0.22,3.5,0.22,"wood",true)
		box(x,3.60,14.6,0.26,0.30,6.6,"wood")
	for j in 14:
		box(-9.4,3.80,11.50+j*0.49,8.35,0.19,0.18,"wood")
		if j%2==0:
			piece("sphere",Vector3(-12.9+sin(j)*0.45,3.95,11.5+j*0.5),Vector3(1.7,0.68,1.4),"leaf")
			piece("sphere",Vector3(-13.35,3.68,11.63+j*0.5),Vector3(0.7,0.58,0.86),"bloom")

func _tree(x:float,z:float,y:float,s:float) -> void:
	var saved := furniture_frame
	var tree_scale := Vector3(1.48,1.34,1.46)*s
	var bearing := Basis(Vector3.UP,x*.265+z*.051).scaled_local(tree_scale)
	furniture_frame = Transform3D(bearing,Vector3(x,y,z))
	_patio_citrus(Vector3.ZERO,abs(roundi(x*73+z*109))+319)
	furniture_frame = saved

func _plant(x:float,y:float,z:float,s:float,flowers:bool) -> void:
	if not meshes.has("agave_blade"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := [Vector3(0,0,0),Vector3(-0.15,0.24,0.08),Vector3(0.15,0.24,0.08),Vector3(-0.12,0.53,0.18),Vector3(0.12,0.53,0.18),Vector3(0,0.82,0.42),Vector3(0,0.30,0.14),Vector3(0,0.54,0.24)]
		for tri:Array in [[0,2,6],[0,6,1],[1,6,7],[1,7,3],[6,2,4],[6,4,7],[3,7,5],[7,4,5]]:
			for k:int in tri:
				st.add_vertex(pts[k])
			for i in [2,1,0]:
				st.add_vertex(pts[tri[i]])
		st.generate_normals()
		meshes["agave_blade"]=st.commit()
	for i in 18:
		var az := i*2.400
		var inner := i>=11
		var tilt := 0.06 if inner else 0.39+0.12*cos(i*2.1)
		var blade_size := s*(0.78 if inner else 1.01+sin(i)*0.11)
		piece("agave_blade",Vector3(x,y,z),Vector3.ONE*blade_size,"sage" if i%4==0 else "leaf",Vector3(tilt,az,0))
	if flowers:
		for i in 3:
			var az := i*2.4
			var foot := Vector3(x,y,z)
			var tip := foot+Vector3(cos(az)*0.28,1.00+0.21*sin(i),sin(az)*0.28)*s
			rod(foot,tip,0.027*s,"olive")
			for j in 9:
				var a := j*2.40
				var p := tip+Vector3(cos(a)*0.085,j*0.022-0.09,sin(a)*0.085)*s
				piece("sphere",p,Vector3(0.105,0.065,0.10)*s,"bloom" if j%3 else "wine")

func _pot(x:float,y:float,z:float,s:float,flowers:bool) -> void:
	piece("pot",Vector3(x,y+s*0.48,z),Vector3(s,s*0.92,s),"tile")
	piece("cyl",Vector3(x,y+s*0.89,z),Vector3(s*1.07,s*0.15,s*1.07),"cobalt")
	_plant(x,y+s*0.91,z,s*1.18,flowers)

func _table(x:float,y:float,z:float,w:float,d:float,h:float) -> void:
	box(x,y+h,z,w,0.13,d,"wood",true)
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			box(x+sx*(w/2-0.16),y+h/2,z+sz*(d/2-0.15),0.14,h,0.14,"walnut")

func _chair(x:float,y:float,z:float,face:float) -> void:
	var side := 1.0 if face==0.0 else -1.0
	box(x,y+0.48,z,0.78,0.19,0.86,"teal",true)
	box(x,y+0.82,z+side*0.37,0.81,0.77,0.16,"wood",true)
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			box(x+sx*0.29,y+0.22,z+sz*0.29,0.095,0.44,0.095,"wood")

func _lounger(x:float,z:float) -> void:
	box(x,0.28,z,1.23,0.30,2.76,"wood",true)
	box(x,0.50,z+0.32,1.14,0.17,1.88,"linen")
	box(x,0.83,z-0.87,1.14,0.16,1.27,"sage",false,Vector3(0.64,0,0))
	for dx:float in [-0.36,0.36]:
		box(x+dx,0.60,z+0.32,0.08,0.02,1.82,"teal")

func _books(x:float,y:float,z:float,w:float) -> void:
	var palette := ["sage","paper","wine","cobalt","ochre","marine"]
	for row in 4:
		box(x,y+row*0.60+0.12,z,w,0.11,0.54,"wood")
		for j in floori(w/0.24)-1:
			var h := 0.26+0.18*absf(sin(j*2.13+row))
			var xx := x-w/2+0.23+j*0.24
			box(xx,y+row*0.60+0.18+h/2,z,0.18,h,0.36,palette[(row*3+j)%6])
			box(xx,y+row*0.60+0.22,z+0.184,0.14,0.038,0.014,"gold")

func _furnish() -> void:
	preload("res://locations/casa_de_la_garza/scripts/domestic_rooms.gd").build(self)
	# Library and materials archive.
	_rug(21,0.2,8,7)
	_table(23,0,-3.6,4.2,2.1,0.86)
	_chair(23,0,-5.2,PI)
	_books(21.3,0,-8.95,10.8)
	for x:float in [16.4,26.35]:
		_books(x,0,7.53,3.3)
	for x:float in [16.6,21.2,25.9]:
		box(x,0.87,14.36,3.3,1.74,1.03,"wood",true)
		for j in 4:
			box(x,0.27+j*0.39,13.82,3.10,0.33,0.10,"sage")
			box(x,0.29+j*0.39,13.73,0.42,0.065,0.09,"gold")
	_table(17.2,0,11.4,2.7,1.5,0.9)
	box(17.2,1.0,11.4,1.86,0.05,1.03,"paper")
	lamp(Vector3(21,3.0,2),10,1.3,Color("#ffdc99"))
	lamp(Vector3(21,2.8,12),8,1.1,Color("#ffdeae"))
	# Garage workbench, toolboard, lift, and an unfinished cedar launch on its cradle.
	_table(-23,0,-8.4,12.4,1.4,0.98)
	box(-23,2.0,-9.19,8.6,1.56,0.12,"teal")
	var launch_center := Vector3(-27,0,0.7)
	var angled := Basis(Vector3.UP,deg_to_rad(-30.0))
	furniture_frame = Transform3D(angled,launch_center-angled*launch_center)
	for z:float in [-1.6,2.8]:
		box(-27,0.17,z,2.72,0.29,0.50,"walnut",true)
		box(-27,0.34,z,0.33,0.31,0.43,"wood")
		for side:int in [-1,1]:
			box(-27+side*0.82,0.44,z,0.27,0.67,0.34,"wood",false,Vector3(0,0,-side*0.49))
			box(-27+side*0.66,0.72,z,0.39,0.13,0.41,"black",false,Vector3(0,0,side*0.42))
	furniture_frame.origin.y -= 0.21
	preload("res://locations/casa_de_la_garza/scripts/workrooms.gd").build_launch(self)
	shape_on(masonry,Vector3(2.2,1.42,6),Vector3(-27,0.92,0.7))
	furniture_frame = Transform3D.IDENTITY
func _workshop() -> void:
	var floor_y := -4.8
	box(0,-5.04,1.5,25.9,0.48,26.9,"slate",true)
	for sx:int in [-1,1]:
		var center := 5.75 if sx>0 else 8.95
		var width := 2.50 if sx>0 else 2.46
		var head := floor_y+(2.69 if sx>0 else 2.64)
		for span: Vector2 in [Vector2(-11.95,center-width/2),Vector2(center+width/2,14.95)]:
			var z := (span.x+span.y)*.5
			box(sx*12.7,-2.42,z,.5,4.88,span.y-span.x,"slate",true)
			box(sx*12.43,-4.73,z,.067,.18,span.y-span.x,"iron")
			box(sx*12.37,-3.67,z,.16,.18,span.y-span.x,"gold")
		box(sx*12.7,(head+.02)*.5,center,.5,.02-head,width,"slate",true)
	for z:float in [-11.74,14.74]:
		box(0,-2.42,z,25.5,4.88,0.44,"slate",true)
		box(0,-4.73,z+(.22 if z<0 else -.22),24.94,.18,.069,"iron")
		box(0,-3.56,z+(0.24 if z<0 else -0.24),25.1,0.22,0.10,"teal")
	# Walking surface is one inclined slab. Painted nosings mark the descent without vertical risers.
	var slope := -atan2(4.80,12.0)
	var incline := Vector3(0, -2.40-0.13*cos(slope), 3.0-0.13*sin(slope))
	box(incline.x,incline.y,incline.z,3.8,0.26,Vector2(12,4.8).length(),"sandstone",true,Vector3(slope,0,0))
	for j in 23:
		var z := -2.82+j*0.52
		var y := (z-9.0)*0.4+0.016
		box(0,y,z,3.73,0.027,0.06,"ochre",false,Vector3(slope,0,0))
	for sx:int in [-1,1]:
		# Rails follow only the portion with enough clearance under the moving pool.
		var a := Vector3(sx*1.85,-3.90,-3)
		var b := Vector3(sx*1.85,-0.83,4.68)
		rod(a,b,0.075,"gold")
		for i in 6:
			var p := a.lerp(b,float(i)/5)
			rod(p-Vector3.UP*0.89,p,0.062,"iron")
	# Frames around the hatch keep visitors on the central ramp at its high end.
	for sx:int in [-1,1]:
		box(sx*3.2,-0.16,3.0,2.60,0.28,12,"iron",true)
		box(sx*3.2,-0.16,-5.5,2.60,0.28,5.0,"iron",true)
		for j in 10:
			box(sx*3.2,0.002,-6.8+j*1.53,2.46,0.02,0.05,"gold")
	# Fall protection on three sides is beneath the sliding lid. The entry is at +Z.
	for sx:int in [-1,1]:
		box(sx*1.96,-0.76,0.4,0.13,1.22,17.1,"iron",true)
	box(0,-0.75,-7.85,3.90,1.26,0.18,"iron",true)
	# Fictitious restoration studio: map light table, ceramic conservation and film archive.
	for x:float in [-11.4,10.6]:
		_table(x,floor_y,-3.4,2.4,7.8,0.98)
	_side_benches()
	for x:float in [-7.3,1.2,8.4]:
		box(x,-4.32,-10.65,5.7,0.96,1.24,"marine",true)
		box(x,-3.77,-10.65,5.82,0.16,1.32,"metal")
		for k in 5:
			box(x-2.23+k*1.10,-4.29,-9.99,0.94,0.78,0.06,"sage")
			box(x-2.23+k*1.10,-4.13,-9.94,0.30,0.08,0.07,"gold")
	_table(-7.3,floor_y,5.6,4.0,2.2,0.98)
	box(-7.3,-3.72,5.6,3.65,0.11,1.9,"light")
	box(-7.3,-3.64,5.6,2.78,0.031,1.27,"paper",false,Vector3(0,0.11,0))
	for k in 6:
		box(-8.2+k*0.33,-3.61,5.5+sin(k)*0.23,0.25,0.025,0.07,"teal")
	for x:float in [-8.7,8.7]:
		for z:float in [-7.4,3.9,11.8]:
			box(x,-0.46,z,3.85,0.12,0.35,"iron")
			box(x,-0.56,z,3.55,0.09,0.22,"light")
			lamp(Vector3(x,-1.05,z),9.2,1.4,Color("#ffe6bd"))
	for x:float in [-11.9,-11.6]:
		rod(Vector3(x,-1.2,-10.8),Vector3(x,-1.2,13.7),0.14,"gold")

func _moving_piece(body: AnimatableBody3D, p: Vector3, size: Vector3, mat: Material) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = meshes["box"]
	visual.scale = size
	visual.position = p
	visual.material_override = mat
	if size[size.max_axis_index()] < 1.0:
		visual.visibility_range_end = 85.0
	body.add_child(visual)

func _machinery() -> void:
	pool.name = "SlidingPool"
	shelf.name = "ArchiveBookcase"
	for body in [pool,shelf]:
		# Explicit physics-step transforms avoid queued interpolation when returning to the district.
		body.sync_to_physics = false
		add_child(body)
	var water := ShaderMaterial.new()
	water.shader = preload("res://locations/casa_de_la_garza/scripts/pool_water.gdshader")
	_moving_piece(pool,Vector3(0,0.08,0.5),Vector3(9.0,0.13,17.0),materials["teal"])
	var ceramic := ShaderMaterial.new()
	ceramic.shader = preload("res://locations/casa_de_la_garza/scripts/pool_tile.gdshader")
	_moving_piece(pool,Vector3(0,0.148,0.5),Vector3(8.74,0.009,16.75),ceramic)
	_moving_piece(pool,Vector3(0,0.163,0.5),Vector3(8.63,0.038,16.63),water)
	shape_on(pool,Vector3(9.0,0.18,17.0),Vector3(0,0.09,0.5))
	for sign_x:int in [-1,1]:
		_moving_piece(pool,Vector3(sign_x*4.44,0.19,0.5),Vector3(0.12,0.08,17.0),materials["sandstone"])
	for end:float in [-7.94,8.94]:
		_moving_piece(pool,Vector3(0,0.19,end),Vector3(8.81,0.08,0.12),materials["sandstone"])
	for z:float in [-8.16,9.16]:
		box(-5.1,0.028,z,19.5,0.055,0.09,"metal")
	_moving_piece(shelf,Vector3(0,1.47,0),Vector3(3.72,2.94,0.50),materials["wood"])
	shape_on(shelf,Vector3(3.72,2.94,0.70),Vector3(0,1.47,0))
	for row in 5:
		var y := 0.12+row*0.54
		_moving_piece(shelf,Vector3(0,y,0.03),Vector3(3.79,0.10,0.68),materials["walnut"])
		for j in 13:
			var h := 0.26+absf(sin(row*6+j))*0.16
			_moving_piece(shelf,Vector3(-1.55+j*0.247,y+0.06+h/2,-0.25),Vector3(0.19,h,0.14),materials[["wine","teal","linen","ochre","marine"][(j+row*2)%5]])
	for p:Vector3 in [POOL_OUT,POOL_IN,ARCHIVE_OUT,ARCHIVE_IN]:
		var inner := p==POOL_IN or p==ARCHIVE_IN
		box(p.x,p.y+0.57,p.z,0.43,1.14,0.41,"marine",true)
		box(p.x,p.y+1.16,p.z,0.48,0.10,0.46,"gold")
		box(p.x,p.y+1.229,p.z,0.19,0.06,0.19,"signal")
		label_at("RETORNO" if inner else ("GARZA" if p==POOL_OUT else "ÍNDICE"),p+Vector3(0,0.93,0.215),0.067,"linen")
	var state: Dictionary = get_tree().get_meta("casa_garza_mechanisms",{})
	pool_open = state.get("pool",false)
	archive_open = state.get("archive",false)
	pool_amount = float(pool_open)
	shelf_amount = float(archive_open)
	_pose()

func _pose() -> void:
	pool.position = Vector3(-POOL_TRAVEL*smoothstep(0.0,1.0,pool_amount),0,0)
	shelf.position = Vector3(21.35+SHELF_TRAVEL*smoothstep(0.0,1.0,shelf_amount),0,7.49)

func _blocked(p:Vector3, is_pool:bool) -> bool:
	if is_pool:
		return p.x > -15.1 and p.x < 5.05 and p.z > -8.63 and p.z < 9.63 and p.y > -2.42 and p.y < 0.75
	return p.x > 18.94 and p.x < 27.68 and p.z > 6.56 and p.z < 8.44 and p.y > -1.84 and p.y < 3.0

func _physics_process(dt:float) -> void:
	if not colliders_ready:
		return
	var moving_pool := pool_amount != float(pool_open)
	var moving_shelf := shelf_amount != float(archive_open)
	if not moving_pool and not moving_shelf:
		return
	var has_visitor := is_instance_valid(visitor)
	var p := to_local(visitor.global_position) if has_visitor else Vector3.INF
	if moving_pool and not _blocked(p,true):
		pool_amount = move_toward(pool_amount,float(pool_open),dt*0.32)
	if moving_shelf and not _blocked(p,false):
		shelf_amount = move_toward(shelf_amount,float(archive_open),dt*0.66)
	if moving_pool:
		secrets.track_sound("pool",pool_amount)
	if moving_shelf:
		secrets.track_sound("archive",shelf_amount)
	_pose()

func _control(p:Vector3) -> int:
	for pair in [[POOL_OUT,0],[POOL_IN,0],[ARCHIVE_OUT,1],[ARCHIVE_IN,1]]:
		var v:Vector3 = p-pair[0]
		if absf(v.y)<1.32 and Vector2(v.x,v.z).length()<=2.75:
			# Distinguish the two archive switches through the dividing wall.
			if pair[0]==ARCHIVE_IN and p.z<8.30:
				continue
			if pair[0]==ARCHIVE_OUT and p.z>7.72:
				continue
			return pair[1]
	return -1

func interaction_hint(player:Node3D) -> String:
	visitor = player
	secrets.visitor = player
	var p := to_local(player.global_position)
	var control := _control(p)
	if control<0:
		var hint := secrets.hint(p)
		return activities.hint(p) if hint.is_empty() else hint
	if _blocked(p,control==0):
		return "Отойдите от направляющей"
	if control==0:
		return "E · Закрыть бассейн" if pool_open else "E · Сдвинуть бассейн"
	return "E · Закрыть архив" if archive_open else "E · Открыть потайной архив"

func interact(player:Node3D) -> bool:
	visitor = player
	secrets.visitor = player
	var p := to_local(player.global_position)
	var control := _control(p)
	if control<0:
		return secrets.use(p) or activities.use(p)
	if _blocked(p,control==0):
		return true
	if control==0:
		pool_open = not pool_open
		secrets.click("pool",pool_open)
	else:
		archive_open = not archive_open
		secrets.click("archive",archive_open)
	get_tree().set_meta("casa_garza_mechanisms",{"pool":pool_open,"archive":archive_open})
	return true

func report() -> Dictionary:
	return {
		"name":"Casa de la Garza", "rooms": ["guest_suite","bath_suite","kitchen","sala","library","archive","carriage_house","restoration_studio","private_armory","glasshouse","tidal_bunker"],
		"pool_open":pool_open,"archive_open":archive_open,"pool_fraction":pool_amount,"archive_fraction":shelf_amount,
		"pool_controls":[to_global(POOL_OUT),to_global(POOL_IN)], "archive_controls":[to_global(ARCHIVE_OUT),to_global(ARCHIVE_IN)],
		"ramp_top":to_global(Vector3(0,0,9)),"ramp_bottom":to_global(Vector3(0,-4.8,-3)),
		"gate":to_global(Vector3(0,0,30)),"fixed_colliders":fixed_shapes,
		"views":{
			"gate":[to_global(Vector3(1.2,1.65,40.5)),to_global(Vector3(2.65,2.12,28.6))],
			"courtyard":[to_global(Vector3(10,2.05,15.5)),to_global(Vector3(-4,2.45,-14))],
			"sala":[to_global(Vector3(18,1.65,-17.4)),to_global(Vector3(20,1.85,-25.5))],
			"studio":[to_global(Vector3(-3,-3.15,-3.5)),to_global(Vector3(0,-2.5,-11))],
			"archive":[to_global(Vector3(21.1,1.65,9.3)),to_global(Vector3(17,1.3,14))]
		}
	}


func _mural() -> void:
	var center := Vector3(14.03,2.13,3.8)
	box(center.x,center.y,center.z,0.22,3.58,5.25,"ochre")
	box(center.x-0.13,center.y,center.z,0.09,3.36,5.02,"cobalt")
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://locations/casa_de_la_garza/art/casa-garza-mural.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 0.53
	var panel := MeshInstance3D.new()
	var canvas := QuadMesh.new()
	canvas.size = Vector2(4.80,3.20)
	panel.mesh = canvas
	panel.material_override = mat
	panel.rotation.y = -PI/2
	panel.position = center-Vector3(0.19,0,0)
	panel.name = "AzulejoDeLaGarza"
	add_child(panel)
	for i in 15:
		box(center.x-0.197,center.y,center.z-2.10+i*0.30,0.007,3.19,0.006,"sandstone")
	for i in 9:
		box(center.x-0.197,center.y-1.28+i*0.32,center.z,0.007,0.006,4.79,"sandstone")
	for z:float in [1.50,6.10]:
		rod(Vector3(14.0,4.03,z),Vector3(13.45,4.03,z),0.065,"gold")
		box(13.46,3.96,z,0.17,0.15,0.37,"gold")
	lamp(Vector3(12.9,3.75,3.8),6.2,0.64,Color("#fff0cf"))

## Raised shutters and awnings break up the carriage-house elevation seen across the pool.
func _court_frontages() -> void:
	for z:float in [-6.6,-1.7,3.2,8.0]:
		var x := -14.52
		for side:int in [-1,1]:
			box(x+0.17,2.39,z+side*1.36,0.17,1.99,0.68,"teal")
			for j in 9:
				box(x+0.28,1.60+j*0.19,z+side*1.36,0.08,0.068,0.55,"sage",false,Vector3(0,0,-0.23))
		box(x+0.20,1.27,z,0.58,0.16,2.57,"tile")
		box(x+0.24,3.63,z,0.89,0.16,2.78,"wood",false,Vector3(0,0,-0.16))
		for j in 5:
			piece("sphere",Vector3(x+0.32,1.49,z-0.87+j*0.43),Vector3(0.47,0.35,0.54),"leaf")
			piece("sphere",Vector3(x+0.51,1.54,z-0.89+j*0.43),Vector3(0.21,0.28,0.30),"bloom")
	for j in 11:
		box(-14.53,4.16,-8.6+j*1.80,0.11,0.24,0.24,"cobalt",false,Vector3(PI/4,0,0))
	# A lower ceiling over the stacks supports reading lights and shelters the private room.
	box(21.3,4.51,3.0,13.8,0.17,24.5,"linen")
	for z:float in [-6.8,-1.9,3.1,7.8,12.9]:
		box(21.3,4.32,z,13.9,0.24,0.27,"wood")
	for z:float in [-3.6,3.5,11.45]:
		rod(Vector3(21.3,4.4,z),Vector3(21.3,3.37,z),0.045,"iron")
		piece("pot",Vector3(21.3,3.25,z),Vector3(0.87,0.32,0.87),"gold",Vector3(PI,0,0))
		piece("cyl",Vector3(21.3,3.11,z),Vector3(0.67,0.055,0.67),"light")
	# Show the archive's purpose at eye level: collection folios, plates and three labelled series.
	for i in 3:
		var x := 16.65+i*4.62
		box(x,2.66,15.10,3.14,1.44,0.11,"walnut")
		box(x,2.66,15.01,2.95,1.28,0.08,"paper")
		for j in 3:
			var xx := x-.88+j*0.87
			piece("cyl",Vector3(xx,2.71,14.95),Vector3(0.44,0.043,0.44),"cobalt" if i%2 else "teal",Vector3(PI/2,0,0))
			box(xx,2.28,14.95,0.58,0.054,0.04,"wood")
		label_at(["CARTAS","LÁMINAS","NEGATIVOS"][i],Vector3(x,1.335,13.72),0.085,"linen",PI)
		for j in 4:
			box(x-0.92+j*0.64,1.91,14.4,0.51,0.30,0.74,"wine" if (j+i)%2==0 else "marine")
	# Finished underside of the patio and ribbed ceiling above the well-lit restoration benches.
	for s:int in [-1,1]:
		box(s*8.6,-0.39,1.5,8.0,0.08,26.2,"marine")
		for k in 6:
			box(s*8.6,-0.47,-9.5+k*4.1,7.9,0.15,0.15,"metal")
	for z:float in [-9.95,11.9]:
		box(0,-0.39,z,9.0,0.08,3.8,"marine")

func _spandrel(x:float,z:float) -> void:
	var key := "gallery_spandrel"
	if not meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 15:
			var a := PI*j/15.0
			var b := PI*(j+1)/15.0
			var rr := 2.83
			var yl := minf(4.71,2.10+sin(b)*rr)
			var yr := minf(4.71,2.10+sin(a)*rr)
			if yl==yr and yl>=4.71:
				continue
			for sign_z:int in [-1,1]:
				var side := 0.25*sign_z
				var pts := [Vector3(cos(a)*rr,yr,side),Vector3(cos(b)*rr,yl,side),Vector3(cos(b)*rr,4.71,side),Vector3(cos(a)*rr,4.71,side)]
				for k in ([0,1,2,0,2,3] if sign_z==1 else [0,2,1,0,3,2]):
					st.set_normal(Vector3(0,0,sign_z))
					st.add_vertex(pts[k])
		meshes[key]=st.commit()
	piece(key,Vector3(x,0,z),Vector3.ONE,"lime")
	box(x,4.75,z,5.72,0.16,0.64,"ochre")

func _curios() -> void:
	# Hand-drawn coastline and a family surveyor's compass on the roll-out archive table.
	for j in 13:
		var x := 16.49+j*0.107
		box(x,1.035,11.4+sin(j*0.56)*0.20,0.16,0.01,0.027,"cobalt",false,Vector3(0,-0.46*cos(j*0.56),0))
	for dz:float in [-0.38,0.38]:
		rod(Vector3(16.27,1.09,11.4+dz),Vector3(17.96,1.09,11.4+dz),0.115,"paper")
	piece("cyl",Vector3(17.91,1.085,11.56),Vector3(0.27,0.08,0.27),"gold")
	box(17.91,1.13,11.56,0.20,0.017,0.045,"marine",false,Vector3(0,-0.68,0))
	for j in 3:
		rod(Vector3(16.55+j*0.29,1.02,10.8),Vector3(16.82+j*0.29,1.38,11.75),0.15,"tile" if j==1 else "wood")
	box(25.0,2.32,14.46,1.45,0.14,0.85,"wood")
	piece("pot",Vector3(25.0,2.63,14.46),Vector3(0.52,0.53,0.52),"teal")
	piece("cyl",Vector3(25.0,2.93,14.46),Vector3(0.58,0.09,0.58),"gold")
	lamp(Vector3(17.0,2.65,11.33),3.85,0.92,Color("#ffe0a6"))
	# Citrus and tall ceramic planters shade the loungers, beyond the pool's swept area.
	box(10.11,0.20,-2.9,1.95,0.4,4.40,"ochre",true)
	box(10.11,0.42,-2.9,1.78,0.05,4.18,"earth")
	_patio_citrus(Vector3(10.11,0.42,-3.45))
	_plant(10.17,0.46,-1.54,0.85,true)
	_pot(10.45,0,4.6,1.05,false)




func _optics_bench() -> void:
	# Two film reels and a brass optical head give the conservation bench a readable silhouette.
	var machine := Vector3(-5.4,-3.69,-10.52)
	box(machine.x,machine.y+0.12,machine.z,1.52,0.22,0.85,"wood")
	box(machine.x,machine.y+0.52,machine.z,0.89,0.70,0.51,"teal")
	for side:int in [-1,1]:
		var reel := machine+Vector3(side*0.49,1.12,0)
		rod(machine+Vector3(0,0.65,0),reel,0.11,"gold")
		piece("cyl",reel,Vector3(0.75,0.12,0.75),"metal",Vector3(PI/2,0,0))
		piece("cyl",reel+Vector3(0,0,0.075),Vector3(0.17,0.055,0.17),"gold",Vector3(PI/2,0,0))
		for i in 5:
			var a := i*TAU/5.0
			piece("cyl",reel+Vector3(cos(a)*0.23,sin(a)*0.23,0.067),Vector3(0.16,0.018,0.16),"slate",Vector3(PI/2,0,0))
	rod(machine+Vector3(0.39,0.57,0),machine+Vector3(0.97,0.57,0),0.29,"gold")
	for j in 3:
		var x := 0.30+j*0.82
		piece("pot",Vector3(x,-3.47,-10.70),Vector3(0.54,0.54+j*0.08,0.54),"tile" if j%2==0 else "teal")
		piece("cyl",Vector3(x,-3.19+j*0.04,-10.70),Vector3(0.63,0.065,0.63),"gold")
	box(-7.35,-1.69,-11.45,3.8,1.65,0.09,"gold")
	box(-7.35,-1.69,-11.39,3.64,1.51,0.04,"teal")
	for j in 19:
		var p := Vector3(-9.0+j*0.17,-1.64+sin(j*0.54)*0.31,-11.357)
		box(p.x,p.y,p.z,0.23,0.036,0.018,"paper",false,Vector3(0,0,0.69*cos(j*0.54)))
	for j in 4:
		box(-8.14,-2.06+j*0.08,-11.36,1.33-j*0.22,0.030,0.018,"paper")
	lamp(Vector3(-5.35,-2.10,-9.6),4.8,1.08,Color("#ffdea8"))

func _pigment_station() -> void:
	var p := Vector3(6.48,-3.69,-10.5)
	var scale_instrument := Basis.IDENTITY.scaled(Vector3.ONE*0.73)
	furniture_frame = Transform3D(scale_instrument,p-scale_instrument*p)
	box(p.x,p.y+0.07,p.z,1.06,0.12,0.76,"linen")
	rod(p+Vector3(-0.31,0.12,-0.23),p+Vector3(-0.31,0.99,-0.23),0.14,"metal")
	rod(p+Vector3(-0.31,0.88,-0.23),p+Vector3(0.10,1.03,-0.02),0.23,"linen")
	rod(p+Vector3(0.10,0.56,-0.02),p+Vector3(0.10,1.07,-0.02),0.23,"iron")
	box(p.x+0.09,p.y+0.35,p.z,0.63,0.065,0.48,"slate")
	box(p.x+0.08,p.y+0.40,p.z,0.28,0.035,0.15,"signal")
	for side:int in [-1,1]:
		var eyepiece := p+Vector3(0.10+side*0.097,1.27,0.14)
		rod(p+Vector3(0.10+side*0.06,1.00,-0.01),eyepiece,0.105,"metal")
		rod(eyepiece,eyepiece+Vector3(0,0.048,0.036),0.15,"black")
		piece("cyl",p+Vector3(-0.31+side*0.14,0.61,-0.23),Vector3(0.21,0.14,0.21),"black",Vector3(0,0,PI/2))
	for j in 3:
		rod(p+Vector3(0.10,0.63,-0.02),p+Vector3(0.10+(j-1)*0.091,0.48,0.03),0.069,"gold")
	furniture_frame = Transform3D.IDENTITY
	# Sealed catalogue samples, handwritten labels, specimen tray and an articulated inspection light.
	for j in 5:
		var x := 8.18+j*0.55
		var h := 0.53+0.13*sin(j*3.2)
		piece("cyl",Vector3(x,-3.69+h*0.5,-10.63),Vector3(0.32,h,0.32),"teal" if j%2==0 else "tile")
		piece("cyl",Vector3(x,-3.66+h,-10.63),Vector3(0.21,0.11,0.21),"walnut")
		box(x,-3.45,-10.465,0.22,0.16,0.018,"paper")
		box(x,-3.44,-10.451,0.16,0.021,0.012,"slate")
	box(7.46,-3.66,-10.29,0.88,0.09,0.48,"wood")
	for j in 4:
		piece("pot",Vector3(7.15+j*0.21,-3.55,-10.29),Vector3(0.15,0.16,0.15),["wine","teal","ochre","cobalt"][j])
	rod(Vector3(5.77,-3.68,-10.60),Vector3(5.62,-2.8,-10.77),0.061,"gold")
	rod(Vector3(5.62,-2.8,-10.77),Vector3(6.12,-2.52,-10.45),0.061,"gold")
	piece("pot",Vector3(6.18,-2.55,-10.45),Vector3(0.43,0.23,0.43),"ochre",Vector3(PI,0,-0.3))
	piece("cyl",Vector3(6.20,-2.66,-10.45),Vector3(0.31,0.026,0.31),"light")
	box(8.33,-1.53,-11.44,4.14,1.44,0.10,"wood")
	box(8.33,-1.53,-11.38,4.01,1.30,0.04,"paper")
	label_at("PIGMENTOS  /  LÁMINA 07",Vector3(8.33,-1.11,-11.345),0.14,"marine")
	for j in 7:
		var xx := 6.84+j*0.49
		for row in 2:
			box(xx,-1.46-row*0.32,-11.342,0.37,0.26,0.019,["ochre","tile","wine","cobalt","marine","teal","sage"][(j+row)%7])
	lamp(Vector3(6.26,-2.40,-9.68),4.15,0.96,Color("#fff0cf"))

func _garage_equipment() -> void:
	# A boatyard drawing and inspection marks tie the boat to the house.
	box(-28.13,2.52,-9.19,4.42,2.01,0.17,"wood")
	box(-28.13,2.52,-9.07,4.21,1.84,0.07,"marine")
	label_at("GARZA  II    /    PLAN  DE  CASCO",Vector3(-28.13,3.10,-9.02),0.15,"paper")
	for j in 16:
		var a := float(j)/15
		var xx := -29.94+3.68*a
		box(xx,2.31+0.42*pow(absf(2*a-1),2.0),-9.003,0.28,0.045,0.04,"linen",false,Vector3(0,0,(a-0.5)*0.86))
		if j%2==0:
			box(xx,2.55,-9.01,0.026,0.35*(1-absf(a-0.5)),0.03,"gold")
	box(-28.12,2.73,-9.01,3.72,0.038,0.04,"paper")
	# Mobile parts trolley with towel, gauge and jars. Keep the centre aisle clear.
	for y:float in [0.24,0.79,1.13]:
		box(-30.15,y,4.85,1.67,0.105,0.85,"sage",y==0.79)
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			box(-30.15+sx*0.72,0.65,4.85+sz*0.34,0.07,1.01,0.07,"metal")
			piece("sphere",Vector3(-30.15+sx*0.72,0.11,4.85+sz*0.34),Vector3(0.19,0.20,0.13),"black")
	box(-29.8,1.20,4.85,0.77,0.06,0.86,"linen")
	box(-29.8,1.04,5.30,0.77,0.38,0.067,"linen")
	for j in 3:
		piece("cyl",Vector3(-30.77+j*0.22,1.32,4.76),Vector3(0.19,0.26,0.19),"tile" if j>0 else "teal")
	# Sailing bag, straw hat and ropes hung together next to the garage door.
	box(-17.1,2.03,9.96,3.0,0.17,0.16,"wood")
	for j in 4:
		rod(Vector3(-18.27+j*0.77,2.05,9.94),Vector3(-18.27+j*0.77,2.14,9.67),0.071,"gold")
	piece("cyl",Vector3(-17.51,1.91,9.64),Vector3(0.74,0.095,0.74),"paper",Vector3(PI/2-0.18,0,0.13))
	piece("sphere",Vector3(-17.51,1.91,9.57),Vector3(0.45,0.40,0.29),"ochre")
	piece("sphere",Vector3(-16.65,1.31,9.63),Vector3(0.81,0.61,0.37),"marine")
	rod(Vector3(-16.97,1.52,9.64),Vector3(-16.73,2.08,9.68),0.07,"wood")
	rod(Vector3(-16.73,2.08,9.68),Vector3(-16.33,1.51,9.65),0.07,"wood")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.41
	ring.outer_radius = 0.50
	ring.rings = 20
	ring.ring_segments = 5
	meshes["coil"]=ring
	for j in 3:
		piece("coil",Vector3(-18.25,1.61-j*0.055,9.62-j*0.045),Vector3(0.66,1.0,0.95),"paper",Vector3(PI/2,0,j*0.12))
	lamp(Vector3(-26.5,2.99,0.2),5.65,0.84,Color("#ffe6bd"))


func _side_benches() -> void:
	# Two restoration transparencies on a light rack opposite the ramp's turning landing.
	var back := -11.94
	for z:float in [-6.6,-4.59,-2.58]:
		box(back,-2.67,z,0.13,2.27,0.13,"iron")
		box(back+0.38,-3.69,z,0.81,0.12,0.25,"metal")
	for y:float in [-3.61,-2.07,-1.62]:
		box(back,y,-4.59,0.22,0.12,4.14,"iron")
	for j in 2:
		var z := -5.58+j*1.98
		box(back+0.105,-2.67,z,0.14,1.38,1.86,"gold")
		box(back+0.195,-2.67,z,0.08,1.26,1.73,"linen")
		box(back+0.248,-2.67,z,0.033,1.10,1.56,"marine")
		for k in 3:
			box(back+0.278,-3.02+k*0.36,z,0.024,0.014,1.48,"teal")
		# Distinct outlines of the recovered jar and a marine botanical reference.
		if j==0:
			for k in 13:
				var level := k/12.0
				var half_width := 0.21+0.27*sin(level*PI)-0.10*level
				for sign_z:int in [-1,1]:
					box(back+0.292,-3.11+level*0.89,z+sign_z*half_width,0.023,0.089,0.044,"paper",false,Vector3(-sign_z*cos(level*PI)*0.58,0,0))
			box(back+0.296,-2.21,z,0.022,0.048,0.35,"paper")
		else:
			rod(Vector3(back+0.296,-3.13,z-0.18),Vector3(back+0.296,-2.16,z+0.16),0.032,"paper")
			for k in 5:
				var origin := Vector3(back+0.296,-3.03+k*0.16,z-0.14+k*0.054)
				for side:int in [-1,1]:
					rod(origin,origin+Vector3(0,0.18,side*(0.37-0.035*k)),0.039,"paper")
		box(back+0.30,-1.78,z,0.42,0.10,1.67,"metal")
		box(back+0.30,-1.84,z,0.31,0.037,1.53,"light")
	_optical_case(Vector3(-11.49,-3.75,-1.12),1.25,true)
	_optical_case(Vector3(10.28,-3.75,-3.85),-1.10,false)
	# On the second table, a dismantled glazed bowl rests in its cork cradle beside a sample.
	box(10.64,-3.68,-6.37,1.34,0.12,1.11,"wood",false,Vector3(0,0.21,0))
	piece("pot",Vector3(10.65,-3.42,-6.38),Vector3(0.74,0.45,0.74),"teal")
	piece("cyl",Vector3(10.65,-3.19,-6.38),Vector3(0.63,0.025,0.63),"marine")
	box(10.08,-3.53,-5.95,0.28,0.035,0.43,"paper",false,Vector3(-0.15,0.20,0))
	var task_light := OmniLight3D.new()
	task_light.position=Vector3(-10.67,-1.94,-4.7)
	task_light.omni_range=4.8
	task_light.light_color=Color("#ffead0")
	task_light.light_energy=0.82
	task_light.shadow_enabled=true
	task_light.distance_fade_enabled=true
	task_light.distance_fade_begin=30
	add_child(task_light)

func _optical_case(p:Vector3,yaw:float,lenses:bool) -> void:
	furniture_frame=Transform3D(Basis(Vector3.UP,yaw),p)
	box(0,0.14,0,1.58,0.24,0.94,"walnut")
	box(0,0.285,0,1.42,0.074,0.79,"marine")
	var tilt := Vector3(-0.19,0,0)
	box(0,0.68,-0.51,1.57,0.95,0.13,"wood",false,tilt)
	box(0,0.68,-0.43,1.43,0.82,0.055,"sage",false,tilt)
	box(0,0.72,-0.375,0.74,0.25,0.035,"paper",false,tilt)
	for line in 3:
		box(-0.05,0.81-line*0.069,-0.347,0.48-line*0.06,0.014,0.021,"slate",false,tilt)
	for side:int in [-1,1]:
		box(side*0.58,0.14,0.48,0.146,0.14,0.043,"gold")
		rod(Vector3(side*0.70,0.29,0.12),Vector3(side*0.70,0.62,-0.39),0.033,"gold")
	if lenses:
		for j in 2:
			var x := -0.36+j*0.72
			piece("cyl",Vector3(x,0.39,0.01),Vector3(0.52,0.17,0.52),"gold")
			piece("cyl",Vector3(x,0.49,0.01),Vector3(0.41,0.055,0.41),"teal")
			piece("sphere",Vector3(x,0.516,0.01),Vector3(0.35,0.07,0.35),"marine")
	else:
		rod(Vector3(-0.54,0.50,0),Vector3(0.36,0.50,0),0.36,"iron")
		for x:float in [-0.51,0.13,0.36]:
			rod(Vector3(x,0.50,0),Vector3(x+0.065,0.50,0),0.43,"gold")
	furniture_frame=Transform3D.IDENTITY

func _citrus_mesh() -> void:
	# Leaf pairs share one bent, atlas-mapped sprig mesh; there is no opaque canopy shell.
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_texture=preload("res://assets/landscape/broadleaf_canopy.png")
	leaf_mat.albedo_color=Color(1.05,1.11,0.91)
	leaf_mat.roughness=0.83
	leaf_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	leaf_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf_mat.alpha_scissor_threshold=0.41
	materials["citrus_leaf"]=leaf_mat
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 5:
		for side:int in [-1,1]:
			var root_pos := Vector3(0,0.043*row,0.082*row)
			var tip := root_pos+Vector3(side*(0.24-0.024*row),0.14+0.023*row,0.19)
			var axis := tip-root_pos
			var across := axis.cross(Vector3.UP).normalized()*(0.08-0.006*row)
			var ridge := root_pos+axis*0.50+Vector3.UP*0.032
			var pts := [root_pos-across*0.85,root_pos+across*0.85,tip+across,tip-across,ridge]
			var uv := [Vector2(0.003,0.495),Vector2(0.165,0.495),Vector2(0.165,0),Vector2(0.003,0),Vector2(0.083,0.247)]
			for idx in [0,1,4,1,2,4,2,3,4,3,0,4]:
				st.set_normal(Vector3(0.07*side,0.95,-0.16).normalized())
				st.set_uv(uv[idx])
				st.add_vertex(pts[idx])
	meshes["citrus_sprig"]=st.commit()

func _patio_citrus(base:Vector3, variation := 34191) -> void:
	if not meshes.has("citrus_sprig"):
		_citrus_mesh()
	rod(base,base+Vector3(0.12,1.63,0.09),0.23,"wood")
	var rng := RandomNumberGenerator.new()
	rng.seed=variation
	for branch in 10:
		var a := branch*2.400
		var forward := Vector3(cos(a),0,sin(a))
		var tangent := Vector3(-sin(a),0,cos(a))
		var origin := base+Vector3(0.10,1.16+0.055*branch,0.08)
		var fork := origin+forward*rng.randf_range(0.42,0.77)+Vector3.UP*rng.randf_range(0.70,1.10)
		rod(origin,fork,0.091,"wood")
		for twig in 3:
			var peak := fork+forward*rng.randf_range(0.2,0.57)+tangent*(twig-1)*0.39+Vector3.UP*rng.randf_range(0.22,0.67)
			rod(fork,peak,0.038,"wood")
			for k in 7:
				var angle := a+k*2.4
				var direction := Vector3(cos(angle),rng.randf_range(-0.22,0.29),sin(angle))
				var start := fork.lerp(peak,rng.randf_range(0.42,1.0))
				var end := start+direction*rng.randf_range(0.18,0.41)
				rod(start,end,0.012,"wood")
				piece("citrus_sprig",end,Vector3.ONE*rng.randf_range(0.82,1.22),"citrus_leaf",Vector3(rng.randf_range(-0.54,0.48),PI/2-angle,rng.randf_range(-0.44,0.44)))
			if twig==1 and branch%2==0:
				piece("sphere",peak-Vector3.UP*0.11,Vector3(0.17,0.19,0.17),"ochre")
