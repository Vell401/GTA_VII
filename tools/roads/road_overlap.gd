extends RefCounted

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
const ROAD_SURFACE := "Fine charcoal road aggregate"
var _local_triangles := {}


func _collect(node: Node, pose: Transform3D, faces: PackedVector3Array) -> void:
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i)
			if not material or material.resource_name != ROAD_SURFACE:
				continue
			var data := mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for j in range(0, indices.size(), 3):
				if (pose.basis * normals[indices[j]]).y > .65:
					for k in 3:
						faces.append(pose * vertices[indices[j + k]])
	for child in node.get_children():
		_collect(child, pose * child.transform if child is Node3D else pose, faces)


func _triangles(id: String, pose: Transform3D) -> Array[Dictionary]:
	if not _local_triangles.has(id):
		var local := PackedVector3Array()
		var instance := Layout.instantiate_piece(id)
		_collect(instance, Transform3D.IDENTITY, local)
		instance.free()
		_local_triangles[id] = local
	var faces: PackedVector3Array = _local_triangles[id]
	var projected: Array[Dictionary] = []
	for i in range(0, faces.size(), 3):
		var a := pose * faces[i]
		var b := pose * faces[i + 1]
		var c := pose * faces[i + 2]
		var poly := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
		var bounds := Rect2(poly[0], Vector2.ZERO).expand(poly[1]).expand(poly[2])
		projected.append({"polygon": poly, "bounds": bounds, "plane": Plane(a, b, c)})
	return projected


static func _height(plane: Plane, at: Vector2) -> float:
	return (plane.d - plane.normal.x * at.x - plane.normal.z * at.y) / plane.normal.y


static func _bounds(id: String, pose: Transform3D) -> AABB:
	var limits: Array = Parts.PARTS[id].bounds
	var lo := Layout.point(limits[0])
	return (pose * AABB(lo, Layout.point(limits[1]) - lo)).grow(.02)


## Detect same-level asphalt overlap. A boundary shared by adjacent sections has zero area.
func conflicts(id: String, pose: Transform3D, existing: Array[Dictionary]) -> bool:
	var extent := _bounds(id, pose)
	var candidate: Array[Dictionary] = []
	for record in existing:
		if not extent.intersects(_bounds(record.id, record.pose)):
			continue
		if candidate.is_empty():
			candidate = _triangles(id, pose)
		var placed := _triangles(record.id, record.pose)
		for a in candidate:
			for b in placed:
				if not a.bounds.intersects(b.bounds):
					continue
				for overlap in Geometry2D.intersect_polygons(a.polygon, b.polygon):
					var area := 0.0
					for j in range(1, overlap.size() - 1):
						area += absf((overlap[j] - overlap[0]).cross(overlap[j + 1] - overlap[0])) * .5
					if area > .02:
						var sample: Vector2 = (overlap[0] + overlap[1] + overlap[2]) / 3.0
						if absf(_height(a.plane, sample) - _height(b.plane, sample)) < .45:
							return true
	return false
