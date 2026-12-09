extends Node3D

const Earth := preload("res://locations/juniper_quay/harbor_earth.gdshader")
const PEAKS := [
	# Centre XZ, radius XZ, elevation in metres.
	[Vector2(-550, -595), Vector2(394, 315), 98.0],
	[Vector2(-234, -706), Vector2(372, 303), 136.0],
	[Vector2(94, -741), Vector2(450, 362), 112.0],
	[Vector2(456, -696), Vector2(398, 284), 149.0],
	[Vector2(760, -555), Vector2(396, 350), 115.0],
	[Vector2(688, -331), Vector2(237, 315), 74.0],
	[Vector2(763, -60), Vector2(230, 268), 63.0],
	[Vector2(828, 52), Vector2(229, 188), 45.0],
	[Vector2(-616, -165), Vector2(257, 204), 49.0],
	[Vector2(-663, -284), Vector2(273, 240), 72.0],
	[Vector2(-384, 666), Vector2(307, 161), 58.0],
	[Vector2(399, 668), Vector2(319, 170), 73.0],
]
const BOUNDS := AABB(Vector3(-945, -.04, -1105), Vector3(2103, 227, 1948))
const STEP := 12
const ORIGIN := Vector2(-948, -1116)
const COLUMNS := 178
const ROWS := 166


func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights := PackedFloat32Array()
	heights.resize(COLUMNS * ROWS)
	for z in ROWS:
		for x in COLUMNS:
			heights[z * COLUMNS + x] = _height(ORIGIN.x + x * STEP, ORIGIN.y + z * STEP)
	for z in range(1, ROWS - 2):
		for x in range(1, COLUMNS - 2):
			var top_left := z * COLUMNS + x
			var top_right := top_left + 1
			var bottom_left := top_left + COLUMNS
			var bottom_right := bottom_left + 1
			if maxf(maxf(heights[top_left], heights[top_right]), maxf(heights[bottom_left], heights[bottom_right])) <= 0.055:
				continue
			for index: int in [top_left, top_right, bottom_right, top_left, bottom_right, bottom_left]:
				var normal := Vector3(heights[index - 1] - heights[index + 1], 2.0 * STEP,
						heights[index - COLUMNS] - heights[index + COLUMNS]).normalized()
				@warning_ignore("integer_division")
				var column_row := Vector2(index % COLUMNS, index / COLUMNS)
				var point := ORIGIN + column_row * STEP
				surface.set_normal(normal)
				surface.add_vertex(Vector3(point.x, heights[index] - .035, point.y))
	surface.index()
	var landscape := MeshInstance3D.new()
	landscape.name = "CoastalFoothills"
	landscape.mesh = surface.commit()
	var soil := ShaderMaterial.new()
	soil.shader = Earth
	landscape.material_override = soil
	add_child(landscape)
	landscape.create_trimesh_collision()


static func _height(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var sum := 0.0
	for peak: Array in PEAKS:
		var center: Vector2 = peak[0]
		var radii: Vector2 = peak[1]
		var r := ((point - center) / radii).length_squared()
		var dome := maxf(0.0, 1.0 - r)
		sum += dome * dome * dome * float(peak[2])
	var ridge := sin(x * 0.022 + z * 0.010) * cos(z * 0.029) * 0.105
	var gullies := sin(x * 0.052 - z * 0.031) * cos(z * 0.053) * 0.036
	return sum * (0.94 + ridge + gullies)
