extends RefCounted

const T := preload("res://scripts/world/terrain.gd")
const L := preload("res://scripts/world/landmarks.gd")
const CENTER := Vector2(-1850,357)
const STONE := Color("#ceac81")
const IVORY := Color("#edddbd")
const ADOBE := Color("#c58564")
const CEDAR := Color("#774f36")
const TEAL := Color("#397572")
const IRON := Color("#485147")
const PATHS := [
	[Vector2(-1896.5,358.6),Vector2(-1886,356),Vector2(-1871,353.4),Vector2(-1857,357)],
	[Vector2(-1843,357),Vector2(-1830,349),Vector2(-1817,350.5),Vector2(-1809,360)],
	[Vector2(-1850,362),Vector2(-1855,374),Vector2(-1847,380),Vector2(-1834.2,382.6)],
	[Vector2(-1850,352),Vector2(-1841,341),Vector2(-1830,334),Vector2(-1825,320),Vector2(-1825.1,312.2)],
]
const GROVES := [
	[Vector2(-1884,348),3,1], [Vector2(-1881,367),4,2],
	[Vector2(-1841,368),4,2], [Vector2(-1838,343),2,1],
	[Vector2(-1822,335),2,2], [Vector2(-1815,321),2,1],
]

static func point(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x,T.surface_at(p.x,p.y)+lift,p.y)

static func elevation() -> float:
	var y := 0.0
	for x: float in [-7,7]:
		for z: float in [-5,5]:
			y = maxf(y,point(CENTER+Vector2(x,z)).y)
	return y+0.15

static func _pad_edge(at: Vector2) -> bool:
	return absf(at.x-CENTER.x) <= 7.01 and absf(at.y-CENTER.y) <= 5.01

static func build(parent: Node3D) -> void:
	var p := L.Pieces.new(parent,"JardinDeLosNaranjos")
	var grade := elevation()
	var base := Vector3(CENTER.x,grade,CENTER.y)
	p.box(base-Vector3.UP*2.15,Vector3(14,4.30,10),ADOBE,true)
	p.box(base+Vector3.UP*0.06,Vector3(14.1,0.12,10.1),IVORY,true)
	for chain: Array in PATHS:
		for i in range(1,chain.size()):
			var a: Vector2 = chain[i-1]
			var b: Vector2 = chain[i]
			var n := ceili(a.distance_to(b)/2.3)
			for j in n:
				var u := float(j)/n
				var v := float(j+1)/n
				var first := _surface(a,b,u,grade)
				var last := _surface(a,b,v,grade)
				var center := (first+last)*0.5
				var direction := last-first
				var across := Vector2(direction.x,direction.z).normalized().orthogonal()*1.49
				var ground := Vector2(center.x,center.z)
				var depth := maxf(0.18,center.y-minf(point(ground+across).y,point(ground-across).y)+0.25)
				p.box(center-Vector3.UP*(depth*0.5+0.07),Vector3(2.94,depth,direction.length()+0.09),ADOBE,true,direction)
				p.box(center-Vector3.UP*0.09,Vector3(3.0,0.18,direction.length()+0.05),STONE,true,direction)
			if i < chain.size()-1:
				p.drum(point(b,0.16),3.12,0.16,STONE)
	# Six timber arches form a winding orange-tile canopy. Open bays frame the orchard.
	for j in 7:
		var x := -5.95+j*1.98
		for side: int in [-1,1]:
			var foot := base+Vector3(x,0.12,side*3.48)
			p.box(foot+Vector3.UP*1.52,Vector3(0.26,3.04,0.26),CEDAR,true)
			p.box(foot+Vector3.UP*0.32,Vector3(0.52,0.64,0.52),ADOBE,true)
			var joint := base+Vector3(x,3.62,side*2.55)
			p.beam(foot+Vector3.UP*2.65,joint,0.25,CEDAR)
			p.beam(joint,base+Vector3(x,4.38,0),0.24,CEDAR)
	for i in 17:
		var z := -3.8+i*0.475
		var h := 4.54-pow(absf(z)/3.8,1.45)*1.13
		p.box(base+Vector3(0,h,z),Vector3(13.45,0.16,0.33),IVORY if i%4==0 else ADOBE)
	for x: float in [-3.6,3.6]:
		var seat := base+Vector3(x,0.57,-1.47)
		p.box(seat,Vector3(4.0,0.24,0.79),CEDAR,true)
		for side: int in [-1,1]:
			p.box(seat+Vector3(side*1.44,-0.23,0),Vector3(0.46,0.48,0.67),ADOBE,true)
	# The tile panel occupies a single bay, leaving the public route through the pavilion open.
	p.box(base+Vector3(-3.0,1.73,-3.48),Vector3(4.05,3.18,0.32),TEAL,true)
	for j in 8:
		for k in 5:
			var c := Color("#dd994d") if Vector2(j-3.5,k-1.6).length()<2 else Color("#81aa9a")
			p.box(base+Vector3(-4.72+j*0.488,0.81+k*0.46,-3.295),Vector3(0.461,0.432,0.043),c)
	p.sign("JARDÍN DE LOS NARANJOS",base+Vector3(-3.0,2.95,-3.27),32,0,0.0065)
	var leaves: Array[Transform3D]=[]
	var tints: Array[Color]=[]
	var rng := RandomNumberGenerator.new()
	rng.seed = 63821
	for island: Array in GROVES:
		var start: Vector2 = island[0]
		for row in int(island[2]):
			for column in int(island[1]):
				var at := start+Vector2(column*4.8+(row%2)*1.35,row*5.2+sin(column)*0.48)
				if _path_distance(at)<3.15 or _pad_edge(at):
					continue
				_citrus(p,point(at),leaves,tints,rng)
	# Rosemary and drought-tolerant flowering shrubs mark the path bends.
	for chain: Array in PATHS:
		for i in range(1,chain.size()-1):
			var at: Vector2 = chain[i]
			var jump: Vector2 = chain[i+1]-at
			var tangent := jump.normalized()
			var normal := tangent.orthogonal()
			for j in 7:
				var pos := point(at+tangent*(j-3)*0.89+normal*(2.25+rng.randf_range(0,0.38)),0.32)
				_blob(leaves,tints,pos,Vector3(1.02,0.79,1.02),Color("#768a65"))
				_blob(leaves,tints,pos+Vector3.UP*0.30,Vector3(0.48,0.30,0.52),Color("#b28aa9"))
	_batch(p.group,leaves,tints)
	p.finish()

static func _surface(a: Vector2,b: Vector2,t: float,grade: float) -> Vector3:
	var pos := point(a.lerp(b,t),0.22)
	if _pad_edge(a):
		pos.y = lerpf(grade+0.12,point(b,0.22).y,t)
	elif _pad_edge(b):
		pos.y = lerpf(point(a,0.22).y,grade+0.12,t)
	return pos

static func _path_distance(at: Vector2) -> float:
	var distance := INF
	for path: Array in PATHS:
		for i in range(1,path.size()):
			distance = minf(distance,at.distance_to(Geometry2D.get_closest_point_to_segment(at,path[i-1],path[i])))
	return distance

static func _citrus(p:L.Pieces, at:Vector3, shapes:Array[Transform3D], colors:Array[Color], rng:RandomNumberGenerator) -> void:
	var size := rng.randf_range(0.84,1.21)
	var yaw := rng.randf_range(0,TAU)
	p.drum(at+Vector3.UP*0.08,2.02*size,0.16,ADOBE)
	p.drum(at+Vector3.UP*0.16,1.84*size,0.11,Color("#785a43"))
	p.drum(at+Vector3.UP*1.13*size,0.33*size,2.18*size,CEDAR)
	for i in 5:
		var angle := yaw+i*TAU/5.0
		var axis := Vector3(cos(angle),0,sin(angle))
		var branch := at+(axis*0.95+Vector3.UP*rng.randf_range(2.6,3.3))*size
		p.beam(at+Vector3.UP*1.43*size,branch,0.16*size,CEDAR)
		_blob(shapes,colors,branch,Vector3(1.95,2.16,1.93)*size,Color("#2b5734").lerp(Color("#52753c"),rng.randf()))
		for twig in 4:
			var leaf_axis := Vector3(cos(angle+twig*1.52),rng.randf_range(-0.15,0.72),sin(angle+twig*1.52))
			var tip := branch+leaf_axis*0.76*size
			_blob(shapes,colors,tip,Vector3(0.98,0.91,1.02)*size,Color("#375a33").lerp(Color("#657b37"),rng.randf()))
		for k in 2:
			var fruit := branch+(axis*1.07+Vector3.UP*(-0.15+k*0.53))*size
			_blob(shapes,colors,fruit,Vector3.ONE*rng.randf_range(0.24,0.34)*size,Color("#efa23a"))
	_blob(shapes,colors,at+Vector3.UP*3.44*size,Vector3(2.66,1.89,2.66)*size,Color("#426737"))

static func _blob(shapes:Array[Transform3D], colors:Array[Color], at: Vector3, size:Vector3,tint:Color) -> void:
	shapes.append(Transform3D(Basis.IDENTITY.scaled_local(size),at))
	colors.append(tint)

static func _batch(parent:Node3D, shapes:Array[Transform3D], colors:Array[Color]) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments=9
	mesh.rings=4
	mesh.radius=0.5
	mesh.height=1.0
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=0.96
	mesh.material=mat
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=mesh
	batch.instance_count=shapes.size()
	for i in shapes.size():
		batch.set_instance_transform(i,shapes[i])
		batch.set_instance_color(i,colors[i])
	var display := MultiMeshInstance3D.new()
	display.multimesh=batch
	parent.add_child(display)


