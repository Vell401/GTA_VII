extends RefCounted

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Foundations := preload("res://scripts/roads/kit_foundations.gd")
const ROAD_HEIGHT := 4.8
const PEDESTRIAN_HEIGHT := 2.3
const CLEARANCE := {"Fine charcoal road aggregate": ROAD_HEIGHT, "Paved asphalt shoulder": ROAD_HEIGHT,
		"Broom finished pedestrian concrete": PEDESTRIAN_HEIGHT,
		"Harbor clay pavers": PEDESTRIAN_HEIGHT, "Compacted park gravel": PEDESTRIAN_HEIGHT}
const SEAM := .002
const CELL := Vector3(8, 4, 8)
## Optional distance from the local ground to the placement datum on a terrain map.
var placement_height: Callable
var _fixed := {}
var _last_course := {}
var _last_drawn: Geometry


class Faces:
	var vertices := PackedVector3Array()
	var bounds: Array[AABB] = []
	var cells := {}
	var batches: Array[Vector2i] = []
	var batch_bounds: Array[AABB] = []

	func add_path(a: Vector3, b: Vector3, c: Vector3, clearance: float) -> void:
		var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
		box.position.y -= SEAM
		box.size.y += clearance + SEAM
		_index(box, bounds.size())
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		bounds.append(box)

	func add_shape(faces: PackedVector3Array) -> void:
		# Imported collision is ordered in strips. Index small local batches
		# instead of inserting every handrail/kerbstone triangle into the grid.
		vertices.append_array(faces)
		var first := bounds.size()
		var group := AABB()
		for i in range(0, faces.size(), 3):
			var box := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
			var combined := group.merge(box)
			if first < bounds.size() and (bounds.size() - first >= 16 or combined.size.length_squared() > 300):
				_add_batch(first, group)
				first = bounds.size()
			group = box if first == bounds.size() else combined
			bounds.append(box)
		if first < bounds.size():
			_add_batch(first, group)

	func _add_batch(first: int, box: AABB) -> void:
		_index(box, batches.size())
		batches.append(Vector2i(first, bounds.size()))
		batch_bounds.append(box)

	func _index(box: AABB, index: int) -> void:
		var low := Vector3i((box.position / CELL).floor())
		var high := Vector3i((box.end / CELL).floor())
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				for z in range(low.z, high.z + 1):
					var key := Vector3i(x, y, z)
					if not cells.has(key):
						cells[key] = []
					cells[key].append(index)


class Geometry:
	var obstacles := Faces.new()
	var paths := Faces.new()
	var heights := PackedFloat32Array()


func _collect(node: Node, pose: Transform3D, geometry: Geometry) -> void:
	# The imported collision already omits paint and socket caps. Keep the actual
	# undersides, vertical pier faces and tunnel walls, including on drawn curves.
	if node is CollisionShape3D and node.shape is ConcavePolygonShape3D:
		var faces: PackedVector3Array = node.shape.get_faces()
		geometry.obstacles.add_shape(pose * faces)
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i)
			if not material or not CLEARANCE.has(material.resource_name):
				continue
			var height: float = CLEARANCE[material.resource_name]
			var data := mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for j in range(0, indices.size(), 3):
				if (pose.basis * normals[indices[j]]).y > .65:
					geometry.paths.add_path(pose * vertices[indices[j]], pose * vertices[indices[j + 1]],
							pose * vertices[indices[j + 2]], height)
					geometry.heights.append(height)
	for child in node.get_children():
		_collect(child, pose * child.transform if child is Node3D else pose, geometry)


func _geometry(record: Dictionary) -> Geometry:
	var id: String = record.id
	var elevation := _height(record)
	var footing := Foundations.bottom(id, elevation)
	var fixed_key: Variant = [id, footing] if is_finite(footing) else id
	if id != "drawn" and _fixed.has(fixed_key):
		return _fixed[fixed_key]
	if record.has("_placement_geometry"):
		return record._placement_geometry
	if id == "drawn" and _last_drawn and _last_course == record.curve:
		record._placement_geometry = _last_drawn
		return _last_drawn
	var data := Geometry.new()
	var instance := Layout.instantiate_piece(id, record.get("curve", {}), elevation)
	_collect(instance, Transform3D.IDENTITY, data)
	instance.free()
	if id == "drawn":
		_last_course = record.curve.duplicate(true)
		_last_drawn = data
		record._placement_geometry = data
	else:
		_fixed[fixed_key] = data
	return data


func _height(record: Dictionary) -> float:
	var at: Vector3 = record.pose.origin
	return placement_height.call(at) if placement_height.is_valid() and Foundations.BASE.has(record.id) else at.y


func _bounds(record: Dictionary) -> AABB:
	if placement_height.is_valid() and Foundations.BASE.has(record.id):
		var pose: Transform3D = record.pose
		pose.origin.y = _height(record)
		return Layout.bounds_for({"id": record.id, "pose": pose})
	return Layout.bounds_for(record)


## Two walkable surfaces may cross at different levels if both travel volumes are clear.
func conflicts(id: String, pose: Transform3D, existing: Array[Dictionary], course: Dictionary = {}) -> bool:
	var subject := {"id": id, "pose": pose, "curve": course}
	var bounds := _bounds(subject)
	var travel := bounds
	travel.position.y -= ROAD_HEIGHT
	travel.size.y += 2.0 * ROAD_HEIGHT
	var inv := pose.affine_inverse()
	for record in existing:
		var to_subject: Transform3D = inv * record.pose
		var other_bounds := _bounds(record)
		var common := travel.intersection(to_subject * other_bounds)
		if minf(common.size.x, common.size.z) <= SEAM or common.size.y <= 0:
			continue
		var a := _geometry(subject)
		var b := _geometry(record)
		var to_other := to_subject.affine_inverse()
		if (_hits(a, bounds, b.obstacles, to_other, to_subject * other_bounds)
				or _hits(b, other_bounds, a.obstacles, to_subject, to_other * bounds)):
			return true
	return false


func _hits(source: Geometry, source_bounds: AABB, obstacles: Faces, to_other: Transform3D, obstacle_bounds: AABB) -> bool:
	# Visit only path cells occupied by the other piece, then only its obstacle
	# cells across each metre-scale prism. Both indices stay in their model space.
	source_bounds.position.y -= SEAM
	source_bounds.size.y += ROAD_HEIGHT + SEAM
	var common := source_bounds.intersection(obstacle_bounds)
	if minf(common.size.x, common.size.z) <= SEAM or common.size.y <= 0:
		return false
	var low := Vector3i((common.position / CELL).floor())
	var high := Vector3i((common.end / CELL).floor())
	var seen := {}
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				for i: int in source.paths.cells.get(Vector3i(x, y, z), []):
					if seen.has(i):
						continue
					seen[i] = true
					if not source.paths.bounds[i].intersects(obstacle_bounds):
						continue
					var points := source.paths.vertices
					if _prism_hits(obstacles, to_other * points[3 * i], to_other * points[3 * i + 1],
							to_other * points[3 * i + 2], source.heights[i]):
						return true
	return false


func _prism_hits(obstacles: Faces, a: Vector3, b: Vector3, c: Vector3, height: float) -> bool:
	var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
	box.position.y -= SEAM
	box.size.y += height + SEAM
	var low := Vector3i((box.position / CELL).floor())
	var high := Vector3i((box.end / CELL).floor())
	var planes: Array[Plane] = []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				for group: int in obstacles.cells.get(Vector3i(x, y, z), []):
					if not box.intersects(obstacles.batch_bounds[group]):
						continue
					var indices := obstacles.batches[group]
					for i in range(indices.x, indices.y):
						if not box.intersects(obstacles.bounds[i]):
							continue
						if planes.is_empty():
							planes = _prism_planes(a, b, c, height)
						var vertices := obstacles.vertices
						var polygon := PackedVector3Array([vertices[3 * i], vertices[3 * i + 1], vertices[3 * i + 2]])
						if _clips_surface(polygon, planes):
							return true
	return false


static func _prism_planes(a: Vector3, b: Vector3, c: Vector3, height: float) -> Array[Plane]:
	var floor_plane := Plane(a, b, c)
	if floor_plane.normal.y < 0:
		floor_plane = -floor_plane
	return [_edge_plane(a, b, c), _edge_plane(b, c, a), _edge_plane(c, a, b),
			Plane(-floor_plane.normal, -floor_plane.d + SEAM),
			Plane(floor_plane.normal, floor_plane.d + (height - SEAM) * floor_plane.normal.y)]


static func _clips_surface(polygon: PackedVector3Array, planes: Array[Plane]) -> bool:
	for plane: Plane in planes:
		polygon = Geometry3D.clip_polygon(polygon, plane)
		if polygon.size() < 3:
			return false
	var area := Vector3.ZERO
	for i in range(1, polygon.size() - 1):
		area += (polygon[i] - polygon[0]).cross(polygon[i + 1] - polygon[0])
	return area.length_squared() > .000004


static func _edge_plane(a: Vector3, b: Vector3, inside: Vector3) -> Plane:
	var normal := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
	if normal.dot(inside - a) > 0:
		normal = -normal
	# Exclude the zero-area plane shared by adjacent sockets.
	return Plane(normal, normal.dot(a) - SEAM)
