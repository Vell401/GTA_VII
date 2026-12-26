extends RefCounted

## A metre-based distance map for shallow water. Only cells in a narrow band
## along the outline need exact distances. Large bays have the same material
## as the open sea, and a long triangle between inlets cannot stretch a wave.
const DEPTH_RANGE := 60.0
const LONG_SIDE := 1664
const RESOLUTION := 2.5
const SEA := preload("res://shaders/shore_water.gdshader")
const BEACH := preload("res://shaders/shore_bank.gdshader")


static func apply(ground: Node3D, plateau: ShaderMaterial, outline: PackedVector2Array) -> void:
	if outline.size() < 3:
		plateau.set_shader_parameter("shore_distance", null)
		plateau.set_shader_parameter("shore_metres", 0.0)
		return
	var ocean := ground.get_node_or_null(^"Island/Ocean") as MeshInstance3D
	var bank := ground.get_node_or_null(^"Island/Foreshore") as MeshInstance3D
	# Editing bridges preserves the sea. A sculpting brush can replace just
	# the bank. Both materials are ordinary resources in an exported district.
	if ocean and not ocean.material_override:
		var water := ShaderMaterial.new()
		water.resource_name = "Coastal water"
		water.shader = SEA
		var field := distances(outline)
		var texture := ImageTexture.create_from_image(field.image)
		for surface: ShaderMaterial in [water, plateau]:
			surface.set_shader_parameter("shore_metres", DEPTH_RANGE)
			surface.set_shader_parameter("shore_region", field.region)
			surface.set_shader_parameter("shore_distance", texture)
		ocean.material_override = water
	if bank and not bank.material_override:
		var sand := ShaderMaterial.new()
		sand.resource_name = "Tidal sand"
		sand.shader = BEACH
		sand.set_shader_parameter("albedo_map", preload("res://assets/surfaces/sand_albedo.jpg"))
		sand.set_shader_parameter("normal_map", preload("res://assets/surfaces/sand_normal.jpg"))
		bank.material_override = sand


static func distances(outline: PackedVector2Array) -> Dictionary:
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		bounds = bounds.expand(p)
	var pitch := maxf(RESOLUTION, (bounds.size[bounds.size.max_axis_index()] + DEPTH_RANGE * 2) / (LONG_SIDE - 4))
	bounds = bounds.grow(DEPTH_RANGE + pitch * 1.5)
	var size := Vector2i((bounds.size / pitch).ceil())
	var pixels := PackedByteArray()
	pixels.resize(size.x * size.y)
	pixels.fill(255)
	var origin := bounds.position + Vector2.ONE * pitch * .5
	var radius := DEPTH_RANGE / pitch
	var scale := 255.0 / radius
	var a := (outline[-1] - origin) / pitch
	for point in outline:
		var b := (point - origin) / pitch
		# Split long diagonal chords so even a rectangular full-map plan
		# visits only its perimeter. Adjacent spans share the same segment.
		var count := maxi(1, ceili(a.distance_to(b) / radius))
		var start := a
		for i in count:
			var end := a.lerp(b, (i + 1.0) / count)
			var box := Rect2(start, Vector2.ZERO).expand(end).grow(radius)
			var low := Vector2i(box.position.ceil()).maxi(0)
			var high := Vector2i(box.end.floor()).min(size - Vector2i.ONE)
			for y in range(low.y, high.y + 1):
				var index := y * size.x + low.x
				for x in range(low.x, high.x + 1):
					var p := Vector2(x, y)
					var near := Geometry2D.get_closest_point_to_segment(p, a, b)
					var distance := roundi(p.distance_to(near) * scale)
					if distance < pixels[index]:
						pixels[index] = distance
					index += 1
			start = end
		a = b
	var img := Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, pixels)
	return {"image": img, "region": Vector4(bounds.position.x, bounds.position.y, size.x * pitch, size.y * pitch)}
