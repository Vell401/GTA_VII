extends Node3D

const Paving := preload("res://scripts/world/paving_styles.gd")
const Pieces := preload("res://scripts/world/model_pieces.gd")
const MARBLE := Color("#e8ddc6")
const SAND := Color("#d0b894")
const STONE := Color("#a38971")
const BARK := Color("#875937")
const COPPER := Color("#b66c43")
const FRAME := Color("#354746")
const GLASS := Color("#3d6673")
const LINEN := Color("#e6d6b7")
const WATER := Color("#4aaea9")
const HEDGE := Color("#52684a")
const IVORY := Color("#f3e7d2")


func _ready() -> void:
	var p := Pieces.new(self, "GardenAndPenthouse")
	var paving := Paving.material_for("concrete").duplicate() as ShaderMaterial
	paving.set_shader_parameter("tint", SAND)
	paving.set_shader_parameter("slab_metres", Vector2(1.2, 0.6))
	paving.set_shader_parameter("half_joint", Vector2(0.004, 0.004))
	paving.set_shader_parameter("stagger", 0.5)
	paving.set_shader_parameter("roughness", 0.71)
	p.box(Vector3(0, -.26, 0), Vector3(34, .52, 32), STONE, true)
	p.box(Vector3(0,0.06,0), Vector3(34.15,0.12,32.15), SAND, true, Vector3.ZERO, paving)
	for x: float in [-16.6,16.6]:
		p.box(Vector3(x,0.63,-1),Vector3(0.54,1.08,29.3), MARBLE, true)
		p.box(Vector3(x,1.27,-1),Vector3(0.57,0.23,29.3), HEDGE)
	p.box(Vector3(0,0.66,-15.7),Vector3(33.3,1.1,0.55), MARBLE, true)
	p.box(Vector3(0,.015,18.3), Vector3(5.2,.19,4.7), SAND, true, Vector3.ZERO, paving)
	for side: int in [-1,1]:
		p.box(Vector3(side * 9.8,0.7,15.7),Vector3(13.9,1.15,0.65), STONE,true)
		p.box(Vector3(side * 3.08,0.90,15.7),Vector3(0.55,1.72,0.73),MARBLE,true)
		p.box(Vector3(side * 3.08,1.82,15.7),Vector3(0.46,0.22,0.55),IVORY)
	_las_terrazas(p, paving)
	_garden(p)
	p.sign("LAS TERRAZAS", Vector3(9.8,.84,16.05),36,0,.009)
	p.finish()


static func _glazing(p: Pieces, center: Vector3, width: float, height: float, count: int, glass: Material) -> void:
	p.box(center,Vector3(width, height, 0.15), GLASS, false, Vector3.ZERO, glass)
	for i in range(count+1):
		var x := center.x - width*0.5 + width*i/count
		p.box(Vector3(x,center.y,center.z+0.1),Vector3(0.12,height+0.14,0.18),FRAME)
	for sign_y: int in [-1,1]:
		p.box(center+Vector3(0,sign_y*height*0.5,0.08),Vector3(width+0.23,0.16,0.29),FRAME)


static func _flight(p: Pieces, x: float, z0: float, z1: float, y: float) -> void:
	var a := Vector3(x,y,z0)
	var b := Vector3(x,y+1.80,z1)
	var along := b-a
	p.box((a+b)*0.5-Vector3.UP*0.12,Vector3(2.35,0.25,along.length()),STONE,true,along)
	var count := 12
	for i in count:
		var step_at := a.lerp(b,(i+0.5)/count)
		p.box(step_at - Vector3.UP*0.06,Vector3(2.34,0.13,absf(z1-z0)/count+0.025),MARBLE)
		p.box(step_at+Vector3(0,0.012,signf(z1-z0)*0.245),Vector3(2.25,0.014,0.046),STONE)
	for sign_x: int in [-1,1]:
		var offset := Vector3(sign_x*1.14,0.91,0)
		p.beam(a+offset,b+offset,0.09,FRAME)
		for j in 5:
			var at := a.lerp(b,j/4.0)+Vector3(sign_x*1.14,0.45,0)
			p.box(at,Vector3(0.055,0.9,0.055),FRAME)


static func _las_terrazas(p: Pieces, paving: Material) -> void:
	var facade := StandardMaterial3D.new()
	facade.albedo_color = GLASS
	facade.roughness = 0.14
	facade.metallic = 0.38
	var copper := StandardMaterial3D.new()
	copper.albedo_color = COPPER
	copper.roughness = 0.37
	copper.metallic = 0.68
	for level in 2:
		var y := 0.12+level*3.6
		var width := 21.6 - level*0.9
		p.box(Vector3(2.1,y+1.72,-1.7),Vector3(width,3.44,15.4),IVORY,true)
		_glazing(p,Vector3(2.1,y+1.79,6.08),width-2.0,2.7,7,facade)
		p.box(Vector3(2.1,y+3.46,-0.75),Vector3(width+1.1,0.28,18.1),MARBLE,true)
		_flight(p,-13.1,7.6,0,y)
		_flight(p,-10.65,0,7.6,y+1.8)
		p.box(Vector3(-11.87,y+1.69,-1.07),Vector3(4.85,0.23,2.30),MARBLE,true)
		p.box(Vector3(-11.87,y+3.49,8.78),Vector3(4.85,0.23,2.51),MARBLE,true)
		p.box(Vector3(-11.87,y+2.28,-2.16),Vector3(4.95,0.98,0.21),IVORY,true)
		p.box(Vector3(-11.87,y+4.13,9.96),Vector3(5.02,1.04,0.22),IVORY,true)
		p.box(Vector3(-14.35,y+2.37,2),Vector3(0.20,0.22,10.6), COPPER, false, Vector3.ZERO, copper)
	for dx: float in [-14.45,-9.33]:
		for z: float in [-2.20,9.48]:
			p.box(Vector3(dx,3.84,z),Vector3(0.26,7.39,0.26),FRAME,true)
	p.sign("ÁTICO   ↑",Vector3(-12.4,1.85,9.43),35,0,0.011)
	const Y := 7.32
	# Continuous roof deck joins the top landing along its east edge.
	p.box(Vector3(2.20,Y-0.13,0),Vector3(23.60,0.26,21.5), SAND, true, Vector3.ZERO, paving)
	for x: float in [-9.43,13.83]:
		p.box(Vector3(x,Y+0.59,-1.8),Vector3(0.23,1.12,17.6),IVORY,true)
	p.box(Vector3(2.2,Y+0.59,10.62),Vector3(23.65,1.12,0.24),IVORY,true)
	for x: float in [-4.6,5.4]:
		p.box(Vector3(x,Y+0.35,9.87),Vector3(4.4,0.57,0.95),STONE)
		p.box(Vector3(x,Y+0.68,9.87),Vector3(4.15,0.32,0.82),HEDGE)
	# Habitable apartment has an open sliding door facing the deck and a glazed corner.
	p.box(Vector3(2.35,Y+1.62,-8.1),Vector3(18.9,3.24,0.36),IVORY,true)
	p.box(Vector3(-7,Y+1.62,-2.3),Vector3(0.34,3.24,11.8),IVORY,true)
	p.box(Vector3(11.7,Y+1.62,-2.3),Vector3(0.32,3.24,11.8),MARBLE,true)
	p.box(Vector3(-5.65,Y+1.55,3.49),Vector3(2.55,3.1,0.28),STONE,true)
	var glass := BoxMesh.new()
	glass.size = Vector3(12.88,3.06,0.045)
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(0.63,0.83,0.85,0.19)
	tint.roughness = 0.10
	glass.material = tint
	var pane := MeshInstance3D.new()
	pane.mesh = glass
	pane.position = Vector3(5.25,Y+1.54,3.49)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.group.add_child(pane)
	var shape := BoxShape3D.new()
	shape.size = Vector3(12.88,3.08,0.13)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = pane.position
	p.colliders.add_child(collision)
	for i in 6:
		p.box(Vector3(-1.16+i*2.57,Y+1.54,3.49),Vector3(0.091,3.08,0.15),FRAME)
	p.box(Vector3(5.25,Y+2.7,3.49),Vector3(12.88,0.06,0.14),FRAME)
	var fill := OmniLight3D.new()
	fill.light_color = Color("#ffe4bc")
	fill.light_energy = 1.75
	fill.omni_range = 12.5
	fill.position = Vector3(6.6,Y+2.14,-1.23)
	fill.distance_fade_enabled = true
	fill.distance_fade_begin = 45
	p.group.add_child(fill)
	
	p.box(Vector3(2.25,Y+3.35,-1.94),Vector3(20.3,0.24,13.7),IVORY,true)
	p.box(Vector3(2.25,Y+3.53,-1.94),Vector3(20.48,0.14,13.84), COPPER, false, Vector3.ZERO, copper)
	# Walnut kitchen, island, woven rug, low seating and a copper pendant.
	p.box(Vector3(-1.3,Y+0.53,-7.21),Vector3(9.8,1.06,1.31),BARK,true)
	p.box(Vector3(-1.3,Y+1.12,-7.2),Vector3(9.96,0.13,1.39),MARBLE)
	for j in 6:
		p.box(Vector3(-5.3+j*1.55,Y+0.58,-6.52),Vector3(1.43,0.88,0.065),STONE)
		p.box(Vector3(-5.3+j*1.55,Y+0.78,-6.46),Vector3(0.36,0.054,0.06),FRAME)
	p.box(Vector3(-1.1,Y+0.50,-3.82),Vector3(3.96,1.0,1.06),BARK,true)
	p.box(Vector3(-1.1,Y+1.04,-3.82),Vector3(4.32,0.15,1.31),IVORY)
	var rug := StandardMaterial3D.new()
	rug.albedo_color = Color("#c38462")
	rug.albedo_texture = preload("res://assets/surfaces/finishes/felt.png")
	rug.uv1_scale = Vector3(9, 5, 1)
	rug.roughness = 0.96
	p.box(Vector3(6.7,Y+0.019,-1.1), Vector3(6.5,0.038,5.5), rug.albedo_color, false, Vector3.ZERO, rug)
	for z: float in [-2.77,-1.25,0.27]:
		p.box(Vector3(9.15,Y+0.44,z),Vector3(1.33,0.63,1.46),IVORY,true)
		p.box(Vector3(9.76,Y+0.91,z),Vector3(0.27,0.82,1.46),LINEN)
	p.box(Vector3(6.32,Y+0.38,-1.23),Vector3(2.54,0.19,1.48),BARK,true)
	p.drum(Vector3(6.32,Y+0.19,-1.23),0.63,0.38,FRAME)
	p.drum(Vector3(6.63,Y+2.68,-1.23),0.075,0.86,BARK)
	p.drum(Vector3(6.63,Y+2.15,-1.23),1.04,0.26,COPPER,true)
	p.box(Vector3(6.84,Y+1.9,-7.87),Vector3(4.2,1.80,0.14),BARK)
	p.box(Vector3(6.84,Y+1.9,-7.79),Vector3(3.97,1.56,0.08),Color("#678887"))
	for j in 6:
		p.box(Vector3(6.84,Y+1.43+j*0.12,-7.73),Vector3(3.47-j*0.51,0.078,0.04),MARBLE)
	for x: float in [5,10]:
		p.box(Vector3(x,Y+0.53,7.95),Vector3(2.10,0.30,0.86),BARK,true)
		p.box(Vector3(x,Y+0.27,7.95),Vector3(1.58,0.40,0.62),STONE,true)
	for j in 13:
		p.box(Vector3(3.8+j*0.68,Y+3.17,6.65),Vector3(0.15,0.26,5.70),BARK)
	for x: float in [3.8,11.96]:
		p.box(Vector3(x,Y+1.55,9.40),Vector3(0.20,3.1,0.20),BARK,true)
	_penthouse_objects(p, Y)


static func _penthouse_objects(p: Pieces, y: float) -> void:
	var ink := Color("#30434a")
	var clay := Color("#b06b4c")
	var sage := Color("#778779")
	# Walnut slats and a coffee tray break the long silhouette of the stone island.
	for j in 17:
		p.box(Vector3(-2.95 + j * 0.23, y + 0.54, -4.37), Vector3(0.11, 0.83, 0.07), BARK.lightened(0.14))
	p.box(Vector3(-1.72, y + 1.144, -3.85), Vector3(0.89, 0.055, 0.52), BARK)
	for x: float in [-1.97, -1.60]:
		p.drum(Vector3(x, y + 1.19, -3.79), 0.20, 0.035, MARBLE)
		p.drum(Vector3(x, y + 1.25, -3.79), 0.136, 0.13, IVORY)
		p.drum(Vector3(x, y + 1.32, -3.79), 0.107, 0.008, ink)
		p.box(Vector3(x + 0.08, y + 1.26, -3.79), Vector3(0.055, 0.053, 0.037), IVORY)
	p.drum(Vector3(0.11, y + 1.24, -3.87), 0.23, 0.25, clay)
	p.drum(Vector3(0.11, y + 1.39, -3.87), 0.15, 0.085, clay)
	for j in 3:
		var tip := Vector3(-0.15 + j * 0.24, y + 1.97 - j * 0.09, -3.74 - j * 0.10)
		p.beam(Vector3(0.11, y + 1.4, -3.87), tip, 0.016, sage)
		p.box(tip, Vector3(0.095, 0.16, 0.035), HEDGE, false, Vector3(0.5 - j * 0.45, 0.9, 0.3))
	# Cushions have welted edges and a timber plinth. The low table holds a city atlas.
	for j in 3:
		var z := -2.77 + j * 1.52
		p.box(Vector3(9.03, y + 0.78, z), Vector3(1.05, 0.085, 1.40), LINEN)
		p.box(Vector3(9.44, y + 0.99, z + 0.22), Vector3(0.22, 0.48, 0.57),
				sage if j != 1 else clay, false, Vector3(-0.4, 0.05, 1))
	for z: float in [-3.48, 0.99]:
		p.box(Vector3(9.17, y + 0.78, z), Vector3(1.36, 0.32, 0.14), LINEN)
	p.box(Vector3(9.16, y + 0.18, -1.25), Vector3(1.38, 0.16, 4.65), BARK)
	p.box(Vector3(6.07, y + 0.506, -1.15), Vector3(0.49, 0.065, 0.68), ink)
	p.box(Vector3(6.07, y + 0.544, -1.15), Vector3(0.46, 0.023, 0.65), MARBLE)
	p.box(Vector3(6.07, y + 0.561, -1.15), Vector3(0.49, 0.014, 0.68), clay)
	p.drum(Vector3(6.89, y + 0.56, -1.5), 0.28, 0.16, sage)
	# A print taken from the playable city hangs in the living room.
	var center := Vector3(11.45, y + 1.90, -1.42)
	p.box(center, Vector3(0.12, 1.83, 2.83), BARK)
	p.box(center - Vector3.RIGHT * 0.065, Vector3(0.035, 1.71, 2.71), MARBLE)
	var canvas := QuadMesh.new()
	canvas.size = Vector2(2.46, 1.54)
	var photo := StandardMaterial3D.new()
	photo.albedo_texture = preload("res://locations/las_terrazas/art/las-terrazas-print.png")
	photo.roughness = 0.92
	canvas.material = photo
	var frame := MeshInstance3D.new()
	frame.mesh = canvas
	frame.position = center - Vector3.RIGHT * 0.091
	frame.rotation.y = -PI * 0.5
	frame.visibility_range_end = 145.0
	p.group.add_child(frame)

static func _garden(p: Pieces) -> void:
	for i in 4:
		var x := -13.6 if i%2==0 else 13.6
		var z := -12.6 if i<2 else 11.6
		p.drum(Vector3(x,0.33,z),2.28,0.44,STONE)
		p.drum(Vector3(x,1.15,z),0.38,1.70,BARK)
		p.drum(Vector3(x,2.94,z),1.17,3.35,HEDGE,true)
		p.drum(Vector3(x,4.65,z),0.75,1.50,HEDGE,true)
	for i in 4:
		p.box(Vector3(-7.6+i*4.6,0.155,12.4),Vector3(4.40,0.055,1.52),MARBLE)
	var shade := Vector3(-10,0.46,12.6)
	p.box(shade,Vector3(3.5,0.3,0.83),BARK)
	for dx: float in [-1.25,1.25]:
		p.box(shade+Vector3(dx,-0.23,0),Vector3(0.38,0.32,0.70),STONE)
