extends RefCounted

const Styles := preload("res://scripts/world/paving_styles.gd")
const LawnSurface := preload("res://scripts/world/lawn_surface.gd")
const LawnStream := preload("res://scripts/world/lawn_stream.gd")
const DEFAULT_Y := .15
const DEPTH := .20
const MAX_POINTS := 256
const MIN_WIDTH := .20
const MAX_WIDTH := 128.0
const EPS := .001


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func _project(points: PackedVector3Array) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for p in points:
		projected.append(xz(p))
	return projected


## Wire format uses world metres. Heights in a contour may follow a sloping site.
static func decode(spec: Variant) -> Dictionary:
	if (not spec is Dictionary or not spec.get("style") is String
			or not _number(spec.get("y", DEFAULT_Y)) or not _number(spec.get("yaw", 0.0))):
		return {}
	var forms := []
	for key in ["rect", "points", "strip"]:
		if spec.has(key):
			forms.append(key)
	if forms.size() != 1:
		return {}
	var form: String = forms[0]
	var coords: Variant = spec[form]
	var height: float = spec.get("y", DEFAULT_Y)
	if not coords is Array or coords.size() > MAX_POINTS + 1:
		return {}
	var points := PackedVector3Array()
	if form == "rect":
		if coords.size() != 4 or not coords.all(_number):
			return {}
		points.append(Vector3(coords[0], height, coords[1]))
		points.append(Vector3(coords[2], height, coords[3]))
	else:
		for p: Variant in coords:
			if not p is Array or p.size() not in [2, 3] or not p.all(_number):
				return {}
			points.append(Vector3(p[0], height if p.size() == 2 else p[1], p[-1]))
	var width: Variant = spec.get("width", null) if form == "strip" else 0.0
	if not _number(width):
		return {}
	var row := make(spec.style, form, points, width)
	if not row.is_empty() and spec.has("yaw"):
		row.pose = Transform3D(Basis(Vector3.UP, spec.yaw), row.pose.origin)
	return row


static func _simple(points: PackedVector2Array, closed: bool) -> bool:
	var count := points.size()
	var edges := count if closed else count - 1
	for i in edges:
		var a := points[i]
		var b := points[(i + 1) % count]
		if a.distance_squared_to(b) < EPS * EPS:
			return false
		if closed or i + 2 < count:
			var c := points[(i + 2) % count]
			if (b - a).normalized().dot((c - b).normalized()) < -.999999:
				return false
		for j in range(i + 2, edges):
			if closed and i == 0 and j == edges - 1:
				continue
			var c := points[j]
			var d := points[(j + 1) % count]
			# The segment test omits collinear contact. Check it explicitly as well.
			if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
				return false
			if (Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c) < EPS * EPS
					or Geometry2D.get_closest_point_to_segment(a, c, d).distance_squared_to(a) < EPS * EPS):
				return false
	return true


static func make(style: String, form: String, world: PackedVector3Array, width := 0.0) -> Dictionary:
	if not Styles.STYLES.has(style) or world.size() < 2 or world.size() > MAX_POINTS + 1:
		return {}
	var controls := world.duplicate()
	if form == "points" and controls[0].is_equal_approx(controls[-1]):
		controls.resize(controls.size() - 1)
	if controls.size() > MAX_POINTS:
		return {}
	for p in controls:
		if not p.is_finite() or maxf(absf(p.x), maxf(absf(p.y), absf(p.z))) > 13000.0:
			return {}
	if style == Styles.TRAIL:
		if form != "strip" or not is_finite(width) or width < MIN_WIDTH or width > MAX_WIDTH:
			return {}
		return _trail(controls, width)
	var height := controls[0].y
	var ring := PackedVector3Array()
	match form:
		"rect":
			if controls.size() != 2 or not is_equal_approx(height, controls[1].y):
				return {}
			var a := controls[0]
			var b := controls[1]
			ring = PackedVector3Array([a, Vector3(b.x, height, a.z), b, Vector3(a.x, height, b.z)])
		"points":
			ring = controls.duplicate()
		"strip":
			if not is_finite(width) or width < MIN_WIDTH or width > MAX_WIDTH:
				return {}
			for p in controls:
				if not is_equal_approx(p.y, height):
					return {}
			var path := _project(controls)
			if not _simple(path, false):
				return {}
			var outlines := Geometry2D.offset_polyline(path, width * .5, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
			if outlines.size() != 1:
				return {}
			for p in outlines[0]:
				ring.append(Vector3(p.x, height, p.y))
		_:
			return {}
	var footprint := _project(ring)
	if ring.size() < 3 or not _simple(footprint, true):
		return {}
	if Geometry2D.is_polygon_clockwise(footprint):
		footprint.reverse()
		ring.reverse()
	var triangles := Geometry2D.triangulate_polygon(footprint)
	if triangles.is_empty():
		return {}
	var bounds := AABB(ring[0], Vector3.ZERO)
	for p in ring:
		bounds = bounds.expand(p)
	var origin := Vector3(bounds.get_center().x, height, bounds.get_center().z)
	var pose := Transform3D(Basis.IDENTITY, origin)
	bounds.position -= origin + Vector3.UP * DEPTH
	bounds.size.y += DEPTH
	return {"id": style, "pose": pose, "form": form, "controls": pose.inverse() * controls,
			"ring": pose.inverse() * ring, "indices": triangles, "width": width, "bounds": bounds}


## A worn path describes a brush stroke on the lawns beneath it. It has no
## slab or walking collider and can cross another stroke or its own centreline.
static func _trail(world: PackedVector3Array, width: float) -> Dictionary:
	var bounds := AABB(world[0], Vector3.ZERO)
	for i in range(1, world.size()):
		if xz(world[i]).distance_squared_to(xz(world[i - 1])) <= EPS * EPS: return {}
		bounds = bounds.expand(world[i])
	var pose := Transform3D(Basis.IDENTITY, Vector3(bounds.get_center().x, world[0].y, bounds.get_center().z))
	var axis := pose.inverse() * world
	var outer_radius := width * .5 * LawnSurface.Wear.MAX_RADIUS_FACTOR
	var margin := Vector3(outer_radius, .025, outer_radius)
	bounds.position -= pose.origin + margin
	bounds.size += margin * 2.0
	return {"id": Styles.TRAIL, "pose": pose, "form": "strip", "controls": axis,
			"ring": axis, "indices": PackedInt32Array(), "width": width, "bounds": bounds}


static func hits_trail(path: Dictionary, world: Vector3) -> bool:
	var at: Vector3 = path.pose.affine_inverse() * world
	if not (path.bounds as AABB).grow(.5).has_point(at): return false
	var axis: PackedVector3Array = path.controls
	for i in range(1, axis.size()):
		var line := xz(axis[i]) - xz(axis[i - 1])
		var t := clampf((xz(at) - xz(axis[i - 1])).dot(line) / line.length_squared(), 0, 1)
		var near := axis[i - 1].lerp(axis[i], t)
		if absf(near.y - at.y) <= .45 and xz(near).distance_to(xz(at)) <= float(path.width) * .5:
			return true
	return false


static func _rounded(value: float) -> Variant:
	var units := roundi(value * 10000.0)
	# Keep short coordinates when they give back the same Godot vertex.
	# Rounding adjacent oblique edges independently can break a valid plan.
	var rounded := units / 10000.0
	if Vector2(rounded, 0).x != value:
		return value
	if units % 10000 == 0: return roundi(value)
	return rounded


static func encode(row: Dictionary) -> Dictionary:
	var pose: Transform3D = row.pose
	var controls: PackedVector3Array = Transform3D(Basis.IDENTITY, pose.origin) * row.controls
	var form: String = row.form
	var height := controls[0].y
	var spec := {"style": row.id}
	var yaw := atan2(-pose.basis.x.z, pose.basis.x.x)
	if not is_zero_approx(yaw):
		spec.yaw = yaw
	if not is_equal_approx(height, DEFAULT_Y):
		spec.y = _rounded(height)
	if form == "rect":
		var a := controls[0]
		var b := controls[1]
		spec.rect = [_rounded(minf(a.x, b.x)), _rounded(minf(a.z, b.z)),
				_rounded(maxf(a.x, b.x)), _rounded(maxf(a.z, b.z))]
		return spec
	if form == "strip":
		spec.width = _rounded(row.width)
	var coords := []
	for p in controls:
		coords.append([_rounded(p.x), _rounded(p.z)] if is_equal_approx(p.y, height)
				else [_rounded(p.x), _rounded(p.y), _rounded(p.z)])
	spec[form] = coords
	return spec


## During import the document grows one patch at a time. Only look up earlier
## patches sharing a cell. Keep their original order for the error message.
class ImportGrid:
	const CELL := 32.0
	const MAX_CELLS := 128
	var _cells := {}
	var _wide: Array[int] = []

	func insert(patch: Dictionary, index: int) -> Array:
		if patch.id == Styles.TRAIL:
			return []
		var bounds: AABB = patch.pose * (patch.bounds as AABB)
		# Include seams at cell boundaries even after rotation and rounding.
		bounds = bounds.grow(.01)
		var low := Vector2i(floori(bounds.position.x / CELL), floori(bounds.position.z / CELL))
		var high := Vector2i(floori(bounds.end.x / CELL), floori(bounds.end.z / CELL))
		if (high.x - low.x + 1) * (high.y - low.y + 1) > MAX_CELLS:
			# Don't allocate every cell of a long diagonal or an island-sized slab.
			_wide.append(index)
			return range(index)
		var seen := {}
		for z in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var cell: Array = _cells.get_or_add(Vector2i(x, z), [])
				for previous: int in cell:
					seen[previous] = true
				cell.append(index)
		var nearby := seen.keys()
		nearby.append_array(_wide)
		nearby.sort()
		return nearby


## Shared edges and different levels are valid. Overlapping coplanar tops flicker.
static func overlaps(a: Dictionary, b: Dictionary) -> bool:
	if a.id == Styles.TRAIL or b.id == Styles.TRAIL: return false
	var relative: Transform3D = a.pose.affine_inverse() * b.pose
	var box: AABB = a.bounds
	var other: AABB = relative * (b.bounds as AABB)
	if (minf(box.end.x, other.end.x) - maxf(box.position.x, other.position.x) <= EPS
			or minf(box.end.z, other.end.z) - maxf(box.position.z, other.position.z) <= EPS
			or box.end.y < other.position.y + DEPTH - EPS or other.end.y < box.position.y + DEPTH - EPS):
		return false
	var ring: PackedVector3Array = a.ring
	var second: PackedVector3Array = relative * (b.ring as PackedVector3Array)
	var other_faces := _planar_faces(second, b.indices)
	for face in _planar_faces(ring, a.indices):
		for candidate in other_faces:
			if not _on_plane(face.plane, candidate.vertices): continue
			for part in Geometry2D.intersect_polygons(face.outline, candidate.outline):
				var area := 0.0
				for i in range(1, part.size() - 1):
					area += (part[i] - part[0]).cross(part[i + 1] - part[0])
				if absf(area) > .0002: return true
	return false


static func _on_plane(plane: Plane, ring: PackedVector3Array) -> bool:
	for p in ring:
		if absf(plane.distance_to(p)) > EPS: return false
	return true


static func _planar_faces(ring: PackedVector3Array, indices: PackedInt32Array) -> Array[Dictionary]:
	var plane := Plane(ring[indices[0]], ring[indices[1]], ring[indices[2]])
	if _on_plane(plane, ring):
		return [{"plane": plane, "vertices": ring, "outline": _project(ring)}]
	var faces: Array[Dictionary] = []
	for i in range(0, indices.size(), 3):
		var tri := PackedVector3Array([ring[indices[i]], ring[indices[i + 1]], ring[indices[i + 2]]])
		faces.append({"plane": Plane(tri[0], tri[1], tri[2]), "vertices": tri, "outline": _project(tri)})
	return faces


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for vertex: Vector3 in [a, b, c]:
		surface.set_normal(normal)
		surface.set_uv(xz(vertex))
		surface.add_vertex(vertex)


static func mesh_for(row: Dictionary, depth := DEPTH, close_bottom := false,
		shape: ConcavePolygonShape3D = null) -> ArrayMesh:
	var ring: PackedVector3Array = row.ring
	var indices: PackedInt32Array = row.indices
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(Styles.material_for(row.id))
	for i in range(0, indices.size(), 3):
		_triangle(surface, ring[indices[i]], ring[indices[i + 1]], ring[indices[i + 2]])
		if close_bottom:
			var drop := Vector3.DOWN * depth
			_triangle(surface, ring[indices[i + 2]] + drop, ring[indices[i + 1]] + drop, ring[indices[i]] + drop)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var down := Vector3.DOWN * depth
		_triangle(surface, a, b + down, b)
		_triangle(surface, a, a + down, b + down)
	if shape:
		# Use the original corner order before indexing. A temporary triangle
		# mesh preserves Godot's vertex rounding without retaining its tree.
		var local := TriangleMesh.new()
		local.create_from_faces(surface.commit_to_arrays()[Mesh.ARRAY_VERTEX])
		shape.set_faces(local.get_faces())
	surface.index()
	return surface.commit()


static func prepare_plots(patches: Array[Node3D], host: Node3D = null) -> void:
	if host:
		LawnStream.install(host, patches)
	var covers: Array[LawnSurface.Scatter.Cover] = []
	for patch in patches:
		if patch is LawnSurface:
			patch.prepare_cover(covers)
	LawnSurface.Scatter.grow(covers)


static func build(row: Dictionary, paths: Array[Dictionary] = [], source: LawnSurface = null) -> MeshInstance3D:
	if row.id == Styles.TRAIL:
		var marker := MeshInstance3D.new()
		marker.set_meta(&"trail_axis", row.controls)
		return marker
	var instance := LawnSurface.new()
	var shape: ConcavePolygonShape3D
	# A style change can leave the old paint on the mesh with the current
	# finish on the instance. Only borrow geometry with the matching base.
	if source and source.mesh and source.mesh.get_surface_count() == 1 \
			and source.mesh.surface_get_material(0) == Styles.material_for(row.id):
		var original := source.get_node_or_null(^"WalkableSurface/Shape") as CollisionShape3D
		if original and original.shape is ConcavePolygonShape3D:
			shape = original.shape
			instance.mesh = source.mesh
	if not shape:
		shape = ConcavePolygonShape3D.new()
		instance.mesh = mesh_for(row, DEPTH, false, shape)
	instance.configure(row, paths)
	var body := StaticBody3D.new()
	body.name = "WalkableSurface"
	body.set_meta(&"footing", row.id)
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.name = "Shape"
	collider.shape = shape
	body.add_child(collider)
	instance.add_child(body)
	if source and Styles.is_lawn(row.id):
		instance.use_cover(source)
	return instance
