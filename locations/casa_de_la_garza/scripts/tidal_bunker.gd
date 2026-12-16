extends Node3D
## An older civil tide-watch shelter, reached through the studio's return-air grille.
const Estate := preload("res://locations/casa_de_la_garza/scripts/estate_geometry.gd")
const Passages := preload("res://locations/casa_de_la_garza/scripts/secret_passages.gd")
const RADIO_USE := Vector3(-24.90,-6.0,7.05)
const OUTSIDE := Vector3(-11.20,-4.8,10.36)
const INSIDE := Vector3(-15.30,-4.8,10.70)
const CALL := preload("res://locations/casa_de_la_garza/art/audio/marea_call.ogg")
var e: Estate
var receiver := AudioStreamPlayer3D.new()
var tuning_needle := Node3D.new()
var tuning_knob := Node3D.new()
var signal_lights: Array[MeshInstance3D] = []
var signal_glass: StandardMaterial3D
var quiet_glass: StandardMaterial3D
var running := false
var tuning: Tween


func build(estate: Estate, passages: Passages) -> void:
	e = estate
	name = "RefugioDeMareas"
	e.furniture_frame = Transform3D.IDENTITY
	_finishes()
	_structure()
	_hidden_grille(passages)
	_sleeping_bay()
	_chart_table()
	_stores()
	_radio()
	_lighting()
	passages.add_action("bunker_radio",RADIO_USE,1.52,_radio_hint,_tune)


func _finishes() -> void:
	var cards := {
		"tide_chart":preload("res://locations/casa_de_la_garza/art/refugio/bay_chart.jpg"),
		"tide_receiver":preload("res://locations/casa_de_la_garza/art/refugio/receiver.jpg"),
		"tide_number":preload("res://locations/casa_de_la_garza/art/refugio/station_enamel.jpg"),
		"tide_blanket":preload("res://locations/casa_de_la_garza/art/refugio/tartan.jpg"),
		"tide_coffee":preload("res://locations/casa_de_la_garza/art/refugio/store_c-4.jpg"),
		"tide_water":preload("res://locations/casa_de_la_garza/art/refugio/store_a-7.jpg"),
		"tide_lamp":preload("res://locations/casa_de_la_garza/art/refugio/store_l-2.jpg"),
		"tide_watchbill":preload("res://locations/casa_de_la_garza/art/refugio/watchbill.jpg"),
		"tide_photo":preload("res://locations/casa_de_la_garza/art/la-botadura.png")
	}
	for key:String in cards:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = cards[key]
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = .92 if key=="tide_blanket" else .62
		if key=="tide_blanket":
			mat.uv1_scale = Vector3(2.5,1.5,1)
			mat.rim_enabled = true
			mat.rim = .19
		e.materials[key] = mat
	var face := QuadMesh.new()
	face.size = Vector2.ONE
	e.meshes["tidal_print"] = face
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 18:
		for uv:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			var u := (j+uv.x)/18.0
			var angle := lerpf(1.24,-1.24,u)
			var normal := Vector3(cos(angle),0,sin(angle))
			ribbon.set_uv(Vector2(u,uv.y))
			ribbon.set_normal(normal)
			ribbon.add_vertex(normal*.50+Vector3.UP*(.5-uv.y))
	e.meshes["tidal_wrap"] = ribbon.commit()
	var wheel := TorusMesh.new()
	wheel.rings = 32
	wheel.ring_segments = 8
	wheel.outer_radius = .5
	wheel.inner_radius = .425
	e.meshes["tidal_wheel"] = wheel
	quiet_glass = e.materials["patina"]
	signal_glass = e.materials["signal"]


func _box(p: Vector3, size: Vector3, mat: String, solid := false, rot := Vector3.ZERO) -> void:
	e.box(p.x,p.y,p.z,size.x,size.y,size.z,mat,solid,rot)


func _card(p: Vector3, size: Vector2, mat: String, yaw := 0.0) -> void:
	e.piece("tidal_print",p,Vector3(size.x,size.y,1),mat,Vector3(0,yaw,0))


func _structure() -> void:
	var z := 8.95
	_box(Vector3(-23.04,-6.18,8.75),Vector3(7.43,.36,11.54),"garage_screed",true)
	_box(Vector3(-23.04,-2.62,8.75),Vector3(7.43,.24,11.54),"lab_screed",true)
	for end:float in [3.08,14.42]:
		_box(Vector3(-23.04,-4.34,end),Vector3(7.43,3.54,.22),"smoke",true)
		_box(Vector3(-23.04,-5.51,end+(.125 if end<5 else -.125)),Vector3(7.37,.96,.08),"patina")
	_box(Vector3(-26.69,-4.34,8.75),Vector3(.22,3.54,11.55),"smoke",true)
	_box(Vector3(-26.54,-5.49,8.75),Vector3(.09,.99,11.36),"patina")
	for span:Vector2 in [Vector2(3.08,6.65),Vector2(11.25,14.42)]:
		_box(Vector3(-19.42,-4.34,(span.x+span.y)*.5),Vector3(.22,3.54,span.y-span.x),"smoke",true)
	# Front landing and a continuous inclined walking surface down to the original floor.
	_box(Vector3(-14.11,-4.96,z),Vector3(3.02,.32,4.60),"lab_screed",true)
	var slope := atan2(1.20,3.80)
	var center := Vector3(-17.50+.14*sin(slope),-5.40-.14*cos(slope),z)
	_box(center,Vector3(Vector2(3.80,1.20).length(),.28,4.60),"garage_screed",true,Vector3(0,0,slope))
	_box(Vector3(-16.00,-1.89,z),Vector3(6.78,.24,4.80),"lab_screed",true)
	for side:int in [-1,1]:
		var edge := z+side*2.35
		_box(Vector3(-16.04,-3.93,edge),Vector3(6.82,4.18,.19),"smoke",true)
		var a := Vector3(-19.36,-5.08,z+side*2.03)
		var b := Vector3(-15.60,-3.89,z+side*2.03)
		e.rod(a,b,.072,"bronze")
		e.rod(b,b+Vector3.RIGHT*2.15,.072,"bronze")
		for i in 4:
			var top := a.lerp(b,float(i)/3)
			e.rod(top-Vector3.UP*.94,top,.048,"iron")
	for j in 9:
		var t := float(j+1)/10
		var p := Vector3(-19.4+3.8*t,-6.0+1.2*t+.012,z)
		_box(p,Vector3(.057,.014,4.40),"bay_line",false,Vector3(0,0,slope))
	for row in 5:
		var span_z := 3.66+row*2.58
		_box(Vector3(-23.0,-2.85,span_z),Vector3(7.14,.20,.14),"iron")
		for side_x:float in [-26.50,-19.58]:
			_box(Vector3(side_x,-3.04,span_z),Vector3(.14,.55,.18),"iron")
	for x:float in [-25.94,-25.72,-20.47]:
		e.rod(Vector3(x,-2.97,3.25),Vector3(x,-2.97,14.22),.072 if x< -25 else .13,"metal")
		for j in 6:
			_box(Vector3(x,-3.00,3.5+j*1.94),Vector3(.145,.065,.07),"bronze")
	# Battered blue enamel number, seen from the lower landing only.
	_box(Vector3(-19.575,-4.25,12.41),Vector3(.13,1.10,1.20),"iron")
	_card(Vector3(-19.648,-4.25,12.41),Vector2(1.16,1.055),"tide_number",-PI/2)
	_box(Vector3(-23.02,-5.989,8.96),Vector3(5.35,.014,2.52),"edge_oil")
	for j in 2:
		_box(Vector3(-23.02,-5.979,7.79+j*2.34),Vector3(5.19,.01,.036),"bay_line")


func _local_art(parent: Node3D) -> Estate:
	var parts := Estate.new()
	parts.meshes = e.meshes
	parts.materials = e.materials
	parent.add_child(parts)
	# This builder uses only non-solid parts, so it never needs a masonry body.
	parts.masonry.free()
	return parts


func _hidden_grille(passages: Passages) -> void:
	var body := AnimatableBody3D.new()
	body.name = "RetornoDeAire"
	body.sync_to_physics = false
	body.position = Vector3(-12.72,-4.80,7.72)
	add_child(body)
	e.shape_on(body,Vector3(.31,2.62,2.45),Vector3(.02,1.31,1.225))
	var front := _local_art(body)
	front.box(.035,1.31,1.225,.25,2.62,2.45,"iron")
	front.box(.174,1.47,1.225,.059,1.75,2.18,"black")
	for i in 14:
		front.box(.211,.68+i*.119,1.225,.125,.075,2.12,"patina",false,Vector3(0,0,-.28))
	for z:float in [.105,2.345]:
		front.box(.198,1.33,z,.081,2.45,.105,"metal")
		front.box(-.150,1.33,z,.065,2.52,.083,"bronze")
		for y:float in [.17,.62,1.32,2.04,2.48]:
			front.piece("cyl",Vector3(.25,y,z),Vector3(.044,.018,.044),"bronze",Vector3(0,0,PI/2))
	for y:float in [.11,.48,2.47]:
		front.box(.196,y,1.224,.073,.088,2.28,"metal")
	front.box(.218,.295,.88,.042,.185,.88,"slate")
	front.box(-.155,1.33,1.23,.073,1.8,1.82,"marine")
	for j in 3:
		front.box(-.22,.55+j*.69,1.225,.075,.075,1.92,"patina")
	front.finish()
	var wheel := Node3D.new()
	wheel.position = Vector3(.255,1.17,1.85)
	body.add_child(wheel)
	var val := _local_art(wheel)
	val.piece("tidal_wheel",Vector3(.065,0,0),Vector3.ONE*.43,"bronze",Vector3(0,0,PI/2))
	val.piece("cyl",Vector3(.067,0,0),Vector3(.103,.15,.103),"black",Vector3(0,0,PI/2))
	for j in 5:
		var angle := TAU*j/5
		val.rod(Vector3(.073,0,0),Vector3(.073,.20*cos(angle),.20*sin(angle)),.028,"bronze")
	val.finish()
	for z:float in [7.62,10.28]:
		_box(Vector3(-12.42,-3.49,z),Vector3(.12,2.75,.11),"iron")
		for h:float in [-4.56,-3.57,-2.32]:
			e.piece("cyl",Vector3(-12.348,h,z),Vector3(.076,.024,.076),"metal",Vector3(0,0,PI/2))
	_box(Vector3(-12.42,-2.10,8.95),Vector3(.12,.115,2.77),"iron")
	var plate := Label3D.new()
	plate.text = "RETORNO  ·  7B"
	plate.font_size = 56
	plate.pixel_size = .00135
	plate.outline_size = 0
	plate.modulate = Color("#d0c8ab")
	plate.position = Vector3(.243,.295,.88)
	plate.rotation.y = PI/2
	plate.visibility_range_end = 10
	body.add_child(plate)
	passages.register_door("bunker",[
		{"body":wheel,"angle":1.66,"axis":Vector3.RIGHT,"from":0.0,"to":.25},
		{"body":body,"angle":-PI*.50,"from":.24,"to":1.0}],
		[{"at":OUTSIDE,"r":1.52},{"at":INSIDE,"r":1.44}],
		[AABB(Vector3(-15.25,-4.8,7.62),Vector3(2.90,2.66,2.64))],
		"Повернуть маховик","Задраить решётку","bunker",3.0)


func _sleeping_bay() -> void:
	for x:float in [-25.07,-21.96]:
		var z := 13.42
		for dx:float in [-1.13,1.13]:
			for dz:float in [-.42,.42]:
				e.rod(Vector3(x+dx,-5.97,z+dz),Vector3(x+dx,-3.86,z+dz),.065,"patina")
				e.piece("sphere",Vector3(x+dx,-3.86,z+dz),Vector3.ONE*.101,"bronze")
		for bed:int in 2:
			var y := -5.53+bed*1.13
			_box(Vector3(x,y-.07,z),Vector3(2.30,.12,.87),"iron",true)
			_box(Vector3(x,y+.04,z),Vector3(2.22,.17,.85),"linen")
			e.piece("sphere",Vector3(x-.78,y+.17,z),Vector3(.53,.19,.76),"linen",Vector3(0,.06,0))
			_box(Vector3(x+.26,y+.143,z),Vector3(1.53,.10,.878),"tide_blanket")
			_box(Vector3(x+.27,y+.029,z-.45),Vector3(1.55,.24,.055),"tide_blanket")
			for j in 3:
				_box(Vector3(x+.62+j*.101,y+.201,z),Vector3(.04,.012,.865),"bay_line")
			e.rod(Vector3(x-1.11,y+.30,z+.41),Vector3(x+1.11,y+.30,z+.41),.035,"patina")
		for y:float in [-5.52,-5.21,-4.9,-4.59]:
			e.rod(Vector3(x+.65,y,z-.48),Vector3(x+1.095,y,z-.48),.035,"metal")
		e.rod(Vector3(x+.65,-5.80,z-.48),Vector3(x+.65,-4.40,z-.48),.045,"metal")
		_box(Vector3(x-.79,-4.12,14.22),Vector3(.49,.21,.16),"marine")
		_box(Vector3(x-.79,-4.145,14.108),Vector3(.33,.085,.055),"light")
	# A duty roster and family launch photograph have been thumbtacked between the racks.
	_box(Vector3(-23.54,-4.14,14.23),Vector3(.73,.97,.072),"walnut")
	_card(Vector3(-23.54,-4.14,14.181),Vector2(.65,.89),"tide_watchbill",PI)
	_box(Vector3(-20.40,-4.37,14.23),Vector3(.70,.54,.08),"oak")
	_card(Vector3(-20.40,-4.37,14.176),Vector2(.62,.44),"tide_photo",PI)
	for point:Vector3 in [Vector3(-23.84,-3.73,14.168),Vector3(-23.25,-3.72,14.168)]:
		e.piece("sphere",point,Vector3(.021,.021,.012),"bronze")


func _chart_table() -> void:
	_box(Vector3(-23.62,-4.27,3.25),Vector3(3.35,2.22,.14),"oak")
	_box(Vector3(-23.62,-4.27,3.333),Vector3(3.19,2.05,.038),"black")
	_card(Vector3(-23.62,-4.27,3.361),Vector2(3.10,1.95),"tide_chart")
	for dx:float in [-1.47,1.47]:
		for dy:float in [-.89,.89]:
			e.piece("sphere",Vector3(-23.62+dx,-4.27+dy,3.38),Vector3(.036,.036,.023),"bronze")
	_box(Vector3(-23.64,-5.04,3.89),Vector3(3.58,.13,1.06),"oak",true)
	for x:float in [-25.09,-22.19]:
		_box(Vector3(x,-5.50,3.88),Vector3(.36,.88,.91),"patina",true)
	# Divider, parallel rule, curled logbooks, pencils and a lamp.
	for j in 3:
		_box(Vector3(-24.74,-4.935+j*.082,3.89),Vector3(.55,.074,.67),["wine","marine","oak"][j],false,Vector3(0,j*.06,0))
		_box(Vector3(-24.74,-4.947+j*.082,4.23),Vector3(.47,.036,.013),"linen")
	_box(Vector3(-23.55,-4.957,3.98),Vector3(1.04,.024,.63),"paper",false,Vector3(0,.13,0))
	for j in 2:
		e.rod(Vector3(-24.00+j*.08,-4.924,3.81),Vector3(-23.12+j*.08,-4.924,4.02),.028,"bronze")
	for dx:float in [-.16,.16]:
		e.rod(Vector3(-22.84,-4.91,3.72),Vector3(-22.84+dx,-4.91,4.08),.025,"iron")
	e.piece("cyl",Vector3(-22.22,-4.90,3.70),Vector3(.30,.06,.30),"patina")
	e.rod(Vector3(-22.22,-4.88,3.70),Vector3(-22.22,-4.43,3.70),.037,"bronze")
	e.rod(Vector3(-22.22,-4.43,3.70),Vector3(-22.56,-4.31,3.86),.04,"bronze")
	e.piece("pot",Vector3(-22.56,-4.39,3.86),Vector3(.30,.21,.30),"patina",Vector3(PI,0,0))
	e.piece("cyl",Vector3(-22.56,-4.485,3.86),Vector3(.22,.024,.22),"light")
	e.lamp(Vector3(-22.53,-4.55,3.98),2.7,.58,Color("#ffd098"))
	# A duty stool with an open tubular foot ring.
	e.piece("cyl",Vector3(-23.32,-5.41,4.88),Vector3(.54,.11,.54),"hide")
	e.piece("tidal_wheel",Vector3(-23.32,-5.76,4.88),Vector3(.52,.14,.52),"bronze")
	for j in 3:
		var az := j*TAU/3
		e.rod(Vector3(-23.32+.17*cos(az),-5.45,4.88+.17*sin(az)),Vector3(-23.32+.30*cos(az),-5.99,4.88+.30*sin(az)),.045,"patina")


func _stores() -> void:
	for j in 3:
		var z := 10.1+j*.82
		_box(Vector3(-26.11,-5.62,z),Vector3(.78,.68,.73),"patina",true)
		for offset:float in [-.25,.25]:
			_box(Vector3(-26.11,-5.27,z+offset),Vector3(.8,.046,.039),"bronze")
			_box(Vector3(-25.697,-5.59,z+offset),Vector3(.027,.55,.045),"bronze")
		_box(Vector3(-25.69,-5.56,z),Vector3(.031,.14,.27),"black")
		_box(Vector3(-25.666,-5.56,z),Vector3(.027,.076,.20),"metal")
		_card(Vector3(-25.693,-5.76,z),Vector2(.42,.145),["tide_water","tide_lamp","tide_coffee"][j],PI/2)
		for dx:float in [-.32,.32]:
			for dz:float in [-.31,.31]:
				e.piece("cyl",Vector3(-26.11+dx,-5.257,z+dz),Vector3(.046,.018,.046),"metal")
	for y:float in [-4.99,-4.27]:
		_box(Vector3(-26.06,y,11.19),Vector3(.83,.065,3.35),"oak")
	for z:float in [9.64,12.75]:
		for x:float in [-26.43,-25.68]:
			e.rod(Vector3(x,-5.98,z),Vector3(x,-3.92,z),.052,"iron")
	for j in 6:
		var z := 9.91+.45*j
		e.piece("cyl",Vector3(-26.03,-4.66,z),Vector3(.30,.59,.30),"marine" if j%2 else "ivory_glaze")
		e.piece("cyl",Vector3(-26.03,-4.324,z),Vector3(.18,.086,.18),"bronze")
		e.piece("tidal_wrap",Vector3(-26.03,-4.67,z),Vector3(.306,.20,.306),["tide_coffee","tide_water","tide_lamp"][j%3],Vector3(0,.15*cos(j*2.7),0))
		for y:float in [-4.94,-4.40]:
			e.piece("cyl",Vector3(-26.03,y,z),Vector3(.306,.023,.306),"metal")
	for j in 4:
		_box(Vector3(-26.05,-4.202+j*.072,10.29),Vector3(.52,.073,.83),"tide_blanket")
	# Hat, wire-rim spectacles and a passenger ticket from the old man on watch.
	e.piece("sphere",Vector3(-26.04,-4.209,11.63),Vector3(.66,.062,.51),"edge_oil")
	e.piece("sphere",Vector3(-26.04,-4.095,11.63),Vector3(.436,.23,.342),"edge_oil")
	_box(Vector3(-25.908,-4.049,11.64),Vector3(.063,.067,.328),"black")
	for z:float in [12.13,12.25]:
		e.piece("tidal_wheel",Vector3(-25.87,-4.222,z),Vector3(.13,.04,.13),"bronze")
		e.rod(Vector3(-25.86,-4.22,z+.05),Vector3(-26.08,-4.20,z+.058),.009,"bronze")
	e.rod(Vector3(-25.87,-4.218,12.16),Vector3(-25.87,-4.218,12.21),.014,"bronze")
	_box(Vector3(-26.17,-4.226,12.35),Vector3(.215,.012,.105),"paper",false,Vector3(0,.21,0))


func _radio() -> void:
	var z := 7.07
	_box(Vector3(-26.01,-5.04,z),Vector3(1.10,.14,3.38),"walnut",true)
	for dz:float in [-1.41,1.41]:
		_box(Vector3(-26.04,-5.55,z+dz),Vector3(.84,.9,.22),"patina",true)
	_box(Vector3(-26.05,-4.42,z),Vector3(.72,1.12,2.72),"walnut",true)
	_box(Vector3(-25.67,-4.42,z),Vector3(.095,1.033,2.61),"bronze")
	_card(Vector3(-25.612,-4.42,z),Vector2(2.56,.995),"tide_receiver",PI/2)
	tuning_needle.name = "AgujaDeSintonia"
	tuning_needle.position = Vector3(-25.598,-4.406,z+.69)
	add_child(tuning_needle)
	var needle_art := _local_art(tuning_needle)
	needle_art.box(0,0,0,.013,.463,.024,"light")
	needle_art.finish()
	for j in 4:
		var k := Vector3(-25.55,-4.81,z+.91-j*.61)
		var knob := tuning_knob if j==3 else Node3D.new()
		knob.position = k
		add_child(knob)
		var art := _local_art(knob)
		art.piece("cyl",Vector3.ZERO,Vector3(.155,.12,.155),"black",Vector3(0,0,PI/2))
		art.piece("cyl",Vector3(.066,0,0),Vector3(.124,.016,.124),"bronze",Vector3(0,0,PI/2))
		art.box(.078,.029,0,.012,.047,.012,"linen")
		art.finish()
	_box(Vector3(-26.20,-3.70,z),Vector3(.52,.27,2.35),"marine")
	e.label_at("PUESTO    7    /    LLAMADA",Vector3(-25.931,-3.71,z+.46),.078,"linen",PI/2)
	for i in 6:
		var lamp_mesh := MeshInstance3D.new()
		lamp_mesh.mesh = e.meshes["sphere"]
		lamp_mesh.scale = Vector3(.041,.077,.077)
		lamp_mesh.position = Vector3(-25.921,-3.695,z-.105-i*.155)
		lamp_mesh.material_override = quiet_glass
		lamp_mesh.visibility_range_end = 35
		add_child(lamp_mesh)
		signal_lights.append(lamp_mesh)
	receiver.stream = CALL
	receiver.name = "LlamadaDelFaro"
	receiver.position = Vector3(-25.64,-4.23,z)
	receiver.unit_size = 2.8
	receiver.max_distance = 13
	receiver.volume_db = -7.0
	add_child(receiver)
	receiver.finished.connect(_clear_signal)
	# Hanging headphones: two enamel earcups, sprung headband and cable.
	for side:int in [-1,1]:
		e.piece("sphere",Vector3(-25.65,-4.61,z+1.53+side*.115),Vector3(.13,.19,.078),"black")
	for j in 10:
		var a := j*PI/10
		var b := (j+1)*PI/10
		e.rod(Vector3(-25.65,-4.60+.25*sin(a),z+1.53+.127*cos(a)),Vector3(-25.65,-4.60+.25*sin(b),z+1.53+.127*cos(b)),.024,"bronze")
	e.rod(Vector3(-25.67,-4.70,z+1.46),Vector3(-25.72,-4.95,z+1.25),.018,"black")
	e.piece("cyl",Vector3(-25.90,-4.942,z+1.52),Vector3(.274,.05,.22),"iron")
	e.rod(Vector3(-25.90,-4.93,z+1.52),Vector3(-25.90,-4.39,z+1.52),.04,"bronze")
	e.rod(Vector3(-25.90,-4.39,z+1.52),Vector3(-25.65,-4.39,z+1.52),.039,"bronze")
	e.piece("sphere",Vector3(-25.65,-4.38,z+1.52),Vector3(.077,.067,.088),"hide")


func _radio_hint() -> String:
	return "Сбросить частоту" if running else "Поймать позывной маяка"


func _tune() -> void:
	if running:
		receiver.stop()
		_clear_signal()
		return
	running = true
	if tuning:
		tuning.kill()
	tuning = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tuning.tween_property(tuning_needle,"position:z",6.47,.65)
	tuning.parallel().tween_property(tuning_knob,"rotation:x",1.77,.65)
	preload("res://locations/casa_de_la_garza/scripts/foley.gd").play(receiver,
			preload("res://locations/casa_de_la_garza/art/audio/radio_tune.wav"), -17)
	receiver.play()
	for i in signal_lights.size():
		tuning.tween_interval(.42 if i>0 else .03)
		tuning.tween_callback(_illuminate.bind(i))


func _illuminate(index: int) -> void:
	signal_lights[index].material_override = signal_glass


func _clear_signal() -> void:
	running = false
	if tuning:
		tuning.kill()
	for pilot:MeshInstance3D in signal_lights:
		pilot.material_override = quiet_glass
	tuning = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tuning.tween_property(tuning_needle,"position:z",7.76,.50)
	tuning.parallel().tween_property(tuning_knob,"rotation:x",0.0,.50)


func _lighting() -> void:
	for pos:Vector3 in [Vector3(-23.93,-3.02,6.55),Vector3(-22.14,-3.02,11.91),Vector3(-15.22,-2.26,9.52)]:
		_box(pos,Vector3(.73,.09,.28),"patina")
		e.piece("sphere",pos-Vector3.UP*.08,Vector3(.61,.18,.22),"light")
		for j in 6:
			var x := pos.x-.25+j*.099
			e.rod(Vector3(x,pos.y-.04,pos.z-.137),Vector3(x,pos.y-.16,pos.z-.105),.018,"iron")
			e.rod(Vector3(x,pos.y-.16,pos.z-.105),Vector3(x,pos.y-.16,pos.z+.105),.018,"iron")
		e.lamp(pos-Vector3.UP*.25,5.6,1.05,Color("#ffddad"))
	e.lamp(Vector3(-24.86,-3.98,7.64),3.6,.48,Color("#a8d7ce"))
	e.lamp(Vector3(-20.40,-4.28,5.24),5.4,.85,Color("#bbcecd"))
	e.lamp(Vector3(-24.18,-4.07,12.81),3.0,.56,Color("#eac18a"))
	for pair:Array in [[Vector3(-22.14,-3.21,11.91),Vector3(-24.88,-5.04,13.55)],
			[Vector3(-23.93,-3.22,6.55),Vector3(-26.0,-5.25,9.12)]]:
		var beam := SpotLight3D.new()
		beam.spot_range = 6.0
		beam.spot_angle = 52.0
		beam.spot_attenuation = .70
		beam.light_color = Color("#f7d8aa")
		beam.light_energy = 1.15 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 2.45
		beam.light_size = .10
		beam.shadow_enabled = true
		beam.shadow_bias = .024
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 20.0
		beam.distance_fade_shadow = 16.0
		add_child(beam)
		beam.look_at_from_position(to_global(pair[0]),to_global(pair[1]),Vector3.UP)
