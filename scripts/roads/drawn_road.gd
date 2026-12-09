@tool
extends Node3D

const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
@export_storage var course: Dictionary = {}
static var _templates := {}


func _ready() -> void:
	if not course.is_empty() and not has_node("Deck"):
		build(course)


static func _template(id: String) -> Dictionary:
	if _templates.has(id):
		return _templates[id]
	var source := (load(Parts.PARTS[id].path) as PackedScene).instantiate()
	var surfaces := []
	var meshes := source.find_children("*", "MeshInstance3D", true, false)
	if source is MeshInstance3D:
		meshes.append(source)
	for instance: MeshInstance3D in meshes:
		for i in instance.mesh.get_surface_count():
			surfaces.append({"arrays": instance.mesh.surface_get_arrays(i),
					"material": instance.mesh.surface_get_material(i)})
	var faces := PackedVector3Array()
	for collision: CollisionShape3D in source.find_children("*", "CollisionShape3D", true, false):
		if collision.shape is ConcavePolygonShape3D:
			faces.append_array(collision.shape.get_faces())
	source.free()
	_templates[id] = {"surfaces": surfaces, "faces": faces}
	return _templates[id]


func build(data: Dictionary) -> void:
	var curve := RoadCurve.new(data)
	if not curve.error.is_empty():
		return
	course = data.duplicate(true)
	set_meta("road_id", "drawn")
	var source := _template(curve.template_id)
	var mesh := ArrayMesh.new()
	var frames := []
	for tile in curve.repetitions():
		frames.append({})
	for surface: Dictionary in source.surfaces:
		var arrays: Array = surface.arrays
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var source_ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uvs := PackedVector2Array()
		var tangents := PackedFloat32Array()
		var vertices := PackedVector3Array()
		var directions := PackedVector3Array()
		var ids := PackedInt32Array()
		for tile in curve.repetitions():
			var start := vertices.size()
			for j in points.size():
				var p := points[j]
				var frame := _frame(curve, tile, p.x, frames[tile])
				vertices.append(curve.vertex_at(frame, p))
				var normal := (frame.basis.inverse().transposed() * normals[j]).normalized()
				directions.append(normal)
				if arrays[Mesh.ARRAY_TANGENT] != null:
					var original: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
					var v := frame.basis * Vector3(original[j * 4], original[j * 4 + 1], original[j * 4 + 2])
					v = (v - normal * normal.dot(v)).normalized()
					tangents.append_array(PackedFloat32Array([v.x, v.y, v.z, original[j * 4 + 3]]))
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
			for idx in source_ids:
				ids.append(start + idx)
		var output := []
		output.resize(Mesh.ARRAY_MAX)
		output[Mesh.ARRAY_VERTEX] = vertices
		output[Mesh.ARRAY_NORMAL] = directions
		output[Mesh.ARRAY_INDEX] = ids
		if not tangents.is_empty():
			output[Mesh.ARRAY_TANGENT] = tangents
		if not uvs.is_empty():
			output[Mesh.ARRAY_TEX_UV] = uvs
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, output)
		mesh.surface_set_material(mesh.get_surface_count() - 1, surface.material)
	var deck := MeshInstance3D.new()
	deck.name = "Deck"
	deck.mesh = mesh
	add_child(deck)
	var faces := PackedVector3Array()
	for tile in curve.repetitions():
		for p: Vector3 in source.faces:
			faces.append(curve.vertex_at(_frame(curve, tile, p.x, frames[tile]), p))
	_retaining_walls(curve, source.surfaces, mesh, faces)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "RoadCollision"
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	var markers := Node3D.new()
	markers.name = "Ports"
	add_child(markers)
	for port: Dictionary in curve.ports():
		var marker := Marker3D.new()
		marker.name = "Port%d" % (markers.get_child_count() + 1)
		marker.position = Vector3(port.at[0], port.at[1], port.at[2])
		marker.rotation.y = atan2(-float(port.out[1]), float(port.out[0]))
		marker.set_meta("profile", port.profile)
		if port.has("mate"):
			marker.set_meta("mate", port.mate)
		markers.add_child(marker)


static func _frame(curve: RoadCurve, tile: int, x: float, cache: Dictionary) -> Transform3D:
	if not cache.has(x):
		cache[x] = curve.tile_frame(tile, x)
	return cache[x]


static func _retaining_walls(curve: RoadCurve, materials: Array, mesh: ArrayMesh, faces: PackedVector3Array) -> void:
	var sections := curve.trench_sections()
	if sections.is_empty():
		return
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for surface: Dictionary in materials:
		if surface.material.resource_name == "Pale precast edge":
			wall.set_material(surface.material)
			break
	for sec: Array in sections:
		for side: int in [-1, 1]:
			var a: Vector3 = sec[0 if side < 0 else 3]
			var b: Vector3 = sec[1 if side < 0 else 2]
			var c := Vector3(a.x, curve.ground_datum + .11, a.z)
			var d := Vector3(b.x, curve.ground_datum + .11, b.z)
			var e: Vector3 = c + sec[4] * side * .28
			var f: Vector3 = d + sec[5] * side * .28
			var base_a := a + Vector3.DOWN * .27
			var base_b := b + Vector3.DOWN * .27
			_wall_quad(wall, faces, base_a, base_b, d, c, -side * sec[4])
			_wall_quad(wall, faces, c, d, f, e, Vector3.UP)
	wall.generate_tangents()
	wall.commit(mesh)


static func _wall_quad(st: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var ring := [a, b, c, a, c, d] if normal.dot(side) > 0 else [c, b, a, d, c, a]
	for p: Vector3 in ring:
		st.set_normal(normal if normal.dot(side) > 0 else -normal)
		st.set_uv((Vector2(p.x, p.z) if absf(side.y) > .7 else Vector2(p.dot(Vector3(side.z, 0, -side.x)), p.y)) * .32)
		st.add_vertex(p)
		faces.append(p)
