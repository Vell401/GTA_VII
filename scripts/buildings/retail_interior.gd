extends RefCounted

const NAMES := ["ASTER COFFEE", "PALM BOOKS", "BAY CERAMICS", "LUMA FLORAL",
	"POPPY BAKERY", "THE DAILY PRESS", "HARBOR NOODLES", "WAVE RECORDS", "CEDAR MARKET"]
const BACK := 5.65
const DISPLAY_DISTANCE := 180.0
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const INK := Color("#304541")
const OAK := Color("#bc9163b3")
const WALNUT := Color("#77563fb3")
const BRASS := Color("#c998603e")
const IRON := Color("#4654553e")
const PORCELAIN := Color("#f0dec77d")
const BULB := Color("#ffeac71f")
const ACCENTS := [Color("#396762"), Color("#ae563e"), Color("#4c758a"), Color("#52725b"),
	Color("#b56a44"), Color("#465c69"), Color("#a65c44"), Color("#566781"), Color("#5b7655")]
const JACKETS := [Color("#a44f42"), Color("#d2a35c"), Color("#4f7978"), Color("#526c86"),
	Color("#d7c6a5"), Color("#745567"), Color("#b98866")]


static func frontage_style(column: int, row: int, edge: int, slot: int) -> int:
	return column * 17 + row * 11 + slot * 5 + edge


static func material() -> ShaderMaterial:
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://scripts/buildings/shop_interior.gdshader")
	finish.set_shader_parameter("shop_prints", preload("res://assets/surfaces/shop_prints.png"))
	finish.set_shader_parameter("wood_map", Surfaces.DOCK_WOOD)
	return finish


# The shell remains in the district mesh when small objects leave the working set.
# All coordinates are measured from the front wall towards the rear of the shop.
static func shell(geo, facade: Transform3D, width: float, height: float, door_x: float, style: int) -> void:
	var back := Color(["#b3a68e", "#c5b898", "#a9b5ac", "#c6aa93", "#c0aa8c", "#a8afa8"][style])
	back.a = 0.73
	var dado := Color("#746855ba")
	var paint := Color("#b6a58fba")
	var z := facade.origin.z
	var ceiling := height * 0.90
	geo.box(Vector3(0, 0.005, z + BACK * 0.5), Vector3(width + 0.24, 0.085, BACK + 0.12), dado)
	geo.box(Vector3(0, ceiling, z + BACK * 0.5), Vector3(width + 0.24, 0.12, BACK + 0.12), paint)
	geo.box(Vector3(0, ceiling * 0.5, z + BACK), Vector3(width + 0.24, ceiling, 0.14), back)
	geo.box(Vector3(0, 0.49, z + BACK - 0.08), Vector3(width, 0.95, 0.08), dado)
	geo.box(Vector3(0, 0.98, z + BACK - 0.11), Vector3(width, 0.055, 0.10), paint)
	for direction: int in [-1, 1]:
		geo.box(Vector3(direction * (width * 0.5 + 0.045), ceiling * 0.5, z + BACK * 0.5),
			Vector3(0.20, ceiling, BACK + 0.14), back)
	var jamb := Color("#504a3fba")
	geo.box(Vector3(door_x, 1.16, z + BACK - 0.12), Vector3(1.34, 2.30, 0.12), jamb)
	geo.box(Vector3(door_x, 1.12, z + BACK - 0.195), Vector3(1.13, 2.19, 0.055), paint.darkened(0.26))
	geo.box(Vector3(door_x, 1.58, z + BACK - 0.23), Vector3(0.45, 0.44, 0.032), jamb)
	geo.box(Vector3(door_x + 0.40, 1.05, z + BACK - 0.26), Vector3(0.15, 0.045, 0.076), BRASS)


static func stations(parent: Node3D, streamer: Node3D, models: Dictionary, geometry, finish: Material,
		facade: Transform3D, width: float, tenant: int) -> void:
	var bays := clampi(roundi(width / 4.75), 1, 12)
	var entrance := (floori(bays * 0.5) + 0.5) * width / bays - width * 0.5
	for section in 2:
		var left := -width * 0.5 + 0.28 if section == 0 else entrance + 1.13
		var right := entrance - 1.13 if section == 0 else width * 0.5 - 0.28
		var key := Vector2i(tenant, section)
		if not models.has(key):
			var shop = geometry.new()
			_fit(shop, tenant, section == 1)
			var mesh: ArrayMesh = shop.finish(finish)
			mesh.resource_name = "Retail_%s_%d" % [NAMES[tenant], section]
			models[key] = mesh
		var pose := facade.translated_local(Vector3((left + right) * 0.5, 0, 0))
		pose.basis = pose.basis.scaled_local(Vector3((right - left) / 8.0, 1, 1))
		var display: ArrayMesh = models[key]
		if streamer:
			# Small groups keep the culling origin on the shop's street.
			var block := Vector2i((Vector2(pose.origin.x, pose.origin.z) / 56.0).floor())
			streamer.register_instance("Retail_%d_%d_%d_%d" % [tenant, section, block.x, block.y],
				display, pose, DISPLAY_DISTANCE)
		else:
			var instance := MeshInstance3D.new()
			instance.mesh = display
			instance.transform = pose
			instance.visibility_range_end = DISPLAY_DISTANCE
			parent.add_child(instance)


static func _fit(g, tenant: int, service: bool) -> void:
	var accent: Color = ACCENTS[tenant]
	for x: float in [-2.05, 2.05]:
		g.rod(Vector3(x, 2.94, 1.92), Vector3(x, 3.70, 1.92), 0.018, IRON, 6)
		_vessel(g, Vector3(x, 2.83, 1.92), [Vector2(0.29,0), Vector2(0.30,0.04),
			Vector2(0.17,0.17), Vector2(0.055,0.20)], Vector2.ONE, accent, 12)
		_vessel(g, Vector3(x, 2.825, 1.92), [Vector2(0,0), Vector2(0.25,0.008)], Vector2.ONE, BULB, 12)
	var poster_x := 2.54 if service else -2.54
	var sign := Vector3(poster_x, 2.15, BACK - 0.19)
	g.box(sign, Vector3(1.60, 1.71, 0.09), WALNUT)
	_print(g, sign + Vector3.FORWARD * 0.052, Vector2(1.49, 1.60), tenant if service else 9 + tenant % 7)
	var rack := Vector3(-0.88 if service else 0.88, 0, 4.92)
	if tenant in [1, 5, 7]:
		_bookshop(g, rack, tenant, service)
	elif tenant in [2, 3]:
		_studio(g, rack, tenant, service)
	elif tenant == 4 or tenant == 8:
		_foodshop(g, rack, tenant == 4, service)
	else:
		_kitchen(g, rack, tenant == 6, service)
	if service:
		var at := Vector3(-0.56, 0, 2.55)
		_counter(g, at, 4.1, accent)
		g.box(at + Vector3(-1.30,1.02,0.03), Vector3(0.64,0.085,0.40), INK)
		g.box(at + Vector3(-1.30,1.15,0.11), Vector3(0.48,0.28,0.075), IRON)
		g.box(at + Vector3(-1.30,1.15,0.065), Vector3(0.41,0.20,0.016), Color("#93a99a"))
	else:
		var center := Vector3(0.35, 0, 1.72)
		if tenant in [1, 5, 7]:
			_media_table(g, center, tenant)
		elif tenant in [3, 2]:
			_pottery_table(g, center, tenant == 3)
		elif tenant in [4, 8]:
			_food_table(g, center, tenant == 4)
		else:
			_seats(g, center, accent)


static func _counter(g, floor_at: Vector3, width: float, accent: Color) -> void:
	g.box(floor_at + Vector3.UP*0.49, Vector3(width,0.83,0.86), accent)
	g.box(floor_at + Vector3.UP*0.12, Vector3(width-0.10,0.15,0.77), WALNUT)
	g.box(floor_at + Vector3.UP*0.92, Vector3(width+0.12,0.105,0.99), OAK)
	for i in 12:
		var x := width * ((i+0.5)/12.0 - 0.5)
		g.box(floor_at+Vector3(x,0.53,-0.435), Vector3(0.032,0.61,0.030), OAK)


static func _shelving(g, at: Vector3, levels: Array, width: float) -> void:
	g.box(at + Vector3(0,1.47,0.25), Vector3(width,2.77,0.09), WALNUT)
	for sign_x: int in [-1,1]:
		g.box(at + Vector3(sign_x*(width*0.5-0.044),1.46,0.02), Vector3(0.086,2.78,0.57), OAK)
	g.box(at + Vector3(0,0.20,0.035), Vector3(width - 0.12,0.305,0.48), WALNUT)
	for level: float in levels:
		g.box(at + Vector3.UP*level, Vector3(width,0.068,0.60), OAK)
		g.box(at + Vector3(0,level-0.035,-0.185), Vector3(width*0.95,0.021,0.054), BULB)


static func _bookshop(g, at: Vector3, tenant: int, service: bool) -> void:
	var levels := [0.46,1.01,1.57,2.15]
	_shelving(g, at, levels, 4.60)
	for shelf in levels.size():
		var y: float = levels[shelf] + 0.034
		for group in 7:
			var start := (group - 3.5) * 0.62 + 0.07
			if (group + shelf) % 6 == 1:
				var jacket := at + Vector3(start + 0.24, y + 0.21, -0.15)
				g.box(jacket, Vector3(0.33, 0.42, 0.07), WALNUT)
				_print(g, jacket + Vector3.FORWARD * 0.038, Vector2(0.32,0.408), 9 + (group + shelf + tenant) % 7)
				continue
			if (group + shelf * 3) % 7 == 4:
				for flat in 4:
					g.box(at + Vector3(start + 0.22, y + 0.022 + flat * 0.044, -0.08 + flat * 0.009),
						Vector3(0.37 - (flat % 2) * 0.08, 0.042, 0.32), JACKETS[(flat + shelf) % 7])
				continue
			var x := start
			for i in 6 + group % 2:
				var width := 0.037 + ((i + group * 2 + shelf) % 5) * 0.009
				var h := 0.22 + ((i * 3 + shelf + group) % 6) * 0.029
				var color: Color = JACKETS[(i * 3 + shelf * 2 + group + tenant) % JACKETS.size()]
				var item := at + Vector3(x + width * 0.5, y + h * 0.5, -0.09 + (i % 3) * 0.014)
				g.box(item, Vector3(width, h, 0.27), color)
				g.box(item + Vector3(0,h * 0.27,-0.139), Vector3(width * 0.76,0.018,0.009), PORCELAIN)
				x += width + 0.007
	if service:
		for i in 3:
			var title := at+Vector3((i-1)*1.12,2.57,-0.165)
			g.box(title,Vector3(0.40,0.48,0.056),INK)
			_print(g,title+Vector3.FORWARD*0.033,Vector2(0.38,0.46),9+(i+tenant)%7)


static func _media_table(g, at: Vector3, tenant: int) -> void:
	_counter(g, at, 3.60, ACCENTS[tenant])
	for i in 5:
		var x := (i-2)*0.62
		for j in 3:
			g.box(at+Vector3(x,0.998+j*0.051,-0.025+j*0.008),Vector3(0.47,0.048,0.34),JACKETS[(i+j)%7])
		var cover := at+Vector3(x,1.34,0.22)
		g.box(cover,Vector3(0.45,0.50,0.055),WALNUT)
		_print(g,cover+Vector3.FORWARD*0.031,Vector2(0.44,0.48),9+(i+tenant)%7)
	if tenant == 7:
		for x: float in [-1.12,1.12]:
			var disc := at+Vector3(x,1.49,0.38)
			g.rod(disc,disc+Vector3.FORWARD*0.028,0.255,INK,20)


static func _foodshop(g, at: Vector3, bakery: bool, service: bool) -> void:
	if service and bakery:
		g.box(at+Vector3(0,1.08,0.03),Vector3(3.43,2.12,0.86),Color("#c4ad91"))
		for side: int in [-1,1]:
			var face := at+Vector3(side*0.82,1.37,-0.433)
			g.box(face,Vector3(1.37,0.73,0.11),IRON)
			g.box(face+Vector3(0,0.023,-0.065),Vector3(1.10,0.43,0.035),Color("#493f35"))
			g.box(face+Vector3(0,0.31,-0.118),Vector3(1.05,0.043,0.068),BRASS)
		g.box(at+Vector3(0,2.26,0.03),Vector3(3.77,0.22,1.03),IRON)
		return
	var levels := [0.57, 1.28, 2.02]
	_shelving(g, at, levels, 4.59)
	for j in levels.size():
		for i in 7:
			var p := at + Vector3((i - 3) * 0.59, levels[j] + 0.035, -0.075)
			if bakery:
				if j == 0 and i in [2, 5]:
					g.box(p + Vector3.UP * 0.018, Vector3(0.52, 0.036, 0.36), IRON)
					for s in 3:
						_loaf(g, p + Vector3((s - 1) * 0.155, 0.037, 0.008 * s), 1, 0.52)
				elif j == 2 and i in [0, 3, 6]:
					_baguette_basket(g, p)
				else:
					_loaf(g, p, (i + j) % 3)
			else:
				match posmod(i + j * 3 + int(service) * 2, 6):
					0, 1:
						_paper_bag(g, p, 0.32 + 0.07 * (i % 3))
					2:
						for side: int in [-1, 1]:
							_bottle(g, p + Vector3.RIGHT * side * 0.10, i + j)
					3:
						for layer in 2:
							g.box(p + Vector3(0.027 * layer, 0.073 + 0.14 * layer, 0),
								Vector3(0.43 - 0.06 * layer, 0.14, 0.32), JACKETS[(i + j + layer) % 7])
					_:
						_jar(g, p, 0.132, 0.27 + 0.09 * (i % 2), JACKETS[(i + 2 * j) % 7])


static func _food_table(g, at: Vector3, bakery: bool) -> void:
	_counter(g,at,3.8,ACCENTS[4 if bakery else 8])
	for i in 3:
		var center := at+Vector3((i-1)*1.18,0.99,0.025)
		var rise := 0.09 if bakery else 0.25
		var low := center + Vector3(0, 0.035, -0.32)
		var high := center + Vector3(0, rise, 0.32)
		var side := Vector3.RIGHT * 0.545
		g.quad(low - side, low + side, high + side, high - side, WALNUT)
		g.box(low, Vector3(1.12, 0.054, 0.042), OAK)
		g.box(high, Vector3(1.12, 0.075, 0.045), OAK)
		for hand: int in [-1, 1]:
			g.rod(low + hand * side, high + hand * side, 0.027, OAK, 6)
		for row in 2:
			for col in (2 if bakery else 4):
				var spacing := 0.49 if bakery else 0.225
				var x := (col-(0.5 if bakery else 1.5))*spacing
				var depth := (row - 0.5) * 0.29
				var p := center + Vector3(x, lerpf(0.035, rise, (depth + 0.32) / 0.64), depth)
				if bakery:
					if i == 2 and row == 1 and col == 0:
						_baguette_basket(g, p)
					else:
						_loaf(g, p, (i + row) % 3, 0.86)
				else:
					var pigment: Color = [Color("#cb8540"),Color("#bd5343"),Color("#849b4c")][i]
					_vessel(g,p,[Vector2(0.035,0),Vector2(0.112,0.072),Vector2(0.10,0.168),Vector2(0.035,0.219)],
						Vector2.ONE,pigment.lightened((col%2)*0.07),8)
					g.rod(p+Vector3.UP*0.20,p+Vector3(0.012,0.251,0),0.009,WALNUT,5)


static func _loaf(g, at: Vector3, variant: int, scale_value := 1.0) -> void:
	var crust: Color = [Color("#ab6738"), Color("#c48644"), Color("#bc925c")][variant]
	if variant == 1:
		for fold in 7:
			var arc := (fold - 3) / 3.0
			var bulk := 1.0 - 0.53 * absf(arc)
			var center := at + Vector3(arc * 0.175, 0, arc * arc * -0.085) * scale_value
			_vessel(g, center, [Vector2(0.035,0), Vector2(0.073,0.045) * bulk * scale_value,
				Vector2(0.048,0.097) * bulk * scale_value, Vector2(0,0.103) * bulk * scale_value],
				Vector2(0.85, 1.25), crust.lightened(0.06 * (fold % 2)), 8)
		return
	var profile := []
	for point: Vector2 in [Vector2(0.11, 0), Vector2(0.15, 0.045), Vector2(0.14, 0.11),
			Vector2(0.095, 0.165), Vector2(0, 0.186)]:
		profile.append(point * scale_value)
	var aspect := Vector2(1.64, 0.84) if variant == 0 else Vector2(1.03, 1.04)
	_vessel(g, at, profile, aspect, crust, 12)
	for i in (3 if variant == 0 else 2):
		var offset := (i - 1) * 0.07
		var mark := at + Vector3(offset, 0.178 - absf(offset) * 0.22, -0.023) * scale_value
		g.rod(mark, mark + Vector3(0.034, 0, 0.059) * scale_value, 0.012 * scale_value, Color("#ead2a0"), 5)


static func _baguette_basket(g, at: Vector3) -> void:
	_vessel(g, at, [Vector2(0.13,0), Vector2(0.175,0.14), Vector2(0.16,0.17)],
		Vector2(1.19, 0.81), WALNUT, 10)
	for i in 4:
		var start := at + Vector3((i - 1.5) * 0.056, 0.11, 0.015 * (i % 2))
		var end := start + Vector3((i - 1.5) * 0.058, 0.36 + 0.06 * (i % 3), 0.039)
		var axis := end - start
		g.rod(start, end, 0.045, Color("#c88e4c"), 9)
		g.rod(end, end + axis * 0.06, 0.034, Color("#d3a462"), 9)
		for cut in 3:
			var score := start + axis * (0.32 + cut * 0.22) + Vector3.FORWARD * 0.039
			g.rod(score, score + Vector3(0.044, 0.018, 0), 0.008, Color("#f0dbaf"), 5)


static func _paper_bag(g, at: Vector3, height: float) -> void:
	var kraft := Color("#b38a58")
	g.box(at + Vector3.UP * height * 0.43, Vector3(0.32, height * 0.86, 0.20), kraft)
	var front := at + Vector3(0, height * 0.86, -0.10)
	var back := front + Vector3.BACK * 0.20
	var seam := at + Vector3(0.008, height, 0.013)
	var side := Vector3.RIGHT * 0.16
	g.quad(front - side, front + side, seam + side, seam - side, kraft.lightened(0.12))
	g.quad(seam - side, seam + side, back + side, back - side, kraft.darkened(0.07))
	g.face(front + side, back + side, seam + side, kraft.darkened(0.18))
	g.face(back - side, front - side, seam - side, kraft.darkened(0.18))
	g.box(seam, Vector3(0.33, 0.029, 0.027), kraft.darkened(0.11))
	_print(g, at + Vector3(0, height * 0.42, -0.103), Vector2(0.16, 0.17), 8)


static func _bottle(g, at: Vector3, seed_value: int) -> void:
	var glass := Color("#50694780") if seed_value % 2 == 0 else Color("#92603e80")
	_vessel(g, at, [Vector2(0.070, 0), Vector2(0.078, 0.023), Vector2(0.078, 0.27),
		Vector2(0.038, 0.34), Vector2(0.033, 0.435)], Vector2.ONE, glass, 10)
	g.rod(at + Vector3.UP * 0.432, at + Vector3.UP * 0.463, 0.038, BRASS, 8)
	_print(g, at + Vector3(0, 0.15, -0.079), Vector2(0.09, 0.12), 8)


static func _jar(g, at: Vector3, radius: float, height: float, color: Color, brand := 8) -> void:
	_vessel(g,at,[Vector2(radius*0.81,0),Vector2(radius,0.04),Vector2(radius,height*0.81),
		Vector2(radius*0.79,height*0.88),Vector2(radius*0.79,height)],Vector2.ONE,color,10)
	_vessel(g,at+Vector3.UP*(height-0.025),[Vector2(radius*0.83,0),Vector2(radius*0.83,0.038),
		Vector2(0,0.039)],Vector2.ONE,BRASS,10)
	_print(g, at + Vector3(0,height*0.46,-radius*1.005),Vector2(radius*1.20,height*0.44),brand)


static func _studio(g, at: Vector3, tenant: int, service: bool) -> void:
	var levels := [0.52,1.34,2.15]
	_shelving(g,at,levels,4.6)
	for j in levels.size():
		for i in 6:
			var base := at+Vector3((i-2.5)*0.66,levels[j]+0.035,-0.015)
			_vase(g,base,i+j+(1 if service else 0),tenant==3 and (i+j)%3==0)


static func _pottery_table(g, at: Vector3, floral: bool) -> void:
	var accent: Color = ACCENTS[3 if floral else 2]
	_counter(g,at,3.72,accent)
	for i in 5:
		_vase(g,at+Vector3((i-2)*0.65,0.98,0.04),i,floral)


static func _vase(g, at: Vector3, style: int, stems: bool) -> void:
	var glaze := Color(JACKETS[style%7],0.5)
	var width := 0.14 + (style%3)*0.027
	var height := 0.28 + (style%4)*0.049
	_vessel(g,at,[Vector2(width*0.52,0),Vector2(width*0.94,height*0.18),Vector2(width,height*0.41),
		Vector2(width*0.76,height*0.72),Vector2(width*0.42,height),Vector2(width*0.46,height+0.019)],
		Vector2.ONE,glaze,12)
	if stems:
		for j in 4:
			var end := at+Vector3((j-1.5)*0.078,height+0.20+0.061*((style+j)%3),(j%2-0.5)*0.115)
			g.rod(at+Vector3.UP*(height-0.01),end,0.010,Color("#61774d"),5)
			_vessel(g,end,[Vector2(0.018,0),Vector2(0.067,0.028),Vector2(0.043,0.072)],
				Vector2.ONE,JACKETS[(style+j)%7].lightened(0.16),6)


static func _kitchen(g, at: Vector3, noodles: bool, service: bool) -> void:
	_shelving(g,at,[0.58,1.36,2.15],4.6)
	for row in 2:
		for i in 7:
			var p := at+Vector3((i-3)*0.55,0.614+row*0.78,-0.05)
			if noodles or i%3==0:
				_vessel(g,p,[Vector2(0.075,0),Vector2(0.18,0.105),Vector2(0.20,0.16),
					Vector2(0.173,0.16),Vector2(0.035,0.041)],Vector2.ONE,PORCELAIN,12)
			else:
				_jar(g,p,0.141,0.32,ACCENTS[0].lightened(0.11*(i%3)),0)
	if service:
		g.box(at+Vector3(0.45,1.02,-0.64),Vector3(2.42,0.82,0.65),IRON)
		g.box(at+Vector3(0.45,1.44,-0.64),Vector3(2.5,0.075,0.71),WALNUT)
		for i in 3:
			_jar(g,at+Vector3((i-1)*0.47+0.45,1.48,-0.64),0.17,0.38,PORCELAIN,6 if noodles else 0)


static func _seats(g, at: Vector3, accent: Color) -> void:
	for i in 2:
		var table := at+Vector3((i-0.5)*2.65,0,0.39*(i%2))
		_vessel(g,table,[Vector2(0.32,0.05),Vector2(0.065,0.12),Vector2(0.055,0.75)],Vector2.ONE,IRON,10)
		_vessel(g,table+Vector3.UP*0.74,[Vector2(0.56,0),Vector2(0.565,0.075),Vector2(0,0.077)],Vector2.ONE,OAK,16)
		for side: int in [-1,1]:
			var seat := table+Vector3(side*0.71,0,0.02)
			g.box(seat+Vector3.UP*0.46,Vector3(0.40,0.085,0.46),WALNUT)
			g.box(seat+Vector3(side*0.18,0.70,0),Vector3(0.066,0.43,0.44),accent)
			for z: float in [-0.16,0.16]:
				for x: float in [-0.15,0.15]:
					g.rod(seat+Vector3(x,0.055,z),seat+Vector3(x*0.90,0.44,z*0.90),0.026,IRON,6)


static func _print(g, at: Vector3, size: Vector2, tile: int) -> void:
	var corner := Vector2(tile%4, floori(tile/4.0))*0.25
	var offsets := [Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(0.5,0.5),Vector2(-0.5,0.5)]
	var uv := [Vector2.ONE,Vector2(0,1),Vector2.ZERO,Vector2(1,0)]
	var surface: SurfaceTool = g.surface
	surface.set_normal(Vector3.FORWARD)
	surface.set_color(Color.WHITE)
	for i: int in [0,1,2,0,2,3]:
		var point: Vector2 = offsets[i]*size
		surface.set_uv(corner+Vector2.ONE*0.003+uv[i]*0.244)
		surface.add_vertex(at+Vector3(point.x,point.y,0))
	surface.set_uv(Vector2.ZERO)


static func _vessel(g, at: Vector3, profile: Array, scale_xz: Vector2, tint: Color, sides: int) -> void:
	var surface: SurfaceTool = g.surface
	surface.set_color(tint)
	# Per-ring normals keep round pottery, bread and fruit smooth in the near view.
	for j in range(profile.size()-1):
		var lo: Vector2 = profile[j]
		var hi: Vector2 = profile[j+1]
		var down: Vector2 = profile[maxi(0,j-1)]
		var up: Vector2 = profile[mini(profile.size()-1,j+2)]
		for i in sides:
			var vertices := [0,1,2,0,2,3]
			if is_zero_approx(lo.x):
				vertices = [0,2,3]
			elif is_zero_approx(hi.x):
				vertices = [0,1,2]
			for idx: int in vertices:
				var ring := hi if idx>=2 else lo
				var tangent := up-lo if idx>=2 else hi-down
				var a := TAU*(i+(1 if idx in [1,2] else 0))/sides
				var radial := Vector2(cos(a),sin(a))
				surface.set_normal(Vector3(radial.x*tangent.y/scale_xz.x,-tangent.x,radial.y*tangent.y/scale_xz.y).normalized())
				surface.add_vertex(at+Vector3(radial.x*ring.x*scale_xz.x,ring.y,radial.y*ring.x*scale_xz.y))
