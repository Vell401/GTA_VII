extends MultiMeshInstance2D

## Only the static lane lines. The draft, warnings, station labels and
## picking stay in the route tool and retain their screen-space precision.
const SHADER := preload("res://tools/city_editor/route_lines.gdshader")
# Same texture width and quads per instance as route_lines.gdshader.
const STRIDE := 1024
const QUADS_PER_PAGE := 1024
var _shader := ShaderMaterial.new()


func _init() -> void:
	_shader.shader = SHADER
	material = _shader
	show_behind_parent = true


func prepare(lines: Array[PackedVector3Array], ink: Color, arrows: bool, width := 1.45) -> void:
	var count := 0
	for line in lines:
		if line.size() >= 2:
			count += line.size()
	if not count:
		clear()
		return
	var height := ceili(count / float(STRIDE))
	var points := PackedVector4Array()
	points.resize(STRIDE * height)
	# XYZ are world coordinates. W is the remaining number of segments,
	# positive on the first point, negative inside the line, zero at the end.
	var cursor := 0
	for line in lines:
		if line.size() < 2:
			continue
		var first := cursor
		var last := first + line.size() - 1
		for p in line:
			var flag := last - cursor if cursor == first else cursor - last
			points[cursor] = Vector4(p.x, p.y, p.z, flag)
			cursor += 1
	var data := Image.create_from_data(STRIDE, height, false, Image.FORMAT_RGBAF, points.to_byte_array())
	_shader.set_shader_parameter("routes", ImageTexture.create_from_image(data))
	_shader.set_shader_parameter("point_count", count)
	_shader.set_shader_parameter("ink", ink)
	_shader.set_shader_parameter("line_width", width)
	# One segment and up to two arrow wings per point. The shader expands
	# one shared page using the vertex and instance IDs. Storing all six
	# vertices of every quad would cost 49 MiB just for the island car lanes.
	var quads := count * (3 if arrows else 1)
	_shader.set_shader_parameter("quad_count", quads)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector2Array()
	vertices.resize(6 * mini(quads, QUADS_PER_PAGE))
	vertices[0] = Vector2.ONE  # Keep a nonempty local rectangle.
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var ribbons := ArrayMesh.new()
	ribbons.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var pages := MultiMesh.new()
	pages.transform_format = MultiMesh.TRANSFORM_2D
	pages.mesh = ribbons
	pages.instance_count = ceili(float(quads) / QUADS_PER_PAGE)
	for i in pages.instance_count:
		pages.set_instance_transform_2d(i, Transform2D.IDENTITY)
	multimesh = pages


func clear() -> void:
	multimesh = null
	_shader.set_shader_parameter("routes", null)


func project(camera: Camera3D, size: Vector2) -> void:
	if not multimesh:
		return
	var bounds := AABB(Vector3.ZERO, Vector3(size.x, size.y, 1.0))
	if multimesh.custom_aabb != bounds:
		multimesh.custom_aabb = bounds
	var pose := camera.get_camera_transform()
	var forward := -pose.basis.z
	_shader.set_shader_parameter("view_projection", camera.get_camera_projection() * Projection(pose.affine_inverse()))
	_shader.set_shader_parameter("near_plane", Vector4(forward.x, forward.y, forward.z, -forward.dot(pose.origin) - camera.near))
	_shader.set_shader_parameter("canvas", size)
