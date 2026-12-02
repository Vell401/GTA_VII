extends RefCounted

const Geometry := preload("res://scripts/buildings/building_builder.gd").Geometry
const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Streamer := preload("res://scripts/world/city_streamer.gd")

var group := Node3D.new()
var shell := Geometry.new()
var furniture := Geometry.new()
var lenses := Geometry.new()
var paving := Geometry.new()
var lamps: Array[Dictionary] = []
var roof_faces := PackedVector3Array()
var footprint: Rect2
var body := StaticBody3D.new()
var aprons: Array[Dictionary] = []
var linked_paving: Array[Rect2] = []


func _init(parent: Node3D, title: String, origin: Vector2, angle: float, level_area: Rect2) -> void:
	group.name = title
	group.transform = Transform3D(Basis(Vector3.UP, angle),
		Vector3(origin.x, Terrain.surface_at(origin.x, origin.y) + 0.249, origin.y))
	parent.add_child(group)
	body.name = "WallsAndFloors"
	group.add_child(body)
	footprint = level_area


static func finishes() -> Dictionary:
	var walls := ShaderMaterial.new()
	walls.shader = preload("res://scripts/buildings/architecture.gdshader")
	walls.set_shader_parameter("plaster_map", Surfaces.PLASTER)
	walls.set_shader_parameter("plaster_normal", Surfaces.PLASTER_NORMAL)
	walls.set_shader_parameter("brick_map", Surfaces.BRICK)
	walls.set_shader_parameter("brick_normal", Surfaces.BRICK_NORMAL)
	var glass := StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.23
	glass.metallic_specular = 0.60
	var fittings := StandardMaterial3D.new()
	fittings.vertex_color_use_as_albedo = true
	fittings.vertex_color_is_srgb = true
	fittings.roughness = 0.65
	var bulb := ShaderMaterial.new()
	bulb.shader = preload("res://shaders/street_lamp_lens.gdshader")
	bulb.set_shader_parameter("lens_tint", Color("#e6d5aa"))
	bulb.set_shader_parameter("day_emission", 0.08)
	return {"walls": walls, "glass": glass, "fittings": fittings, "bulb": bulb,
		"paving": Surfaces.public_paving(0.52)}


func local_ground(at: Vector2, lift: float) -> Vector3:
	var world := group.transform * Vector3(at.x, 0, at.y)
	return Vector3(at.x, Terrain.surface_at(world.x, world.z) + lift - group.position.y, at.y)


func _paving_point(at: Vector2) -> Vector3:
	# Flush thresholds inside each hall. The exterior meets adjoining sidewalks at their
	# deck level and rolls down to the actual terrain along the exposed garden edges.
	var skirting := at.distance_to(at.clamp(footprint.position, footprint.end))
	var margin := 1.45
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var run := 0.0
		for i in 2:
			for area in linked_paving:
				if area.grow(0.005).has_point(at + dir * run):
					var corner := area.end if dir.x + dir.y > 0 else area.position
					run = maxf(run, (corner - at).dot(dir))
		margin = minf(margin, run)
	var lift := lerpf(0.026, 0.273, smoothstep(0.0, 1.45, margin))
	var vertex := local_ground(at, lift)
	vertex.y *= smoothstep(0.0, 3.0, skirting)
	return vertex


func pave(area: Rect2, tint: Color) -> void:
	aprons.append({"area": area, "color": tint})
	linked_paving.append(area)


func _lay_paving(area: Rect2, tint: Color) -> void:
	var columns := ceili(area.size.x / 2.4)
	var rows := ceili(area.size.y / 2.4)
	var step := area.size / Vector2(columns, rows)
	for z in rows:
		for x in columns:
			var a := area.position + Vector2(x, z) * step
			var b := a + step
			var color := tint.lightened(posmod(x * 13 + z * 7, 5) * 0.009)
			paving.quad(_paving_point(a), _paving_point(Vector2(b.x, a.y)),
				_paving_point(b), _paving_point(Vector2(a.x, b.y)), color)


# The sheet has a finished top, soffit and fascia. Only the walking surface needs physics.
func roof(left: float, right: float, eave: Vector2, ridge: Vector2, thick: float, tint: Color) -> void:
	var a := Vector3(left, eave.y, eave.x)
	var b := Vector3(right, eave.y, eave.x)
	var c := Vector3(right, ridge.y, ridge.x)
	var d := Vector3(left, ridge.y, ridge.x)
	roof_panel(a, b, c, d, thick, tint)


func roof_panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, thick: float, tint: Color) -> void:
	if (c - a).cross(b - a).y < 0:
		var swap := d
		d = b
		b = swap
	var down := Vector3.DOWN * thick
	shell.quad(a, b, c, d, tint)
	shell.quad(d + down, c + down, b + down, a + down, tint.darkened(0.15))
	for edge: Array in [[a, b], [b, c], [c, d], [d, a]]:
		shell.quad(edge[1], edge[0], edge[0] + down, edge[1] + down, tint)
	roof_faces.append_array(PackedVector3Array([a, b, c, a, c, d]))


func soffit_lamp(at: Vector3, width: float, direction: Vector3, reach: float) -> void:
	furniture.box(at, Vector3(width + 0.17, 0.13, 0.33), Color("#4c5a52"))
	lenses.box(at - Vector3.UP * 0.074, Vector3(width, 0.035, 0.22), Color.WHITE)
	lamps.append({"at": group.transform * (at - Vector3.UP * 0.12),
		"beam": group.basis * direction.normalized(), "scale": reach / 20.0, "boulevard": false,
		"energy": 3.25})


func letters(word: String, at: Vector3, angle: float, width: float, height: float, color: Color) -> void:
	var lettering := TextMesh.new()
	lettering.font = ThemeDB.fallback_font
	lettering.font_size = 48
	lettering.text = word
	lettering.depth = 0.0
	var bounds := lettering.get_aabb()
	var scale_value := minf(width / bounds.size.x, height / bounds.size.y)
	var basis := Basis(Vector3.UP, angle).scaled_local(Vector3.ONE * scale_value)
	var arrays := lettering.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normal := Basis(Vector3.UP, angle) * Vector3.BACK
	furniture.surface.set_color(color)
	furniture.surface.set_normal(normal)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		furniture.surface.add_vertex(at + basis * (vertices[index] - bounds.get_center()))


func finish(materials: Dictionary, streamer: Streamer) -> void:
	for apron in aprons:
		_lay_paving(apron.area, apron.color)
	var envelope := MeshInstance3D.new()
	envelope.name = "MasonryAndGlazing"
	envelope.mesh = shell.finish(materials.walls, materials.glass)
	group.add_child(envelope)
	var ground := MeshInstance3D.new()
	ground.name = "PublicPaving"
	ground.mesh = paving.finish(materials.paving)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(ground)
	_add_shape(ground.mesh.create_trimesh_shape(), Vector3.ZERO)
	if not roof_faces.is_empty():
		var pitched := ConcavePolygonShape3D.new()
		pitched.set_faces(roof_faces)
		pitched.backface_collision = true
		_add_shape(pitched, Vector3.ZERO)
	var boxes := {}
	for layer: Geometry in [shell, furniture]:
		for solid: Array in layer.solids:
			var size: Vector3 = solid[1]
			if not boxes.has(size):
				var box := BoxShape3D.new()
				box.size = size
				boxes[size] = box
			_add_shape(boxes[size], solid[0])

	var trim := furniture.finish(materials.fittings)
	lenses.surface.set_material(materials.bulb)
	lenses.surface.index()
	lenses.surface.commit(trim)
	trim.resource_name = str(group.name) + "Fittings"
	if streamer:
		streamer.register_instance(trim.resource_name, trim, group.transform, 198.0)
	else:
		var instance := MeshInstance3D.new()
		instance.mesh = trim
		instance.visibility_range_end = 198.0
		group.add_child(instance)


func _add_shape(shape: Shape3D, at: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	body.add_child(collision)
