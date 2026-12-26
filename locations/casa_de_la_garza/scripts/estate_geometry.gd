extends Node3D
## Batched estate geometry. Source dimensions are metres, Y is the finished courtyard level.
const Surfaces := preload("res://scripts/world/surface_materials.gd")
var colors := {
	"lime": "#efe2c4", "ochre": "#ce935b", "sandstone": "#dfbd8c", "pink": "#bb7762",
	"tile": "#b65537", "tile_light": "#cb7550", "tile_dark": "#914d38", "wood": "#714732",
	"walnut": "#47332b", "gold": "#cfa462", "iron": "#3e4543", "sage": "#638170",
	"teal": "#34736e", "cobalt": "#325781", "linen": "#efe3c9", "marine": "#31545c",
	"brick": "#ab7058", "earth": "#66533e", "leaf": "#52765b", "olive": "#89925f",
	"bloom": "#c34d77", "slate": "#43575a", "metal": "#829497", "light": "#ffdb95",
	"signal": "#6ce3c1", "paper": "#d9c690", "black": "#293631", "wine": "#a24a44"
}
var materials: Dictionary = {}
var batches: Dictionary = {}
var meshes: Dictionary = {}
var masonry: StaticBody3D:
	get:
		if not masonry:
			masonry = StaticBody3D.new()
		return masonry
var box_shapes: Dictionary = {}
var arch_shapes: Dictionary = {}
var fixed_shapes := 0
var furniture_frame := Transform3D.IDENTITY
var interior_detail := false
const ENTRY_LAYER := 1 << 8

func _init() -> void:
	meshes["box"] = BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.radial_segments = 12
	cyl.rings = 0
	cyl.height = 1.0
	meshes["cyl"] = cyl
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	meshes["sphere"] = sphere
	var vase := CylinderMesh.new()
	vase.bottom_radius = 0.33
	vase.top_radius = 0.50
	vase.height = 1.0
	vase.radial_segments = 12
	vase.rings = 0
	meshes["pot"] = vase

func begin() -> void:
	masonry.name = "EstateMasonry"
	add_child(masonry)
	for key: String in colors:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(colors[key])
		mat.roughness = 0.84
		if key in ["gold", "iron", "metal"]:
			mat.metallic = 0.48
			mat.roughness = 0.38
		if key in ["signal", "light"]:
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = 1.6
		materials[key] = mat
	for recipe: Array in [
		["lime", Color("#e8d7b8"), Surfaces.PLASTER, 0.52],
		["sandstone", Color("#cfb897"), Surfaces.PAVING, 0.58],
		["wood", Color("#9c7052"), Surfaces.DOCK_WOOD, 0.70]]:
		var finish_mat := ShaderMaterial.new()
		finish_mat.shader = preload("res://locations/casa_de_la_garza/scripts/estate_finish.gdshader")
		finish_mat.set_shader_parameter("tint",recipe[1])
		finish_mat.set_shader_parameter("finish_map",recipe[2])
		finish_mat.set_shader_parameter("frequency",recipe[3])
		finish_mat.set_shader_parameter("joints",recipe[0]=="sandstone")
		materials[recipe[0]] = finish_mat
	preload("res://locations/casa_de_la_garza/scripts/interior_materials.gd").install(self)

func shape_on(body: PhysicsBody3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	if not box_shapes.has(size):
		var shape := BoxShape3D.new()
		shape.size = size
		box_shapes[size] = shape
	var collision := CollisionShape3D.new()
	collision.shape = box_shapes[size]
	collision.transform = Transform3D(Basis.from_euler(rot),pos)
	if body == masonry:
		collision.transform = furniture_frame * collision.transform
	body.add_child(collision)

func piece(kind: String, p: Vector3, size: Vector3, material: String, rot := Vector3.ZERO) -> void:
	var is_small := kind in ["box","cyl","sphere","pot"] and size[size.max_axis_index()] < 1.65
	var pose := furniture_frame * Transform3D(Basis.from_euler(rot).scaled_local(size),p)
	var distance_group := ""
	if interior_detail:
		distance_group = "/room_" + _furnished_room(pose.origin)
	elif pose.origin.z > 20.0 and absf(pose.origin.x) < 23.0:
		distance_group = "/gate"
	elif is_small:
		distance_group = "/detail"
	var key := kind + "/" + material + distance_group
	if not batches.has(key):
		batches[key] = []
	batches[key].append(pose)

func _furnished_room(at: Vector3) -> String:
	if at.y < -0.5:
		if at.x < -12.56:
			return "bunker"
		if at.x > 12.64:
			return "glasshouse"
		return "studio"
	if at.z < -27.13 and at.x > -18.4 and at.x < -9.3:
		return "armory"
	if at.z >= -15.62:
		if at.x < 0:
			return "garage"
		return "archive" if at.z>8.05 else "library"
	if at.x < -28.42:
		return "bath"
	if at.x < -9.5:
		return "suite"
	return "kitchen" if at.x<9.5 else "sala"

func box(x: float, y: float, z: float, w: float, h: float, d: float, mat: String, solid := false, rot := Vector3.ZERO) -> void:
	var p := Vector3(x,y,z)
	var size := Vector3(w,h,d)
	piece("box", p, size, mat, rot)
	if solid:
		shape_on(masonry,size,p,rot)
		fixed_shapes += 1

func rod(a: Vector3, b: Vector3, width: float, material: String) -> void:
	var direction := b-a
	var axis := Quaternion(Vector3.UP,direction.normalized()).get_euler()
	piece("cyl",(a+b)*0.5,Vector3(width,direction.length(),width),material,axis)

func finish() -> void:
	for key: String in batches:
		var parts := key.split("/")
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[parts[0]]
		batch.instance_count = batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,batches[key][i])
		var display := MultiMeshInstance3D.new()
		display.multimesh = batch
		display.material_override = materials[parts[1]]
		if parts[1] in ["casement_glass","contact"]:
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if parts.size() > 2 and parts[2] == "gate":
			display.layers = ENTRY_LAYER
		elif parts.size() > 2:
			var room := parts[2].begins_with("room_")
			display.visibility_range_end = 85.0 if room else 210.0
			display.visibility_range_end_margin = 8.0 if room else 18.0
		display.name = "_".join(parts)
		add_child(display)
	batches.clear()

func label_at(words: String, pos: Vector3, height: float, ink: String, yaw := 0.0) -> void:
	var text := Label3D.new()
	text.text = words
	text.font_size = 64
	text.pixel_size = height / 64.0
	text.outline_size = 0
	text.modulate = Color(colors[ink])
	text.position = pos
	text.rotation.y = yaw
	text.double_sided = false
	text.visibility_range_end = maxf(34.0,height*270.0)
	add_child(text)

func lamp(p: Vector3, radius: float, energy: float, tint: Color) -> void:
	var source := OmniLight3D.new()
	source.position = p
	source.omni_range = radius
	source.light_color = tint
	source.light_energy = energy
	source.distance_fade_enabled = true
	source.distance_fade_begin = 64
	add_child(source)

## Voussoirs have a flat front, with radial joints and a real open intrados.
func arch(cx: float, z: float, bay: float, spring: float, depth: float, trim := "sandstone") -> void:
	var radius := bay / 2.0 - 0.39
	var key := "arch_%s_%s" % [bay,depth]
	var sectors := 15
	for j in sectors:
		var sector := key + "_" + str(j)
		if not meshes.has(sector):
			var points := PackedVector3Array()
			for dz in [-depth/2, depth/2]:
				for corner in [[j,radius],[j+1,radius],[j+1,radius+0.38],[j,radius+0.38]]:
					var t: float = PI * float(corner[0])/sectors
					points.append(Vector3(cos(t)*corner[1],sin(t)*corner[1],dz))
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for index in [0,2,1,0,3,2,4,5,6,4,6,7,0,5,4,0,1,5,1,6,5,1,2,6,2,7,6,2,3,7,3,4,7,3,0,4]:
				st.add_vertex(points[index])
			st.generate_normals()
			meshes[sector] = st.commit()
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			arch_shapes[sector] = shape
		var collider := CollisionShape3D.new()
		collider.shape = arch_shapes[sector]
		collider.position = Vector3(cx,spring,z)
		masonry.add_child(collider)
		piece(sector,Vector3(cx,spring,z),Vector3.ONE,trim if j % 3 != 1 else "ochre")
	for side: int in [-1,1]:
		var x := cx + side*(radius+0.195)
		box(x,spring/2,z,0.42,spring,depth,"lime",true)
		box(x,0.16,z,0.61,0.32,depth+0.14,"sandstone",true)
		box(x,spring-0.09,z,0.63,0.20,depth+0.14,trim)
	# The crown keeps a flying character outside the gallery roof.
	shape_on(masonry,Vector3(bay,0.32,depth),Vector3(cx,spring+radius+0.18,z))




