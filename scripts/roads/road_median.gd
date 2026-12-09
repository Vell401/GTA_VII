extends RefCounted

const Profile := preload("res://scripts/roads/northspan_profile.gd")
const Survey := preload("res://scripts/roads/road_survey.gd")

## A planted bed follows the same survey as the carriageway. The stone rim
## retains the workshop kerb's 55 mm bevel and 280 mm width at the noses.
static func build(root: Node3D, port: Survey.Port, start: float, end: float, height: Callable) -> void:
	var half := minf(1.34, (end - start) * .25)
	var length := end - start
	var stations := PackedFloat32Array([0])
	for k in range(1, 9):
		stations.append(half * (1.0 - cos(k * PI / 16.0)))
	var straight := maxi(1, ceili((length - 2 * half) / 4.0))
	for k in range(1, straight + 1):
		stations.append(lerpf(half, length - half, k / float(straight)))
	for k in range(1, 9):
		stations.append(length - half * (1.0 - sin(k * PI / 16.0)))
	var curb := SurfaceTool.new()
	var soil := SurfaceTool.new()
	curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	curb.set_material(Profile.material(Profile.CURB))
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("#675b48")
	earth.roughness = 1.0
	soil.set_material(earth)
	var prev := PackedVector3Array()
	for s in stations:
		var tip := minf(s, length - s)
		var h := half if tip >= half else sqrt(maxf(0, half * half - (half - tip) * (half - tip)))
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-h, .015), Vector2(-h, .19), Vector2(-h * .96, Profile.MEDIAN_RISE),
				Vector2(-h * .80, Profile.MEDIAN_RISE), Vector2(-h * .76, Profile.MEDIAN_RISE - .025),
				Vector2(h * .76, Profile.MEDIAN_RISE - .025), Vector2(h * .80, Profile.MEDIAN_RISE),
				Vector2(h * .96, Profile.MEDIAN_RISE), Vector2(h, .19), Vector2(h, .015)]:
			var station := start - port.chainage + s
			var at := port.at + port.along * station + port.right * p.x
			var y: float = height.call(at.x, at.y)
			row.append(Vector3(at.x, y + port.rise(station) + Profile.EDGE_LEVEL + p.y, at.y))
		if not prev.is_empty():
			for i in range(row.size() - 1):
				var surface := soil if i == 4 else curb
				for vertex: Vector3 in [prev[i], row[i], row[i + 1], prev[i], row[i + 1], prev[i + 1]]:
					surface.set_uv(Vector2(vertex.x, vertex.z) * .36)
					surface.add_vertex(vertex)
		prev = row
	curb.generate_normals()
	soil.generate_normals()
	curb.index()
	soil.index()
	var mesh := curb.commit()
	soil.commit(mesh)
	var item := MeshInstance3D.new()
	item.name = "PlantedMedian"
	item.mesh = mesh
	root.add_child(item, true)
	item.create_trimesh_collision()
	var body := item.get_child(0) as StaticBody3D
	body.collision_layer = 1 | Profile.PHYSICS_LAYER
