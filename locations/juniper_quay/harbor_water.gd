extends Node3D

const Profile := preload("res://locations/juniper_quay/harbor_profile.gd")
const WaterShader := preload("res://locations/juniper_quay/harbor_water.gdshader")
const EarthShader := preload("res://locations/juniper_quay/harbor_earth.gdshader")


func _ready() -> void:
	var shore := Profile.ring()
	var triangles := Geometry2D.triangulate_polygon(shore)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bed := SurfaceTool.new()
	bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset := PackedVector2Array()
	for i in shore.size():
		var point := shore[i]
		# The built quay is a retaining wall. The other banks fall more gently.
		var width := .20 if i in [2, 3] else 12.0
		inset.append(point.move_toward(Vector2.ZERO, width))
	for i in range(0, triangles.size(), 3):
		_face(water, _at(shore[triangles[i]], 0), _at(shore[triangles[i + 1]], 0),
				_at(shore[triangles[i + 2]], 0))
		_face(bed, _at(inset[triangles[i]], Profile.BED_LEVEL),
				_at(inset[triangles[i + 1]], Profile.BED_LEVEL), _at(inset[triangles[i + 2]], Profile.BED_LEVEL))
	for i in shore.size():
		var j := (i + 1) % shore.size()
		var a := _at(shore[i], Profile.BANK_TOP)
		var b := _at(shore[j], Profile.BANK_TOP)
		var bottom_a := _at(inset[i], Profile.BED_LEVEL)
		var bottom_b := _at(inset[j], Profile.BED_LEVEL)
		_face(bed, a, b, bottom_b)
		_face(bed, a, bottom_b, bottom_a)
	_mesh("Water", water.commit(), WaterShader).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var basin := _mesh("Basin", bed.commit(), EarthShader)
	basin.create_trimesh_collision()


func _mesh(title: String, surface: ArrayMesh, shader: Shader) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = shader
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = surface
	instance.material_override = material
	add_child(instance)
	return instance


static func _at(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)


static func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.y < 0:
		var other := c
		c = b
		b = other
		normal = -normal
	for vertex: Vector3 in [a, b, c]:
		tool.set_normal(normal)
		tool.add_vertex(vertex)
