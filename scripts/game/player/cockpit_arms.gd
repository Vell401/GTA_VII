extends MultiMeshInstance3D

## A close-up of the driver's actual sleeves and hands. Keep the existing
## weights, skin palette and joint texture, with no torso near the lens.
const Cast := preload("res://scripts/life/walker_batches.gd")
static var _variant: Shader
var _cloth: ShaderMaterial
var _pan := 0.
var _grips := Vector4.ZERO


static func prepare() -> void:
	if not _variant:
		_variant = Shader.new()
		_variant.code = "#define COCKPIT_ARMS\n#define WALKER_FADE\n" + Cast.CLOTHING.code
		_variant.get_shader_uniform_list()


func dress(body: MultiMeshInstance3D, person: Cast.Appearance) -> void:
	_cloth = body.material_override.duplicate(false)
	_cloth.shader = _variant
	material_override = _cloth
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.custom_aabb = body.multimesh.custom_aabb
	multimesh.mesh = _sleeves(body.multimesh.mesh)
	multimesh.instance_count = 1
	multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	multimesh.set_instance_custom_data(0, person.instance_data(0, 0., 0.))


func follow(grips: Vector4, orbit: float) -> void:
	var turn := smoothstep(1.025, 1.37, absf(orbit))
	if turn != _pan:
		_pan = turn
		_cloth.set_shader_parameter(&"side_view", turn)
	if _grips != grips:
		_grips = grips
		_cloth.set_shader_parameter(&"driver_grips", grips)
	visible = turn < 1.


func _sleeves(source: Mesh) -> ArrayMesh:
	# Keep only complete arm triangles. Disconnect the shoulder seam
	# from the invisible chest while preserving every elbow blend.
	var data := source.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var weights: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var thumb := PackedByteArray()
	var keep := PackedByteArray()
	thumb.resize(points.size())
	keep.resize(points.size())
	for i in points.size():
		var bone := floori(weights[i].x * 16.)
		if bone < 3 or bone > 6:
			continue
		keep[i] = 1
		if (bone == 3 or bone == 5) and floori(weights[i].y * 16.) == 1:
			weights[i].y = (bone + .5) / 16.
		if points[i].z < -.075 and points[i].y < .868 and floori(uv[i].x * 32.) == 0:
			thumb[i] = 1
	var subset := PackedInt32Array()
	var joins := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		if keep[a] and keep[b] and keep[c]:
			subset.append(a)
			subset.append(b)
			subset.append(c)
			if points[a].y < .875 and floori(uv[a].x * 32.) == 0:
				joins.append(i)
	# Each thumb is a separate connected strip. Mark it to the base
	# so the opposed bend never catches the edge of the index finger.
	var changed := true
	while changed:
		changed = false
		for i in joins:
			var a := indices[i]
			var b := indices[i+1]
			var c := indices[i+2]
			var n := thumb[a] + thumb[b] + thumb[c]
			if n > 0 and n < 3:
				thumb[a] = 1
				thumb[b] = 1
				thumb[c] = 1
				changed = true
	# Only the integer part of the second joint is used by skinning.
	# Keep this tag out of the instance colour path on Compatibility.
	for i in thumb.size():
		if keep[i]:
			weights[i].y = (floorf(weights[i].y * 16.) + (.8 if thumb[i] else .2)) / 16.
	data[Mesh.ARRAY_TEX_UV2] = weights
	data[Mesh.ARRAY_INDEX] = subset
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh
