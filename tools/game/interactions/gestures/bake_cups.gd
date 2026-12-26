extends SceneTree

## Verify the two compressed props against their local originals. After
## importing the GLBs, run this script with -- --write to refresh both.
## Coffee comes from scripts/life/make_walker_models.py, handheld(0).
## The teal cup is the kitchen _mug in tools/vehicles/designs/mesa_suntrail.py.
const BOARDWALK := "res://assets/people/boardwalk.glb"
const MESA := "res://assets/vehicles/mesa_suntrail.glb"
const TAKEAWAY := "res://assets/people/boardwalk_takeaway.res"
const LIRIO := "res://assets/people/lirio_mug.res"
const CENTER := Vector3(.809, 1.668, 1.266)
const CROP := AABB(CENTER + Vector3(-.05, -.056, -.086), Vector3(.10, .112, .14))
const PAPER := {9: Color("#fff1d2"), 17: Color("#b56536"), 15: Color("#233948")}
var errors: Array[String] = []


func _initialize() -> void:
	var write := "--write" in OS.get_cmdline_user_args()
	_check(TAKEAWAY, false, 216, write)
	_check(LIRIO, true, 416, write)
	print("DRINK_PROPS_CHECK ", JSON.stringify({"errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _check(path: String, personal: bool, triangles: int, write: bool) -> void:
	var expected := _cup(personal)
	if not expected or expected.get_surface_count() != 1 or expected.surface_get_array_index_len(0) != triangles * 3:
		errors.append("Review the original prop before updating " + path)
		return
	if write and ResourceSaver.save(expected, path, ResourceSaver.FLAG_COMPRESS) != OK:
		errors.append("Could not save " + path)
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "RSCC":
		errors.append("Missing or uncompressed " + path)
		return
	var cup := ResourceLoader.load(path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if not cup or cup.get_surface_count() != 1 or not ResourceLoader.get_dependencies(path).is_empty() \
			or cup.surface_get_arrays(0) != expected.surface_get_arrays(0):
		errors.append("Geometry, vertex colours or dependencies changed in " + path)
		return
	var actual := cup.surface_get_material(0) as StandardMaterial3D
	var reference := expected.surface_get_material(0) as StandardMaterial3D
	if not actual or not actual.vertex_color_use_as_albedo or actual.cull_mode != reference.cull_mode \
			or not is_equal_approx(actual.roughness, reference.roughness) or actual.albedo_color != reference.albedo_color:
		errors.append("Material changed in " + path)
	print("DRINK_PROP ", path, " bytes=", file.get_length(), " triangles=", triangles, " size=", cup.get_aabb().size)


static func _cup(personal: bool) -> ArrayMesh:
	var scene: PackedScene = load(MESA if personal else BOARDWALK)
	if not scene:
		return null
	var source := scene.instantiate()
	var part := source.find_child("Interior" if personal else "Coffee", true, false) as MeshInstance3D
	if not part or not part.mesh:
		source.free()
		return null
	var arrays := part.mesh.surface_get_arrays(0)
	source.free()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .30 if personal else .72
	var result := ArrayMesh.new()
	if personal:
		# The teal cup on the kitchen worktop shares a draw with the
		# whole interior. Copy just its glaze, handle, gold foot and tea.
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0, indices.size(), 3):
			if not CROP.has_point(points[indices[i]]) or not CROP.has_point(points[indices[i+1]]) \
					or not CROP.has_point(points[indices[i+2]]):
				continue
			for j in 3:
				var k := indices[i + j]
				surface.set_normal(normals[k])
				surface.set_color(colors[k])
				surface.add_vertex(points[k] - CENTER)
		surface.index()
		result = surface.commit()
	else:
		# The original Boardwalk cup encodes paper, sleeve and lid as
		# wardrobe slots. Bake the dye once to keep it independent of C.
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var colors := PackedColorArray()
		for value in uv:
			if not PAPER.has(floori(value.x * 32.)):
				return null
			var dye: Color = PAPER[floori(value.x * 32.)]
			colors.append(dye.srgb_to_linear() * value.y)
		arrays[Mesh.ARRAY_COLOR] = colors
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not result or result.get_surface_count() != 1:
		return null
	material.resource_scene_unique_id = "Glaze" if personal else "Paper"
	result.surface_set_material(0, material)
	return result
