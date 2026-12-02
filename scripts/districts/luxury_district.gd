extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const Landmarks := preload("res://scripts/world/landmarks.gd")

const Garden := preload("res://scripts/districts/lomas_garden.gd")

const ESTATE_CENTER := Vector3(-1890, 100, 250)
const SPAWN := Vector2(-1889, 293)
const ENTRY := Vector2(-1778, 418)
const JUNCTION := Vector2(-1849, 398)
const SUN_COURT := Vector2(-1899, 174)
const APPROACH := [ENTRY, Vector2(-1805, 410), JUNCTION]
const LOOP := [JUNCTION, Vector2(-1872, 392), Vector2(-1896, 375),
	Vector2(-1908, 353), Vector2(-1913, 328), Vector2(-1909, 309),
	Vector2(-1898, 300), Vector2(-1834, 300), Vector2(-1810, 311),
	Vector2(-1796, 331), Vector2(-1797, 354), Vector2(-1813, 380), JUNCTION]
const CREST := [Vector2(-1834, 300), Vector2(-1833, 288), Vector2(-1826, 204),
	Vector2(-1825, 195), Vector2(-1834, 177), Vector2(-1874, 168),
	Vector2(-1894, 149), Vector2(-1894, 126), Vector2(-1880, 111),
	Vector2(-1835, 106), Vector2(-1783, 119), Vector2(-1757, 149),
	Vector2(-1759, 196), Vector2(-1763, 235), Vector2(-1774, 266), Vector2(-1810, 311)]
# Each address gives a projection on the street and an outward normal toward its garden.
const ADDRESSES := [
	["Casa de Ónix", Vector2(-1870, 300), Vector2.DOWN, 0],
	["Villa Níspero", Vector2(-1889, 120.6), Vector2(-0.731, -0.682), 1],
	["Casa Brisa", Vector2(-1814, 111.25), Vector2(0.243, -0.97), 2],
	["Las Terrazas", Vector2(-1864, 394.1), Vector2(-0.252,0.968), 3],
	["Altos del Cobre", Vector2(-1758, 172.5), Vector2(0.999,0.043), 4],
	["Villa Alondra", Vector2(-1760, 210), Vector2(0.995,0.102), 5],
	["Casa Nácar", Vector2(-1817, 111), Vector2(-0.243,0.97), 6],
	["Ático del Este", Vector2(-1758, 177), Vector2(-0.999,-0.043), 7],
]
const MARBLE := Color("#e8ddc6")
const SAND := Color("#d0b894")
const STONE := Color("#a38971")
const BARK := Color("#875937")
const COPPER := Color("#b66c43")
const FRAME := Color("#354746")
const GLASS := Color("#497985")
const WATER := Color("#4aaea9")
const HEDGE := Color("#52684a")
const IVORY := Color("#f3e7d2")


static func _height(at: Vector2, offset := 0.0) -> Vector3:
	return Vector3(at.x, Terrain.surface_at(at.x, at.y) + offset, at.y)


static func _road(id: String, title: String, points: Array) -> Dictionary:
	var path := PackedVector3Array()
	for point: Vector2 in points:
		path.append(Vector3(point.x, 0, point.y))
	return {"id": id, "name": title, "kind": "street", "width": 9.0, "mesh_spacing": 1.35, "sidewalk": 2.8,
		"lanes": 2, "points": path}


static func _frame(address: Array) -> Transform3D:
	var away: Vector2 = address[2].normalized()
	var at: Vector2 = address[1] + away * 28.0
	var basis := Basis(Vector3.UP, atan2(-away.x, -away.y))
	return Transform3D(basis, Vector3(at.x, 0, at.y))


static func _occupied(point: Vector2, margin: float) -> bool:
	if Rect2(-1934, 212, 88, 82).grow(margin).has_point(point):
		return true
	if point.distance_to(SUN_COURT) < 14 + margin:
		return true
	for address: Array in ADDRESSES:
		var local := _frame(address).affine_inverse() * Vector3(point.x, 0, point.y)
		if absf(local.x) < 20 + margin and absf(local.z) < 21 + margin:
			return true
	for chain: Array in [APPROACH, LOOP, CREST]:
		for i in range(1, chain.size()):
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point, chain[i-1], chain[i])) < 8 + margin:
				return true
	return false


static func prepare(layout: Dictionary) -> void:
	if layout.roads.any(func(road: Dictionary) -> bool: return road.id == "lomas_drive"):
		return
	layout.roads.append(_road("lomas_drive", "Lomas del Sol Drive", APPROACH))
	layout.roads.append(_road("lomas_paseo", "Paseo de las Terrazas", LOOP))
	layout.roads.append(_road("lomas_cumbre", "Camino de la Cumbre", CREST))
	layout.props = layout.props.filter(func(item: Dictionary) -> bool:
		var at: Vector3 = item.position
		return not _occupied(Vector2(at.x, at.z), 3.0))
	layout.lots = layout.lots.filter(func(item: Dictionary) -> bool:
		var at: Vector3 = item.position
		return not _occupied(Vector2(at.x, at.z), 0.5 * Vector2(item.width, item.depth).length()))
	# Street lamps and specimen palms stand along the outer edges of pavements.
	for grove: Vector2 in [Vector2(-1772,329), Vector2(-1803,382), Vector2(-1893,392),
			Vector2(-1904,335), Vector2(-1921,129), Vector2(-1846,80), Vector2(-1776,81),
			Vector2(-1714,144), Vector2(-1708,197), Vector2(-1762,278), Vector2(-1785,240)]:
		for j in 9:
			var at := grove+Vector2(cos(j*2.4),sin(j*2.4))*sqrt(j)*2.65
			if _occupied(at,2.1):
				continue
			_prop(layout.props,"tree" if j%3==0 else "shrub",at,1.23 if j%3==0 else 1.48,j%4)
	for chain: Array in [LOOP, CREST, APPROACH]:
		_avenue_planting(layout.props, chain)


static func _avenue_planting(props: Array, chain: Array) -> void:
	for i in range(1, chain.size()):
		var a: Vector2 = chain[i-1]
		var b: Vector2 = chain[i]
		var along := a.direction_to(b)
		var side := Vector2(-along.y, along.x)
		var count := maxi(1, roundi(a.distance_to(b) / 18.0))
		for j in count:
			var at := a.lerp(b, (j + 0.35) / count) + side * 8.15
			if absf(at.x - ESTATE_CENTER.x) < 8 and at.y < 310:
				continue
			if at.distance_to(SUN_COURT) < 14:
				continue
			var blocked := false
			for address: Array in ADDRESSES:
				var local := _frame(address).affine_inverse() * Vector3(at.x,0,at.y)
				if absf(local.x) < 3.2 and local.z > 15.0 and local.z < 24.0:
					blocked = true
			if blocked:
				continue
			var lamp := (i+j)%3 == 0
			_prop(props, "lantern" if lamp else "palm", at, 0.8 if lamp else 0.95, (i+j)%4)

static func _prop(list: Array, kind: String, at: Vector2, size: float, variant: int) -> void:
	list.append({"kind": kind, "position": _height(at, 0.10), "scale": size, "rotation": variant * 0.8, "variant": variant})


static func leisure_routes() -> Array:
	return [
		PackedVector2Array([Vector2(-1895, 305.9), Vector2(-1878, 305.9), Vector2(-1856, 305.9)]),
		PackedVector2Array([Vector2(-1868, 294.2), Vector2(-1841, 294.2)]),
		PackedVector2Array([Vector2(-1889.7, 386.6), Vector2(-1874.4, 397.5), Vector2(-1850, 404)]),
		PackedVector2Array([Vector2(-1827, 111.2), Vector2(-1810, 115.4), Vector2(-1792, 119.9)]),
		PackedVector2Array([Vector2(-1751.6, 155), Vector2(-1752.7, 181)]),
		PackedVector2Array([Vector2(-1896.5,358.6),Vector2(-1886,356),Vector2(-1871,353.4)]),
		PackedVector2Array([Vector2(-1830,349),Vector2(-1817,350.5),Vector2(-1809,360)]),
	]


static func review_views() -> Array:
	return [
		{"name":"lomas_penthouse", "eye":penthouse_position(Vector3(-3.8,8.97,-5.7)), "target":penthouse_position(Vector3(6.7,8.55,3.8))},
		{"name":"lomas_orchard", "eye":_height(Vector2(-1884,355.8),1.85), "target":_height(Vector2(-1851,357),2.6)},
		{"name":"lomas_paseo", "eye":_height(Vector2(-1897, 294),1.85), "target":_height(Vector2(-1883,311),4)},
		{"name":"lomas_terraces", "eye":_height(Vector2(-1886, 389),1.85), "target":_height(Vector2(-1868,419),7)},
		{"name":"lomas_aerial", "eye":_height(Vector2(-1946, 463),124), "target":_height(Vector2(-1847,252),6)}
	]


static func build(parent: Node3D, _layout: Dictionary) -> Dictionary:
	var group := Node3D.new()
	group.name = "LomasDelSol"
	parent.add_child(group)
	for address: Array in ADDRESSES:
		_residence(group, address)
	Garden.build(group)
	var patio_height := _sun_court(group)
	var gateway := Landmarks.Pieces.new(group, "EntradaDelSol")
	var at := _height(Vector2(-1811, 416))
	gateway.box(at + Vector3.UP * 1.03, Vector3(8, 2.06, 0.85), STONE, true)
	gateway.box(at + Vector3.UP * 2.12, Vector3(8.20, 0.13, 1.05), MARBLE)
	gateway.sign("LOMAS DEL SOL", at + Vector3(0, 1.27, -0.44), 40, PI, 0.018)
	gateway.sign("LOMAS DEL SOL", at + Vector3(0, 1.27, 0.44), 40, 0, 0.018)
	_ramp(gateway, Vector3(-1890,100.02,286.92), Vector3(-1890,100.23,293.44), 12.0)
	gateway.finish()
	var terrace := penthouse_position(Vector3(-2.8,7.32,6.1))
	return {"villas":5, "penthouses":3, "homes":ADDRESSES.size(), "roads":3,
		"leisure_routes":leisure_routes(), "pois":[{"name":"Ломас-дель-Соль · Солнечный двор", "at":SUN_COURT+Vector2(1.8,4.2), "height":patio_height, "look_at":Vector3(SUN_COURT.x,patio_height+5.9,SUN_COURT.y), "color":COPPER},
			{"name":"Лас-Террасас · пентхаус", "at":Vector2(terrace.x,terrace.z), "height":terrace.y, "look_at":penthouse_position(Vector3(0.7,8.75,0.8)), "color":SAND}]}


static func _ground_under(frame: Transform3D, x: float, z: float) -> float:
	var world := frame * Vector3(x, 0, z)
	return Terrain.surface_at(world.x, world.z)


static func _residence(parent: Node3D, address: Array) -> void:
	var p := Landmarks.Pieces.new(parent, address[0])
	var frame := _frame(address)
	var low := INF
	var high := -INF
	for x: float in [-17, 0, 17]:
		for z: float in [-16, 0, 16]:
			var height := _ground_under(frame, x, z)
			low = minf(low, height)
			high = maxf(high, height)
	frame.origin.y = high + 0.2
	p.group.transform = frame
	var foundation := high - low + 0.65
	p.box(Vector3(0,-foundation*0.5,0), Vector3(34, foundation, 32), STONE, true)
	p.box(Vector3(0,0.06,0), Vector3(34.15,0.12,32.15), SAND, true)
	for x: float in [-16.6,16.6]:
		p.box(Vector3(x,0.63,-1),Vector3(0.54,1.08,29.3), MARBLE, true)
		p.box(Vector3(x,1.27,-1),Vector3(0.57,0.23,29.3), HEDGE)
	p.box(Vector3(0,0.66,-15.7),Vector3(33.3,1.1,0.55), MARBLE, true)
	# The stairs are a walkable ramp between two landings; shallow joints suggest paving courses.
	var start_height := _ground_under(frame, 0, 20.72) - frame.origin.y + 0.28
	var near_edge := Vector3(0, start_height, 20.72)
	var far_edge := Vector3(0, 0.12, 15.92)
	if absf(start_height - far_edge.y) > 0.88:
		# Follow the frontage for the extra run needed on a steeper hillside.
		var street_end := Vector3(-12.0, _ground_under(frame,-12.0,20.72)-frame.origin.y+0.28, 20.72)
		var upper_end := Vector3(0,0.12,17.1)
		_ramp(p, street_end, upper_end, 2.3)
		_ramp(p, upper_end, far_edge, 3.2)
	else:
		_ramp(p, near_edge, far_edge, 5.2)
	for side: int in [-1,1]:
		p.box(Vector3(side * 9.8,0.7,15.7),Vector3(13.9,1.15,0.65), STONE,true)
		p.box(Vector3(side * 3.08,0.90,15.7),Vector3(0.55,1.72,0.73),MARBLE,true)
		p.box(Vector3(side * 3.08,1.82,15.7),Vector3(0.46,0.22,0.55),IVORY)
	var design: int = address[3]
	var finish: Color = [MARBLE, Color("#ddb694"), Color("#d9cdb6"), IVORY, Color("#d5b39a"), Color("#dfcba5"), Color("#e1ded1"), Color("#e0c3a9")][design]
	if design == 3:
		_las_terrazas(p)
	elif design in [4,7]:
		_terraces(p,design,finish)
	else:
		_villa(p,design,finish)
	_garden(p,design)
	p.sign(address[0].to_upper(),Vector3(9.8,0.84,16.05),36,0,0.009)
	p.finish()


static func _ramp(p: Landmarks.Pieces, a: Vector3, b: Vector3, width: float) -> void:
	var direction := b-a
	p.box((a+b)*0.5 - Vector3.UP*0.11, Vector3(width,0.24,direction.length()),SAND,true,direction)
	for i in range(1,7):
		p.box(a.lerp(b,i/7.0)+Vector3.UP*0.012,Vector3(width-0.09,0.015,0.035),STONE,false,direction)


# Recessed glazing, window divisions and continuous head/sill give each bay a readable depth.
static func _glazing(p: Landmarks.Pieces, center: Vector3, width: float, height: float, count: int) -> void:
	p.box(center,Vector3(width, height, 0.15),GLASS)
	for i in range(count+1):
		var x := center.x - width*0.5 + width*i/count
		p.box(Vector3(x,center.y,center.z+0.1),Vector3(0.12,height+0.14,0.18),FRAME)
	for sign_y: int in [-1,1]:
		p.box(center+Vector3(0,sign_y*height*0.5,0.08),Vector3(width+0.23,0.16,0.29),FRAME)


static func _villa(p: Landmarks.Pieces, design: int, color: Color) -> void:
	var side := -1.0 if design in [0,5] else 1.0
	var base_w := 21.0 + (design%3)*1.25
	var facade := -0.8 + (design%3)*0.55
	var lower := Vector3(-side*1.6,2.1,facade-5.0)
	p.box(lower, Vector3(base_w,4.0,10), color,true)
	_glazing(p,Vector3(lower.x,2.16,facade+0.09),base_w-3.1,2.86,7)
	p.box(lower + Vector3(0,2.10,0.65),Vector3(base_w+1.25,0.28,12.05), IVORY)
	# Side wing frames a sheltered pool court.
	var wing := Vector3(side*10,1.78,4.0)
	p.box(wing, Vector3(5.5,3.32,10.4), color,true)
	p.box(wing+Vector3(0,1.78,0),Vector3(6.4,0.26,11.1),COPPER if design==1 else MARBLE)
	_glazing(p,wing+Vector3(0,0,5.25),3.7,2.52,2)
	var upper := Vector3(side*(2.3+design%3),5.87,facade-5.9)
	var upper_w := 10.4 + (design % 4)*1.4
	p.box(upper,Vector3(upper_w,3.38,7.3),color,true)
	_glazing(p,upper+Vector3(0,0,3.73),upper_w-1.6,2.65,4)
	p.box(upper+Vector3(0,1.83,0.3),Vector3(upper_w+1.8,0.3,8.85),IVORY)
	if design in [0,6]:
		p.box(Vector3(-side*8.15,4.55,-4.8), Vector3(1.7,8.9,3.3), STONE,true)
		p.box(Vector3(-side*8.15,9.12,-4.8), Vector3(2.05,0.3,3.65), FRAME)
	elif design in [1,5]:
		# Broad gable with terracotta planes and a timber ridge.
		var ridge := upper+Vector3.UP*3.35
		for pitch: int in [-1,1]:
			var eave := upper+Vector3(0,1.96,pitch*4.55)
			p.box((ridge+eave)*0.5,Vector3(upper_w+2.25,0.22,ridge.distance_to(eave)),COPPER,false,eave-ridge)
	else:
		for i in 10:
			p.box(upper+Vector3(-upper_w*0.5+i*0.49,0.05,4.13),Vector3(0.18,3.22,0.52),BARK)
	var pergola_x := -side*6.4
	for dx: float in [-4.6,4.6]:
		p.box(Vector3(pergola_x+dx,1.72,9),Vector3(0.22,3.20,0.22),BARK,true)
	p.box(Vector3(pergola_x,3.38,9),Vector3(9.65,0.24,0.27),BARK)
	for i in 12:
		p.box(Vector3(pergola_x-4.70+i*0.85,3.61,4.6),Vector3(0.20,0.36,9.6),BARK)
	p.box(Vector3(pergola_x,0.20,6.0),Vector3(7.5,0.19,4.4),MARBLE)
	p.box(Vector3(pergola_x,0.305,6.0),Vector3(6.9,0.025,3.8),WATER)
	# Main entry facing the public path.
	p.box(Vector3(lower.x+side*2.9,1.36,facade+0.22),Vector3(1.4,2.45,0.27),BARK)


static func _terraces(p: Landmarks.Pieces, design: int, color: Color) -> void:
	var storeys := 3 if design==3 else 4
	var side := -1.0 if design==4 else 1.0
	for i in storeys:
		var width := 28.0 - i*3.6
		var depth := 16.8 - i*2.4
		var x := side*i*1.13
		var z := -1.2 - i*1.1
		var y := 0.13+i*3.56
		p.box(Vector3(x,y+1.68,z), Vector3(width,3.4,depth),color,true)
		var front := z+depth*0.5
		_glazing(p,Vector3(x,y+1.78,front+0.09),width-2.2,2.66,maxi(3,8-i))
		# Wide private terrace with bronze pickets, gardens and projecting shade.
		p.box(Vector3(x,y+0.02,z+0.98),Vector3(width+1.15,0.24,depth+2.8),MARBLE,true)
		var rail := front+2.30
		p.box(Vector3(x,y+1.02,rail),Vector3(width+0.9,0.10,0.10),FRAME)
		for j in range(12):
			p.box(Vector3(x+(j/11.0-0.5)*width,y+0.54,rail),Vector3(0.07,0.92,0.07),FRAME)
		for s: int in [-1,1]:
			var planter := Vector3(x+s*(width*0.5-2),y+0.34,rail-0.51)
			p.box(planter,Vector3(3.2,0.50,0.85),STONE)
			p.box(planter+Vector3.UP*0.35,Vector3(3.0,0.34,0.77),HEDGE)
		p.box(Vector3(x,y+3.46,z),Vector3(width+0.75,0.28,depth+0.82),IVORY)
	var roof := storeys*3.56
	var roof_x := side*(storeys-1)*1.13
	for j in 10:
		var z := -8.7+j*0.73
		p.box(Vector3(roof_x,roof+1.51,z),Vector3(10.2,0.20,0.22),BARK)
	for dx: float in [-4.7,4.7]:
		for z: float in [-8.7,-2.14]:
			p.box(Vector3(roof_x+dx,roof+0.78,z),Vector3(0.19,1.55,0.19),BARK)
	p.box(Vector3(0,1.43,7.42),Vector3(2.35,2.6,0.44),FRAME)


static func penthouse_position(local: Vector3) -> Vector3:
	var frame := _frame(ADDRESSES[3])
	var high := -INF
	for x: float in [-17,0,17]:
		for z: float in [-16,0,16]:
			high = maxf(high, _ground_under(frame,x,z))
	frame.origin.y = high+0.2
	return frame*local


# Las Terrazas has a sheltered switchback stair behind the garden wall.
# The continuous collision face sits directly beneath the individual nosings.
static func _flight(p: Landmarks.Pieces, x: float, z0: float, z1: float, y: float) -> void:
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


static func _las_terrazas(p: Landmarks.Pieces) -> void:
	for level in 2:
		var y := 0.12+level*3.6
		var width := 21.6 - level*0.9
		p.box(Vector3(2.1,y+1.72,-1.7),Vector3(width,3.44,15.4),IVORY,true)
		_glazing(p,Vector3(2.1,y+1.79,6.08),width-2.0,2.7,7)
		p.box(Vector3(2.1,y+3.46,-0.75),Vector3(width+1.1,0.28,18.1),MARBLE,true)
		_flight(p,-13.1,7.6,0,y)
		_flight(p,-10.65,0,7.6,y+1.8)
		p.box(Vector3(-11.87,y+1.69,-1.07),Vector3(4.85,0.23,2.30),MARBLE,true)
		p.box(Vector3(-11.87,y+3.49,8.78),Vector3(4.85,0.23,2.51),MARBLE,true)
		p.box(Vector3(-11.87,y+2.28,-2.16),Vector3(4.95,0.98,0.21),IVORY,true)
		p.box(Vector3(-11.87,y+4.13,9.96),Vector3(5.02,1.04,0.22),IVORY,true)
		p.box(Vector3(-14.35,y+2.37,2),Vector3(0.20,0.22,10.6),COPPER)
	for dx: float in [-14.45,-9.33]:
		for z: float in [-2.20,9.48]:
			p.box(Vector3(dx,3.84,z),Vector3(0.26,7.39,0.26),FRAME,true)
	p.sign("ÁTICO   ↑",Vector3(-12.4,1.85,9.43),35,0,0.011)
	const Y := 7.32
	# Continuous roof deck joins the top landing along its east edge.
	p.box(Vector3(2.20,Y-0.13,0),Vector3(23.60,0.26,21.5),SAND,true)
	for x: float in [-9.43,13.83]:
		p.box(Vector3(x,Y+0.59,-1.8),Vector3(0.23,1.12,17.6),IVORY,true)
	p.box(Vector3(2.2,Y+0.59,10.62),Vector3(23.65,1.12,0.24),IVORY,true)
	for x: float in [-4.6,5.4]:
		p.box(Vector3(x,Y+0.35,9.87),Vector3(4.4,0.57,0.95),STONE)
		p.box(Vector3(x,Y+0.68,9.87),Vector3(4.15,0.32,0.82),HEDGE)
	# Habitable apartment has an open sliding door facing the deck and a glazed corner.
	p.box(Vector3(2.35,Y+1.62,-8.1),Vector3(18.9,3.24,0.36),IVORY,true)
	p.box(Vector3(-7,Y+1.62,-2.3),Vector3(0.34,3.24,11.8),IVORY,true)
	p.box(Vector3(11.7,Y+1.62,-2.3),Vector3(0.32,3.24,11.8),SAND,true)
	p.box(Vector3(-5.65,Y+1.55,3.49),Vector3(2.55,3.1,0.28),STONE,true)
	var glass := BoxMesh.new()
	glass.size = Vector3(12.88,3.06,0.045)
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(0.63,0.83,0.85,0.19)
	tint.roughness = 0.23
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
	p.box(Vector3(2.25,Y+3.53,-1.94),Vector3(20.48,0.14,13.84),COPPER)
	# Walnut kitchen, island, woven rug, low seating and a copper pendant.
	p.box(Vector3(-1.3,Y+0.53,-7.21),Vector3(9.8,1.06,1.31),BARK,true)
	p.box(Vector3(-1.3,Y+1.12,-7.2),Vector3(9.96,0.13,1.39),MARBLE)
	for j in 6:
		p.box(Vector3(-5.3+j*1.55,Y+0.58,-6.52),Vector3(1.43,0.88,0.065),STONE)
		p.box(Vector3(-5.3+j*1.55,Y+0.78,-6.46),Vector3(0.36,0.054,0.06),FRAME)
	p.box(Vector3(-1.1,Y+0.50,-3.82),Vector3(3.96,1.0,1.06),BARK,true)
	p.box(Vector3(-1.1,Y+1.04,-3.82),Vector3(4.32,0.15,1.31),IVORY)
	p.box(Vector3(6.7,Y+0.019,-1.1),Vector3(6.5,0.038,5.5),Color("#b77958"))
	for z: float in [-2.77,-1.25,0.27]:
		p.box(Vector3(9.15,Y+0.44,z),Vector3(1.33,0.63,1.46),IVORY,true)
		p.box(Vector3(9.76,Y+0.91,z),Vector3(0.27,0.82,1.46),SAND)
	p.box(Vector3(6.32,Y+0.38,-1.23),Vector3(2.54,0.19,1.48),BARK,true)
	p.drum(Vector3(6.32,Y+0.19,-1.23),0.63,0.38,FRAME)
	p.drum(Vector3(6.63,Y+2.68,-1.23),0.075,0.86,BARK)
	p.drum(Vector3(6.63,Y+2.15,-1.23),1.04,0.26,COPPER,true)
	p.box(Vector3(6.84,Y+1.9,-7.87),Vector3(4.2,1.80,0.14),BARK)
	p.box(Vector3(6.84,Y+1.9,-7.79),Vector3(3.97,1.56,0.08),Color("#678887"))
	for j in 6:
		p.box(Vector3(6.84,Y+1.43+j*0.12,-7.73),Vector3(3.47-j*0.51,0.078,0.04),SAND)
	for x: float in [5,10]:
		p.box(Vector3(x,Y+0.53,7.95),Vector3(2.10,0.30,0.86),BARK,true)
		p.box(Vector3(x,Y+0.27,7.95),Vector3(1.58,0.40,0.62),STONE,true)
	for j in 13:
		p.box(Vector3(3.8+j*0.68,Y+3.17,6.65),Vector3(0.15,0.26,5.70),BARK)
	for x: float in [3.8,11.96]:
		p.box(Vector3(x,Y+1.55,9.40),Vector3(0.20,3.1,0.20),BARK,true)
	_penthouse_objects(p, Y)


static func _penthouse_objects(p: Landmarks.Pieces, y: float) -> void:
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
		p.box(Vector3(9.03, y + 0.78, z), Vector3(1.05, 0.085, 1.40), Color("#e6d6b7"))
		p.box(Vector3(9.44, y + 0.99, z + 0.22), Vector3(0.22, 0.48, 0.57),
				sage if j != 1 else clay, false, Vector3(-0.4, 0.05, 1))
	for z: float in [-3.48, 0.99]:
		p.box(Vector3(9.17, y + 0.78, z), Vector3(1.36, 0.32, 0.14), SAND)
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
	photo.albedo_texture = preload("res://assets/surfaces/las-terrazas-print.png")
	photo.roughness = 0.92
	canvas.material = photo
	var frame := MeshInstance3D.new()
	frame.mesh = canvas
	frame.position = center - Vector3.RIGHT * 0.091
	frame.rotation.y = -PI * 0.5
	frame.visibility_range_end = 145.0
	p.group.add_child(frame)

static func _garden(p: Landmarks.Pieces, design: int) -> void:
	for i in 4:
		var x := -13.6 if i%2==0 else 13.6
		var z := -12.6 if i<2 else 11.6
		p.drum(Vector3(x,0.33,z),2.28,0.44,STONE)
		p.drum(Vector3(x,1.15,z),0.38,1.70,BARK)
		p.drum(Vector3(x,2.94,z),1.17,3.35,HEDGE,true)
		p.drum(Vector3(x,4.65,z),0.75,1.50,HEDGE,true)
	for i in 4:
		p.box(Vector3(-7.6+i*4.6,0.155,12.4),Vector3(4.40,0.055,1.52),MARBLE)
	var shade := Vector3(11 if design%2==0 else -10,0.46,12.6)
	p.box(shade,Vector3(3.5,0.3,0.83),BARK)
	for dx: float in [-1.25,1.25]:
		p.box(shade+Vector3(dx,-0.23,0),Vector3(0.38,0.32,0.70),STONE)


static func _sun_court(parent: Node3D) -> float:
	var p := Landmarks.Pieces.new(parent,"PatioDelReloj")
	var at := _height(SUN_COURT)
	var high := at.y
	for dx: float in [-8,8]:
		for dz: float in [-8,8]:
			high = maxf(high,_height(SUN_COURT+Vector2(dx,dz)).y)
	at.y = high+0.2
	p.group.position = at
	p.box(Vector3(0,-2.22,0),Vector3(16,4.45,16),STONE,true)
	p.box(Vector3(0,0.12,0),Vector3(16.1,0.25,16.1),MARBLE,true)
	# Perforated bronze solar disc carried by a travertine blade.
	p.box(Vector3(0,3.1,0),Vector3(1.5,5.9,1.0),MARBLE,true)
	for i in 32:
		var a := i*TAU/32
		var b := (i+1)*TAU/32
		p.beam(Vector3(3.8*cos(a),8.0+3.8*sin(a),0),Vector3(3.8*cos(b),8.0+3.8*sin(b),0),0.47,COPPER)
	for i in range(0,24,2):
		var a := i*TAU/24
		p.beam(Vector3(2.48*cos(a),8.0+2.48*sin(a),0),Vector3(3.68*cos(a),8.0+3.68*sin(a),0),0.17,COPPER)
	for z: float in [-5.8,5.8]:
		p.box(Vector3(-1,0.69,z),Vector3(7.0,0.37,0.87),BARK,true)
		for x: float in [-3.6,1.6]:
			p.box(Vector3(x,0.39,z),Vector3(0.59,0.40,0.74),STONE)
	var edge := _height(Vector2(-1889.4,164.0),0.27)-at
	# Rotate this ramp so its width spans north/south.
	_ramp(p,edge,Vector3(7.1,0.26,-7.1),3.4)
	p.sign("PATIO DEL RELOJ",Vector3(0,1.55,0.52),28,0,0.008)
	p.finish()
	return at.y + 0.12 + 0.25 * 0.5


